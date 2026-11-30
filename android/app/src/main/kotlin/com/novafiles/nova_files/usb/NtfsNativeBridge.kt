package com.novafiles.nova_files.usb

interface UsbBlockCallback {
    fun readBlocks(byteOffset: Long, dst: ByteArray): Int
    fun writeBlocks(byteOffset: Long, src: ByteArray): Int
    fun sync()
}

data class NtfsMountResult(
    val handle: Long,
    val statusCode: Int,
    val isReadOnly: Boolean,
    val totalBytes: Long,
    val freeBytes: Long,
    val volumeLabel: String,
    val healthCode: Int,
    val diagnostic: String
)

data class NtfsNativeEntry(
    val name: String,
    val isDirectory: Boolean,
    val isHidden: Boolean,
    val isReadOnly: Boolean,
    val sizeBytes: Long,
    val modifiedMs: Long
)

object NtfsNativeBridge {
    init {
        System.loadLibrary("nova_ntfs")
    }

    @JvmStatic
    external fun nativeMount(
        blockCallback: UsbBlockCallback,
        sectorSize: Int,
        totalBytes: Long,
        forceReadWrite: Boolean
    ): NtfsMountResult?

    @JvmStatic
    external fun nativeUnmount(handle: Long): Int

    @JvmStatic
    external fun nativeSync(handle: Long): Int

    @JvmStatic
    external fun nativeGetStats(handle: Long): LongArray?

    @JvmStatic
    external fun nativeListDir(
        handle: Long,
        path: String,
        includeHidden: Boolean
    ): Array<NtfsNativeEntry>?

    @JvmStatic
    external fun nativeStat(handle: Long, path: String): NtfsNativeEntry?

    @JvmStatic
    external fun nativeCreateDir(handle: Long, parentPath: String, name: String): Int

    @JvmStatic
    external fun nativeCreateFile(handle: Long, parentPath: String, name: String): Int

    @JvmStatic
    external fun nativeReadFile(
        handle: Long,
        path: String,
        offset: Long,
        length: Int
    ): ByteArray?

    @JvmStatic
    external fun nativeWriteFile(
        handle: Long,
        path: String,
        offset: Long,
        data: ByteArray
    ): Long

    @JvmStatic
    external fun nativeTruncate(handle: Long, path: String, newSize: Long): Int

    @JvmStatic
    external fun nativeSetMtime(handle: Long, path: String, modifiedMs: Long): Int

    @JvmStatic
    external fun nativeRenameOrMove(
        handle: Long,
        srcPath: String,
        dstParentPath: String,
        newName: String
    ): Int

    @JvmStatic
    external fun nativeDelete(handle: Long, path: String): Int
}
