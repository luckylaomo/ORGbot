/// APP 内置的插件开发文档。
///
/// 插件页与设置页共用这一份，避免两处内容不一致。
library;

import 'package:flutter/material.dart';

import '../../org/theme.dart';

class PluginDocsPage extends StatelessWidget {
  const PluginDocsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('插件开发')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(D.pageInset, D.s2, D.pageInset, D.bottomSpace),
        children: const <Widget>[
          _DocBlock(
            '插件是什么',
            '一个 zip 文件就是一个插件。APP 不含任何插件的硬编码，'
                '界面和卡片都由插件自带的 JSON 描述，改完存回去即可生效。',
          ),
          _DocBlock(
            '目录结构',
            'org.plugin.json   清单\n'
                'ui/panels.json    界面定义（分区 + 卡片声明）\n'
                'data/*.json       内容数据\n'
                'runtime/src/      服务端逻辑（可选）\n'
                'README.md         说明',
          ),
          _DocBlock(
            'org.plugin.json',
            '必须包含 id、name、version。\n'
                'panels 指向界面定义，dataDir 指向数据目录，\n'
                'runtime.entry 指向入口脚本，permissions 声明权限。',
          ),
          _DocBlock(
            'panels.json · 分区',
            'sections 数组，每个分区描述一类内容：\n'
                'id / label / icon / mode / source / fields。\n'
                'mode 为 list（可增删条目）或 singleton（单份配置）。\n'
                'source 是 data/ 下的文件名。',
          ),
          _DocBlock(
            '字段类型',
            'text 单行文本\n'
                'longText 多行文本\n'
                'integer 整数（可设 min/max）\n'
                'decimal 小数\n'
                'toggle 开关\n'
                'choice 单选（options 列表）\n'
                'multiChoice 多选',
          ),
          _DocBlock(
            '字段示例',
            '{\n'
                '  "key": "hpBase",\n'
                '  "label": "基础气血",\n'
                '  "kind": "integer",\n'
                '  "section": "数值",\n'
                '  "min": 1\n'
                '}',
          ),
          _DocHeader('卡片'),
          _DocBlock(
            '卡片是什么',
            '卡片就是玩家在 QQ 里看到的那条消息：一段排版好的文字，'
                '下面挂着若干按钮。在 APP 里点几下就能改，不需要写代码。',
          ),
          _DocBlock(
            '怎么启用',
            '在 ui/panels.json 里加一个 cards 数组：\n\n'
                '{\n'
                '  "cards": [\n'
                '    {\n'
                '      "id": "daily",\n'
                '      "name": "今日修行清单",\n'
                '      "file": "cards/daily.json"\n'
                '    }\n'
                '  ]\n'
                '}\n\n'
                '插件详情页就会出现「卡片」入口，点进去即可可视化编辑。',
          ),
          _DocBlock(
            '内容块类型',
            '标题   显示成大字\n'
                '副标题 次一级的字\n'
                '正文   普通段落\n'
                '列表   每行一条，前面带点\n'
                '分隔线 一条横线\n'
                '引用   左侧竖线的斜体段落\n'
                '进度条 名称 + 百分比 + 血条\n'
                '小字提示 灰色斜体小字',
          ),
          _DocBlock(
            '按钮怎么配',
            '每个按钮只需要三样东西：\n\n'
                '· 文字：玩家看到的名字，最多 10 个字\n'
                '· 类型：发送指令 / 触发事件\n'
                '· 做什么：填指令名或事件名\n\n'
                '选「触发事件」时还可以加附带数据，'
                '每行写一个 key=value，例如 op=daily。',
          ),
          _DocBlock(
            '硬限制（超了会被 QQ 拒绝）',
            '按钮最多 5 行\n'
                '每行最多 5 个按钮\n'
                '按钮文字最多 10 个字\n'
                '附带数据最多 64 字节\n\n'
                '编辑器会在顶部实时提示超标项。',
          ),
          _DocBlock(
            '编辑器怎么用',
            '· 按住左侧手柄上下拖动，调整内容块顺序\n'
                '· 点任意一块改内容\n'
                '· 按钮行的上下箭头调行序，点按钮改内容\n'
                '· 下方预览实时显示玩家看到的样子\n'
                '· 右上角 </> 可查看生成的数据结构',
          ),
          _DocBlock(
            '卡片数据格式',
            '{\n'
                '  "version": 1,\n'
                '  "blocks": [\n'
                '    { "type": "title", "text": "今日修行" },\n'
                '    { "type": "text", "text": "进度 3/6" },\n'
                '    { "type": "list", "items": ["签到", "修炼"] },\n'
                '    { "type": "progress", "label": "气血", "value": 72, "max": 100 }\n'
                '  ],\n'
                '  "rows": [\n'
                '    [\n'
                '      { "label": "签到", "kind": "event", "action": "sys.act", "data": { "op": "daily" } },\n'
                '      { "label": "面板", "kind": "command", "action": "面板" }\n'
                '    ]\n'
                '  ]\n'
                '}',
          ),
          _DocBlock(
            '运行时怎么渲染',
            '机器人侧把这份 JSON 转成要发送的结构。\n'
                '下面的示例用字符串拼接，避免和 Dart 的插值语法混淆：\n\n'
                'import { card } from "./markdown.js";\n'
                'import { keyboard, button, commandButton } from "./keyboard.js";\n\n'
                'function renderCard(model) {\n'
                '  const lines = model.blocks.map(b => {\n'
                '    if (b.type === "title")   return "# " + b.text;\n'
                '    if (b.type === "text")    return b.text;\n'
                '    if (b.type === "divider") return "***";\n'
                '    if (b.type === "quote")   return "> " + b.text;\n'
                '    if (b.type === "hint")    return "_" + b.text + "_";\n'
                '    if (b.type === "list")    return b.items.map(i => "· " + i).join("\\n");\n'
                '    if (b.type === "progress") {\n'
                '      const p = b.max > 0 ? b.value / b.max : 0;\n'
                '      return b.label + " " + Math.round(p * 100) + "%";\n'
                '    }\n'
                '    return "";\n'
                '  }).filter(Boolean);\n\n'
                '  const rows = model.rows.map(row => row.map(x =>\n'
                '    x.kind === "command"\n'
                '      ? commandButton(x.label, x.action)\n'
                '      : button(x.label, x.action, x.data || {})\n'
                '  ));\n\n'
                '  return { markdown: lines.join("\\n"), keyboard: keyboard(rows) };\n'
                '}',
          ),
          _DocBlock(
            '打包与分发',
            '仓库里 tools/build-plugins.mjs 与 tools/build-templates.mjs\n'
                '可以把插件打成 zip。也可以手工按上面的结构压包。\n'
                '上传到 GitHub Release 或仓库目录，市场即可索引。',
          ),
          _DocBlock(
            '注意事项',
            '· data/ 里的文件原样保留，APP 只读取不裁剪\n'
                '· 未知字段不会被删除，保存时原样写回\n'
                '· id 一旦发布不要修改，否则视为新插件\n'
                '· 卡片文件建议放在 data/cards/ 下，便于统一管理',
          ),
        ],
      ),
    );
  }
}

class _DocHeader extends StatelessWidget {
  final String title;

  const _DocHeader(this.title);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: D.s4, bottom: D.s2),
      child: Row(
        children: <Widget>[
          Container(
            width: 3,
            height: 16,
            decoration: BoxDecoration(
              color: theme.colorScheme.primary,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: D.s2),
          Text(title, style: theme.textTheme.titleMedium),
        ],
      ),
    );
  }
}

class _DocBlock extends StatelessWidget {
  final String title;
  final String body;

  const _DocBlock(this.title, this.body);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: D.s3),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(D.s4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: theme.textTheme.titleMedium),
              const SizedBox(height: D.s2),
              SelectableText(
                body,
                style: theme.textTheme.bodySmall?.copyWith(height: 1.65),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
