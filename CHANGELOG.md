## 0.1.1

- Require C++17 for the Linux plugin so it builds in apps that default to C++14.
- Fix Linux builds that treat unused subprocess cleanup variables as errors.

## 0.1.0

- Initial release of the Flutter USB MTP plugin for Android, Linux, and Windows.
- Discover devices, open sessions, browse directories, and read files.
- Discover unmounted MTP devices on Linux using udev and open them through GVFS.
- Stream downloads to disk with progress and cancellation on Windows and Linux (GVFS).
- Verified Windows support with a physical MTP device.
- Add bounded recursive directory listing with optional extension filters.
- Make Linux discovery and mount diagnostics opt-in.
