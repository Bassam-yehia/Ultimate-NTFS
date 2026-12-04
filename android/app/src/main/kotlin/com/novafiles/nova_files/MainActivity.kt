package com.novafiles.nova_files

import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.Settings
import android.webkit.MimeTypeMap
import androidx.core.content.FileProvider
import com.novafiles.nova_files.media.MediaQueryHelper
import com.novafiles.nova_files.usb.NativeStorageException
import com.novafiles.nova_files.usb.NovaDocumentsProvider
import com.novafiles.nova_files.usb.UsbStorageCoordinator
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val METHOD_CHANNEL = "com.novafiles.nova_files/storage"
        private const val EVENT_CHANNEL = "com.novafiles.nova_files/storage_events"
        private const val REQ_ALL_FILES = 4101
        private const val REQ_MEDIA_PERMS = 4102
        private const val REQ_SAF_VOLUME = 4103
    }

    private val ioExecutor = Executors.newCachedThreadPool()
    private lateinit var usbCoordinator: UsbStorageCoordinator
    private lateinit var mediaQueryHelper: MediaQueryHelper
    private var eventSink: EventChannel.EventSink? = null

    private var pendingAllFilesResult: MethodChannel.Result? = null
    private var pendingMediaResult: MethodChannel.Result? = null
    private var pendingSafResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        mediaQueryHelper = MediaQueryHelper(applicationContext)
        usbCoordinator = UsbStorageCoordinator.getInstance(applicationContext)
        usbCoordinator.setHardwareEventListener { event ->
            runOnUiThread {
                eventSink?.success(event)
            }
        }
        NovaDocumentsProvider.coordinatorRef = usbCoordinator

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                handleMethodCall(call, result)
            }
    }

    override fun onDestroy() {
        eventSink = null
        if (::usbCoordinator.isInitialized) {
            usbCoordinator.setHardwareEventListener(null)
        }
        ioExecutor.shutdownNow()
        super.onDestroy()
    }

    private fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "requestManageAllFilesPermission" -> handleRequestAllFiles(result)
            "requestMediaPermissions" -> handleRequestMediaPermissions(result)
            "requestSafTreeForOsVolume" -> {
                val volId = call.argument<String>("volumeId") ?: ""
                handleRequestSafVolume(volId, result)
            }
            "requestUsbPermission" -> {
                val deviceId = call.argument<Number>("deviceId")?.toInt() ?: -1
                usbCoordinator.requestUsbPermission(deviceId) { granted ->
                    runOnUiThread { result.success(granted) }
                }
            }
            "openExternalFile" -> {
                try {
                    openExternalFile(
                        volumeId = call.argument<String>("volumeId") ?: "internal",
                        path = call.argument<String>("path") ?: "",
                        externalUri = call.argument<String>("externalUri"),
                        mimeType = call.argument<String>("mimeType")
                    )
                    result.success(null)
                } catch (e: Exception) {
                    result.error("IO_ERROR", e.message, null)
                }
            }
            "shareFiles" -> {
                try {
                    val items = call.argument<List<Map<String, Any?>>>("items") ?: emptyList()
                    shareFiles(items)
                    result.success(null)
                } catch (e: Exception) {
                    result.error("IO_ERROR", e.message, null)
                }
            }
            else -> {
                ioExecutor.execute {
                    try {
                        val value: Any? = dispatchIoMethod(call)
                        runOnUiThread { result.success(value) }
                    } catch (e: NativeStorageException) {
                        runOnUiThread { result.error(e.code, e.message, null) }
                    } catch (e: Exception) {
                        runOnUiThread { result.error("IO_ERROR", e.message ?: "Unexpected native error", null) }
                    }
                }
            }
        }
    }

    private fun dispatchIoMethod(call: MethodCall): Any? {
        return when (call.method) {
            "getStorageOverview" -> usbCoordinator.getStorageOverview()
            "mountUsbDevice" -> {
                val deviceId = call.argument<Number>("deviceId")?.toInt() ?: -1
                val forceRw = call.argument<Boolean>("forceReadWriteNtfs") ?: false
                usbCoordinator.mountUsbDevice(deviceId, forceRw)
            }
            "ejectUsbDevice" -> {
                val deviceId = call.argument<Number>("deviceId")?.toInt() ?: -1
                usbCoordinator.ejectUsbDevice(deviceId)
                null
            }
            "listUsbDirectory" -> {
                val volId = call.argument<String>("volumeId") ?: ""
                val path = call.argument<String>("path") ?: "/"
                val hidden = call.argument<Boolean>("includeHidden") ?: false
                usbCoordinator.listUsbDirectory(volId, path, hidden)
            }
            "statUsbEntry" -> {
                val volId = call.argument<String>("volumeId") ?: ""
                val path = call.argument<String>("path") ?: "/"
                usbCoordinator.statUsbEntry(volId, path)
            }
            "createUsbDirectory" -> {
                val volId = call.argument<String>("volumeId") ?: ""
                val parent = call.argument<String>("parentPath") ?: "/"
                val name = call.argument<String>("name") ?: ""
                usbCoordinator.createUsbDirectory(volId, parent, name)
            }
            "createUsbFile" -> {
                val volId = call.argument<String>("volumeId") ?: ""
                val parent = call.argument<String>("parentPath") ?: "/"
                val name = call.argument<String>("name") ?: ""
                usbCoordinator.createUsbFile(volId, parent, name)
            }
            "renameUsbEntry" -> {
                val volId = call.argument<String>("volumeId") ?: ""
                val path = call.argument<String>("path") ?: ""
                val newName = call.argument<String>("newName") ?: ""
                usbCoordinator.renameUsbEntry(volId, path, newName)
            }
            "moveUsbEntry" -> {
                val volId = call.argument<String>("volumeId") ?: ""
                val src = call.argument<String>("sourcePath") ?: ""
                val dstParent = call.argument<String>("targetParentPath") ?: "/"
                val newName = call.argument<String>("newName") ?: ""
                usbCoordinator.moveUsbEntry(volId, src, dstParent, newName)
            }
            "deleteUsbEntry" -> {
                val volId = call.argument<String>("volumeId") ?: ""
                val path = call.argument<String>("path") ?: ""
                val recursive = call.argument<Boolean>("recursive") ?: true
                usbCoordinator.deleteUsbEntry(volId, path, recursive)
                null
            }
            "readUsbFileChunk" -> {
                val volId = call.argument<String>("volumeId") ?: ""
                val path = call.argument<String>("path") ?: ""
                val offset = call.argument<Number>("offset")?.toLong() ?: 0L
                val length = call.argument<Number>("length")?.toInt() ?: 0
                usbCoordinator.readUsbFileChunk(volId, path, offset, length)
            }
            "openUsbWriteSession" -> {
                val volId = call.argument<String>("volumeId") ?: ""
                val parent = call.argument<String>("parentPath") ?: "/"
                val name = call.argument<String>("fileName") ?: ""
                val overwrite = call.argument<Boolean>("overwrite") ?: false
                usbCoordinator.openUsbWriteSession(volId, parent, name, overwrite)
            }
            "writeUsbChunk" -> {
                val sessionId = call.argument<String>("sessionId") ?: ""
                val bytes = call.argument<ByteArray>("bytes") ?: ByteArray(0)
                usbCoordinator.writeUsbChunk(sessionId, bytes)
                null
            }
            "commitUsbWriteSession" -> {
                val sessionId = call.argument<String>("sessionId") ?: ""
                val modifiedMs = call.argument<Number>("modifiedMs")?.toLong()
                usbCoordinator.commitUsbWriteSession(sessionId, modifiedMs)
            }
            "abortUsbWriteSession" -> {
                val sessionId = call.argument<String>("sessionId") ?: ""
                usbCoordinator.abortUsbWriteSession(sessionId)
                null
            }
            "setUsbModifiedTime" -> {
                val volId = call.argument<String>("volumeId") ?: ""
                val path = call.argument<String>("path") ?: ""
                val modifiedMs = call.argument<Number>("modifiedMs")?.toLong() ?: 0L
                usbCoordinator.setUsbModifiedTime(volId, path, modifiedMs)
                null
            }
            "queryMediaCategory" -> {
                val cat = call.argument<String>("category") ?: "recent"
                val limit = call.argument<Number>("limit")?.toInt() ?: 250
                val minBytes = call.argument<Number>("largeFileMinBytes")?.toLong() ?: (50L * 1024 * 1024)
                val largeOnly = call.argument<Boolean>("largeFilesOnly") ?: false
                mediaQueryHelper.queryCategory(cat, limit, minBytes, largeOnly)
            }
            else -> throw NativeStorageException("UNSUPPORTED", "Unknown method: ${call.method}")
        }
    }

    private fun handleRequestAllFiles(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            if (Environment.isExternalStorageManager()) {
                result.success(true)
                return
            }
            pendingAllFilesResult = result
            val intent = Intent(
                Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION,
                Uri.parse("package:$packageName")
            )
            @Suppress("DEPRECATION")
            startActivityForResult(intent, REQ_ALL_FILES)
        } else {
            handleRequestMediaPermissions(result)
        }
    }

    private fun handleRequestMediaPermissions(result: MethodChannel.Result) {
        val perms = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            arrayOf(
                android.Manifest.permission.READ_MEDIA_IMAGES,
                android.Manifest.permission.READ_MEDIA_VIDEO,
                android.Manifest.permission.READ_MEDIA_AUDIO
            )
        } else {
            arrayOf(
                android.Manifest.permission.READ_EXTERNAL_STORAGE,
                android.Manifest.permission.WRITE_EXTERNAL_STORAGE
            )
        }
        val missing = perms.filter { checkSelfPermission(it) != PackageManager.PERMISSION_GRANTED }
        if (missing.isEmpty()) {
            result.success(true)
            return
        }
        pendingMediaResult = result
        requestPermissions(missing.toTypedArray(), REQ_MEDIA_PERMS)
    }

    private fun handleRequestSafVolume(volumeId: String, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            result.success(null)
            return
        }
        val sv = usbCoordinator.findOsStorageVolume(volumeId)
        if (sv == null) {
            result.success(null)
            return
        }
        pendingSafResult = result
        @Suppress("DEPRECATION")
        startActivityForResult(sv.createOpenDocumentTreeIntent(), REQ_SAF_VOLUME)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        when (requestCode) {
            REQ_ALL_FILES -> {
                val granted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    Environment.isExternalStorageManager()
                } else {
                    false
                }
                pendingAllFilesResult?.success(granted)
                pendingAllFilesResult = null
            }
            REQ_SAF_VOLUME -> {
                val treeUri = if (resultCode == Activity.RESULT_OK) data?.data else null
                if (treeUri != null) {
                    val takeFlags = (Intent.FLAG_GRANT_READ_URI_PERMISSION or
                        Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
                    try {
                        contentResolver.takePersistableUriPermission(treeUri, takeFlags)
                    } catch (_: Exception) {}
                }
                pendingSafResult?.success(treeUri?.toString())
                pendingSafResult = null
            }
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_MEDIA_PERMS) {
            val allGranted = grantResults.isNotEmpty() &&
                grantResults.all { it == PackageManager.PERMISSION_GRANTED }
            pendingMediaResult?.success(allGranted)
            pendingMediaResult = null
        }
    }

    private fun openExternalFile(
        volumeId: String,
        path: String,
        externalUri: String?,
        mimeType: String?
    ) {
        val uri = resolveShareableUri(volumeId, path, externalUri)
        val mime = mimeType ?: guessMimeType(path)
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, mime)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        startActivity(Intent.createChooser(intent, "Open with"))
    }

    private fun shareFiles(items: List<Map<String, Any?>>) {
        if (items.isEmpty()) return
        val uris = ArrayList<Uri>()
        for (item in items) {
            val volId = item["volumeId"] as? String ?: "internal"
            val path = item["path"] as? String ?: ""
            val extUri = item["externalUri"] as? String
            uris.add(resolveShareableUri(volId, path, extUri))
        }
        val intent = if (uris.size == 1) {
            Intent(Intent.ACTION_SEND).apply {
                type = "*/*"
                putExtra(Intent.EXTRA_STREAM, uris.first())
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
        } else {
            Intent(Intent.ACTION_SEND_MULTIPLE).apply {
                type = "*/*"
                putParcelableArrayListExtra(Intent.EXTRA_STREAM, uris)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
        }
        startActivity(Intent.createChooser(intent, "Share files"))
    }

    private fun resolveShareableUri(
        volumeId: String,
        virtualPath: String,
        externalUri: String?
    ): Uri {
        if (externalUri != null && externalUri.startsWith("content://")) {
            return Uri.parse(externalUri)
        }
        if (volumeId == "internal") {
            val root = Environment.getExternalStorageDirectory()
            val rel = virtualPath.trimStart('/')
            val file = File(root, rel)
            return FileProvider.getUriForFile(
                this,
                "$packageName.fileprovider",
                file
            )
        }
        return NovaDocumentsProvider.buildDocumentUri(
            "$packageName.documents",
            volumeId,
            virtualPath
        )
    }

    private fun guessMimeType(path: String): String {
        val dot = path.lastIndexOf('.')
        if (dot <= 0 || dot == path.length - 1) return "*/*"
        val ext = path.substring(dot + 1).lowercase()
        return MimeTypeMap.getSingleton().getMimeTypeFromExtension(ext) ?: "*/*"
    }
}
