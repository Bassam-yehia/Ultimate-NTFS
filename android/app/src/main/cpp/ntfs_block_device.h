#ifndef NOVAFILES_NTFS_BLOCK_DEVICE_H
#define NOVAFILES_NTFS_BLOCK_DEVICE_H

#include <stdint.h>
#include <stddef.h>
#include "ntfs-3g/device.h"

#ifdef __cplusplus
extern "C" {
#endif

typedef int (*NovaBlockReadFn)(void *ctx, int64_t byte_offset, int32_t length, uint8_t *dst);
typedef int (*NovaBlockWriteFn)(void *ctx, int64_t byte_offset, int32_t length, const uint8_t *src);
typedef int (*NovaBlockSyncFn)(void *ctx);

typedef struct NovaBlockOps {
    void *user_ctx;
    int32_t sector_size;
    int64_t total_bytes;
    NovaBlockReadFn read_fn;
    NovaBlockWriteFn write_fn;
    NovaBlockSyncFn sync_fn;
} NovaBlockOps;

typedef struct NovaBlockDevice NovaBlockDevice;

NovaBlockDevice *nova_block_device_create(const NovaBlockOps *ops);
void nova_block_device_destroy(NovaBlockDevice *blk);
struct ntfs_device *nova_alloc_ntfs_device(NovaBlockDevice *blk, const char *name);

#ifdef __cplusplus
}
#endif

#endif /* NOVAFILES_NTFS_BLOCK_DEVICE_H */
