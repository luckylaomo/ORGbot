/// 卡片可视化编辑器。
///
/// 面向不会写代码的作者：
///   · 左右拖动排序面板块
///   · 点任一块改内容
///   · 按钮行可拖、行内按钮可调序
///   · 下方实时预览「玩家会看到什么」
///   · 超出 QQ 限制时顶部直接标红
library;

import 'dart:convert';

import 'package:flutter/material.dart';

import '../../org/theme.dart';
import '../../org/ui.dart';
import '../../data/org/card.dart';
import '../../data/org/plugin.dart';
import '../../data/org/plugin_store.dart';

class CardEditorPage extends StatefulWidget {
  final String pluginId;
  final PluginCardRef cardRef;

  const CardEditorPage({super.key, required this.pluginId, required this.cardRef});

  @override
  State<CardEditorPage> createState() => _CardEditorPageState();
}

class _CardEditorPageState extends State<CardEditorPage> {
  final PluginStore _store = PluginStore.instance;
  CardModel _model = CardModel();
  bool _loading = true;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final plugin = _store.byId(widget.pluginId);
    if (plugin == null) {
      setState(() => _loading = false);
      return;
    }
    final raw = await plugin.readSection(widget.cardRef.file.replaceFirst('data/', ''));
    CardModel model;
    if (raw is Map) {
      model = CardModel.fromJson(raw.cast<String, dynamic>());
    } else {
      model = blankCard();
    }
    if (!mounted) return;
    setState(() {
      _model = model;
      _loading = false;
    });
  }

  Future<void> _save() async {
    final plugin = _store.byId(widget.pluginId);
    if (plugin == null) return;
    // 卡片文件存放在 data/ 下，沿用插件的数据读写接口。
    final name = widget.cardRef.file.replaceFirst('data/', '');
    await plugin.writeSection(name, _model.toJson());
    if (!mounted) return;
    setState(() => _dirty = false);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('卡片已保存')));
  }

  void _touch(VoidCallback fn) => setState(() {
        fn();
        _dirty = true;
      });

  @override
  Widget build(BuildContext context) {
    final issues = _model.validate();
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.cardRef.name, overflow: TextOverflow.ellipsis),
        actions: <Widget>[
          IconButton(
            tooltip: '查看生成的 JSON',
            icon: const Icon(Icons.code),
            onPressed: _showJson,
          ),
        ],
      ),
      bottomNavigationBar: BottomBar(dirty: _dirty, onSave: _save),
      body: _loading
          ? const ListSkeleton(count: 4, height: 72)
          : ListView(
              padding: const EdgeInsets.fromLTRB(D.pageInset, D.s2, D.pageInset, D.s4),
              children: <Widget>[
                if (issues.isNotEmpty) _IssueBanner(issues: issues),
                const SizedBox(height: D.s2),
                _Preview(model: _model),
                const SizedBox(height: D.s4),
                _sectionTitle('内容块', '拖动左侧手柄排序'),
                _blockList(),
                const SizedBox(height: D.s2),
                _blockPalette(),
                const SizedBox(height: D.s5),
                _sectionTitle('按钮', '拖动左侧手柄排序 · 最多 5 行 · 每行最多 5 个'),
                _rowList(),
                const SizedBox(height: D.s2),
                OutlinedButton.icon(
                  onPressed: _addRow,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('添加按钮行'),
                ),
              ],
            ),
    );
  }

  Widget _sectionTitle(String title, String hint) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: D.s2),
      child: Row(
        children: <Widget>[
          Text(title, style: theme.textTheme.titleMedium),
          const SizedBox(width: D.s2),
          Expanded(
            child: Text(
              hint,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  /// 积木调色板：把可用的内容块直接摊在页面上，点一下就加一块。
  ///
  /// 之前是点"添加内容块"再弹窗选类型，多一次点击、还看不见有什么可选。
  /// 摊开之后玩家一眼就知道这张卡能拼哪些东西。
  Widget _blockPalette() {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          '点一下加一块',
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: D.s1),
        Wrap(
          spacing: D.s2,
          runSpacing: D.s2,
          children: CardBlockType.values
              .map((t) => ActionChip(
                    avatar: Icon(_blockIcon(t), size: 16),
                    label: Text(t.label),
                    onPressed: () async {
                      _touch(() => _model.blocks.add(CardBlock(type: t)));
                      // 加完立刻打开编辑，省掉"再加一步才能改字"。
                      await _editBlock(_model.blocks.length - 1);
                    },
                  ))
              .toList(),
        ),
      ],
    );
  }

  IconData _blockIcon(CardBlockType t) => switch (t) {
        CardBlockType.title => Icons.title,
        CardBlockType.subtitle => Icons.subtitles_outlined,
        CardBlockType.text => Icons.notes,
        CardBlockType.list => Icons.format_list_bulleted,
        CardBlockType.divider => Icons.horizontal_rule,
        CardBlockType.quote => Icons.format_quote,
        CardBlockType.progress => Icons.linear_scale,
        CardBlockType.hint => Icons.info_outline,
      };

  Widget _blockList() {
    if (_model.blocks.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: D.s3),
        child: Text(
          '还没有内容。点下面按钮加第一块。',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      );
    }
    return ReorderableListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      itemCount: _model.blocks.length,
      onReorder: (from, to) => _touch(() {
        if (to > from) to -= 1;
        final b = _model.blocks.removeAt(from);
        _model.blocks.insert(to, b);
      }),
      itemBuilder: (context, i) {
        final block = _model.blocks[i];
        return Padding(
          key: ValueKey<String>('block_$i${block.hashCode}'),
          padding: const EdgeInsets.only(bottom: D.s2),
          child: Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: D.s2, vertical: 2),
              leading: ReorderableDragStartListener(
                index: i,
                child: const Padding(
                  padding: EdgeInsets.all(D.s2),
                  child: Icon(Icons.drag_indicator, size: 20),
                ),
              ),
              title: Text(block.type.label, style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _blockSummary(block),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
              trailing: IconButton(
                icon: const Icon(Icons.close, size: 18),
                onPressed: () => _touch(() => _model.blocks.removeAt(i)),
              ),
              onTap: () => _editBlock(i),
            ),
          ),
        );
      },
    );
  }

  String _blockSummary(CardBlock b) {
    switch (b.type) {
      case CardBlockType.list:
        return b.items.isEmpty ? '（空列表）' : b.items.join('、');
      case CardBlockType.progress:
        return '${b.label} ${b.value.toStringAsFixed(0)}/${b.max.toStringAsFixed(0)}';
      case CardBlockType.divider:
        return '——';
      default:
        return b.text.isEmpty ? '（空）' : b.text;
    }
  }

  Widget _rowList() {
    if (_model.rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: D.s3),
        child: Text(
          '还没有按钮。玩家将只能读不能点。',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      );
    }
    final theme = Theme.of(context);
    return ReorderableListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      itemCount: _model.rows.length,
      onReorder: (from, to) => _touch(() {
        if (to > from) to -= 1;
        final row = _model.rows.removeAt(from);
        _model.rows.insert(to, row);
      }),
      itemBuilder: (context, r) {
        return Padding(
          key: ValueKey<String>('row_$r'),
          padding: const EdgeInsets.only(bottom: D.s2),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(D.s2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      ReorderableDragStartListener(
                        index: r,
                        child: const Padding(
                          padding: EdgeInsets.all(D.s1),
                          child: Icon(Icons.drag_indicator, size: 18),
                        ),
                      ),
                      Text(
                        '第 ${r + 1} 行',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: '删除整行',
                        icon: const Icon(Icons.delete_outline, size: 16),
                        onPressed: () => _touch(() => _model.rows.removeAt(r)),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: D.s2,
                    runSpacing: D.s2,
                    children: <Widget>[
                      for (var b = 0; b < _model.rows[r].length; b++)
                        InputChip(
                          label: Text(_model.rows[r][b].label),
                          // 事件类按钮给个不同底色，一眼看出"点了会触发逻辑"
                          backgroundColor: _model.rows[r][b].kind == CardActionKind.event
                              ? theme.colorScheme.primary.withValues(alpha: 0.12)
                              : null,
                          onPressed: () => _editButton(r, b),
                          onDeleted: () => _touch(() => _model.rows[r].removeAt(b)),
                          deleteIcon: const Icon(Icons.close, size: 14),
                        ),
                      if (_model.rows[r].length < 5)
                        ActionChip(
                          avatar: const Icon(Icons.add, size: 16),
                          label: const Text('加按钮'),
                          onPressed: () => _editButton(r, null),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ------------------------------------------------------------------ 编辑

  Future<void> _editBlock(int index) async {
    final block = _model.blocks[index];
    final textCtrl = TextEditingController(text: block.text);
    final labelCtrl = TextEditingController(text: block.label);
    final itemsCtrl = TextEditingController(text: block.itemsText);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(block.type.label),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (block.type == CardBlockType.list)
                TextField(
                  controller: itemsCtrl,
                  maxLines: 6,
                  decoration: const InputDecoration(
                    labelText: '列表条目',
                    helperText: '每行一条',
                  ),
                )
              else if (block.type == CardBlockType.progress) ...<Widget>[
                TextField(
                  controller: labelCtrl,
                  decoration: const InputDecoration(labelText: '名称，例如 气血'),
                ),
                const SizedBox(height: D.s2),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: '当前值'),
                        controller: TextEditingController(text: block.value.toStringAsFixed(0)),
                        onChanged: (v) => block.value = double.tryParse(v) ?? block.value,
                      ),
                    ),
                    const SizedBox(width: D.s2),
                    Expanded(
                      child: TextField(
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: '最大值'),
                        controller: TextEditingController(text: block.max.toStringAsFixed(0)),
                        onChanged: (v) => block.max = double.tryParse(v) ?? block.max,
                      ),
                    ),
                  ],
                ),
              ] else if (block.type != CardBlockType.divider)
                TextField(
                  controller: textCtrl,
                  maxLines: block.type == CardBlockType.text || block.type == CardBlockType.quote ? 4 : 2,
                  decoration: const InputDecoration(labelText: '内容'),
                ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('确定')),
        ],
      ),
    );

    if (ok != true) return;
    _touch(() {
      if (block.type == CardBlockType.list) {
        block.itemsText = itemsCtrl.text;
      } else if (block.type == CardBlockType.progress) {
        block.label = labelCtrl.text;
      } else if (block.type != CardBlockType.divider) {
        block.text = textCtrl.text;
      }
    });
  }

  Future<void> _addRow() async {
    if (_model.rows.length >= 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('最多 5 行按钮')),
      );
      return;
    }
    _touch(() => _model.rows.add(<CardButton>[]));
  }

  /// 常用指令建议。点一下就填，不用记也不用手打。
  static const List<String> _commandSuggestions = <String>[
    '面板', '修炼', '突破', '副本', '秘境', '背包', '任务', '签到',
  ];

  Future<void> _editButton(int rowIndex, int? buttonIndex) async {
    final isNew = buttonIndex == null;
    final draft = isNew ? CardButton() : _model.rows[rowIndex][buttonIndex].copy();
    final labelCtrl = TextEditingController(text: draft.label);
    final actionCtrl = TextEditingController(text: draft.action);
    final dataCtrl = TextEditingController(
      text: draft.data.entries.map((e) => '${e.key}=${e.value}').join('\n'),
    );
    var kind = draft.kind;
    // 插件声明的事件；没声明就退回手输。
    final events = PluginStore.instance.byId(widget.pluginId)?.panels.events ?? const <PluginEvent>[];

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(isNew ? '添加按钮' : '编辑按钮'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextField(
                  controller: labelCtrl,
                  decoration: const InputDecoration(
                    labelText: '按钮文字',
                    helperText: '最多 10 个字',
                  ),
                ),
                const SizedBox(height: D.s3),
                SegmentedButton<CardActionKind>(
                  segments: CardActionKind.values
                      .map((k) => ButtonSegment<CardActionKind>(value: k, label: Text(k.label)))
                      .toList(),
                  selected: <CardActionKind>{kind},
                  showSelectedIcon: false,
                  onSelectionChanged: (v) => setLocal(() => kind = v.first),
                ),
                const SizedBox(height: D.s3),
                if (kind == CardActionKind.command) ...<Widget>[
                  TextField(
                    controller: actionCtrl,
                    decoration: const InputDecoration(
                      labelText: '发送什么指令',
                      helperText: '玩家点这个按钮，就等于发这句话给机器人',
                    ),
                  ),
                  const SizedBox(height: D.s2),
                  Wrap(
                    spacing: D.s2,
                    runSpacing: D.s2,
                    children: _commandSuggestions
                        .map((c) => ActionChip(
                              label: Text(c),
                              onPressed: () => setLocal(() {
                                actionCtrl.text = c;
                                if (labelCtrl.text.isEmpty || labelCtrl.text == '按钮') {
                                  labelCtrl.text = c;
                                }
                              }),
                            ))
                        .toList(),
                  ),
                ] else ...<Widget>[
                  // 事件名从插件声明里选，避免手打拼错导致"点了没反应"。
                  if (events.isEmpty)
                    TextField(
                      controller: actionCtrl,
                      decoration: const InputDecoration(
                        labelText: '触发什么事件',
                        helperText: '插件未声明事件列表，只能手输；建议在 panels.json 里加 events',
                      ),
                    )
                  else
                    DropdownButtonFormField<String>(
                      value: events.any((e) => e.name == actionCtrl.text) ? actionCtrl.text : null,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: '触发什么事件',
                        helperText: '从插件声明的事件里选',
                      ),
                      items: events
                          .map((e) => DropdownMenuItem<String>(
                                value: e.name,
                                child: Text(e.displayLabel, overflow: TextOverflow.ellipsis),
                              ))
                          .toList(),
                      onChanged: (v) => setLocal(() {
                        if (v != null) actionCtrl.text = v;
                      }),
                    ),
                ],
                if (kind == CardActionKind.event) ...<Widget>[
                  const SizedBox(height: D.s3),
                  TextField(
                    controller: dataCtrl,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: '附带数据',
                      helperText: '每行 key=value，例如 op=daily',
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('确定')),
          ],
        ),
      ),
    );

    if (ok != true) return;
    final button = CardButton(
      label: labelCtrl.text.trim(),
      kind: kind,
      action: actionCtrl.text.trim(),
      data: <String, String>{
        for (final line in dataCtrl.text.split('\n'))
          if (line.contains('=')) line.split('=').first.trim(): line.split('=').sublist(1).join('=').trim(),
      },
    );

    _touch(() {
      if (isNew) {
        _model.rows[rowIndex].add(button);
      } else {
        _model.rows[rowIndex][buttonIndex] = button;
      }
    });
  }

  void _showJson() {
    final json = const JsonEncoder.withIndent('  ').convert(_model.toJson());
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('卡片 JSON'),
        content: SingleChildScrollView(
          child: SelectableText(
            json,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5, height: 1.5),
          ),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('关闭')),
        ],
      ),
    );
  }
}

/// 顶部超限提示。
class _IssueBanner extends StatelessWidget {
  final List<String> issues;

  const _IssueBanner({required this.issues});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(D.s3),
      decoration: BoxDecoration(
        color: theme.colorScheme.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(D.radiusSm),
        border: Border.all(color: theme.colorScheme.error.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.error_outline, size: 16, color: theme.colorScheme.error),
              const SizedBox(width: D.s1),
              Text(
                '${issues.length} 处需要修正',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.error,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: D.s1),
          for (final i in issues.take(4))
            Text(
              '· $i',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}

/// 实时预览：模拟玩家在 QQ 里看到的卡片。
class _Preview extends StatelessWidget {
  final CardModel model;

  const _Preview({required this.model});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final md = model.toMarkdown();

    return Container(
      padding: const EdgeInsets.all(D.s4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(D.radiusMd),
        border: Border.all(color: theme.dividerTheme.color ?? const Color(0x11000000)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '预览',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: D.s2),
          if (md.isEmpty)
            Text('（空卡片）', style: theme.textTheme.bodySmall)
          else
            ...model.blocks.map((b) => Padding(
                  padding: const EdgeInsets.only(bottom: D.s1 + 2),
                  child: _renderBlock(theme, b),
                )),
          if (model.rows.any((r) => r.isNotEmpty)) ...<Widget>[
            const SizedBox(height: D.s2),
            for (final row in model.rows.where((r) => r.isNotEmpty))
              Padding(
                padding: const EdgeInsets.only(bottom: D.s1 + 2),
                child: Row(
                  children: row
                      .map((b) => Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(right: D.s1 + 2),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: D.s2),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.primary.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(D.radiusSm),
                                ),
                                child: Text(
                                  b.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ))
                      .toList(),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _renderBlock(ThemeData theme, CardBlock b) {
    switch (b.type) {
      case CardBlockType.title:
        return Text(b.text, style: theme.textTheme.titleLarge);
      case CardBlockType.subtitle:
        return Text(b.text, style: theme.textTheme.titleMedium);
      case CardBlockType.divider:
        return Container(height: 1, color: theme.dividerTheme.color);
      case CardBlockType.quote:
        return Container(
          padding: const EdgeInsets.only(left: D.s2),
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(color: theme.colorScheme.primary.withValues(alpha: 0.4), width: 2),
            ),
          ),
          child: Text(
            b.text,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontStyle: FontStyle.italic,
            ),
          ),
        );
      case CardBlockType.list:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: b.items
              .map((e) => Text('· $e', style: theme.textTheme.bodySmall))
              .toList(),
        );
      case CardBlockType.progress:
        final p = b.max <= 0 ? 0.0 : (b.value / b.max).clamp(0.0, 1.0);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              '${b.label} ${(p * 100).round()}%',
              style: theme.textTheme.labelSmall,
            ),
            const SizedBox(height: 3),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(value: p, minHeight: 7),
            ),
          ],
        );
      case CardBlockType.hint:
        return Text(
          b.text,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontStyle: FontStyle.italic,
          ),
        );
      case CardBlockType.text:
        return Text(b.text, style: theme.textTheme.bodyMedium);
    }
  }
}
