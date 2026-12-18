import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/store.dart';
import '../../widgets/common.dart';

/// 活动编辑器：时间窗、触发条件、阶段时间轴、奖励、剧情节点。
class ActivityEditorPage extends StatefulWidget {
  final String packId;
  final int activityIndex;

  const ActivityEditorPage({super.key, required this.packId, required this.activityIndex});

  @override
  State<ActivityEditorPage> createState() => _ActivityEditorPageState();
}

class _ActivityEditorPageState extends State<ActivityEditorPage> {
  final PackStore _store = PackStore.instance;
  late Activity _draft;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    final pack = _store.byId(widget.packId);
    _draft = pack!.activities[widget.activityIndex].copy();
  }

  void _touch(VoidCallback fn) => setState(() {
        fn();
        _dirty = true;
      });

  Future<void> _save() async {
    final pack = _store.byId(widget.packId);
    if (pack == null) return;
    pack.activities[widget.activityIndex] = _draft.copy();
    await _store.save(pack);
    if (mounted) {
      setState(() => _dirty = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('已保存')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_draft.name.isEmpty ? '未命名活动' : _draft.name, overflow: TextOverflow.ellipsis)),
      bottomNavigationBar: BottomActionBar(dirty: _dirty, onSave: _save),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(T.s4, T.s2, T.s4, T.s4),
        children: <Widget>[
          _basic(),
          const SizedBox(height: T.s3),
          _window(),
          const SizedBox(height: T.s3),
          _trigger(),
          const SizedBox(height: T.s3),
          _stages(),
          const SizedBox(height: T.s3),
          _rewards(),
        ],
      ),
    );
  }

  Widget _basic() => SectionCard(
        title: '基础',
        icon: Icons.event_outlined,
        children: <Widget>[
          LabeledField(
            label: '活动名',
            child: TextFormField(
              initialValue: _draft.name,
              onChanged: (v) => _touch(() => _draft.name = v),
            ),
          ),
          LabeledField(
            label: 'id',
            child: TextFormField(
              initialValue: _draft.id,
              style: const TextStyle(fontFamily: 'monospace'),
              onChanged: (v) => _touch(() => _draft.id = v.trim()),
            ),
          ),
          LabeledField(
            label: '描述',
            child: TextFormField(
              initialValue: _draft.description,
              maxLines: 3,
              onChanged: (v) => _touch(() => _draft.description = v),
            ),
          ),
        ],
      );

  Widget _window() {
    final w = _draft.window;
    return SectionCard(
      title: '时间',
      subtitle: w == null ? '不设时间窗（手动开启）' : '${w.startAt} → ${w.endAt}',
      icon: Icons.schedule,
      children: <Widget>[
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: w != null,
          title: const Text('设置时间窗'),
          onChanged: (on) => _touch(() => _draft.window = on ? ActivityWindow() : null),
        ),
        if (w != null) ...<Widget>[
          LabeledField(
            label: '开始时间',
            hint: 'ISO 8601，如 2026-12-20T00:00:00+08:00',
            child: TextFormField(
              initialValue: w.startAt,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
              onChanged: (v) => _touch(() => w.startAt = v.trim()),
            ),
          ),
          LabeledField(
            label: '结束时间',
            child: TextFormField(
              initialValue: w.endAt,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
              onChanged: (v) => _touch(() => w.endAt = v.trim()),
            ),
          ),
          LabeledField(
            label: '重复',
            child: SegmentedButton<String>(
              segments: const <ButtonSegment<String>>[
                ButtonSegment<String>(value: 'none', label: Text('一次')),
                ButtonSegment<String>(value: 'daily', label: Text('每日')),
                ButtonSegment<String>(value: 'weekly', label: Text('每周')),
                ButtonSegment<String>(value: 'monthly', label: Text('每月')),
              ],
              selected: <String>{w.repeat},
              showSelectedIcon: false,
              onSelectionChanged: (s) => _touch(() => w.repeat = s.first),
            ),
          ),
        ],
      ],
    );
  }

  Widget _trigger() => SectionCard(
        title: '触发条件',
        subtitle: _draft.trigger.kindLabel,
        icon: Icons.bolt_outlined,
        children: <Widget>[
          LabeledField(
            label: '触发方式',
            child: DropdownButtonFormField<String>(
              initialValue: _draft.trigger.kind,
              items: ActivityTrigger.kindLabels.entries
                  .map((e) => DropdownMenuItem<String>(value: e.key, child: Text(e.value)))
                  .toList(),
              onChanged: (v) => _touch(() => _draft.trigger.kind = v ?? 'manual'),
            ),
          ),
          LabeledField(
            label: '条件参数',
            hint: '如境界数字、副本 id，可留空',
            child: TextFormField(
              initialValue: _draft.trigger.value,
              onChanged: (v) => _touch(() => _draft.trigger.value = v.trim()),
            ),
          ),
          LabeledField(
            label: '条件表达式',
            hint: '附加条件，可留空',
            child: TextFormField(
              initialValue: _draft.trigger.expression,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
              onChanged: (v) => _touch(() => _draft.trigger.expression = v.trim()),
            ),
          ),
        ],
      );

  Widget _stages() => SectionCard(
        title: '阶段流程',
        subtitle: '${_draft.stages.length} 个阶段，按顺序推进',
        icon: Icons.timeline,
        children: <Widget>[
          ..._draft.stages.asMap().entries.map((e) => _stageTile(e.key, e.value)),
          const SizedBox(height: T.s2),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: _addStage,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('添加阶段'),
            ),
          ),
        ],
      );

  Widget _stageTile(int index, ActivityStage stage) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: T.s2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Column(
            children: <Widget>[
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Text('${index + 1}', style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w700,
                )),
              ),
              if (index < _draft.stages.length - 1)
                Container(width: 2, height: 40, color: theme.dividerTheme.color),
            ],
          ),
          const SizedBox(width: T.s3),
          Expanded(
            child: Card(
              color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: T.s3, vertical: T.s1),
                title: Text(stage.title),
                subtitle: Text(
                  [if (stage.goal.isNotEmpty) stage.goal, '${stage.rewards.length} 项奖励'].join(' · '),
                  style: const TextStyle(fontSize: 12),
                ),
                onTap: () => _editStage(index),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    IconButton(
                      icon: const Icon(Icons.arrow_upward, size: 16),
                      onPressed: index == 0 ? null : () => _touch(() {
                        final s = _draft.stages.removeAt(index);
                        _draft.stages.insert(index - 1, s);
                      }),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 16),
                      onPressed: _draft.stages.length <= 1
                          ? null
                          : () => _touch(() => _draft.stages.removeAt(index)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _addStage() async {
    final stage = ActivityStage(
      id: 'stage_${_draft.stages.length + 1}',
      title: '第 ${_draft.stages.length + 1} 阶段',
    );
    _touch(() => _draft.stages.add(stage));
    await _editStage(_draft.stages.length - 1);
  }

  Future<void> _editStage(int index) async {
    final draft = _draft.stages[index].copy();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('阶段 ${index + 1}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              LabeledField(
                label: '标题',
                child: TextFormField(
                  initialValue: draft.title,
                  onChanged: (v) => draft.title = v,
                ),
              ),
              LabeledField(
                label: '阶段 id',
                child: TextFormField(
                  initialValue: draft.id,
                  style: const TextStyle(fontFamily: 'monospace'),
                  onChanged: (v) => draft.id = v.trim(),
                ),
              ),
              LabeledField(
                label: '剧情文本',
                child: TextFormField(
                  initialValue: draft.story,
                  maxLines: 4,
                  onChanged: (v) => draft.story = v,
                ),
              ),
              LabeledField(
                label: '完成条件',
                hint: '给玩家看的描述',
                child: TextFormField(
                  initialValue: draft.goal,
                  onChanged: (v) => draft.goal = v,
                ),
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
    if (saved == true) _touch(() => _draft.stages[index] = draft);
  }

  Widget _rewards() => SectionCard(
        title: '奖励',
        subtitle: '参与奖 ${_draft.rewards.participation.length} · 最终奖 ${_draft.rewards.finalRewards.length}',
        icon: Icons.redeem_outlined,
        initiallyExpanded: false,
        children: <Widget>[
          _rewardList('参与奖', _draft.rewards.participation),
          const SizedBox(height: T.s2),
          _rewardList('最终奖', _draft.rewards.finalRewards),
        ],
      );

  Widget _rewardList(String label, List<RewardEntry> list) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        )),
        const SizedBox(height: T.s1),
        if (list.isEmpty)
          Text('（空）', style: theme.textTheme.bodySmall)
        else
          ...list.asMap().entries.map((e) => Row(
                children: <Widget>[
                  Expanded(
                    child: Text('${e.value.item} ×${e.value.amount}',
                        style: theme.textTheme.bodySmall),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 16),
                    onPressed: () => _touch(() => list.removeAt(e.key)),
                  ),
                ],
              )),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => _addReward(list),
            icon: const Icon(Icons.add, size: 16),
            label: const Text('添加奖励'),
          ),
        ),
      ],
    );
  }

  Future<void> _addReward(List<RewardEntry> list) async {
    final entry = RewardEntry();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('添加奖励'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            LabeledField(
              label: '物品 id',
              child: TextFormField(
                autofocus: true,
                style: const TextStyle(fontFamily: 'monospace'),
                onChanged: (v) => entry.item = v.trim(),
              ),
            ),
            LabeledField(
              label: '数量',
              child: TextFormField(
                initialValue: '1',
                keyboardType: TextInputType.number,
                onChanged: (v) => entry.amount = int.tryParse(v) ?? 1,
              ),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('确定')),
        ],
      ),
    );
    if (saved == true && entry.item.isNotEmpty) _touch(() => list.add(entry));
  }
}
