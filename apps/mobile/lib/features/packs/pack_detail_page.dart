import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/store.dart';
import '../../data/validator.dart';
import '../../widgets/common.dart';
import '../activity/activity_editor_page.dart';
import '../monster/monster_editor_page.dart';
import '../preview/preview_page.dart';

/// 单个配置包的详情：内容分区、元数据、推送与版本历史。
class PackDetailPage extends StatefulWidget {
  final String packId;

  const PackDetailPage({super.key, required this.packId});

  @override
  State<PackDetailPage> createState() => _PackDetailPageState();
}

class _PackDetailPageState extends State<PackDetailPage> {
  final PackStore _store = PackStore.instance;

  Pack? get _pack => _store.byId(widget.packId);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final pack = _pack;
        if (pack == null) {
          return Scaffold(
            appBar: AppBar(),
            body: EmptyState(
              icon: Icons.help_outline,
              title: '这个配置包已被删除',
              message: '返回列表看看其他的。',
              action: FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('返回'),
              ),
            ),
          );
        }
        final issues = _store.validate(pack);
        return Scaffold(
          appBar: AppBar(
            title: Text(pack.manifest.name, overflow: TextOverflow.ellipsis),
            actions: <Widget>[
              IconButton(
                tooltip: '导出',
                icon: const Icon(Icons.ios_share),
                onPressed: () => _export(pack),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(T.s4, T.s2, T.s4, T.s4),
            children: <Widget>[
              _Header(pack: pack, issueCount: issues.length, onShowIssues: () => _showIssues(issues)),
              const SizedBox(height: T.s4),
              _ContentSection(pack: pack),
              const SizedBox(height: T.s4),
              _MetaSection(pack: pack),
              const SizedBox(height: T.s4),
              _ActionSection(
                pack: pack,
                onHistory: () => _showHistory(pack),
                onDelete: () => _delete(pack),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _export(Pack pack) async {
    final json = _store.exportString(pack);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(T.s4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text('导出「${pack.manifest.name}」', style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: T.s1),
              Text(
                '${json.length} 字符 · 可直接提交到 Git 仓库',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: T.s3),
              Container(
                constraints: const BoxConstraints(maxHeight: 240),
                padding: const EdgeInsets.all(T.s2),
                decoration: BoxDecoration(
                  color: Theme.of(ctx).inputDecorationTheme.fillColor,
                  borderRadius: BorderRadius.circular(T.radiusSm),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    json,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                  ),
                ),
              ),
              const SizedBox(height: T.s3),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: json));
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('已复制到剪贴板')),
                          );
                        }
                      },
                      icon: const Icon(Icons.copy, size: 18),
                      label: const Text('复制 JSON'),
                    ),
                  ),
                  const SizedBox(width: T.s2),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => PreviewPage(pack: pack),
                          ),
                        );
                      },
                      icon: const Icon(Icons.visibility_outlined, size: 18),
                      label: const Text('预览'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showIssues(List<Issue> issues) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(T.s4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text('校验结果', style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: T.s2),
              if (issues.isEmpty)
                Text('全部通过。', style: Theme.of(ctx).textTheme.bodyMedium)
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: issues.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.error_outline, size: 18),
                      title: Text(issues[i].path, style: const TextStyle(fontSize: 12)),
                      subtitle: Text(issues[i].message, style: const TextStyle(fontSize: 13)),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showHistory(Pack pack) async {
    final versions = await _store.versions(pack.manifest.id);
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(T.s4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text('历史版本', style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: T.s1),
              Text(
                versions.isEmpty ? '还没有历史快照。' : '共 ${versions.length} 份，最多保留 30 份。',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: T.s2),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: versions.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final v = versions[i];
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(_formatTime(v.savedAt)),
                      subtitle: Text('${v.entityCount} 个条目'),
                      trailing: TextButton(
                        onPressed: () async {
                          final restored = await _store.readVersion(v.path);
                          if (restored == null || !ctx.mounted) return;
                          Navigator.pop(ctx);
                          await _store.save(restored);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('已恢复到该版本')),
                            );
                          }
                        },
                        child: const Text('恢复'),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _formatTime(DateTime t) =>
      '${t.month}/${t.day} ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _delete(Pack pack) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除配置包'),
        content: Text('「${pack.manifest.name}」及历史版本会一起删除。'),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _store.delete(pack.manifest.id);
    if (mounted) Navigator.pop(context);
  }
}

class _Header extends StatelessWidget {
  final Pack pack;
  final int issueCount;
  final VoidCallback onShowIssues;

  const _Header({required this.pack, required this.issueCount, required this.onShowIssues});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(pack.manifest.name, style: theme.textTheme.titleLarge),
        const SizedBox(height: T.s1),
        Text(
          [
            'v${pack.manifest.version}',
            if (pack.manifest.author.isNotEmpty) pack.manifest.author,
            if (pack.manifest.license.isNotEmpty) pack.manifest.license,
          ].join(' · '),
          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        if (pack.manifest.description.isNotEmpty) ...<Widget>[
          const SizedBox(height: T.s2),
          Text(pack.manifest.description, style: theme.textTheme.bodyMedium),
        ],
        const SizedBox(height: T.s3),
        Wrap(
          spacing: T.s2,
          runSpacing: T.s2,
          children: <Widget>[
            _StatChip(label: '怪物', value: pack.monsters.length),
            _StatChip(label: '活动', value: pack.activities.length),
            _StatChip(label: '装备', value: pack.equipments.length),
            _StatChip(label: '功法', value: pack.techniques.length),
            _StatChip(label: '技能', value: pack.skills.length),
            _StatChip(label: '道具', value: pack.items.length),
            IssueChip(issueCount: issueCount, onTap: onShowIssues),
          ],
        ),
      ],
    );
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final int value;

  const _StatChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: T.s2 + 2, vertical: T.s1),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        '$label $value',
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _ContentSection extends StatelessWidget {
  final Pack pack;

  const _ContentSection({required this.pack});

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: '内容',
      icon: Icons.widgets_outlined,
      children: <Widget>[
        _Row(
          icon: Icons.cruelty_free_outlined,
          label: '怪物',
          count: pack.monsters.length,
          onTap: () => _openMonsters(context),
        ),
        _Row(
          icon: Icons.event_outlined,
          label: '活动',
          count: pack.activities.length,
          onTap: () => _openActivities(context),
        ),
        _Row(
          icon: Icons.shield_outlined,
          label: '装备',
          count: pack.equipments.length,
          onTap: () => _notYet(context, '装备编辑'),
        ),
        _Row(
          icon: Icons.menu_book_outlined,
          label: '功法',
          count: pack.techniques.length,
          onTap: () => _notYet(context, '功法编辑'),
        ),
        _Row(
          icon: Icons.auto_awesome_outlined,
          label: '技能',
          count: pack.skills.length,
          onTap: () => _notYet(context, '技能编辑'),
        ),
        _Row(
          icon: Icons.inventory_2_outlined,
          label: '道具',
          count: pack.items.length,
          onTap: () => _notYet(context, '道具编辑'),
        ),
      ],
    );
  }

  void _openMonsters(BuildContext context) {
    if (pack.monsters.isEmpty) {
      _addMonster(context);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MonsterEditorPage(packId: pack.manifest.id, monsterIndex: 0),
      ),
    );
  }

  Future<void> _addMonster(BuildContext context) async {
    final pack = this.pack;
    final monster = Monster(id: 'monster_${pack.monsters.length + 1}', name: '新怪物');
    pack.monsters.add(monster);
    await PackStore.instance.save(pack);
    if (!context.mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MonsterEditorPage(
          packId: pack.manifest.id,
          monsterIndex: pack.monsters.length - 1,
        ),
      ),
    );
  }

  void _openActivities(BuildContext context) {
    if (pack.activities.isEmpty) {
      _notYet(context, '活动（先新建一个）');
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ActivityEditorPage(packId: pack.manifest.id, activityIndex: 0),
      ),
    );
  }

  void _notYet(BuildContext context, String what) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$what 编辑器正在迁移到新结构，当前版本先支持怪物与活动。')),
    );
  }
}

class _Row extends StatelessWidget {
  final IconData icon;
  final String label;
  final int count;
  final VoidCallback onTap;

  const _Row({
    required this.icon,
    required this.label,
    required this.count,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, size: 20, color: theme.colorScheme.onSurfaceVariant),
      title: Text(label, style: theme.textTheme.bodyLarge),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            '$count',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: T.s1),
          Icon(Icons.chevron_right, size: 18, color: theme.colorScheme.onSurfaceVariant),
        ],
      ),
      onTap: onTap,
    );
  }
}

class _MetaSection extends StatelessWidget {
  final Pack pack;

  const _MetaSection({required this.pack});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final m = pack.manifest;
    return SectionCard(
      title: '元数据',
      icon: Icons.info_outline,
      initiallyExpanded: false,
      children: <Widget>[
        _kv(theme, '包 id', m.id),
        _kv(theme, '版本', m.version),
        _kv(theme, 'schemaVersion', m.schemaVersion.toString()),
        _kv(theme, '优先级', m.priority.toString()),
        if (m.tags.isNotEmpty) _kv(theme, '标签', m.tags.join('、')),
        if (pack.xExt.isNotEmpty) _kv(theme, '扩展字段', pack.xExt.keys.join('、')),
      ],
    );
  }

  Widget _kv(ThemeData theme, String k, String v) => Padding(
        padding: const EdgeInsets.only(bottom: T.s2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: 96,
              child: Text(
                k,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            Expanded(
              child: Text(v, style: theme.textTheme.bodySmall),
            ),
          ],
        ),
      );
}

class _ActionSection extends StatelessWidget {
  final Pack pack;
  final VoidCallback onHistory;
  final VoidCallback onDelete;

  const _ActionSection({
    required this.pack,
    required this.onHistory,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SectionCard(
      title: '操作',
      icon: Icons.tune,
      children: <Widget>[
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.history, size: 20),
          title: const Text('历史版本'),
          subtitle: const Text('最多保留 30 份快照，可一键恢复'),
          onTap: onHistory,
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.visibility_outlined, size: 20),
          title: const Text('预览整包'),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => PreviewPage(pack: pack)),
          ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.delete_outline, size: 20, color: theme.colorScheme.error),
          title: Text('删除此包', style: TextStyle(color: theme.colorScheme.error)),
          onTap: onDelete,
        ),
      ],
    );
  }
}
