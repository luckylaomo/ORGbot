import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/store.dart';
import '../../data/validator.dart';
import '../../widgets/common.dart';
import '../preview/preview_page.dart';

/// 怪物编辑器：属性、技能、AI 意图、掉落、刷新、扩展字段。
class MonsterEditorPage extends StatefulWidget {
  final String packId;
  final int monsterIndex;

  const MonsterEditorPage({super.key, required this.packId, required this.monsterIndex});

  @override
  State<MonsterEditorPage> createState() => _MonsterEditorPageState();
}

class _MonsterEditorPageState extends State<MonsterEditorPage> {
  final PackStore _store = PackStore.instance;
  late Monster _draft;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    final pack = _store.byId(widget.packId);
    _draft = pack!.monsters[widget.monsterIndex].copy();
  }

  void _touch(VoidCallback mutate) {
    setState(() {
      mutate();
      _dirty = true;
    });
  }

  Future<void> _save() async {
    final pack = _store.byId(widget.packId);
    if (pack == null) return;
    pack.monsters[widget.monsterIndex] = _draft.copy();
    await _store.save(pack);
    if (mounted) {
      setState(() => _dirty = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('已保存')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final pack = _store.byId(widget.packId);
    final mine = pack == null
        ? <Issue>[]
        : _store
            .validate(pack)
            .where((i) => i.path.startsWith('/monsters/${widget.monsterIndex}'))
            .toList();

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final ok = await _confirmDiscard();
        if (ok && mounted) Navigator.pop(context);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_draft.name.isEmpty ? '未命名怪物' : _draft.name, overflow: TextOverflow.ellipsis),
          actions: <Widget>[
            IconButton(
              tooltip: '预览',
              icon: const Icon(Icons.visibility_outlined),
              onPressed: () {
                final preview = pack?.copy();
                if (preview == null) return;
                if (widget.monsterIndex < preview.monsters.length) {
                  preview.monsters[widget.monsterIndex] = _draft.copy();
                }
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => PreviewPage(pack: preview, focusMonsterIndex: widget.monsterIndex),
                  ),
                );
              },
            ),
          ],
        ),
        bottomNavigationBar: BottomActionBar(dirty: _dirty, onSave: _save),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(D.s4, D.s2, D.s4, D.s4),
          children: <Widget>[
            IssueChip(issueCount: mine.length),
            const SizedBox(height: D.s3),
            _basicSection(),
            const SizedBox(height: D.s3),
            _statsSection(),
            const SizedBox(height: D.s3),
            _skillsSection(),
            const SizedBox(height: D.s3),
            _aiSection(),
            const SizedBox(height: D.s3),
            _dropSection(),
            const SizedBox(height: D.s3),
            _spawnSection(),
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
        content: const Text('离开后本次编辑不会保留，历史版本仍在。'),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('继续编辑')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('放弃')),
        ],
      ),
    );
    return result ?? false;
  }

  Widget _basicSection() => SectionCard(
        title: '基础',
        icon: Icons.badge_outlined,
        children: <Widget>[
          LabeledField(
            label: '名称',
            hint: '玩家看到的',
            child: TextFormField(
              initialValue: _draft.name,
              decoration: const InputDecoration(hintText: '烬河守卫'),
              onChanged: (v) => _touch(() => _draft.name = v),
            ),
          ),
          LabeledField(
            label: 'id',
            hint: '小写字母开头，发布后不要改',
            child: TextFormField(
              initialValue: _draft.id,
              style: const TextStyle(fontFamily: 'monospace'),
              decoration: const InputDecoration(hintText: 'ember_warden'),
              onChanged: (v) => _touch(() => _draft.id = v.trim()),
            ),
          ),
          LabeledField(
            label: '品级',
            child: SegmentedButton<String>(
              segments: Monster.tierLabels.entries
                  .map((e) => ButtonSegment<String>(value: e.key, label: Text(e.value)))
                  .toList(),
              selected: <String>{_draft.tier},
              onSelectionChanged: (s) => _touch(() => _draft.tier = s.first),
              showSelectedIcon: false,
            ),
          ),
          LabeledField(
            label: '描述',
            hint: '可为空',
            child: TextFormField(
              initialValue: _draft.description,
              maxLines: 3,
              decoration: const InputDecoration(hintText: '守在烬河桥头的铁甲残魂。'),
              onChanged: (v) => _touch(() => _draft.description = v),
            ),
          ),
        ],
      );

  Widget _statsSection() => SectionCard(
        title: '属性',
        icon: Icons.speed,
        children: <Widget>[
          _statField('生命', _draft.stats.hp, (v) => _touch(() => _draft.stats.hp = v), min: 1),
          _statField('攻击', _draft.stats.atk, (v) => _touch(() => _draft.stats.atk = v)),
          _statField('防御', _draft.stats.def, (v) => _touch(() => _draft.stats.def = v)),
          _statField('速度', _draft.stats.spd, (v) => _touch(() => _draft.stats.spd = v)),
          const SizedBox(height: D.s2),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _draft.scaling != null,
            title: const Text('按境界缩放'),
            subtitle: const Text('开启后按基准境界与每阶增幅计算实际数值'),
            onChanged: (on) => _touch(() {
              _draft.scaling = on ? Scaling() : null;
            }),
          ),
          if (_draft.scaling != null) ...<Widget>[
            LabeledField(
              label: '基准境界',
              hint: '1-31',
              child: StepperField(
                value: _draft.scaling!.base,
                min: 1,
                max: 31,
                onChanged: (v) => _touch(() => _draft.scaling!.base = v),
              ),
            ),
            LabeledField(
              label: '每阶增幅',
              hint: '0.08 = 每小阶 +8%',
              child: TextFormField(
                initialValue: _draft.scaling!.perStage.toString(),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(hintText: '0.08'),
                onChanged: (v) {
                  final d = double.tryParse(v);
                  if (d != null) _touch(() => _draft.scaling!.perStage = d);
                },
              ),
            ),
          ],
        ],
      );

  Widget _statField(String label, int value, ValueChanged<int> onChanged, {int min = 0}) =>
      LabeledField(
        label: label,
        child: TextFormField(
          initialValue: value.toString(),
          keyboardType: TextInputType.number,
          decoration: InputDecoration(hintText: '$min 以上'),
          onChanged: (v) {
            final n = int.tryParse(v);
            if (n != null && n >= min) onChanged(n);
          },
        ),
      );

  Widget _skillsSection() {
    final pack = _store.byId(widget.packId);
    final available = <({String id, String name})>[
      ...?pack?.skills.map((s) => (id: s.id, name: s.name)),
      ...kBuiltinSkillNames.entries.map((e) => (id: e.key, name: e.value)),
    ];
    return SectionCard(
      title: '技能',
      subtitle: '已挂 ${_draft.skills.length} 个',
      icon: Icons.auto_awesome_outlined,
      children: <Widget>[
        if (_draft.skills.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: D.s2),
            child: Text(
              '还没有技能。怪物会退化为普通攻击。',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          )
        else
          Wrap(
            spacing: D.s2,
            runSpacing: D.s2,
            children: _draft.skills
                .map((id) => InputChip(
                      label: Text(_skillLabel(id, available)),
                      onDeleted: () => _touch(() => _draft.skills.remove(id)),
                    ))
                .toList(),
          ),
        const SizedBox(height: D.s2),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () => _pickSkill(available),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('添加技能'),
          ),
        ),
      ],
    );
  }

  static const Map<String, String> kBuiltinSkillNames = <String, String>{
    'yinqi': '引气诀',
    'diaoxi': '调息',
    'guanmai': '观脉',
    'lieyan': '裂岩诀',
    'xuangui': '玄龟护身',
  };

  String _skillLabel(String id, List<({String id, String name})> available) {
    for (final s in available) {
      if (s.id == id) return s.name;
    }
    return id;
  }

  Future<void> _pickSkill(List<({String id, String name})> available) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 420),
          child: ListView(
            shrinkWrap: true,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.all(D.s4),
                child: Text('选择技能', style: Theme.of(ctx).textTheme.titleMedium),
              ),
              ...available.map((s) => ListTile(
                    leading: const Icon(Icons.auto_awesome_outlined, size: 20),
                    title: Text(s.name),
                    subtitle: Text(s.id, style: const TextStyle(fontSize: 11)),
                    enabled: !_draft.skills.contains(s.id),
                    onTap: () => Navigator.pop(ctx, s.id),
                  )),
            ],
          ),
        ),
      ),
    );
    if (picked != null) _touch(() => _draft.skills.add(picked));
  }

  Widget _aiSection() {
    final ai = _draft.ai;
    return SectionCard(
      title: '行为逻辑',
      subtitle: ai == null ? '未启用，按默认节奏出招' : '${ai.intents.length} 条意图',
      icon: Icons.psychology_outlined,
      children: <Widget>[
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: ai != null,
          title: const Text('启用自定义意图'),
          onChanged: (on) => _touch(() => _draft.ai = on ? AiSpec() : null),
        ),
        if (ai != null) ...<Widget>[
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: ai.telegraph,
            title: const Text('预告敌方意图'),
            subtitle: const Text('关闭后玩家看不到下一步動作'),
            onChanged: (v) => _touch(() => ai.telegraph = v),
          ),
          const SizedBox(height: D.s2),
          ...ai.intents.asMap().entries.map((e) {
            final i = e.key;
            final intent = e.value;
            return Card(
              margin: const EdgeInsets.only(bottom: D.s2),
              color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: D.s3, vertical: D.s1),
                title: Text(intent.label.isEmpty ? intent.id : intent.label),
                subtitle: Text(
                  [
                    '权重 ${intent.weight.toStringAsFixed(1)}',
                    if (intent.when.isNotEmpty) intent.when,
                    if (intent.after.isNotEmpty) '前置 ${intent.after}',
                    if (ai.interruptible.contains(intent.id)) '可打断',
                  ].join(' · '),
                  style: const TextStyle(fontSize: 12),
                ),
                onTap: () => _editIntent(i),
                trailing: IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => _touch(() {
                    final removed = ai.intents.removeAt(i);
                    ai.interruptible.remove(removed.id);
                  }),
                ),
              ),
            );
          }),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: () => _editIntent(-1),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('添加意图'),
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _editIntent(int index) async {
    final ai = _draft.ai;
    if (ai == null) return;
    final isNew = index < 0;
    final draft = isNew
        ? AiIntent(id: 'intent_${ai.intents.length + 1}', label: '新意图')
        : ai.intents[index].copy();
    var interruptible = ai.interruptible.contains(draft.id);

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(isNew ? '添加意图' : '编辑意图'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                LabeledField(
                  label: 'id',
                  child: TextFormField(
                    initialValue: draft.id,
                    style: const TextStyle(fontFamily: 'monospace'),
                    onChanged: (v) => draft.id = v.trim(),
                  ),
                ),
                LabeledField(
                  label: '显示名',
                  child: TextFormField(
                    initialValue: draft.label,
                    onChanged: (v) => draft.label = v,
                  ),
                ),
                LabeledField(
                  label: '权重',
                  hint: '越大越常出现',
                  child: TextFormField(
                    initialValue: draft.weight.toString(),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (v) => draft.weight = double.tryParse(v) ?? draft.weight,
                  ),
                ),
                LabeledField(
                  label: '条件表达式',
                  hint: '如 turn % 3 == 0',
                  child: TextFormField(
                    initialValue: draft.when,
                    style: const TextStyle(fontFamily: 'monospace'),
                    onChanged: (v) => draft.when = v,
                  ),
                ),
                LabeledField(
                  label: '前置意图',
                  hint: '填另一个意图的 id',
                  child: TextFormField(
                    initialValue: draft.after,
                    style: const TextStyle(fontFamily: 'monospace'),
                    onChanged: (v) => draft.after = v.trim(),
                  ),
                ),
                LabeledField(
                  label: '预告文本',
                  hint: '玩家看到的提示',
                  child: TextFormField(
                    initialValue: draft.text,
                    maxLines: 2,
                    onChanged: (v) => draft.text = v,
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: interruptible,
                  title: const Text('可被打断'),
                  onChanged: (v) => setLocal(() => interruptible = v),
                ),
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

    if (saved != true) return;
    _touch(() {
      if (isNew) {
        ai.intents.add(draft);
      } else {
        ai.interruptible.remove(ai.intents[index].id);
        ai.intents[index] = draft;
      }
      if (interruptible && !ai.interruptible.contains(draft.id)) {
        ai.interruptible.add(draft.id);
      }
    });
  }

  Widget _dropSection() {
    final total = _draft.drops.fold<double>(0, (a, d) => a + d.expected);
    return SectionCard(
      title: '掉落',
      subtitle: '期望每次产出 ${total.toStringAsFixed(2)} 件',
      icon: Icons.inventory_2_outlined,
      children: <Widget>[
        ..._draft.drops.asMap().entries.map((e) {
          final i = e.key;
          final d = e.value;
          return Card(
            margin: const EdgeInsets.only(bottom: D.s2),
            color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: D.s3, vertical: D.s1),
              title: Text(d.item),
              subtitle: Text(
                '${d.min}~${d.max} 件 · ${d.chance.toStringAsFixed(0)}%'
                '${d.pity > 0 ? ' · ${d.pity} 次保底' : ''}',
                style: const TextStyle(fontSize: 12),
              ),
              onTap: () => _editDrop(i),
              trailing: IconButton(
                icon: const Icon(Icons.close, size: 18),
                onPressed: () => _touch(() => _draft.drops.removeAt(i)),
              ),
            ),
          );
        }),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () => _editDrop(-1),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('添加掉落'),
          ),
        ),
      ],
    );
  }

  Future<void> _editDrop(int index) async {
    final isNew = index < 0;
    final draft = isNew ? DropEntry() : _draft.drops[index].copy();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isNew ? '添加掉落' : '编辑掉落'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              LabeledField(
                label: '物品 id',
                hint: '如 m_base_引息 / equip_frag',
                child: TextFormField(
                  initialValue: draft.item,
                  style: const TextStyle(fontFamily: 'monospace'),
                  onChanged: (v) => draft.item = v.trim(),
                ),
              ),
              RangeRow(
                label: '数量区间',
                min: draft.min,
                max: draft.max,
                onMin: (v) => draft.min = v,
                onMax: (v) => draft.max = v,
              ),
              LabeledField(
                label: '掉落概率 %',
                child: TextFormField(
                  initialValue: draft.chance.toString(),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (v) => draft.chance = double.tryParse(v) ?? draft.chance,
                ),
              ),
              LabeledField(
                label: '保底次数',
                hint: '0 表示无保底',
                child: TextFormField(
                  initialValue: draft.pity.toString(),
                  keyboardType: TextInputType.number,
                  onChanged: (v) => draft.pity = int.tryParse(v) ?? draft.pity,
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

    if (saved != true) return;
    _touch(() {
      if (isNew) {
        _draft.drops.add(draft);
      } else {
        _draft.drops[index] = draft;
      }
    });
  }

  Widget _spawnSection() {
    final spawn = _draft.spawn;
    return SectionCard(
      title: '刷新规则',
      subtitle: spawn == null ? '未设置' : spawn.scene,
      icon: Icons.place_outlined,
      initiallyExpanded: false,
      children: <Widget>[
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: spawn != null,
          title: const Text('设置刷新规则'),
          onChanged: (on) => _touch(() => _draft.spawn = on ? Spawn() : null),
        ),
        if (spawn != null) ...<Widget>[
          LabeledField(
            label: '出现场景',
            child: TextFormField(
              initialValue: spawn.scene,
              onChanged: (v) => _touch(() => spawn.scene = v),
            ),
          ),
          LabeledField(
            label: '刷新间隔（分钟）',
            child: StepperField(
              value: spawn.intervalMinutes,
              max: 10080,
              onChanged: (v) => _touch(() => spawn.intervalMinutes = v),
            ),
          ),
          LabeledField(
            label: '每日上限',
            hint: '0 表示不限',
            child: StepperField(
              value: spawn.dailyLimit,
              max: 999,
              onChanged: (v) => _touch(() => spawn.dailyLimit = v),
            ),
          ),
        ],
      ],
    );
  }
}
