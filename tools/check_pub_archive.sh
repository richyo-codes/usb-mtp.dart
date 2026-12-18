#!/usr/bin/env bash
# Exercise the archived plugin as an app dependency outside the workspace.
set -euo pipefail

archive=${1:?Expected the path to the pub archive}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/plugin"
tar -xzf "$archive" -C "$work/plugin"
cd "$work"

for source in android/src/main/kotlin/dev/local/usb_mtp_client/UsbSyncPlugin.kt \
              linux/CMakeLists.txt windows/CMakeLists.txt; do
  test -s "plugin/$source" || { echo "Missing $source" >&2; exit 1; }
done

mkdir app
cp -R plugin/example/{lib,test} app/
# Keep the example's dependencies but resolve them as a standalone app.
sed -e '/^resolution: workspace$/d' -e 's|^    path: ../$|    path: ../plugin|' \
  plugin/example/pubspec.yaml > app/pubspec.yaml
cd app
flutter pub get
if grep -Eq '"name": "(dart_mtp_rs|usb_mtp_client_mtp_rs)"' .dart_tool/package_config.json; then
  echo "The core plugin pulled in the optional Rust backend" >&2
  exit 1
fi
flutter test --no-pub
