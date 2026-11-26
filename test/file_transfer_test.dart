import "dart:async";

import "package:flutter/foundation.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:usb_mtp_client/usb_mtp_client.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test("copy and cancel use the same ID before progress arrives", () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const channel = MethodChannel("usb_mtp_client");
    const events = MethodChannel("usb_mtp_client/progress");
    final calls = <MethodCall>[];
    final copy = Completer<int>();
    messenger.setMockMethodCallHandler(events, (_) async => null);
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == "copyFile" ? copy.future : null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      messenger.setMockMethodCallHandler(events, null);
      debugDefaultTargetPlatformOverride = null;
    });

    final transfer = UsbSync.copyFile(
      sessionId: "session",
      path: "/photo.jpg",
      destinationPath: r"C:\Downloads\photo.jpg",
    );
    await transfer.cancel();
    expect(calls.map((call) => call.method), ["copyFile", "cancelTransfer"]);
    expect(calls.first.arguments["overwrite"], isFalse);
    expect(
      calls.first.arguments["transferId"],
      calls.last.arguments["transferId"],
    );
    copy.complete(42);
    expect(await transfer.completed, 42);
  });
}
