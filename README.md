# usb_mtp_client

Reusable Flutter plugin for USB MTP device discovery and file access.

Status:
- API scaffolded
- Linux native implementation present
- Android MTP implementation present (`openDevice`, `listEntries`, `readBytes`, `closeSession`)
- Windows MTP implementation present (`listDevices`, `openDevice`, `listEntries`, `readBytes`, `closeSession`)
- `watchDevices` emits attach/detach/changed events using polling-diff today
- Native OS event streams can be layered in later without changing app API
- Linux MTP: detects existing GVFS mounts and can trigger `gio mount` via `openDevice`
- `example/` app included for manual device discovery and file-browsing tests

Platform status:
- Linux: implemented and tested most thoroughly with GNOME/GVFS; KDE KIO is not yet a direct backend
- Android: implemented, basic compile/runtime validation only
- Windows: implemented, compile/runtime validation still pending
- macOS: planned; see [macOS support plan](docs/macos-support.md)
- Example app: implemented and used for manual UI testing

## Optional direct MTP backend

The repository also contains `packages/usb_mtp_client_mtp_rs`, an optional
Linux/macOS implementation backed by
[`dart_mtp_rs`](https://github.com/richyo-codes/dart-mtp-rs). It talks directly
to MTP over USB, so it does not require a GVFS or KDE KIO mount. Add that
package only in applications that need the direct backend; it registers itself
on Linux and macOS.

On Linux, another MTP client such as Dolphin/KIO must not already own the
device. On macOS, `ptpcamerad` or Android File Transfer may similarly claim
the device first.

Designed usage:
- app code can filter MTP devices by VID/PID, product name, or manufacturer
- package stays vendor-agnostic across USB MTP devices

Example app:
- `cd example`
- `flutter run -d windows`, `flutter run -d linux`, or `flutter run -d android`
- refresh the MTP device list after connecting a phone in File transfer mode
- open a device session and browse storage roots and directories
- select a small file or use its download action to verify `readBytes`; the app shows its byte count and full device path

Windows verification:
- enable File transfer on a connected Android device, then run `flutter run -d windows` from `example/`
- refresh the device list, open the device, browse a storage root, and read a small file
- Windows device interaction is still awaiting validation on physical hardware

Linux desktop support:
- GNOME/GVFS mounts are detected and can be opened through `gio`
- Unmounted vendor-specific MTP devices are recognized through libudev's
  `ID_MTP_DEVICE=1` property, in addition to USB class 06. Discovery only reads
  sysfs/udev metadata; it does not claim USB interfaces or mount/unmount devices.
  Missing libudev or udev rules retains class-06/existing-mount fallback behavior.
- KDE's `kio-mtp` exposes an `mtp:/` virtual path rather than a stable POSIX mount path, so it is not yet supported directly; see [Linux MTP backend plan](docs/linux-mtp-backends.md)

Linux discovery regression checks (no Flutter SDK or device required):

```sh
c++ -std=c++17 -Wall -Wextra -Werror linux/test/mtp_device_discovery_test.cc -ldl -o /tmp/mtp-discovery-test
/tmp/mtp-discovery-test
```

Optional read-only hardware check: run the same executable with the device sysfs
path, for example `/tmp/mtp-discovery-test /sys/bus/usb/devices/7-1`. It reports
udev classification and detection without opening an MTP session. In the example
app, verify that an unmounted watch appears, then explicitly open it to test the
existing GVfs mount flow. Refresh after unplugging and verify already-mounted
devices still appear. Do not force-unmount a session owned by another program.
