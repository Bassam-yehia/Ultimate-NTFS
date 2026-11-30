#include "ntfs_volume_engine.h"

#include <android/log.h>
#include <errno.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>

#define LOG_TAG "NovaNtfsEngine"
#define LOGI(...) __android_log_print(ANDROID_LOG_INFO, LOG_TAG, __VA_ARGS__)
#define LOGW(...) __android_log_print(ANDROID_LOG_WARN, LOG_TAG, __VA_ARGS__)

#include "ntfs-3g/attrib.h"
#include "ntfs-3g/dir.h"
#include "ntfs-3g/inode.h"
#include "ntfs-3g/layout.h"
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

static void build_child_path(const char *parent, const char *name, char *out, size_t out_len) {
    if (!parent || strcmp(parent, "/") == 0 || parent[0] == '\0') {
        snprintf(out, out_len, "/%s", name);
    } else {
        size_t plen = strlen(parent);
        if (parent[plen - 1] == '/') {
            snprintf(out, out_len, "%s%s", parent, name);
        } else {
            snprintf(out, out_len, "%s/%s", parent, name);
        }
    }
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
    if (strchr(name, '/') || strchr(name, '\\')) return -EINVAL;
    return 0;
}

NovaNtfsVolume *nova_ntfs_mount(const NovaBlockOps *ops, int force_rw, NovaNtfsMountInfo *out_info) {
    if (!ops || !out_info) return NULL;
    memset(out_info, 0, sizeof(*out_info));
    out_info->status = NOVA_MOUNT_ERR_IO;

    struct timespec t0, t1;
    clock_gettime(CLOCK_MONOTONIC, &t0);

    NovaBlockDevice *blk = nova_block_device_create(ops);
    if (!blk) return NULL;

    struct ntfs_device *dev = nova_alloc_ntfs_device(blk, "usb_ntfs");
    if (!dev) {
        nova_block_device_destroy(blk);
        return NULL;
    }

    ntfs_mount_flags flags = force_rw ? NTFS_MNT_RECOVER : NTFS_MNT_MAY_RDONLY;
    ntfs_volume *vol = ntfs_device_mount(dev, flags);
    if (!vol) {
        if (errno == EINVAL) out_info->status = NOVA_MOUNT_ERR_NOT_NTFS;
        else if (errno == EIO) out_info->status = NOVA_MOUNT_ERR_CORRUPT;
        else out_info->status = NOVA_MOUNT_ERR_IO;
        LOGW("ntfs_device_mount failed (force_rw=%d, errno=%d: %s)", force_rw, errno, strerror(errno));
        ntfs_device_free(dev);
        nova_block_device_destroy(blk);
        return NULL;
    }

    /* Respect explicit VOLUME_IS_DIRTY flag from $Volume unless user forced recovery RW. */
    if (!force_rw && !NVolReadOnly(vol) && (vol->flags & VOLUME_IS_DIRTY)) {
        LOGW("$Volume VOLUME_IS_DIRTY flag set; forcing read-only safety mount");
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
    if (vol->vol_name && vol->vol_name[0] != '\0') {
        snprintf(out_info->volume_label, sizeof(out_info->volume_label), "%s", vol->vol_name);
    } else {
        snprintf(out_info->volume_label, sizeof(out_info->volume_label), "NTFS USB");
    }

    int hiber = 0;
    out_info->is_read_only = NVolReadOnly(vol) ? 1 : 0;
    if (out_info->is_read_only) {
        hiber = ntfs_volume_check_hiberfile(vol, 0);
        out_info->status = (hiber < 0)
                ? NOVA_MOUNT_READONLY_HIBERNATED
                : NOVA_MOUNT_READONLY_DIRTY;
    } else {
        out_info->status = NOVA_MOUNT_OK;
    }

    clock_gettime(CLOCK_MONOTONIC, &t1);
    long elapsed_ms = ((t1.tv_sec - t0.tv_sec) * 1000L) + ((t1.tv_nsec - t0.tv_nsec) / 1000000L);
    LOGI("Mounted NTFS '%s' in %ldms (ro=%d, status=%d, vol_flags=0x%x, hiber=%d, total=%lld, free=%lld)",
            out_info->volume_label, elapsed_ms, out_info->is_read_only, (int)out_info->status,
            (unsigned int)vol->flags, hiber, (long long)out_info->total_bytes, (long long)out_info->free_bytes);
    return handle;
}

void nova_ntfs_unmount(NovaNtfsVolume *handle) {
    if (!handle) return;
    pthread_mutex_lock(&handle->lock);
    if (handle->vol) {
        /* ntfs_umount internally calls ntfs_device_free(vol->dev). */
        ntfs_umount(handle->vol, FALSE);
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
    if (!handle || !handle->vol || !parent_path) return -EINVAL;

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
    if (ulen < 0 || !uname) {
        free(uname);
        ntfs_inode_close(dir_ni);
        pthread_mutex_unlock(&handle->lock);
        return -EINVAL;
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
    int vrc = validate_entry_name(new_name);
    if (vrc != 0) return vrc;

    char dst_full[2048];
    build_child_path(dst_parent_path, new_name, dst_full, sizeof(dst_full));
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
    if (new_ulen < 0 || !new_uname) {
        free(new_uname);
        ntfs_inode_close(dst_dir_ni);
        ntfs_inode_close(src_ni);
        pthread_mutex_unlock(&handle->lock);
        return -EINVAL;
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
            build_child_path(path, list.items[i].name, child_path, sizeof(child_path));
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
    if (ulen < 0 || !uname) {
        free(uname);
        ntfs_inode_close(dir_ni);
        ntfs_inode_close(ni);
        return -EINVAL;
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
