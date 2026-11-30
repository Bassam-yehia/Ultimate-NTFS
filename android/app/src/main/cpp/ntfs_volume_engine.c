#include "ntfs_volume_engine.h"

#include <errno.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>

#ifdef __ANDROID__
#include <android/log.h>
#define LOG_TAG "NovaNtfsEngine"
#define LOGI(...) __android_log_print(ANDROID_LOG_INFO, LOG_TAG, __VA_ARGS__)
#define LOGW(...) __android_log_print(ANDROID_LOG_WARN, LOG_TAG, __VA_ARGS__)
#else
#define LOGI(...) do { fprintf(stderr, "[NovaNtfsEngine] "); fprintf(stderr, __VA_ARGS__); fprintf(stderr, "\n"); } while (0)
#define LOGW(...) do { fprintf(stderr, "[NovaNtfsEngine WARN] "); fprintf(stderr, __VA_ARGS__); fprintf(stderr, "\n"); } while (0)
#endif

#include "ntfs-3g/attrib.h"
#include "ntfs-3g/dir.h"
#include "ntfs-3g/inode.h"
#include "ntfs-3g/layout.h"
#include "ntfs-3g/logfile.h"
#include "ntfs-3g/ntfstime.h"
#include "ntfs-3g/unistr.h"
#include "ntfs-3g/volume.h"

struct NovaNtfsVolume {
    NovaBlockDevice *blk;
    struct ntfs_device *dev;
    ntfs_volume *vol;
    pthread_mutex_t lock;
};

static int64_t ntfs_time_to_millis(ntfs_time t) {
    struct timespec ts = ntfs2timespec(t);
    if (ts.tv_sec <= 0) return 0;
    return ((int64_t)ts.tv_sec * 1000LL) + (int64_t)(ts.tv_nsec / 1000000LL);
}

static int build_child_path_checked(const char *parent, const char *name, char *out, size_t out_len) {
    int n;
    if (!parent || strcmp(parent, "/") == 0 || parent[0] == '\0') {
        n = snprintf(out, out_len, "/%s", name);
    } else {
        size_t plen = strlen(parent);
        if (parent[plen - 1] == '/') {
            n = snprintf(out, out_len, "%s%s", parent, name);
        } else {
            n = snprintf(out, out_len, "%s/%s", parent, name);
        }
    }
    if (n < 0 || (size_t)n >= out_len) return -ENAMETOOLONG;
    return 0;
}

static void populate_entry_from_inode(ntfs_inode *ni, const char *name, NovaNtfsEntry *entry) {
    memset(entry, 0, sizeof(*entry));
    snprintf(entry->name, sizeof(entry->name), "%s", name);
    entry->is_directory = (ni->mrec->flags & MFT_RECORD_IS_DIRECTORY) ? 1 : 0;
    entry->is_hidden = ((ni->flags & FILE_ATTR_HIDDEN) || name[0] == '.') ? 1 : 0;
    entry->is_read_only = (ni->flags & FILE_ATTR_READONLY) ? 1 : 0;
    entry->modified_ms = ntfs_time_to_millis(ni->last_data_change_time);

    if (!entry->is_directory) {
        ntfs_attr *na = ntfs_attr_open(ni, AT_DATA, AT_UNNAMED, 0);
        if (na) {
            entry->size_bytes = na->data_size;
            ntfs_attr_close(na);
        } else {
            entry->size_bytes = ni->data_size;
        }
    }
}

static int validate_entry_name(const char *name) {
    if (!name || name[0] == '\0') return -EINVAL;
    if (strcmp(name, ".") == 0 || strcmp(name, "..") == 0) return -EINVAL;
    size_t len = strlen(name);
    if (len > 1020) return -ENAMETOOLONG;
    for (size_t i = 0; i < len; i++) {
        unsigned char c = (unsigned char)name[i];
        if (c < 0x20 || c == '<' || c == '>' || c == ':' || c == '"' ||
                c == '/' || c == '\\' || c == '|' || c == '?' || c == '*') {
            return -EINVAL;
        }
    }
    if (name[len - 1] == ' ' || name[len - 1] == '.') {
        return -EINVAL;
    }
    return 0;
}

static int validate_virtual_path(const char *path) {
    if (!path || path[0] != '/') return -EINVAL;
    if (strcmp(path, "/") == 0) return 0;
    size_t len = strlen(path);
    if (len >= 2048) return -ENAMETOOLONG;
    const char *p = path + 1;
    while (*p) {
        if (*p == '/') return -EINVAL; /* reject '//' or trailing '/' */
        const char *seg_start = p;
        while (*p && *p != '/') {
            unsigned char c = (unsigned char)*p;
            if (c < 0x20 || c == '\\') return -EINVAL;
            p++;
        }
        size_t seg_len = (size_t)(p - seg_start);
        if ((seg_len == 1 && seg_start[0] == '.') ||
                (seg_len == 2 && seg_start[0] == '.' && seg_start[1] == '.')) {
            return -EINVAL;
        }
        if (*p == '/') {
            p++;
            if (*p == '\0') return -EINVAL;
        }
    }
    return 0;
}

static void diagnose_readonly_cause(ntfs_volume *vol, int hiber, NovaNtfsMountInfo *out_info) {
    if (hiber < 0) {
        out_info->status = NOVA_MOUNT_READONLY_HIBERNATED;
        out_info->health_code = NOVA_HEALTH_HIBERNATED_OR_CACHE;
        snprintf(out_info->diagnostic, sizeof(out_info->diagnostic),
                "hiberfil.sys active hibernation signature detected (errno=%d)", errno);
        return;
    }
    if (vol->flags & VOLUME_IS_DIRTY) {
        out_info->status = NOVA_MOUNT_READONLY_DIRTY;
        out_info->health_code = NOVA_HEALTH_DIRTY_VOLUME;
        snprintf(out_info->diagnostic, sizeof(out_info->diagnostic),
                "$Volume dirty flag set (vol_flags=0x%04x); requires chkdsk on Windows",
                (unsigned int)vol->flags);
        return;
    }

    ntfs_inode *log_ni = ntfs_inode_open(vol, FILE_LogFile);
    if (!log_ni) {
        out_info->status = NOVA_MOUNT_READONLY_DIRTY;
        out_info->health_code = NOVA_HEALTH_CORRUPT;
        snprintf(out_info->diagnostic, sizeof(out_info->diagnostic),
                "Unable to inspect $LogFile inode (errno=%d)", errno);
        return;
    }
    ntfs_attr *log_na = ntfs_attr_open(log_ni, AT_DATA, AT_UNNAMED, 0);
    if (!log_na) {
        ntfs_inode_close(log_ni);
        out_info->status = NOVA_MOUNT_READONLY_DIRTY;
        out_info->health_code = NOVA_HEALTH_CORRUPT;
        snprintf(out_info->diagnostic, sizeof(out_info->diagnostic),
                "Unable to open $LogFile/$DATA attribute (errno=%d)", errno);
        return;
    }

    RESTART_PAGE_HEADER *rp = NULL;
    BOOL checked = ntfs_check_logfile(log_na, &rp);
    BOOL clean = checked ? ntfs_is_logfile_clean(log_na, rp) : FALSE;
    int major = rp ? (int)sle16_to_cpu(rp->major_ver) : -1;
    int minor = rp ? (int)sle16_to_cpu(rp->minor_ver) : -1;

    free(rp);
    ntfs_attr_close(log_na);
    ntfs_inode_close(log_ni);

    if (!checked) {
        out_info->status = NOVA_MOUNT_READONLY_DIRTY;
        out_info->health_code = NOVA_HEALTH_CORRUPT;
        snprintf(out_info->diagnostic, sizeof(out_info->diagnostic),
                "$LogFile header verification failed or corrupted");
    } else if (!clean && major == 2 && minor == 0) {
        out_info->status = NOVA_MOUNT_READONLY_HIBERNATED;
        out_info->health_code = NOVA_HEALTH_HIBERNATED_OR_CACHE;
        snprintf(out_info->diagnostic, sizeof(out_info->diagnostic),
                "Windows $LogFile v2.0 metadata cache is uncheckpointed");
    } else if (!clean) {
        out_info->status = NOVA_MOUNT_READONLY_DIRTY;
        out_info->health_code = NOVA_HEALTH_DIRTY_LOGFILE;
        snprintf(out_info->diagnostic, sizeof(out_info->diagnostic),
                "$LogFile v%d.%d journal is unclean (improper ejection)", major, minor);
    } else {
        out_info->status = NOVA_MOUNT_READONLY_DIRTY;
        out_info->health_code = NOVA_HEALTH_UNSUPPORTED;
        snprintf(out_info->diagnostic, sizeof(out_info->diagnostic),
                "Volume mounted read-only (vol_flags=0x%04x)", (unsigned int)vol->flags);
    }
}

NovaNtfsVolume *nova_ntfs_mount(const NovaBlockOps *ops, int force_rw, NovaNtfsMountInfo *out_info) {
    (void)force_rw; /* Never bypass dirty-volume safety protections with forceful mount flags. */
    if (!ops || !out_info) return NULL;
    memset(out_info, 0, sizeof(*out_info));
    out_info->status = NOVA_MOUNT_ERR_IO;
    out_info->health_code = NOVA_HEALTH_UNSUPPORTED;

    struct timespec t0, t1;
    clock_gettime(CLOCK_MONOTONIC, &t0);

    NovaBlockDevice *blk = nova_block_device_create(ops);
    if (!blk) return NULL;

    struct ntfs_device *dev = nova_alloc_ntfs_device(blk, "usb_ntfs");
    if (!dev) {
        nova_block_device_destroy(blk);
        return NULL;
    }

    /* Always mount with NTFS_MNT_MAY_RDONLY: healthy clean drives get R/W; dirty/hibernated safely fall back RO. */
    ntfs_volume *vol = ntfs_device_mount(dev, NTFS_MNT_MAY_RDONLY);
    if (!vol) {
        int err = errno;
        if (err == EINVAL) {
            out_info->status = NOVA_MOUNT_ERR_NOT_NTFS;
            out_info->health_code = NOVA_HEALTH_UNSUPPORTED;
            snprintf(out_info->diagnostic, sizeof(out_info->diagnostic),
                    "Invalid NTFS boot sector or unsupported partition format");
        } else if (err == EIO) {
            out_info->status = NOVA_MOUNT_ERR_CORRUPT;
            out_info->health_code = NOVA_HEALTH_CORRUPT;
            snprintf(out_info->diagnostic, sizeof(out_info->diagnostic),
                    "NTFS structural check failed ($MFT/$MFTMirr/$Bitmap I/O or integrity error)");
        } else {
            out_info->status = NOVA_MOUNT_ERR_IO;
            out_info->health_code = NOVA_HEALTH_UNSUPPORTED;
            snprintf(out_info->diagnostic, sizeof(out_info->diagnostic),
                    "NTFS mount failed (errno=%d: %s)", err, strerror(err));
        }
        LOGW("ntfs_device_mount failed (errno=%d: %s)", err, strerror(err));
        ntfs_device_free(dev);
        nova_block_device_destroy(blk);
        return NULL;
    }

    /* Enforce read-only safety if $Volume carries VOLUME_IS_DIRTY or chkdsk flags. */
    if (!NVolReadOnly(vol) && (vol->flags & (VOLUME_IS_DIRTY | VOLUME_CHKDSK_UNDERWAY))) {
        LOGW("$Volume safety flags set (0x%04x); enforcing read-only mount", (unsigned int)vol->flags);
        NVolSetReadOnly(vol);
    }

    NovaNtfsVolume *handle = (NovaNtfsVolume *)calloc(1, sizeof(NovaNtfsVolume));
    if (!handle) {
        /* ntfs_umount frees vol->dev internally. */
        ntfs_umount(vol, TRUE);
        nova_block_device_destroy(blk);
        return NULL;
    }
    handle->blk = blk;
    handle->dev = dev;
    handle->vol = vol;
    pthread_mutex_init(&handle->lock, NULL);

    ntfs_volume_get_free_space(vol);
    out_info->total_bytes = vol->nr_clusters * (int64_t)vol->cluster_size;
    out_info->free_bytes = vol->free_clusters >= 0
            ? vol->free_clusters * (int64_t)vol->cluster_size
            : 0;
    out_info->volume_flags = (uint32_t)vol->flags;
    if (vol->vol_name && vol->vol_name[0] != '\0') {
        snprintf(out_info->volume_label, sizeof(out_info->volume_label), "%s", vol->vol_name);
    } else {
        snprintf(out_info->volume_label, sizeof(out_info->volume_label), "NTFS USB");
    }

    int hiber = 0;
    out_info->is_read_only = NVolReadOnly(vol) ? 1 : 0;
    if (out_info->is_read_only) {
        hiber = ntfs_volume_check_hiberfile(vol, 0);
        diagnose_readonly_cause(vol, hiber, out_info);
    } else {
        out_info->status = NOVA_MOUNT_OK;
        out_info->health_code = NOVA_HEALTH_HEALTHY;
        snprintf(out_info->diagnostic, sizeof(out_info->diagnostic),
                "Healthy NTFS volume (v%u.%u, read-write enabled)",
                (unsigned int)vol->major_ver, (unsigned int)vol->minor_ver);
    }

    clock_gettime(CLOCK_MONOTONIC, &t1);
    long elapsed_ms = ((t1.tv_sec - t0.tv_sec) * 1000L) + ((t1.tv_nsec - t0.tv_nsec) / 1000000L);
    LOGI("Mounted NTFS '%s' in %ldms (ro=%d, status=%d, health=%d, vol_flags=0x%x, hiber=%d, diag='%s')",
            out_info->volume_label, elapsed_ms, out_info->is_read_only, (int)out_info->status,
            out_info->health_code, (unsigned int)vol->flags, hiber, out_info->diagnostic);
    return handle;
}

int nova_ntfs_sync(NovaNtfsVolume *handle) {
    if (!handle || !handle->vol) return -EINVAL;
    pthread_mutex_lock(&handle->lock);
    int rc = 0;
    if (handle->vol->lcnbmp_ni && NInoDirty(handle->vol->lcnbmp_ni)) {
        if (ntfs_inode_sync(handle->vol->lcnbmp_ni) != 0) rc = errno ? -errno : -EIO;
    }
    if (handle->vol->mft_ni && NInoDirty(handle->vol->mft_ni)) {
        if (ntfs_inode_sync(handle->vol->mft_ni) != 0 && rc == 0) rc = errno ? -errno : -EIO;
    }
    if (handle->vol->mftmirr_ni && NInoDirty(handle->vol->mftmirr_ni)) {
        if (ntfs_inode_sync(handle->vol->mftmirr_ni) != 0 && rc == 0) rc = errno ? -errno : -EIO;
    }
    if (ntfs_device_sync(handle->dev) != 0 && rc == 0) {
        rc = errno ? -errno : -EIO;
    }
    pthread_mutex_unlock(&handle->lock);
    return rc;
}

int nova_ntfs_unmount(NovaNtfsVolume *handle) {
    if (!handle) return 0;
    int rc = 0;
    pthread_mutex_lock(&handle->lock);
    if (handle->vol) {
        /* __ntfs_volume_release syncs metadata, calls dev->d_ops->sync, closes dev, and frees dev. */
        if (ntfs_umount(handle->vol, FALSE) != 0) {
            rc = errno ? -errno : -EIO;
        }
        handle->vol = NULL;
        handle->dev = NULL;
    } else if (handle->dev) {
        ntfs_device_free(handle->dev);
        handle->dev = NULL;
    }
    if (handle->blk) {
        nova_block_device_destroy(handle->blk);
        handle->blk = NULL;
    }
    pthread_mutex_unlock(&handle->lock);
    pthread_mutex_destroy(&handle->lock);
    free(handle);
    return rc;
}

int nova_ntfs_refresh_stats(NovaNtfsVolume *handle, int64_t *out_total, int64_t *out_free) {
    if (!handle || !handle->vol) return -EINVAL;
    pthread_mutex_lock(&handle->lock);
    ntfs_volume_get_free_space(handle->vol);
    if (out_total) *out_total = handle->vol->nr_clusters * (int64_t)handle->vol->cluster_size;
    if (out_free) {
        *out_free = handle->vol->free_clusters >= 0
                ? handle->vol->free_clusters * (int64_t)handle->vol->cluster_size
                : 0;
    }
    pthread_mutex_unlock(&handle->lock);
    return 0;
}

typedef struct DirCollectCtx {
    NovaNtfsVolume *handle;
    const char *dir_path;
    int include_hidden;
    NovaNtfsDirList *list;
} DirCollectCtx;

static int filldir_callback(void *dirent, const ntfschar *name, const int name_len,
        const int name_type, const s64 pos, const MFT_REF mref, const unsigned dt_type) {
    (void)pos;
    (void)dt_type;
    DirCollectCtx *ctx = (DirCollectCtx *)dirent;

    if (name_type == FILE_NAME_DOS) return 0;
    if (MREF(mref) < FILE_first_user && MREF(mref) != FILE_root) return 0;

    char *utf8_name = NULL;
    int len = ntfs_ucstombs(name, name_len, &utf8_name, 0);
    if (len < 0 || !utf8_name) {
        free(utf8_name);
        return 0;
    }
    if (strcmp(utf8_name, ".") == 0 || strcmp(utf8_name, "..") == 0) {
        free(utf8_name);
        return 0;
    }
    if (!ctx->include_hidden && utf8_name[0] == '$') {
        free(utf8_name);
        return 0;
    }

    ntfs_inode *ni = ntfs_inode_open(ctx->handle->vol, mref);
    if (!ni) {
        free(utf8_name);
        return 0;
    }
    if (!ctx->include_hidden && ((ni->flags & (FILE_ATTR_HIDDEN | FILE_ATTR_SYSTEM)) || utf8_name[0] == '.')) {
        ntfs_inode_close(ni);
        free(utf8_name);
        return 0;
    }

    if (ctx->list->count >= ctx->list->capacity) {
        int32_t new_cap = ctx->list->capacity == 0 ? 64 : ctx->list->capacity * 2;
        NovaNtfsEntry *grown = (NovaNtfsEntry *)realloc(
                ctx->list->items, (size_t)new_cap * sizeof(NovaNtfsEntry));
        if (!grown) {
            ntfs_inode_close(ni);
            free(utf8_name);
            return -1;
        }
        ctx->list->items = grown;
        ctx->list->capacity = new_cap;
    }

    populate_entry_from_inode(ni, utf8_name, &ctx->list->items[ctx->list->count]);
    ctx->list->count++;

    ntfs_inode_close(ni);
    free(utf8_name);
    return 0;
}

int nova_ntfs_list_dir(NovaNtfsVolume *handle, const char *path, int include_hidden, NovaNtfsDirList *out_list) {
    if (!handle || !handle->vol || !path || !out_list) return -EINVAL;
    int prc = validate_virtual_path(path);
    if (prc != 0) return prc;
    memset(out_list, 0, sizeof(*out_list));

    pthread_mutex_lock(&handle->lock);
    ntfs_inode *dir_ni = ntfs_pathname_to_inode(handle->vol, NULL, path);
    if (!dir_ni) {
        int err = errno ? -errno : -ENOENT;
        pthread_mutex_unlock(&handle->lock);
        return err;
    }
    if (!(dir_ni->mrec->flags & MFT_RECORD_IS_DIRECTORY)) {
        ntfs_inode_close(dir_ni);
        pthread_mutex_unlock(&handle->lock);
        return -ENOTDIR;
    }

    DirCollectCtx ctx = {
        .handle = handle,
        .dir_path = path,
        .include_hidden = include_hidden,
        .list = out_list,
    };
    s64 pos = 0;
    int rc = ntfs_readdir(dir_ni, &pos, &ctx, filldir_callback);
    int err = rc < 0 ? (errno ? -errno : -EIO) : 0;
    ntfs_inode_close(dir_ni);
    pthread_mutex_unlock(&handle->lock);

    if (err != 0) {
        nova_ntfs_free_dir_list(out_list);
    }
    return err;
}

void nova_ntfs_free_dir_list(NovaNtfsDirList *list) {
    if (!list) return;
    free(list->items);
    list->items = NULL;
    list->count = 0;
    list->capacity = 0;
}

int nova_ntfs_stat(NovaNtfsVolume *handle, const char *path, NovaNtfsEntry *out_entry) {
    if (!handle || !handle->vol || !path || !out_entry) return -EINVAL;
    int prc = validate_virtual_path(path);
    if (prc != 0) return prc;
    pthread_mutex_lock(&handle->lock);
    ntfs_inode *ni = ntfs_pathname_to_inode(handle->vol, NULL, path);
    if (!ni) {
        int err = errno ? -errno : -ENOENT;
        pthread_mutex_unlock(&handle->lock);
        return err;
    }
    const char *slash = strrchr(path, '/');
    const char *name = (slash && slash[1] != '\0') ? slash + 1 : "/";
    populate_entry_from_inode(ni, name, out_entry);
    ntfs_inode_close(ni);
    pthread_mutex_unlock(&handle->lock);
    return 0;
}

static int create_node_internal(NovaNtfsVolume *handle, const char *parent_path,
        const char *name, mode_t type, NovaNtfsEntry *out_entry) {
    int vrc = validate_entry_name(name);
    if (vrc != 0) return vrc;
    int prc = validate_virtual_path(parent_path);
    if (prc != 0) return prc;
    if (!handle || !handle->vol) return -EINVAL;

    pthread_mutex_lock(&handle->lock);
    if (NVolReadOnly(handle->vol)) {
        pthread_mutex_unlock(&handle->lock);
        return -EROFS;
    }

    ntfs_inode *dir_ni = ntfs_pathname_to_inode(handle->vol, NULL, parent_path);
    if (!dir_ni) {
        int err = errno ? -errno : -ENOENT;
        pthread_mutex_unlock(&handle->lock);
        return err;
    }

    ntfschar *uname = NULL;
    int ulen = ntfs_mbstoucs(name, &uname);
    if (ulen <= 0 || !uname || ulen > 255) {
        int err = (ulen > 255 || errno == ENAMETOOLONG)
                ? -ENAMETOOLONG
                : (errno ? -errno : -EINVAL);
        free(uname);
        ntfs_inode_close(dir_ni);
        pthread_mutex_unlock(&handle->lock);
        return err;
    }

    ntfs_inode *created = ntfs_create(dir_ni, 0, uname, (u8)ulen, type);
    int err = 0;
    if (!created) {
        err = errno ? -errno : -EIO;
    } else {
        if (out_entry) populate_entry_from_inode(created, name, out_entry);
        ntfs_inode_close(created);
    }

    free(uname);
    ntfs_inode_close(dir_ni);
    ntfs_device_sync(handle->dev);
    pthread_mutex_unlock(&handle->lock);
    return err;
}

int nova_ntfs_create_dir(NovaNtfsVolume *vol, const char *parent_path, const char *name, NovaNtfsEntry *out_entry) {
    return create_node_internal(vol, parent_path, name, S_IFDIR, out_entry);
}

int nova_ntfs_create_file(NovaNtfsVolume *vol, const char *parent_path, const char *name, NovaNtfsEntry *out_entry) {
    return create_node_internal(vol, parent_path, name, S_IFREG, out_entry);
}

int64_t nova_ntfs_read_file(NovaNtfsVolume *handle, const char *path, int64_t offset, int32_t length, uint8_t *dst) {
    if (!handle || !handle->vol || !path || !dst || offset < 0 || length < 0) return -EINVAL;
    int prc = validate_virtual_path(path);
    if (prc != 0) return prc;
    if (length == 0) return 0;

    pthread_mutex_lock(&handle->lock);
    ntfs_inode *ni = ntfs_pathname_to_inode(handle->vol, NULL, path);
    if (!ni) {
        int err = errno ? -errno : -ENOENT;
        pthread_mutex_unlock(&handle->lock);
        return err;
    }
    ntfs_attr *na = ntfs_attr_open(ni, AT_DATA, AT_UNNAMED, 0);
    if (!na) {
        int err = errno ? -errno : -EIO;
        ntfs_inode_close(ni);
        pthread_mutex_unlock(&handle->lock);
        return err;
    }
    s64 read_bytes = ntfs_attr_pread(na, offset, length, dst);
    int err = (read_bytes < 0) ? (errno ? -errno : -EIO) : 0;
    ntfs_attr_close(na);
    ntfs_inode_close(ni);
    pthread_mutex_unlock(&handle->lock);
    return err < 0 ? err : (int64_t)read_bytes;
}

int64_t nova_ntfs_write_file(NovaNtfsVolume *handle, const char *path, int64_t offset, int32_t length, const uint8_t *src) {
    if (!handle || !handle->vol || !path || !src || offset < 0 || length < 0) return -EINVAL;
    int prc = validate_virtual_path(path);
    if (prc != 0) return prc;
    if (length == 0) return 0;

    pthread_mutex_lock(&handle->lock);
    if (NVolReadOnly(handle->vol)) {
        pthread_mutex_unlock(&handle->lock);
        return -EROFS;
    }
    ntfs_inode *ni = ntfs_pathname_to_inode(handle->vol, NULL, path);
    if (!ni) {
        int err = errno ? -errno : -ENOENT;
        pthread_mutex_unlock(&handle->lock);
        return err;
    }
    ntfs_attr *na = ntfs_attr_open(ni, AT_DATA, AT_UNNAMED, 0);
    if (!na) {
        int err = errno ? -errno : -EIO;
        ntfs_inode_close(ni);
        pthread_mutex_unlock(&handle->lock);
        return err;
    }
    s64 written = ntfs_attr_pwrite(na, offset, length, src);
    int err = (written < 0) ? (errno ? -errno : -EIO) : 0;
    if (written > 0) {
        ntfs_inode_update_times(ni, NTFS_UPDATE_MCTIME);
    }
    ntfs_attr_close(na);
    ntfs_inode_close(ni);
    ntfs_device_sync(handle->dev);
    pthread_mutex_unlock(&handle->lock);
    return err < 0 ? err : (int64_t)written;
}

int nova_ntfs_truncate_file(NovaNtfsVolume *handle, const char *path, int64_t new_size) {
    if (!handle || !handle->vol || !path || new_size < 0) return -EINVAL;
    int prc = validate_virtual_path(path);
    if (prc != 0) return prc;
    pthread_mutex_lock(&handle->lock);
    if (NVolReadOnly(handle->vol)) {
        pthread_mutex_unlock(&handle->lock);
        return -EROFS;
    }
    ntfs_inode *ni = ntfs_pathname_to_inode(handle->vol, NULL, path);
    if (!ni) {
        int err = errno ? -errno : -ENOENT;
        pthread_mutex_unlock(&handle->lock);
        return err;
    }
    ntfs_attr *na = ntfs_attr_open(ni, AT_DATA, AT_UNNAMED, 0);
    if (!na) {
        int err = errno ? -errno : -EIO;
        ntfs_inode_close(ni);
        pthread_mutex_unlock(&handle->lock);
        return err;
    }
    int rc = ntfs_attr_truncate(na, new_size);
    int err = (rc < 0) ? (errno ? -errno : -EIO) : 0;
    if (err == 0) ntfs_inode_update_times(ni, NTFS_UPDATE_MCTIME);
    ntfs_attr_close(na);
    ntfs_inode_close(ni);
    ntfs_device_sync(handle->dev);
    pthread_mutex_unlock(&handle->lock);
    return err;
}

int nova_ntfs_set_mtime(NovaNtfsVolume *handle, const char *path, int64_t modified_ms) {
    if (!handle || !handle->vol || !path || modified_ms <= 0) return -EINVAL;
    int prc = validate_virtual_path(path);
    if (prc != 0) return prc;
    pthread_mutex_lock(&handle->lock);
    if (NVolReadOnly(handle->vol)) {
        pthread_mutex_unlock(&handle->lock);
        return -EROFS;
    }
    ntfs_inode *ni = ntfs_pathname_to_inode(handle->vol, NULL, path);
    if (!ni) {
        int err = errno ? -errno : -ENOENT;
        pthread_mutex_unlock(&handle->lock);
        return err;
    }
    struct timespec ts;
    ts.tv_sec = (time_t)(modified_ms / 1000LL);
    ts.tv_nsec = (long)((modified_ms % 1000LL) * 1000000LL);
    ni->last_data_change_time = timespec2ntfs(ts);
    ni->last_mft_change_time = ntfs_current_time();
    NInoFileNameSetDirty(ni);
    NInoSetDirty(ni);
    int rc = ntfs_inode_close(ni);
    int err = rc != 0 ? (errno ? -errno : -EIO) : 0;
    ntfs_device_sync(handle->dev);
    pthread_mutex_unlock(&handle->lock);
    return err;
}

static int split_parent_and_name(const char *path, char *parent_out, size_t parent_sz, char *name_out, size_t name_sz) {
    if (!path || path[0] != '/' || strcmp(path, "/") == 0) return -EINVAL;
    const char *slash = strrchr(path, '/');
    if (!slash || slash[1] == '\0') return -EINVAL;
    snprintf(name_out, name_sz, "%s", slash + 1);
    if (slash == path) {
        snprintf(parent_out, parent_sz, "/");
    } else {
        size_t len = (size_t)(slash - path);
        if (len >= parent_sz) return -ENAMETOOLONG;
        memcpy(parent_out, path, len);
        parent_out[len] = '\0';
    }
    return 0;
}

int nova_ntfs_rename_or_move(NovaNtfsVolume *handle, const char *src_path,
        const char *dst_parent_path, const char *new_name) {
    if (!handle || !handle->vol || !src_path || !dst_parent_path || !new_name) return -EINVAL;
    int sprc = validate_virtual_path(src_path);
    if (sprc != 0) return sprc;
    int dprc = validate_virtual_path(dst_parent_path);
    if (dprc != 0) return dprc;
    int vrc = validate_entry_name(new_name);
    if (vrc != 0) return vrc;

    char dst_full[2048];
    if (build_child_path_checked(dst_parent_path, new_name, dst_full, sizeof(dst_full)) != 0) {
        return -ENAMETOOLONG;
    }
    if (strcmp(src_path, dst_full) == 0) return 0;

    size_t src_len = strlen(src_path);
    if (strncmp(dst_parent_path, src_path, src_len) == 0 &&
        (dst_parent_path[src_len] == '\0' || dst_parent_path[src_len] == '/')) {
        return -EINVAL;
    }

    pthread_mutex_lock(&handle->lock);
    if (NVolReadOnly(handle->vol)) {
        pthread_mutex_unlock(&handle->lock);
        return -EROFS;
    }

    /* Fail upfront if target name already exists. */
    ntfs_inode *existing = ntfs_pathname_to_inode(handle->vol, NULL, dst_full);
    if (existing) {
        ntfs_inode_close(existing);
        pthread_mutex_unlock(&handle->lock);
        return -EEXIST;
    }

    char src_parent[1024];
    char src_name[512];
    if (split_parent_and_name(src_path, src_parent, sizeof(src_parent), src_name, sizeof(src_name)) != 0) {
        pthread_mutex_unlock(&handle->lock);
        return -EINVAL;
    }

    ntfs_inode *src_ni = ntfs_pathname_to_inode(handle->vol, NULL, src_path);
    if (!src_ni) {
        int err = errno ? -errno : -ENOENT;
        pthread_mutex_unlock(&handle->lock);
        return err;
    }
    if (src_ni->mft_no < FILE_first_user) {
        ntfs_inode_close(src_ni);
        pthread_mutex_unlock(&handle->lock);
        return -EPERM;
    }

    ntfs_inode *dst_dir_ni = ntfs_pathname_to_inode(handle->vol, NULL, dst_parent_path);
    if (!dst_dir_ni) {
        int err = errno ? -errno : -ENOENT;
        ntfs_inode_close(src_ni);
        pthread_mutex_unlock(&handle->lock);
        return err;
    }

    ntfschar *new_uname = NULL;
    int new_ulen = ntfs_mbstoucs(new_name, &new_uname);
    if (new_ulen <= 0 || !new_uname || new_ulen > 255) {
        int err = (new_ulen > 255 || errno == ENAMETOOLONG)
                ? -ENAMETOOLONG
                : (errno ? -errno : -EINVAL);
        free(new_uname);
        ntfs_inode_close(dst_dir_ni);
        ntfs_inode_close(src_ni);
        pthread_mutex_unlock(&handle->lock);
        return err;
    }

    int err = 0;
    if (ntfs_link(src_ni, dst_dir_ni, new_uname, (u8)new_ulen)) {
        err = errno ? -errno : -EIO;
        free(new_uname);
        ntfs_inode_close(dst_dir_ni);
        ntfs_inode_close(src_ni);
        pthread_mutex_unlock(&handle->lock);
        return err;
    }
    free(new_uname);
    /* Must close dst_dir_ni before src_ni per libntfs-3g invariants. */
    ntfs_inode_close(dst_dir_ni);
    ntfs_inode_close(src_ni);

    /* Unlink original link. */
    ntfs_inode *old_ni = ntfs_pathname_to_inode(handle->vol, NULL, src_path);
    ntfs_inode *old_dir_ni = ntfs_pathname_to_inode(handle->vol, NULL, src_parent);
    ntfschar *old_uname = NULL;
    int old_ulen = ntfs_mbstoucs(src_name, &old_uname);
    if (!old_ni || !old_dir_ni || old_ulen < 0) {
        if (old_ni) ntfs_inode_close(old_ni);
        if (old_dir_ni) ntfs_inode_close(old_dir_ni);
        free(old_uname);
        pthread_mutex_unlock(&handle->lock);
        return -EIO;
    }
    if (ntfs_delete(handle->vol, NULL, old_ni, old_dir_ni, old_uname, (u8)old_ulen)) {
        err = errno ? -errno : -EIO;
        /* ntfs_delete closes old_ni & old_dir_ni even on error. */
    }
    free(old_uname);
    ntfs_device_sync(handle->dev);
    pthread_mutex_unlock(&handle->lock);
    return err;
}

static int delete_recursive_unlocked(NovaNtfsVolume *handle, const char *path) {
    char parent[1024];
    char name[512];
    if (split_parent_and_name(path, parent, sizeof(parent), name, sizeof(name)) != 0) {
        return -EINVAL;
    }

    ntfs_inode *ni = ntfs_pathname_to_inode(handle->vol, NULL, path);
    if (!ni) return errno ? -errno : -ENOENT;
    if (ni->mft_no < FILE_first_user) {
        ntfs_inode_close(ni);
        return -EPERM;
    }

    if (ni->mrec->flags & MFT_RECORD_IS_DIRECTORY) {
        NovaNtfsDirList list = {0};
        DirCollectCtx ctx = {
            .handle = handle,
            .dir_path = path,
            .include_hidden = 1,
            .list = &list,
        };
        s64 pos = 0;
        ntfs_readdir(ni, &pos, &ctx, filldir_callback);
        ntfs_inode_close(ni);

        for (int i = 0; i < list.count; i++) {
            char child_path[2048];
            if (build_child_path_checked(path, list.items[i].name, child_path, sizeof(child_path)) != 0) {
                nova_ntfs_free_dir_list(&list);
                return -ENAMETOOLONG;
            }
            int rc = delete_recursive_unlocked(handle, child_path);
            if (rc != 0) {
                nova_ntfs_free_dir_list(&list);
                return rc;
            }
        }
        nova_ntfs_free_dir_list(&list);
        ni = ntfs_pathname_to_inode(handle->vol, NULL, path);
        if (!ni) return 0;
    }

    ntfs_inode *dir_ni = ntfs_pathname_to_inode(handle->vol, NULL, parent);
    if (!dir_ni || dir_ni->mft_no == FILE_Extend) {
        if (dir_ni) ntfs_inode_close(dir_ni);
        ntfs_inode_close(ni);
        return -EPERM;
    }

    ntfschar *uname = NULL;
    int ulen = ntfs_mbstoucs(name, &uname);
    if (ulen <= 0 || !uname || ulen > 255) {
        int err = (ulen > 255 || errno == ENAMETOOLONG)
                ? -ENAMETOOLONG
                : (errno ? -errno : -EINVAL);
        free(uname);
        ntfs_inode_close(dir_ni);
        ntfs_inode_close(ni);
        return err;
    }

    int err = 0;
    if (ntfs_delete(handle->vol, NULL, ni, dir_ni, uname, (u8)ulen)) {
        err = errno ? -errno : -EIO;
    }
    free(uname);
    return err;
}

int nova_ntfs_delete_recursive(NovaNtfsVolume *handle, const char *path) {
    if (!handle || !handle->vol || !path) return -EINVAL;
    int prc = validate_virtual_path(path);
    if (prc != 0) return prc;
    pthread_mutex_lock(&handle->lock);
    if (NVolReadOnly(handle->vol)) {
        pthread_mutex_unlock(&handle->lock);
        return -EROFS;
    }
    int rc = delete_recursive_unlocked(handle, path);
    ntfs_device_sync(handle->dev);
    pthread_mutex_unlock(&handle->lock);
    return rc;
}
