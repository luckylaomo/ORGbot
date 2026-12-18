/// 通用实体编辑页。
///
/// 一个页面服务所有实体：给标题、草稿对象、字段定义、保存回调即可。
/// 怪物和活动有更复杂的交互（时间轴、意图链），仍保留各自专用页面。
library;

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../../data/field_spec.dart';
import '../../widgets/spec_form.dart';

class EntityEditorPage<T> extends StatefulWidget {
  final String title;
  final T draft;
  final List<FieldSpec<T>> specs;
  final Future<void> Function(T draft) onSave;
  final Set<String> initiallyExpanded;

  /// 额外的自定义区块（比如掉落表的可视化概率条）。
  final List<Widget> extraSections;

  /// 删除回调；为 null 时不显示删除按钮。
  final Future<void> Function()? onDelete;

  const EntityEditorPage({
    super.key,
    required this.title,
    required this.draft,
    required this.specs,
    required this.onSave,
    this.initiallyExpanded = const <String>{},
    this.extraSections = const <Widget>[],
    this.onDelete,
  });

  @override
  State<EntityEditorPage<T>> createState() => _EntityEditorPageState<T>();
}

class _EntityEditorPageState<T> extends State<EntityEditorPage<T>> {
  bool _dirty = false;

  Future<void> _save() async {
    await widget.onSave(widget.draft);
    if (!mounted) return;
    setState(() => _dirty = false);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('已保存')));
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await _confirmDiscard();
        if (leave && mounted) Navigator.pop(context);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.title, overflow: TextOverflow.ellipsis),
          actions: <Widget>[
            if (widget.onDelete != null)
              IconButton(
                tooltip: '删除',
                icon: const Icon(Icons.delete_outline),
                onPressed: _confirmDelete,
              ),
          ],
        ),
        bottomNavigationBar: BottomActionBar(dirty: _dirty, onSave: _save),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(D.s4, D.s2, D.s4, D.s4),
          children: <Widget>[
            SpecForm<T>(
              draft: widget.draft,
              specs: widget.specs,
              initiallyExpanded: widget.initiallyExpanded,
              onChanged: () => setState(() => _dirty = true),
            ),
            if (widget.extraSections.isNotEmpty) ...<Widget>[
              const SizedBox(height: D.s3),
              ...widget.extraSections,
            ],
          ],
        ),
      ),
    );
  }

  Future<bool> _confirmDiscard() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('放弃未保存的改动？'),
        content: const Text('离开后本次编辑不会保留。'),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('继续编辑')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('放弃')),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _confirmDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除此项'),
        content: const Text('删除后不可恢复，引用它的内容会校验失败。'),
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
    await widget.onDelete?.call();
    if (mounted) Navigator.pop(context);
  }
}
