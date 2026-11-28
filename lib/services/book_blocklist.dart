import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/media_item.dart';

/// 本地拉黑名单。用来源 + 媒介类型 + ID 组成键，避免不同平台的同号作品冲突。
class BookBlocklist {
  BookBlocklist._();

  static const _storageKey = 'book_blocklist_v1';
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);
  static Set<String> _keys = <String>{};
  static bool _loaded = false;

  static String keyOf(MediaItem item) =>
      '${item.source}|${item.kind}|${item.id}';

  static Future<void> load() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    _keys = (prefs.getStringList(_storageKey) ?? const <String>[]).toSet();
    _loaded = true;
    revision.value++;
  }

  static bool contains(MediaItem item) => _keys.contains(keyOf(item));

  static Future<void> addId(String id) async {
    final normalized = id.trim();
    if (normalized.isEmpty) return;
    await load();
    _keys.add('fanqie|book|$normalized');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_storageKey, _keys.toList()..sort());
    revision.value++;
  }

  static Future<void> add(MediaItem item) async {
    await load();
    _keys.add(keyOf(item));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_storageKey, _keys.toList()..sort());
    revision.value++;
  }

  static Future<void> confirmAndBlock(
    BuildContext context,
    MediaItem item,
  ) async {
    await load();
    if (!context.mounted) return;
    final alreadyBlocked = contains(item);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(alreadyBlocked ? '移出拉黑名单？' : '屏蔽这本小说？'),
        content: Text(
          alreadyBlocked
              ? '“${item.title}”已在拉黑名单中，是否恢复显示？'
              : '确定屏蔽“${item.title}”？屏蔽后首页将不再推荐这部作品。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(alreadyBlocked ? '恢复显示' : '确认屏蔽'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (alreadyBlocked) {
      _keys.remove(keyOf(item));
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_storageKey, _keys.toList()..sort());
      revision.value++;
    } else {
      await add(item);
    }
  }
}
