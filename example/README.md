# USB MTP device browser

From the repository root, run `flutter pub get`, then `cd example`.
Use `flutter devices` to find the host and `flutter run -d <device-id>`
to start the browser. For Windows or Linux, use `windows` or `linux`.

1. Connect an MTP device and enable file transfer. On an Android host,
   accept the USB permission prompt when opening the device.
2. Refresh the list, open the device, and browse a storage root.
3. Select a small file and verify the reported path and byte count.
4. On Windows or Linux with GVFS, save a large file to a new destination.
   Check progress and compare the downloaded file with the original.
5. Cancel another transfer and verify that no partial file remains.
   Try saving over a disposable existing file and verify it stays intact.
