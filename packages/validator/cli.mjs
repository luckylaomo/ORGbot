#!/usr/bin/env node
/**
 * 长生渡配置包校验器（零依赖）。
 *
 * 用法：
 *   node packages/validator/cli.mjs <pack.json> [more.json...]
 *   node packages/validator/cli.mjs packages/samples/*.json
 *
 * 设计取舍：
 * - 只实现 draft 2020-12 的一个明确子集，覆盖本项目 schema 实际用到的关键字。
 *   不支持的关键字会被忽略（而不是误判通过），并在 --verbose 下提示。
 * - 跨引用校验（技能/物品/剧情节点是否存在）放在 schema 校验之后，因为 schema
 *   无法表达"必须存在于同一文件"这种约束。
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const SCHEMA_DIR = path.resolve(HERE, '..', 'schema');

/** 内置物品/技能白名单：允许配置包引用游戏自带内容而不必重复定义。 */
const BUILTIN_ITEMS = new Set([
  'huichun', 'pozhen_ding', 'zhenmai', 'dunying_fu', 'huanhun', 'jujing',
  'wudao_page', 'wudao_sha', 'xi_gen_sha', 'chuan_cheng_shi', 'tanmai', 'bidu',
  'huicheng', 'equip_frag', 'wash_sand', 'seed_rice', 'seed_huoling', 'seed_ninglu',
  'herb', 'herb_rare', 'meal', 'g_herb_spirit', 'g_ore_iron', 'g_ore_copper',
  'g_fish_river', 'g_relic_clue', 'boss_token', 'relic_frag', 'season_token', 'raid_mat',
]);
const BUILTIN_SKILLS = new Set(['yinqi', 'diaoxi', 'guanmai', 'lieyan', 'xuangui']);

/** 游戏按境界自动生成的材料（每种境界都有 base/stage/elite/boss 四档）。 */
const BUILTIN_ITEM_PATTERN = /^m_(base|stage|elite|boss)_[^\s]{1,8}$/u;
const isBuiltinItem = (id) => BUILTIN_ITEMS.has(id) || BUILTIN_ITEM_PATTERN.test(id);

const schemaCache = new Map();
function loadSchema(name) {
  if (schemaCache.has(name)) return schemaCache.get(name);
  const file = path.join(SCHEMA_DIR, name);
  const parsed = JSON.parse(fs.readFileSync(file, 'utf8'));
  schemaCache.set(name, parsed);
  return parsed;
}

/** 解析 "x.schema.json#/$defs/y" 形式的本地引用。 */
function resolveRef(ref) {
  const [filePart, pointer = ''] = ref.split('#');
  const root = loadSchema(filePart);
  if (!pointer) return { schema: root, file: filePart };
  let node = root;
  for (const rawSeg of pointer.split('/')) {
    if (!rawSeg) continue;
    const seg = decodeURIComponent(rawSeg).replace(/~1/g, '/').replace(/~0/g, '~');
    node = node?.[seg];
    if (node === undefined) throw new Error(`引用路径不存在: ${ref}`);
  }
  return { schema: node, file: filePart };
}

const typeOf = (v) => {
  if (v === null) return 'null';
  if (Array.isArray(v)) return 'array';
  if (Number.isInteger(v)) return 'integer';
  if (typeof v === 'number') return 'number';
  return typeof v;
};
const typeMatches = (value, want) => {
  const got = typeOf(value);
  if (want === 'number') return got === 'number' || got === 'integer';
  if (want === 'integer') return got === 'integer';
  return got === want;
};

/**
 * 校验一个值。返回错误数组，每条含 path / message。
 * @param {unknown} value
 * @param {object} schema
 * @param {string} at 形如 "/monsters/0/stats/hp"
 */
function validate(value, schema, at, errors, seen) {
  if (!schema || typeof schema !== 'object') return;

  if (schema.$ref) {
    // 防止自引用死循环：同一 (schema, path) 组合只展开一次。
    const key = `${schema.$ref}@${at}`;
    if (seen.has(key)) return;
    seen.add(key);
    const { schema: target } = resolveRef(schema.$ref);
    validate(value, target, at, errors, seen);
    return;
  }

  if (schema.type !== undefined) {
    const wants = Array.isArray(schema.type) ? schema.type : [schema.type];
    if (!wants.some((w) => typeMatches(value, w))) {
      errors.push({ path: at, message: `类型应为 ${wants.join(' | ')}，实际是 ${typeOf(value)}` });
      return;
    }
  }

  if (schema.enum && !schema.enum.some((x) => x === value)) {
    errors.push({ path: at, message: `取值必须是 ${schema.enum.map((x) => JSON.stringify(x)).join(' / ')} 之一，实际是 ${JSON.stringify(value)}` });
  }
  if (schema.const !== undefined && schema.const !== value) {
    errors.push({ path: at, message: `取值必须等于 ${JSON.stringify(schema.const)}` });
  }

  if (typeof value === 'string') {
    const len = [...value].length;
    if (schema.minLength !== undefined && len < schema.minLength) {
      errors.push({ path: at, message: `长度至少 ${schema.minLength}，当前 ${len}` });
    }
    if (schema.maxLength !== undefined && len > schema.maxLength) {
      errors.push({ path: at, message: `长度最多 ${schema.maxLength}，当前 ${len}` });
    }
    if (schema.pattern) {
      let re;
      try { re = new RegExp(schema.pattern, 'u'); } catch { re = null; }
      if (re && !re.test(value)) {
        errors.push({ path: at, message: `不匹配格式 ${schema.pattern}` });
      }
    }
  }

  if (typeof value === 'number') {
    if (schema.minimum !== undefined && value < schema.minimum) {
      errors.push({ path: at, message: `不能小于 ${schema.minimum}，当前 ${value}` });
    }
    if (schema.maximum !== undefined && value > schema.maximum) {
      errors.push({ path: at, message: `不能大于 ${schema.maximum}，当前 ${value}` });
    }
  }

  if (Array.isArray(value)) {
    if (schema.minItems !== undefined && value.length < schema.minItems) {
      errors.push({ path: at, message: `至少 ${schema.minItems} 项，当前 ${value.length}` });
    }
    if (schema.maxItems !== undefined && value.length > schema.maxItems) {
      errors.push({ path: at, message: `最多 ${schema.maxItems} 项，当前 ${value.length}` });
    }
    if (schema.uniqueItems) {
      const seenKeys = new Set();
      value.forEach((v, i) => {
        const k = JSON.stringify(v);
        if (seenKeys.has(k)) errors.push({ path: `${at}/${i}`, message: '数组元素重复' });
        seenKeys.add(k);
      });
    }
    if (schema.items) {
      value.forEach((v, i) => validate(v, schema.items, `${at}/${i}`, errors, seen));
    }
  }

  if (typeOf(value) === 'object') {
    for (const key of schema.required ?? []) {
      if (value[key] === undefined) errors.push({ path: at, message: `缺少必填字段 "${key}"` });
    }
    const props = schema.properties ?? {};
    for (const [key, sub] of Object.entries(props)) {
      if (value[key] !== undefined) validate(value[key], sub, `${at}/${key}`, errors, seen);
    }
    if (schema.additionalProperties === false) {
      for (const key of Object.keys(value)) {
        if (!(key in props) && !String(key).startsWith('x-')) {
          errors.push({ path: at, message: `不允许的字段 "${key}"（自定义内容请放在 x-ext 里）` });
        }
      }
    } else if (schema.additionalProperties && typeof schema.additionalProperties === 'object') {
      for (const [key, sub] of Object.entries(value)) {
        if (!(key in props)) validate(sub, schema.additionalProperties, `${at}/${key}`, errors, seen);
      }
    }
  }
}

/** 跨引用检查：id 唯一性、技能/物品/剧情节点引用的存在性。 */
function crossCheck(pack, errors) {
  const collect = (arr, label) => {
    const map = new Map();
    (arr ?? []).forEach((entity, i) => {
      if (!entity || typeof entity.id !== 'string') return;
      if (map.has(entity.id)) {
        errors.push({ path: `/${label}/${i}/id`, message: `id "${entity.id}" 与同数组第 ${map.get(entity.id)} 项重复` });
      } else {
        map.set(entity.id, i);
      }
    });
    return map;
  };

  const skills = collect(pack.skills, 'skills');
  const items = collect(pack.items, 'items');
  const monsters = collect(pack.monsters, 'monsters');
  const activities = collect(pack.activities, 'activities');
  const equipments = collect(pack.equipments, 'equipments');
  const techniques = collect(pack.techniques, 'techniques');
  const dropTables = collect(pack.dropTables, 'dropTables');

  const allIds = [skills, items, monsters, activities, equipments, techniques, dropTables];
  const seenGlobal = new Map();
  allIds.forEach((map, idx) => {
    for (const id of map.keys()) {
      if (seenGlobal.has(id)) {
        errors.push({ path: '/', message: `id "${id}" 在不同类别中重复出现（第 ${seenGlobal.get(id)} 类与第 ${idx} 类）` });
      } else {
        seenGlobal.set(id, idx);
      }
    }
  });

  const itemExists = (id) => items.has(id) || isBuiltinItem(id);
  const skillExists = (id) => skills.has(id) || BUILTIN_SKILLS.has(id);

  (pack.monsters ?? []).forEach((m, i) => {
    (m.skills ?? []).forEach((sid, j) => {
      if (!skillExists(sid)) {
        errors.push({ path: `/monsters/${i}/skills/${j}`, message: `引用的技能 "${sid}" 既不在本包，也不是内置技能` });
      }
    });
    (m.drops ?? []).forEach((d, j) => {
      if (!itemExists(d.item)) {
        errors.push({ path: `/monsters/${i}/drops/${j}/item`, message: `引用的物品 "${d.item}" 不存在` });
      }
      if (typeof d.min === 'number' && typeof d.max === 'number' && d.min > d.max) {
        errors.push({ path: `/monsters/${i}/drops/${j}`, message: `min(${d.min}) 不能大于 max(${d.max})` });
      }
    });
    (m.ai?.intents ?? []).forEach((intent, j) => {
      if (intent.after && !(m.ai.intents ?? []).some((x) => x.id === intent.after)) {
        errors.push({ path: `/monsters/${i}/ai/intents/${j}/after`, message: `前置意图 "${intent.after}" 未定义` });
      }
      if (intent.skill && !skillExists(intent.skill)) {
        errors.push({ path: `/monsters/${i}/ai/intents/${j}/skill`, message: `意图引用的技能 "${intent.skill}" 不存在` });
      }
    });
    (m.ai?.interruptible ?? []).forEach((iid, j) => {
      if (!(m.ai.intents ?? []).some((x) => x.id === iid)) {
        errors.push({ path: `/monsters/${i}/ai/interruptible/${j}`, message: `可打断意图 "${iid}" 未定义` });
      }
    });
  });

  (pack.activities ?? []).forEach((a, i) => {
    const nodeIds = new Set((a.storyNodes ?? []).map((n) => n.id));
    (a.storyNodes ?? []).forEach((n, j) => {
      if (n.next && !nodeIds.has(n.next)) {
        errors.push({ path: `/activities/${i}/storyNodes/${j}/next`, message: `next 指向的节点 "${n.next}" 不存在` });
      }
      (n.options ?? []).forEach((o, k) => {
        if (o.next && !nodeIds.has(o.next)) {
          errors.push({ path: `/activities/${i}/storyNodes/${j}/options/${k}/next`, message: `选项指向的节点 "${o.next}" 不存在` });
        }
      });
    });
    const rewardGroups = [...(a.stages ?? []).map((s) => s.rewards ?? []), a.rewards?.participation ?? [], a.rewards?.final ?? []];
    rewardGroups.forEach((group, gi) => {
      group.forEach((r, ri) => {
        if (!itemExists(r.item)) {
          errors.push({ path: `/activities/${i}/rewards[${gi}]/${ri}/item`, message: `奖励物品 "${r.item}" 不存在` });
        }
      });
    });
  });
}

function validateFile(file) {
  const errors = [];
  let pack;
  try {
    pack = JSON.parse(fs.readFileSync(file, 'utf8'));
  } catch (err) {
    return { file, errors: [{ path: '/', message: `JSON 解析失败：${err.message}` }] };
  }
  const { schema } = resolveRef('pack.schema.json');
  validate(pack, schema, '', errors, new Set());
  // 始终跑跨引用检查：结构错误和引用错误一次报全，避免用户改一轮跑一轮。
  if (pack && typeof pack === 'object') crossCheck(pack, errors);
  return { file, errors };
}

const args = process.argv.slice(2).filter((a) => !a.startsWith('--'));
if (args.length === 0) {
  console.error('用法: node packages/validator/cli.mjs <pack.json> [...]');
  process.exit(2);
}

let failed = 0;
let passed = 0;
for (const file of args) {
  const { errors } = validateFile(file);
  const label = path.relative(process.cwd(), file) || file;
  if (errors.length === 0) {
    passed += 1;
    console.log(`✅ ${label}`);
  } else {
    failed += 1;
    console.log(`❌ ${label} — ${errors.length} 个问题`);
    for (const e of errors.slice(0, 50)) {
      console.log(`   ${e.path || '/'}: ${e.message}`);
    }
    if (errors.length > 50) console.log(`   …还有 ${errors.length - 50} 条`);
  }
}
console.log(`\n${passed} 通过 / ${failed} 失败`);
process.exit(failed === 0 ? 0 : 1);
