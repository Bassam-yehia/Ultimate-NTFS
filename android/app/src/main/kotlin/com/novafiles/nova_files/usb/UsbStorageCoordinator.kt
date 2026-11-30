package com.novafiles.nova_files.usb

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.hardware.usb.UsbConstants
import android.hardware.usb.UsbDevice
import android.hardware.usb.UsbManager
import android.os.Build
import android.os.Environment
import android.os.StatFs
import android.os.storage.StorageManager
import android.os.storage.StorageVolume
import me.jahnen.libaums.core.UsbMassStorageDevice
import me.jahnen.libaums.core.fs.FileSystem
import me.jahnen.libaums.core.fs.FileSystemFactory
import me.jahnen.libaums.core.fs.UsbFile
import me.jahnen.libaums.core.fs.fat32.Fat32FileSystem
import me.jahnen.libaums.core.usb.UsbCommunicationFactory
import java.io.IOException
import java.nio.ByteBuffer
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicInteger

class NativeStorageException(
    val code: String,
    override val message: String
) : Exception(message)

class UsbStorageCoordinator(
    private val context: Context,
    initialListener: ((Map<String, Any?>) -> Unit)? = null
) {
    companion object {
        private const val ACTION_USB_PERMISSION = "com.novafiles.nova_files.USB_PERMISSION"
        private const val FAT32_MAX_FILE_BYTES = 0xFFFFFFFFL
        @Volatile
        private var creatorRegistered = false
        @Volatile
        private var sharedInstance: UsbStorageCoordinator? = null

        fun getInstance(context: Context): UsbStorageCoordinator {
            return sharedInstance ?: synchronized(this) {
                sharedInstance ?: UsbStorageCoordinator(context.applicationContext).also {
                    sharedInstance = it
                }
            }
        }
    }

    @Volatile
    private var hardwareEventListener: ((Map<String, Any?>) -> Unit)? = initialListener

    fun setHardwareEventListener(listener: ((Map<String, Any?>) -> Unit)?) {
        hardwareEventListener = listener
    }

    private fun emitHardwareEvent(event: Map<String, Any?>) {
        hardwareEventListener?.invoke(event)
    }

    private val usbManager = context.getSystemService(Context.USB_SERVICE) as UsbManager
    private val storageManager = context.getSystemService(Context.STORAGE_SERVICE) as StorageManager
    private val mountLock = Any()

    private data class MountedDeviceSession(
        val deviceId: Int,
        val hardwareKey: String,
        val device: UsbMassStorageDevice
    )

    data class MountedPartitionVolume(
        val volumeId: String,
        val deviceId: Int,
        val partitionIndex: Int,
        val label: String,
        val fileSystem: FileSystem
    )

    private data class WriteSession(
        val volumeId: String,
        val targetPath: String,
        val isNtfs: Boolean,
        val usbFile: UsbFile?,
        var cursor: Long = 0L
    )

    private val deviceSessions = ConcurrentHashMap<Int, MountedDeviceSession>()
    private val mountedVolumes = ConcurrentHashMap<String, MountedPartitionVolume>()
    private val writeSessions = ConcurrentHashMap<String, WriteSession>()
    private val pendingPermissionCallbacks = ConcurrentHashMap<Int, (Boolean) -> Unit>()
    /** Hardware keys the user mounted (and has not ejected), allowing silent remount if USB suspends on screen lock. */
    private val desiredMountedDrives = ConcurrentHashMap.newKeySet<String>()
    private val autoRemountBlockedKeys = ConcurrentHashMap.newKeySet<String>()
    private val ejectingDeviceIds = ConcurrentHashMap.newKeySet<Int>()
    private val activeIoCountByDevice = ConcurrentHashMap<Int, AtomicInteger>()
    private var receiverRegistered = false

    private val usbReceiver = object : BroadcastReceiver() {
        override fun onReceive(ctx: Context?, intent: Intent?) {
            if (intent == null) return
            val device: UsbDevice? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                intent.getParcelableExtra(UsbManager.EXTRA_DEVICE, UsbDevice::class.java)
            } else {
                @Suppress("DEPRECATION")
                intent.getParcelableExtra(UsbManager.EXTRA_DEVICE)
            }
            when (intent.action) {
                ACTION_USB_PERMISSION -> {
                    val granted = intent.getBooleanExtra(UsbManager.EXTRA_PERMISSION_GRANTED, false)
                    val id = device?.deviceId ?: -1
                    pendingPermissionCallbacks.remove(id)?.invoke(granted)
                    emitHardwareEvent(
                        mapOf(
                            "type" to "permission",
                            "deviceId" to id,
                            "granted" to granted
                        )
                    )
                }
                UsbManager.ACTION_USB_DEVICE_ATTACHED -> {
                    if (device != null) {
                        val fallbackKey = "${device.vendorId}:${device.productId}:${device.productName ?: "usb"}"
                        autoRemountBlockedKeys.remove(fallbackKey)
                        autoRemountBlockedKeys.remove(usbHardwareKey(device))
                    }
                    emitHardwareEvent(
                        mapOf(
                            "type" to "attached",
                            "deviceId" to device?.deviceId
                        )
                    )
                }
                UsbManager.ACTION_USB_DEVICE_DETACHED -> {
                    val id = device?.deviceId
                    val sessionKey = if (id != null) deviceSessions[id]?.hardwareKey else null
                    if (sessionKey != null) {
                        autoRemountBlockedKeys.remove(sessionKey)
                    } else if (device != null) {
                        autoRemountBlockedKeys.remove(usbHardwareKey(device))
                    }
                    if (id != null) {
                        closeDeviceSession(id)
                    }
                    emitHardwareEvent(
                        mapOf(
                            "type" to "detached",
                            "deviceId" to id
                        )
                    )
                }
            }
        }
    }

    init {
        ensureNtfsCreatorRegistered()
        registerReceivers()
    }

    private fun ensureNtfsCreatorRegistered() {
        if (!creatorRegistered) {
            synchronized(UsbStorageCoordinator::class.java) {
                if (!creatorRegistered) {
                    UsbCommunicationFactory.underlyingUsbCommunication =
                        UsbCommunicationFactory.UnderlyingUsbCommunication.OTHER
                    UsbCommunicationFactory.registerCommunication(NovaUsbCommunicationCreator)
                    FileSystemFactory.registerFileSystem(NtfsFileSystemCreator(), 2)
                    creatorRegistered = true
                }
            }
        }
    }

    private fun registerReceivers() {
        if (receiverRegistered) return
        val filter = IntentFilter().apply {
            addAction(ACTION_USB_PERMISSION)
            addAction(UsbManager.ACTION_USB_DEVICE_ATTACHED)
            addAction(UsbManager.ACTION_USB_DEVICE_DETACHED)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            context.registerReceiver(usbReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            context.registerReceiver(usbReceiver, filter)
        }
        receiverRegistered = true
    }

    fun dispose() {
        if (receiverRegistered) {
            try {
                context.unregisterReceiver(usbReceiver)
            } catch (_: Exception) {}
            receiverRegistered = false
        }
        deviceSessions.keys.toList().forEach { closeDeviceSession(it) }
    }

    fun getVolume(volumeId: String): MountedPartitionVolume? = mountedVolumes[volumeId]

    fun listAllMountedUsbVolumes(): List<MountedPartitionVolume> = mountedVolumes.values.toList()

    fun getStorageOverview(): Map<String, Any?> {
        val hasAllFiles = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            Environment.isExternalStorageManager()
        } else {
            context.checkSelfPermission(android.Manifest.permission.WRITE_EXTERNAL_STORAGE) ==
                PackageManager.PERMISSION_GRANTED
        }
        val hasMedia = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            context.checkSelfPermission(android.Manifest.permission.READ_MEDIA_IMAGES) ==
                PackageManager.PERMISSION_GRANTED
        } else {
            context.checkSelfPermission(android.Manifest.permission.READ_EXTERNAL_STORAGE) ==
                PackageManager.PERMISSION_GRANTED
        }
        val supportsUsbHost = context.packageManager.hasSystemFeature(PackageManager.FEATURE_USB_HOST)

        val volumesOut = mutableListOf<Map<String, Any?>>()

        // 1. Internal Storage via verified StatFs
        val internalDir = Environment.getExternalStorageDirectory()
        val internalStats = safeStatFs(internalDir.absolutePath)
        volumesOut.add(
            mapOf(
                "id" to "internal",
                "label" to "Internal storage",
                "providerKind" to "internal",
                "filesystemFormat" to "Internal",
                "rootPath" to internalDir.absolutePath,
                "totalBytes" to internalStats?.first,
                "freeBytes" to internalStats?.second,
                "isRemovable" to false,
                "isUsb" to false,
                "isSdCard" to false,
                "status" to "mounted",
                "statusMessage" to if (hasAllFiles) null else "Grant All Files Access for full directory operations",
                "capabilities" to mapOf(
                    "canRead" to true,
                    "canWrite" to hasAllFiles,
                    "canCreateFolder" to hasAllFiles,
                    "canCreateFile" to hasAllFiles,
                    "canRename" to hasAllFiles,
                    "canMove" to hasAllFiles,
                    "canCopy" to true,
                    "canDelete" to hasAllFiles,
                    "canStreamRandomAccess" to true
                )
            )
        )

        // 2. OS-mounted removable StorageVolumes (SD cards & OS-mounted FAT32/exFAT USB drives)
        val osMountedVolumeLabels = mutableSetOf<String>()
        val osRemovableCount = countMountedOsUsbVolumes(volumesOut, osMountedVolumeLabels)

        // 3. Reconcile active USB Host sessions & silently remount any session-mounted drives
        //    that re-enumerated while the screen was off / paused (without re-scanning clean volumes).
        val attachedDevices = usbManager.deviceList.values.toList()
        val attachedIds = attachedDevices.map { it.deviceId }.toSet()
        for (staleId in deviceSessions.keys.toList()) {
            if (staleId !in attachedIds) {
                closeDeviceSession(staleId)
            }
        }
        for (dev in attachedDevices) {
            if (deviceSessions.containsKey(dev.deviceId) || ejectingDeviceIds.contains(dev.deviceId)) continue
            val info = inspectUsbInterface(dev)
            if (!info.isMassStorage) continue
            val key = usbHardwareKey(dev)
            if (desiredMountedDrives.contains(key) && usbManager.hasPermission(dev) && !autoRemountBlockedKeys.contains(key)) {
                try {
                    mountUsbDevice(dev.deviceId, false)
                } catch (_: Throwable) {
                    autoRemountBlockedKeys.add(key)
                }
            }
        }

        // 4. Actively mounted userspace USB volumes (libaums FAT32 + libntfs-3g NTFS).
        //    refreshStats() only re-scans $Bitmap when writes occurred since mount.
        for (vol in mountedVolumes.values) {
            if (vol.fileSystem is NtfsLibaumsFileSystem) {
                vol.fileSystem.refreshStats()
            }
            volumesOut.add(volumeToMap(vol))
        }

        // 5. Connected USB Host mass storage hardware list
        val usbOut = mutableListOf<Map<String, Any?>>()
        for (dev in attachedDevices) {
            val info = inspectUsbInterface(dev)
            if (!info.isMassStorage && !info.hasUaspOnly) continue
            val isMountedUserspace = deviceSessions.containsKey(dev.deviceId)
            val isMountedOs = osRemovableCount > 0 && !isMountedUserspace &&
                dev.productName != null && osMountedVolumeLabels.any {
                    it.contains(dev.productName ?: "", ignoreCase = true)
                }
            usbOut.add(
                mapOf(
                    "deviceId" to dev.deviceId,
                    "productName" to (dev.productName ?: "USB Storage Device"),
                    "manufacturerName" to (dev.manufacturerName ?: ""),
                    "vendorId" to dev.vendorId,
                    "productId" to dev.productId,
                    "hasPermission" to usbManager.hasPermission(dev),
                    "isMassStorage" to info.isMassStorage,
                    "isMountedByOs" to isMountedOs,
                    "hasUaspOnlyInterface" to info.hasUaspOnly
                )
            )
        }

        return mapOf(
            "permissions" to mapOf(
                "hasAllFilesAccess" to hasAllFiles,
                "hasMediaAccess" to hasMedia,
                "supportsUsbHost" to supportsUsbHost,
                "androidSdkInt" to Build.VERSION.SDK_INT
            ),
            "volumes" to volumesOut,
            "usbDevices" to usbOut
        )
    }

    fun findOsStorageVolume(volumeId: String): StorageVolume? {
        for (sv in storageManager.storageVolumes) {
            val id = "os_vol:${sv.uuid ?: sv.getDescription(context)}"
            if (id == volumeId) return sv
        }
        return null
    }

    fun requestUsbPermission(deviceId: Int, callback: (Boolean) -> Unit) {
        val device = usbManager.deviceList.values.firstOrNull { it.deviceId == deviceId }
        if (device == null) {
            callback(false)
            return
        }
        if (usbManager.hasPermission(device)) {
            callback(true)
            return
        }
        pendingPermissionCallbacks[deviceId] = callback
        val intent = Intent(ACTION_USB_PERMISSION).apply {
            setPackage(context.packageName)
        }
        val flags = PendingIntent.FLAG_MUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        val pendingIntent = PendingIntent.getBroadcast(context, deviceId, intent, flags)
        usbManager.requestPermission(device, pendingIntent)
    }

    fun mountUsbDevice(deviceId: Int, forceReadWriteNtfs: Boolean): List<Map<String, Any?>> = synchronized(mountLock) {
        @Suppress("UNUSED_VARIABLE")
        val unusedForceFlag = forceReadWriteNtfs // Safety policy: never force-clear dirty volumes.
        val usbDevice = usbManager.deviceList.values.firstOrNull { it.deviceId == deviceId }
            ?: throw NativeStorageException("USB_DISCONNECTED", "USB device not found or disconnected.")

        if (!usbManager.hasPermission(usbDevice)) {
            throw NativeStorageException("PERMISSION_DENIED", "USB permission not granted.")
        }

        val info = inspectUsbInterface(usbDevice)
        if (info.hasUaspOnly && !info.isMassStorage) {
            throw NativeStorageException(
                "UNSUPPORTED_TRANSPORT",
                "This USB enclosure exposes UASP only without a Bulk-Only Transport (BOT) fallback."
            )
        }

        val hwKey = usbHardwareKey(usbDevice)
        autoRemountBlockedKeys.remove(hwKey)

        // Return existing mount without re-scanning if already mounted cleanly.
        val existingSession = deviceSessions[deviceId]
        if (existingSession != null) {
            val existingVols = mountedVolumes.values
                .filter { it.deviceId == deviceId }
                .sortedBy { it.partitionIndex }
                .map { volumeToMap(it) }
            if (existingVols.isNotEmpty()) {
                return existingVols
            }
        }

        // Cleanly clear any stale partial state if needed.
        val closedExisting = closeDeviceSession(deviceId)
        if (closedExisting) {
            try {
                Thread.sleep(80L)
            } catch (_: InterruptedException) {}
        }

        val matchingDevices = UsbMassStorageDevice.getMassStorageDevices(context)
            .filter { it.usbDevice.deviceId == deviceId }
        if (matchingDevices.isEmpty()) {
            throw NativeStorageException(
                "UNSUPPORTED_TRANSPORT",
                "No SCSI Bulk-Only Transport mass-storage interface found."
            )
        }

        val hasOsRemovable = storageManager.storageVolumes.any {
            !it.isPrimary && it.state == Environment.MEDIA_MOUNTED
        }

        val mountedMaps = mutableListOf<Map<String, Any?>>()
        var lastError: Throwable? = null
        val keyHex = hwKey.hashCode().toUInt().toString(16)

        for (interfaceIndex in matchingDevices.indices) {
            try {
                val activeDevice = UsbInitDiagnostics.retryUsbInit { attempt ->
                    // Re-query on retry so libaums allocates a fresh UsbDeviceConnection / UsbCommunication.
                    val candidate = if (attempt == 0) {
                        matchingDevices[interfaceIndex]
                    } else {
                        UsbMassStorageDevice.getMassStorageDevices(context)
                            .filter { it.usbDevice.deviceId == deviceId }
                            .getOrNull(interfaceIndex)
                            ?: throw NativeStorageException(
                                "USB_DISCONNECTED",
                                "USB device disconnected during SCSI initialization."
                            )
                    }
                    NovaUsbCommunicationCreator.forceBotResetOnOpen.set(attempt > 0)
                    try {
                        candidate.init()
                        candidate
                    } catch (t: Throwable) {
                        runCatching { candidate.close() }
                        throw t
                    } finally {
                        NovaUsbCommunicationCreator.forceBotResetOnOpen.set(false)
                    }
                }

                if (activeDevice.partitions.isEmpty()) {
                    runCatching { activeDevice.close() }
                    continue
                }

                deviceSessions[deviceId] = MountedDeviceSession(deviceId, hwKey, activeDevice)
                var partitionError: Throwable? = null
                activeDevice.partitions.forEachIndexed { index, partition ->
                    try {
                        val fs = partition.fileSystem
                        val volId = "usb_${keyHex}_p$index"
                        val label = when {
                            fs.volumeLabel.isNotBlank() -> fs.volumeLabel
                            else -> "${usbDevice.productName ?: "USB Drive"} (${index + 1})"
                        }
                        val vol = MountedPartitionVolume(
                            volumeId = volId,
                            deviceId = deviceId,
                            partitionIndex = index,
                            label = label,
                            fileSystem = fs
                        )
                        mountedVolumes[volId] = vol
                        mountedMaps.add(volumeToMap(vol))
                    } catch (t: Throwable) {
                        partitionError = t
                    }
                }

                if (mountedMaps.isNotEmpty()) {
                    desiredMountedDrives.add(hwKey)
                    return mountedMaps
                }
                closeDeviceSession(deviceId)
                if (partitionError != null) {
                    lastError = partitionError
                }
            } catch (e: NativeStorageException) {
                throw e
            } catch (t: Throwable) {
                lastError = t
            }
        }

        if (lastError != null) {
            val mountEx = generateSequence(lastError) { it.cause }.filterIsInstance<NtfsMountException>().firstOrNull()
            if (mountEx != null) {
                val code = if (mountEx.healthCode == 4) "CORRUPT_NTFS" else "UNSUPPORTED_FS"
                throw NativeStorageException(code, mountEx.diagnostic)
            }
            val (code, message) = UsbInitDiagnostics.classifyInitFailure(lastError, hasOsRemovable)
            throw NativeStorageException(code, message)
        }

        return mountedMaps
    }

    /**
     * Safely ejects an attached USB storage device:
     * 1. Rejects new filesystem requests for this device.
     * 2. Verifies no write sessions or active I/O operations remain open.
     * 3. Syncs filesystem metadata and unmounts NTFS cleanly (checking exit status).
     * 4. Issues SCSI SYNCHRONIZE CACHE(10) over USB BOT before closing connection.
     */
    fun ejectUsbDevice(deviceId: Int) = synchronized(mountLock) {
        val activeSessionsForDevice = writeSessions.values.any { session ->
            mountedVolumes[session.volumeId]?.deviceId == deviceId
        }
        if (activeSessionsForDevice) {
            throw NativeStorageException(
                "TRANSFER_IN_PROGRESS",
                "A file write or copy operation is currently running on this USB drive. Wait for it to finish or cancel it first."
            )
        }

        ejectingDeviceIds.add(deviceId)
        try {
            val deadline = System.currentTimeMillis() + 4000L
            while (true) {
                val pending = activeIoCountByDevice[deviceId]?.get() ?: 0
                if (pending <= 0) break
                if (System.currentTimeMillis() >= deadline) {
                    throw NativeStorageException(
                        "TRANSFER_IN_PROGRESS",
                        "Pending filesystem operations did not finish cleanly. Safe eject aborted to protect data."
                    )
                }
                try {
                    Thread.sleep(20L)
                } catch (_: InterruptedException) {
                    Thread.currentThread().interrupt()
                    throw NativeStorageException("CANCELLED", "Safe eject interrupted.")
                }
            }

            val volsToUnmount = mountedVolumes.values.filter { it.deviceId == deviceId }
            for (vol in volsToUnmount) {
                val fs = vol.fileSystem
                if (fs is NtfsLibaumsFileSystem) {
                    val syncRc = runCatching { fs.syncVolume() }.getOrElse { -5 }
                    if (syncRc != 0) {
                        throw NativeStorageException(
                            "EJECT_FAILED",
                            "Failed to synchronize NTFS metadata to disk (code=$syncRc). Volume kept mounted."
                        )
                    }
                    val umountRc = fs.close()
                    if (umountRc != 0) {
                        throw NativeStorageException(
                            "EJECT_FAILED",
                            "Clean NTFS unmount failed (code=$umountRc). Check transfers before unplugging."
                        )
                    }
                }
                mountedVolumes.remove(vol.volumeId)
            }

            // Flush hardware controller write cache before releasing the USB BOT interface.
            NovaUsbCommunicationCreator.flushScsiCacheForDevice(deviceId)

            val session = deviceSessions.remove(deviceId)
            try {
                session?.device?.close()
            } catch (t: Throwable) {
                throw NativeStorageException(
                    "EJECT_FAILED",
                    "USB interface close failed: ${t.message}"
                )
            }

            session?.hardwareKey?.let { key ->
                desiredMountedDrives.remove(key)
                autoRemountBlockedKeys.remove(key)
            }
            usbManager.deviceList.values.firstOrNull { it.deviceId == deviceId }?.let { dev ->
                val key = usbHardwareKey(dev)
                desiredMountedDrives.remove(key)
                autoRemountBlockedKeys.remove(key)
            }
        } finally {
            ejectingDeviceIds.remove(deviceId)
        }
    }

    private inline fun <T> withDeviceIo(deviceId: Int, block: () -> T): T {
        if (ejectingDeviceIds.contains(deviceId)) {
            throw NativeStorageException("USB_EJECTING", "USB drive is currently being safely ejected.")
        }
        val counter = activeIoCountByDevice.computeIfAbsent(deviceId) { AtomicInteger(0) }
        counter.incrementAndGet()
        try {
            if (ejectingDeviceIds.contains(deviceId)) {
                throw NativeStorageException("USB_EJECTING", "USB drive is currently being safely ejected.")
            }
            return block()
        } finally {
            counter.decrementAndGet()
        }
    }

    private fun usbHardwareKey(device: UsbDevice): String {
        val serial = runCatching {
            if (usbManager.hasPermission(device)) device.serialNumber else null
        }.getOrNull()?.takeIf { it.isNotBlank() }
        return "${device.vendorId}:${device.productId}:${serial ?: device.productName ?: "usb"}"
    }

    @Synchronized
    private fun closeDeviceSession(deviceId: Int): Boolean {
        val toRemove = mountedVolumes.values.filter { it.deviceId == deviceId }
        for (vol in toRemove) {
            mountedVolumes.remove(vol.volumeId)
            writeSessions.entries.removeIf { it.value.volumeId == vol.volumeId }
            val fs = vol.fileSystem
            if (fs is NtfsLibaumsFileSystem) {
                fs.close()
            }
        }
        val session = deviceSessions.remove(deviceId)
        try {
            session?.device?.close()
        } catch (_: Exception) {}
        return session != null || toRemove.isNotEmpty()
    }

    fun listUsbDirectory(volumeId: String, path: String, includeHidden: Boolean): List<Map<String, Any?>> {
        val vol = requireVolume(volumeId)
        return withDeviceIo(vol.deviceId) {
            val fs = vol.fileSystem
            if (fs is NtfsLibaumsFileSystem) {
                val clean = normalizeVirtualPath(path)
                fs.listDirectory(clean, includeHidden).map { entry ->
                    ntfsEntryToMap(buildChildPath(clean, entry.name), entry)
                }
            } else {
                val dir = resolveUsbFile(fs.rootDirectory, path)
                    ?: throw NativeStorageException("NOT_FOUND", "Directory not found: $path")
                if (!dir.isDirectory) {
                    throw NativeStorageException("INVALID_PATH", "Not a directory: $path")
                }
                val clean = normalizeVirtualPath(path)
                dir.listFiles()
                    .filter { includeHidden || !it.name.startsWith(".") }
                    .map { child -> fat32FileToMap(buildChildPath(clean, child.name), child) }
            }
        }
    }

    fun statUsbEntry(volumeId: String, path: String): Map<String, Any?>? {
        val vol = requireVolume(volumeId)
        return withDeviceIo(vol.deviceId) {
            val fs = vol.fileSystem
            val clean = normalizeVirtualPath(path)
            if (fs is NtfsLibaumsFileSystem) {
                val entry = fs.stat(clean) ?: return@withDeviceIo null
                ntfsEntryToMap(clean, entry)
            } else {
                val file = resolveUsbFile(fs.rootDirectory, clean) ?: return@withDeviceIo null
                fat32FileToMap(clean, file)
            }
        }
    }

    fun createUsbDirectory(volumeId: String, parentPath: String, name: String): Map<String, Any?> {
        validateEntryName(name)
        val vol = requireVolume(volumeId)
        ensureWritable(vol)
        return withDeviceIo(vol.deviceId) {
            val cleanParent = normalizeVirtualPath(parentPath)
            val childPath = buildChildPath(cleanParent, name)
            val fs = vol.fileSystem
            if (fs is NtfsLibaumsFileSystem) {
                val rc = fs.createDirectory(cleanParent, name)
                mapNativeErrno(rc)
                NovaUsbCommunicationCreator.flushScsiCacheForDevice(vol.deviceId)
                val created = fs.stat(childPath)
                    ?: throw NativeStorageException("IO_ERROR", "Created folder could not be verified.")
                ntfsEntryToMap(childPath, created)
            } else {
                val parent = resolveUsbFile(fs.rootDirectory, cleanParent)
                    ?: throw NativeStorageException("NOT_FOUND", "Parent folder not found: $parentPath")
                if (parent.search(name) != null) {
                    throw NativeStorageException("ALREADY_EXISTS", "Folder \"$name\" already exists.")
                }
                val created = parent.createDirectory(name)
                fat32FileToMap(childPath, created)
            }
        }
    }

    fun createUsbFile(volumeId: String, parentPath: String, name: String): Map<String, Any?> {
        validateEntryName(name)
        val vol = requireVolume(volumeId)
        ensureWritable(vol)
        return withDeviceIo(vol.deviceId) {
            val cleanParent = normalizeVirtualPath(parentPath)
            val childPath = buildChildPath(cleanParent, name)
            val fs = vol.fileSystem
            if (fs is NtfsLibaumsFileSystem) {
                val rc = fs.createFile(cleanParent, name)
                mapNativeErrno(rc)
                NovaUsbCommunicationCreator.flushScsiCacheForDevice(vol.deviceId)
                val created = fs.stat(childPath)
                    ?: throw NativeStorageException("IO_ERROR", "Created file could not be verified.")
                ntfsEntryToMap(childPath, created)
            } else {
                val parent = resolveUsbFile(fs.rootDirectory, cleanParent)
                    ?: throw NativeStorageException("NOT_FOUND", "Parent folder not found: $parentPath")
                if (parent.search(name) != null) {
                    throw NativeStorageException("ALREADY_EXISTS", "File \"$name\" already exists.")
                }
                val created = parent.createFile(name)
                fat32FileToMap(childPath, created)
            }
        }
    }

    fun renameUsbEntry(volumeId: String, path: String, newName: String): Map<String, Any?> {
        val clean = normalizeVirtualPath(path)
        val parent = parentPathOf(clean)
        return moveUsbEntry(volumeId, clean, parent, newName)
    }

    fun moveUsbEntry(
        volumeId: String,
        sourcePath: String,
        targetParentPath: String,
        newName: String
    ): Map<String, Any?> {
        validateEntryName(newName)
        val vol = requireVolume(volumeId)
        ensureWritable(vol)
        return withDeviceIo(vol.deviceId) {
            val cleanSrc = normalizeVirtualPath(sourcePath)
            val cleanDstParent = normalizeVirtualPath(targetParentPath)
            val dstFull = buildChildPath(cleanDstParent, newName)
            val fs = vol.fileSystem

            if (fs is NtfsLibaumsFileSystem) {
                val rc = fs.renameOrMove(cleanSrc, cleanDstParent, newName)
                mapNativeErrno(rc)
                NovaUsbCommunicationCreator.flushScsiCacheForDevice(vol.deviceId)
                val moved = fs.stat(dstFull)
                    ?: throw NativeStorageException("IO_ERROR", "Moved item could not be verified.")
                ntfsEntryToMap(dstFull, moved)
            } else {
                val srcFile = resolveUsbFile(fs.rootDirectory, cleanSrc)
                    ?: throw NativeStorageException("NOT_FOUND", "Source not found: $sourcePath")
                val dstParentFile = resolveUsbFile(fs.rootDirectory, cleanDstParent)
                    ?: throw NativeStorageException("NOT_FOUND", "Target folder not found: $targetParentPath")
                if (dstParentFile.search(newName) != null) {
                    throw NativeStorageException("ALREADY_EXISTS", "Destination already exists: $dstFull")
                }
                if (parentPathOf(cleanSrc) != cleanDstParent) {
                    srcFile.moveTo(dstParentFile)
                }
                if (srcFile.name != newName) {
                    srcFile.name = newName
                }
                fat32FileToMap(dstFull, srcFile)
            }
        }
    }

    fun deleteUsbEntry(volumeId: String, path: String, recursive: Boolean) {
        val vol = requireVolume(volumeId)
        ensureWritable(vol)
        withDeviceIo(vol.deviceId) {
            val clean = normalizeVirtualPath(path)
            if (clean == "/") {
                throw NativeStorageException("INVALID_PATH", "Cannot delete root directory.")
            }
            val fs = vol.fileSystem
            if (fs is NtfsLibaumsFileSystem) {
                val rc = fs.delete(clean)
                mapNativeErrno(rc)
                NovaUsbCommunicationCreator.flushScsiCacheForDevice(vol.deviceId)
            } else {
                val target = resolveUsbFile(fs.rootDirectory, clean)
                    ?: throw NativeStorageException("NOT_FOUND", "Item not found: $path")
                deleteFat32Recursive(target, recursive)
            }
        }
    }

    fun readUsbFileChunk(volumeId: String, path: String, offset: Long, length: Int): ByteArray {
        val vol = requireVolume(volumeId)
        return withDeviceIo(vol.deviceId) {
            val clean = normalizeVirtualPath(path)
            val fs = vol.fileSystem
            if (fs is NtfsLibaumsFileSystem) {
                fs.readFile(clean, offset, length)
            } else {
                val file = resolveUsbFile(fs.rootDirectory, clean)
                    ?: throw NativeStorageException("NOT_FOUND", "File not found: $path")
                if (file.isDirectory) {
                    throw NativeStorageException("INVALID_PATH", "Cannot read directory as bytes.")
                }
                val remaining = maxOf(0L, file.length - offset)
                val toRead = minOf(length.toLong(), remaining).toInt()
                if (toRead <= 0) {
                    ByteArray(0)
                } else {
                    val buf = ByteBuffer.allocate(toRead)
                    file.read(offset, buf)
                    buf.array()
                }
            }
        }
    }

    fun openUsbWriteSession(
        volumeId: String,
        parentPath: String,
        fileName: String,
        overwrite: Boolean
    ): String {
        validateEntryName(fileName)
        val vol = requireVolume(volumeId)
        ensureWritable(vol)
        return withDeviceIo(vol.deviceId) {
            val cleanParent = normalizeVirtualPath(parentPath)
            val targetPath = buildChildPath(cleanParent, fileName)
            val fs = vol.fileSystem
            val sessionId = UUID.randomUUID().toString()

            if (fs is NtfsLibaumsFileSystem) {
                val existing = fs.stat(targetPath)
                if (existing != null) {
                    if (!overwrite) {
                        throw NativeStorageException("ALREADY_EXISTS", "File \"$fileName\" already exists.")
                    }
                    if (existing.isDirectory) {
                        throw NativeStorageException("ALREADY_EXISTS", "Cannot overwrite a folder with a file.")
                    }
                    mapNativeErrno(fs.truncateFile(targetPath, 0L))
                } else {
                    mapNativeErrno(fs.createFile(cleanParent, fileName))
                }
                writeSessions[sessionId] = WriteSession(
                    volumeId = volumeId,
                    targetPath = targetPath,
                    isNtfs = true,
                    usbFile = null,
                    cursor = 0L
                )
                sessionId
            } else {
                val parentDir = resolveUsbFile(fs.rootDirectory, cleanParent)
                    ?: throw NativeStorageException("NOT_FOUND", "Parent folder not found: $parentPath")
                val existingFat = parentDir.search(fileName)
                if (existingFat != null) {
                    if (!overwrite) {
                        throw NativeStorageException("ALREADY_EXISTS", "File \"$fileName\" already exists.")
                    }
                    existingFat.delete()
                }
                val created = parentDir.createFile(fileName)
                writeSessions[sessionId] = WriteSession(
                    volumeId = volumeId,
                    targetPath = targetPath,
                    isNtfs = false,
                    usbFile = created,
                    cursor = 0L
                )
                sessionId
            }
        }
    }

    fun writeUsbChunk(sessionId: String, bytes: ByteArray) {
        val session = writeSessions[sessionId]
            ?: throw NativeStorageException("IO_ERROR", "Write session closed or invalid.")
        val vol = requireVolume(session.volumeId)
        if (bytes.isEmpty()) return

        withDeviceIo(vol.deviceId) {
            if (session.isNtfs) {
                val fs = vol.fileSystem as NtfsLibaumsFileSystem
                val written = fs.writeFile(session.targetPath, session.cursor, bytes)
                if (written < 0) {
                    mapNativeErrno(written.toInt())
                }
                session.cursor += written
            } else {
                val usbFile = session.usbFile
                    ?: throw NativeStorageException("IO_ERROR", "Missing FAT32 file handle.")
                if (session.cursor + bytes.size > FAT32_MAX_FILE_BYTES) {
                    throw NativeStorageException(
                        "FILE_TOO_LARGE",
                        "Exceeds FAT32 4 GiB maximum file size."
                    )
                }
                usbFile.write(session.cursor, ByteBuffer.wrap(bytes))
                session.cursor += bytes.size.toLong()
            }
        }
    }

    fun commitUsbWriteSession(sessionId: String, modifiedMs: Long? = null): Map<String, Any?> {
        val session = writeSessions.remove(sessionId)
            ?: throw NativeStorageException("IO_ERROR", "Write session not found.")
        val vol = requireVolume(session.volumeId)
        return withDeviceIo(vol.deviceId) {
            val fs = vol.fileSystem
            if (!session.isNtfs) {
                session.usbFile?.flush()
                session.usbFile?.close()
            } else if (fs is NtfsLibaumsFileSystem) {
                if (modifiedMs != null && modifiedMs > 0L) {
                    fs.setModifiedTime(session.targetPath, modifiedMs)
                }
                val syncRc = fs.syncVolume()
                if (syncRc != 0) {
                    mapNativeErrno(syncRc)
                }
            }
            NovaUsbCommunicationCreator.flushScsiCacheForDevice(vol.deviceId)
            statUsbEntry(session.volumeId, session.targetPath)
                ?: throw NativeStorageException("IO_ERROR", "Committed file could not be verified.")
        }
    }

    fun setUsbModifiedTime(volumeId: String, path: String, modifiedMs: Long) {
        if (modifiedMs <= 0L) return
        val vol = requireVolume(volumeId)
        ensureWritable(vol)
        withDeviceIo(vol.deviceId) {
            val fs = vol.fileSystem
            if (fs is NtfsLibaumsFileSystem) {
                val clean = normalizeVirtualPath(path)
                mapNativeErrno(fs.setModifiedTime(clean, modifiedMs))
                NovaUsbCommunicationCreator.flushScsiCacheForDevice(vol.deviceId)
            }
        }
    }

    fun abortUsbWriteSession(sessionId: String) {
        val session = writeSessions.remove(sessionId) ?: return
        try {
            val vol = mountedVolumes[session.volumeId]
            if (vol != null) {
                withDeviceIo(vol.deviceId) {
                    if (!session.isNtfs) {
                        session.usbFile?.close()
                        session.usbFile?.delete()
                    } else {
                        val fs = vol.fileSystem as? NtfsLibaumsFileSystem
                        fs?.delete(session.targetPath)
                    }
                }
            } else if (!session.isNtfs) {
                session.usbFile?.close()
            }
        } catch (_: Exception) {}
    }

    private fun countMountedOsUsbVolumes(
        volumesOut: MutableList<Map<String, Any?>>,
        labelsOut: MutableSet<String>
    ): Int {
        var count = 0
        for (sv in storageManager.storageVolumes) {
            if (sv.isPrimary) continue
            if (sv.state != Environment.MEDIA_MOUNTED) continue
            val desc = sv.getDescription(context)
            labelsOut.add(desc)
            count++

            val dirPath = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                sv.directory?.absolutePath
            } else {
                null
            }
            val stats = dirPath?.let { safeStatFs(it) }
            val volId = "os_vol:${sv.uuid ?: desc}"

            volumesOut.add(
                mapOf(
                    "id" to volId,
                    "label" to desc,
                    "providerKind" to "saf",
                    "filesystemFormat" to "OS Mounted",
                    "rootPath" to (dirPath ?: "/"),
                    "totalBytes" to stats?.first,
                    "freeBytes" to stats?.second,
                    "isRemovable" to sv.isRemovable,
                    "isUsb" to !desc.contains("SD", ignoreCase = true),
                    "isSdCard" to desc.contains("SD", ignoreCase = true),
                    "status" to "requiresPermission",
                    "statusMessage" to "Mounted by Android. Tap to grant folder access via SAF.",
                    "capabilities" to mapOf(
                        "canRead" to true,
                        "canWrite" to true,
                        "canCreateFolder" to true,
                        "canCreateFile" to true,
                        "canRename" to true,
                        "canMove" to true,
                        "canCopy" to true,
                        "canDelete" to true,
                        "canStreamRandomAccess" to true
                    )
                )
            )
        }
        return count
    }

    private fun volumeToMap(vol: MountedPartitionVolume): Map<String, Any?> {
        val fs = vol.fileSystem
        return when (fs) {
            is NtfsLibaumsFileSystem -> {
                val statusStr = if (fs.isReadOnly) "readOnly" else "mounted"
                val healthStr = when (fs.healthCode) {
                    0 -> "healthy"
                    1 -> "dirtyVolume"
                    2 -> "dirtyLogFile"
                    3 -> "windowsFastStartupOrCache"
                    4 -> "corrupt"
                    else -> "unsupported"
                }
                val statusMsg = when (fs.healthCode) {
                    0 -> null
                    1 -> "NTFS volume dirty bit (\$Volume) is set; mounted read-only to protect data. Connect to Windows and run chkdsk X: /f."
                    2 -> "NTFS journal (\$LogFile) was not cleanly closed on Windows; mounted read-only to protect data. Connect to Windows and run chkdsk X: /f."
                    3 -> "Windows Fast Startup, hibernation (hiberfil.sys), or cached metadata detected; mounted read-only to protect data."
                    4 -> "NTFS structural error detected; mounted read-only. Connect to Windows and run chkdsk X: /f."
                    else -> fs.diagnostic.ifBlank { "NTFS volume mounted read-only." }
                }
                mapOf(
                    "id" to vol.volumeId,
                    "label" to vol.label,
                    "providerKind" to "usbNtfs",
                    "filesystemFormat" to "NTFS",
                    "rootPath" to "/",
                    "totalBytes" to fs.capacity,
                    "freeBytes" to fs.freeSpace,
                    "isRemovable" to true,
                    "isUsb" to true,
                    "isSdCard" to false,
                    "status" to statusStr,
                    "healthState" to healthStr,
                    "statusMessage" to statusMsg,
                    "diagnosticDetail" to fs.diagnostic,
                    "usbDeviceId" to vol.deviceId,
                    "partitionIndex" to vol.partitionIndex,
                    "capabilities" to mapOf(
                        "canRead" to true,
                        "canWrite" to !fs.isReadOnly,
                        "canCreateFolder" to !fs.isReadOnly,
                        "canCreateFile" to !fs.isReadOnly,
                        "canRename" to !fs.isReadOnly,
                        "canMove" to !fs.isReadOnly,
                        "canCopy" to true,
                        "canDelete" to !fs.isReadOnly,
                        "canStreamRandomAccess" to true
                    )
                )
            }
            is Fat32FileSystem -> {
                mapOf(
                    "id" to vol.volumeId,
                    "label" to vol.label,
                    "providerKind" to "usbFat32",
                    "filesystemFormat" to "FAT32",
                    "rootPath" to "/",
                    "totalBytes" to fs.capacity,
                    "freeBytes" to fs.freeSpace,
                    "isRemovable" to true,
                    "isUsb" to true,
                    "isSdCard" to false,
                    "status" to "mounted",
                    "statusMessage" to "Accessed via USB Host (libaums)",
                    "usbDeviceId" to vol.deviceId,
                    "partitionIndex" to vol.partitionIndex,
                    "capabilities" to mapOf(
                        "canRead" to true,
                        "canWrite" to true,
                        "canCreateFolder" to true,
                        "canCreateFile" to true,
                        "canRename" to true,
                        "canMove" to true,
                        "canCopy" to true,
                        "canDelete" to true,
                        "canStreamRandomAccess" to true,
                        "maxFileSizeBytes" to FAT32_MAX_FILE_BYTES
                    )
                )
            }
            else -> {
                mapOf(
                    "id" to vol.volumeId,
                    "label" to vol.label,
                    "providerKind" to "unknown",
                    "filesystemFormat" to "Unsupported",
                    "rootPath" to "/",
                    "isRemovable" to true,
                    "isUsb" to true,
                    "status" to "unsupported",
                    "usbDeviceId" to vol.deviceId,
                    "partitionIndex" to vol.partitionIndex
                )
            }
        }
    }

    private fun ntfsEntryToMap(path: String, entry: NtfsNativeEntry): Map<String, Any?> {
        return mapOf(
            "id" to "ntfs:$path",
            "path" to path,
            "name" to entry.name,
            "isDirectory" to entry.isDirectory,
            "sizeBytes" to if (entry.isDirectory) 0L else entry.sizeBytes,
            "modifiedMs" to entry.modifiedMs,
            "isHidden" to entry.isHidden,
            "isReadOnly" to entry.isReadOnly,
            "externalUri" to null
        )
    }

    private fun fat32FileToMap(path: String, file: UsbFile): Map<String, Any?> {
        return mapOf(
            "id" to "fat32:$path",
            "path" to path,
            "name" to file.name,
            "isDirectory" to file.isDirectory,
            "sizeBytes" to if (file.isDirectory) 0L else file.length,
            "modifiedMs" to file.lastModified(),
            "isHidden" to file.name.startsWith("."),
            "isReadOnly" to false,
            "externalUri" to null
        )
    }

    private fun requireVolume(volumeId: String): MountedPartitionVolume {
        return mountedVolumes[volumeId]
            ?: throw NativeStorageException("USB_DISCONNECTED", "USB volume is disconnected or unmounted.")
    }

    private fun ensureWritable(vol: MountedPartitionVolume) {
        val fs = vol.fileSystem
        if (fs is NtfsLibaumsFileSystem && fs.isReadOnly) {
            throw NativeStorageException("READ_ONLY", "NTFS volume is mounted read-only.")
        }
    }

    private fun resolveUsbFile(root: UsbFile, virtualPath: String): UsbFile? {
        val clean = normalizeVirtualPath(virtualPath)
        if (clean == "/") return root
        val parts = clean.split('/').filter { it.isNotEmpty() }
        var cur: UsbFile = root
        for (part in parts) {
            cur = cur.search(part) ?: return null
        }
        return cur
    }

    private fun deleteFat32Recursive(target: UsbFile, recursive: Boolean) {
        if (target.isDirectory) {
            val children = target.listFiles()
            if (children.isNotEmpty() && !recursive) {
                throw NativeStorageException("IO_ERROR", "Directory is not empty.")
            }
            for (child in children) {
                deleteFat32Recursive(child, true)
            }
        }
        target.delete()
    }

    private fun validateEntryName(name: String) {
        if (name.isEmpty() || name == "." || name == "..") {
            throw NativeStorageException("INVALID_PATH", "Invalid name: \"$name\"")
        }
        if (name.length > 255) {
            throw NativeStorageException("INVALID_PATH", "Filename exceeds 255 characters.")
        }
        if (name.endsWith(' ') || name.endsWith('.')) {
            throw NativeStorageException("INVALID_PATH", "Filename cannot end with a space or period.")
        }
        for (ch in name) {
            if (ch.code < 0x20 || ch in "<>:\"/\\|?*") {
                throw NativeStorageException("INVALID_PATH", "Filename contains unsupported characters.")
            }
        }
    }

    private fun normalizeVirtualPath(path: String): String {
        val trimmed = path.trim()
        if (trimmed.isEmpty() || trimmed == "/") return "/"
        val parts = trimmed.split('/').filter { it.isNotEmpty() && it != "." }
        if (parts.any { it == ".." }) {
            throw NativeStorageException("INVALID_PATH", "Invalid path traversal.")
        }
        return "/" + parts.joinToString("/")
    }

    private fun buildChildPath(parent: String, name: String): String {
        return if (parent == "/") "/$name" else "$parent/$name"
    }

    private fun parentPathOf(path: String): String {
        val idx = path.lastIndexOf('/')
        return if (idx <= 0) "/" else path.substring(0, idx)
    }

    private fun safeStatFs(path: String): Pair<Long, Long>? {
        return try {
            val s = StatFs(path)
            Pair(s.totalBytes, s.availableBytes)
        } catch (_: Exception) {
            null
        }
    }

    private data class UsbTransportInfo(val isMassStorage: Boolean, val hasUaspOnly: Boolean)

    private fun inspectUsbInterface(device: UsbDevice): UsbTransportInfo {
        var hasBot = false
        var hasUasp = false
        for (i in 0 until device.interfaceCount) {
            val intf = device.getInterface(i)
            if (intf.interfaceClass == UsbConstants.USB_CLASS_MASS_STORAGE &&
                intf.interfaceSubclass == 0x06
            ) {
                if (intf.interfaceProtocol == 0x50) hasBot = true
                if (intf.interfaceProtocol == 0x62) hasUasp = true
            }
        }
        return UsbTransportInfo(isMassStorage = hasBot, hasUaspOnly = hasUasp && !hasBot)
    }

    private fun mapNativeErrno(rc: Int) {
        if (rc >= 0) return
        val err = -rc
        when (err) {
            2 -> throw NativeStorageException("NOT_FOUND", "NTFS file or directory not found.")
            17 -> throw NativeStorageException("ALREADY_EXISTS", "Target already exists on NTFS drive.")
            22 -> throw NativeStorageException("INVALID_PATH", "Invalid NTFS path or filename.")
            28 -> throw NativeStorageException("INSUFFICIENT_SPACE", "Insufficient space on NTFS drive.")
            30 -> throw NativeStorageException("READ_ONLY", "NTFS drive is read-only.")
            36 -> throw NativeStorageException("INVALID_PATH", "NTFS filename or path is too long (max 255 characters).")
            else -> throw NativeStorageException("IO_ERROR", "NTFS operation failed (errno=$err).")
        }
    }
}
