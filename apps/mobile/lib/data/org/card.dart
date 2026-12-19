/// 卡片模型：一份 JSON，两个输出。
///
/// 输入是可视化的「面板块 + 按钮行」，输出是机器人真正要发的东西：
///   · markdown 文本
///   · keyboard 按钮结构
///
/// 设计目标是让不会写代码的作者也能改卡片：所有字段都是普通表单，
/// 拖动排序即可，不需要碰 Markdown 语法或 JSON。
///
/// 硬限制（来自 QQ 接口，超了会被拒）：
///   键盘最多 5 行 · 每行最多 5 个按钮 · 按钮文字最多 10 字 · data 最多 64 字节
library;

import 'dart:convert';

/// 块类型。
enum CardBlockType {
  title('标题', '# '),
  subtitle('副标题', '## '),
  text('正文', ''),
  list('列表', ''),
  divider('分隔线', ''),
  quote('引用', '> '),
  progress('进度条', ''),
  hint('小字提示', '');

  const CardBlockType(this.label, this.prefix);
  final String label;
  final String prefix;

  static CardBlockType fromName(String? name) =>
      CardBlockType.values.firstWhere((e) => e.name == name, orElse: () => CardBlockType.text);
}

/// 一个面板块。
class CardBlock {
  CardBlockType type;
  String text;
  List<String> items; // 仅 list 用
  String label; // 仅 progress 用
  double value; // 仅 progress 用
  double max; // 仅 progress 用

  CardBlock({
    this.type = CardBlockType.text,
    this.text = '',
    List<String>? items,
    this.label = '',
    this.value = 0,
    this.max = 100,
  }) : items = items ?? <String>[];

  factory CardBlock.fromJson(Map<String, dynamic> j) => CardBlock(
        type: CardBlockType.fromName(j['type'] as String?),
        text: (j['text'] as String?) ?? '',
        items: (j['items'] as List?)?.whereType<String>().toList(),
        label: (j['label'] as String?) ?? '',
        value: (j['value'] as num?)?.toDouble() ?? 0,
        max: (j['max'] as num?)?.toDouble() ?? 100,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'type': type.name,
        if (type == CardBlockType.list)
          'items': items
        else if (type == CardBlockType.progress) ...<String, dynamic>{
          'label': label,
          'value': value,
          'max': max,
        } else
          'text': text,
      };

  CardBlock copy() => CardBlock(
        type: type,
        text: text,
        items: List<String>.from(items),
        label: label,
        value: value,
        max: max,
      );

  /// 渲染成 Markdown 片段（与机器人 src/ui/markdown.js 输出一致）。
  String toMarkdown() {
    switch (type) {
      case CardBlockType.title:
        return '# ${text.trim()}';
      case CardBlockType.subtitle:
        return '## ${text.trim()}';
      case CardBlockType.list:
        return items.where((e) => e.trim().isNotEmpty).map((e) => "· $e").join('\n');
      case CardBlockType.divider:
        return '***';
      case CardBlockType.quote:
        return '> ${text.trim().replaceAll('\n', '\n> ')}';
      case CardBlockType.progress:
        final p = max <= 0 ? 0.0 : (value / max).clamp(0.0, 1.0);
        final filled = (p * 10).round();
        final bar = '█' * filled + '░' * (10 - filled);
        return '$label $bar ${(p * 100).round()}%';
      case CardBlockType.hint:
        return '_${text.trim()}_';
      case CardBlockType.text:
        return text.trim();
    }
  }

  /// 列表项快捷编辑：整串按行拆分。
  String get itemsText => items.join('\n');

  set itemsText(String raw) {
    items = raw.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  }
}

/// 按钮点击后的行为。
enum CardActionKind {
  command('发送指令'),
  event('触发事件');

  const CardActionKind(this.label);
  final String label;

  static CardActionKind fromName(String? n) =>
      CardActionKind.values.firstWhere((e) => e.name == n, orElse: () => CardActionKind.command);
}

/// 一个按钮。
class CardButton {
  String label;
  CardActionKind kind;

  /// kind=command 时是发给机器人的指令文本；kind=event 时是事件名。
  String action;

  /// kind=event 时附带的参数。
  Map<String, String> data;

  CardButton({
    this.label = '按钮',
    this.kind = CardActionKind.command,
    this.action = '',
    Map<String, String>? data,
  }) : data = data ?? <String, String>{};

  factory CardButton.fromJson(Map<String, dynamic> j) => CardButton(
        label: (j['label'] as String?) ?? '按钮',
        kind: CardActionKind.fromName(j['kind'] as String?),
        action: (j['action'] as String?) ?? '',
        data: (j['data'] as Map?)?.map((k, v) => MapEntry(k.toString(), v.toString())) ??
            <String, String>{},
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'label': label,
        'kind': kind.name,
        'action': action,
        if (data.isNotEmpty) 'data': data,
      };

  CardButton copy() =>
      CardButton(label: label, kind: kind, action: action, data: Map<String, String>.from(data));

  /// QQ 的 data 字段是字符串，这里做序列化并检查长度。
  String get encodedData => data.isEmpty ? '' : jsonEncode(data);
}

/// 整张卡片。
class CardModel {
  int version;
  List<CardBlock> blocks;
  List<List<CardButton>> rows;

  CardModel({
    this.version = 1,
    List<CardBlock>? blocks,
    List<List<CardButton>>? rows,
  })  : blocks = blocks ?? <CardBlock>[],
        rows = rows ?? <List<CardButton>>[];

  factory CardModel.fromJson(Map<String, dynamic> j) => CardModel(
        version: (j['version'] as num?)?.toInt() ?? 1,
        blocks: (j['blocks'] as List?)
                ?.whereType<Map>()
                .map((e) => CardBlock.fromJson(e.cast<String, dynamic>()))
                .toList() ??
            <CardBlock>[],
        rows: (j['rows'] as List?)
                ?.whereType<List>()
                .map((r) => r
                    .whereType<Map>()
                    .map((b) => CardButton.fromJson(b.cast<String, dynamic>()))
                    .toList())
                .toList() ??
            <List<CardButton>>[],
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'version': version,
        'blocks': blocks.map((e) => e.toJson()).toList(),
        'rows': rows.map((r) => r.map((b) => b.toJson()).toList()).toList(),
      };

  CardModel copy() => CardModel(
        version: version,
        blocks: blocks.map((e) => e.copy()).toList(),
        rows: rows.map((r) => r.map((b) => b.copy()).toList()).toList(),
      );

  /// 生成要发送的 markdown。
  String toMarkdown() =>
      blocks.map((b) => b.toMarkdown()).where((s) => s.isNotEmpty).join('\n');

  /// 生成 QQ 的 keyboard 结构。
  Map<String, dynamic> toKeyboard() => <String, dynamic>{
        'content': <String, dynamic>{
          'rows': rows
              .where((r) => r.isNotEmpty)
              .map((r) => <String, dynamic>{
                    'buttons': r
                        .map((b) => <String, dynamic>{
                              'id': 'b_${b.label.hashCode.abs()}',
                              'render_data': <String, dynamic>{
                                'label': b.label,
                                'visited_label': b.label,
                                'style': b.kind == CardActionKind.command ? 1 : 0,
                              },
                              'action': <String, dynamic>{
                                'type': b.kind == CardActionKind.command ? 2 : 1,
                                'permission': <String, dynamic>{'type': 2},
                                'data': b.kind == CardActionKind.command
                                    ? b.action
                                    : b.encodedData,
                                'enter': b.kind == CardActionKind.command,
                              },
                            })
                        .toList(),
                  })
              .toList(),
        },
      };

  /// 校验：返回问题列表，空表示可以发布。
  List<String> validate() {
    final issues = <String>[];

    if (blocks.isEmpty) issues.add('至少要有一个面板块');
    for (var i = 0; i < blocks.length; i++) {
      final b = blocks[i];
      if (b.type == CardBlockType.list && b.items.isEmpty) {
        issues.add('第 ${i + 1} 个块是列表，但没有任何条目');
      }
      if (b.type != CardBlockType.list &&
          b.type != CardBlockType.progress &&
          b.text.trim().isEmpty) {
        issues.add('第 ${i + 1} 个块（${b.type.label}）内容为空');
      }
    }

    // QQ 硬限制
    final usedRows = rows.where((r) => r.isNotEmpty).length;
    if (usedRows > 5) issues.add('按钮最多 5 行，当前 $usedRows 行');

    for (var i = 0; i < rows.length; i++) {
      final row = rows[i];
      if (row.isEmpty) continue;
      if (row.length > 5) issues.add('第 ${i + 1} 行有 ${row.length} 个按钮，最多 5 个');
      for (final b in row) {
        if (b.label.charCount > 10) {
          issues.add('按钮「${b.label}」文字 ${b.label.charCount} 字，最多 10 字');
        }
        if (b.action.trim().isEmpty) {
          issues.add('按钮「${b.label}」没有指定要做什么');
        }
        if (b.encodedData.length > 64) {
          issues.add('按钮「${b.label}」的数据 ${b.encodedData.length} 字节，最多 64 字节');
        }
      }
    }

    final md = toMarkdown();
    if (md.length > 4000) issues.add('卡片正文 ${md.length} 字，建议控制在 4000 字以内');

    return issues;
  }
}

extension CardTextLength on String {
  /// 用字符数而不是字节数计算长度（中文按 1 个字算）。
  int get charCount => runes.length;
}

/// 空白起点：一块标题 + 一段正文 + 一行按钮。
CardModel blankCard() => CardModel(
      blocks: <CardBlock>[
        CardBlock(type: CardBlockType.title, text: '标题'),
        CardBlock(type: CardBlockType.text, text: '正文内容'),
      ],
      rows: <List<CardButton>>[
        <CardButton>[CardButton(label: '按钮', action: '面板')],
      ],
    );
