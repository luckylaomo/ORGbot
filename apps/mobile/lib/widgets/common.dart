import 'package:flutter/material.dart';

import '../core/theme.dart';

/// 可折叠分区卡片：编辑器的主要容器。
class SectionCard extends StatefulWidget {
  final String title;
  final String? subtitle;
  final IconData? icon;
  final bool initiallyExpanded;
  final List<Widget> children;
  final Widget? trailing;

  const SectionCard({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.initiallyExpanded = true,
    this.children = const <Widget>[],
    this.trailing,
  });

  @override
  State<SectionCard> createState() => _SectionCardState();
}

class _SectionCardState extends State<SectionCard> {
  late bool _open = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          InkWell(
            borderRadius: BorderRadius.circular(T.radiusMd),
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: T.s4, vertical: T.s3),
              child: Row(
                children: <Widget>[
                  if (widget.icon != null) ...<Widget>[
                    Icon(widget.icon, size: 18, color: theme.colorScheme.primary),
                    const SizedBox(width: T.s2),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(widget.title, style: theme.textTheme.titleMedium),
                        if (widget.subtitle != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              widget.subtitle!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (widget.trailing != null) widget.trailing!,
                  AnimatedRotation(
                    turns: _open ? 0.5 : 0,
                    duration: T.pressMotion,
                    child: Icon(
                      Icons.keyboard_arrow_down,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: T.sheetMotion,
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _open
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(T.s4, 0, T.s4, T.s4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: widget.children,
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

/// 带标签的输入行。label 在上，输入框在下，错误红字在最后。
class LabeledField extends StatelessWidget {
  final String label;
  final String? hint;
  final Widget child;
  final String? error;
  final String? helper;

  const LabeledField({
    super.key,
    required this.label,
    required this.child,
    this.hint,
    this.error,
    this.helper,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: T.s3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(label, style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              )),
              if (hint != null) ...<Widget>[
                const SizedBox(width: T.s1),
                Flexible(
                  child: Text(
                    hint!,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: T.s2),
          child,
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: T.s1),
              child: Text(
                error!,
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
              ),
            ),
          if (helper != null && error == null)
            Padding(
              padding: const EdgeInsets.only(top: T.s1),
              child: Text(
                helper!,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 区间输入：最小值 / 最大值并排。
class RangeRow extends StatelessWidget {
  final String label;
  final int min;
  final int max;
  final ValueChanged<int> onMin;
  final ValueChanged<int> onMax;

  const RangeRow({
    super.key,
    required this.label,
    required this.min,
    required this.max,
    required this.onMin,
    required this.onMax,
  });

  @override
  Widget build(BuildContext context) {
    return LabeledField(
      label: label,
      child: Row(
        children: <Widget>[
          Expanded(child: _IntField(value: min, onChanged: onMin, hint: '最小')),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: T.s2),
            child: Text('~'),
          ),
          Expanded(child: _IntField(value: max, onChanged: onMax, hint: '最大')),
        ],
      ),
    );
  }
}

class _IntField extends StatefulWidget {
  final int value;
  final ValueChanged<int> onChanged;
  final String? hint;

  const _IntField({required this.value, required this.onChanged, this.hint});

  @override
  State<_IntField> createState() => _IntFieldState();
}

class _IntFieldState extends State<_IntField> {
  late final TextEditingController _c =
      TextEditingController(text: widget.value.toString());

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _c,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(hintText: widget.hint, isDense: true),
      onChanged: (v) {
        final parsed = int.tryParse(v);
        if (parsed != null) widget.onChanged(parsed);
      },
    );
  }
}

/// 空状态：图标 + 一句说明 + 可选按钮。
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(T.s8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(T.radiusLg),
              ),
              child: Icon(icon, size: 28, color: theme.colorScheme.primary),
            ),
            const SizedBox(height: T.s4),
            Text(title, style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
            if (message != null) ...<Widget>[
              const SizedBox(height: T.s2),
              Text(
                message!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ],
            if (action != null) ...<Widget>[
              const SizedBox(height: T.s5),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// 校验结果芯片：通过显示绿色勾，失败显示条数。
class IssueChip extends StatelessWidget {
  final int issueCount;
  final VoidCallback? onTap;

  const IssueChip({super.key, required this.issueCount, this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ok = issueCount == 0;
    final color = ok ? const Color(0xFF3F8F5F) : theme.colorScheme.error;
    return Material(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(T.radiusSm),
      child: InkWell(
        borderRadius: BorderRadius.circular(T.radiusSm),
        onTap: ok ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: T.s3, vertical: T.s1 + 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(ok ? Icons.check_circle_outline : Icons.error_outline, size: 15, color: color),
              const SizedBox(width: T.s1),
              Text(
                ok ? '校验通过' : '$issueCount 个问题',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 带数量增减的整数输入。
class StepperField extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;

  const StepperField({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 999999,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.inputDecorationTheme.fillColor,
        borderRadius: BorderRadius.circular(T.radiusSm),
      ),
      child: Row(
        children: <Widget>[
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.remove, size: 18),
            onPressed: value > min ? () => onChanged(value - 1) : null,
          ),
          Expanded(
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.add, size: 18),
            onPressed: value < max ? () => onChanged(value + 1) : null,
          ),
        ],
      ),
    );
  }
}

/// 底部主操作栏，固定在各编辑器底部。
class BottomActionBar extends StatelessWidget {
  final bool dirty;
  final VoidCallback? onSave;
  final Widget? leading;

  const BottomActionBar({super.key, required this.dirty, this.onSave, this.leading});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        border: Border(top: BorderSide(color: theme.dividerTheme.color ?? const Color(0x11000000))),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(T.s4, T.s2, T.s4, T.s2),
          child: Row(
            children: <Widget>[
              if (leading != null) leading!,
              Expanded(
                child: Text(
                  dirty ? '有未保存的改动' : '已保存',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: dirty ? theme.colorScheme.error : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              FilledButton(
                onPressed: dirty ? onSave : null,
                child: const Text('保存'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
