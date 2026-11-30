cmake_minimum_required(VERSION 3.22.1)
project(nova_ntfs LANGUAGES C)

set(NTFS3G_DIR "${CMAKE_CURRENT_SOURCE_DIR}/third_party/ntfs-3g")

set(LIBNTFS3G_SOURCES
    "${NTFS3G_DIR}/libntfs-3g/acls.c"
    "${NTFS3G_DIR}/libntfs-3g/attrib.c"
    "${NTFS3G_DIR}/libntfs-3g/attrlist.c"
    "${NTFS3G_DIR}/libntfs-3g/bitmap.c"
    "${NTFS3G_DIR}/libntfs-3g/bootsect.c"
    "${NTFS3G_DIR}/libntfs-3g/cache.c"
    "${NTFS3G_DIR}/libntfs-3g/collate.c"
    "${NTFS3G_DIR}/libntfs-3g/compat.c"
    "${NTFS3G_DIR}/libntfs-3g/compress.c"
    "${NTFS3G_DIR}/libntfs-3g/debug.c"
    "${NTFS3G_DIR}/libntfs-3g/device.c"
    "${NTFS3G_DIR}/libntfs-3g/dir.c"
    "${NTFS3G_DIR}/libntfs-3g/ea.c"
    "${NTFS3G_DIR}/libntfs-3g/efs.c"
    "${NTFS3G_DIR}/libntfs-3g/index.c"
    "${NTFS3G_DIR}/libntfs-3g/inode.c"
    "${NTFS3G_DIR}/libntfs-3g/ioctl.c"
    "${NTFS3G_DIR}/libntfs-3g/lcnalloc.c"
    "${NTFS3G_DIR}/libntfs-3g/logfile.c"
    "${NTFS3G_DIR}/libntfs-3g/logging.c"
    "${NTFS3G_DIR}/libntfs-3g/mft.c"
    "${NTFS3G_DIR}/libntfs-3g/misc.c"
    "${NTFS3G_DIR}/libntfs-3g/mst.c"
    "${NTFS3G_DIR}/libntfs-3g/object_id.c"
    "${NTFS3G_DIR}/libntfs-3g/realpath.c"
    "${NTFS3G_DIR}/libntfs-3g/reparse.c"
    "${NTFS3G_DIR}/libntfs-3g/runlist.c"
    "${NTFS3G_DIR}/libntfs-3g/security.c"
    "${NTFS3G_DIR}/libntfs-3g/unistr.c"
    "${NTFS3G_DIR}/libntfs-3g/volume.c"
    "${NTFS3G_DIR}/libntfs-3g/xattrs.c"
)

add_library(nova_ntfs SHARED
    ${LIBNTFS3G_SOURCES}
    ntfs_block_device.c
    ntfs_volume_engine.c
    ntfs_jni_bridge.c
)

target_include_directories(nova_ntfs PRIVATE
    "${CMAKE_CURRENT_SOURCE_DIR}"
    "${NTFS3G_DIR}/include"
    "${NTFS3G_DIR}/include/ntfs-3g"
)

target_compile_definitions(nova_ntfs PRIVATE
    HAVE_CONFIG_H=1
    _FILE_OFFSET_BITS=64
    _GNU_SOURCE=1
)

target_compile_options(nova_ntfs PRIVATE
    -O2
    -Wno-unused-parameter
    -Wno-sign-compare
    -Wno-address-of-packed-member
)

find_library(log-lib log)
target_link_libraries(nova_ntfs ${log-lib})
