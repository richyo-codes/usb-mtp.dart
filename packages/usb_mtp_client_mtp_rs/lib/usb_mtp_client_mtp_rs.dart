/// Direct USB MTP backend for `usb_mtp_client`.
///
/// Adding this package to an application registers it automatically on Linux
/// and macOS. It talks to the device through `mtp-rs`, rather than a desktop
/// mount service such as GVFS or KDE KIO.
library;

import "dart:async";
import "dart:typed_data";

import "package:dart_mtp_rs/dart_mtp_rs.dart" as mtp;
import "package:usb_mtp_client/usb_mtp_client.dart";

/// A direct-USB [UsbSyncPlatform] implementation backed by `dart_mtp_rs`.
///
/// This is registered automatically by Flutter on Linux and macOS. Call
/// [registerWith] explicitly only when embedding Flutter in a way that does
/// not run plugin registration.
class MtpRsUsbSync extends UsbSyncPlatform {
  MtpRsUsbSync();

  static Future<void>? _rustInitialization;
  final Map<String, _Session> _sessions = <String, _Session>{};
  int _nextSessionId = 0;

  /// Registers this backend as the active [UsbSyncPlatform] implementation.
  static void registerWith() {
    UsbSyncPlatform.instance = MtpRsUsbSync();
  }

  Future<void> _ensureInitialized() {
    return _rustInitialization ??= mtp.RustLib.init();
  }

  @override
  Future<List<UsbDeviceInfo>> listDevices({
    UsbFilter filter = const UsbFilter(),
  }) async {
    await _ensureInitialized();
    try {
      return mtp
          .listDevices()
          .map(_deviceInfo)
          .where((UsbDeviceInfo device) => _matchesFilter(device, filter))
          .toList(growable: false);
    } catch (error) {
      throw _backendError("list_devices_failed", error);
    }
  }

  @override
  Stream<UsbDeviceEvent> watchDevices({
    UsbFilter filter = const UsbFilter(),
  }) async* {
    Map<String, UsbDeviceInfo> previous = <String, UsbDeviceInfo>{
      for (final UsbDeviceInfo device in await listDevices(filter: filter))
        device.id: device,
    };

    while (true) {
      await Future<void>.delayed(const Duration(seconds: 2));
      final Map<String, UsbDeviceInfo> current = <String, UsbDeviceInfo>{
        for (final UsbDeviceInfo device in await listDevices(filter: filter))
          device.id: device,
      };

      for (final MapEntry<String, UsbDeviceInfo> entry in current.entries) {
        final UsbDeviceInfo? old = previous[entry.key];
        if (old == null) {
          yield UsbDeviceEvent(
            type: UsbDeviceEventType.attached,
            device: entry.value,
          );
        } else if (!_sameDevice(old, entry.value)) {
          yield UsbDeviceEvent(
            type: UsbDeviceEventType.changed,
            device: entry.value,
          );
        }
      }
      for (final MapEntry<String, UsbDeviceInfo> entry in previous.entries) {
        if (!current.containsKey(entry.key)) {
          yield UsbDeviceEvent(
            type: UsbDeviceEventType.detached,
            device: entry.value,
          );
        }
      }
      previous = current;
    }
  }

  @override
  Future<UsbSession> openDevice({required String deviceId}) async {
    await _ensureInitialized();
    final mtp.DeviceSummary device;
    try {
      device = mtp.listDevices().firstWhere(
        (mtp.DeviceSummary item) => _deviceId(item) == deviceId,
      );
    } catch (error) {
      throw _backendError("device_not_found", error);
    }

    try {
      final BigInt handle = mtp.openDeviceByLocation(
        locationId: device.locationId,
      );
      final List<mtp.StorageInfoDto> storages = mtp.listStorages(handle: handle);
      if (storages.isEmpty) {
        mtp.closeDevice(handle: handle);
        throw const UsbSyncException(
          code: "no_storage",
          message: "The MTP device does not expose any storage.",
        );
      }

      final String sessionId = "mtp-rs-${++_nextSessionId}";
      _sessions[sessionId] = _Session(
        deviceId: deviceId,
        handle: handle,
        storageId: storages.first.id,
      );
      return UsbSession(sessionId: sessionId, deviceId: deviceId);
    } on UsbSyncException {
      rethrow;
    } catch (error) {
      throw _backendError("open_device_failed", error);
    }
  }

  @override
  Future<List<UsbEntry>> listEntries({
    required String sessionId,
    String path = "/",
  }) async {
    final _Session session = _session(sessionId);
    try {
      final BigInt? parent = _resolvePath(session, path);
      return mtp
          .listObjects(
            handle: session.handle,
            storageId: session.storageId,
            parentHandle: parent,
          )
          .map(
            (mtp.ObjectInfoDto object) => _entry(
              object,
              _joinPath(_normalPath(path), object.filename),
            ),
          )
          .toList(growable: false);
    } catch (error) {
      throw _backendError("list_entries_failed", error);
    }
  }

  @override
  Future<Uint8List> readBytes({
    required String sessionId,
    required String path,
  }) async {
    final _Session session = _session(sessionId);
    try {
      final BigInt object = _resolvePath(session, path, requireObject: true)!;
      return mtp.downloadObject(
        handle: session.handle,
        storageId: session.storageId,
        objectHandle: object,
      );
    } catch (error) {
      throw _backendError("read_failed", error);
    }
  }

  @override
  Future<void> closeSession({required String sessionId}) async {
    final _Session? session = _sessions.remove(sessionId);
    if (session == null) {
      return;
    }
    try {
      mtp.closeDevice(handle: session.handle);
    } catch (error) {
      throw _backendError("close_session_failed", error);
    }
  }

  _Session _session(String sessionId) {
    final _Session? session = _sessions[sessionId];
    if (session == null) {
      throw UsbSyncException(
        code: "unknown_session",
        message: "No open MTP session with id '$sessionId'.",
      );
    }
    return session;
  }

  BigInt? _resolvePath(
    _Session session,
    String path, {
    bool requireObject = false,
  }) {
    final List<String> segments = _pathSegments(path);
    BigInt? parent;
    mtp.ObjectInfoDto? current;
    for (final String segment in segments) {
      final List<mtp.ObjectInfoDto> children = mtp
          .listObjects(
            handle: session.handle,
            storageId: session.storageId,
            parentHandle: parent,
          )
          .where((mtp.ObjectInfoDto item) => item.filename == segment)
          .toList(growable: false);
      if (children.isEmpty) {
        throw UsbSyncException(
          code: "path_not_found",
          message: "No MTP object exists at '$path'.",
        );
      }
      current = children.first;
      parent = current.handle;
    }
    if (requireObject && current == null) {
      throw UsbSyncException(
        code: "path_is_directory",
        message: "'$path' does not name a file.",
      );
    }
    if (requireObject && current!.isFolder) {
      throw UsbSyncException(
        code: "path_is_directory",
        message: "'$path' names a directory, not a file.",
      );
    }
    if (current != null && !current.isFolder && !requireObject) {
      throw UsbSyncException(
        code: "path_is_file",
        message: "'$path' names a file, not a directory.",
      );
    }
    return parent;
  }
}

class _Session {
  const _Session({
    required this.deviceId,
    required this.handle,
    required this.storageId,
  });

  final String deviceId;
  final BigInt handle;
  final BigInt storageId;
}

UsbDeviceInfo _deviceInfo(mtp.DeviceSummary device) {
  return UsbDeviceInfo(
    id: _deviceId(device),
    vendorId: device.vendorId,
    productId: device.productId,
    manufacturerName: device.manufacturer,
    productName: device.product,
    serialNumber: device.serialNumber,
    transports: const <UsbTransport>[UsbTransport.mtp],
    capabilities: const <UsbCapability>[
      UsbCapability.enumerate,
      UsbCapability.readFiles,
      UsbCapability.watchEvents,
    ],
  );
}

String _deviceId(mtp.DeviceSummary device) => "mtp-rs:${device.locationId}";

bool _matchesFilter(UsbDeviceInfo device, UsbFilter filter) {
  if (filter.vendorIds.isNotEmpty && !filter.vendorIds.contains(device.vendorId)) {
    return false;
  }
  if (filter.productIds.isNotEmpty &&
      !filter.productIds.contains(device.productId)) {
    return false;
  }
  if (filter.transports.isNotEmpty &&
      !filter.transports.every(device.transports.contains)) {
    return false;
  }
  if (filter.requiredCapabilities.isNotEmpty &&
      !filter.requiredCapabilities.every(device.capabilities.contains)) {
    return false;
  }
  if (filter.productNamePattern case final String pattern) {
    if (!(RegExp(pattern, caseSensitive: false).hasMatch(device.productName ?? ""))) {
      return false;
    }
  }
  if (filter.manufacturerPattern case final String pattern) {
    if (!(RegExp(pattern, caseSensitive: false)
        .hasMatch(device.manufacturerName ?? ""))) {
      return false;
    }
  }
  return true;
}

UsbEntry _entry(mtp.ObjectInfoDto object, String path) {
  return UsbEntry(
    path: path,
    name: object.filename,
    isDirectory: object.isFolder,
    sizeBytes: _toIntOrNull(object.size),
    modifiedAtMs: _dateTimeToMilliseconds(object.modified),
  );
}

int? _toIntOrNull(BigInt value) {
  const int largestInt = 9223372036854775807;
  if (value > BigInt.from(largestInt)) {
    return null;
  }
  return value.toInt();
}

int? _dateTimeToMilliseconds(mtp.DateTimeDto? value) {
  if (value == null) {
    return null;
  }
  try {
    return DateTime.utc(
      value.year,
      value.month,
      value.day,
      value.hour,
      value.minute,
      value.second,
    ).millisecondsSinceEpoch;
  } on ArgumentError {
    return null;
  }
}

List<String> _pathSegments(String path) {
  final List<String> segments = path.split("/").where((String x) => x.isNotEmpty).toList();
  if (segments.any((String x) => x == "." || x == "..")) {
    throw UsbSyncException(
      code: "invalid_path",
      message: "MTP paths cannot contain '.' or '..': '$path'.",
    );
  }
  return segments;
}

String _normalPath(String path) {
  final List<String> segments = _pathSegments(path);
  return segments.isEmpty ? "/" : "/${segments.join("/")}";
}

String _joinPath(String parent, String name) =>
    parent == "/" ? "/$name" : "$parent/$name";

bool _sameDevice(UsbDeviceInfo a, UsbDeviceInfo b) {
  return a.id == b.id &&
      a.vendorId == b.vendorId &&
      a.productId == b.productId &&
      a.manufacturerName == b.manufacturerName &&
      a.productName == b.productName &&
      a.serialNumber == b.serialNumber;
}

UsbSyncException _backendError(String code, Object error) {
  if (error is UsbSyncException) {
    return error;
  }
  return UsbSyncException(code: code, message: error.toString(), details: error);
}
