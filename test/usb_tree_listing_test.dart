import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:usb_mtp_client/usb_mtp_client.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    "extension filter traverses folders and reports directory limits",
    () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const channel = MethodChannel("usb_mtp_client");
      final visited = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        final path = call.arguments["path"] as String;
        visited.add(path);
        return path == "/"
            ? [
                {"path": "/photos", "name": "photos", "isDirectory": true},
                {
                  "path": "/notes.txt",
                  "name": "notes.txt",
                  "isDirectory": false,
                },
              ]
            : [
                {
                  "path": "/photos/image.JPG",
                  "name": "image.JPG",
                  "isDirectory": false,
                },
              ];
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final result = await listUsbTree(sessionId: "test", extensions: [".jpg"]);
      expect(result.entries.map((entry) => entry.path), ["/photos/image.JPG"]);
      expect(result.truncated, isFalse);
      expect(visited, ["/", "/photos"]);

      visited.clear();
      final limited = await listUsbTree(
        sessionId: "test",
        extensions: ["jpg"],
        maxDirectories: 1,
      );
      expect(limited.entries, isEmpty);
      expect(limited.truncated, isTrue);
      expect(visited, ["/"]);
    },
  );
}
