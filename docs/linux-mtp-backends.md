# Linux MTP Backend Plan

The current Linux implementation uses a POSIX path after GVFS exposes an MTP
device under `/run/user/<uid>/gvfs`. It can discover an existing GVFS mount and
request one through `gio mount`.

KDE uses `kio-mtp`, which serves `mtp:/` URLs to KIO clients. That is not a
stable, device-addressable POSIX path, and `kio-fuse` only materializes paths
on demand. The plugin therefore does not treat a KDE desktop session as a
mounted device.

## Next Milestone

1. Add a direct `libmtp` adapter for device discovery, storage enumeration,
   directory traversal, and byte reads.
2. Select the direct adapter before the GVFS adapter when the MTP device is not
   already owned by a desktop backend.
3. Preserve GVFS as a fallback for existing sessions, but report a clear
   ownership conflict when GVFS, KIO, or another MTP client has claimed a
   device.
4. Test the same phone on GNOME and KDE, including a reconnect after each
   desktop file manager has opened the device.

This makes Linux support desktop-agnostic without adding a KIO runtime
dependency or relying on KIO-FUSE mount internals.
