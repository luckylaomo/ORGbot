import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/samples.dart';
import '../../data/store.dart';

/// 导入配置包的底部弹层。
///
/// 三条路径：
/// 1. 从剪贴板粘贴（最常见：从 GitHub 或聊天里复制）
/// 2. 手动粘贴 / 编辑 JSON
/// 3. 导入内置示例（离线可用）
class ImportSheet extends StatefulWidget {
  final bool sampleFirst;

  const ImportSheet({super.key, this.sampleFirst = false});

  static Future<void> show(BuildContext context, {bool sampleFirst = false}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ImportSheet(sampleFirst: sampleFirst),
    );
  }

  @override
  State<ImportSheet> createState() => _ImportSheetState();
}

class _ImportSheetState extends State<ImportSheet> {
  final TextEditingController _text = TextEditingController();
  String? _error;
  ImportPreview? _preview;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _analyze(String raw) {
    setState(() {
      _error = null;
      _preview = null;
      if (raw.trim().isEmpty) return;
      try {
        final pack = PackStore.instance.parseImport(raw);
        _preview = PackStore.instance.previewImport(pack);
      } catch (err) {
        _error = '解析失败：$err';
      }
    });
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text ?? '';
    if (text.isEmpty) {
      setState(() => _error = '剪贴板是空的');
      return;
    }
    _text.text = text;
    _analyze(text);
  }

  void _loadSample(String json) {
    _text.text = json;
    _analyze(json);
  }

  Future<void> _confirm() async {
    final preview = _preview;
    if (preview == null) return;
    final store = PackStore.instance;
    var pack = preview.pack;

    if (!preview.isNew) {
      final choice = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('已存在同 id 的配置包'),
          content: Text('「${pack.manifest.name}」(${pack.manifest.id}) 已在本地。要覆盖还是另存为新包？'),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'copy'),
              child: const Text('另存为新包'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, 'overwrite'),
              child: const Text('覆盖'),
            ),
          ],
        ),
      );
      if (choice == null) return;
      if (choice == 'copy') {
        pack = pack.copy();
        pack.manifest.id = '${pack.manifest.id}.imported'
            '${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}';
        pack.manifest.name = '${pack.manifest.name} 导入副本';
      }
    }

    await store.save(pack);
    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('已导入「${pack.manifest.name}」')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mq = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        minChildSize: 0.4,
        maxChildSize: 0.95,
        builder: (context, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(T.s4, T.s2, T.s4, T.s4),
          children: <Widget>[
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: T.s3),
                decoration: BoxDecoration(
                  color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Text('导入配置包', style: theme.textTheme.titleLarge),
            const SizedBox(height: T.s1),
            Text(
              '粘贴 pack.json 内容，或选择一个内置示例。',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: T.s4),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _paste,
                    icon: const Icon(Icons.content_paste, size: 18),
                    label: const Text('从剪贴板'),
                  ),
                ),
                const SizedBox(width: T.s2),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _text.clear(),
                    icon: const Icon(Icons.clear, size: 18),
                    label: const Text('清空'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: T.s4),
            Text('内置示例', style: theme.textTheme.titleMedium),
            const SizedBox(height: T.s2),
            Wrap(
              spacing: T.s2,
              runSpacing: T.s2,
              children: kSamples
                  .map((s) => ActionChip(
                        label: Text(s.label),
                        onPressed: () => _loadSample(s.json),
                      ))
                  .toList(),
            ),
            const SizedBox(height: T.s4),
            TextField(
              controller: _text,
              minLines: 8,
              maxLines: 16,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
              decoration: const InputDecoration(
                hintText: '{ "manifest": { ... } }',
                alignLabelWithHint: true,
              ),
              onChanged: _analyze,
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: T.s2),
              Text(
                _error!,
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
              ),
            ],
            if (_preview != null) ...<Widget>[
              const SizedBox(height: T.s3),
              _PreviewCard(preview: _preview!),
            ],
            const SizedBox(height: T.s4),
            FilledButton(
              onPressed: _preview == null ? null : _confirm,
              child: const Text('确认导入'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PreviewCard extends StatelessWidget {
  final ImportPreview preview;

  const _PreviewCard({required this.preview});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pack = preview.pack;
    final issues = PackStore.instance.validate(pack);
    return Container(
      padding: const EdgeInsets.all(T.s3),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(T.radiusSm),
        border: Border.all(color: theme.colorScheme.primary.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(pack.manifest.name, style: theme.textTheme.titleMedium),
              ),
              Text(
                preview.isNew ? '新包' : '同 id 已存在',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: preview.isNew ? const Color(0xFF3F8F5F) : theme.colorScheme.error,
                ),
              ),
            ],
          ),
          const SizedBox(height: T.s1),
          Text(
            '${pack.summary} · v${pack.manifest.version}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (issues.isNotEmpty) ...<Widget>[
            const SizedBox(height: T.s2),
            Text(
              '校验发现 ${issues.length} 个问题，导入后仍可修改。',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
            ),
            const SizedBox(height: T.s1),
            ...issues.take(3).map((i) => Text(
                  '· ${i.path} ${i.message}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                )),
          ],
        ],
      ),
    );
  }
}
