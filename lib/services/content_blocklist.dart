import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/media_item.dart';

/// Local content blocklist. Entries are either exact work identities or title
/// keywords; no account/server sync is performed.
class ContentBlocklist extends ChangeNotifier {
  ContentBlocklist._();
  static final ContentBlocklist instance = ContentBlocklist._();

  static const _storageKey = 'content_blocklist_v1';
  final List<BlockEntry> _entries = [];
  bool _loaded = false;

  List<BlockEntry> get entries => List.unmodifiable(_entries);
  bool get isLoaded => _loaded;

  Future<void> load() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _entries
            ..clear()
            ..addAll(decoded.whereType<Map>().map(
              (value) => BlockEntry.fromJson(Map<String, dynamic>.from(value)),
            ));
        }
      } catch (_) {
        // A damaged preference must not prevent the app from starting.
      }
    }
    _loaded = true;
    notifyListeners();
  }

  bool blocks(MediaItem item) {
    if (!_loaded) return false;
    final id = item.id.trim();
    final title = _normalize(item.title);
    return _entries.any((entry) {
      if (entry.type == BlockEntryType.work) {
        return entry.workId == id &&
            (entry.workId.isNotEmpty) &&
            (entry.kind.isEmpty || entry.kind == item.kind) &&
            (entry.source.isEmpty || entry.source == item.source);
      }
      final keyword = _normalize(entry.value);
      return keyword.isNotEmpty && title.contains(keyword);
    });
  }

  List<MediaItem> filter(Iterable<MediaItem> items) =>
      items.where((item) => !blocks(item)).toList(growable: false);

  Future<bool> addWork(MediaItem item) async {
    await load();
    if (item.id.trim().isEmpty) return false;
    final exists = _entries.any((entry) =>
        entry.type == BlockEntryType.work &&
        entry.workId == item.id &&
        entry.kind == item.kind &&
        entry.source == item.source);
    if (exists) return false;
    _entries.add(BlockEntry.work(item));
    await _save();
    return true;
  }

  Future<bool> addKeyword(String value) async {
    await load();
    final keyword = value.trim();
    if (keyword.isEmpty) return false;
    final normalized = _normalize(keyword);
    if (_entries.any((entry) =>
        entry.type == BlockEntryType.keyword &&
        _normalize(entry.value) == normalized)) {
      return false;
    }
    _entries.add(BlockEntry.keyword(keyword));
    await _save();
    return true;
  }

  Future<void> remove(BlockEntry entry) async {
    await load();
    _entries.removeWhere((item) => item.key == entry.key);
    await _save();
  }

  Future<void> clear() async {
    await load();
    _entries.clear();
    await _save();
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      jsonEncode(_entries.map((entry) => entry.toJson()).toList()),
    );
    notifyListeners();
  }

  static String _normalize(String value) =>
      value.trim().toLowerCase().replaceAll(RegExp(r'\\s+'), '');
}

enum BlockEntryType { work, keyword }

class BlockEntry {
  const BlockEntry({
    required this.type,
    required this.value,
    this.workId = '',
    this.kind = '',
    this.source = '',
    this.title = '',
  });

  factory BlockEntry.work(MediaItem item) => BlockEntry(
        type: BlockEntryType.work,
        value: item.title,
        workId: item.id,
        kind: item.kind,
        source: item.source,
        title: item.title,
      );

  factory BlockEntry.keyword(String value) => BlockEntry(
        type: BlockEntryType.keyword,
        value: value,
      );

  factory BlockEntry.fromJson(Map<String, dynamic> json) => BlockEntry(
        type: json['type'] == 'work'
            ? BlockEntryType.work
            : BlockEntryType.keyword,
        value: json['value']?.toString() ?? '',
        workId: json['workId']?.toString() ?? '',
        kind: json['kind']?.toString() ?? '',
        source: json['source']?.toString() ?? '',
        title: json['title']?.toString() ?? '',
      );

  final BlockEntryType type;
  final String value;
  final String workId;
  final String kind;
  final String source;
  final String title;

  String get key => type == BlockEntryType.work
      ? 'work:$source:$kind:$workId'
      : 'keyword:${value.trim().toLowerCase()}';

  Map<String, dynamic> toJson() => {
        'type': type == BlockEntryType.work ? 'work' : 'keyword',
        'value': value,
        'workId': workId,
        'kind': kind,
        'source': source,
        'title': title,
      };
}
