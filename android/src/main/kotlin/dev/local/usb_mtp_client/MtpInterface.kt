package dev.local.usb_mtp_client

import android.hardware.usb.UsbConstants

internal const val MTP_STORAGE_ROOT = -1

internal fun isMtpInterface(
    interfaceClass: Int,
    subclass: Int,
    protocol: Int,
    name: String?,
): Boolean = interfaceClass == UsbConstants.USB_CLASS_STILL_IMAGE ||
    (interfaceClass == UsbConstants.USB_CLASS_VENDOR_SPEC &&
        subclass == 0xff && protocol == 0 && name == "MTP")
