import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/store.dart';
import '../../widgets/common.dart';

/// 跨配置包的内容库：装备 / 功法 / 技能 / 道具。
class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  final PackStore _store = PackStore.instance;
  int _tab = 0;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('内容库')),
      body: ListenableBuilder(
        listenable: _store,
        builder: (context, _) {
          final packs = _store.packs;
          return Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(T.s4, T.s2, T.s4, T.s2),
                child: Column(
                  children: <Widget>[
                    SegmentedButton<int>(
                      segments: const <ButtonSegment<int>>[
                        ButtonSegment<int>(value: 0, label: Text('装备')),
                        ButtonSegment<int>(value: 1, label: Text('功法')),
                        ButtonSegment<int>(value: 2, label: Text('技能')),
                        ButtonSegment<int>(value: 3, label: Text('道具')),
                      ],
                      selected: <int>{_tab},
                      showSelectedIcon: false,
                      onSelectionChanged: (s) => setState(() => _tab = s.first),
                    ),
                    const SizedBox(height: T.s3),
                    TextField(
                      decoration: const InputDecoration(
                        hintText: '搜索名称或 id',
                        prefixIcon: Icon(Icons.search, size: 20),
                      ),
                      onChanged: (v) => setState(() => _query = v),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _buildList(packs),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildList(List<Pack> packs) {
    final rows = <_LibRow>[];
    for (final pack in packs) {
      if (_tab == 0) {
        rows.addAll(pack.equipments.map((e) => _LibRow(
              title: e.name,
              subtitle: '${e.slotLabel} · ${e.quality} · 强化至 +${e.maxEnhance}',
              badge: e.quality,
              packName: pack.manifest.name,
            )));
      } else if (_tab == 1) {
        rows.addAll(pack.techniques.map((e) => _LibRow(
              title: e.name,
              subtitle: '${e.school} · ${e.quality} · ${e.rankMax} 阶',
              badge: e.quality,
              packName: pack.manifest.name,
            )));
      } else if (_tab == 2) {
        rows.addAll(pack.skills.map((e) => _LibRow(
              title: e.name,
              subtitle: '${e.act} · 灵力 ${e.cost} · 冷却 ${e.cd}',
              badge: e.quality,
              packName: pack.manifest.name,
            )));
      } else {
        rows.addAll(pack.items.map((e) => _LibRow(
              title: e.name,
              subtitle: '${e.categoryLabel} · 堆叠 ${e.stackMax}',
              badge: e.quality,
              packName: pack.manifest.name,
            )));
      }
    }

    final filtered = _query.isEmpty
        ? rows
        : rows.where((r) => r.title.contains(_query) || r.subtitle.contains(_query)).toList();

    if (filtered.isEmpty) {
      return EmptyState(
        icon: Icons.grid_view_outlined,
        title: rows.isEmpty ? '还没有内容' : '没有匹配项',
        message: rows.isEmpty
            ? '先在配置包里导入或创建内容，这里会汇总所有包的定义。'
            : '换个关键词试试。',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(T.s4, 0, T.s4, T.bottomBarSpace),
      itemCount: filtered.length,
      separatorBuilder: (_, __) => const SizedBox(height: T.s2),
      itemBuilder: (_, i) {
        final r = filtered[i];
        return Card(
          child: ListTile(
            title: Text(r.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(
              '${r.subtitle} · ${r.packName}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
            trailing: _badge(r.badge),
          ),
        );
      },
    );
  }

  Widget _badge(String quality) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: T.s2, vertical: 2),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        quality,
        style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.primary),
      ),
    );
  }
}

class _LibRow {
  final String title;
  final String subtitle;
  final String badge;
  final String packName;

  const _LibRow({
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.packName,
  });
}
