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
            '数据文件约定',
            '所有内容放在 data/ 下，一个文件一类内容，文件名固定可预测：\n'
                '文件名随意，只要能对应上 panels.json 里声明的 source。\n'
                '常见分法：一类内容一个文件，便于分工与版本管理。\n\n'
                '顶层结构二选一：\n'
                '  列表  [ {...}, {...} ]   每个元素是一条内容，必须有唯一 id\n'
                '  对象  { "key": {...} }   适合分组配置，键名即分组名\n\n'
                '不要用嵌套过深的数组套数组——面板只能编辑一层列表，'
                '深嵌套在 APP 里改不动。',
          ),
          _DocBlock(
            '字段类型表',
            'panels.json 的 fields[].kind 只能是这几种：\n\n'
                'text       单行文本（id 建议加 monospace: true）\n'
                'longText   多行文本（描述、剧情）\n'
                'integer    整数（配 min / max）\n'
                'decimal    小数（掉率、系数）\n'
                'toggle     开关（布尔）\n'
                'choice     单选下拉，配 options: ["凡品","黄品"]\n'
                'multiChoice 多选芯片，值存成字符串数组\n\n'
                'options 里的值必须和运行时代码里判断的值完全一致，'
                '否则玩家选了也不生效。',
          ),
          _DocBlock(
            '引用与 id 规则',
            'id 必须满足：小写字母开头，只含小写字母 / 数字 / 下划线 / 中文，2-48 字符。\n\n'
                '为什么允许中文：境界材料按境界名生成（m_base_引息），'
                '强行改拼音会让老存档的 id 对不上。\n\n'
                '跨文件引用要写完整 id，不要写显示名：\n'
                '  掉落里的 item  →  items.json 里的 id\n'
                '  怪物的 skills  →  skills.json 里的 id\n\n'
                '内置物品（huichun、equip_frag、m_base_* 等）可以直接引用，'
                '不必在插件里重复定义。数据总览页的「引用检查」会列出断掉的引用。',
          ),
          _DocBlock(
            '扩展字段 x-ext',
            '插件想加 schema 以外的字段，一律放进 x-ext，不要塞进顶层：\n\n'
                '{\n'
                '  "id": "ember_warden",\n'
                '  "name": "烬河守卫",\n'
                '  "x-ext": { "community_note": "社区加的自定义字段" }\n'
                '}\n\n'
                '这样校验器不会报错，APP 也不认识但会原样保留，'
                '你的运行时脚本可以随便读。',
          ),
          _DocBlock(
            '版本迁移',
            '数据结构变了怎么办：\n\n'
                '1. 提升 org.plugin.json 的 version（语义化版本，如 1.2.0 → 2.0.0）\n'
                '2. 在插件里带一个 migrate.js，导出 migrate(data) 函数\n'
                '3. 读取时先判断数据版本，再决定要不要跑迁移\n\n'
                '不要直接改老数据的字段名——已安装的玩家不会重新安装。\n'
                '迁移函数要幂等：跑两次结果一样。',
          ),
          _DocBlock(
            '新增一个可编辑分区',
            '四步：\n\n'
                '1. 放数据文件：data/quests.json\n'
                '2. panels.json 的 sections 里加一项：\n'
                '   { "id":"quests", "label":"任务", "icon":"assignment_outlined",\n'
                '     "mode":"list", "source":"quests.json",\n'
                '     "titleField":"name", "subtitleFields":["type","level"],\n'
                '     "fields":[ ... ] }\n'
                '3. fields 里按字段类型表填每一项\n'
                '4. 重新打包：node tools/build-plugins.mjs\n\n'
                'APP 会自动生成列表页和编辑表单，不需要写任何界面代码。',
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
            '卡片就是用户看到的那条消息：一段排版好的文字，'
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
                '· 文字：用户看到的名字，最多 10 个字\n'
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
                '· 下方预览实时显示实际渲染的样子\n'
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
          _DocHeader('运行时与数据'),
          _DocBlock(
            '运行时声明',
            '插件自带运行代码，APP 不预设任何具体业务。在清单里声明：\n\n'
                '"runtime": {\n'
                '  "entry": "runtime/src/main.js",\n'
                '  "node": ">=22.5.0",\n'
                '  "db": "app.db"\n'
                '}\n\n'
                'entry  程序入口（相对插件根目录）\n'
                'db     数据库文件名，留空则用 data.db\n\n'
                'APP 会把 runtime/ 整份复制到机器人的运行目录，'
                '用内置的 Node 运行时启动它，并把 AppID / 密钥通过 .env 注入。',
          ),
          _DocBlock(
            '机器人目录结构',
            'APP 为每个机器人实例准备独立的运行目录：\n\n'
                'bots/<机器人>/.ready      安装标记（插件 id + 版本）\n'
                'bots/<机器人>/runtime/src  程序（可覆盖）\n'
                'bots/<机器人>/runtime/data 数据（.db 永不覆盖）\n'
                'bots/<机器人>/runtime/.env 凭证（每次启动重写）\n\n'
                '运行时的工作目录就是 runtime/，所以程序里用相对路径'
                './data/xxx 就能读到自己的数据文件，用 ./.env 读凭证。',
          ),
          _DocBlock(
            '数据保护规则',
            '这是最重要的一条，关系到用户数据安全：\n\n'
                '· 插件包里的 *.db  只在目标不存在时复制进去，已有数据绝不覆盖\n'
                '· 插件包里的其他 data 文件  只补缺失的，用户改过的不动\n'
                '· 程序文件（runtime/src 等）  插件版本变化时整体替换\n\n'
                '所以升级插件不会丢数据，玩家可以一直玩下去。',
          ),
          _DocBlock(
            '关联插件时自动就绪',
            '把插件关联到机器人时，APP 会自动完成：\n\n'
                '1. 复制运行时代码\n'
                '2. 复制数据文件（不含 .db）\n'
                '3. 插件带 .db 就放进去，不带则留空\n\n'
                '玩家不需要手动点"恢复"，也不需要先启动一次。',
          ),
          _DocBlock(
            '导出与备份目录',
            '· 导出数据  → Download/DSH-Go/导出/<机器人>-导出-<时间>.zip\n'
                '· 覆盖前备份 → <应用根目录>/org_bot/backup/\n'
                '· 插件自身备份 → <插件目录>/backup/\n\n'
                '导出的 zip 内含主库与 -wal / -shm，直接解压就能拿去别处用。',
          ),
          _DocHeader('管理后台'),
          _DocBlock(
            '后台声明',
            '插件可以自带一个管理后台。在清单里声明：\n\n'
                '"admin": {\n'
                '  "port": 8888,\n'
                '  "path": "/",\n'
                '  "label": "管理后台",\n'
                '  "desc": "一句话说明",\n'
                '  "collections": ["items", "orders"],\n'
                '  "actions": ["grant-all"]\n'
                '}\n\n'
                '声明后，插件页与机器人页会出现「打开后台」入口，'
                '同时列出本机与同一 WiFi 下的地址。没有声明的插件不会出现按钮。',
          ),
          _DocBlock(
            '后台是通用的',
            '后台不预设业务类型。collections 声明你能管哪些数据集合，'
                'actions 声明你提供哪些批量操作。\n\n'
                '游戏可以声明 players / inventory，'
                '别的机器人可以声明 tasks / configs，一套机制通吃。\n\n'
                '界面上显示成"集合"和"动作"，不叫玩家或装备。',
          ),
          _DocBlock(
            '接口一览',
            'GET    /api/admin/meta                元数据（字段定义）\n'
                'GET    /api/admin/collections/:name   读集合（?page=&size=&q=&sort=）\n'
                'GET    /api/admin/collections/:name/:id  读单条\n'
                'PATCH  /api/admin/collections/:name/:id  改单条\n'
                'POST   /api/admin/collections/:name   新增\n'
                'DELETE /api/admin/collections/:name/:id  删除\n'
                'POST   /api/admin/actions/:name       执行自定义动作\n'
                'GET    /api/admin/audit               操作记录',
          ),
          _DocBlock(
            '约定',
            '· 分页与搜索：page 从 1 开始，size 由服务端限制上限\n'
                '· 修改走字段白名单，不在白名单里的键一律忽略\n'
                '· 每次写操作都记一条审计，包含改前改后\n'
                '· 后台默认监听 0.0.0.0，只想本机访问就把 host 设成 127.0.0.1\n'
                '· 鉴权可选：设了令牌就校验 Authorization: Bearer',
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
