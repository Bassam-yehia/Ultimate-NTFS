package com.novafiles.nova_files.usb

import android.hardware.usb.UsbConstants
import android.hardware.usb.UsbDevice
import android.hardware.usb.UsbDeviceConnection
import android.hardware.usb.UsbEndpoint
import android.hardware.usb.UsbInterface
import android.hardware.usb.UsbManager
import android.system.OsConstants
import android.util.Log
import me.jahnen.libaums.core.ErrNo
import me.jahnen.libaums.core.usb.PipeException
import me.jahnen.libaums.core.usb.UsbCommunication
import me.jahnen.libaums.core.usb.UsbCommunicationCreator
import java.io.IOException
import java.nio.ByteBuffer

/**
 * Custom libaums [UsbCommunicationCreator] that explicitly switches dual-mode UASP+BOT USB bridges
 * (such as ASMedia ASM1153E / ASM235CM / JMicron JMS578) from UASP AltSetting back to BOT
 * AltSetting 0 via [UsbDeviceConnection.setInterface], followed by BOT reset and endpoint clears.
 */
object NovaUsbCommunicationCreator : UsbCommunicationCreator {
    val forceBotResetOnOpen = ThreadLocal<Boolean>()

    override fun create(
        usbManager: UsbManager,
        usbDevice: UsbDevice,
        usbInterface: UsbInterface,
        outEndpoint: UsbEndpoint,
        inEndpoint: UsbEndpoint,
    ): UsbCommunication {
        return NovaUsbCommunication(
            usbManager = usbManager,
            usbDevice = usbDevice,
            usbInterface = usbInterface,
            outEndpoint = outEndpoint,
            inEndpoint = inEndpoint,
            forceBotReset = forceBotResetOnOpen.get() == true,
        )
    }
}

class NovaUsbCommunication(
    private val usbManager: UsbManager,
    private val usbDevice: UsbDevice,
    override val usbInterface: UsbInterface,
    override val outEndpoint: UsbEndpoint,
    override val inEndpoint: UsbEndpoint,
    forceBotReset: Boolean = false,
) : UsbCommunication {

    companion object {
        private const val TAG = "NovaUsbCommunication"
        private const val TRANSFER_TIMEOUT_MS = 4000
    }

    private val hasUaspAltSetting: Boolean = hasUaspAlternateSetting(usbDevice, usbInterface.id)
    private var deviceConnection: UsbDeviceConnection? = null
    private var closed = false
    private var setInterfaceSucceeded = false
    private var attemptedInlineBotRecovery = false

    init {
        val conn = usbManager.openDevice(usbDevice)
            ?: throw IOException("deviceConnection is null!")

        if (!conn.claimInterface(usbInterface, true)) {
            conn.close()
            throw IOException("could not claim interface!")
        }
        deviceConnection = conn

        // Critical for Android kernels where `uas` driver switched the bridge to AltSetting 1 (UASP)
        // before `claimInterface(intf, true)` detached `uas`: force hardware back into BOT AltSetting 0.
        setInterfaceSucceeded = try {
            conn.setInterface(usbInterface)
        } catch (t: Throwable) {
            Log.w(TAG, "setInterface failed on intf=${usbInterface.id}: ${t.message}")
            false
        }

        Log.i(
            TAG,
            "Opened USB bridge ${usbDevice.productName} (vid=${usbDevice.vendorId}, pid=${usbDevice.productId}, " +
                "intf=${usbInterface.id}, alt=${usbInterface.alternateSetting}, uaspAlt=$hasUaspAltSetting, " +
                "setInterface=$setInterfaceSucceeded, outMaxPkt=${outEndpoint.maxPacketSize}, inMaxPkt=${inEndpoint.maxPacketSize})"
        )

        if (setInterfaceSucceeded) {
            safeSleep(30L)
        }
        if (hasUaspAltSetting || forceBotReset) {
            performBotRecovery(conn)
        }
    }

    private fun performBotRecovery(conn: UsbDeviceConnection) {
        try {
            // Bulk-Only Mass Storage Reset (bmRequestType=0x21, bRequest=0xFF).
            val resetRc = conn.controlTransfer(
                0x21,
                0xFF,
                0,
                usbInterface.id,
                ByteArray(0),
                0,
                TRANSFER_TIMEOUT_MS,
            )
            Log.i(TAG, "BOT mass storage reset rc=$resetRc on intf=${usbInterface.id}")
            safeSleep(50L)
        } catch (t: Throwable) {
            Log.w(TAG, "BOT mass storage reset error: ${t.message}")
        }

        runCatching { clearFeatureHalt(inEndpoint) }
        runCatching { clearFeatureHalt(outEndpoint) }
        safeSleep(30L)
    }

    override fun bulkOutTransfer(src: ByteBuffer): Int {
        require(!closed) { "device is closed" }
        val conn = deviceConnection ?: throw IOException("deviceConnection is null!")
        val len = src.remaining()
        if (len == 0) return 0

        val array: ByteArray
        val offset: Int
        if (src.hasArray()) {
            array = src.array()
            offset = src.arrayOffset() + src.position()
        } else {
            array = ByteArray(len)
            src.duplicate().get(array)
            offset = 0
        }

        val startNs = System.nanoTime()
        val transferred = conn.bulkTransfer(outEndpoint, array, offset, len, TRANSFER_TIMEOUT_MS)
        val elapsedMs = (System.nanoTime() - startNs) / 1_000_000L

        if (transferred == -1) {
            val errno = runCatching { ErrNo.errno }.getOrDefault(0)
            val errstr = runCatching { ErrNo.errstr }.getOrNull()
            if (errno == OsConstants.EPIPE) {
                throw PipeException()
            }
            if (!attemptedInlineBotRecovery && elapsedMs < 1500L) {
                attemptedInlineBotRecovery = true
                runCatching { conn.setInterface(usbInterface) }
                performBotRecovery(conn)
                val retryStartNs = System.nanoTime()
                val retried = conn.bulkTransfer(outEndpoint, array, offset, len, TRANSFER_TIMEOUT_MS)
                val retryElapsedMs = (System.nanoTime() - retryStartNs) / 1_000_000L
                if (retried != -1) {
                    src.position(src.position() + retried)
                    return retried
                }
                throw IOException(
                    "bulkOut failed after BOT reset (ep=0x${outEndpoint.address.toString(16)}, " +
                        "maxPkt=${outEndpoint.maxPacketSize}, len=$len, elapsed=${retryElapsedMs}ms, " +
                        "setIf=$setInterfaceSucceeded, uaspAlt=$hasUaspAltSetting, " +
                        "errno=${runCatching { ErrNo.errno }.getOrDefault(0)} ${runCatching { ErrNo.errstr }.getOrNull()})"
                )
            }
            throw IOException(
                "bulkOut failed (ep=0x${outEndpoint.address.toString(16)}, " +
                    "maxPkt=${outEndpoint.maxPacketSize}, len=$len, elapsed=${elapsedMs}ms, " +
                    "setIf=$setInterfaceSucceeded, uaspAlt=$hasUaspAltSetting, " +
                    "errno=$errno $errstr)"
            )
        }

        src.position(src.position() + transferred)
        return transferred
    }

    override fun bulkInTransfer(dest: ByteBuffer): Int {
        require(!closed) { "device is closed" }
        val conn = deviceConnection ?: throw IOException("deviceConnection is null!")
        val len = dest.remaining()
        if (len == 0) return 0

        val useDirectArray = dest.hasArray()
        val array = if (useDirectArray) dest.array() else ByteArray(len)
        val offset = if (useDirectArray) dest.arrayOffset() + dest.position() else 0

        val startNs = System.nanoTime()
        val transferred = conn.bulkTransfer(inEndpoint, array, offset, len, TRANSFER_TIMEOUT_MS)
        val elapsedMs = (System.nanoTime() - startNs) / 1_000_000L

        if (transferred == -1) {
            val errno = runCatching { ErrNo.errno }.getOrDefault(0)
            val errstr = runCatching { ErrNo.errstr }.getOrNull()
            if (errno == OsConstants.EPIPE) {
                throw PipeException()
            }
            throw IOException(
                "bulkIn failed (ep=0x${inEndpoint.address.toString(16)}, " +
                    "maxPkt=${inEndpoint.maxPacketSize}, len=$len, elapsed=${elapsedMs}ms, " +
                    "setIf=$setInterfaceSucceeded, uaspAlt=$hasUaspAltSetting, " +
                    "errno=$errno $errstr)"
            )
        }

        if (useDirectArray) {
            dest.position(dest.position() + transferred)
        } else {
            dest.put(array, 0, transferred)
        }
        return transferred
    }

    override fun controlTransfer(
        requestType: Int,
        request: Int,
        value: Int,
        index: Int,
        buffer: ByteArray,
        length: Int,
    ): Int {
        require(!closed) { "device is closed" }
        val conn = deviceConnection ?: throw IOException("deviceConnection is null!")
        return conn.controlTransfer(requestType, request, value, index, buffer, length, TRANSFER_TIMEOUT_MS)
    }

    override fun resetDevice() {
        require(!closed) { "device is closed" }
        val conn = deviceConnection ?: throw IOException("deviceConnection is null!")
        runCatching { conn.releaseInterface(usbInterface) }
        if (!conn.claimInterface(usbInterface, true)) {
            throw IOException("Could not reclaim interface during USB reset")
        }
        setInterfaceSucceeded = runCatching { conn.setInterface(usbInterface) }.getOrDefault(false)
        performBotRecovery(conn)
    }

    override fun clearFeatureHalt(endpoint: UsbEndpoint) {
        require(!closed) { "device is closed" }
        val conn = deviceConnection ?: throw IOException("deviceConnection is null!")
        // USB 2.0/3.0 Standard Request: CLEAR_FEATURE (0x01) ENDPOINT_HALT (0) on recipient=Endpoint (0x02).
        val rc = conn.controlTransfer(
            0x02,
            0x01,
            0,
            endpoint.address,
            ByteArray(0),
            0,
            TRANSFER_TIMEOUT_MS,
        )
        if (rc < 0) {
            Log.w(TAG, "CLEAR_FEATURE(ENDPOINT_HALT) rc=$rc on ep=0x${endpoint.address.toString(16)}")
        }
    }

    @Synchronized
    override fun close() {
        if (closed) return
        closed = true
        val conn = deviceConnection
        deviceConnection = null
        if (conn != null) {
            runCatching { conn.releaseInterface(usbInterface) }
            runCatching { conn.close() }
        }
    }

    private fun hasUaspAlternateSetting(device: UsbDevice, interfaceId: Int): Boolean {
        for (i in 0 until device.interfaceCount) {
            val intf = device.getInterface(i)
            if (intf.id == interfaceId &&
                intf.interfaceClass == UsbConstants.USB_CLASS_MASS_STORAGE &&
                intf.interfaceSubclass == 0x06 &&
                intf.interfaceProtocol == 0x62
            ) {
                return true
            }
        }
        return false
    }

    private fun safeSleep(ms: Long) {
        try {
            Thread.sleep(ms)
        } catch (_: InterruptedException) {}
    }
}
