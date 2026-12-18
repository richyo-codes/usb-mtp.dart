## 0.1.0

- Initial release of the Flutter USB MTP plugin for Android, Linux, and Windows.
- Discover devices, open sessions, browse directories, and read files.
- Discover unmounted MTP devices on Linux using udev and open them through GVFS.
- Stream downloads to disk with progress and cancellation on Windows and Linux (GVFS).
- Verified Windows support with a physical MTP device.
- Add bounded recursive directory listing with optional extension filters.
- Make Linux discovery and mount diagnostics opt-in.
