import "dart:async";

import "package:file_selector/file_selector.dart";
import "package:flutter/material.dart";
import "package:usb_mtp_client/usb_mtp_client.dart";

import "connection_art.dart";

const _teal = Color(0xff007963);
const _ink = Color(0xff153532);
const _muted = Color(0xff526969);
const _border = Color(0xffdce6e3);

void main() {
  runApp(const UsbSyncExampleApp());
}

class UsbSyncExampleApp extends StatelessWidget {
  const UsbSyncExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "USB MTP Browser",
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: _teal,
          primary: _teal,
          surface: Colors.white,
          onSurface: _ink,
          onSurfaceVariant: _muted,
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xfff5f8f7),
        dividerColor: _border,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          scrolledUnderElevation: 0,
          centerTitle: false,
        ),
        snackBarTheme: const SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: _ink,
        ),
      ),
      home: const DeviceListScreen(),
    );
  }
}

class DeviceListScreen extends StatefulWidget {
  const DeviceListScreen({super.key});

  @override
  State<DeviceListScreen> createState() => _DeviceListScreenState();
}

class _DeviceListScreenState extends State<DeviceListScreen> {
  bool _loading = false;
  String? _errorText;
  List<UsbDeviceInfo> _devices = const <UsbDeviceInfo>[];

  @override
  void initState() {
    super.initState();
    _loadDevices();
  }

  Future<void> _loadDevices() async {
    setState(() {
      _loading = true;
      _errorText = null;
    });

    try {
      final List<UsbDeviceInfo> devices = await UsbSync.listDevices(
        filter: const UsbFilter(transports: <UsbTransport>[UsbTransport.mtp]),
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _devices = devices;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorText = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 24,
        title: const Row(
          children: [
            _TileIcon(Icons.usb_rounded, solid: true),
            SizedBox(width: 12),
            Flexible(
              child: Text(
                "USB MTP Browser",
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
      body: _Workspace(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  "Connected devices",
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (MediaQuery.sizeOf(context).width < 480)
                IconButton.filled(
                  onPressed: _loading ? null : _loadDevices,
                  tooltip: "Refresh",
                  icon: const Icon(Icons.refresh),
                )
              else
                FilledButton.icon(
                  onPressed: _loading ? null : _loadDevices,
                  icon: const Icon(Icons.refresh),
                  label: const Text("Refresh"),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Expanded(
            child: _Panel(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _errorText != null
                  ? _Notice(
                      title: "Couldn’t scan for devices",
                      detail: _errorText!,
                      retry: _loadDevices,
                    )
                  : _devices.isEmpty
                  ? const _Notice(
                      title: "No devices connected",
                      detail:
                          "Connect a device with a USB data cable, then refresh.\nOn a phone, unlock it and select File transfer.",
                      art: true,
                    )
                  : ListView.separated(
                      itemCount: _devices.length,
                      separatorBuilder: (_, _) =>
                          const Divider(height: 1, color: _border),
                      itemBuilder: (context, index) {
                        final device = _devices[index];
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 10,
                          ),
                          leading: const _TileIcon(Icons.devices_other_rounded),
                          title: Text(
                            device.productName ?? device.id,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(_deviceSubtitle(device)),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  DeviceBrowserScreen(device: device),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }

  String _deviceSubtitle(UsbDeviceInfo device) {
    final List<String> parts = <String>[];
    if (device.manufacturerName != null &&
        device.manufacturerName!.trim().isNotEmpty) {
      parts.add(device.manufacturerName!);
    }
    if (device.vendorId != null) {
      parts.add("VID ${device.vendorId!.toRadixString(16).padLeft(4, "0")}");
    }
    if (device.productId != null) {
      parts.add("PID ${device.productId!.toRadixString(16).padLeft(4, "0")}");
    }
    if (device.transports.isNotEmpty) {
      parts.add(
        device.transports
            .map((UsbTransport x) => x.name.toUpperCase())
            .join(", "),
      );
    }
    return parts.isEmpty ? device.id : parts.join("  ·  ");
  }
}

class DeviceBrowserScreen extends StatefulWidget {
  const DeviceBrowserScreen({super.key, required this.device});

  final UsbDeviceInfo device;

  @override
  State<DeviceBrowserScreen> createState() => _DeviceBrowserScreenState();
}

class _DeviceBrowserScreenState extends State<DeviceBrowserScreen> {
  final _filter = TextEditingController();
  bool _opening = true;
  bool _loadingEntries = false;
  String? _readingPath;
  UsbFileTransfer? _transfer;
  UsbTransferProgress? _progress;
  String? _errorText;
  UsbSession? _session;
  String _currentPath = "/";
  String _requestedPath = "/";
  List<UsbEntry> _entries = const <UsbEntry>[];

  @override
  void initState() {
    super.initState();
    _openAndLoadRoot();
  }

  @override
  void dispose() {
    _filter.dispose();
    final transfer = _transfer;
    if (transfer != null) {
      unawaited(transfer.cancel().catchError((Object _) {}));
    }
    final String? sessionId = _session?.sessionId;
    if (sessionId != null) {
      UsbSync.closeSession(sessionId: sessionId);
    }
    super.dispose();
  }

  Future<void> _openAndLoadRoot() async {
    setState(() {
      _opening = true;
      _errorText = null;
    });

    try {
      final UsbSession session = await UsbSync.openDevice(
        deviceId: widget.device.id,
      );
      if (!mounted) {
        await UsbSync.closeSession(sessionId: session.sessionId);
        return;
      }
      setState(() {
        _session = session;
      });
      await _loadEntries("/");
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorText = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _opening = false;
        });
      }
    }
  }

  Future<void> _loadEntries(String path) async {
    final UsbSession? session = _session;
    if (session == null) {
      return;
    }

    setState(() {
      _loadingEntries = true;
      _requestedPath = path;
      _errorText = null;
    });

    try {
      final List<UsbEntry> entries = await UsbSync.listEntries(
        sessionId: session.sessionId,
        path: path,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        if (path != _currentPath) _filter.clear();
        _entries = entries.toList()
          ..sort((a, b) {
            if (a.isDirectory != b.isDirectory) return a.isDirectory ? -1 : 1;
            return a.name.toLowerCase().compareTo(b.name.toLowerCase());
          });
        _currentPath = path;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorText = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _loadingEntries = false;
        });
      }
    }
  }

  Future<void> _saveFile(UsbEntry entry) async {
    final session = _session;
    if (session == null || _readingPath != null) return;
    setState(() => _readingPath = entry.path);

    StreamSubscription<UsbTransferProgress>? subscription;
    try {
      final location = await getSaveLocation(suggestedName: entry.name);
      if (!mounted || location == null) return;
      final transfer = UsbSync.copyFile(
        sessionId: session.sessionId,
        path: entry.path,
        destinationPath: location.path,
      );
      setState(() => _transfer = transfer);
      subscription = transfer.progress.listen(
        (progress) {
          if (mounted) setState(() => _progress = progress);
        },
        onError: (Object _) {
          // The copy method reports the outcome even if progress is unavailable.
        },
      );
      final bytes = await transfer.completed;
      if (mounted) {
        _showTransferMessage("Saved $bytes bytes to ${location.path}");
      }
    } catch (error) {
      if (mounted) {
        _showTransferMessage(
          error is UsbSyncException && error.code == "cancelled"
              ? "Download cancelled"
              : "Save failed: $error",
        );
      }
    } finally {
      await subscription?.cancel();
      if (mounted) {
        setState(() {
          _readingPath = null;
          _transfer = null;
          _progress = null;
        });
      }
    }
  }

  void _showTransferMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _cancelTransfer() async {
    try {
      await _transfer?.cancel();
    } catch (error) {
      if (mounted) _showTransferMessage("Cancel failed: $error");
    }
  }

  Future<void> _readFile(UsbEntry entry) async {
    final UsbSession? session = _session;
    if (session == null || _readingPath != null) {
      return;
    }

    setState(() {
      _readingPath = entry.path;
    });
    try {
      final bytes = await UsbSync.readBytes(
        sessionId: session.sessionId,
        path: entry.path,
      );
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Read ${bytes.length} bytes: ${entry.path}")),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Read failed: $error")));
    } finally {
      if (mounted) {
        setState(() {
          _readingPath = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _opening || _loadingEntries || _readingPath != null;
    final parts = _currentPath.split('/').where((s) => s.isNotEmpty).toList();
    String pathTo(int depth) => "/${parts.take(depth).join('/')}";
    final query = _filter.text.trim().toLowerCase();
    final entries = query.isEmpty
        ? _entries
        : _entries.where((e) => e.name.toLowerCase().contains(query)).toList();
    final compact = MediaQuery.sizeOf(context).width < 600;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.device.productName ?? widget.device.id,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 19),
        ),
        actions: [
          IconButton(
            onPressed: busy || _session == null
                ? null
                : () => _loadEntries(_currentPath),
            tooltip: "Reload folder",
            icon: const Icon(Icons.refresh),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _Workspace(
        children: [
          Row(
            children: [
              IconButton.outlined(
                tooltip: "Up one folder",
                onPressed: busy || parts.isEmpty
                    ? null
                    : () => _loadEntries(pathTo(parts.length - 1)),
                icon: const Icon(Icons.arrow_upward, size: 19),
              ),
              Flexible(
                child: SingleChildScrollView(
                  reverse: true,
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (int i = 0; i <= parts.length; i++) ...[
                        if (i > 0)
                          const Icon(
                            Icons.chevron_right,
                            size: 18,
                            color: _muted,
                          ),
                        TextButton(
                          onPressed: busy || i == parts.length
                              ? null
                              : () => _loadEntries(pathTo(i)),
                          style: TextButton.styleFrom(
                            disabledForegroundColor: _ink,
                          ),
                          child: Text(i == 0 ? "Root" : parts[i - 1]),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key("folder-filter"),
                  controller: _filter,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: "Filter this folder",
                    filled: true,
                    fillColor: Colors.white,
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _filter.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: "Clear filter",
                            icon: const Icon(Icons.close),
                            onPressed: () => setState(_filter.clear),
                          ),
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: _border),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Text(
                "${entries.length} ${entries.length == 1 ? 'item' : 'items'}",
                style: const TextStyle(color: _muted),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: _Panel(
              child: _opening || _loadingEntries
                  ? const Center(child: CircularProgressIndicator())
                  : _errorText != null
                  ? _Notice(
                      title: _session == null
                          ? "Couldn’t open device"
                          : "Couldn’t load folder",
                      detail: _errorText!,
                      retry: _session == null
                          ? _openAndLoadRoot
                          : () => _loadEntries(_requestedPath),
                    )
                  : entries.isEmpty
                  ? _Notice(
                      title: query.isEmpty
                          ? "This folder is empty"
                          : "No matching items",
                      detail: query.isEmpty
                          ? ""
                          : "Try a different file or folder name.",
                    )
                  : ListView.separated(
                      key: ValueKey((_currentPath, query)),
                      itemCount: entries.length,
                      separatorBuilder: (_, _) =>
                          const Divider(height: 1, indent: 68, color: _border),
                      itemBuilder: (context, index) {
                        final entry = entries[index];
                        final folder = entry.isDirectory;
                        final size = entry.sizeBytes;
                        final save = UsbSync.supportsFileCopy;
                        return ListTile(
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: compact ? 10 : 18,
                            vertical: 4,
                          ),
                          leading: _TileIcon(
                            folder
                                ? Icons.folder_rounded
                                : Icons.insert_drive_file_outlined,
                            folder: folder,
                          ),
                          title: Tooltip(
                            message: entry.path,
                            child: Text(
                              entry.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          subtitle: compact && size != null && !folder
                              ? Text(_bytes(size))
                              : null,
                          trailing: folder
                              ? const Icon(Icons.chevron_right)
                              : Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (!compact && size != null)
                                      Text(
                                        _bytes(size),
                                        style: const TextStyle(color: _muted),
                                      ),
                                    IconButton(
                                      tooltip: save
                                          ? "Save file"
                                          : "Read bytes",
                                      icon: Icon(
                                        save
                                            ? Icons.download_rounded
                                            : Icons.visibility_outlined,
                                      ),
                                      onPressed: busy
                                          ? null
                                          : () => save
                                                ? _saveFile(entry)
                                                : _readFile(entry),
                                    ),
                                  ],
                                ),
                          onTap: busy
                              ? null
                              : () => folder
                                    ? _loadEntries(entry.path)
                                    : _readFile(entry),
                        );
                      },
                    ),
            ),
          ),
          if (_readingPath != null) _activity(),
        ],
      ),
    );
  }

  Widget _activity() {
    final total = _progress?.totalBytes;
    final done = _progress?.bytesCopied ?? 0;
    final ratio = total == null || total <= 0
        ? null
        : (done / total).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _readingPath!.split('/').last,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(value: ratio),
                if (_transfer != null)
                  Text(
                    "${_bytes(done)}${total == null ? '' : ' of ${_bytes(total)}'}",
                  ),
              ],
            ),
          ),
          if (_transfer != null)
            IconButton(
              onPressed: _cancelTransfer,
              tooltip: "Cancel download",
              icon: const Icon(Icons.close),
            ),
        ],
      ),
    );
  }
}

String _bytes(int count) {
  var value = count.toDouble();
  const units = ["B", "KB", "MB", "GB", "TB"];
  var i = 0;
  while (value >= 1000 && i < units.length - 1) {
    value /= 1000;
    i++;
  }
  return "${value.toStringAsFixed(i == 0 ? 0 : 1)} ${units[i]}";
}

class _Workspace extends StatelessWidget {
  const _Workspace({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.sizeOf(context).width < 600 ? 16.0 : 32.0;
    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Padding(
            padding: EdgeInsets.all(inset),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      side: const BorderSide(color: _border),
      borderRadius: BorderRadius.circular(18),
    ),
    child: child,
  );
}

class _TileIcon extends StatelessWidget {
  const _TileIcon(this.icon, {this.solid = false, this.folder = false});
  final IconData icon;
  final bool solid, folder;
  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(
      color: solid
          ? _teal
          : folder
          ? const Color(0xfffff3d9)
          : const Color(0xffe3f6ef),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Icon(
      icon,
      color: solid
          ? Colors.white
          : folder
          ? const Color(0xffbe7400)
          : _teal,
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.title,
    required this.detail,
    this.retry,
    this.art = false,
  });
  final String title, detail;
  final VoidCallback? retry;
  final bool art;
  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          if (art)
            const CustomPaint(size: Size(240, 152), painter: ConnectionArt())
          else
            Icon(
              retry == null ? Icons.folder_open_rounded : Icons.error_outline,
              size: 48,
              color: retry == null
                  ? _teal
                  : Theme.of(context).colorScheme.error,
            ),
          const SizedBox(height: 22),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
          ),
          if (detail.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: SelectableText(
                detail,
                textAlign: TextAlign.center,
                style: const TextStyle(color: _muted, height: 1.55),
              ),
            ),
          if (retry != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: OutlinedButton(
                onPressed: retry,
                child: const Text("Try again"),
              ),
            ),
        ],
      ),
    ),
  );
}
