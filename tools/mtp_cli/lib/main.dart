import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:usb_mtp_client/usb_mtp_client.dart';

const _usage = '''
mtp_cli — MTP device client (uses the usb_mtp_client library)

Usage:
  mtp_cli list
  mtp_cli tree <device> [path]
  mtp_cli pull <device> <remote-path> <local-path>

<device> is the 1-based index from "list" or a (case-insensitive)
substring of the device name or id.
''';

Future<void> main(List<String> args) async {
  // Method channels require an initialized binding even in a console-only app.
  WidgetsFlutterBinding.ensureInitialized();
  // Allows `flutter run` (which cannot forward app arguments on Windows)
  // to run a command via: --dart-define=mtp_cli_args="list"
  const envArgs = String.fromEnvironment('mtp_cli_args');
  if (args.isEmpty && envArgs.isNotEmpty) {
    args = envArgs.split(RegExp(r'\s+')).where((a) => a.isNotEmpty).toList();
  }
  if (args.isEmpty || args.contains('help') || args.contains('--help') ||
      args.contains('-h')) {
    print(_usage);
    exit(args.isEmpty ? 2 : 0);
  }

  final command = args.first;
  try {
    switch (command) {
      case 'list':
        await cmdList();
      case 'tree':
        await cmdTree(_require(args, 1), args.length > 2 ? args[2] : '/');
      case 'pull':
        await cmdPull(
          _require(args, 1),
          _require(args, 2),
          _require(args, 3),
        );
      default:
        stderr.writeln('Unknown command: $command\n');
        print(_usage);
        exit(2);
    }
  } on FormatException catch (e) {
    stderr.writeln('error: ${e.message}');
    exit(1);
  } catch (e, stackTrace) {
    stderr.writeln('error: $e');
    stderr.writeln(stackTrace);
    exit(1);
  }
  exit(0);
}

String _require(List<String> args, int index) {
  if (index >= args.length) {
    throw FormatException('missing argument (see "mtp_cli help")');
  }
  return args[index];
}

Future<void> cmdList() async {
  final devices = await UsbSync.listDevices();
  if (devices.isEmpty) {
    print('no MTP devices found');
    return;
  }
  for (var i = 0; i < devices.length; i++) {
    final d = devices[i];
    final name = d.productName ?? '(unknown name)';
    final vid = d.vendorId != null
        ? 'vid_${d.vendorId!.toRadixString(16)}'
        : '';
    final pid = d.productId != null
        ? 'pid_${d.productId!.toRadixString(16)}'
        : '';
    print('${i + 1}. $name  [$vid $pid]'.trim());
    print('   id: ${d.id}');
  }
}

Future<UsbSession> _open(String deviceArg) async {
  final devices = await UsbSync.listDevices();
  if (devices.isEmpty) {
    throw StateError('no MTP devices found');
  }
  UsbDeviceInfo? match;
  final asIndex = int.tryParse(deviceArg);
  if (asIndex != null && asIndex >= 1 && asIndex <= devices.length) {
    match = devices[asIndex - 1];
  } else {
    final needle = deviceArg.toLowerCase();
    match = devices.firstWhere(
      (d) =>
          (d.productName?.toLowerCase().contains(needle) ?? false) ||
          d.id.toLowerCase().contains(needle),
      orElse: () => throw StateError(
          'no device matching "$deviceArg" (see "mtp_cli list")'),
    );
  }
  stderr.writeln('device: ${match.productName ?? match.id}');
  return UsbSync.openDevice(deviceId: match.id);
}

Future<void> cmdTree(String deviceArg, String path) async {
  final session = await _open(deviceArg);
  try {
    final entries = await UsbSync.listEntries(
      sessionId: session.sessionId,
      path: path,
    );
    if (entries.isEmpty) {
      print('(empty: $path)');
      return;
    }
    var dirBytes = 0;
    var fileBytes = 0;
    for (final e in entries) {
      if (e.isDirectory) {
        dirBytes++;
        print('d  ${e.path}/');
      } else {
        fileBytes++;
        print('f  ${_humanSize(e.sizeBytes)}  ${e.path}');
      }
    }
    stderr.writeln('  $dirBytes dir(s), $fileBytes file(s)');
  } finally {
    await UsbSync.closeSession(sessionId: session.sessionId);
  }
}

Future<void> cmdPull(String deviceArg, String remotePath, String localPath) async {
  final session = await _open(deviceArg);
  try {
    final entries = await UsbSync.listEntries(
      sessionId: session.sessionId,
      path: remotePath,
    );
    if (entries.length != 1 || entries.first.isDirectory) {
      throw StateError(
          'remote path "$remotePath" must name exactly one file; try "tree"');
    }
    final entry = entries.first;
    stderr.writeln('pulling ${entry.path} -> $localPath');
    final stopwatch = Stopwatch()..start();
    final bytes = await UsbSync.readBytes(
      sessionId: session.sessionId,
      path: remotePath,
    );
    stopwatch.stop();
    final file = File(localPath);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes, flush: true);
    final seconds = stopwatch.elapsedMilliseconds / 1000.0;
    final mb = bytes.length / (1024 * 1024);
    final speed = seconds > 0 ? mb / seconds : 0.0;
    print('wrote ${bytes.length} bytes (${_humanSize(bytes.length)}) '
        'in ${seconds.toStringAsFixed(2)}s at ${speed.toStringAsFixed(1)} MB/s');
    if (entry.sizeBytes != null && entry.sizeBytes != bytes.length) {
      stderr.writeln(
          'warning: device reported ${entry.sizeBytes} bytes, got ${bytes.length}');
    }
  } finally {
    await UsbSync.closeSession(sessionId: session.sessionId);
  }
}

String _humanSize(int? bytes) {
  if (bytes == null) return '          ?';
  const units = ['B', 'KiB', 'MiB', 'GiB', 'TiB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  final text = unit == 0 ? value.toStringAsFixed(0) : value.toStringAsFixed(1);
  final padded = '$text ${units[unit]}';
  return padded.padLeft(12);
}
