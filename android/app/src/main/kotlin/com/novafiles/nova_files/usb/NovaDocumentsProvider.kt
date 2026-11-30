package com.novafiles.nova_files.usb

import android.content.Context
import android.database.Cursor
import android.database.MatrixCursor
import android.net.Uri
import android.os.CancellationSignal
import android.os.Handler
import android.os.HandlerThread
import android.os.ParcelFileDescriptor
import android.os.ProxyFileDescriptorCallback
import android.os.storage.StorageManager
import android.provider.DocumentsContract.Document
import android.provider.DocumentsContract.Root
import android.provider.DocumentsProvider
import android.system.ErrnoException
import android.system.OsConstants
import android.webkit.MimeTypeMap
import java.io.FileNotFoundException

/**
 * Exposes mounted userspace USB NTFS and FAT32 volumes via Android SAF (`DocumentsProvider`)
 * using `StorageManager.openProxyFileDescriptor` for seekable streaming to external apps.
 */
class NovaDocumentsProvider : DocumentsProvider() {

    companion object {
        private val DEFAULT_ROOT_PROJECTION = arrayOf(
            Root.COLUMN_ROOT_ID,
            Root.COLUMN_FLAGS,
            Root.COLUMN_TITLE,
            Root.COLUMN_DOCUMENT_ID,
            Root.COLUMN_AVAILABLE_BYTES,
            Root.COLUMN_CAPACITY_BYTES
        )

        private val DEFAULT_DOCUMENT_PROJECTION = arrayOf(
            Document.COLUMN_DOCUMENT_ID,
            Document.COLUMN_MIME_TYPE,
            Document.COLUMN_DISPLAY_NAME,
            Document.COLUMN_LAST_MODIFIED,
            Document.COLUMN_FLAGS,
            Document.COLUMN_SIZE
        )

        @Volatile
        var coordinatorRef: UsbStorageCoordinator? = null

        fun buildDocumentUri(authority: String, volumeId: String, path: String): Uri {
            val docId = "$volumeId::$path"
            return android.provider.DocumentsContract.buildDocumentUri(authority, docId)
        }
    }

    private var proxyThread: HandlerThread? = null
    private var proxyHandler: Handler? = null

    override fun onCreate(): Boolean {
        val thread = HandlerThread("NovaDocsProxy").apply { start() }
        proxyThread = thread
        proxyHandler = Handler(thread.looper)
        return true
    }

    override fun shutdown() {
        proxyThread?.quitSafely()
        proxyThread = null
        proxyHandler = null
        super.shutdown()
    }

    override fun queryRoots(projection: Array<out String>?): Cursor {
        val result = MatrixCursor(projection ?: DEFAULT_ROOT_PROJECTION)
        val coord = coordinatorRef ?: return result

        for (vol in coord.listAllMountedUsbVolumes()) {
            val row = result.newRow()
            row.add(Root.COLUMN_ROOT_ID, vol.volumeId)
            row.add(Root.COLUMN_FLAGS, Root.FLAG_SUPPORTS_CREATE or Root.FLAG_SUPPORTS_IS_CHILD)
            row.add(Root.COLUMN_TITLE, vol.label)
            row.add(Root.COLUMN_DOCUMENT_ID, "${vol.volumeId}::/")
            row.add(Root.COLUMN_AVAILABLE_BYTES, vol.fileSystem.freeSpace)
            row.add(Root.COLUMN_CAPACITY_BYTES, vol.fileSystem.capacity)
        }
        return result
    }

    override fun queryDocument(documentId: String, projection: Array<out String>?): Cursor {
        val result = MatrixCursor(projection ?: DEFAULT_DOCUMENT_PROJECTION)
        val (volId, path) = splitDocId(documentId)
        val coord = coordinatorRef ?: throw FileNotFoundException("Storage not ready")

        if (path == "/") {
            val vol = coord.getVolume(volId) ?: throw FileNotFoundException("Volume missing")
            result.newRow().apply {
                add(Document.COLUMN_DOCUMENT_ID, documentId)
                add(Document.COLUMN_MIME_TYPE, Document.MIME_TYPE_DIR)
                add(Document.COLUMN_DISPLAY_NAME, vol.label)
                add(Document.COLUMN_LAST_MODIFIED, 0L)
                add(Document.COLUMN_FLAGS, 0)
                add(Document.COLUMN_SIZE, 0L)
            }
            return result
        }

        val stat = coord.statUsbEntry(volId, path) ?: throw FileNotFoundException(path)
        addEntryRow(result, volId, stat)
        return result
    }

    override fun queryChildDocuments(
        parentDocumentId: String,
        projection: Array<out String>?,
        sortOrder: String?
    ): Cursor {
        val result = MatrixCursor(projection ?: DEFAULT_DOCUMENT_PROJECTION)
        val (volId, path) = splitDocId(parentDocumentId)
        val coord = coordinatorRef ?: return result

        val children = coord.listUsbDirectory(volId, path, includeHidden = false)
        for (child in children) {
            addEntryRow(result, volId, child)
        }
        return result
    }

    override fun openDocument(
        documentId: String,
        mode: String,
        signal: CancellationSignal?
    ): ParcelFileDescriptor {
        val coord = coordinatorRef ?: throw FileNotFoundException("USB storage not ready")
        val (volId, path) = splitDocId(documentId)
        val entry = coord.statUsbEntry(volId, path) ?: throw FileNotFoundException(path)
        if (entry["isDirectory"] == true) {
            throw FileNotFoundException("Cannot open directory as file")
        }

        val sizeBytes = (entry["sizeBytes"] as? Number)?.toLong() ?: 0L
        val storageManager = context?.getSystemService(Context.STORAGE_SERVICE) as StorageManager
        val handler = proxyHandler ?: Handler(context!!.mainLooper)

        val callback = object : ProxyFileDescriptorCallback() {
            override fun onGetSize(): Long = sizeBytes

            override fun onRead(offset: Long, size: Int, data: ByteArray): Int {
                return try {
                    val chunk = coord.readUsbFileChunk(volId, path, offset, size)
                    if (chunk.isEmpty()) return 0
                    System.arraycopy(chunk, 0, data, 0, chunk.size)
                    chunk.size
                } catch (_: Exception) {
                    throw ErrnoException("NovaDocumentsProvider", OsConstants.EIO)
                }
            }

            override fun onWrite(offset: Long, size: Int, data: ByteArray): Int {
                throw ErrnoException("NovaDocumentsProvider", OsConstants.EROFS)
            }

            override fun onRelease() {}
        }

        return storageManager.openProxyFileDescriptor(
            ParcelFileDescriptor.MODE_READ_ONLY,
            callback,
            handler
        )
    }

    private fun addEntryRow(cursor: MatrixCursor, volId: String, entry: Map<String, Any?>) {
        val path = entry["path"] as String
        val name = entry["name"] as String
        val isDir = entry["isDirectory"] == true
        val size = (entry["sizeBytes"] as? Number)?.toLong() ?: 0L
        val mod = (entry["modifiedMs"] as? Number)?.toLong() ?: 0L
        val mime = if (isDir) Document.MIME_TYPE_DIR else guessMime(name)

        cursor.newRow().apply {
            add(Document.COLUMN_DOCUMENT_ID, "$volId::$path")
            add(Document.COLUMN_MIME_TYPE, mime)
            add(Document.COLUMN_DISPLAY_NAME, name)
            add(Document.COLUMN_LAST_MODIFIED, mod)
            add(Document.COLUMN_FLAGS, 0)
            add(Document.COLUMN_SIZE, size)
        }
    }

    private fun splitDocId(docId: String): Pair<String, String> {
        val idx = docId.indexOf("::")
        if (idx <= 0) throw FileNotFoundException("Invalid documentId: $docId")
        return Pair(docId.substring(0, idx), docId.substring(idx + 2))
    }

    private fun guessMime(name: String): String {
        val dot = name.lastIndexOf('.')
        if (dot <= 0 || dot == name.length - 1) return "application/octet-stream"
        val ext = name.substring(dot + 1).lowercase()
        return MimeTypeMap.getSingleton().getMimeTypeFromExtension(ext)
            ?: "application/octet-stream"
    }
}
