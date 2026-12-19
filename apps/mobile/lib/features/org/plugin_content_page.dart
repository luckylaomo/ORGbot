/// 插件内容编辑器：完全由插件自带的 panels.json 驱动。
///
/// 这是「编辑插件内容里面的设定」的落点。APP 不含任何插件的字段硬编码，
/// 所有字段、分组、取值范围都来自插件的 ui/panels.json。
library;

import 'package:flutter/material.dart';

import '../../data/org/plugin.dart';
import '../../data/org/plugin_store.dart';
import '../../org/theme.dart';
import '../../org/ui.dart';

class PluginContentPage extends StatefulWidget {
  final String pluginId;
  final String sectionId;

  const PluginContentPage({
    super.key,
    required this.pluginId,
    required this.sectionId,
  });

  @override
  State<PluginContentPage> createState() => _PluginContentPageState();
}

class _PluginContentPageState extends State<PluginContentPage> {
  final PluginStore _store = PluginStore.instance;
  bool _loading = true;
  PluginSection? _section;
  List<Map<String, dynamic>> _items = <Map<String, dynamic>>[];
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final plugin = _store.byId(widget.pluginId);
    final section = plugin?.panels.byId(widget.sectionId);
    if (plugin == null || section == null) {
      setState(() {
        _loading = false;
        _error = '插件或分区不存在';
      });
      return;
    }
    final raw = await plugin.readSection(section.source);
    final items = <Map<String, dynamic>>[];
    if (raw is List) {
      for (final e in raw) {
        if (e is Map) items.add(e.cast<String, dynamic>());
      }
    } else if (raw is Map) {
      items.add(raw.cast<String, dynamic>());
    }
    if (!mounted) return;
    setState(() {
      _section = section;
      _items = items;
      _loading = false;
    });
  }

  Future<void> _persist() async {
    final plugin = _store.byId(widget.pluginId);
    final section = _section;
    if (plugin == null || section == null) return;
    final payload = section.isList ? _items : (_items.isEmpty ? <String, dynamic>{} : _items.first);
    await plugin.writeSection(section.source, payload);
  }

  @override
  Widget build(BuildContext context) {
    final section = _section;
    return Scaffold(
      appBar: AppBar(title: Text(section?.label ?? '内容')),
      body: _loading
          ? const ListSkeleton(count: 5, height: 72)
          : _error != null
              ? EmptyView(icon: Icons.error_outline, title: _error!)
              : section == null
                  ? const EmptyView(icon: Icons.help_outline, title: '分区不存在')
                  : section.isList
                      ? _listBody(section)
                      : _singletonBody(section),
      floatingActionButton: (section?.isList ?? false)
          ? FloatingActionButton.extended(
              onPressed: () => _editItem(section!, null),
              icon: const Icon(Icons.add),
              label: const Text('新增'),
            )
          : null,
    );
  }

  Widget _listBody(PluginSection section) {
    if (_items.isEmpty) {
      return EmptyView(
        icon: Icons.inbox_outlined,
        title: '还没有${section.label}',
        message: '点右下角新增一条。',
        action: FilledButton.icon(
          onPressed: () => _editItem(section, null),
          icon: const Icon(Icons.add, size: 18),
          label: const Text('新增'),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(D.pageInset, D.s2, D.pageInset, D.bottomSpace),
      itemCount: _items.length,
      separatorBuilder: (_, __) => const SizedBox(height: D.s2),
      itemBuilder: (_, i) {
        final item = _items[i];
        final title = _display(item, section.titleField);
        final subtitle = section.subtitleFields
            .map((f) => _display(item, f))
            .where((s) => s.isNotEmpty)
            .join(' · ');
        return StaggerIn(
          index: i,
          child: Card(
            child: ListTile(
              title: Text(title.isEmpty ? '未命名' : title, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: subtitle.isEmpty
                  ? null
                  : Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12)),
              trailing: const Icon(Icons.chevron_right, size: 18),
              onTap: () => _editItem(section, i),
            ),
          ),
        );
      },
    );
  }

  Widget _singletonBody(PluginSection section) {
    final item = _items.isEmpty ? <String, dynamic>{} : _items.first;
    return ListView(
      padding: const EdgeInsets.fromLTRB(D.pageInset, D.s2, D.pageInset, D.bottomSpace),
      children: <Widget>[
        for (final field in section.fields)
          Padding(
            padding: const EdgeInsets.only(bottom: D.s3),
            child: _FieldEditor(
              field: field,
              value: item[field.key],
              onChanged: (v) {
                item[field.key] = v;
                setState(() {});
                _persist();
              },
            ),
          ),
      ],
    );
  }

  String _display(Map<String, dynamic> item, String field) {
    final v = item[field];
    if (v == null) return '';
    if (v is List) return v.join('、');
    return v.toString();
  }

  Future<void> _editItem(PluginSection section, int? index) async {
    final draft = index == null
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(_items[index]);
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => _ItemEditPage(
          section: section,
          draft: draft,
          isNew: index == null,
        ),
      ),
    );
    if (saved != true) return;
    setState(() {
      if (index == null) {
        _items.add(draft);
      } else {
        _items[index] = draft;
      }
    });
    await _persist();
  }
}

/// 单条目编辑页：按字段定义生成表单。
class _ItemEditPage extends StatefulWidget {
  final PluginSection section;
  final Map<String, dynamic> draft;
  final bool isNew;

  const _ItemEditPage({
    required this.section,
    required this.draft,
    required this.isNew,
  });

  @override
  State<_ItemEditPage> createState() => _ItemEditPageState();
}

class _ItemEditPageState extends State<_ItemEditPage> {
  bool _dirty = false;

  /// 按 section 分组，保持声明顺序。
  Map<String, List<PluginField>> get _grouped {
    final out = <String, List<PluginField>>{};
    for (final f in widget.section.fields) {
      out.putIfAbsent(f.section, () => <PluginField>[]).add(f);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.draft[widget.section.titleField]?.toString() ?? '';
    final grouped = _grouped;

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('放弃改动？'),
            content: const Text('本次编辑不会保存。'),
            actions: <Widget>[
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('继续编辑')),
              TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('放弃')),
            ],
          ),
        );
        if (leave == true && mounted) Navigator.pop(context, false);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.isNew ? '新增${widget.section.label}' : (title.isEmpty ? '编辑' : title),
              overflow: TextOverflow.ellipsis),
        ),
        bottomNavigationBar: BottomBar(
          dirty: _dirty || widget.isNew,
          onSave: () => Navigator.pop(context, true),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(D.pageInset, D.s2, D.pageInset, D.s4),
          children: <Widget>[
            for (final entry in grouped.entries) ...<Widget>[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(D.s4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(entry.key, style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: D.s3),
                      for (final field in entry.value)
                        Padding(
                          padding: const EdgeInsets.only(bottom: D.s3),
                          child: _FieldEditor(
                            field: field,
                            value: widget.draft[field.key],
                            onChanged: (v) {
                              widget.draft[field.key] = v;
                              setState(() => _dirty = true);
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: D.s3),
            ],
          ],
        ),
      ),
    );
  }
}

/// 单个字段的输入控件。按 kind 分发。
class _FieldEditor extends StatelessWidget {
  final PluginField field;
  final Object? value;
  final ValueChanged<Object?> onChanged;

  const _FieldEditor({
    required this.field,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              field.label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (field.hint != null) ...<Widget>[
              const SizedBox(width: D.s1),
              Flexible(
                child: Text(
                  field.hint!,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: D.s2),
        _control(context),
      ],
    );
  }

  Widget _control(BuildContext context) {
    switch (field.kind) {
      case PluginFieldKind.toggle:
        return SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: value == true,
          onChanged: onChanged,
        );

      case PluginFieldKind.choice:
        final current = value?.toString();
        final valid = field.options.contains(current) ? current : null;
        return DropdownButtonFormField<String>(
          value: valid,
          isExpanded: true,
          items: field.options
              .map((o) => DropdownMenuItem<String>(value: o, child: Text(o)))
              .toList(),
          onChanged: onChanged,
        );

      case PluginFieldKind.multiChoice:
        // 实例字段不会因为 is 判断被提升，必须先取局部变量。
        final raw = value;
        final selected = raw is List ? raw.whereType<String>().toSet() : <String>{};
        return Wrap(
          spacing: D.s2,
          runSpacing: D.s2,
          children: field.options.map((o) {
            final on = selected.contains(o);
            return FilterChip(
              label: Text(o),
              selected: on,
              onSelected: (v) {
                final next = <String>[...selected];
                if (v) {
                  if (!next.contains(o)) next.add(o);
                } else {
                  next.remove(o);
                }
                onChanged(next);
              },
            );
          }).toList(),
        );

      case PluginFieldKind.integer:
        return _TextInput(
          initial: value?.toString() ?? '',
          monospace: field.monospace,
          keyboardType: TextInputType.number,
          hint: field.min != null && field.max != null ? '${field.min} ~ ${field.max}' : null,
          onChanged: (t) {
            if (t.trim().isEmpty) {
              onChanged(null);
              return;
            }
            final n = int.tryParse(t);
            if (n == null) return;
            var v = n;
            if (field.min != null && v < field.min!) v = field.min!;
            if (field.max != null && v > field.max!) v = field.max!;
            onChanged(v);
          },
        );

      case PluginFieldKind.decimal:
        return _TextInput(
          initial: value?.toString() ?? '',
          monospace: field.monospace,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (t) {
            if (t.trim().isEmpty) {
              onChanged(null);
              return;
            }
            final d = double.tryParse(t);
            if (d != null) onChanged(d);
          },
        );

      case PluginFieldKind.longText:
        return _TextInput(
          initial: value?.toString() ?? '',
          monospace: false,
          maxLines: 4,
          onChanged: (t) => onChanged(t),
        );

      case PluginFieldKind.text:
        return _TextInput(
          initial: value?.toString() ?? '',
          monospace: field.monospace,
          onChanged: (t) => onChanged(t),
        );
    }
  }
}

/// 受控文本输入：保持光标稳定，外部值变化时才同步。
class _TextInput extends StatefulWidget {
  final String initial;
  final bool monospace;
  final int maxLines;
  final TextInputType? keyboardType;
  final String? hint;
  final ValueChanged<String> onChanged;

  const _TextInput({
    required this.initial,
    required this.monospace,
    required this.onChanged,
    this.maxLines = 1,
    this.keyboardType,
    this.hint,
  });

  @override
  State<_TextInput> createState() => _TextInputState();
}

class _TextInputState extends State<_TextInput> {
  late final TextEditingController _c = TextEditingController(text: widget.initial);

  @override
  void didUpdateWidget(covariant _TextInput old) {
    super.didUpdateWidget(old);
    if (widget.initial != old.initial && widget.initial != _c.text) {
      _c.text = widget.initial;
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
      maxLines: widget.maxLines,
      keyboardType: widget.keyboardType,
      style: widget.monospace
          ? const TextStyle(fontFamily: 'monospace', fontSize: 13)
          : null,
      decoration: InputDecoration(hintText: widget.hint, isDense: true),
      onChanged: widget.onChanged,
    );
  }
}
