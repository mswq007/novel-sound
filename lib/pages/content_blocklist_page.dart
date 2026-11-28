import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../services/content_blocklist.dart';

class ContentBlocklistPage extends StatefulWidget {
  const ContentBlocklistPage({super.key});

  @override
  State<ContentBlocklistPage> createState() => _ContentBlocklistPageState();
}

class _ContentBlocklistPageState extends State<ContentBlocklistPage> {
  final _keywordController = TextEditingController();
  final _store = ContentBlocklist.instance;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    unawaited(_store.load());
  }

  @override
  void dispose() {
    _keywordController.dispose();
    super.dispose();
  }

  Future<void> _addKeyword() async {
    final value = _keywordController.text.trim();
    if (value.isEmpty || _saving) return;
    setState(() => _saving = true);
    final added = await _store.addKeyword(value);
    if (!mounted) return;
    _keywordController.clear();
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(added ? '已添加屏蔽词：$value' : '该屏蔽词已存在')),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('内容屏蔽')),
        body: ListenableBuilder(
          listenable: _store,
          builder: (context, _) {
            final entries = _store.entries;
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  '屏蔽关键词',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  '标题包含关键词的作品会从搜索结果中隐藏。关键词按包含关系匹配。',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _keywordController,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _addKeyword(),
                        decoration: const InputDecoration(
                          hintText: '输入要屏蔽的标题关键词',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _saving ? null : _addKeyword,
                      child: const Text('添加'),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '已屏蔽内容（${entries.length}）',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    if (entries.isNotEmpty)
                      TextButton(
                        onPressed: () async {
                          final confirmed = await showDialog<bool>(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: const Text('清空屏蔽名单？'),
                              content: const Text('清空后，所有屏蔽内容都会重新显示。'),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(context, false),
                                  child: const Text('取消'),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(context, true),
                                  child: const Text('清空'),
                                ),
                              ],
                            ),
                          );
                          if (confirmed == true) await _store.clear();
                        },
                        child: const Text('清空'),
                      ),
                  ],
                ),
                if (entries.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 28),
                    child: Center(child: Text('暂时没有屏蔽内容')),
                  )
                else
                  for (final entry in entries)
                    Card(
                      child: ListTile(
                        leading: Icon(
                          entry.type == BlockEntryType.work
                              ? Icons.bookmark_remove_outlined
                              : Icons.text_fields,
                        ),
                        title: Text(
                          entry.type == BlockEntryType.work
                              ? entry.title
                              : entry.value,
                        ),
                        subtitle: Text(
                          entry.type == BlockEntryType.work
                              ? '作品 ID：${entry.workId} · ${entry.kind}'
                              : '标题关键词',
                        ),
                        trailing: IconButton(
                          tooltip: '取消屏蔽',
                          icon: const Icon(Icons.close),
                          onPressed: () => _store.remove(entry),
                        ),
                      ),
                    ),
                const SizedBox(height: 16),
                Text(
                  '提示：目前关键词规则作用于搜索结果；误屏蔽时可在此取消。屏蔽名单只保存在本机。',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            );
          },
        ),
      );
}
