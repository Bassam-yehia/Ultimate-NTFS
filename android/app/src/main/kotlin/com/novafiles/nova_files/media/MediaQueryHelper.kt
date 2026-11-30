package com.novafiles.nova_files.media

import android.content.ContentResolver
import android.content.ContentUris
import android.content.Context
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import java.io.File

class MediaQueryHelper(private val context: Context) {

    fun queryCategory(
        category: String,
        limit: Int,
        largeFileMinBytes: Long,
        largeFilesOnly: Boolean
    ): List<Map<String, Any?>> {
        val resolver: ContentResolver = context.contentResolver
        val internalRoot = Environment.getExternalStorageDirectory().absolutePath

        if (category == "downloads") {
            return queryDownloadsDirectory(internalRoot, limit)
        }

        val uri: Uri
        var selection: String? = null
        var selectionArgs: Array<String>? = null

        when {
            largeFilesOnly -> {
                uri = MediaStore.Files.getContentUri("external")
                selection = "${MediaStore.MediaColumns.SIZE} >= ?"
                selectionArgs = arrayOf(largeFileMinBytes.toString())
            }
            category == "images" -> uri = MediaStore.Images.Media.EXTERNAL_CONTENT_URI
            category == "videos" -> uri = MediaStore.Video.Media.EXTERNAL_CONTENT_URI
            category == "audio" -> uri = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
            category == "apks" -> {
                uri = MediaStore.Files.getContentUri("external")
                selection = "${MediaStore.MediaColumns.DISPLAY_NAME} LIKE ?"
                selectionArgs = arrayOf("%.apk")
            }
            category == "archives" -> {
                uri = MediaStore.Files.getContentUri("external")
                selection = "(${MediaStore.MediaColumns.DISPLAY_NAME} LIKE ? OR " +
                    "${MediaStore.MediaColumns.DISPLAY_NAME} LIKE ? OR " +
                    "${MediaStore.MediaColumns.DISPLAY_NAME} LIKE ? OR " +
                    "${MediaStore.MediaColumns.DISPLAY_NAME} LIKE ?)"
                selectionArgs = arrayOf("%.zip", "%.rar", "%.7z", "%.tar")
            }
            category == "documents" -> {
                uri = MediaStore.Files.getContentUri("external")
                selection = "(${MediaStore.MediaColumns.DISPLAY_NAME} LIKE ? OR " +
                    "${MediaStore.MediaColumns.DISPLAY_NAME} LIKE ? OR " +
                    "${MediaStore.MediaColumns.DISPLAY_NAME} LIKE ? OR " +
                    "${MediaStore.MediaColumns.DISPLAY_NAME} LIKE ? OR " +
                    "${MediaStore.MediaColumns.DISPLAY_NAME} LIKE ? OR " +
                    "${MediaStore.MediaColumns.DISPLAY_NAME} LIKE ?)"
                selectionArgs = arrayOf("%.pdf", "%.doc", "%.docx", "%.xls", "%.xlsx", "%.txt")
            }
            else -> {
                uri = MediaStore.Files.getContentUri("external")
                selection = "${MediaStore.MediaColumns.SIZE} > 0"
            }
        }

        val projection = arrayOf(
            MediaStore.MediaColumns._ID,
            MediaStore.MediaColumns.DISPLAY_NAME,
            MediaStore.MediaColumns.SIZE,
            MediaStore.MediaColumns.DATE_MODIFIED,
            MediaStore.MediaColumns.MIME_TYPE,
            MediaStore.MediaColumns.DATA
        )
        val sortOrder = if (largeFilesOnly) {
            "${MediaStore.MediaColumns.SIZE} DESC"
        } else {
            "${MediaStore.MediaColumns.DATE_MODIFIED} DESC"
        }

        val results = mutableListOf<Map<String, Any?>>()
        try {
            resolver.query(uri, projection, selection, selectionArgs, sortOrder)?.use { cursor ->
                val idCol = cursor.getColumnIndexOrThrow(MediaStore.MediaColumns._ID)
                val nameCol = cursor.getColumnIndexOrThrow(MediaStore.MediaColumns.DISPLAY_NAME)
                val sizeCol = cursor.getColumnIndexOrThrow(MediaStore.MediaColumns.SIZE)
                val modCol = cursor.getColumnIndexOrThrow(MediaStore.MediaColumns.DATE_MODIFIED)
                val mimeCol = cursor.getColumnIndexOrThrow(MediaStore.MediaColumns.MIME_TYPE)
                val dataCol = cursor.getColumnIndex(MediaStore.MediaColumns.DATA)

                while (cursor.moveToNext() && results.size < limit) {
                    val id = cursor.getLong(idCol)
                    val name = cursor.getString(nameCol) ?: continue
                    val size = cursor.getLong(sizeCol)
                    val modifiedMs = cursor.getLong(modCol) * 1000L
                    val mime = cursor.getString(mimeCol)
                    val fullPath = if (dataCol >= 0) cursor.getString(dataCol) else null
                    val contentUri = ContentUris.withAppendedId(uri, id).toString()

                    val virtualPath = if (fullPath != null && fullPath.startsWith(internalRoot)) {
                        val rel = fullPath.removePrefix(internalRoot)
                        if (rel.startsWith("/")) rel else "/$rel"
                    } else {
                        "/$name"
                    }

                    results.add(
                        mapOf(
                            "id" to "media:$id",
                            "volumeId" to "internal",
                            "path" to virtualPath,
                            "name" to name,
                            "isDirectory" to false,
                            "sizeBytes" to size,
                            "modifiedMs" to modifiedMs,
                            "mimeType" to mime,
                            "isHidden" to name.startsWith("."),
                            "isReadOnly" to false,
                            "externalUri" to contentUri
                        )
                    )
                }
            }
        } catch (_: SecurityException) {
            // Gracefully return empty list if user has not granted storage/media permissions yet.
        }
        return results
    }

    private fun queryDownloadsDirectory(internalRoot: String, limit: Int): List<Map<String, Any?>> {
        val downloads = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)
        if (!downloads.exists() || !downloads.isDirectory) return emptyList()
        val files = downloads.listFiles()?.filter { !it.isHidden } ?: return emptyList()
        return files
            .sortedByDescending { it.lastModified() }
            .take(limit)
            .map { file ->
                val rel = file.absolutePath.removePrefix(internalRoot)
                val vpath = if (rel.startsWith("/")) rel else "/$rel"
                mapOf(
                    "id" to "internal:$vpath",
                    "volumeId" to "internal",
                    "path" to vpath,
                    "name" to file.name,
                    "isDirectory" to file.isDirectory,
                    "sizeBytes" to if (file.isDirectory) 0L else file.length(),
                    "modifiedMs" to file.lastModified(),
                    "mimeType" to null,
                    "isHidden" to file.name.startsWith("."),
                    "isReadOnly" to !file.canWrite(),
                    "externalUri" to null
                )
            }
    }
}
