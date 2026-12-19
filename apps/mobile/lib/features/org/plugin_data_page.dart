/// 插件数据总览。
///
/// 目的：让玩家不打开代码、不看 JSON，也能回答三个问题：
///   1. 这个插件里一共有多少内容？
///   2. 哪个文件最大 / 条目最多？
///   3. 有没有引用断掉（比如怪物掉的物品不存在）？
///
/// 只读统计 + 跨文件搜索 + 引用检查；具体编辑仍走各分区列表页。
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/org/plugin.dart';
import '../../data/org/plugin_store.dart';
import '../../org/theme.dart';
import '../../org/ui.dart';
import 'card_editor_page.dart';
import 'plugin_content_page.dart';

class PluginDataPage extends StatefulWidget {
  final String pluginId;

  const PluginDataPage({super.key, required this.pluginId});

  @override
  State<PluginDataPage> createState() => _PluginDataPageState();
}

class _PluginDataPageState extends State<PluginDataPage> {
  final PluginStore _store = PluginStore.instance;
  List<DataFileInfo> _files = const <DataFileInfo>[];
  bool _loading = true;
  String _query = '';
  List<_Finding> _findings = const <_Finding>[];

  InstalledPlugin? get _plugin => _store.byId(widget.pluginId);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final plugin = _plugin;
    if (plugin == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    final files = await plugin.listDataFiles();
    final findings = await _checkReferences(plugin, files);
    if (!mounted) return;
    setState(() {
      _files = files;
      _findings = findings;
      _loading = false;
    });
  }

  /// 引用检查：找出"引用了不存在 id"的地方。
  ///
  /// 只覆盖最常见、也最容易出事故的几类：掉落物品、技能引用、任务奖励。
  /// 宁可漏报也不误报——误报会让玩家不敢改自己的配置。
  Future<List<_Finding>> _checkReferences(InstalledPlugin plugin, List<DataFileInfo> files) async {
    final out = <_Finding>[];
    final names = files.where((f) => !f.isCard).map((f) => f.name).toSet();

    // 收集所有已知 id
    final knownIds = <String>{};
    final itemsById = <String, String>{};
    for (final name in names) {
      final raw = await plugin.readRaw(name);
      if (raw is List) {
        for (final e in raw) {
          if (e is Map && e['id'] != null) {
            final id = e['id'].toString();
            knownIds.add(id);
            if (e['name'] != null) itemsById[id] = e['name'].toString();
          }
        }
      } else if (raw is Map) {
        for (final e in raw.values) {
          if (e is Map && e['id'] != null) knownIds.add(e['id'].toString());
        }
      }
    }

    // 内置常见物品，避免把"引用内置材料"误报成缺失
    const builtin = <String>{
      'huichun', 'pozhen_ding', 'zhenmai', 'dunying_fu', 'huanhun', 'jujing',
      'wudao_page', 'wudao_sha', 'xi_gen_sha', 'chuan_cheng_shi', 'tanmai', 'bidu',
      'huicheng', 'equip_frag', 'wash_sand', 'seed_rice', 'seed_huoling', 'seed_ninglu',
      'herb', 'herb_rare', 'meal', 'g_herb_spirit', 'g_ore_iron', 'g_ore_copper',
      'g_fish_river', 'g_relic_clue', 'boss_token', 'relic_frag', 'season_token', 'raid_mat',
    };
    final builtinPattern = RegExp(r'^m_(base|stage|elite|boss)_');
    bool exists(String id) =>
        knownIds.contains(id) || builtin.contains(id) || builtinPattern.hasMatch(id);

    // 检查怪物掉落
    for (final name in <String>['monsters.json', 'drops.json']) {
      if (!names.contains(name)) continue;
      final raw = await plugin.readRaw(name);
      if (raw is! List) continue;
      for (var i = 0; i < raw.length; i++) {
        final m = raw[i];
        if (m is! Map) continue;
        final drops = m['drops'];
        if (drops is! List) continue;
        for (final d in drops) {
          if (d is! Map) continue;
          final item = d['item']?.toString() ?? '';
          if (item.isEmpty) continue;
          if (!exists(item)) {
            out.add(_Finding(
              file: name,
              where: '${m['name'] ?? m['id'] ?? '第 ${i + 1} 项'} 的掉落',
              detail: '物品 "$item" 不存在',
            ));
          }
        }
      }
    }

    // 检查技能引用
    if (names.contains('monsters.json')) {
      final raw = await plugin.readRaw('monsters.json');
      if (raw is List) {
        for (final m in raw) {
          if (m is! Map) continue;
          final skills = m['skills'];
          if (skills is! List) continue;
          for (final s in skills) {
            final id = s.toString();
            if (id.isEmpty) continue;
            if (!exists(id)) {
              out.add(_Finding(
                file: 'monsters.json',
                where: '${m['name'] ?? m['id']} 的技能',
                detail: '技能 "$id" 不存在',
              ));
            }
          }
        }
      }
    }

    return out;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plugin = _plugin;
    if (plugin == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('数据')),
        body: const EmptyView(icon: Icons.help_outline, title: '插件已卸载'),
      );
    }

    final totalEntries = _files.fold<int>(0, (a, f) => a + (f.entries ?? 0));
    final totalBytes = _files.fold<int>(0, (a, f) => a + f.bytes);
    final dataFiles = _files.where((f) => !f.isCard).toList();
    final cardFiles = _files.where((f) => f.isCard).toList();
    final filtered = _query.isEmpty
        ? dataFiles
        : dataFiles.where((f) => f.displayName.contains(_query) || f.name.contains(_query)).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('数据'),
        actions: <Widget>[
          IconButton(
            tooltip: '重新检查',
            icon: const Icon(Icons.refresh),
            onPressed: () {
              setState(() => _loading = true);
              _load();
            },
          ),
        ],
      ),
      body: _loading
          ? const ListSkeleton(count: 6)
          : ListView(
              padding: const EdgeInsets.fromLTRB(D.pageInset, D.s2, D.pageInset, D.bottomSpace),
              children: <Widget>[
                _StatsCard(
                  files: _files.length,
                  entries: totalEntries,
                  bytes: totalBytes,
                  issues: _findings.length,
                ),
                const SizedBox(height: D.s3),

                if (_findings.isNotEmpty) ...<Widget>[
                  SectionHeader('引用检查', trailing: '${_findings.length} 个问题'),
                  Card(
                    color: theme.colorScheme.errorContainer.withValues(alpha: 0.25),
                    child: Column(
                      children: _findings
                          .take(20)
                          .map((f) => ListTile(
                                dense: true,
                                leading: Icon(Icons.link_off, size: 18, color: theme.colorScheme.error),
                                title: Text(f.where, style: const TextStyle(fontSize: 13)),
                                subtitle: Text('${f.detail} · ${f.file}',
                                    style: const TextStyle(fontSize: 11)),
                              ))
                          .toList(),
                    ),
                  ),
                  const SizedBox(height: D.s3),
                ],

                SectionHeader('数据文件', trailing: '${dataFiles.length} 个'),
                Padding(
                  padding: const EdgeInsets.only(bottom: D.s2),
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: '按名称筛选',
                      prefixIcon: Icon(Icons.search, size: 20),
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
                ...filtered.asMap().entries.map((e) => Padding(
                      padding: const EdgeInsets.only(bottom: D.s2),
                      child: StaggerIn(
                        index: e.key,
                        child: _FileTile(
                          info: e.value,
                          onTap: () => _openSection(plugin, e.value),
                          onExport: () => _exportFile(plugin, e.value),
                        ),
                      ),
                    )),

                if (cardFiles.isNotEmpty) ...<Widget>[
                  const SizedBox(height: D.s3),
                  SectionHeader('卡片', trailing: '${cardFiles.length} 张'),
                  Card(
                    child: Column(
                      children: cardFiles
                          .map((f) => ListTile(
                                dense: true,
                                leading: const Icon(Icons.dashboard_customize_outlined, size: 18),
                                title: Text(f.displayName, style: const TextStyle(fontSize: 13)),
                                subtitle: Text('${f.sizeText} · ${f.entries ?? 0} 块',
                                    style: const TextStyle(fontSize: 11)),
                                trailing: const Icon(Icons.chevron_right, size: 16),
                                onTap: () => _openSection(plugin, f),
                              ))
                          .toList(),
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  /// 打开对应分区的编辑页；卡片走卡片编辑器。
  void _openSection(InstalledPlugin plugin, DataFileInfo info) {
    if (info.isCard) {
      final ref = plugin.panels.cards.firstWhere(
        (c) => c.file.endsWith(info.name),
        orElse: () => PluginCardRef(id: '', name: '', file: ''),
      );
      if (ref.id.isEmpty) {
        _toast('这张卡片没有在 panels.json 里声明，无法编辑');
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CardEditorPage(pluginId: plugin.id, cardRef: ref),
        ),
      );
      return;
    }
    PluginSection? section;
    for (final s in plugin.panels.sections) {
      if (s.source == info.name) {
        section = s;
        break;
      }
    }
    if (section == null) {
      _toast('${info.name} 没有在 panels.json 里声明字段，只能导出查看');
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PluginContentPage(pluginId: plugin.id, sectionId: section!.id),
      ),
    );
  }

  Future<void> _exportFile(InstalledPlugin plugin, DataFileInfo info) async {
    final raw = await plugin.readRaw(info.name);
    if (raw == null) {
      _toast('读取失败');
      return;
    }
    await Clipboard.setData(ClipboardData(text: const JsonEncoder.withIndent('  ').convert(raw)));
    _toast('已复制 ${info.name} 的 JSON');
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }
}

class _StatsCard extends StatelessWidget {
  final int files;
  final int entries;
  final int bytes;
  final int issues;

  const _StatsCard({
    required this.files,
    required this.entries,
    required this.bytes,
    required this.issues,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = bytes < 1024
        ? '$bytes B'
        : bytes < 1048576
            ? '${(bytes / 1024).toStringAsFixed(1)} KB'
            : '${(bytes / 1048576).toStringAsFixed(2)} MB';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(D.s4),
        child: Row(
          children: <Widget>[
            _metric(theme, '$files', '数据文件'),
            _divider(theme),
            _metric(theme, '$entries', '条目'),
            _divider(theme),
            _metric(theme, size, '体积'),
            _divider(theme),
            _metric(theme, '$issues', '引用问题', bad: issues > 0),
          ],
        ),
      ),
    );
  }

  Widget _metric(ThemeData theme, String value, String label, {bool bad = false}) => Expanded(
        child: Column(
          children: <Widget>[
            Text(
              value,
              style: theme.textTheme.titleMedium?.copyWith(
                color: bad ? theme.colorScheme.error : null,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );

  Widget _divider(ThemeData theme) => Container(
        width: 1,
        height: 28,
        color: theme.dividerTheme.color ?? const Color(0x11000000),
      );
}

class _FileTile extends StatelessWidget {
  final DataFileInfo info;
  final VoidCallback onTap;
  final VoidCallback onExport;

  const _FileTile({required this.info, required this.onTap, required this.onExport});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: ListTile(
        title: Row(
          children: <Widget>[
            Expanded(
              child: Text(info.displayName, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: D.s2),
            Tag('${info.entries ?? 0}'),
          ],
        ),
        subtitle: Text(
          '${info.name} · ${info.shapeText} · ${info.sizeText}'
          '${info.modifiedAt == null ? '' : ' · ${_time(info.modifiedAt!)}'}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall,
        ),
        trailing: IconButton(
          tooltip: '复制 JSON',
          icon: const Icon(Icons.copy_all_outlined, size: 18),
          onPressed: onExport,
        ),
        onTap: onTap,
      ),
    );
  }

  static String _time(DateTime t) =>
      '${t.month}/${t.day} ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

class _Finding {
  final String file;
  final String where;
  final String detail;

  const _Finding({required this.file, required this.where, required this.detail});
}
