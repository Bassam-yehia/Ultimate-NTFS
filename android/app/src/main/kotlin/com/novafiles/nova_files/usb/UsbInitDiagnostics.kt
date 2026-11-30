package com.novafiles.nova_files.usb

import java.io.IOException

/**
 * Retry policy and diagnostic classifier for USB Host / SCSI mass-storage initialization.
 * Kept free of Android framework classes so it is directly unit-testable on the JVM.
 */
object UsbInitDiagnostics {
    val DEFAULT_INIT_RETRY_BACKOFF_MS: LongArray = longArrayOf(150L, 350L, 700L)

    fun <T> retryUsbInit(
        backoffMs: LongArray = DEFAULT_INIT_RETRY_BACKOFF_MS,
        sleep: (Long) -> Unit = { Thread.sleep(it) },
        onAttemptFailed: (attemptIndex: Int, error: Throwable) -> Unit = { _, _ -> },
        block: (attemptIndex: Int) -> T,
    ): T {
        var lastError: Throwable? = null
        for (attempt in 0..backoffMs.size) {
            try {
                return block(attempt)
            } catch (t: Throwable) {
                lastError = t
                onAttemptFailed(attempt, t)
                val maxRetryAttempt = if (hasLongTransferTimeout(t)) 1 else backoffMs.size
                if (attempt >= maxRetryAttempt || !isTransientScsiOrUsbFailure(t)) {
                    throw t
                }
                val delay = backoffMs[attempt]
                if (delay > 0L) {
                    sleep(delay)
                }
            }
        }
        throw lastError ?: IOException("USB storage initialization failed.")
    }

    private fun hasLongTransferTimeout(error: Throwable): Boolean {
        val elapsedRegex = Regex("""elapsed=(\d+)ms""")
        return generateSequence(error) { it.cause }.take(8).any { t ->
            val msg = t.message.orEmpty()
            elapsedRegex.findAll(msg).any { match ->
                (match.groupValues[1].toLongOrNull() ?: 0L) >= 3500L
            }
        }
    }

    fun isTransientScsiOrUsbFailure(error: Throwable): Boolean {
        val chain = generateSequence(error) { it.cause }.take(8).toList()

        // Never waste retry budget on permanent permission, exclusive lock, or non-disk conditions.
        for (t in chain) {
            val cls = t::class.java.simpleName
            val msg = t.message.orEmpty().lowercase()
            if (
                cls == "NtfsMountException" ||
                cls == "MediaNotInserted" ||
                cls == "UnsupportedPartitionTableException" ||
                cls == "UnsupportedFileSystemException" ||
                msg.contains("missing permission") ||
                msg.contains("could not claim interface") ||
                msg.contains("deviceconnection is null") ||
                msg.contains("unsupported peripheralqualifier") ||
                msg.contains("unsupported_transport")
            ) {
                return false
            }
        }

        for (t in chain) {
            val cls = t::class.java.simpleName
            val msg = t.message.orEmpty().lowercase()
            if (
                cls == "UnitAttention" ||
                cls == "NotReadyTryAgain" ||
                cls == "InitRequired" ||
                cls == "PipeException" ||
                cls == "NotReady" ||
                msg.contains("scsi init") ||
                msg.contains("unit attention") ||
                msg.contains("max_recovery_attempts") ||
                msg.contains("not ready") ||
                msg.contains("try again") ||
                msg.contains("reinitializing device") ||
                msg.contains("requestwait failed") ||
                msg.contains("could not read from device") ||
                msg.contains("writing all bytes on command") ||
                msg.contains("bulkout failed") ||
                msg.contains("bulkin failed") ||
                msg.contains("wrong csw tag") ||
                msg.contains("phase error") ||
                msg.contains("bulk only mass storage reset") ||
                msg.contains("timed out") ||
                msg.contains("epipe")
            ) {
                return true
            }
        }
        return false
    }

    fun classifyInitFailure(
        error: Throwable,
        hasOsMountedRemovable: Boolean,
    ): Pair<String, String> {
        val chain = generateSequence(error) { it.cause }.take(8).toList()
        val combinedMessages = chain.mapNotNull { t ->
            val msg = t.message?.trim()
            val cls = t::class.java.simpleName
            if (msg.isNullOrEmpty()) cls else msg
        }.distinct().joinToString(" -> ")
        val lower = combinedMessages.lowercase()
        val classNames = chain.map { it::class.java.simpleName }.toSet()

        if (lower.contains("missing permission")) {
            return "PERMISSION_DENIED" to
                "USB permission was not granted or expired. Tap Mount again to grant USB access."
        }

        if (lower.contains("could not claim interface")) {
            val msg = if (hasOsMountedRemovable) {
                "USB interface is held by Android system or another app. If the drive appears under Storage above, tap it to grant SAF access, or close other USB apps and reconnect."
            } else {
                "Could not claim the USB mass-storage interface. Close any other USB OTG app holding the drive, then unplug and replug the OTG adapter."
            }
            return "IO_ERROR" to msg
        }

        if (lower.contains("deviceconnection is null")) {
            return "USB_DISCONNECTED" to
                "Could not open USB connection (possible OTG power drop or loose cable). Reconnect the drive or use a powered USB hub."
        }

        if ("MediaNotInserted" in classNames) {
            return "IO_ERROR" to "No card or media detected inside the USB reader."
        }

        if ("UnsupportedPartitionTableException" in classNames) {
            return "UNSUPPORTED_FS" to
                "Partition table could not be read (unsupported layout or >2 TiB 32-bit LBA bridge limit). Standard MBR/GPT FAT32 or NTFS partitions are required."
        }

        if ("UnsupportedFileSystemException" in classNames) {
            return "UNSUPPORTED_FS" to
                "No readable FAT32 or NTFS partition found (for example exFAT, ext4, or BitLocker). Android SAF supports OS-mounted exFAT; raw USB Host supports NTFS and FAT32."
        }

        if (lower.contains("unsupported peripheralqualifier") || lower.contains("peripheraldevicetype")) {
            return "UNSUPPORTED_TRANSPORT" to
                "USB device exposed a non-disk SCSI target (such as a virtual CD-ROM or enclosure controller) instead of a standard disk."
        }

        val isScsiOrBulkFailure =
            classNames.any {
                it in setOf(
                    "UnitAttention",
                    "NotReadyTryAgain",
                    "InitRequired",
                    "NotReady",
                    "PipeException",
                    "HardwareError",
                    "MediumError",
                    "Aborted",
                    "SenseException",
                )
            } ||
                lower.contains("scsi") ||
                lower.contains("max_recovery_attempts") ||
                lower.contains("phase error") ||
                lower.contains("csw") ||
                lower.contains("requestwait") ||
                lower.contains("could not read from device") ||
                lower.contains("writing all bytes on command") ||
                lower.contains("bulkout failed") ||
                lower.contains("bulkin failed")

        if (isScsiOrBulkFailure) {
            val summary = combinedMessages.ifBlank { "SCSI handshake failed" }
            return "IO_ERROR" to
                "USB SCSI initialization failed after retries ($summary). Check that the OTG adapter is seated firmly, OTG is enabled in Android settings, and high-power HDDs/SSDs use a powered USB hub."
        }

        val fallback = combinedMessages.ifBlank { "Unknown USB storage error" }
        return "IO_ERROR" to "Failed to initialize USB storage: $fallback"
    }
}
