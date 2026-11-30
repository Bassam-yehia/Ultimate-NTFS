package com.novafiles.nova_files

import com.novafiles.nova_files.usb.NtfsMountException
import com.novafiles.nova_files.usb.UsbInitDiagnostics
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.IOException

private class UnitAttention(message: String = "Unit attention") : IOException(message)
private class UnsupportedFileSystemException : IOException("Unsupported filesystem")

class UsbInitDiagnosticsTest {

    @Test
    fun retryUsbInitRetriesTransientUnitAttentionAndSucceeds() {
        var attempts = 0
        val delays = mutableListOf<Long>()

        val result = UsbInitDiagnostics.retryUsbInit(
            backoffMs = longArrayOf(100L, 200L),
            sleep = { delays.add(it) },
        ) {
            attempts++
            if (attempts < 3) {
                throw UnitAttention("Unit attention after OTG attach")
            }
            "mounted"
        }

        assertEquals("mounted", result)
        assertEquals(3, attempts)
        assertEquals(listOf(100L, 200L), delays)
    }

    @Test
    fun retryUsbInitStopsImmediatelyOnNonTransientInterfaceClaimError() {
        var attempts = 0
        val delays = mutableListOf<Long>()

        var caught: Throwable? = null
        try {
            UsbInitDiagnostics.retryUsbInit(
                backoffMs = longArrayOf(100L, 200L),
                sleep = { delays.add(it) },
            ) {
                attempts++
                throw IOException("could not claim interface!")
            }
        } catch (t: Throwable) {
            caught = t
        }

        assertTrue(caught is IOException)
        assertEquals(1, attempts)
        assertTrue(delays.isEmpty())
    }

    @Test
    fun classifyInitFailureExplainsScsiAndClaimAndFsErrorsClearly() {
        val (scsiCode, scsiMsg) = UsbInitDiagnostics.classifyInitFailure(
            IOException("SCSI Init failed: MAX_RECOVERY_ATTEMPTS Exceeded"),
            hasOsMountedRemovable = false,
        )
        assertEquals("IO_ERROR", scsiCode)
        assertTrue(scsiMsg.contains("SCSI initialization failed"))
        assertTrue(scsiMsg.contains("powered USB hub"))

        val (claimCode, claimMsg) = UsbInitDiagnostics.classifyInitFailure(
            IOException("could not claim interface!"),
            hasOsMountedRemovable = true,
        )
        assertEquals("IO_ERROR", claimCode)
        assertTrue(claimMsg.contains("SAF"))

        val (fsCode, fsMsg) = UsbInitDiagnostics.classifyInitFailure(
            UnsupportedFileSystemException(),
            hasOsMountedRemovable = false,
        )
        assertEquals("UNSUPPORTED_FS", fsCode)
        assertTrue(fsMsg.contains("FAT32 or NTFS"))

        assertFalse(
            UsbInitDiagnostics.isTransientScsiOrUsbFailure(
                IOException("deviceConnection is null!"),
            ),
        )
    }

    @Test
    fun retryUsbInitCapsRetriesOnLongTransferTimeout() {
        var attempts = 0
        val delays = mutableListOf<Long>()

        var caught: Throwable? = null
        try {
            UsbInitDiagnostics.retryUsbInit(
                backoffMs = longArrayOf(150L, 350L, 700L),
                sleep = { delays.add(it) },
            ) {
                attempts++
                throw IOException("bulkIn failed (ep=0x81, len=36, elapsed=4005ms, setIf=true, uaspAlt=true)")
            }
        } catch (t: Throwable) {
            caught = t
        }

        assertTrue(caught is IOException)
        assertEquals(2, attempts)
        assertEquals(listOf(150L), delays)
    }

    @Test
    fun retryUsbInitDoesNotRetryNtfsMountException() {
        var attempts = 0
        val delays = mutableListOf<Long>()
        val mountErr = NtfsMountException(
            statusCode = -1,
            healthCode = 4,
            diagnostic = "\$MFT/\$MFTMirr mismatch; run chkdsk /f",
        )

        assertFalse(UsbInitDiagnostics.isTransientScsiOrUsbFailure(mountErr))

        var caught: Throwable? = null
        try {
            UsbInitDiagnostics.retryUsbInit(
                backoffMs = longArrayOf(150L, 350L),
                sleep = { delays.add(it) },
            ) {
                attempts++
                throw mountErr
            }
        } catch (t: Throwable) {
            caught = t
        }

        assertTrue(caught is NtfsMountException)
        assertEquals(1, attempts)
        assertTrue(delays.isEmpty())
    }
}
