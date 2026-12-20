import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../domain/item.dart';
import '../domain/settings.dart';

/// Everything Shelf-life keeps: the items and the settings.
class ShelfSnapshot {
  const ShelfSnapshot({required this.items, this.settings});

  final List<ShelfItem> items;

  /// Null when nothing has been saved yet, so defaults can follow the locale.
  final AppSettings? settings;
}

/// The JSON format used both for the app's own file and for backups, so a
/// backup is a plain copy of the shelf.
abstract final class ShelfCodec {
  static const String appId = 'shelf-life';
  static const int formatVersion = 1;

  static String encode(
    List<ShelfItem> items,
    AppSettings settings, {
    DateTime? savedAt,
  }) {
    return const JsonEncoder.withIndent('  ').convert({
      'app': appId,
      'format': formatVersion,
      'savedAt': (savedAt ?? DateTime.now()).toUtc().toIso8601String(),
      'settings': settings.toJson(),
      'items': [for (final item in items) item.toJson()],
    });
  }

  /// Throws a [FormatException] if [text] is not a Shelf-life file.
  /// Individual damaged items are skipped rather than failing the whole file.
  static ShelfSnapshot decode(String text) {
    Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException {
      throw const FormatException('This file is not valid JSON.');
    }
    if (json is! Map || json['app'] != appId) {
      throw const FormatException('This is not a Shelf-life backup.');
    }
    final format = json['format'];
    if (format is int && format > formatVersion) {
      throw const FormatException(
        'This backup comes from a newer version of Shelf-life.',
      );
    }
    final rawItems = json['items'];
    return ShelfSnapshot(
      items: [
        if (rawItems is List)
          for (final raw in rawItems) ?ShelfItem.fromJson(raw),
      ],
      settings: json['settings'] is Map
          ? AppSettings.fromJson(json['settings'])
          : null,
    );
  }

  /// Adds the items in [incoming] to [current]. Where both have an item
  /// with the same id, the one edited last wins.
  static ({List<ShelfItem> items, int added, int updated}) merge(
    List<ShelfItem> current,
    List<ShelfItem> incoming,
  ) {
    final byId = {for (final item in current) item.id: item};
    var added = 0;
    var updated = 0;
    for (final item in incoming) {
      final existing = byId[item.id];
      if (existing == null) {
        byId[item.id] = item;
        added++;
      } else if (item.updatedAt.isAfter(existing.updatedAt)) {
        byId[item.id] = item;
        updated++;
      }
    }
    return (items: byId.values.toList(), added: added, updated: updated);
  }
}

abstract class ShelfStore {
  Future<ShelfSnapshot> load();

  Future<void> save(List<ShelfItem> items, AppSettings settings);

  /// Set when [load] found a damaged file and started over.
  String? get recoveryNote;
}

/// Keeps the shelf in one JSON file in the app's private storage. Writes go
/// to a temporary file that is then renamed over the old one, so a crash
/// mid-write never leaves a half-written shelf.
class FileShelfStore implements ShelfStore {
  FileShelfStore(this.file);

  static Future<FileShelfStore> open() async {
    final directory = await getApplicationSupportDirectory();
    return FileShelfStore(File('${directory.path}/shelf.json'));
  }

  final File file;
  Future<void> _lastWrite = Future<void>.value();

  @override
  String? recoveryNote;

  File get _temp => File('${file.path}.tmp');

  @override
  Future<ShelfSnapshot> load() async {
    if (!await file.exists() && await _temp.exists()) {
      await _temp.rename(file.path);
    }
    if (!await file.exists()) return const ShelfSnapshot(items: []);
    try {
      return ShelfCodec.decode(await file.readAsString());
    } on FormatException {
      final aside = File(
        '${file.path}.damaged-${DateTime.now().millisecondsSinceEpoch}',
      );
      await file.rename(aside.path);
      recoveryNote =
          'Your saved shelf could not be read, so Shelf-life started a new '
          'one. The old file was kept as ${aside.uri.pathSegments.last}.';
      return const ShelfSnapshot(items: []);
    }
  }

  @override
  Future<void> save(List<ShelfItem> items, AppSettings settings) {
    final text = ShelfCodec.encode(items, settings);
    // Chain writes so they land in order, and keep the chain alive after a
    // failed write.
    final write = _lastWrite.catchError((Object _) {}).then((_) => _write(text));
    _lastWrite = write;
    return write;
  }

  Future<void> _write(String text) async {
    await file.parent.create(recursive: true);
    final temp = _temp;
    await temp.writeAsString(text, flush: true);
    await temp.rename(file.path);
  }
}

/// A store that forgets everything, for tests.
class MemoryShelfStore implements ShelfStore {
  MemoryShelfStore([ShelfSnapshot? initial])
    : _snapshot = initial ?? const ShelfSnapshot(items: []);

  ShelfSnapshot _snapshot;
  int saveCount = 0;

  ShelfSnapshot get snapshot => _snapshot;

  @override
  String? get recoveryNote => null;

  @override
  Future<ShelfSnapshot> load() async => _snapshot;

  @override
  Future<void> save(List<ShelfItem> items, AppSettings settings) async {
    saveCount++;
    _snapshot = ShelfSnapshot(items: List.of(items), settings: settings);
  }
}
