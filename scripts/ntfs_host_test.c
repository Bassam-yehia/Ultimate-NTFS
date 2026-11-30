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

/* ---- FIPS 180-4 SHA-256 Implementation for Streaming Data Integrity ---- */
typedef struct Sha256Ctx {
    uint32_t state[8];
    uint64_t bitlen;
    uint8_t data[64];
    size_t datalen;
} Sha256Ctx;

#define ROTR32(a, b) (((a) >> (b)) | ((a) << (32 - (b))))

static const uint32_t SHA_K[64] = {
    0x428a2f98u,0x71374491u,0xb5c0fbcfu,0xe9b5dba5u,0x3956c25bu,0x59f111f1u,0x923f82a4u,0xab1c5ed5u,
    0xd807aa98u,0x12835b01u,0x243185beu,0x550c7dc3u,0x72be5d74u,0x80deb1feu,0x9bdc06a7u,0xc19bf174u,
    0xe49b69c1u,0xefbe4786u,0x0fc19dc6u,0x240ca1ccu,0x2de92c6fu,0x4a7484aau,0x5cb0a9dcu,0x76f988dau,
    0x983e5152u,0xa831c66du,0xb00327c8u,0xbf597fc7u,0xc6e00bf3u,0xd5a79147u,0x06ca6351u,0x14292967u,
    0x27b70a85u,0x2e1b2138u,0x4d2c6dfcu,0x53380d13u,0x650a7354u,0x766a0abbu,0x81c2c92eu,0x92722c85u,
    0xa2bfe8a1u,0xa81a664bu,0xc24b8b70u,0xc76c51a3u,0xd192e819u,0xd6990624u,0xf40e3585u,0x106aa070u,
    0x19a4c116u,0x1e376c08u,0x2748774cu,0x34b0bcb5u,0x391c0cb3u,0x4ed8aa4au,0x5b9cca4fu,0x682e6ff3u,
    0x748f82eeu,0x78a5636fu,0x84c87814u,0x8cc70208u,0x90befffau,0xa4506cebu,0xbef9a3f7u,0xc67178f2u
};

static void sha256_transform(Sha256Ctx *ctx, const uint8_t data[]) {
    uint32_t m[64];
    for (int i = 0, j = 0; i < 16; ++i, j += 4) {
        m[i] = ((uint32_t)data[j] << 24) | ((uint32_t)data[j + 1] << 16) |
               ((uint32_t)data[j + 2] << 8) | ((uint32_t)data[j + 3]);
    }
    for (int i = 16; i < 64; ++i) {
        uint32_t s0 = ROTR32(m[i - 15], 7) ^ ROTR32(m[i - 15], 18) ^ (m[i - 15] >> 3);
        uint32_t s1 = ROTR32(m[i - 2], 17) ^ ROTR32(m[i - 2], 19) ^ (m[i - 2] >> 10);
        m[i] = m[i - 16] + s0 + m[i - 7] + s1;
    }
    uint32_t a = ctx->state[0], b = ctx->state[1], c = ctx->state[2], d = ctx->state[3];
    uint32_t e = ctx->state[4], f = ctx->state[5], g = ctx->state[6], h = ctx->state[7];
    for (int i = 0; i < 64; ++i) {
        uint32_t S1 = ROTR32(e, 6) ^ ROTR32(e, 11) ^ ROTR32(e, 25);
        uint32_t ch = (e & f) ^ ((~e) & g);
        uint32_t t1 = h + S1 + ch + SHA_K[i] + m[i];
        uint32_t S0 = ROTR32(a, 2) ^ ROTR32(a, 13) ^ ROTR32(a, 22);
        uint32_t maj = (a & b) ^ (a & c) ^ (b & c);
        uint32_t t2 = S0 + maj;
        h = g; g = f; f = e; e = d + t1;
        d = c; c = b; b = a; a = t1 + t2;
    }
    ctx->state[0] += a; ctx->state[1] += b; ctx->state[2] += c; ctx->state[3] += d;
    ctx->state[4] += e; ctx->state[5] += f; ctx->state[6] += g; ctx->state[7] += h;
}

static void sha256_init(Sha256Ctx *ctx) {
    ctx->datalen = 0;
    ctx->bitlen = 0;
    ctx->state[0] = 0x6a09e667u; ctx->state[1] = 0xbb67ae85u;
    ctx->state[2] = 0x3c6ef372u; ctx->state[3] = 0xa54ff53au;
    ctx->state[4] = 0x510e527fu; ctx->state[5] = 0x9b05688cu;
    ctx->state[6] = 0x1f83d9abu; ctx->state[7] = 0x5be0cd19u;
}

static void sha256_update(Sha256Ctx *ctx, const uint8_t *data, size_t len) {
    for (size_t i = 0; i < len; ++i) {
        ctx->data[ctx->datalen++] = data[i];
        if (ctx->datalen == 64) {
            sha256_transform(ctx, ctx->data);
            ctx->bitlen += 512;
            ctx->datalen = 0;
        }
    }
}

static void sha256_final_hex(Sha256Ctx *ctx, char out_hex[65]) {
    size_t i = ctx->datalen;
    if (ctx->datalen < 56) {
        ctx->data[i++] = 0x80;
        while (i < 56) ctx->data[i++] = 0x00;
    } else {
        ctx->data[i++] = 0x80;
        while (i < 64) ctx->data[i++] = 0x00;
        sha256_transform(ctx, ctx->data);
        memset(ctx->data, 0, 56);
    }
    ctx->bitlen += (uint64_t)ctx->datalen * 8ULL;
    for (int j = 0; j < 8; j++) {
        ctx->data[63 - j] = (uint8_t)((ctx->bitlen >> (j * 8)) & 0xFF);
    }
    sha256_transform(ctx, ctx->data);
    for (int k = 0; k < 8; k++) {
        sprintf(out_hex + k * 8, "%08x", ctx->state[k]);
    }
    out_hex[64] = '\0';
}

static void stream_write_and_verify_sha256(
        const NovaBlockOps *ops, const char *filename, int64_t total_size) {
    NovaNtfsMountInfo info;
    NovaNtfsVolume *vol = nova_ntfs_mount(ops, 0, &info);
    assert(vol != NULL && info.is_read_only == 0);
    assert(nova_ntfs_create_file(vol, "/", filename, NULL) == 0);

    char path[256];
    snprintf(path, sizeof(path), "/%s", filename);

    const int32_t chunk_sz = 256 * 1024;
    uint8_t *buf = (uint8_t *)malloc((size_t)chunk_sz);
    assert(buf != NULL);

    Sha256Ctx wsha;
    sha256_init(&wsha);
    uint32_t prng = 0x13579BDFu ^ (uint32_t)(total_size & 0xFFFFFFFFULL);
    int64_t written_total = 0;
    while (written_total < total_size) {
        int32_t len = (total_size - written_total < chunk_sz)
                ? (int32_t)(total_size - written_total)
                : chunk_sz;
        for (int32_t i = 0; i < len; i++) {
            prng = prng * 1664525u + 1013904223u;
            buf[i] = (uint8_t)((prng >> 16) & 0xFF);
        }
        sha256_update(&wsha, buf, (size_t)len);
        int64_t w = nova_ntfs_write_file(vol, path, written_total, len, buf);
        assert(w == len);
        written_total += w;
    }
    char expected_hex[65];
    sha256_final_hex(&wsha, expected_hex);

    assert(nova_ntfs_sync(vol) == 0);
    assert(nova_ntfs_unmount(vol) == 0);

    /* Cold remount to drop all in-memory 64K block caches before read-back SHA-256 verification. */
    vol = nova_ntfs_mount(ops, 0, &info);
    assert(vol != NULL && info.status == NOVA_MOUNT_OK && info.health_code == NOVA_HEALTH_HEALTHY);
    NovaNtfsEntry st;
    assert(nova_ntfs_stat(vol, path, &st) == 0);
    assert(st.size_bytes == total_size);

    Sha256Ctx rsha;
    sha256_init(&rsha);
    int64_t read_total = 0;
    while (read_total < total_size) {
        int32_t len = (total_size - read_total < chunk_sz)
                ? (int32_t)(total_size - read_total)
                : chunk_sz;
        int64_t r = nova_ntfs_read_file(vol, path, read_total, len, buf);
        assert(r == len);
        sha256_update(&rsha, buf, (size_t)r);
        read_total += r;
    }
    char actual_hex[65];
    sha256_final_hex(&rsha, actual_hex);
    assert(strcmp(expected_hex, actual_hex) == 0);
    printf("PASSED SHA-256 (%lld bytes) '%s': %s\n",
           (long long)total_size, filename, actual_hex);

    assert(nova_ntfs_delete_recursive(vol, path) == 0);
    assert(nova_ntfs_sync(vol) == 0);
    assert(nova_ntfs_unmount(vol) == 0);
    free(buf);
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
        fprintf(stderr, "Usage: %s <ntfs_image_path> [--large]\n", argv[0]);
        return 2;
    }
    int large_mode = (argc >= 3 && strcmp(argv[2], "--large") == 0);

    /* 0. NIST FIPS 180-4 SHA-256 self-test */
    {
        Sha256Ctx s;
        char hex[65];
        sha256_init(&s);
        sha256_update(&s, (const uint8_t *)"abc", 3);
        sha256_final_hex(&s, hex);
        assert(strcmp(hex, "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad") == 0);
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

    ntfs_log_set_flags(NTFS_LOG_FLAG_FUNCTION | NTFS_LOG_FLAG_LINE);
    ntfs_log_set_levels(NTFS_LOG_LEVEL_ERROR | NTFS_LOG_LEVEL_PERROR | NTFS_LOG_LEVEL_WARNING | NTFS_LOG_LEVEL_CRITICAL);
    ntfs_log_set_handler(ntfs_log_handler_stderr);

    if (large_mode) {
        printf("Running LARGE NTFS image SHA-256 integrity suite (1 KB, 1 MB, 100 MB, 500 MB)...\n");
        stream_write_and_verify_sha256(&ops, "tier_1kb.bin", 1024LL);
        stream_write_and_verify_sha256(&ops, "tier_1mb.bin", 1024LL * 1024LL);
        stream_write_and_verify_sha256(&ops, "tier_100mb.bin", 100LL * 1024LL * 1024LL);
        stream_write_and_verify_sha256(&ops, "tier_500mb.bin", 500LL * 1024LL * 1024LL);
        fclose(fp);
        printf("ALL LARGE NTFS SHA-256 TESTS PASSED!\n");
        return 0;
    }

    NovaNtfsMountInfo info;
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
    /* Duplicate folder must fail cleanly with -EEXIST */
    assert(nova_ntfs_create_dir(vol, "/", "Docs", NULL) == -EEXIST);

    /* 1b. Security & boundary validation (traversal, illegal chars, length bounds) */
    assert(nova_ntfs_create_file(vol, "/Docs/..", "escape.txt", NULL) == -EINVAL);
    assert(nova_ntfs_stat(vol, "/Docs/../Docs", &((NovaNtfsEntry){0})) == -EINVAL);
    assert(nova_ntfs_list_dir(vol, "Docs", 0, &((NovaNtfsDirList){0})) == -EINVAL);
    assert(nova_ntfs_create_file(vol, "/Docs", "bad:ads", NULL) == -EINVAL);
    assert(nova_ntfs_create_file(vol, "/Docs", "bad<name>", NULL) == -EINVAL);
    assert(nova_ntfs_create_file(vol, "/Docs", "bad*glob?", NULL) == -EINVAL);
    assert(nova_ntfs_create_file(vol, "/Docs", "trailing.", NULL) == -EINVAL);
    assert(nova_ntfs_create_file(vol, "/Docs", "trailing ", NULL) == -EINVAL);
    assert(nova_ntfs_create_file(vol, "/Docs", "\x07ctrl.txt", NULL) == -EINVAL);

    char too_long_name[270];
    memset(too_long_name, 'A', 260);
    too_long_name[260] = '\0';
    assert(nova_ntfs_create_file(vol, "/Docs", too_long_name, NULL) == -ENAMETOOLONG);
    /* Verify 4-char 'AAAA' was NOT silently created by (u8) truncation */
    assert(nova_ntfs_stat(vol, "/Docs/AAAA", &((NovaNtfsEntry){0})) == -ENOENT);

    char max_name[256];
    memset(max_name, 'B', 255);
    max_name[255] = '\0';
    assert(nova_ntfs_create_file(vol, "/Docs", max_name, NULL) == 0);
    char max_path[300];
    snprintf(max_path, sizeof(max_path), "/Docs/%s", max_name);
    NovaNtfsEntry max_st;
    assert(nova_ntfs_stat(vol, max_path, &max_st) == 0);
    assert(strlen(max_st.name) == 255);
    assert(nova_ntfs_delete_recursive(vol, max_path) == 0);
    printf("PASSED: Security traversal, invalid chars, and 255/260-char bounds\n");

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

    /* 7. Recursive delete, rapid remount cycle, & 1 KB + 1 MB SHA-256 verification */
    assert(nova_ntfs_delete_recursive(vol, "/RenamedDocs") == 0);
    assert(nova_ntfs_list_dir(vol, "/", 0, &list) == 0);
    assert(list.count == 0);
    nova_ntfs_free_dir_list(&list);
    assert(nova_ntfs_sync(vol) == 0);
    assert(nova_ntfs_unmount(vol) == 0);

    for (int cycle = 0; cycle < 5; cycle++) {
        vol = nova_ntfs_mount(&ops, 0, &info);
        assert(vol != NULL && info.is_read_only == 0);
        assert(nova_ntfs_sync(vol) == 0);
        assert(nova_ntfs_unmount(vol) == 0);
    }
    stream_write_and_verify_sha256(&ops, "small_1kb.bin", 1024LL);
    stream_write_and_verify_sha256(&ops, "small_1mb.bin", 1024LL * 1024LL);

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

    /* 8e. Corrupt $LogFile header must mount Read-Only (NOVA_HEALTH_CORRUPT) and block writes */
    memcpy(work_img, base_img, (size_t)img_size);
    {
        NovaBlockDevice *blk = nova_block_device_create(&mem_ops);
        assert(blk != NULL);
        struct ntfs_device *dev = nova_alloc_ntfs_device(blk, "corrupt_log");
        assert(dev != NULL);
        ntfs_volume *v = ntfs_device_mount(dev, 0);
        assert(v != NULL);
        ntfs_inode *ni = ntfs_inode_open(v, FILE_LogFile);
        ntfs_attr *na = ntfs_attr_open(ni, AT_DATA, AT_UNNAMED, 0);
        uint8_t junk[512];
        memset(junk, 0xAA, sizeof(junk));
        memcpy(junk, "BAD!", 4);
        assert(ntfs_attr_pwrite(na, 0, sizeof(junk), junk) == sizeof(junk));
        ntfs_attr_close(na);
        ntfs_inode_close(ni);
        assert(ntfs_umount(v, FALSE) == 0);
        nova_block_device_destroy(blk);
    }
    vol = nova_ntfs_mount(&mem_ops, 1 /* ignored */, &info);
    assert(vol != NULL);
    assert(info.status == NOVA_MOUNT_READONLY_DIRTY);
    assert(info.health_code == NOVA_HEALTH_CORRUPT);
    assert(info.is_read_only == 1);
    assert(nova_ntfs_create_file(vol, "/", "blocked_corrupt.txt", NULL) == -EROFS);
    assert(nova_ntfs_unmount(vol) == 0);
    printf("PASSED: Corrupt $LogFile -> strict Read-Only NOVA_HEALTH_CORRUPT (-EROFS)\n");

    /* 8f. Out-of-space (-ENOSPC) write fails cleanly while preserving existing file */
    memcpy(work_img, base_img, (size_t)img_size);
    vol = nova_ntfs_mount(&mem_ops, 0, &info);
    assert(vol != NULL && info.is_read_only == 0);
    assert(nova_ntfs_create_file(vol, "/", "keep.bin", NULL) == 0);
    assert(nova_ntfs_write_file(vol, "/keep.bin", 0, 1024, payload) == 1024);
    assert(nova_ntfs_create_file(vol, "/", "too_big.bin", NULL) == 0);
    {
        const int32_t chunk = 256 * 1024;
        uint8_t *zeros = (uint8_t *)calloc(1, (size_t)chunk);
        int64_t off = 0;
        int64_t wr = 0;
        for (int iter = 0; iter < 40; iter++) {
            wr = nova_ntfs_write_file(vol, "/too_big.bin", off, chunk, zeros);
            if (wr <= 0) break;
            off += wr;
        }
        assert(wr < 0); /* Hit ENOSPC cleanly before reporting full success */
        free(zeros);
    }
    assert(nova_ntfs_delete_recursive(vol, "/too_big.bin") == 0);
    assert(nova_ntfs_sync(vol) == 0);
    assert(nova_ntfs_unmount(vol) == 0);
    vol = nova_ntfs_mount(&mem_ops, 0, &info);
    assert(vol != NULL && info.status == NOVA_MOUNT_OK);
    assert(nova_ntfs_read_file(vol, "/keep.bin", 0, 1024, readback) == 1024);
    assert(memcmp(payload, readback, 1024) == 0);
    assert(nova_ntfs_unmount(vol) == 0);
    printf("PASSED: Out-of-space write rejection preserves existing healthy files\n");

    free(base_img);
    free(work_img);
    free(payload);
    free(readback);
    printf("ALL REAL NTFS DISK IMAGE TESTS PASSED!\n");
    return 0;
}
