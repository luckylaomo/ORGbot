#!/usr/bin/env node
/**
 * 把机器人项目打成 ORG 插件包（.zip）。
 *
 * 用法：
 *   node tools/build-plugins.mjs
 *
 * 产出（默认写到 ../../插件输出/，可用 OUT_DIR 覆盖）：
 *   org.changsheng-1.0.0.zip   长生渡
 *   org.juzi-1.0.0.zip         橘子修仙传
 *
 * 原则：
 * - data/ 与 src/ 原样搬运，不做任何裁剪或改写——插件必须能真的跑起来。
 * - panels.json 只描述"哪些字段可编辑"，不改数据本身。
 * - 两个机器人的字段结构差异很大，所以各自的 panels 单独定义，不强行统一。
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { makeZip } from './lib/zip.mjs';
import { changshengCards, juziCards, cardFiles } from './lib/game-cards.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(HERE, '..');
const OUT_DIR = process.env.OUT_DIR || path.join(ROOT, '..', '插件输出');

/** 字段快捷构造。 */
const f = (key, label, kind, extra = {}) => ({ key, label, kind, ...extra });

/** 递归收集目录下的文件，返回相对路径列表。 */
function walk(dir, base = dir, acc = []) {
  if (!fs.existsSync(dir)) return acc;
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      if (['node_modules', '__pycache__', '.git', 'backups', 'reports'].includes(entry.name)) continue;
      walk(full, base, acc);
    } else if (entry.isFile()) {
      acc.push(path.relative(base, full));
    }
  }
  return acc;
}

/**
 * 打包一个插件。
 * @param {object} opts
 * @param {string} opts.srcDir    机器人项目根目录
 * @param {object} opts.manifest  org.plugin.json 内容
 * @param {object} opts.panels    ui/panels.json 内容
 * @param {string[]} [opts.dataFiles] 要包含的 data 文件名（不带路径）
 */
function buildPlugin({ srcDir, manifest, panels, dataFiles, extraFiles = [], extraData = [] }) {
  const entries = [];

  entries.push({ path: 'org.plugin.json', data: JSON.stringify(manifest, null, 2) });
  entries.push({ path: 'ui/panels.json', data: JSON.stringify(panels, null, 2) });

  // data：只带声明过的文件，避免把数据库/备份打进包里
  const dataDir = path.join(srcDir, 'data');
  for (const name of dataFiles) {
    const file = path.join(dataDir, name);
    if (!fs.existsSync(file)) {
      console.warn(`  跳过缺失的数据文件：${name}`);
      continue;
    }
    entries.push({ path: `data/${name}`, data: fs.readFileSync(file) });
  }

  // 额外数据（数据库等二进制文件），原样搬运
  for (const name of extraData) {
    const file = path.join(dataDir, name);
    if (fs.existsSync(file)) entries.push({ path: `data/${name}`, data: fs.readFileSync(file) });
    else console.warn(`  跳过缺失的数据文件：${name}`);
  }

  // 额外文件（如生成的卡片配置），路径相对插件根目录
  for (const f of extraFiles) {
    entries.push({ path: f.path, data: typeof f.data === 'string' ? f.data : JSON.stringify(f.data, null, 2) });
  }

  // runtime：整个 src/ 原样搬运
  const srcRoot = path.join(srcDir, 'src');
  for (const rel of walk(srcRoot)) {
    entries.push({ path: `runtime/src/${rel}`, data: fs.readFileSync(path.join(srcRoot, rel)) });
  }

  // 运行时需要的根文件
  for (const name of ['package.json', '.env.example']) {
    const file = path.join(srcDir, name);
    if (fs.existsSync(file)) {
      entries.push({ path: `runtime/${name}`, data: fs.readFileSync(file) });
    }
  }

  // README
  const readme = path.join(srcDir, 'README.md');
  if (fs.existsSync(readme)) {
    entries.push({ path: 'README.md', data: fs.readFileSync(readme) });
  }

  fs.mkdirSync(OUT_DIR, { recursive: true });
  const outFile = path.join(OUT_DIR, `${manifest.id}-${manifest.version}.zip`);
  fs.writeFileSync(outFile, makeZip(entries));
  const size = (fs.statSync(outFile).size / 1024).toFixed(1);
  console.log(`✅ ${manifest.name} → ${path.relative(ROOT, outFile)} (${size} KB, ${entries.length} 个文件)`);
  return outFile;
}

// ---------------------------------------------------------------------------
// 长生渡
// ---------------------------------------------------------------------------

const QUALITY = ['凡品', '黄品', '玄品', '地品', '天品', '仙品', '神品', '道品', '纪元'];

const CHANGSHENG_CARDS = [
  { id: 'panel', name: '修士面板', file: 'data/card_panel.json' },
  { id: 'cultivate', name: '吐纳', file: 'data/card_cultivate.json' },
  { id: 'battle', name: '战斗回合', file: 'data/card_battle.json' },
  { id: 'battle_end', name: '战斗结算', file: 'data/card_battle_end.json' },
  { id: 'dungeon', name: '副本列表', file: 'data/card_dungeon.json' },
  { id: 'breakthrough', name: '突破', file: 'data/card_breakthrough.json' },
];

const CHANGSHENG_EVENTS = [
  { name: 'sys.act', label: '系统动作', params: ['op'] },
  { name: 'bt.act', label: '战斗动作', params: ['k', 't', 'id'] },
  { name: 'signin', label: '签到' },
];

const changshengPanels = {
  version: 1,
  cards: CHANGSHENG_CARDS,
  events: CHANGSHENG_EVENTS,
  sections: [
    {
      id: 'realms',
      label: '境界',
      icon: 'trending_up',
      mode: 'list',
      source: 'realms.json',
      titleField: 'name',
      subtitleFields: ['realm', 'hpBase'],
      fields: [
        f('realm', '境界序号', 'integer', { section: '基础', min: 1, max: 31 }),
        f('name', '境界名', 'text', { section: '基础' }),
        f('desc', '描述', 'longText', { section: '基础' }),
        f('expNeed', '升级所需修为', 'text', { section: '数值', hint: '大整数用字符串' }),
        f('hpBase', '基础气血', 'integer', { section: '数值', min: 1 }),
        f('atkBase', '基础攻击', 'integer', { section: '数值', min: 0 }),
        f('defBase', '基础防御', 'integer', { section: '数值', min: 0 }),
        f('breakthroughPct', '突破成功率 %', 'integer', { section: '突破', min: 0, max: 100 }),
        f('unlock', '解锁内容', 'text', { section: '突破' }),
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
        f('name', '名称', 'text', { section: '基础' }),
        f('quality', '品级', 'choice', { section: '基础', options: QUALITY }),
        f('slot', '部位', 'choice', {
          section: '基础',
          options: ['weapon', 'armor', 'bracer', 'boots', 'ring', 'jade', 'amulet', 'helmet', 'pants', 'sub', 'artifact'],
        }),
        f('effect', '效果描述', 'longText', { section: '基础' }),
        f('src', '来源', 'text', { section: '基础' }),
        f('tag', '标签', 'text', { section: '高级' }),
      ],
    },
    {
      id: 'techniques',
      label: '功法',
      icon: 'menu_book_outlined',
      mode: 'list',
      source: 'techniques.json',
      titleField: 'name',
      subtitleFields: ['typ', 'quality'],
      fields: [
        f('name', '名称', 'text', { section: '基础' }),
        f('quality', '品级', 'choice', { section: '基础', options: QUALITY }),
        f('typ', '类型', 'text', { section: '基础' }),
        f('effect', '效果', 'longText', { section: '基础' }),
        f('src', '来源', 'text', { section: '基础' }),
      ],
    },
    {
      id: 'skills',
      label: '技能',
      icon: 'auto_awesome_outlined',
      mode: 'list',
      source: 'skills.json',
      titleField: 'name',
      subtitleFields: ['act', 'cost', 'cd'],
      fields: [
        f('name', '名称', 'text', { section: '基础' }),
        f('quality', '品级', 'choice', { section: '基础', options: QUALITY }),
        f('act', '类型', 'choice', { section: '基础', options: ['main', 'support', 'passive'] }),
        f('dir', '方向', 'text', { section: '基础' }),
        f('desc', '描述', 'longText', { section: '基础' }),
        f('cost', '灵力消耗', 'integer', { section: '数值', min: 0, max: 10 }),
        f('cd', '冷却', 'integer', { section: '数值', min: 0, max: 20 }),
        f('dmg', '伤害系数', 'decimal', { section: '数值', min: 0, max: 1000 }),
        f('breakPrep', '破防积累', 'decimal', { section: '数值', min: 0, max: 100 }),
        f('src', '来源', 'text', { section: '高级' }),
      ],
    },
    {
      id: 'items',
      label: '道具',
      icon: 'inventory_2_outlined',
      mode: 'list',
      source: 'items.json',
      titleField: 'name',
      subtitleFields: ['cat', 'quality'],
      fields: [
        f('name', '名称', 'text', { section: '基础' }),
        f('cat', '分类', 'choice', {
          section: '基础',
          options: ['material', 'consumable', 'battle', 'explore', 'cultivate', 'cosmetic'],
        }),
        f('quality', '品级', 'choice', { section: '基础', options: QUALITY }),
        f('desc', '描述', 'longText', { section: '基础' }),
        f('cap', '堆叠上限', 'integer', { section: '规则', min: 1, max: 99999 }),
        f('bind', '绑定', 'text', { section: '规则' }),
        f('src', '来源', 'text', { section: '高级' }),
      ],
    },
    {
      id: 'shop',
      label: '商店',
      icon: 'storefront_outlined',
      mode: 'list',
      source: 'shop.json',
      titleField: 'name',
      subtitleFields: ['price', 'cur'],
      fields: [
        f('name', '名称', 'text', { section: '基础' }),
        f('id', '商品 id', 'text', { section: '基础', monospace: true }),
        f('price', '价格', 'integer', { section: '交易', min: 0 }),
        f('cur', '货币', 'choice', { section: '交易', options: ['stones', 'honor', 'season', 'frag'] }),
        f('tag', '标签', 'text', { section: '高级' }),
      ],
    },
  ],
};

// ---------------------------------------------------------------------------
// 橘子修仙传
// ---------------------------------------------------------------------------

const ELEMENTS = ['金', '木', '水', '火', '土', '风', '雷', '冰', '无'];

const JUZI_CARDS = [
  { id: 'panel', name: '修士面板', file: 'data/card_panel.json' },
  { id: 'today', name: '今日', file: 'data/card_today.json' },
  { id: 'fight', name: '战斗', file: 'data/card_fight.json' },
  { id: 'alchemy', name: '炼丹', file: 'data/card_alchemy.json' },
  { id: 'travel', name: '游历', file: 'data/card_travel.json' },
  { id: 'quest', name: '任务', file: 'data/card_quest.json' },
];

const JUZI_EVENTS = [
  { name: 'fight.act', label: '战斗行动', params: ['skill'] },
  { name: 'fight.tactic', label: '战斗策略', params: ['id'] },
  { name: 'quest.claim', label: '领取任务奖励' },
];

const juziPanels = {
  version: 1,
  cards: JUZI_CARDS,
  events: JUZI_EVENTS,
  sections: [
    {
      id: 'realms',
      label: '境界',
      icon: 'trending_up',
      mode: 'list',
      source: 'realms.json',
      titleField: 'name',
      subtitleFields: ['stage', 'level'],
      fields: [
        f('name', '境界名', 'text', { section: '基础' }),
        f('stage', '大境界', 'text', { section: '基础' }),
        f('level', '层数', 'integer', { section: '基础', min: 1, max: 99 }),
        f('desc', '描述', 'longText', { section: '基础' }),
        f('rateBase', '修炼系数', 'decimal', { section: '数值', min: 0, max: 100 }),
        f('cultivateRatio', '修为转化率', 'decimal', { section: '数值', min: 0, max: 10 }),
        f('lifespan', '寿元', 'integer', { section: '数值', min: 0 }),
        f('tribulation', '需渡天劫', 'toggle', { section: '突破' }),
      ],
    },
    {
      id: 'monsters',
      label: '妖兽',
      icon: 'cruelty_free_outlined',
      mode: 'list',
      source: 'monsters.json',
      titleField: 'name',
      subtitleFields: ['tier', 'element', 'power'],
      fields: [
        f('name', '名称', 'text', { section: '基础' }),
        f('map', '出没地图', 'text', { section: '基础' }),
        f('tier', '档次', 'choice', { section: '基础', options: ['normal', 'elite', 'boss'] }),
        f('element', '属性', 'choice', { section: '基础', options: ELEMENTS }),
        f('power', '战力', 'integer', { section: '数值', min: 0 }),
        f('hp', '气血', 'integer', { section: '数值', min: 0 }),
      ],
    },
    {
      id: 'items',
      label: '物品',
      icon: 'inventory_2_outlined',
      mode: 'list',
      source: 'items.json',
      titleField: 'name',
      subtitleFields: ['type', 'price'],
      fields: [
        f('name', '名称', 'text', { section: '基础' }),
        f('type', '类型', 'choice', {
          section: '基础',
          options: ['pill', 'material', 'talisman', 'book', 'treasure', 'misc'],
        }),
        f('rarity', '稀有度', 'integer', { section: '基础', min: 1, max: 9 }),
        f('desc', '描述', 'longText', { section: '基础' }),
        f('price', '价格', 'integer', { section: '交易', min: 0 }),
      ],
    },
    {
      id: 'techniques',
      label: '功法',
      icon: 'menu_book_outlined',
      mode: 'list',
      source: 'techniques.json',
      titleField: 'name',
      subtitleFields: ['element', 'realm'],
      fields: [
        f('name', '名称', 'text', { section: '基础' }),
        f('element', '属性', 'choice', { section: '基础', options: ELEMENTS }),
        f('realm', '需求境界', 'integer', { section: '基础', min: 1, max: 99 }),
        f('desc', '描述', 'longText', { section: '基础' }),
        f('cultivateBonus', '修炼加成', 'decimal', { section: '数值', min: 0, max: 10 }),
        f('cost', '学习消耗', 'integer', { section: '数值', min: 0 }),
      ],
    },
    {
      id: 'maps',
      label: '地图',
      icon: 'map_outlined',
      mode: 'list',
      source: 'maps.json',
      titleField: 'name',
      subtitleFields: ['realm'],
      fields: [
        f('name', '名称', 'text', { section: '基础' }),
        f('realm', '需求境界', 'integer', { section: '基础', min: 1, max: 99 }),
        f('desc', '描述', 'longText', { section: '基础' }),
      ],
    },
    {
      id: 'pets',
      label: '灵宠',
      icon: 'pets_outlined',
      mode: 'list',
      source: 'pets.json',
      titleField: 'name',
      subtitleFields: ['rarity', 'price'],
      fields: [
        f('name', '名称', 'text', { section: '基础' }),
        f('rarity', '稀有度', 'text', { section: '基础' }),
        f('desc', '描述', 'longText', { section: '基础' }),
        f('price', '价格', 'integer', { section: '数值', min: 0 }),
        f('weight', '出现权重', 'integer', { section: '数值', min: 0 }),
        f('bonusKind', '加成类型', 'text', { section: '加成' }),
        f('baseMul', '基础倍率', 'decimal', { section: '加成', min: 0, max: 10 }),
        f('perLevel', '每级增长', 'decimal', { section: '加成', min: 0, max: 10 }),
        f('maxMul', '倍率上限', 'decimal', { section: '加成', min: 0, max: 10 }),
        f('evolveAt', '进化等级', 'integer', { section: '加成', min: 0 }),
        f('evolveMul', '进化倍率', 'decimal', { section: '加成', min: 0, max: 10 }),
      ],
    },
    {
      id: 'treasures',
      label: '法宝',
      icon: 'auto_awesome_outlined',
      mode: 'list',
      source: 'treasures.json',
      titleField: 'name',
      subtitleFields: ['element', 'rarity'],
      fields: [
        f('name', '名称', 'text', { section: '基础' }),
        f('element', '属性', 'choice', { section: '基础', options: ELEMENTS }),
        f('rarity', '品级', 'choice', { section: '基础', options: QUALITY }),
        f('desc', '描述', 'longText', { section: '基础' }),
        f('cost', '炼制消耗', 'integer', { section: '数值', min: 0 }),
      ],
    },
  ],
};

// ---------------------------------------------------------------------------
// 构建
// ---------------------------------------------------------------------------

const CHANGSHENG_DIR = '/sdcard/DSH/qqbot/QQbot';
const JUZI_DIR = '/sdcard/DSH/qqbot/参考';

console.log('构建 ORG 插件包…\n');

if (fs.existsSync(CHANGSHENG_DIR)) {
  buildPlugin({
    srcDir: CHANGSHENG_DIR,
    manifest: {
      orgVersion: 1,
      id: 'org.changsheng',
      name: '长生渡',
      version: '1.0.0',
      author: 'local',
      description: '修仙文字游戏：31 境修炼、副本、秘境、宗门、生活职业与月历签到。',
      tags: ['修仙', '文字', '养成'],
      license: 'MIT',
      runtime: { entry: 'runtime/src/main.js', node: '>=22.5.0', mode: 'bot', db: 'orange.db' },
      panels: 'ui/panels.json',
      dataDir: 'data',
      permissions: ['config:read', 'config:write', 'message:send'],
      platform: ['qq'],
    },
    panels: changshengPanels,
    extraFiles: cardFiles(changshengCards),
    dataFiles: [
      'realms.json', 'equipments.json', 'techniques.json', 'skills.json',
      'items.json', 'shop.json', 'drops.json', 'chapters.json', 'daoxin.json',
      'encounters.json', 'minigames.json', 'npc.json', 'origins.json',
      'roots.json', 'secrets.json', 'sect.json', 'welcome.json',
    ],
  });
} else {
  console.warn(`未找到长生渡项目：${CHANGSHENG_DIR}`);
}

if (fs.existsSync(JUZI_DIR)) {
  buildPlugin({
    srcDir: JUZI_DIR,
    manifest: {
      orgVersion: 1,
      id: 'org.juzi',
      name: '橘子修仙传',
      version: '1.0.0',
      author: 'local',
      description: '修仙文字游戏：30 境、妖兽、灵宠、法宝、地图探索与天劫。',
      tags: ['修仙', '文字', '探索'],
      license: 'MIT',
      runtime: { entry: 'runtime/src/main.js', node: '>=22.5.0', mode: 'bot', db: 'orange.db' },
      panels: 'ui/panels.json',
      dataDir: 'data',
      permissions: ['config:read', 'config:write', 'message:send'],
      platform: ['qq'],
      // 自带管理后台：声明后插件页与机器人页会出现「打开后台」。
      // 通用数据管理，不预设业务类型。
      admin: {
        port: 8888,
        path: '/',
        label: '管理后台',
        desc: '管理数据集合与批量操作，同一 WiFi 下手机电脑都能打开',
        collections: ['players', 'inventory'],
        actions: ['grant-all'],
      },
    },
    panels: juziPanels,
    extraFiles: cardFiles(juziCards),
    // 玩家存档一起带走，导入插件就自带数据
    extraData: ['orange.db'],
    dataFiles: [
      'realms.json', 'monsters.json', 'items.json', 'techniques.json',
      'maps.json', 'pets.json', 'treasures.json', 'events.json',
      'fate_events.json', 'fragments.json', 'physiques.json', 'quests.json',
      'roots.json', 'secret_events.json', 'secrets.json', 'titles.json', 'tower.json',
    ],
  });
} else {
  console.warn(`未找到橘子修仙传项目：${JUZI_DIR}`);
}

console.log(`\n输出目录：${OUT_DIR}`);
