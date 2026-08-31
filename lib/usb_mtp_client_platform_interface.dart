/// Public contract for alternate [usb_mtp_client] platform implementations.
///
/// Most applications should use [UsbSync] from `usb_mtp_client.dart`. Backend
/// packages use this library to register an implementation.
library;

export "src/usb_sync_platform_interface.dart";
