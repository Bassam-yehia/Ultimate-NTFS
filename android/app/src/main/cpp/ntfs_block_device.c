#include "ntfs_block_device.h"

#include <errno.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>

#ifndef _WIN32
#include <linux/fs.h>
#include <sys/ioctl.h>
#endif

#define NOVA_CACHE_SLOTS 128
#define NOVA_CACHE_BLOCK_SIZE 65536
#define NOVA_DIRECT_READ_MAX_BYTES 131072

typedef struct CacheEntry {
    int64_t block_index;
    uint64_t last_used;
    uint8_t valid;
    uint8_t *data;
} CacheEntry;

struct NovaBlockDevice {
    NovaBlockOps ops;
    int32_t io_block_size;
    int64_t cursor;
    uint64_t tick;
    CacheEntry cache[NOVA_CACHE_SLOTS];
};

static int32_t choose_io_block_size(int32_t sector_size) {
    if (sector_size <= 0) return NOVA_CACHE_BLOCK_SIZE;
    if (sector_size >= NOVA_CACHE_BLOCK_SIZE) return sector_size;
    return NOVA_CACHE_BLOCK_SIZE;
}

static CacheEntry *find_cache_slot(NovaBlockDevice *blk, int64_t block_index) {
    for (int i = 0; i < NOVA_CACHE_SLOTS; i++) {
        if (blk->cache[i].valid && blk->cache[i].block_index == block_index) {
            blk->cache[i].last_used = ++blk->tick;
            return &blk->cache[i];
        }
    }
    return NULL;
}

static CacheEntry *alloc_cache_slot(NovaBlockDevice *blk, int64_t block_index) {
    int victim = 0;
    uint64_t oldest = UINT64_MAX;
    for (int i = 0; i < NOVA_CACHE_SLOTS; i++) {
        if (!blk->cache[i].valid) {
            victim = i;
            break;
        }
        if (blk->cache[i].last_used < oldest) {
            oldest = blk->cache[i].last_used;
            victim = i;
        }
    }
    CacheEntry *entry = &blk->cache[victim];
    if (!entry->data) {
        entry->data = (uint8_t *)malloc((size_t)blk->io_block_size);
        if (!entry->data) return NULL;
    }
    entry->block_index = block_index;
    entry->last_used = ++blk->tick;
    entry->valid = 1;
    return entry;
}

static void invalidate_cache_range(NovaBlockDevice *blk, int64_t start_offset, int64_t length) {
    if (length <= 0) return;
    int64_t first_block = start_offset / blk->io_block_size;
    int64_t last_block = (start_offset + length - 1) / blk->io_block_size;
    for (int i = 0; i < NOVA_CACHE_SLOTS; i++) {
        if (blk->cache[i].valid &&
            blk->cache[i].block_index >= first_block &&
            blk->cache[i].block_index <= last_block) {
            blk->cache[i].valid = 0;
        }
    }
}

static int raw_read_aligned_block(NovaBlockDevice *blk, int64_t block_index, uint8_t *dst) {
    int64_t offset = block_index * (int64_t)blk->io_block_size;
    if (offset < 0 || offset >= blk->ops.total_bytes) {
        errno = EINVAL;
        return -1;
    }
    int64_t remaining = blk->ops.total_bytes - offset;
    int32_t to_read = remaining < blk->io_block_size ? (int32_t)remaining : blk->io_block_size;
    /* Ensure length is a multiple of physical sector size. */
    int32_t sec = blk->ops.sector_size > 0 ? blk->ops.sector_size : 512;
    if (to_read % sec != 0) {
        to_read = (to_read / sec) * sec;
    }
    if (to_read <= 0) {
        errno = EIO;
        return -1;
    }
    memset(dst, 0, (size_t)blk->io_block_size);
    if (blk->ops.read_fn(blk->ops.user_ctx, offset, to_read, dst) != 0) {
        errno = EIO;
        return -1;
    }
    return 0;
}

NovaBlockDevice *nova_block_device_create(const NovaBlockOps *ops) {
    if (!ops || !ops->read_fn || ops->total_bytes <= 0) {
        errno = EINVAL;
        return NULL;
    }
    NovaBlockDevice *blk = (NovaBlockDevice *)calloc(1, sizeof(NovaBlockDevice));
    if (!blk) {
        errno = ENOMEM;
        return NULL;
    }
    blk->ops = *ops;
    if (blk->ops.sector_size <= 0) blk->ops.sector_size = 512;
    blk->io_block_size = choose_io_block_size(blk->ops.sector_size);
    return blk;
}

void nova_block_device_destroy(NovaBlockDevice *blk) {
    if (!blk) return;
    for (int i = 0; i < NOVA_CACHE_SLOTS; i++) {
        free(blk->cache[i].data);
        blk->cache[i].data = NULL;
    }
    free(blk);
}

static int nova_dev_open(struct ntfs_device *dev, int flags) {
    (void)flags;
    if (!dev || !dev->d_private) {
        errno = EINVAL;
        return -1;
    }
    NDevSetOpen(dev);
    NDevSetBlock(dev);
    return 0;
}

static int nova_dev_close(struct ntfs_device *dev) {
    if (!dev) {
        errno = EINVAL;
        return -1;
    }
    NovaBlockDevice *blk = (NovaBlockDevice *)dev->d_private;
    if (blk && blk->ops.sync_fn) {
        blk->ops.sync_fn(blk->ops.user_ctx);
    }
    NDevClearOpen(dev);
    return 0;
}

static s64 nova_dev_seek(struct ntfs_device *dev, s64 offset, int whence) {
    if (!dev || !dev->d_private) {
        errno = EINVAL;
        return -1;
    }
    NovaBlockDevice *blk = (NovaBlockDevice *)dev->d_private;
    s64 target = 0;
    switch (whence) {
        case SEEK_SET:
            target = offset;
            break;
        case SEEK_CUR:
            target = blk->cursor + offset;
            break;
        case SEEK_END:
            target = blk->ops.total_bytes + offset;
            break;
        default:
            errno = EINVAL;
            return -1;
    }
    if (target < 0 || target > blk->ops.total_bytes) {
        errno = EINVAL;
        return -1;
    }
    blk->cursor = target;
    return target;
}

static s64 nova_dev_pread(struct ntfs_device *dev, void *buf, s64 count, s64 offset) {
    if (!dev || !dev->d_private || !buf || count < 0 || offset < 0) {
        errno = EINVAL;
        return -1;
    }
    NovaBlockDevice *blk = (NovaBlockDevice *)dev->d_private;
    if (offset >= blk->ops.total_bytes) return 0;
    if (offset + count > blk->ops.total_bytes) {
        count = blk->ops.total_bytes - offset;
    }

    uint8_t *out = (uint8_t *)buf;
    int32_t sec = blk->ops.sector_size > 0 ? blk->ops.sector_size : 512;
    s64 done = 0;
    while (done < count) {
        int64_t pos = offset + done;
        int64_t block_idx = pos / blk->io_block_size;
        int32_t in_block = (int32_t)(pos % blk->io_block_size);
        s64 remaining_req = count - done;

        CacheEntry *slot = find_cache_slot(blk, block_idx);
        if (!slot && in_block == 0 && remaining_req >= blk->io_block_size * 2) {
            /* Coalesce sequential uncached multi-block reads (e.g. $Bitmap scan / large file reads)
             * into larger USB SCSI transfers without thrashing the MFT/directory metadata cache. */
            int32_t span = remaining_req > NOVA_DIRECT_READ_MAX_BYTES
                    ? NOVA_DIRECT_READ_MAX_BYTES
                    : (int32_t)((remaining_req / blk->io_block_size) * blk->io_block_size);
            int32_t next_blocks = span / blk->io_block_size;
            int32_t uncached_blocks = 0;
            for (int32_t b = 0; b < next_blocks; b++) {
                if (find_cache_slot(blk, block_idx + b) != NULL) break;
                uncached_blocks++;
            }
            if (uncached_blocks >= 2) {
                int64_t disk_rem = blk->ops.total_bytes - pos;
                int32_t to_read = uncached_blocks * blk->io_block_size;
                if (to_read > disk_rem) {
                    to_read = (int32_t)((disk_rem / sec) * sec);
                }
                if (to_read >= sec) {
                    if (blk->ops.read_fn(blk->ops.user_ctx, pos, to_read, out + done) != 0) {
                        errno = EIO;
                        return -1;
                    }
                    done += to_read;
                    continue;
                }
            }
        }

        int32_t chunk = (int32_t)remaining_req;
        int32_t avail = blk->io_block_size - in_block;
        if (chunk > avail) chunk = avail;

        if (!slot) {
            slot = alloc_cache_slot(blk, block_idx);
            if (!slot) {
                errno = ENOMEM;
                return -1;
            }
            if (raw_read_aligned_block(blk, block_idx, slot->data) != 0) {
                slot->valid = 0;
                return -1;
            }
        }
        memcpy(out + done, slot->data + in_block, (size_t)chunk);
        done += chunk;
    }
    return done;
}

static s64 nova_dev_pwrite(struct ntfs_device *dev, const void *buf, s64 count, s64 offset) {
    if (!dev || !dev->d_private || !buf || count < 0 || offset < 0) {
        errno = EINVAL;
        return -1;
    }
    NovaBlockDevice *blk = (NovaBlockDevice *)dev->d_private;
    if (!blk->ops.write_fn) {
        errno = EROFS;
        return -1;
    }
    if (offset + count > blk->ops.total_bytes) {
        errno = ENOSPC;
        return -1;
    }

    const uint8_t *in = (const uint8_t *)buf;
    int32_t sec = blk->ops.sector_size > 0 ? blk->ops.sector_size : 512;
    s64 done = 0;

    /* Align writes to sector boundaries using read-modify-write for partial head/tail sectors. */
    while (done < count) {
        int64_t pos = offset + done;
        int32_t mod = (int32_t)(pos % sec);
        int64_t rem = count - done;

        if (mod == 0 && rem >= sec) {
            int32_t max_bulk = 256 * 1024;
            int32_t aligned_len = rem > max_bulk ? max_bulk : (int32_t)((rem / sec) * sec);
            if (blk->ops.write_fn(blk->ops.user_ctx, pos, aligned_len, in + done) != 0) {
                errno = EIO;
                return -1;
            }
            invalidate_cache_range(blk, pos, aligned_len);
            done += aligned_len;
        } else {
            int64_t sec_start = pos - mod;
            uint8_t *tmp = (uint8_t *)malloc((size_t)sec);
            if (!tmp) {
                errno = ENOMEM;
                return -1;
            }
            if (nova_dev_pread(dev, tmp, sec, sec_start) != sec) {
                free(tmp);
                return -1;
            }
            int32_t copy_len = sec - mod;
            if (copy_len > rem) copy_len = (int32_t)rem;
            memcpy(tmp + mod, in + done, (size_t)copy_len);
            if (blk->ops.write_fn(blk->ops.user_ctx, sec_start, sec, tmp) != 0) {
                free(tmp);
                errno = EIO;
                return -1;
            }
            free(tmp);
            invalidate_cache_range(blk, sec_start, sec);
            done += copy_len;
        }
    }

    NDevSetDirty(dev);
    return done;
}

static s64 nova_dev_read(struct ntfs_device *dev, void *buf, s64 count) {
    NovaBlockDevice *blk = (NovaBlockDevice *)dev->d_private;
    s64 r = nova_dev_pread(dev, buf, count, blk->cursor);
    if (r > 0) blk->cursor += r;
    return r;
}

static s64 nova_dev_write(struct ntfs_device *dev, const void *buf, s64 count) {
    NovaBlockDevice *blk = (NovaBlockDevice *)dev->d_private;
    s64 w = nova_dev_pwrite(dev, buf, count, blk->cursor);
    if (w > 0) blk->cursor += w;
    return w;
}

static int nova_dev_sync(struct ntfs_device *dev) {
    if (!dev || !dev->d_private) {
        errno = EINVAL;
        return -1;
    }
    NovaBlockDevice *blk = (NovaBlockDevice *)dev->d_private;
    if (blk->ops.sync_fn) {
        if (blk->ops.sync_fn(blk->ops.user_ctx) != 0) {
            errno = EIO;
            return -1;
        }
    }
    NDevClearDirty(dev);
    return 0;
}

static int nova_dev_stat(struct ntfs_device *dev, struct stat *buf) {
    if (!dev || !dev->d_private || !buf) {
        errno = EINVAL;
        return -1;
    }
    NovaBlockDevice *blk = (NovaBlockDevice *)dev->d_private;
    memset(buf, 0, sizeof(*buf));
    buf->st_mode = S_IFBLK | 0600;
    buf->st_size = blk->ops.total_bytes;
    return 0;
}

static int nova_dev_ioctl(struct ntfs_device *dev, unsigned long request, void *argp) {
    if (!dev || !dev->d_private) {
        errno = EINVAL;
        return -1;
    }
    NovaBlockDevice *blk = (NovaBlockDevice *)dev->d_private;
#ifdef BLKGETSIZE64
    if (request == BLKGETSIZE64 && argp) {
        *(uint64_t *)argp = (uint64_t)blk->ops.total_bytes;
        return 0;
    }
#endif
#ifdef BLKGETSIZE
    if (request == BLKGETSIZE && argp) {
        *(unsigned long *)argp = (unsigned long)(blk->ops.total_bytes / 512);
        return 0;
    }
#endif
#ifdef BLKSSZGET
    if (request == BLKSSZGET && argp) {
        *(int *)argp = (int)blk->ops.sector_size;
        return 0;
    }
#endif
#ifdef BLKBSZSET
    if (request == BLKBSZSET && argp) {
        return 0;
    }
#endif
    errno = ENOTTY;
    return -1;
}

static struct ntfs_device_operations nova_ntfs_dops = {
    .open = nova_dev_open,
    .close = nova_dev_close,
    .seek = nova_dev_seek,
    .read = nova_dev_read,
    .write = nova_dev_write,
    .pread = nova_dev_pread,
    .pwrite = nova_dev_pwrite,
    .sync = nova_dev_sync,
    .stat = nova_dev_stat,
    .ioctl = nova_dev_ioctl,
};

struct ntfs_device *nova_alloc_ntfs_device(NovaBlockDevice *blk, const char *name) {
    return ntfs_device_alloc(name ? name : "usb_ntfs", 0, &nova_ntfs_dops, blk);
}
