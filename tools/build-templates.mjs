#!/usr/bin/env node
/**
 * 生成官方「插件开发模板」。
 *
 * 内容刻意做成虚构的小游戏示例，不涉及任何真实项目——
 * 目的是让作者看清格式，而不是把某个具体机器人当范例。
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

const T = (o) => o; // 仅用于对齐可读性

const templates = [
  // ---------------------------------------------------------------- 猜数字
  {
    manifest: {
      orgVersion: 1,
      id: 'org.tpl.guess',
      name: '猜数字小游戏',
      version: '1.0.0',
      author: 'ORG 官方',
      description: '最小可玩的交互示例：玩家猜一个范围内的数字，超过次数判负。演示单例配置。',
      tags: ['模板', '小游戏'],
      license: 'MIT',
      panels: 'ui/panels.json',
      dataDir: 'data',
      permissions: ['config:read', 'config:write', 'message:send'],
      platforms: ['qq'],
    },
    panels: {
      version: 1,
      cards: [
        { id: 'guess_intro', name: '猜数字开场卡', file: 'cards/guess_intro.json' },
      ],
      sections: [
        {
          id: 'config',
          label: '玩法设置',
          icon: 'tune',
          mode: 'singleton',
          source: 'config.json',
          titleField: 'title',
          fields: [
            { key: 'title', label: '玩法名称', kind: 'text', section: '基础' },
            { key: 'intro', label: '开场白', kind: 'longText', section: '基础' },
            { key: 'max', label: '数字上限', kind: 'integer', section: '规则', min: 2, max: 10000 },
            { key: 'tries', label: '最大次数', kind: 'integer', section: '规则', min: 1, max: 50 },
            { key: 'reward', label: '猜中奖励', kind: 'integer', section: '奖励', min: 0, max: 99999 },
            { key: 'enabled', label: '启用', kind: 'toggle', section: '规则' },
          ],
        },
      ],
    },
    data: {
      'config.json': {
        title: '猜数字',
        intro: '我心里有一个数字，你猜猜看。',
        max: 100,
        tries: 7,
        reward: 100,
        enabled: true,
      },
      'cards/guess_intro.json': {
        version: 1,
        blocks: [
          { type: 'title', text: '猜数字' },
          { type: 'text', text: '我心里有一个 1~100 的数字。' },
          { type: 'list', items: ['你有 7 次机会', '每次会告诉你大了还是小了'] },
          { type: 'progress', label: '剩余次数', value: 7, max: 7 },
          { type: 'divider' },
          { type: 'quote', text: '猜中了有 100 灵石。' },
        ],
        rows: [
          [
            { label: '开始', kind: 'command', action: '开始猜数字' },
            { label: '规则', kind: 'command', action: '猜数字规则' },
          ],
          [
            { label: '放弃', kind: 'event', action: 'sys.act', data: { op: 'guess_quit' } },
          ],
        ],
      },
    },
    readme: `# 猜数字小游戏

演示 \`mode: "singleton"\` —— 整个分区只有一份配置。

\`\`\`
data/config.json 是一个对象（不是数组），界面上没有"新增/删除"，
只渲染一份表单，改完即保存。
\`\`\`
`,
  },

  // ---------------------------------------------------------------- 掷骰子
  {
    manifest: {
      orgVersion: 1,
      id: 'org.tpl.dice',
      name: '掷骰子',
      version: '1.0.0',
      author: 'ORG 官方',
      description: '最简模板：三个字段，演示整数、开关与文本。适合第一次写插件时对照。',
      tags: ['模板', '小游戏'],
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
          id: 'config',
          label: '骰子设置',
          icon: 'casino_outlined',
          mode: 'singleton',
          source: 'config.json',
          titleField: 'title',
          fields: [
            { key: 'title', label: '名称', kind: 'text', section: '基础' },
            { key: 'faces', label: '面数', kind: 'integer', section: '基础', min: 2, max: 100 },
            { key: 'allowMultiple', label: '允许多次投掷', kind: 'toggle', section: '基础' },
          ],
        },
      ],
    },
    data: { 'config.json': { title: '掷骰子', faces: 6, allowMultiple: true } },
    readme: '# 掷骰子\n\n最小结构：一个单例分区、三个字段。',
  },

  // ---------------------------------------------------------------- 每日签到
  {
    manifest: {
      orgVersion: 1,
      id: 'org.tpl.checkin',
      name: '每日签到',
      version: '1.0.0',
      author: 'ORG 官方',
      description: '演示列表分区：按天配置奖励，可增删条目。',
      tags: ['模板', '玩法'],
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
          id: 'rewards',
          label: '签到奖励',
          icon: 'redeem_outlined',
          mode: 'list',
          source: 'rewards.json',
          titleField: 'label',
          subtitleFields: ['day', 'amount'],
          fields: [
            { key: 'label', label: '奖励名', kind: 'text', section: '基础' },
            { key: 'day', label: '第几天', kind: 'integer', section: '基础', min: 1, max: 31 },
            { key: 'item', label: '物品 id', kind: 'text', section: '基础', monospace: true },
            { key: 'amount', label: '数量', kind: 'integer', section: '基础', min: 1, max: 9999 },
            { key: 'desc', label: '说明', kind: 'longText', section: '说明' },
          ],
        },
      ],
    },
    data: {
      'rewards.json': [
        { label: '第一天', day: 1, item: 'coin', amount: 10, desc: '首次签到。' },
        { label: '第三天', day: 3, item: 'gem', amount: 1, desc: '连续三天。' },
        { label: '第七天', day: 7, item: 'chest', amount: 1, desc: '满一周。' },
      ],
    },
    readme: '# 每日签到\n\n演示 `mode: "list"` —— 条目可增删，列表里显示标题与副标题字段。',
  },

  // ---------------------------------------------------------------- 成语接龙
  {
    manifest: {
      orgVersion: 1,
      id: 'org.tpl.idiom',
      name: '成语接龙',
      version: '1.0.0',
      author: 'ORG 官方',
      description: '演示多选与下拉：给每个成语打标签、选难度。',
      tags: ['模板', '小游戏'],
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
          id: 'idioms',
          label: '成语库',
          icon: 'menu_book_outlined',
          mode: 'list',
          source: 'idioms.json',
          titleField: 'word',
          subtitleFields: ['level', 'first'],
          fields: [
            { key: 'word', label: '成语', kind: 'text', section: '基础' },
            { key: 'first', label: '首字', kind: 'text', section: '基础' },
            { key: 'last', label: '末字', kind: 'text', section: '基础' },
            { key: 'level', label: '难度', kind: 'choice', section: '分类', options: ['简单', '普通', '困难'] },
            { key: 'tags', label: '主题', kind: 'multiChoice', section: '分类', options: ['自然', '人物', '典故', '情感'] },
          ],
        },
      ],
    },
    data: {
      'idioms.json': [
        { word: '一心一意', first: '一', last: '意', level: '简单', tags: ['情感'] },
        { word: '意气风发', first: '意', last: '发', level: '普通', tags: ['人物'] },
        { word: '发人深省', first: '发', last: '省', level: '困难', tags: ['典故'] },
      ],
    },
    readme: '# 成语接龙\n\n演示 `choice`（单选下拉）与 `multiChoice`（芯片多选）。',
  },

  // ---------------------------------------------------------------- 抽奖转盘
  {
    manifest: {
      orgVersion: 1,
      id: 'org.tpl.lottery',
      name: '抽奖转盘',
      version: '1.0.0',
      author: 'ORG 官方',
      description: '演示小数权重与概率配置，适合做掉落、抽奖类玩法。',
      tags: ['模板', '玩法'],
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
          id: 'prizes',
          label: '奖池',
          icon: 'card_giftcard_outlined',
          mode: 'list',
          source: 'prizes.json',
          titleField: 'name',
          subtitleFields: ['item', 'weight'],
          fields: [
            { key: 'name', label: '奖项名', kind: 'text', section: '基础' },
            { key: 'item', label: '物品 id', kind: 'text', section: '基础', monospace: true },
            { key: 'amount', label: '数量', kind: 'integer', section: '基础', min: 1, max: 9999 },
            { key: 'weight', label: '权重', kind: 'decimal', section: '概率', min: 0, max: 1000 },
            { key: 'rare', label: '稀有', kind: 'toggle', section: '概率' },
          ],
        },
        {
          id: 'settings',
          label: '抽奖设置',
          icon: 'tune',
          mode: 'singleton',
          source: 'settings.json',
          titleField: 'title',
          fields: [
            { key: 'title', label: '活动名', kind: 'text', section: '基础' },
            { key: 'cost', label: '每次消耗', kind: 'integer', section: '规则', min: 0, max: 99999 },
            { key: 'dailyLimit', label: '每日上限', kind: 'integer', section: '规则', min: 0, max: 999 },
          ],
        },
      ],
    },
    data: {
      'prizes.json': [
        { name: '谢谢参与', item: 'none', amount: 1, weight: 60, rare: false },
        { name: '小奖', item: 'coin', amount: 20, weight: 30, rare: false },
        { name: '大奖', item: 'gem', amount: 1, weight: 9.5, rare: false },
        { name: '特等奖', item: 'chest', amount: 1, weight: 0.5, rare: true },
      ],
      'settings.json': { title: '每日抽奖', cost: 50, dailyLimit: 3 },
    },
    readme: '# 抽奖转盘\n\n两个分区混用：奖池是列表（可增删），设置是单例。\n权重用小数，便于表达 0.5 这种低概率。',
  },

  // ---------------------------------------------------------------- 每日一言
  {
    manifest: {
      orgVersion: 1,
      id: 'org.tpl.quote',
      name: '每日一言',
      version: '1.0.0',
      author: 'ORG 官方',
      description: '最简列表模板：只有文本字段，适合做文案库、公告库。',
      tags: ['模板', '文案'],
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
          id: 'quotes',
          label: '句子库',
          icon: 'format_quote_outlined',
          mode: 'list',
          source: 'quotes.json',
          titleField: 'text',
          subtitleFields: ['author'],
          fields: [
            { key: 'text', label: '句子', kind: 'longText', section: '基础' },
            { key: 'author', label: '出处', kind: 'text', section: '基础' },
          ],
        },
      ],
    },
    data: {
      'quotes.json': [
        { text: '今日事今日毕。', author: '俗语' },
        { text: '慢慢来，比较快。', author: '佚名' },
        { text: '灯要灭了，你要不要接着点？', author: '示例' },
      ],
    },
    readme: '# 每日一言\n\n只有两个字段的最小列表模板，适合文案类内容。',
  },
];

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
