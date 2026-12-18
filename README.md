# usb_mtp_client

Discover USB MTP devices, browse folders, and read files from Flutter on
Android, Linux, and Windows. The plugin uses Android USB host APIs, Linux
GVFS, and Windows Portable Devices.

## Getting started

Run `flutter pub add usb_mtp_client` in your Flutter app. Connect an MTP
device with a data cable. For a phone, unlock it and select **File transfer**.
On an Android host, grant USB access when prompted.

This example lists the root entries of the first detected device and closes
the session even if listing fails.

```dart
import 'package:usb_mtp_client/usb_mtp_client.dart';

Future<List<UsbEntry>> listFirstDevice() async {
  final devices = await UsbSync.listDevices();
  if (devices.isEmpty) return [];

  final session = await UsbSync.openDevice(deviceId: devices.first.id);
  try {
    return await UsbSync.listEntries(sessionId: session.sessionId);
  } finally {
    await UsbSync.closeSession(sessionId: session.sessionId);
  }
}
```

Pass an entry's `path` to `listEntries` for a folder or `readBytes` for a
small file while the session is open. For large downloads, check
`UsbSync.supportsFileCopy` before calling `UsbSync.copyFile`. Windows and
Linux GVFS support progress and cancellation. Existing files are preserved
unless you specify `overwrite: true`.

Use `UsbFilter` to select devices by vendor ID, product ID, product name,
or manufacturer. `UsbSync.watchDevices()` polls for device changes.

Platform status:
- Linux: implemented and tested most thoroughly with GNOME/GVFS; KDE KIO is not yet a direct backend
- Android: implemented, basic compile/runtime validation only
- Windows: verified with a physical MTP device
- macOS: planned; see [macOS support plan](doc/macos-support.md)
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

See the [example app](example/README.md) for device testing.

Linux desktop support:
- GNOME/GVFS mounts are detected and can be opened through `gio`
- Unmounted vendor-specific MTP devices are recognized through libudev's
  `ID_MTP_DEVICE=1` property, in addition to USB class 06. Discovery only reads
  sysfs/udev metadata; it does not claim USB interfaces or mount/unmount devices.
  Missing libudev or udev rules retains class-06/existing-mount fallback behavior.
- KDE's `kio-mtp` exposes an `mtp:/` virtual path rather than a stable POSIX mount path, so it is not yet supported directly; see [Linux MTP backend plan](doc/linux-mtp-backends.md)

Linux discovery and mount diagnostics are off by default. To enable them,
call `await UsbSync.setDebugLogging(true)` before listing or watching devices.
Call it with `false` to quiet the plugin again. Operation errors still reach
the caller.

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

## CI and release packages

CI runs on pull requests, pushes to `main`/`master`, and manual dispatch. It
analyzes the workspace, runs the plugin and example tests, and checks Linux
USB discovery before building release-mode example apps on native runners:

| Target | Runner | Download |
| --- | --- | --- |
| Linux x64 | Ubuntu 22.04 | `.tar.gz` containing the complete Flutter bundle |
| Windows x64 | Windows Server 2022 | `.zip` containing the runner, DLLs, and data |
| Android | Ubuntu with Java 17 | Universal `.apk` |

Build and validation jobs use the Flutter revision in
[the setup action](.github/actions/setup-flutter/action.yml), pinned to match
the workspace lockfile. Update that revision
and `pubspec.lock` together. Dependency installation enforces the lockfile.
Analysis fails on warnings and errors; informational SDK deprecations are
reported without failing the build.

Each filename includes the platform, architecture, and one version computed
with `git describe --always --tags --dirty`. Downloads are available as workflow
artifacts through the existing GitHub/Gitea-compatible uploader. CI artifacts
are retained for 7 days. Pushing a `v*` tag, or manually running **Release
packages** on the desired ref, runs the same checks and builds with 30-day
artifact retention. This distributes example app bundles; it does not create a
repository Release page or publish packages to pub.dev or an app store.
Individual platform build workflows can also be dispatched manually.

The Android APK currently uses the example app's debug signing key, even in
release mode; it is for device testing. Linux bundles require compatible GTK 3
and desktop libraries on the target system. Building on Ubuntu 22.04 provides
an older glibc baseline, but does not certify every Linux distribution. These
builds do not exercise physical USB hardware; Garmin permission, discovery,
and file-transfer checks remain manual.

## Publishing the Dart package

Before releasing, verify the Windows example on an MTP device. Check
discovery, a large download, cancellation, and preservation of an existing
destination. Run **Publish Dart package** manually on GitHub to validate the
revision and inspect the downloadable archive without publishing.

For the first release, use a clean checkout of the tested revision with the
[CI Flutter SDK](.github/actions/setup-flutter/action.yml). A package owner
runs these commands from the repository root and reviews the file list
before confirming the final command.

```sh
flutter pub get --enforce-lockfile
flutter pub publish --dry-run
flutter pub publish
```

For subsequent releases, create the GitHub Actions environment `pub.dev`
and enable GitHub Actions publishing on the package's pub.dev Admin tab. Use
`richyo-codes/usb-mtp.dart` as the repository, `dart-v{{version}}` as the tag
pattern, and `pub.dev` as the required environment. If using required
reviewers, approve publishing after the Windows checks pass.

Update the root pubspec and changelog and push the matching `dart-vX.Y.Z`
tag to GitHub. The workflow validates and archives the package before
the publishing job receives OIDC access. App builds use separate `v*` tags.

The workspace includes the optional `usb_mtp_client_mtp_rs` backend for local
development. Publishing the core package installs only its own dependencies.
The optional backend stays unpublished while its `dart_mtp_rs` dependency
uses Git.
