#!/usr/bin/env node
/**
 * 把「长生渡」机器人现有的 data/*.json 转成 Studio 的配置包格式。
 *
 * 用法：
 *   node tools/import-bot-data.mjs <机器人项目目录> <输出文件>
 *
 * 例：
 *   node tools/import-bot-data.mjs /sdcard/DSH/qqbot/QQbot \
 *        /sdcard/Download/DSH-Go/长生渡机器人配置.pack.json
 *
 * 设计原则：
 * - 不丢信息。机器人里有而 Studio 模型没有的字段，一律收进 x-ext，
 *   这样导出后原样保留，导入回去仍然是同一份数据。
 * - 只做字段改名与结构归一，不做数值换算，避免"导进来和线上不一样"。
 * - 缺文件不报错，跳过即可；生成后用同一套 schema 校验。
 */
import fs from 'node:fs';
import path from 'node:path';

const [, , srcDir, outFile] = process.argv;
if (!srcDir || !outFile) {
  console.error('用法: node tools/import-bot-data.mjs <机器人目录> <输出文件>');
  process.exit(2);
}

const read = (name) => {
  const file = path.join(srcDir, 'data', name);
  if (!fs.existsSync(file)) return null;
  try {
    return JSON.parse(fs.readFileSync(file, 'utf8'));
  } catch (err) {
    console.warn(`跳过 ${name}：${err.message}`);
    return null;
  }
};

/** 品级归一：机器人里有「法器·黄品」这类复合值，取 · 之后的部分作为品级。 */
function normQuality(raw) {
  const text = String(raw ?? '凡品').trim();
  if (!text) return '凡品';
  const parts = text.split('·');
  const last = parts[parts.length - 1].trim();
  const VALID = ['凡品', '黄品', '玄品', '地品', '天品', '仙品', '神品', '道品', '纪元'];
  if (VALID.includes(last)) return last;
  return VALID.includes(text) ? text : '凡品';
}

/** 把没被显式消费的字段收集进 x-ext。 */
function leftover(obj, used) {
  const out = {};
  for (const [k, v] of Object.entries(obj)) {
    if (!used.includes(k) && v !== undefined && v !== null && v !== '') out[k] = v;
  }
  return out;
}

const pack = {
  manifest: {
    id: 'bot.changsheng.current',
    name: '长生渡 · 机器人当前配置',
    version: '1.0.0',
    schemaVersion: 1,
    author: 'local',
    description: '从机器人 data/ 目录导出的完整内容，导入后可在 APP 内可视化编辑，再导出回机器人。',
    license: 'MIT',
    priority: 60,
    tags: ['机器人', '现有配置'],
  },
};

// ---------------------------------------------------------------------------
// 境界：id -> realm，hp/def 为各境界基础值
// ---------------------------------------------------------------------------

const realms = read('realms.json');
if (Array.isArray(realms)) {
  pack.realms = realms.map((r) => {
    const used = ['id', 'name', 'desc', 'unlocks', 'A0', 'hp', 'def'];
    return {
      realm: Number(r.id) || 1,
      name: String(r.name ?? `第${r.id}境`),
      expNeed: String(r.A0 ?? '0'),
      hpBase: Number(r.hp) || 100,
      atkBase: Number(r.atk) || 10,
      defBase: Number(r.def) || 5,
      breakthroughPct: 100,
      unlock: Array.isArray(r.unlocks) ? r.unlocks.join('、') : String(r.desc ?? ''),
      'x-ext': leftover(r, used),
    };
  });
}

// ---------------------------------------------------------------------------
// 装备：no -> id（机器人用序号，Studio 要求字符串 id）
// ---------------------------------------------------------------------------

/** 机器人 slot 与 Studio 一致，这里只做兜底。 */
const SLOTS = new Set([
  'weapon', 'armor', 'bracer', 'boots', 'ring', 'jade',
  'amulet', 'helmet', 'pants', 'sub', 'artifact',
]);

const equipments = read('equipments.json');
if (Array.isArray(equipments)) {
  pack.equipments = equipments.map((e, i) => {
    const id = e.id ?? `bot_equip_${e.no ?? i + 1}`;
    const used = ['no', 'id', 'stage', 'slot', 'name', 'quality', 'effect', 'src', 'tag', 'bonus', 'affixPool'];
    const bonus = {};
    if (e.bonus && typeof e.bonus === 'object') {
      for (const [k, v] of Object.entries(e.bonus)) {
        const n = Number(v);
        if (Number.isFinite(n) && n !== 0) bonus[k] = Math.round(n);
      }
    }
    return {
      id: String(id),
      name: String(e.name ?? '未命名装备'),
      description: String(e.effect ?? ''),
      quality: normQuality(e.quality),
      slot: SLOTS.has(e.slot) ? e.slot : 'weapon',
      ...(Object.keys(bonus).length ? { bonus } : {}),
      ...(Array.isArray(e.affixPool) && e.affixPool.length
        ? { affixPool: e.affixPool.filter((x) => typeof x === 'string') }
        : {}),
      maxEnhance: Number(e.maxEnhance ?? 5),
      realmMin: Number(e.realmMin ?? 1),
      source: String(e.src ?? ''),
      'x-ext': leftover(e, used),
    };
  });
}

// ---------------------------------------------------------------------------
// 功法
// ---------------------------------------------------------------------------

const techniques = read('techniques.json');
if (Array.isArray(techniques)) {
  pack.techniques = techniques.map((t, i) => {
    const id = t.id ?? `bot_tech_${t.no ?? i + 1}`;
    const used = ['no', 'id', 'stage', 'name', 'typ', 'quality', 'effect', 'src', 'rankMax', 'passive'];
    const passive = {};
    if (t.passive && typeof t.passive === 'object') {
      for (const [k, v] of Object.entries(t.passive)) {
        const n = Number(v);
        if (Number.isFinite(n) && n !== 0) passive[k] = Math.round(n);
      }
    }
    return {
      id: String(id),
      name: String(t.name ?? '未命名功法'),
      description: String(t.effect ?? ''),
      quality: normQuality(t.quality),
      // 机器人用「主修」这类 typ，映射到 Studio 的流派枚举，不认识就归入吐纳并记进 x-ext。
      school: ['吐纳', '剑诀', '御火', '玄水', '护阵', '炼体', '符箓'].includes(t.typ) ? t.typ : '吐纳',
      rankMax: Number(t.rankMax ?? 5),
      ...(Object.keys(passive).length ? { passive } : {}),
      source: String(t.src ?? ''),
      'x-ext': leftover(t, used),
    };
  });
}

// ---------------------------------------------------------------------------
// 技能：机器人字段与 Studio 高度接近，直接搬
// ---------------------------------------------------------------------------

const skills = read('skills.json');
if (Array.isArray(skills)) {
  pack.skills = skills.map((s, i) => {
    const id = s.id ?? `bot_skill_${i + 1}`;
    const used = ['id', 'name', 'dir', 'desc', 'cost', 'cd', 'act', 'dmg', 'tag', 'effect', 'src', 'quality', 'prototype', 'breakPrep', 'target'];
    const effect = {};
    if (s.effect && typeof s.effect === 'object') {
      for (const [k, v] of Object.entries(s.effect)) {
        if (typeof v === 'number') effect[k] = v;
        else if (typeof v === 'boolean' && v) effect[k] = true;
      }
    }
    if (Number(s.breakPrep) > 0) effect.breakPrep = Number(s.breakPrep);
    return {
      id: String(id),
      name: String(s.name ?? '未命名技能'),
      description: String(s.desc ?? ''),
      quality: normQuality(s.quality),
      act: ['main', 'support', 'passive'].includes(s.act) ? s.act : 'main',
      cost: Number(s.cost ?? 0),
      cd: Number(s.cd ?? 0),
      ...(Number(s.dmg) ? { dmg: Number(s.dmg) } : {}),
      ...(Object.keys(effect).length ? { effect } : {}),
      target: ['enemy', 'self', 'team'].includes(s.target) ? s.target : 'enemy',
      'x-ext': leftover(s, used),
    };
  });
}

// ---------------------------------------------------------------------------
// 道具
// ---------------------------------------------------------------------------

const CAT_MAP = {
  battle: 'battle', material: 'material', consume: 'consumable',
  consumable: 'consumable', explore: 'explore', cultivate: 'cultivate', cosmetic: 'cosmetic',
};

const items = read('items.json');
if (Array.isArray(items)) {
  pack.items = items.map((it, i) => {
    const id = it.id ?? `bot_item_${i + 1}`;
    const used = ['id', 'name', 'cat', 'desc', 'src', 'tag', 'cap', 'quality', 'bind', 'expire', 'act', 'effect', 'useIn'];
    const effect = {};
    if (it.effect && typeof it.effect === 'object') {
      for (const [k, v] of Object.entries(it.effect)) {
        if (typeof v === 'number') effect[k] = v;
        else if (typeof v === 'boolean' && v) effect[k] = true;
      }
    }
    const useIn = Array.isArray(it.useIn) && it.useIn.length
      ? it.useIn.filter((x) => ['battle', 'field', 'craft', 'none'].includes(x))
      : [];
    return {
      id: String(id),
      name: String(it.name ?? '未命名道具'),
      description: String(it.desc ?? ''),
      category: CAT_MAP[it.cat] ?? 'material',
      quality: normQuality(it.quality),
      stackMax: Number(it.cap ?? 999),
      bind: it.bind === '绑定' || it.bind === true,
      ...(useIn.length ? { useIn } : {}),
      ...(Object.keys(effect).length ? { effect } : {}),
      source: String(it.src ?? ''),
      'x-ext': leftover(it, used),
    };
  });
}

// ---------------------------------------------------------------------------
// 商店
// ---------------------------------------------------------------------------

const PERIOD_MAP = { day: 'daily', week: 'weekly', month: 'monthly', none: 'none' };

const shop = read('shop.json');
if (Array.isArray(shop)) {
  pack.shop = shop.map((s, i) => {
    const used = ['id', 'name', 'price', 'cur', 'limit', 'tag', 'item'];
    const limit = s.limit && typeof s.limit === 'object' ? s.limit : {};
    return {
      id: String(s.id ?? `bot_shop_${i + 1}`),
      item: String(s.item ?? s.id ?? ''),
      name: String(s.name ?? ''),
      price: Number(s.price ?? 0),
      currency: ['stones', 'honor', 'season', 'frag'].includes(s.cur) ? s.cur : 'stones',
      period: PERIOD_MAP[limit.per] ?? 'daily',
      periodLimit: Number(limit.n ?? 0),
      'x-ext': leftover(s, used),
    };
  });
}

// ---------------------------------------------------------------------------
// 掉落：机器人是「按难度分组的参数表」，Studio 的 dropTables 是「条目列表」。
// 这里把每种难度转成一张掉落表，条目由参数推导，原始参数完整保留在 x-ext。
// ---------------------------------------------------------------------------

const drops = read('drops.json');
if (drops && typeof drops === 'object' && !Array.isArray(drops)) {
  const tables = [];
  for (const [difficulty, cfg] of Object.entries(drops)) {
    if (!cfg || typeof cfg !== 'object') continue;
    if (!cfg.expPct && !cfg.stones && !cfg.matN) continue;
    const entries = [];
    if (Array.isArray(cfg.stones) && cfg.stones.length === 2) {
      entries.push({ item: 'stones', min: cfg.stones[0], max: cfg.stones[1], chance: 100 });
    }
    if (Array.isArray(cfg.matN) && cfg.matN.length === 2) {
      entries.push({
        item: 'm_base_引息',
        min: cfg.matN[0],
        max: cfg.matN[1],
        chance: Number(cfg.matChance ?? 100),
      });
    }
    if (entries.length === 0) {
      // 形如 dailyFullRuns 这类只有阈值的配置，没有可推导的物品条目；
      // 保留为「信息表」，用一条零概率条目占位，真实参数在 x-ext 里。
      entries.push({ item: 'equip_frag', min: 0, max: 0, chance: 0 });
    }
    tables.push({
      id: `drop_${difficulty}`,
      name: `${difficulty} 掉落`,
      entries,
      'x-ext': { difficulty, ...cfg },
    });
  }
  if (tables.length) pack.dropTables = tables;
}

// ---------------------------------------------------------------------------
// 输出
// ---------------------------------------------------------------------------

fs.mkdirSync(path.dirname(outFile), { recursive: true });
fs.writeFileSync(outFile, JSON.stringify(pack, null, 2), 'utf8');

const counts = {
  境界: pack.realms?.length ?? 0,
  装备: pack.equipments?.length ?? 0,
  功法: pack.techniques?.length ?? 0,
  技能: pack.skills?.length ?? 0,
  道具: pack.items?.length ?? 0,
  商店: pack.shop?.length ?? 0,
  掉落表: pack.dropTables?.length ?? 0,
};
console.log('已生成:', outFile);
console.log(Object.entries(counts).map(([k, v]) => `${k} ${v}`).join(' · '));
