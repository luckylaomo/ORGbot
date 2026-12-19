# 卡片开发

卡片就是玩家在 QQ 里看到的那条消息：一段排版好的文字，下面挂着若干按钮。

在 ORG bot 里，卡片是**数据**，不是代码。作者在 APP 里点几下就能改，
不需要懂 Markdown，也不需要懂 JSON。

## 怎么启用

在插件的 `ui/panels.json` 里加 `cards` 数组：

```json
{
  "version": 1,
  "sections": [ ... ],
  "cards": [
    { "id": "daily", "name": "今日修行清单", "file": "cards/daily.json" }
  ]
}
```

`file` 是相对插件 `data/` 目录的路径。声明之后，插件详情页会出现「卡片」入口。

## 内容块

| type | 显示成 | 生成的 Markdown |
|---|---|---|
| `title` | 大字标题 | `# 标题` |
| `subtitle` | 次一级标题 | `## 副标题` |
| `text` | 普通段落 | 原文 |
| `list` | 带点的多行列表 | `· 条目` |
| `divider` | 一条横线 | `***` |
| `quote` | 左侧竖线的斜体 | `> 内容` |
| `progress` | 名称 + 百分比 + 血条 | `气血 ████░░░░░░ 40%` |
| `hint` | 灰色斜体小字 | `_内容_` |

## 按钮

每个按钮三件事：

- `label`：玩家看到的文字，**最多 10 个字**
- `kind`：`command`（发送指令）或 `event`（触发事件）
- `action`：指令文本或事件名
- `data`：仅 `event` 用，键值对

```json
{ "label": "签到", "kind": "event", "action": "sys.act", "data": { "op": "daily" } }
{ "label": "面板", "kind": "command", "action": "面板" }
```

## 硬限制

来自 QQ 接口，超出会被拒：

| 项 | 上限 |
|---|---|
| 按钮行数 | 5 |
| 每行按钮数 | 5 |
| 按钮文字 | 10 字 |
| 按钮附带数据 | 64 字节 |
| 卡片正文 | 建议 ≤ 4000 字 |

APP 的编辑器会在顶部实时提示超标项，不会让你发出被拒的卡片。

## 完整示例

`data/cards/daily.json`：

```json
{
  "version": 1,
  "blocks": [
    { "type": "title", "text": "今日修行清单" },
    { "type": "subtitle", "text": "@阿灯" },
    { "type": "text", "text": "进度 3/6 · 当前状态：闲暇中" },
    { "type": "progress", "label": "气血", "value": 72, "max": 100 },
    { "type": "list", "items": ["✅ 签到", "▫️ 修炼", "▫️ 副本"] },
    { "type": "divider" },
    { "type": "quote", "text": "玄灯：先看清代价，再决定要不要惊动天命。" }
  ],
  "rows": [
    [
      { "label": "签到", "kind": "event", "action": "sys.act", "data": { "op": "daily" } },
      { "label": "修炼", "kind": "command", "action": "修炼" }
    ],
    [
      { "label": "面板", "kind": "command", "action": "面板" },
      { "label": "任务", "kind": "command", "action": "任务" }
    ]
  ]
}
```

## 运行时渲染

机器人侧把这份 JSON 转成要发送的结构：

```js
import { title, subtitle, list, quote, divider, hint, bar, pctText } from './markdown.js';
import { keyboard, button, commandButton } from './keyboard.js';

export function renderCard(model) {
  const lines = (model.blocks || []).map((b) => {
    switch (b.type) {
      case 'title':    return title(b.text);
      case 'subtitle': return subtitle(b.text);
      case 'text':     return b.text;
      case 'list':     return list(b.items || []);
      case 'divider':  return divider();
      case 'quote':    return quote(b.text);
      case 'hint':     return hint(b.text);
      case 'progress': {
        const p = b.max > 0 ? b.value / b.max : 0;
        return `${b.label} ${bar(p)} ${pctText(p)}`;
      }
      default: return '';
    }
  }).filter(Boolean);

  const rows = (model.rows || []).map((row) =>
    row.map((x) =>
      x.kind === 'command'
        ? commandButton(x.label, x.action)
        : button(x.label, x.action, x.data || {})
    )
  );

  return { markdown: lines.join('\n'), keyboard: keyboard(rows) };
}
```

## 编辑器操作

- 按住左侧手柄上下拖动，调整内容块顺序
- 点任意一块改内容
- 按钮行用上下箭头调行序，点按钮改内容
- 下方预览实时显示玩家看到的样子
- 右上角 `</>` 查看生成的数据结构

## 注意

- 卡片文件建议放在 `data/cards/` 下
- 保存时写入的是完整 JSON，未知字段会保留
- 不要在卡片里放大段代码，QQ 的 markdown 不支持代码块高亮
