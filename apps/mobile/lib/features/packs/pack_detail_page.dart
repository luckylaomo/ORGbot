import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/store.dart';
import '../../data/validator.dart';
import '../../widgets/common.dart';
import '../activity/activity_editor_page.dart';
import '../../data/registry.dart';
import '../library/entity_list_page.dart';
import '../monster/monster_editor_page.dart';
import '../templates/template_gallery.dart';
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
            padding: const EdgeInsets.fromLTRB(D.s4, D.s2, D.s4, D.s4),
            children: <Widget>[
              _Header(pack: pack, issueCount: issues.length, onShowIssues: () => _showIssues(issues)),
              const SizedBox(height: D.s4),
              _EntitySection(
                title: '内容',
                icon: Icons.widgets_outlined,
                pack: pack,
                entries: kContentEntities,
                onOpen: (entry) => _openEntity(pack, entry),
              ),
              const SizedBox(height: D.s4),
              _EntitySection(
                title: '系统配置',
                icon: Icons.settings_suggest_outlined,
                pack: pack,
                entries: kSystemEntities,
                onOpen: (entry) => _openEntity(pack, entry),
              ),
              const SizedBox(height: D.s4),
              _MetaSection(pack: pack),
              const SizedBox(height: D.s4),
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

  void _openEntity(Pack pack, EntityRegistryEntry entry) {
    switch (entry.key) {
      case 'monsters':
        if (pack.monsters.isEmpty) {
          _addMonster(pack);
        } else {
          Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => MonsterEditorPage(packId: pack.manifest.id, monsterIndex: 0),
          ));
        }
      case 'activities':
        if (pack.activities.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('还没有活动，先新建一个')),
          );
        } else {
          Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => ActivityEditorPage(packId: pack.manifest.id, activityIndex: 0),
          ));
        }
      case 'equipments':
        Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => EntityListPage<Equipment>(
            packId: pack.manifest.id,
            kind: equipmentKind,
            title: '装备',
            emptyHint: '装备决定属性加成与词条池，先建一件武器试试。',
          ),
        ));
      case 'techniques':
        Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => EntityListPage<Technique>(
            packId: pack.manifest.id,
            kind: techniqueKind,
            title: '功法',
            emptyHint: '功法提供常驻加成，按流派区分。',
          ),
        ));
      case 'skills':
        Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => EntityListPage<Skill>(
            packId: pack.manifest.id,
            kind: skillKind,
            title: '技能',
            emptyHint: '技能是战斗中的行动，怪物和玩家都用它。',
          ),
        ));
      case 'items':
        Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => EntityListPage<GameItem>(
            packId: pack.manifest.id,
            kind: itemKind,
            title: '道具',
            emptyHint: '材料、消耗品、战斗道具都在这里定义。',
          ),
        ));
      case 'dropTables':
        Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => EntityListPage<DropTable>(
            packId: pack.manifest.id,
            kind: dropTableKind,
            title: '掉落表',
            emptyHint: '可复用的掉落配置，供怪物引用。',
          ),
        ));
      case 'realms':
        Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => EntityListPage<RealmDef>(
            packId: pack.manifest.id,
            kind: realmKind,
            title: '境界体系',
            emptyHint: '还没有境界配置。可以从模板库导入「境界体系」模板。',
          ),
        ));
      case 'shop':
        Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => EntityListPage<ShopEntry>(
            packId: pack.manifest.id,
            kind: shopKind,
            title: '商店定价',
            emptyHint: '还没有商品。可以从模板库导入「商店定价」模板。',
          ),
        ));
    }
  }

  Future<void> _addMonster(Pack pack) async {
    pack.monsters.add(Monster(id: 'monster_${pack.monsters.length + 1}', name: '新怪物'));
    await _store.save(pack);
    if (!mounted) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => MonsterEditorPage(packId: pack.manifest.id, monsterIndex: 0),
    ));
  }

  Future<void> _export(Pack pack) async {
    final json = _store.exportString(pack);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(D.s4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text('导出「${pack.manifest.name}」', style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: D.s1),
              Text(
                '${json.length} 字符 · 可直接提交到 Git 仓库',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: D.s3),
              Container(
                constraints: const BoxConstraints(maxHeight: 240),
                padding: const EdgeInsets.all(D.s2),
                decoration: BoxDecoration(
                  color: Theme.of(ctx).inputDecorationTheme.fillColor,
                  borderRadius: BorderRadius.circular(D.radiusSm),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    json,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                  ),
                ),
              ),
              const SizedBox(height: D.s3),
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
                  const SizedBox(width: D.s2),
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
          padding: const EdgeInsets.all(D.s4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text('校验结果', style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: D.s2),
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
          padding: const EdgeInsets.all(D.s4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text('历史版本', style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: D.s1),
              Text(
                versions.isEmpty ? '还没有历史快照。' : '共 ${versions.length} 份，最多保留 30 份。',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: D.s2),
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
        const SizedBox(height: D.s1),
        Text(
          [
            'v${pack.manifest.version}',
            if (pack.manifest.author.isNotEmpty) pack.manifest.author,
            if (pack.manifest.license.isNotEmpty) pack.manifest.license,
          ].join(' · '),
          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        if (pack.manifest.description.isNotEmpty) ...<Widget>[
          const SizedBox(height: D.s2),
          Text(pack.manifest.description, style: theme.textTheme.bodyMedium),
        ],
        const SizedBox(height: D.s3),
        Wrap(
          spacing: D.s2,
          runSpacing: D.s2,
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
      padding: const EdgeInsets.symmetric(horizontal: D.s2 + 2, vertical: D.s1),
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

class _EntitySection extends StatelessWidget {
  final String title;
  final IconData icon;
  final Pack pack;
  final List<EntityRegistryEntry> entries;
  final void Function(EntityRegistryEntry entry) onOpen;

  const _EntitySection({
    required this.title,
    required this.icon,
    required this.pack,
    required this.entries,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SectionCard(
      title: title,
      icon: icon,
      children: <Widget>[
        for (final entry in entries)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(entry.icon, size: 20, color: theme.colorScheme.onSurfaceVariant),
            title: Text(entry.label, style: theme.textTheme.bodyLarge),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  '${entry.countOf(pack)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: D.s1),
                Icon(Icons.chevron_right, size: 18, color: theme.colorScheme.onSurfaceVariant),
              ],
            ),
            onTap: () => onOpen(entry),
          ),
      ],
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
        padding: const EdgeInsets.only(bottom: D.s2),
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
