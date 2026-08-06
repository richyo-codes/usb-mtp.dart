# macOS MTP Support Plan

macOS is not advertised as supported yet. The implementation should use a
bundled `libmtp` backend because it provides MTP access on macOS; Homebrew and
MacPorts availability is useful for local development, but must not be a runtime
requirement for plugin users.

## Milestone

1. Add a `macos/` Flutter plugin implementation with a small Objective-C++
   method-channel bridge and a C++ MTP adapter.
2. Build `libmtp` and its USB dependencies as universal `arm64` and `x86_64`
   binaries, bundle them in the macOS app framework, and add the required
   third-party license notices.
3. Map the existing read-only API to `libmtp`: `listDevices`, `openDevice`,
   `listEntries`, `readBytes`, and `closeSession`. Keep the public Dart API
   unchanged.
4. Implement attach/detach notification through the backend, then replace the
   polling fallback only when its behavior is equivalent across platforms.
5. Add macOS build coverage in GitHub Actions after the dependency build is
   reproducible on hosted macOS runners.

## Validation Gate

- Test on both Apple silicon and Intel Macs.
- Test a phone in Android File transfer mode, including storage-root listing,
  nested directory traversal, a small file read, and disconnect/reconnect.
- Run the example app for the same manual flow used on Windows.
- Do not mark macOS supported until a physical-device matrix has passed.

## Packaging Decision

`libmtp` is LGPL-2.1-or-later. Before implementation, choose either a bundled
dynamic library with its license and replacement information, or a maintained
source-build pipeline that produces a compliant bundled framework. Do not depend
on a developer-installed Homebrew library at runtime.
