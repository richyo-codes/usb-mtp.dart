# usb_mtp_client_mtp_rs

Optional direct-USB MTP backend for `usb_mtp_client`, powered by
[`dart_mtp_rs`](https://github.com/richyo-codes/dart-mtp-rs).

Add this package alongside `usb_mtp_client` to use the direct backend on Linux
or macOS. Flutter registers it automatically. The backend does not use GVFS or
KDE KIO, so another desktop MTP client must not already own the device.

`UsbSession` exposes the first storage reported by an MTP device as its root.
This matches the existing path-based `usb_mtp_client` API; the underlying
`dart_mtp_rs` API remains available when an application needs multi-storage or
handle-based operations.

On macOS, `ptpcamerad` or Android File Transfer can claim a device before the
application does. Handle the resulting open error in application UI and ask
the user to close the competing process.
