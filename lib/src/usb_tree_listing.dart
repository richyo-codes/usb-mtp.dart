import "dart:collection";

import "models.dart";
import "usb_sync_platform_interface.dart";

/// The matching entries and whether a traversal limit stopped the search.
class UsbTreeListing {
  UsbTreeListing(List<UsbEntry> entries, {required this.truncated})
    : entries = List<UsbEntry>.unmodifiable(entries);

  final List<UsbEntry> entries;
  final bool truncated;
}

/// Walks directories breadth first using the backend's shallow listing API.
///
/// Extensions are case-insensitive and may start with a dot. When supplied,
/// only matching files are returned, but directories are still traversed.
/// [maxEntriesVisited] bounds entries inspected by the traversal. A backend
/// still returns one complete directory listing per call.
Future<UsbTreeListing> listUsbTree({
  required String sessionId,
  String path = "/",
  Iterable<String>? extensions,
  int maxResults = 1000,
  int maxEntriesVisited = 10000,
  int maxDirectories = 256,
}) async {
  for (final limit in {
    "maxResults": maxResults,
    "maxEntriesVisited": maxEntriesVisited,
    "maxDirectories": maxDirectories,
  }.entries) {
    if (limit.value < 1) {
      throw ArgumentError.value(limit.value, limit.key, "Must be positive");
    }
  }

  final suffixes = extensions?.map((extension) {
    final suffix = extension.toLowerCase();
    return suffix.startsWith(".") ? suffix : ".$suffix";
  }).toSet();
  final platform = UsbSyncPlatform.instance;
  final pending = Queue<String>()..add(path);
  final seen = <String>{path};
  final matches = <UsbEntry>[];
  var visited = 0;
  var directories = 0;
  while (pending.isNotEmpty) {
    if (directories == maxDirectories ||
        visited == maxEntriesVisited ||
        matches.length == maxResults) {
      return UsbTreeListing(matches, truncated: true);
    }
    directories++;
    final entries = await platform.listEntries(
      sessionId: sessionId,
      path: pending.removeFirst(),
    );
    for (final entry in entries) {
      if (visited == maxEntriesVisited || matches.length == maxResults) {
        return UsbTreeListing(matches, truncated: true);
      }
      visited++;
      if (entry.isDirectory && seen.add(entry.path)) {
        pending.add(entry.path);
      }
      if (suffixes == null ||
          (!entry.isDirectory &&
              suffixes.any(entry.name.toLowerCase().endsWith))) {
        matches.add(entry);
      }
    }
  }
  return UsbTreeListing(matches, truncated: false);
}
