#!/usr/bin/env node
/**
 * 生成官方「插件开发模板」。
 *
 * 内容刻意做成虚构的小游戏示例，不涉及任何真实项目——
 * 目的是让作者看清格式，而不是把某个具体机器人当范例。
 *
 * 四个模板各教一件事：
 *   org.tpl.arcade  小游戏合集 —— 一个插件装多个玩法，共享配置与排行
 *   org.tpl.cards   卡片演示   —— 卡片怎么拼，按钮怎么接事件
 *   org.tpl.data    数据可视化 —— 多文件数据、分区声明、引用关系
 *   org.tpl.events  事件模板   —— 定时/条件触发、阶段推进、奖励发放
 *
 * 用法：node tools/build-templates.mjs
 * 输出：plugins/dist/*.zip
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { makeZip } from './lib/zip.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(HERE, '..');
const OUT = path.join(ROOT, 'plugins', 'dist');

// ---------------------------------------------------------------- 卡片构造
const title = (text) => ({ type: 'title', text });
const subtitle = (text) => ({ type: 'subtitle', text });
const text = (t) => ({ type: 'text', text: t });
const list = (items) => ({ type: 'list', items });
const divider = () => ({ type: 'divider' });
const quote = (t) => ({ type: 'quote', text: t });
const hint = (t) => ({ type: 'hint', text: t });
const progress = (label, value, max) => ({ type: 'progress', label, value, max });
const cmd = (label, action) => ({ label, kind: 'command', action });
const evt = (label, action, data = {}) => ({ label, kind: 'event', action, data });
const card = (blocks, rows) => ({ version: 1, blocks, rows });

// ---------------------------------------------------------------- 字段构造
const f = (key, label, kind, extra = {}) => ({ key, label, kind, ...extra });

// ================================================================ 模板定义

const templates = [
  // ------------------------------------------------------------ 小游戏合集
  {
    manifest: {
      orgVersion: 1,
      id: 'org.tpl.arcade',
      name: '小游戏合集',
      version: '2.0.0',
      author: 'ORG 官方',
      description: '一个插件装五个玩法：猜数字、抽奖、成语接龙、每日一言、掷骰子。演示多玩法共存、共享配置与排行榜。',
      tags: ['模板', '合集', '小游戏'],
      license: 'MIT',
      panels: 'ui/panels.json',
      dataDir: 'data',
      permissions: ['config:read', 'config:write', 'message:send'],
      platforms: ['qq'],
    },
    panels: {
      version: 1,
      sections: [
        {
          id: 'games',
          label: '玩法清单',
          icon: 'sports_esports_outlined',
          mode: 'list',
          source: 'games.json',
          titleField: 'name',
          subtitleFields: ['kind', 'command'],
          fields: [
            f('id', '玩法 id', 'text', { section: '基础', monospace: true }),
            f('name', '玩法名', 'text', { section: '基础' }),
            f('command', '触发指令', 'text', { section: '基础', help: '玩家发这句话进入玩法' }),
            f('kind', '玩法类型', 'choice', {
              section: '基础',
              options: ['guess', 'lottery', 'idiom', 'quote', 'dice'],
            }),
            f('enabled', '启用', 'toggle', { section: '基础' }),
            f('dailyLimit', '每日次数', 'integer', { section: '限制', min: 0, max: 999 }),
            f('costStones', '消耗灵石', 'integer', { section: '限制', min: 0, max: 99999 }),
            f('desc', '说明', 'longText', { section: '说明' }),
          ],
        },
        {
          id: 'scores',
          label: '排行榜',
          icon: 'leaderboard_outlined',
          mode: 'list',
          source: 'scores.json',
          titleField: 'name',
          subtitleFields: ['score', 'plays'],
          fields: [
            f('id', 'id', 'text', { section: '基础', monospace: true }),
            f('name', '昵称', 'text', { section: '基础' }),
            f('score', '最高分', 'integer', { section: '数据', min: 0 }),
            f('plays', '游玩次数', 'integer', { section: '数据', min: 0 }),
          ],
        },
      ],
      cards: [
        { id: 'arcade_home', name: '游戏大厅', file: 'data/card_home.json' },
        { id: 'arcade_guess', name: '猜数字', file: 'data/card_guess.json' },
      ],
      events: [
        { name: 'game.play', label: '开始一局', params: ['game'] },
        { name: 'game.answer', label: '提交答案', params: ['game', 'value'] },
        { name: 'game.rank', label: '查看排行' },
      ],
    },
    data: {
      'games.json': [
        { id: 'guess', name: '猜数字', command: '猜数字', kind: 'guess', enabled: true, dailyLimit: 5, costStones: 0, desc: '系统想一个 1-100 的数，你在五次内猜中。' },
        { id: 'lottery', name: '抽奖转盘', command: '抽奖', kind: 'lottery', enabled: true, dailyLimit: 1, costStones: 50, desc: '花灵石转一次，可能抽到碎片或空奖。' },
        { id: 'idiom', name: '成语接龙', command: '成语接龙', kind: 'idiom', enabled: true, dailyLimit: 3, costStones: 0, desc: '接上一个成语的尾字。' },
        { id: 'quote', name: '每日一言', command: '一言', kind: 'quote', enabled: true, dailyLimit: 1, costStones: 0, desc: '每天随机一句文案，纯展示。' },
        { id: 'dice', name: '掷骰子', command: '掷骰子', kind: 'dice', enabled: true, dailyLimit: 10, costStones: 0, desc: '掷出 1-6，比大小用。' },
      ],
      'scores.json': [
        { id: 'rank_guess', name: '猜数字榜', score: 0, plays: 0 },
        { id: 'rank_lottery', name: '抽奖榜', score: 0, plays: 0 },
      ],
      'quotes.json': [
        { text: '今日事今日毕。', author: '俗语' },
        { text: '慢慢来，比较快。', author: '佚名' },
        { text: '灯要灭了，你要不要接着点？', author: '示例' },
      ],
      'card_home.json': card(
        [
          title('游戏大厅'),
          subtitle('五个小玩法，点一下就能玩'),
          list(['猜数字 · 每天 5 次', '抽奖转盘 · 每天 1 次，50 灵石', '成语接龙 · 每天 3 次', '每日一言 · 每天 1 次', '掷骰子 · 每天 10 次']),
          hint('所有玩法共用一套每日次数与灵石消耗配置。'),
          quote('今天想玩哪个？'),
        ],
        [
          [evt('猜数字', 'game.play', { game: 'guess' }), evt('抽奖', 'game.play', { game: 'lottery' })],
          [evt('成语接龙', 'game.play', { game: 'idiom' }), evt('掷骰子', 'game.play', { game: 'dice' })],
          [evt('排行榜', 'game.rank')],
        ],
      ),
      'card_guess.json': card(
        [
          title('猜数字'),
          subtitle('1-100 · 还剩 4 次'),
          text('上一步：**太大了**，往小猜。'),
          progress('剩余次数', 4, 5),
          hint('五次内猜中算赢，猜错会缩小范围。'),
        ],
        [
          [evt('10', 'game.answer', { game: 'guess', value: '10' }), evt('25', 'game.answer', { game: 'guess', value: '25' }), evt('50', 'game.answer', { game: 'guess', value: '50' })],
          [cmd('退出', '游戏大厅')],
        ],
      ),
    },
    readme: `# 小游戏合集

一个插件里装五个玩法，演示三件事：

1. **多玩法共存** —— \`games.json\` 用同一个结构描述五种玩法，靠 \`kind\` 区分。
2. **共享配置** —— 每日次数、灵石消耗统一在 \`games.json\` 里配，不用每个玩法各写一套。
3. **统一入口** —— 卡片「游戏大厅」用事件 \`game.play\` 带 \`game\` 参数，一个事件驱动所有玩法。

## 怎么加第六个玩法

1. 在 \`data/games.json\` 加一条，\`kind\` 起个新名字（如 \`rps\`）
2. 在你的运行时里处理这个 \`kind\`
3. 大厅卡片加一个按钮，事件 \`game.play\`，参数 \`game=rps\`

不用改 panels.json——列表会自动多出一行。
`,
  },

  // -------------------------------------------------------------- 卡片演示
  {
    manifest: {
      orgVersion: 1,
      id: 'org.tpl.cards',
      name: '卡片演示',
      version: '2.0.0',
      author: 'ORG 官方',
      description: '八张典型卡片：状态、战斗、结算、列表、进度、引用、空态，外加一张故意写坏的卡用来演示引用检查。',
      tags: ['模板', '卡片'],
      license: 'MIT',
      panels: 'ui/panels.json',
      dataDir: 'data',
      permissions: ['config:read', 'config:write', 'message:send'],
      platforms: ['qq'],
    },
    panels: {
      version: 1,
      sections: [
        {
          id: 'monsters',
          label: '示例怪物',
          icon: 'cruelty_free_outlined',
          mode: 'list',
          source: 'monsters.json',
          titleField: 'name',
          subtitleFields: ['tier', 'hp'],
          fields: [
            f('id', 'id', 'text', { section: '基础', monospace: true }),
            f('name', '名称', 'text', { section: '基础' }),
            f('tier', '档位', 'choice', { section: '基础', options: ['normal', 'elite', 'boss'] }),
            f('hp', '生命', 'integer', { section: '属性', min: 1 }),
            f('atk', '攻击', 'integer', { section: '属性', min: 0 }),
            f('desc', '描述', 'longText', { section: '说明' }),
          ],
        },
      ],
      cards: [
        { id: 'card_status', name: '状态卡', file: 'data/card_status.json' },
        { id: 'card_battle', name: '战斗卡', file: 'data/card_battle.json' },
        { id: 'card_result', name: '结算卡', file: 'data/card_result.json' },
        { id: 'card_list', name: '列表卡', file: 'data/card_list.json' },
        { id: 'card_progress', name: '进度卡', file: 'data/card_progress.json' },
        { id: 'card_quote', name: '引用卡', file: 'data/card_quote.json' },
        { id: 'card_empty', name: '空态卡', file: 'data/card_empty.json' },
        { id: 'card_broken', name: '故意写坏的卡', file: 'data/card_broken.json' },
      ],
      events: [
        { name: 'demo.action', label: '演示动作', params: ['id'] },
        { name: 'demo.reset', label: '重置演示' },
      ],
    },
    data: {
      // 故意留一条引用不存在的物品，用来演示「数据总览 → 引用检查」
      'monsters.json': [
        { id: 'demo_slime', name: '示例史莱姆', tier: 'normal', hp: 120, atk: 12, desc: '用来演示掉落引用的怪物。', drops: [{ item: 'demo_gel', min: 1, max: 2, chance: 100 }] },
        { id: 'demo_wolf', name: '示例狼', tier: 'elite', hp: 800, atk: 60, desc: '掉落的物品不存在，会被引用检查抓出来。', drops: [{ item: 'not_exist_item', min: 1, max: 1, chance: 100 }] },
      ],
      'items.json': [
        { id: 'demo_gel', name: '史莱姆凝胶', category: 'material', quality: '凡品', stackMax: 999, bind: true, useIn: ['craft'], desc: '示例材料。' },
      ],
      'card_status.json': card(
        [title('角色状态'), subtitle('示例角色 · 炼气三层'), progress('气血', 820, 1200), text('攻击 120　防御 60　速度 88'), quote('这是最基础的状态卡。')],
        [[cmd('修炼', '修炼'), cmd('背包', '背包')]],
      ),
      'card_battle.json': card(
        [title('第 1 回合'), subtitle('示例角色 气血 820/1200'), text('**示例史莱姆** ████░░░░░░ 40%（48/120）'), text('**意图** 撞击'), hint('血条用进度块，意图用正文加粗。')],
        [[evt('攻击', 'demo.action', { id: 'attack' }), evt('防御', 'demo.action', { id: 'guard' })]],
      ),
      'card_result.json': card(
        [title('战斗胜利'), text('你击败了示例史莱姆。'), text('**获得** 修为 +120　灵石 +30'), quote('结算卡只放结果，别放过程。')],
        [[cmd('继续', '副本')]],
      ),
      'card_list.json': card(
        [title('可做之事'), list(['修炼 · 每次 +320 修为', '副本 · 每日 3 次', '采集 · 消耗 10 体力']), hint('列表块适合放并列条目。')],
        [[cmd('修炼', '修炼')]],
      ),
      'card_progress.json': card(
        [title('进度示例'), progress('修为', 3200, 12000), progress('体力', 186, 200), text('进度块会自动算百分比与填充格数。')],
        [],
      ),
      'card_quote.json': card(
        [title('引用示例'), text('引用块用于放台词或提示。'), quote('玄灯：数据不骗人。')],
        [],
      ),
      'card_empty.json': card(
        [title('还没有内容'), text('这里本该有东西，但现在是空的。'), hint('空态卡要告诉玩家下一步做什么。')],
        [[cmd('去创建', '面板')]],
      ),
      'card_broken.json': card(
        [title('故意写坏的卡'), text('这张卡有三个问题，用来演示校验。'), text('这个按钮没写指令，点不动。'), hint('打开「数据总览」能看到 monsters.json 的引用问题。')],
        [[cmd('空按钮', '')]],
      ),
    },
    readme: `# 卡片演示

八张卡片覆盖常见形态。打开任意一张，右上角能看到生成的 JSON。

## 卡片由两块组成

- **内容块（blocks）** —— 标题、副标题、正文、列表、分隔线、引用、进度、小字
- **按钮（rows）** —— 每行若干按钮，最多 5 行、每行 5 个、文字最多 10 字

## 按钮的两种动作

| 类型 | 含义 | 例子 |
|---|---|---|
| 发送指令 | 等于玩家发了这句话 | \`面板\`、\`修炼\` |
| 触发事件 | 交给插件处理，可带参数 | \`demo.action\` + \`id=attack\` |

事件名从 \`panels.json\` 的 \`events\` 里选，不用手打。

## 这张「故意写坏的卡」

它演示两件事：

1. 空指令的按钮会被校验拦住
2. \`monsters.json\` 里「示例狼」掉落的 \`not_exist_item\` 不存在，
   在「数据总览 → 引用检查」里会列出来

把这两处修好，就是一个完全干净的插件。
`,
  },

  // ---------------------------------------------------------- 数据可视化
  {
    manifest: {
      orgVersion: 1,
      id: 'org.tpl.data',
      name: '数据可视化',
      version: '2.0.0',
      author: 'ORG 官方',
      description: '多文件数据组织示范：境界、装备、技能、掉落四类内容互相引用，装上就能在数据总览看到统计与引用关系。',
      tags: ['模板', '数据'],
      license: 'MIT',
      panels: 'ui/panels.json',
      dataDir: 'data',
      permissions: ['config:read', 'config:write'],
      platforms: ['qq'],
    },
    panels: {
      version: 1,
      sections: [
        {
          id: 'realms',
          label: '境界',
          icon: 'trending_up',
          mode: 'list',
          source: 'realms.json',
          titleField: 'name',
          subtitleFields: ['realm', 'expNeed'],
          fields: [
            f('realm', '序号', 'integer', { section: '基础', min: 1, max: 31 }),
            f('name', '境界名', 'text', { section: '基础' }),
            f('expNeed', '升级所需修为', 'text', { section: '数值', monospace: true, help: '大整数用字符串存' }),
            f('hpBase', '基础气血', 'integer', { section: '数值', min: 1 }),
            f('atkBase', '基础攻击', 'integer', { section: '数值', min: 0 }),
          ],
        },
        {
          id: 'equipments',
          label: '装备',
          icon: 'shield_outlined',
          mode: 'list',
          source: 'equipments.json',
          titleField: 'name',
          subtitleFields: ['slot', 'quality'],
          fields: [
            f('id', 'id', 'text', { section: '基础', monospace: true }),
            f('name', '名称', 'text', { section: '基础' }),
            f('slot', '部位', 'choice', { section: '基础', options: ['weapon', 'armor', 'bracer', 'boots', 'ring', 'jade'] }),
            f('quality', '品级', 'choice', { section: '基础', options: ['凡品', '黄品', '玄品', '地品', '天品'] }),
            f('atkBonus', '攻击加成', 'integer', { section: '属性', min: 0 }),
            f('hpBonus', '气血加成', 'integer', { section: '属性', min: 0 }),
          ],
        },
        {
          id: 'skills',
          label: '技能',
          icon: 'auto_awesome_outlined',
          mode: 'list',
          source: 'skills.json',
          titleField: 'name',
          subtitleFields: ['cost', 'dmg'],
          fields: [
            f('id', 'id', 'text', { section: '基础', monospace: true }),
            f('name', '名称', 'text', { section: '基础' }),
            f('cost', '灵力消耗', 'integer', { section: '数值', min: 0, max: 10 }),
            f('dmg', '伤害系数', 'decimal', { section: '数值', min: 0, max: 1000 }),
          ],
        },
        {
          id: 'monsters',
          label: '怪物',
          icon: 'cruelty_free_outlined',
          mode: 'list',
          source: 'monsters.json',
          titleField: 'name',
          subtitleFields: ['tier', 'hp'],
          fields: [
            f('id', 'id', 'text', { section: '基础', monospace: true }),
            f('name', '名称', 'text', { section: '基础' }),
            f('tier', '档位', 'choice', { section: '基础', options: ['normal', 'elite', 'boss'] }),
            f('hp', '生命', 'integer', { section: '属性', min: 1 }),
            f('atk', '攻击', 'integer', { section: '属性', min: 0 }),
            f('desc', '描述', 'longText', { section: '说明' }),
          ],
        },
      ],
      cards: [],
      events: [],
    },
    data: {
      'realms.json': [
        { realm: 1, name: '引气', expNeed: '1200', hpBase: 120, atkBase: 12 },
        { realm: 2, name: '凝气', expNeed: '1860', hpBase: 165, atkBase: 18 },
        { realm: 3, name: '筑基', expNeed: '2883', hpBase: 210, atkBase: 24 },
      ],
      'equipments.json': [
        { id: 'demo_sword', name: '示例长剑', slot: 'weapon', quality: '黄品', atkBonus: 40, hpBonus: 0 },
        { id: 'demo_robe', name: '示例道袍', slot: 'armor', quality: '凡品', atkBonus: 0, hpBonus: 80 },
      ],
      'skills.json': [
        { id: 'demo_slash', name: '示例斩', cost: 0, dmg: 100 },
        { id: 'demo_burst', name: '示例爆', cost: 1, dmg: 180 },
      ],
      'monsters.json': [
        { id: 'demo_rat', name: '示例鼠', tier: 'normal', hp: 100, atk: 10, desc: '最弱的示例怪。', skills: ['demo_slash'], drops: [{ item: 'demo_sword', min: 1, max: 1, chance: 10 }] },
        { id: 'demo_guard', name: '示例守卫', tier: 'elite', hp: 900, atk: 55, desc: '会两招。', skills: ['demo_slash', 'demo_burst'], drops: [{ item: 'demo_robe', min: 1, max: 1, chance: 30 }] },
      ],
    },
    readme: `# 数据可视化

这个模板没有卡片，重点全在数据组织上。装上之后打开「数据总览」，能看到：

- **统计** —— 4 个数据文件、8 条内容、体积
- **引用检查** —— 怪物 \`skills\` 引用了技能、\`drops\` 引用了装备，全部能对上
- **文件列表** —— 每个文件的条目数、结构类型、修改时间

## 数据怎么组织

| 文件 | 顶层结构 | 说明 |
|---|---|---|
| realms.json | 列表 | 境界，按 \`realm\` 排序 |
| equipments.json | 列表 | 装备，\`slot\` 决定部位 |
| skills.json | 列表 | 技能，怪物用 id 引用 |
| monsters.json | 列表 | 怪物，引用技能与装备 |

## 引用是怎么检查的

\`monsters.json\` 里：

\`\`\`json
{ "skills": ["demo_slash"], "drops": [{ "item": "demo_sword" }] }
\`\`\`

\`demo_slash\` 和 \`demo_sword\` 必须在本插件里存在（或属于内置白名单）。
删掉技能再刷新数据总览，就能看到它被标红。
`,
  },

  // -------------------------------------------------------------- 事件模板
  {
    manifest: {
      orgVersion: 1,
      id: 'org.tpl.events',
      name: '事件模板',
      version: '2.0.0',
      author: 'ORG 官方',
      description: '定时与条件触发的事件玩法：多阶段推进、条件判定、阶段奖励与最终奖励。',
      tags: ['模板', '事件', '活动'],
      license: 'MIT',
      panels: 'ui/panels.json',
      dataDir: 'data',
      permissions: ['config:read', 'config:write', 'message:send'],
      platforms: ['qq'],
    },
    panels: {
      version: 1,
      sections: [
        {
          id: 'events',
          label: '事件',
          icon: 'bolt_outlined',
          mode: 'list',
          source: 'events.json',
          titleField: 'name',
          subtitleFields: ['trigger', 'stages'],
          fields: [
            f('id', '事件 id', 'text', { section: '基础', monospace: true }),
            f('name', '事件名', 'text', { section: '基础' }),
            f('trigger', '触发方式', 'choice', {
              section: '触发',
              options: ['daily', 'weekly', 'onLogin', 'onCommand', 'manual'],
              help: 'daily/weekly 到点自动开，其余靠玩家动作触发',
            }),
            f('command', '触发指令', 'text', { section: '触发', help: 'trigger=onCommand 时生效' }),
            f('stages', '阶段数', 'integer', { section: '流程', min: 1, max: 12 }),
            f('durationMinutes', '持续时长（分钟）', 'integer', { section: '流程', min: 1, max: 10080 }),
            f('desc', '说明', 'longText', { section: '说明' }),
          ],
        },
        {
          id: 'stages',
          label: '阶段与奖励',
          icon: 'timeline',
          mode: 'list',
          source: 'stages.json',
          titleField: 'title',
          subtitleFields: ['eventId', 'goal'],
          fields: [
            f('id', 'id', 'text', { section: '基础', monospace: true }),
            f('eventId', '所属事件', 'text', { section: '基础', monospace: true }),
            f('order', '顺序', 'integer', { section: '基础', min: 1, max: 12 }),
            f('title', '阶段标题', 'text', { section: '基础' }),
            f('goal', '完成条件', 'text', { section: '流程', help: '给玩家看的描述' }),
            f('goalValue', '条件数值', 'integer', { section: '流程', min: 0 }),
            f('rewardItem', '奖励物品 id', 'text', { section: '奖励', monospace: true }),
            f('rewardAmount', '奖励数量', 'integer', { section: '奖励', min: 1 }),
            f('story', '剧情文本', 'longText', { section: '剧情' }),
          ],
        },
      ],
      cards: [
        { id: 'event_home', name: '事件入口', file: 'data/card_event.json' },
      ],
      events: [
        { name: 'event.start', label: '开始事件', params: ['event'] },
        { name: 'event.advance', label: '推进阶段', params: ['event'] },
        { name: 'event.claim', label: '领取阶段奖励', params: ['stage'] },
      ],
    },
    data: {
      'events.json': [
        { id: 'ev_daily_harvest', name: '每日采集', trigger: 'daily', command: '', stages: 3, durationMinutes: 1440, desc: '每天刷新一次，采满三次领奖励。' },
        { id: 'ev_weekly_boss', name: '每周讨伐', trigger: 'weekly', command: '', stages: 5, durationMinutes: 10080, desc: '一周一次，五阶段推进。' },
        { id: 'ev_command_festival', name: '指令开启·灯会', trigger: 'onCommand', command: '灯会', stages: 3, durationMinutes: 120, desc: '玩家发「灯会」开启，两小时内完成。' },
      ],
      'stages.json': [
        { id: 'st1', eventId: 'ev_daily_harvest', order: 1, title: '第一次采集', goal: '采集 1 次', goalValue: 1, rewardItem: 'demo_herb', rewardAmount: 1, story: '你在田边蹲下。' },
        { id: 'st2', eventId: 'ev_daily_harvest', order: 2, title: '第二次采集', goal: '累计采集 2 次', goalValue: 2, rewardItem: 'demo_herb', rewardAmount: 2, story: '露水打湿了袖口。' },
        { id: 'st3', eventId: 'ev_daily_harvest', order: 3, title: '第三次采集', goal: '累计采集 3 次', goalValue: 3, rewardItem: 'demo_seed', rewardAmount: 1, story: '你收好了最后一株。' },
        { id: 'st4', eventId: 'ev_command_festival', order: 1, title: '点灯', goal: '点亮一盏灯', goalValue: 1, rewardItem: 'demo_herb', rewardAmount: 1, story: '灯芯很干。' },
      ],
      'items.json': [
        { id: 'demo_herb', name: '示例灵草', category: 'material', quality: '凡品', stackMax: 999, bind: true, useIn: ['craft'], desc: '示例奖励物品。' },
        { id: 'demo_seed', name: '示例种子', category: 'material', quality: '黄品', stackMax: 99, bind: true, useIn: ['craft'], desc: '示例奖励物品。' },
      ],
      'card_event.json': card(
        [
          title('每日采集'),
          subtitle('3 个阶段 · 今日剩余 14 小时'),
          progress('进度', 2, 3),
          text('**当前阶段** 第三次采集'),
          text('目标：累计采集 3 次（已完成 2 次）'),
          hint('完成后点「领取」拿奖励，再推进到下一阶段。'),
          quote('你在田边蹲下。'),
        ],
        [
          [evt('去采集', 'event.advance', { event: 'ev_daily_harvest' })],
          [evt('领取奖励', 'event.claim', { stage: 'st3' }), cmd('面板', '面板')],
        ],
      ),
    },
    readme: `# 事件模板

演示「事件 → 阶段 → 奖励」这种最常见的活动结构。

## 三个事件，三种触发

| 事件 | 触发方式 | 说明 |
|---|---|---|
| 每日采集 | \`daily\` | 每天自动刷新 |
| 每周讨伐 | \`weekly\` | 每周一次，五阶段 |
| 灯会 | \`onCommand\` | 玩家发「灯会」才开启 |

## 阶段怎么配

\`stages.json\` 每条挂一个 \`eventId\`，按 \`order\` 排序。\`goalValue\` 是判定用的数值，
\`goal\` 是给玩家看的文字——两者分开，改文案不影响判定。

## 加一个新事件

1. \`events.json\` 加一条，选好 \`trigger\`
2. \`stages.json\` 加对应阶段，\`eventId\` 指过去
3. 卡片按钮用 \`event.advance\` / \`event.claim\`，带上 \`event\` 或 \`stage\` 参数
`,
  },
];

// ---------------------------------------------------------------- 打包

fs.mkdirSync(OUT, { recursive: true });

// 清理旧模板（只删 org.tpl.*，不动其他文件）
for (const f of fs.readdirSync(OUT)) {
  if (f.startsWith('org.tpl.')) fs.unlinkSync(path.join(OUT, f));
}

const built = [];
for (const tpl of templates) {
  const entries = [
    { path: 'org.plugin.json', data: JSON.stringify(tpl.manifest, null, 2) },
    { path: 'ui/panels.json', data: JSON.stringify(tpl.panels, null, 2) },
    { path: 'README.md', data: tpl.readme },
  ];
  for (const [name, data] of Object.entries(tpl.data)) {
    entries.push({ path: `data/${name}`, data: JSON.stringify(data, null, 2) });
  }
  const file = path.join(OUT, `${tpl.manifest.id}-${tpl.manifest.version}.zip`);
  fs.writeFileSync(file, makeZip(entries));
  const kb = (fs.statSync(file).size / 1024).toFixed(1);
  built.push({ id: tpl.manifest.id, file: path.basename(file), kb });
  console.log(`✅ ${tpl.manifest.name} → plugins/dist/${path.basename(file)} (${kb} KB)`);
}

console.log(`\n共 ${built.length} 个模板`);
