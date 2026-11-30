package com.novafiles.nova_files.usb

import me.jahnen.libaums.core.driver.BlockDeviceDriver
import me.jahnen.libaums.core.fs.FileSystem
import me.jahnen.libaums.core.fs.FileSystemCreator
import me.jahnen.libaums.core.fs.UsbFile
import me.jahnen.libaums.core.partition.PartitionTableEntry
import java.io.IOException
import java.nio.ByteBuffer
import kotlin.math.max

class NtfsMountException(
    val statusCode: Int,
    val healthCode: Int,
    val diagnostic: String
) : IOException(diagnostic.ifBlank { "Failed to mount NTFS partition (status=$statusCode)." })

class NtfsFileSystemCreator : FileSystemCreator {
    override fun read(
        entry: PartitionTableEntry,
        blockDevice: BlockDeviceDriver
    ): FileSystem? {
        val sectorSize = max(512, blockDevice.blockSize)
        val probeBuf = ByteBuffer.allocate(sectorSize)
        blockDevice.read(0L, probeBuf)
        val bytes = probeBuf.array()
        if (bytes.size < 512) return null

        // NTFS BPB OEM ID at offset 3..10 is "NTFS    "
        val oem = String(bytes, 3, 8, Charsets.US_ASCII)
        if (oem != "NTFS    ") return null

        val totalBytes = entry.totalNumberOfSectors * blockDevice.blockSize.toLong()
        if (totalBytes <= 0L) return null

        val callback = object : UsbBlockCallback {
            override fun readBlocks(byteOffset: Long, dst: ByteArray): Int {
                return try {
                    val buf = ByteBuffer.wrap(dst)
                    blockDevice.read(byteOffset, buf)
                    0
                } catch (_: Exception) {
                    -1
                }
            }

            override fun writeBlocks(byteOffset: Long, src: ByteArray): Int {
                return try {
                    val buf = ByteBuffer.wrap(src)
                    blockDevice.write(byteOffset, buf)
                    0
                } catch (_: Exception) {
                    -1
                }
            }

            override fun sync() {
                // Hardware cache flushing runs explicitly on commit / sync / safe eject via SCSI SYNCHRONIZE CACHE(10).
            }
        }

        // Never pass forceful write-bypass flags; mount checks clean status before granting R/W.
        val mountResult = NtfsNativeBridge.nativeMount(
            callback,
            blockDevice.blockSize,
            totalBytes,
            false
        ) ?: throw IOException("Native NTFS mount returned null.")

        if (mountResult.handle == 0L) {
            throw NtfsMountException(
                statusCode = mountResult.statusCode,
                healthCode = mountResult.healthCode,
                diagnostic = mountResult.diagnostic
            )
        }

        return NtfsLibaumsFileSystem(mountResult)
    }
}

class NtfsLibaumsFileSystem(
    initialResult: NtfsMountResult
) : FileSystem {

    @Volatile
    var handle: Long = initialResult.handle
        private set

    val statusCode: Int = initialResult.statusCode
    val healthCode: Int = initialResult.healthCode
    val diagnostic: String = initialResult.diagnostic
    val isReadOnly: Boolean = initialResult.isReadOnly

    @Volatile
    private var cachedTotalBytes: Long = initialResult.totalBytes

    @Volatile
    private var cachedFreeBytes: Long = initialResult.freeBytes

    @Volatile
    private var statsStale: Boolean = false

    private val label: String = initialResult.volumeLabel

    override val rootDirectory: UsbFile = NtfsStubRootUsbFile(this)
    override val volumeLabel: String get() = label
    override val capacity: Long get() = cachedTotalBytes
    override val occupiedSpace: Long get() = max(0L, cachedTotalBytes - cachedFreeBytes)
    override val freeSpace: Long get() = cachedFreeBytes
    override val chunkSize: Int get() = 64 * 1024
    override val type: Int get() = 0x07

    fun markStatsStale() {
        statsStale = true
    }

    fun refreshStats(force: Boolean = false) {
        if (!force && !statsStale) return
        val h = handle
        if (h == 0L) return
        val stats = NtfsNativeBridge.nativeGetStats(h) ?: return
        if (stats.size >= 2) {
            cachedTotalBytes = stats[0]
            cachedFreeBytes = stats[1]
            statsStale = false
        }
    }

    fun listDirectory(path: String, includeHidden: Boolean): List<NtfsNativeEntry> {
        val h = ensureOpen()
        return NtfsNativeBridge.nativeListDir(h, path, includeHidden)?.toList()
            ?: throw IOException("Failed to list NTFS directory: $path")
    }

    fun stat(path: String): NtfsNativeEntry? {
        val h = ensureOpen()
        return NtfsNativeBridge.nativeStat(h, path)
    }

    fun createDirectory(parentPath: String, name: String): Int {
        val h = ensureOpen()
        val rc = NtfsNativeBridge.nativeCreateDir(h, parentPath, name)
        if (rc >= 0) statsStale = true
        return rc
    }

    fun createFile(parentPath: String, name: String): Int {
        val h = ensureOpen()
        val rc = NtfsNativeBridge.nativeCreateFile(h, parentPath, name)
        if (rc >= 0) statsStale = true
        return rc
    }

    fun readFile(path: String, offset: Long, length: Int): ByteArray {
        val h = ensureOpen()
        return NtfsNativeBridge.nativeReadFile(h, path, offset, length)
            ?: throw IOException("Failed to read NTFS file: $path")
    }

    fun writeFile(path: String, offset: Long, data: ByteArray): Long {
        val h = ensureOpen()
        val written = NtfsNativeBridge.nativeWriteFile(h, path, offset, data)
        if (written > 0L) statsStale = true
        return written
    }

    fun truncateFile(path: String, newSize: Long): Int {
        val h = ensureOpen()
        val rc = NtfsNativeBridge.nativeTruncate(h, path, newSize)
        if (rc >= 0) statsStale = true
        return rc
    }

    fun setModifiedTime(path: String, modifiedMs: Long): Int {
        val h = ensureOpen()
        return NtfsNativeBridge.nativeSetMtime(h, path, modifiedMs)
    }

    fun renameOrMove(srcPath: String, dstParentPath: String, newName: String): Int {
        val h = ensureOpen()
        val rc = NtfsNativeBridge.nativeRenameOrMove(h, srcPath, dstParentPath, newName)
        if (rc >= 0) statsStale = true
        return rc
    }

    fun delete(path: String): Int {
        val h = ensureOpen()
        val rc = NtfsNativeBridge.nativeDelete(h, path)
        if (rc >= 0) statsStale = true
        return rc
    }

    fun syncVolume(): Int {
        val h = ensureOpen()
        return NtfsNativeBridge.nativeSync(h)
    }

    @Synchronized
    fun close(): Int {
        val h = handle
        if (h == 0L) return 0
        handle = 0L
        return NtfsNativeBridge.nativeUnmount(h)
    }

    private fun ensureOpen(): Long {
        val h = handle
        if (h == 0L) throw IOException("NTFS volume has been unmounted or disconnected.")
        return h
    }
}

private class NtfsStubRootUsbFile(
    private val fs: NtfsLibaumsFileSystem
) : UsbFile {
    override val isDirectory: Boolean = true
    override var name: String = fs.volumeLabel
    override val absolutePath: String = "/"
    override val parent: UsbFile? = null
    override var length: Long = 0L
    override val isRoot: Boolean = true
    override fun search(path: String): UsbFile? = null
    override fun createdAt(): Long = 0L
    override fun lastModified(): Long = 0L
    override fun lastAccessed(): Long = 0L
    override fun list(): Array<String> =
        fs.listDirectory("/", includeHidden = false).map { it.name }.toTypedArray()
    override fun listFiles(): Array<UsbFile> = emptyArray()
    override fun read(offset: Long, destination: ByteBuffer) {}
    override fun write(offset: Long, source: ByteBuffer) {}
    override fun flush() {}
    override fun close() {}
    override fun createDirectory(name: String): UsbFile = throw UnsupportedOperationException()
    override fun createFile(name: String): UsbFile = throw UnsupportedOperationException()
    override fun moveTo(destination: UsbFile) {}
    override fun delete() {}
}
