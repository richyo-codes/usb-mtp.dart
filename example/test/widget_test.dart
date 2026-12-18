import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:usb_mtp_client/usb_mtp_client.dart';
import 'package:usb_mtp_client_example/main.dart';

class _Devices extends UsbSyncPlatform {
  bool connected = false;
  bool failFolder = false;

  @override
  Future<List<UsbDeviceInfo>> listDevices({
    UsbFilter filter = const UsbFilter(),
  }) async => connected
      ? const [
          UsbDeviceInfo(
            id: 'usb',
            productName: 'Field watch',
            manufacturerName: 'Garmin',
          ),
        ]
      : [];

  @override
  Future<UsbSession> openDevice({required String deviceId}) async =>
      UsbSession(sessionId: 'test', deviceId: deviceId);

  @override
  Future<List<UsbEntry>> listEntries({
    required String sessionId,
    String path = '/',
  }) async {
    if (path == '/') {
      return const [
        UsbEntry(
          path: '/notes.txt',
          name: 'notes.txt',
          isDirectory: false,
          sizeBytes: 1500,
        ),
        UsbEntry(path: '/Activity', name: 'Activity', isDirectory: true),
      ];
    }
    if (failFolder) throw const UsbSyncException(code: 'read', message: 'Busy');
    return const [
      UsbEntry(
        path: '/Activity/run.fit',
        name: 'run.fit',
        isDirectory: false,
        sizeBytes: 3,
      ),
    ];
  }

  @override
  Future<Uint8List> readBytes({
    required String sessionId,
    required String path,
  }) async => Uint8List(3);

  @override
  Future<void> closeSession({required String sessionId}) async {}

  @override
  Stream<UsbDeviceEvent> watchDevices({UsbFilter filter = const UsbFilter()}) =>
      const Stream.empty();
}

void main() {
  late _Devices devices;
  setUp(() {
    final original = UsbSyncPlatform.instance;
    addTearDown(() => UsbSyncPlatform.instance = original);
    devices = _Devices();
    UsbSyncPlatform.instance = devices;
  });

  testWidgets(
    'refresh replaces connection instructions with discovered devices',
    (tester) async {
      await tester.pumpWidget(const UsbSyncExampleApp());
      await tester.pumpAndSettle();
      expect(find.text('No devices connected'), findsOneWidget);
      devices.connected = true;
      await tester.tap(find.text('Refresh'));
      await tester.pumpAndSettle();
      expect(find.text('Field watch'), findsOneWidget);
      expect(find.text('No devices connected'), findsNothing);
    },
  );

  testWidgets('browse, retry a folder, filter and read on a phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(340, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    devices.connected = true;
    devices.failFolder = true;
    await tester.pumpWidget(const UsbSyncExampleApp());
    await tester.pumpAndSettle();
    Future<void> tap(String label) async {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await tap('Field watch');
    expect(find.text('1.5 KB'), findsOneWidget);
    await tap('Activity');
    devices.failFolder = false;
    await tap('Try again');
    await tester.enterText(find.byKey(const Key('folder-filter')), 'missing');
    await tester.pumpAndSettle();
    expect(find.text('No matching items'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('folder-filter')), 'RUN');
    await tester.pumpAndSettle();
    await tap('run.fit');
    expect(find.text('Read 3 bytes: /Activity/run.fit'), findsOneWidget);
    await tap('Root');
    expect(find.text('notes.txt'), findsOneWidget);
  });
}
