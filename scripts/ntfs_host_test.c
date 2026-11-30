#include <assert.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "ntfs_volume_engine.h"
#include "ntfs-3g/logging.h"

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

    /* 6. Unmount and remount to verify persistence on disk image */
    nova_ntfs_unmount(vol);
    vol = nova_ntfs_mount(&ops, 0, &info);
    assert(vol != NULL);
    assert(info.status == NOVA_MOUNT_OK);
    assert(nova_ntfs_stat(vol, "/RenamedDocs/Nested/moved.bin", &st) == 0);
    assert(st.size_bytes == 1024);

    /* 7. Recursive delete */
    assert(nova_ntfs_delete_recursive(vol, "/RenamedDocs") == 0);
    assert(nova_ntfs_list_dir(vol, "/", 0, &list) == 0);
    assert(list.count == 0);
    nova_ntfs_free_dir_list(&list);

    nova_ntfs_unmount(vol);
    free(payload);
    free(readback);
    fclose(fp);
    printf("ALL REAL NTFS DISK IMAGE TESTS PASSED!\n");
    return 0;
}
