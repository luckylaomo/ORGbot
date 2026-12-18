import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/common.dart';

/// 预览：把配置渲染成玩家在 QQ 里会看到的样子。
///
/// 这里刻意不连机器人 —— 它只做"数据长什么样"，用 1:1 的卡片复刻让你在
/// 保存前就能判断数值、文案、意图是否合理。
class PreviewPage extends StatefulWidget {
  final Pack pack;
  final int? focusMonsterIndex;

  const PreviewPage({super.key, required this.pack, this.focusMonsterIndex});

  @override
  State<PreviewPage> createState() => _PreviewPageState();
}

class _PreviewPageState extends State<PreviewPage> {
  int _tab = 0;
  late int _monsterIndex = widget.focusMonsterIndex ?? 0;
  int _turn = 1;
  late int _hp = _maxHp;

  int get _maxHp {
    if (widget.pack.monsters.isEmpty) return 0;
    final m = widget.pack.monsters[_monsterIndex.clamp(0, widget.pack.monsters.length - 1)];
    return m.stats.hp;
  }

  Monster? get _monster => widget.pack.monsters.isEmpty
      ? null
      : widget.pack.monsters[_monsterIndex.clamp(0, widget.pack.monsters.length - 1)];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('预览'),
        actions: <Widget>[
          IconButton(
            tooltip: '复制 JSON',
            icon: const Icon(Icons.copy_all_outlined),
            onPressed: () async {
              final json = const JsonEncoder.withIndent('  ').convert(widget.pack.toJson());
              await Clipboard.setData(ClipboardData(text: json));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('已复制整包 JSON')),
                );
              }
            },
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(T.s4, T.s2, T.s4, T.s2),
            child: SegmentedButton<int>(
              segments: const <ButtonSegment<int>>[
                ButtonSegment<int>(value: 0, label: Text('战斗卡片')),
                ButtonSegment<int>(value: 1, label: Text('JSON')),
              ],
              selected: <int>{_tab},
              showSelectedIcon: false,
              onSelectionChanged: (s) => setState(() => _tab = s.first),
            ),
          ),
          Expanded(
            child: _tab == 0 ? _cardPreview() : _jsonPreview(),
          ),
        ],
      ),
    );
  }

  Widget _cardPreview() {
    final monster = _monster;
    if (monster == null) {
      return const EmptyState(
        icon: Icons.cruelty_free_outlined,
        title: '这个包里没有怪物',
        message: '战斗卡片预览需要至少一个怪物。',
      );
    }
    final theme = Theme.of(context);
    final hpPct = _maxHp == 0 ? 0.0 : (_hp / _maxHp).clamp(0.0, 1.0);
    final intent = monster.ai?.intents.isNotEmpty == true
        ? monster.ai!.intents[(_turn - 1) % monster.ai!.intents.length]
        : null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(T.s4, T.s2, T.s4, T.bottomBarSpace),
      children: <Widget>[
        if (widget.pack.monsters.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: T.s3),
            child: DropdownButtonFormField<int>(
              initialValue: _monsterIndex,
              decoration: const InputDecoration(labelText: '选择怪物'),
              items: widget.pack.monsters.asMap().entries
                  .map((e) => DropdownMenuItem<int>(value: e.key, child: Text(e.value.name)))
                  .toList(),
              onChanged: (v) => setState(() {
                _monsterIndex = v ?? 0;
                _turn = 1;
                _hp = _maxHp;
              }),
            ),
          ),
        _QqCard(
          title: '第 $_turn 回合',
          subtitle: '${monster.name} · ${monster.tierLabel}',
          sections: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: hpPct,
                      minHeight: 8,
                      backgroundColor: theme.colorScheme.surfaceContainerHighest,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        hpPct > 0.5
                            ? const Color(0xFF4C9A6A)
                            : hpPct > 0.2
                                ? const Color(0xFFC79A3E)
                                : theme.colorScheme.error,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: T.s2),
                Text(
                  '$_hp / $_maxHp',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: T.s2),
            Text(
              '气血 ${(_hp / _maxHp * 100).toStringAsFixed(0)}% · 攻击 ${monster.stats.atk} · 防御 ${monster.stats.def}',
              style: theme.textTheme.bodySmall,
            ),
            if (intent != null) ...<Widget>[
              const SizedBox(height: T.s2),
              Row(
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.error.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      '意图',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.error,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: T.s1),
                  Expanded(
                    child: Text(
                      '${intent.label}${intent.text.isNotEmpty ? ' · ${intent.text}' : ''}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: T.s3),
            Text(
              '你的招式',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: T.s1),
            Wrap(
              spacing: T.s2,
              runSpacing: T.s2,
              children: _heartButtons(monster),
            ),
          ],
          quote: '玄灯：先看清代价，再决定要不要惊动天命。',
        ),
        const SizedBox(height: T.s3),
        Row(
          children: <Widget>[
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => setState(() {
                  _turn = 1;
                  _hp = _maxHp;
                }),
                icon: const Icon(Icons.restart_alt, size: 18),
                label: const Text('重置回合'),
              ),
            ),
            const SizedBox(width: T.s2),
            Expanded(
              child: FilledButton.icon(
                onPressed: () => setState(() => _turn += 1),
                icon: const Icon(Icons.play_arrow, size: 18),
                label: const Text('下一回合'),
              ),
            ),
          ],
        ),
        const SizedBox(height: T.s3),
        _cardSection('掉落期望', _dropSummary(monster)),
        const SizedBox(height: T.s2),
        _cardSection('技能', monster.skills.isEmpty ? '（无）' : monster.skills.join('、')),
      ],
    );
  }

  List<Widget> _heartButtons(Monster monster) {
    const fallback = <String>['稳守', '观察', '撤退'];
    final labels = monster.skills.isEmpty ? fallback : monster.skills.take(3).toList();
    return labels
        .map((l) => OutlinedButton(
              onPressed: () => setState(() {
                // 简单模拟：每回合打掉 8%，用于观察血条变化。
                _hp = (_hp - (_maxHp * 0.08).round()).clamp(1, _maxHp);
              }),
              child: Text(l),
            ))
        .toList();
  }

  String _dropSummary(Monster monster) {
    if (monster.drops.isEmpty) return '（无掉落）';
    return monster.drops
        .map((d) => '${d.item} ${d.min}~${d.max} × ${d.chance.toStringAsFixed(0)}%')
        .join('\n');
  }

  Widget _cardSection(String title, String body) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(T.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: T.s2),
            Text(body, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }

  Widget _jsonPreview() {
    final json = const JsonEncoder.withIndent('  ').convert(widget.pack.toJson());
    return SingleChildScrollView(
      padding: const EdgeInsets.all(T.s4),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(T.s3),
        decoration: BoxDecoration(
          color: Theme.of(context).inputDecorationTheme.fillColor,
          borderRadius: BorderRadius.circular(T.radiusSm),
        ),
        child: SelectableText(
          json,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 12, height: 1.45),
        ),
      ),
    );
  }
}

/// 模仿 QQ markdown 卡片：深色气泡 + 标题 + 分区 + 引用。
class _QqCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> sections;
  final String? quote;

  const _QqCard({
    required this.title,
    required this.subtitle,
    required this.sections,
    this.quote,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(T.radiusMd),
        border: Border.all(color: theme.dividerTheme.color ?? const Color(0x11000000)),
      ),
      padding: const EdgeInsets.all(T.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: theme.textTheme.titleMedium),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: T.s3),
          Container(height: 1, color: theme.dividerTheme.color),
          const SizedBox(height: T.s3),
          ...sections,
          if (quote != null) ...<Widget>[
            const SizedBox(height: T.s3),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  width: 2,
                  height: 28,
                  color: theme.colorScheme.primary.withValues(alpha: 0.4),
                ),
                const SizedBox(width: T.s2),
                Expanded(
                  child: Text(
                    quote!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
