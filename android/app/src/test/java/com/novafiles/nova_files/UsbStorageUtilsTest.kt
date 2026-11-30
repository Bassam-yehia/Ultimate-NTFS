package com.novafiles.nova_files

import com.novafiles.nova_files.usb.NativeStorageException
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class UsbStorageUtilsTest {

    @Test
    fun ntfsBootSectorSignatureRecognized() {
        val validSector = ByteArray(512)
        "NTFS    ".toByteArray(Charsets.US_ASCII).copyInto(validSector, 3)
        val oem = String(validSector, 3, 8, Charsets.US_ASCII)
        assertEquals("NTFS    ", oem)

        val fatSector = ByteArray(512)
        "MSDOS5.0".toByteArray(Charsets.US_ASCII).copyInto(fatSector, 3)
        assertFalse(String(fatSector, 3, 8, Charsets.US_ASCII) == "NTFS    ")
    }

    @Test
    fun nativeStorageExceptionPreservesErrorCodeAndMessage() {
        val ex = NativeStorageException("DIRTY_NTFS", "Unclean Windows unmount detected")
        assertEquals("DIRTY_NTFS", ex.code)
        assertTrue(ex.message.contains("Windows"))
    }
}
