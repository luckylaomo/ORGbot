# 数据格式说明

一份配置包就是一个 JSON 文件，结构由 `packages/schema/pack.schema.json` 定义。
本文件说明"为什么这么设计"，规则细节以 schema 为准。

## 顶层结构

```json
{
  "manifest": { ... },
  "monsters": [], "skills": [], "equipments": [],
  "techniques": [], "items": [], "activities": [], "dropTables": []
}
```

- `manifest` 必填，其余数组可省略。APP 导出时会把空数组去掉，保持文件干净。
- 所有数组元素必须有 `id`，且 **id 在整个包内不能跨类别重复**——机器人按 id
  合并多个包，重名会互相覆盖。

## 四条硬规则

1. **id 稳定**：`^[a-z][a-z0-9_]{1,47}$`。发布后不要改 id；改名只改 `name`。
   改 id 等于删掉旧内容再加新内容，玩家已获得的引用会失效。
2. **数值用整数**：属性、数量、概率都是整数（概率允许小数）。战斗计算是
   整数与定点数，浮点累积会漂移。
3. **扩展字段放 `x-ext`**：任何自定义字段都必须放在 `x-ext` 里。校验器对
   未声明的顶层字段直接报错，就是为了防止"写了个字段但机器人读不到"。
4. **引用必须存在**：怪物引用的技能、掉落引用的物品、剧情节点引用的 `next`，
   都必须在同一个包里，或属于内置白名单（见下）。

## 内置白名单

允许直接引用、不必在本包重复定义的 id：

- 物品：`huichun`、`pozhen_ding`、`equip_frag`、`wudao_page` 等，以及
  按境界自动生成的 `m_base_*` / `m_stage_*` / `m_elite_*` / `m_boss_*`。
- 技能：`yinqi`、`diaoxi`、`guanmai`、`lieyan`、`xuangui`。

完整列表在 `packages/validator/cli.mjs` 与 `apps/mobile/lib/data/validator.dart`，
两处必须同步修改。

## 怪物

```json
{
  "id": "ember_warden",
  "name": "烬河守卫",
  "tier": "boss",
  "stats": { "hp": 5200, "atk": 480, "def": 320, "spd": 90 },
  "scaling": { "mode": "realm", "base": 3, "perStage": 0.08 },
  "skills": ["ember_slash"],
  "ai": { "intents": [ ... ] },
  "drops": [ ... ]
}
```

- `tier`：`normal` / `elite` / `boss` / `shura`，决定基础倍率。
- `scaling.mode = "realm"` 时，实际数值 = `stats * (1 + perStage * (境界 - base))`。
  写死数值用 `"fixed"`。

## 行为逻辑（受限 DSL）

`ai.intents[].when` 只接受这套语法，**不是任意表达式，也不是脚本**：

| 可用变量 | 含义 |
|---|---|
| `turn` | 当前回合数（从 1 开始） |
| `hpPct` | 敌方血量百分比（0-100） |
| `phase` | 首领阶段（1 起） |
| `lastIntent` | 上一个意图 id（字符串，用 `==` 比较） |
| `comboPending` | 是否处于连招等待（布尔） |

允许的运算符：`+ - * / %`、`== != < <= > >=`、`and or not`。
不允许函数调用、赋值、属性访问链——这是刻意的：配置包来自社区，
不能变成可执行代码。

`after` 表示"只能在某个意图之后出现"，用来做蓄势 → 强攻的连招链。
`interruptible` 列出可被打断的意图 id。

## 活动

`stages` 是顺序推进的阶段数组，`storyNodes` 是可选的分支对话图。
两者独立：阶段管进度与奖励，剧情节点管叙事分支。

`window` 用 ISO 8601 带时区的时间，例如 `2026-12-20T00:00:00+08:00`。
不带时区会导致不同设备解读不一致，校验器不强制但强烈建议。

## 多包冲突

同一个 id 出现在两个包里时，`manifest.priority` 大的胜出。默认 50。
社区包建议用 `10-49`，官方内容用 `51-100`，避免社区包意外覆盖正式内容。

## 版本与迁移

`manifest.version` 是该包自己的语义化版本；`manifest.schemaVersion` 是它遵循的
数据格式版本。格式升级时，旧包会通过迁移脚本自动转换并保留原文件备份。
