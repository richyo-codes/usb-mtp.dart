package dev.local.usb_mtp_client

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class MtpInterfaceTest {
    @Test
    fun acceptsVendorSpecificMtpInterface() {
        assertTrue(isMtpInterface(255, 255, 0, "MTP"))
    }

    @Test
    fun preservesStandardStillImageInterfaces() {
        assertTrue(isMtpInterface(6, 1, 1, null))
    }

    @Test
    fun rejectsUnrelatedInterfaces() {
        assertFalse(isMtpInterface(255, 255, 0, null))
        assertFalse(isMtpInterface(255, 255, 0, "Diagnostics"))
        assertFalse(isMtpInterface(255, 255, 1, "MTP"))
        assertFalse(isMtpInterface(255, 0, 0, "MTP"))
        assertFalse(isMtpInterface(8, 255, 0, "MTP"))
    }
}
