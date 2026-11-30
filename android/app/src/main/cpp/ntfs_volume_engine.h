#ifndef NOVAFILES_NTFS_VOLUME_ENGINE_H
#define NOVAFILES_NTFS_VOLUME_ENGINE_H

#include <stdint.h>
#include "ntfs_block_device.h"

#ifdef __cplusplus
extern "C" {
#endif

typedef enum NovaNtfsMountStatus {
    NOVA_MOUNT_OK = 0,
    NOVA_MOUNT_READONLY_DIRTY = 1,
    NOVA_MOUNT_READONLY_HIBERNATED = 2,
    NOVA_MOUNT_ERR_CORRUPT = -1,
    NOVA_MOUNT_ERR_IO = -2,
    NOVA_MOUNT_ERR_NOT_NTFS = -3,
} NovaNtfsMountStatus;

typedef enum NovaNtfsHealthCode {
    NOVA_HEALTH_HEALTHY = 0,
    NOVA_HEALTH_DIRTY_VOLUME = 1,
    NOVA_HEALTH_DIRTY_LOGFILE = 2,
    NOVA_HEALTH_HIBERNATED_OR_CACHE = 3,
    NOVA_HEALTH_CORRUPT = 4,
    NOVA_HEALTH_UNSUPPORTED = 5,
} NovaNtfsHealthCode;

typedef struct NovaNtfsVolume NovaNtfsVolume;

typedef struct NovaNtfsMountInfo {
    NovaNtfsMountStatus status;
    int32_t is_read_only;
    int64_t total_bytes;
    int64_t free_bytes;
    char volume_label[256];
    int32_t health_code;
    uint32_t volume_flags;
    char diagnostic[256];
} NovaNtfsMountInfo;

typedef struct NovaNtfsEntry {
    char name[512];
    int32_t is_directory;
    int32_t is_hidden;
    int32_t is_read_only;
    int64_t size_bytes;
    int64_t modified_ms;
} NovaNtfsEntry;

typedef struct NovaNtfsDirList {
    NovaNtfsEntry *items;
    int32_t count;
    int32_t capacity;
} NovaNtfsDirList;

NovaNtfsVolume *nova_ntfs_mount(const NovaBlockOps *ops, int force_rw, NovaNtfsMountInfo *out_info);
int nova_ntfs_unmount(NovaNtfsVolume *vol);
int nova_ntfs_sync(NovaNtfsVolume *vol);
int nova_ntfs_refresh_stats(NovaNtfsVolume *vol, int64_t *out_total, int64_t *out_free);

int nova_ntfs_list_dir(NovaNtfsVolume *vol, const char *path, int include_hidden, NovaNtfsDirList *out_list);
void nova_ntfs_free_dir_list(NovaNtfsDirList *list);

int nova_ntfs_stat(NovaNtfsVolume *vol, const char *path, NovaNtfsEntry *out_entry);
int nova_ntfs_create_dir(NovaNtfsVolume *vol, const char *parent_path, const char *name, NovaNtfsEntry *out_entry);
int nova_ntfs_create_file(NovaNtfsVolume *vol, const char *parent_path, const char *name, NovaNtfsEntry *out_entry);

int64_t nova_ntfs_read_file(NovaNtfsVolume *vol, const char *path, int64_t offset, int32_t length, uint8_t *dst);
int64_t nova_ntfs_write_file(NovaNtfsVolume *vol, const char *path, int64_t offset, int32_t length, const uint8_t *src);
int nova_ntfs_truncate_file(NovaNtfsVolume *vol, const char *path, int64_t new_size);
int nova_ntfs_set_mtime(NovaNtfsVolume *vol, const char *path, int64_t modified_ms);

int nova_ntfs_rename_or_move(NovaNtfsVolume *vol, const char *src_path, const char *dst_parent_path, const char *new_name);
int nova_ntfs_delete_recursive(NovaNtfsVolume *vol, const char *path);

#ifdef __cplusplus
}
#endif

#endif /* NOVAFILES_NTFS_VOLUME_ENGINE_H */
