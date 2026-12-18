/// 通用实体列表页。
///
/// 装备、功法、技能、道具、掉落表、境界、商店共用这一个页面：
/// 传入"怎么取列表、怎么新建、用什么 spec"，剩下的列表、搜索、新增、
/// 删除都由这里统一处理。
library;

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/registry.dart';
import '../../data/store.dart';
import '../../widgets/common.dart';
import 'entity_editor_page.dart';

/// 列表页。
class EntityListPage<T> extends StatefulWidget {
  final String packId;
  final EntityKind<T> kind;
  final String title;
  final String? emptyHint;

  const EntityListPage({
    super.key,
    required this.packId,
    required this.kind,
    required this.title,
    this.emptyHint,
  });

  @override
  State<EntityListPage<T>> createState() => _EntityListPageState<T>();
}

class _EntityListPageState<T> extends State<EntityListPage<T>> {
  final PackStore _store = PackStore.instance;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final pack = _store.byId(widget.packId);
        if (pack == null) {
          return Scaffold(
            appBar: AppBar(title: Text(widget.title)),
            body: const EmptyState(icon: Icons.help_outline, title: '配置包已删除'),
          );
        }
        final all = widget.kind.listOf(pack);
        final list = _query.isEmpty
            ? all
            : all.where((e) => widget.kind.titleOf(e).contains(_query)).toList();

        return Scaffold(
          appBar: AppBar(title: Text(widget.title)),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _openEditor(null),
            icon: const Icon(Icons.add),
            label: Text(widget.kind.addLabel),
          ),
          body: Column(
            children: <Widget>[
              if (all.length > 4)
                Padding(
                  padding: const EdgeInsets.fromLTRB(D.s4, D.s2, D.s4, D.s2),
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: '搜索${widget.kind.label}',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
              Expanded(
                child: list.isEmpty
                    ? EmptyState(
                        icon: Icons.inbox_outlined,
                        title: all.isEmpty ? '还没有${widget.kind.label}' : '没有匹配项',
                        message:
                            all.isEmpty ? (widget.emptyHint ?? '点右下角新建一个。') : null,
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(D.s4, 0, D.s4, D.bottomBarSpace),
                        itemCount: list.length,
                        separatorBuilder: (_, __) => const SizedBox(height: D.s2),
                        itemBuilder: (_, i) {
                          final item = list[i];
                          return Card(
                            clipBehavior: Clip.antiAlias,
                            child: ListTile(
                              title: Text(
                                widget.kind.titleOf(item),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                widget.kind.subtitleOf(item),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12),
                              ),
                              trailing: const Icon(Icons.chevron_right, size: 18),
                              onTap: () => _openEditor(item),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// item 为 null 时表示新建。
  Future<void> _openEditor(T? item) async {
    final pack = _store.byId(widget.packId);
    if (pack == null) return;
    final isNew = item == null;
    final draft = isNew ? widget.kind.create() : item;

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EntityEditorPage<T>(
          title: isNew ? '新建${widget.kind.label}' : widget.kind.titleOf(draft),
          draft: draft,
          specs: widget.kind.specs(),
          onSave: (d) async {
            final live = _store.byId(widget.packId);
            if (live == null) return;
            final list = widget.kind.listOf(live);
            final id = widget.kind.idOf(d);
            final existing = list.indexWhere((e) => widget.kind.idOf(e) == id);
            if (existing >= 0) {
              list[existing] = d;
            } else {
              list.add(d);
            }
            await _store.save(live);
          },
          onDelete: isNew
              ? null
              : () async {
                  final live = _store.byId(widget.packId);
                  if (live == null) return;
                  final list = widget.kind.listOf(live);
                  list.removeWhere((e) => widget.kind.idOf(e) == widget.kind.idOf(draft));
                  await _store.save(live);
                },
        ),
      ),
    );
    if (mounted) setState(() {});
  }
}
