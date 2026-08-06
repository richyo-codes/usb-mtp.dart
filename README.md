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
- Linux: implemented and tested most thoroughly
- Android: implemented, basic compile/runtime validation only
- Windows: implemented, compile/runtime validation still pending
- Example app: implemented and used for manual UI testing

Designed usage:
- app code can filter MTP devices by VID/PID, product name, or manufacturer
- package stays vendor-agnostic across USB MTP devices

Example app:
- `cd example`
- `flutter run -d windows`, `flutter run -d linux`, or `flutter run -d android`
- refresh the MTP device list after connecting a phone in File transfer mode
- open a device session and browse storage roots and directories
