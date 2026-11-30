/* Android NDK configuration header for libntfs-3g (userspace, no FUSE). */
#ifndef NOVAFILES_NTFS3G_CONFIG_H
#define NOVAFILES_NTFS3G_CONFIG_H

#define PACKAGE_NAME "ntfs-3g"
#define PACKAGE_VERSION "2026.9.28"
#define PACKAGE_STRING "ntfs-3g 2026.9.28"

#define NO_NTFS_DEVICE_DEFAULT_IO_OPS 1
#define DISABLE_PLUGINS 1
#define IGNORE_MTAB 1
#define WORDS_LITTLEENDIAN 1

#define HAVE_STDIO_H 1
#define HAVE_STDLIB_H 1
#define HAVE_STDARG_H 1
#define HAVE_STDDEF_H 1
#define HAVE_STDINT_H 1
#define HAVE_STDBOOL_H 1
#define HAVE_INTTYPES_H 1
#define HAVE_STRING_H 1
#define HAVE_STRINGS_H 1
#define HAVE_CTYPE_H 1
#define HAVE_ERRNO_H 1
#define HAVE_FCNTL_H 1
#define HAVE_LIMITS_H 1
#define HAVE_LOCALE_H 1
#define HAVE_TIME_H 1
#define HAVE_UNISTD_H 1
#define HAVE_WCHAR_H 1
#define HAVE_SYS_PARAM_H 1
#define HAVE_SYS_STAT_H 1
#define HAVE_SYS_TYPES_H 1
#define HAVE_MALLOC_H 1

#ifndef _WIN32
#define MAJOR_IN_SYSMACROS 1
#define HAVE_UTIME_H 1
#define HAVE_ENDIAN_H 1
#define HAVE_BYTESWAP_H 1
#define HAVE_FEATURES_H 1
#define HAVE_LIBGEN_H 1
#define HAVE_SYS_IOCTL_H 1
#define HAVE_SYS_VFS_H 1
#define HAVE_SYS_STATVFS_H 1
#define HAVE_LINUX_FS_H 1
#define HAVE_LINUX_MAJOR_H 1
#define HAVE_LINUX_FD_H 1
#define HAVE_LINUX_HDREG_H 1
#define HAVE_UTIME 1
#define HAVE_UTIMENSAT 1
#define HAVE_REALPATH 1
#define HAVE_SYSCONF 1
#define HAVE_RANDOM 1
#define HAVE_DAEMON 1
#define HAVE_STRSEP 1
#define HAVE_STRUCT_STAT_ST_ATIM 1
#else
#define random rand
#define srandom srand
#endif

#define HAVE_GETTIMEOFDAY 1
#define HAVE_CLOCK_GETTIME 1
#define HAVE_MEMMOVE 1
#define HAVE_MEMCPY 1
#define HAVE_MEMSET 1
#define HAVE_STRDUP 1
#define HAVE_STRERROR 1
#define HAVE_STRTOL 1
#define HAVE_STRTOUL 1
#define HAVE_STRNLEN 1
#define HAVE_STRCASECMP 1
#define HAVE_STRCHR 1
#define HAVE_SNPRINTF 1
#define HAVE_MBRTOWC 1
#define HAVE_MBSINIT 1
#define HAVE_SETLOCALE 1

#define HAVE_STRUCT_STAT_ST_RDEV 1

#endif /* NOVAFILES_NTFS3G_CONFIG_H */
