#include <assert.h>
#include <errno.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "ntfs_volume_engine.h"
#include "ntfs-3g/attrib.h"
#include "ntfs-3g/inode.h"
#include "ntfs-3g/layout.h"
#include "ntfs-3g/logfile.h"
#include "ntfs-3g/logging.h"
#include "ntfs-3g/mst.h"
#include "ntfs-3g/volume.h"

typedef struct FileDiskCtx {
    FILE *fp;
    int64_t size_bytes;
} FileDiskCtx;

static int img_read(void *ctx_ptr, int64_t byte_offset, int32_t length, uint8_t *dst) {
    FileDiskCtx *ctx = (FileDiskCtx *)ctx_ptr;
    if (byte_offset < 0 || byte_offset + length > ctx->size_bytes) return -1;
    if (_fseeki64(ctx->fp, byte_offset, SEEK_SET) != 0) return -1;
    size_t r = fread(dst, 1, (size_t)length, ctx->fp);
    return (r == (size_t)length) ? 0 : -1;
}

static int img_write(void *ctx_ptr, int64_t byte_offset, int32_t length, const uint8_t *src) {
    FileDiskCtx *ctx = (FileDiskCtx *)ctx_ptr;
    if (byte_offset < 0 || byte_offset + length > ctx->size_bytes) return -1;
    if (_fseeki64(ctx->fp, byte_offset, SEEK_SET) != 0) return -1;
    size_t w = fwrite(src, 1, (size_t)length, ctx->fp);
    return (w == (size_t)length) ? 0 : -1;
}

static int img_sync(void *ctx_ptr) {
    FileDiskCtx *ctx = (FileDiskCtx *)ctx_ptr;
    return fflush(ctx->fp) == 0 ? 0 : -1;
}

typedef struct MemDiskCtx {
    uint8_t *buf;
    int64_t size_bytes;
} MemDiskCtx;

static int mem_read(void *ctx_ptr, int64_t byte_offset, int32_t length, uint8_t *dst) {
    MemDiskCtx *ctx = (MemDiskCtx *)ctx_ptr;
    if (byte_offset < 0 || byte_offset + length > ctx->size_bytes) return -1;
    memcpy(dst, ctx->buf + byte_offset, (size_t)length);
    return 0;
}

static int mem_write(void *ctx_ptr, int64_t byte_offset, int32_t length, const uint8_t *src) {
    MemDiskCtx *ctx = (MemDiskCtx *)ctx_ptr;
    if (byte_offset < 0 || byte_offset + length > ctx->size_bytes) return -1;
    memcpy(ctx->buf + byte_offset, src, (size_t)length);
    return 0;
}

static int mem_sync(void *ctx_ptr) {
    (void)ctx_ptr;
    return 0;
}

static void init_mem_ops(NovaBlockOps *ops, MemDiskCtx *ctx) {
    ops->user_ctx = ctx;
    ops->sector_size = 512;
    ops->total_bytes = ctx->size_bytes;
    ops->read_fn = mem_read;
    ops->write_fn = mem_write;
    ops->sync_fn = mem_sync;
}

static void stamp_logfile_v2(const NovaBlockOps *ops, int clean) {
    NovaBlockDevice *blk = nova_block_device_create(ops);
    assert(blk != NULL);
    struct ntfs_device *dev = nova_alloc_ntfs_device(blk, "stamp_log");
    assert(dev != NULL);
    ntfs_volume *v = ntfs_device_mount(dev, 0);
    assert(v != NULL);

    ntfs_inode *ni = ntfs_inode_open(v, FILE_LogFile);
    assert(ni != NULL);
    ntfs_attr *na = ntfs_attr_open(ni, AT_DATA, AT_UNNAMED, 0);
    assert(na != NULL);

    const uint32_t page_sz = 4096;
    uint8_t *page = (uint8_t *)calloc(1, page_sz);
    assert(page != NULL);

    RESTART_PAGE_HEADER *rp = (RESTART_PAGE_HEADER *)page;
    memcpy(&rp->magic, "RSTR", 4);
    u16 usa_count = (u16)(1 + (page_sz >> NTFS_BLOCK_SIZE_BITS));
    u16 usa_ofs = (u16)sizeof(RESTART_PAGE_HEADER);
    u16 ra_ofs = (u16)((usa_ofs + usa_count * sizeof(u16) + 7) & ~7);
    rp->usa_ofs = cpu_to_le16(usa_ofs);
    rp->usa_count = cpu_to_le16(usa_count);
    rp->chkdsk_lsn = cpu_to_sle64(0);
    rp->system_page_size = cpu_to_le32(page_sz);
    rp->log_page_size = cpu_to_le32(page_sz);
    rp->restart_area_offset = cpu_to_le16(ra_ofs);
    rp->minor_ver = cpu_to_sle16(0);
    rp->major_ver = cpu_to_sle16(2);

    RESTART_AREA *ra = (RESTART_AREA *)(page + ra_ofs);
    ra->current_lsn = cpu_to_sle64(0);
    ra->log_clients = cpu_to_le16(1);
    ra->client_free_list = LOGFILE_NO_CLIENT;
    ra->client_in_use_list = cpu_to_le16(0);
    ra->flags = clean ? RESTART_VOLUME_IS_CLEAN : const_cpu_to_le16(0);
    /* Calculate seq_number_bits matching logfile.c line 244 */
    u64 fs_sz = (u64)na->data_size & ~(u64)(page_sz - 1);
    u64 tmp = fs_sz;
    u32 bits = 0;
    while (tmp) {
        tmp >>= 1;
        bits++;
    }
    ra->seq_number_bits = cpu_to_le32(67 - bits);
    u16 ca_ofs = (u16)((sizeof(RESTART_AREA) + 7) & ~7);
    ra->client_array_offset = cpu_to_le16(ca_ofs);
    ra->restart_area_length = cpu_to_le16(ca_ofs + (u16)sizeof(LOG_CLIENT_RECORD));
    ra->file_size = cpu_to_sle64((s64)fs_sz);
    ra->log_record_header_length = cpu_to_le16(48);
    ra->log_page_data_offset = cpu_to_le16(64);
    ra->restart_log_open_count = cpu_to_le32(1);

    LOG_CLIENT_RECORD *cr = (LOG_CLIENT_RECORD *)((uint8_t *)ra + ca_ofs);
    cr->prev_client = LOGFILE_NO_CLIENT;
    cr->next_client = LOGFILE_NO_CLIENT;
    cr->client_name_length = cpu_to_le32(8);
    cr->client_name[0] = const_cpu_to_le16('N');
    cr->client_name[1] = const_cpu_to_le16('T');
    cr->client_name[2] = const_cpu_to_le16('F');
    cr->client_name[3] = const_cpu_to_le16('S');

    assert(ntfs_mst_pre_write_fixup((NTFS_RECORD *)page, page_sz) == 0);
    assert(ntfs_attr_pwrite(na, 0, (s64)page_sz, page) == (s64)page_sz);
    assert(ntfs_attr_pwrite(na, (s64)page_sz, (s64)page_sz, page) == (s64)page_sz);

    free(page);
    ntfs_attr_close(na);
    ntfs_inode_close(ni);
    assert(ntfs_umount(v, FALSE) == 0);
    nova_block_device_destroy(blk);
}

int main(int argc, char **argv) {
    if (argc < 2) {
        fprintf(stderr, "Usage: %s <ntfs_image_path>\n", argv[0]);
        return 2;
    }

    FILE *fp = fopen(argv[1], "r+b");
    assert(fp != NULL);
    _fseeki64(fp, 0, SEEK_END);
    int64_t img_size = _ftelli64(fp);
    assert(img_size > 1024 * 1024);

    FileDiskCtx disk = { .fp = fp, .size_bytes = img_size };
    NovaBlockOps ops = {
        .user_ctx = &disk,
        .sector_size = 512,
        .total_bytes = img_size,
        .read_fn = img_read,
        .write_fn = img_write,
        .sync_fn = img_sync,
    };

    NovaNtfsMountInfo info;
    ntfs_log_set_flags(NTFS_LOG_FLAG_FUNCTION | NTFS_LOG_FLAG_LINE);
    ntfs_log_set_levels(NTFS_LOG_LEVEL_ERROR | NTFS_LOG_LEVEL_PERROR | NTFS_LOG_LEVEL_WARNING | NTFS_LOG_LEVEL_CRITICAL | NTFS_LOG_LEVEL_TRACE);
    ntfs_log_set_handler(ntfs_log_handler_stderr);
    NovaNtfsVolume *vol = nova_ntfs_mount(&ops, 0, &info);
    assert(vol != NULL);
    assert(info.status == NOVA_MOUNT_OK);
    assert(info.is_read_only == 0);
    assert(info.total_bytes > 0);
    printf("Mounted NTFS image cleanly: label='%s', total=%lld, free=%lld\n",
           info.volume_label, (long long)info.total_bytes, (long long)info.free_bytes);

    /* 1. Create folder & nested folder */
    int rc_mkdir = nova_ntfs_create_dir(vol, "/", "Docs", NULL);
    if (rc_mkdir != 0) {
        fprintf(stderr, "nova_ntfs_create_dir returned %d\n", rc_mkdir);
    }
    assert(rc_mkdir == 0);
    assert(nova_ntfs_create_dir(vol, "/Docs", "Nested", NULL) == 0);

    /* 2. Create Unicode file & write 256 KB multi-cluster payload */
    const char *unicode_name = "\xD8\xAA\xD9\x82\xD8\xB1\xD9\x8A\xD8\xB1_2026.txt"; /* تقرير_2026.txt */
    char unicode_path[256];
    snprintf(unicode_path, sizeof(unicode_path), "/Docs/%s", unicode_name);
    assert(nova_ntfs_create_file(vol, "/Docs", unicode_name, NULL) == 0);

    const int32_t payload_size = 256 * 1024 + 137;
    uint8_t *payload = (uint8_t *)malloc((size_t)payload_size);
    uint8_t *readback = (uint8_t *)malloc((size_t)payload_size);
    assert(payload != NULL && readback != NULL);
    for (int32_t i = 0; i < payload_size; i++) {
        payload[i] = (uint8_t)((i * 31 + 7) & 0xFF);
    }

    int64_t written = nova_ntfs_write_file(vol, unicode_path, 0, payload_size, payload);
    assert(written == payload_size);

    int64_t got = nova_ntfs_read_file(vol, unicode_path, 0, payload_size, readback);
    assert(got == payload_size);
    assert(memcmp(payload, readback, (size_t)payload_size) == 0);

    /* 3. Stat & Rename/Move across folders */
    NovaNtfsEntry st;
    assert(nova_ntfs_stat(vol, unicode_path, &st) == 0);
    assert(st.size_bytes == payload_size);
    assert(st.is_directory == 0);

    assert(nova_ntfs_rename_or_move(vol, unicode_path, "/Docs/Nested", "moved.bin") == 0);
    assert(nova_ntfs_stat(vol, unicode_path, &st) != 0);
    assert(nova_ntfs_stat(vol, "/Docs/Nested/moved.bin", &st) == 0);
    assert(st.size_bytes == payload_size);

    /* 4. Truncate & verify new size */
    assert(nova_ntfs_truncate_file(vol, "/Docs/Nested/moved.bin", 1024) == 0);
    assert(nova_ntfs_stat(vol, "/Docs/Nested/moved.bin", &st) == 0);
    assert(st.size_bytes == 1024);

    /* 5. List root directory & verify no duplicate DOS 8.3 entries */
    NovaNtfsDirList list = {0};
    assert(nova_ntfs_list_dir(vol, "/", 0, &list) == 0);
    assert(list.count == 1);
    assert(strcmp(list.items[0].name, "Docs") == 0);
    nova_ntfs_free_dir_list(&list);

    /* 5b. Directory rename (non-empty) & cycle guard */
    assert(nova_ntfs_rename_or_move(vol, "/Docs", "/Docs/Nested", "Cycle") != 0);
    assert(nova_ntfs_rename_or_move(vol, "/Docs", "/", "RenamedDocs") == 0);
    assert(nova_ntfs_stat(vol, "/RenamedDocs/Nested/moved.bin", &st) == 0);
    assert(st.size_bytes == 1024);

    /* 6. Preserve explicit mtime across sync, unmount, and remount */
    const int64_t expected_mtime_ms = 1700000000000LL;
    assert(nova_ntfs_set_mtime(vol, "/RenamedDocs/Nested/moved.bin", expected_mtime_ms) == 0);
    assert(nova_ntfs_sync(vol) == 0);
    assert(nova_ntfs_unmount(vol) == 0);

    vol = nova_ntfs_mount(&ops, 0, &info);
    assert(vol != NULL);
    assert(info.status == NOVA_MOUNT_OK);
    assert(info.health_code == NOVA_HEALTH_HEALTHY);
    assert(nova_ntfs_stat(vol, "/RenamedDocs/Nested/moved.bin", &st) == 0);
    assert(st.size_bytes == 1024);
    assert(st.modified_ms == expected_mtime_ms);

    /* 7. Recursive delete & clean unmount */
    assert(nova_ntfs_delete_recursive(vol, "/RenamedDocs") == 0);
    assert(nova_ntfs_list_dir(vol, "/", 0, &list) == 0);
    assert(list.count == 0);
    nova_ntfs_free_dir_list(&list);
    assert(nova_ntfs_sync(vol) == 0);
    assert(nova_ntfs_unmount(vol) == 0);

    /* 8. Snapshot clean disk image into RAM for failure-mode safety tests */
    uint8_t *base_img = (uint8_t *)malloc((size_t)img_size);
    uint8_t *work_img = (uint8_t *)malloc((size_t)img_size);
    assert(base_img != NULL && work_img != NULL);
    rewind(fp);
    assert(fread(base_img, 1, (size_t)img_size, fp) == (size_t)img_size);
    fclose(fp);

    MemDiskCtx mem_disk = { .buf = work_img, .size_bytes = img_size };
    NovaBlockOps mem_ops;
    init_mem_ops(&mem_ops, &mem_disk);

    /* 8a. Windows $LogFile v2.0 CLEAN must mount Read/Write */
    memcpy(work_img, base_img, (size_t)img_size);
    stamp_logfile_v2(&mem_ops, 1);
    vol = nova_ntfs_mount(&mem_ops, 0, &info);
    assert(vol != NULL);
    assert(info.status == NOVA_MOUNT_OK);
    assert(info.health_code == NOVA_HEALTH_HEALTHY);
    assert(info.is_read_only == 0);
    assert(nova_ntfs_create_file(vol, "/", "win11_clean.txt", NULL) == 0);
    assert(nova_ntfs_unmount(vol) == 0);
    printf("PASSED: Windows $LogFile v2.0 clean eject -> Read/Write\n");

    /* 8b. Windows $LogFile v2.0 UNCLEAN must mount Read-Only and reject writes */
    memcpy(work_img, base_img, (size_t)img_size);
    stamp_logfile_v2(&mem_ops, 0);
    vol = nova_ntfs_mount(&mem_ops, 1 /* ignored */, &info);
    assert(vol != NULL);
    assert(info.status == NOVA_MOUNT_READONLY_HIBERNATED);
    assert(info.health_code == NOVA_HEALTH_HIBERNATED_OR_CACHE);
    assert(info.is_read_only == 1);
    assert(nova_ntfs_create_file(vol, "/", "should_fail.txt", NULL) == -EROFS);
    assert(nova_ntfs_unmount(vol) == 0);
    printf("PASSED: Windows $LogFile v2.0 uncheckpointed -> strict Read-Only (-EROFS)\n");

    /* 8c. Hibernated hiberfil.sys ("hibr") must mount Read-Only and reject writes */
    memcpy(work_img, base_img, (size_t)img_size);
    vol = nova_ntfs_mount(&mem_ops, 0, &info);
    assert(vol != NULL && info.is_read_only == 0);
    assert(nova_ntfs_create_file(vol, "/", "hiberfil.sys", NULL) == 0);
    assert(nova_ntfs_write_file(vol, "/hiberfil.sys", 0, 4, (const uint8_t *)"hibr") == 4);
    assert(nova_ntfs_unmount(vol) == 0);

    vol = nova_ntfs_mount(&mem_ops, 1 /* ignored */, &info);
    assert(vol != NULL);
    assert(info.status == NOVA_MOUNT_READONLY_HIBERNATED);
    assert(info.health_code == NOVA_HEALTH_HIBERNATED_OR_CACHE);
    assert(info.is_read_only == 1);
    assert(nova_ntfs_create_dir(vol, "/", "Blocked", NULL) == -EROFS);
    assert(nova_ntfs_unmount(vol) == 0);
    printf("PASSED: Active hiberfil.sys -> strict Read-Only (-EROFS)\n");

    /* 8d. VOLUME_IS_DIRTY flag must force Read-Only even when force_rw=1 */
    memcpy(work_img, base_img, (size_t)img_size);
    {
        NovaBlockDevice *blk = nova_block_device_create(&mem_ops);
        assert(blk != NULL);
        struct ntfs_device *dev = nova_alloc_ntfs_device(blk, "dirty_vol");
        assert(dev != NULL);
        ntfs_volume *v = ntfs_device_mount(dev, 0);
        assert(v != NULL);
        assert(ntfs_volume_write_flags(v, v->flags | VOLUME_IS_DIRTY) == 0);
        assert(ntfs_umount(v, FALSE) == 0);
        nova_block_device_destroy(blk);
    }
    vol = nova_ntfs_mount(&mem_ops, 1 /* ignored */, &info);
    assert(vol != NULL);
    assert(info.status == NOVA_MOUNT_READONLY_DIRTY);
    assert(info.health_code == NOVA_HEALTH_DIRTY_VOLUME);
    assert(info.is_read_only == 1);
    assert(nova_ntfs_create_file(vol, "/", "blocked_dirty.txt", NULL) == -EROFS);
    assert(nova_ntfs_unmount(vol) == 0);
    printf("PASSED: VOLUME_IS_DIRTY -> strict Read-Only (-EROFS)\n");

    free(base_img);
    free(work_img);
    free(payload);
    free(readback);
    printf("ALL REAL NTFS DISK IMAGE TESTS PASSED!\n");
    return 0;
}
