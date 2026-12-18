/// 字段描述与通用表单渲染。
///
/// 设计动机：装备、功法、技能、道具、境界、商店……如果每个实体都手写一个
/// 编辑页，很快会变成 20 个互相抄来抄去的文件，改一处样式要改 20 遍。
///
/// 这里把"字段"抽成数据：每条 [FieldSpec] 用 read/write 闭包绑定到具体模型，
/// 由 [SpecForm] 统一渲染成折叠分区 + 输入控件。新增实体只写一份 spec 列表。
///
/// 为什么用闭包而不是 JSON 序列化：模型是强类型的（int/double/枚举），走
/// Map 中转会丢掉类型、还要写两套转换代码。闭包直接读写强类型字段，编译期
/// 就能发现拼写错误。
library;

import 'package:flutter/material.dart';

import '../core/theme.dart';

/// 字段类型，决定渲染成什么控件。
enum FieldKind {
  text, // 单行文本
  longText, // 多行文本
  integer, // 整数输入
  decimal, // 小数输入
  toggle, // 开关
  choice, // 单选（下拉或分段）
  multiChoice, // 多选（芯片）
}

/// 选项：value 存进模型，label 显示给用户。
typedef FieldOption = ({String value, String label});

/// 一条字段定义。
class FieldSpec<T> {
  final String label;
  final FieldKind kind;
  final Object? Function(T obj) read;
  final void Function(T obj, Object? value) write;

  /// 归属分区名。同一分区的字段会放进同一张折叠卡片。
  final String section;

  final String? hint;
  final String? help;
  final int? min;
  final int? max;
  final List<FieldOption>? options;

  /// 高级字段默认折叠，避免新手被吓到。
  final bool advanced;

  /// 用等宽字体显示（id 这类字段用）。
  final bool monospace;

  /// 仅当返回 true 时显示该字段（用于"开启缩放后才显示基准境界"这类联动）。
  final bool Function(T obj)? visibleWhen;

  const FieldSpec({
    required this.label,
    required this.kind,
    required this.read,
    required this.write,
    required this.section,
    this.hint,
    this.help,
    this.min,
    this.max,
    this.options,
    this.advanced = false,
    this.monospace = false,
    this.visibleWhen,
  });
}

/// 把一个对象的 spec 列表按分区归组。
Map<String, List<FieldSpec<T>>> groupBySection<T>(List<FieldSpec<T>> specs) {
  final out = <String, List<FieldSpec<T>>>{};
  for (final s in specs) {
    out.putIfAbsent(s.section, () => <FieldSpec<T>>[]).add(s);
  }
  return out;
}

/// 通用表单：给一个可变草稿对象 + spec 列表，渲染出全部字段。
class SpecForm<T> extends StatelessWidget {
  final T draft;
  final List<FieldSpec<T>> specs;
  final VoidCallback onChanged;

  /// 折叠分区的初始展开状态。默认第一组展开，其余收起。
  final Set<String> initiallyExpanded;

  const SpecForm({
    super.key,
    required this.draft,
    required this.specs,
    required this.onChanged,
    this.initiallyExpanded = const <String>{},
  });

  @override
  Widget build(BuildContext context) {
    final grouped = groupBySection(specs);
    final sections = grouped.keys.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (var i = 0; i < sections.length; i++) ...<Widget>[
          _SectionCard<T>(
            title: sections[i],
            specs: grouped[sections[i]]!,
            draft: draft,
            onChanged: onChanged,
            initiallyExpanded:
                initiallyExpanded.isEmpty ? i == 0 : initiallyExpanded.contains(sections[i]),
          ),
          if (i < sections.length - 1) const SizedBox(height: T.s3),
        ],
      ],
    );
  }
}

class _SectionCard<T> extends StatefulWidget {
  final String title;
  final List<FieldSpec<T>> specs;
  final T draft;
  final VoidCallback onChanged;
  final bool initiallyExpanded;

  const _SectionCard({
    required this.title,
    required this.specs,
    required this.draft,
    required this.onChanged,
    required this.initiallyExpanded,
  });

  @override
  State<_SectionCard<T>> createState() => _SectionCardState<T>();
}

class _SectionCardState<T> extends State<_SectionCard<T>> {
  late bool _open = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final visible = widget.specs
        .where((s) => s.visibleWhen?.call(widget.draft) ?? true)
        .toList();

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
                  Expanded(
                    child: Text(widget.title, style: theme.textTheme.titleMedium),
                  ),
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
                      children: <Widget>[
                        for (final spec in visible)
                          Padding(
                            padding: const EdgeInsets.only(bottom: T.s3),
                            child: _FieldWidget<T>(
                              spec: spec,
                              draft: widget.draft,
                              onChanged: widget.onChanged,
                            ),
                          ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _FieldWidget<T> extends StatelessWidget {
  final FieldSpec<T> spec;
  final T draft;
  final VoidCallback onChanged;

  const _FieldWidget({required this.spec, required this.draft, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final value = spec.read(draft);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              spec.label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (spec.hint != null) ...<Widget>[
              const SizedBox(width: T.s1),
              Flexible(
                child: Text(
                  spec.hint!,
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
        _control(context, value),
        if (spec.help != null)
          Padding(
            padding: const EdgeInsets.only(top: T.s1),
            child: Text(
              spec.help!,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }

  Widget _control(BuildContext context, Object? value) {
    switch (spec.kind) {
      case FieldKind.toggle:
        return SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: value == true,
          onChanged: (v) {
            spec.write(draft, v);
            onChanged();
          },
        );

      case FieldKind.choice:
        final options = spec.options ?? const <FieldOption>[];
        final current = options.any((o) => o.value == value)
            ? value as String?
            : (options.isEmpty ? null : options.first.value);
        return DropdownButtonFormField<String>(
          value: current,
          isExpanded: true,
          items: options
              .map((o) => DropdownMenuItem<String>(value: o.value, child: Text(o.label)))
              .toList(),
          onChanged: (v) {
            if (v == null) return;
            spec.write(draft, v);
            onChanged();
          },
        );

      case FieldKind.multiChoice:
        final options = spec.options ?? const <FieldOption>[];
        final selected = (value is List ? value.cast<String>() : <String>[]).toSet();
        return Wrap(
          spacing: T.s2,
          runSpacing: T.s2,
          children: options.map((o) {
            final on = selected.contains(o.value);
            return FilterChip(
              label: Text(o.label),
              selected: on,
              onSelected: (v) {
                final next = <String>[...selected];
                if (v) {
                  if (!next.contains(o.value)) next.add(o.value);
                } else {
                  next.remove(o.value);
                }
                spec.write(draft, next);
                onChanged();
              },
            );
          }).toList(),
        );

      case FieldKind.integer:
        return _NumberField(
          value: value?.toString() ?? '',
          decimal: false,
          min: spec.min,
          max: spec.max,
          onChanged: (text) {
            final n = int.tryParse(text);
            if (n == null) return;
            spec.write(draft, n.clamp(spec.min ?? n, spec.max ?? n));
            onChanged();
          },
        );

      case FieldKind.decimal:
        return _NumberField(
          value: value?.toString() ?? '',
          decimal: true,
          min: spec.min,
          max: spec.max,
          onChanged: (text) {
            final d = double.tryParse(text);
            if (d == null) return;
            spec.write(draft, d);
            onChanged();
          },
        );

      case FieldKind.longText:
        return _TextField(
          value: value?.toString() ?? '',
          maxLines: 4,
          onChanged: (t) {
            spec.write(draft, t);
            onChanged();
          },
        );

      case FieldKind.text:
        return _TextField(
          value: value?.toString() ?? '',
          maxLines: 1,
          monospace: spec.monospace,
          onChanged: (t) {
            spec.write(draft, t);
            onChanged();
          },
        );
    }
  }
}

/// 受控数字输入。用 controller 保持光标位置，避免每敲一个字符就重置。
class _NumberField extends StatefulWidget {
  final String value;
  final bool decimal;
  final int? min;
  final int? max;
  final ValueChanged<String> onChanged;

  const _NumberField({
    required this.value,
    required this.decimal,
    this.min,
    this.max,
    required this.onChanged,
  });

  @override
  State<_NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<_NumberField> {
  late final TextEditingController _c = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(covariant _NumberField old) {
    super.didUpdateWidget(old);
    // 外部值变化（比如点了"恢复默认"）时同步，但不要打断用户正在输入的内容。
    if (widget.value != _c.text && double.tryParse(widget.value) != double.tryParse(_c.text)) {
      _c.text = widget.value;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _c,
      keyboardType: TextInputType.numberWithOptions(decimal: widget.decimal),
      decoration: InputDecoration(
        isDense: true,
        hintText: widget.min != null && widget.max != null
            ? '${widget.min} ~ ${widget.max}'
            : null,
      ),
      onChanged: widget.onChanged,
    );
  }
}

class _TextField extends StatefulWidget {
  final String value;
  final int maxLines;
  final bool monospace;
  final ValueChanged<String> onChanged;

  const _TextField({
    required this.value,
    required this.maxLines,
    required this.onChanged,
    this.monospace = false,
  });

  @override
  State<_TextField> createState() => _TextFieldState();
}

class _TextFieldState extends State<_TextField> {
  late final TextEditingController _c = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(covariant _TextField old) {
    super.didUpdateWidget(old);
    if (widget.value != _c.text && widget.value != old.value) _c.text = widget.value;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _c,
      maxLines: widget.maxLines,
      style: widget.monospace
          ? const TextStyle(fontFamily: 'monospace', fontSize: 13)
          : null,
      decoration: const InputDecoration(isDense: true),
      onChanged: widget.onChanged,
    );
  }
}
