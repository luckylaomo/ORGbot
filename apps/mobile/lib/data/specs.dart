/// 各实体的字段定义（FieldSpec）。
///
/// 这里是"编辑界面长什么样"的唯一来源：改一个字段的范围、提示、分组，
/// 只改这里，所有相关界面自动跟着变。
///
/// 约定：
/// - section 名就是编辑器里折叠卡片的标题；
/// - 需要联动的字段用 visibleWhen（比如没开缩放就不显示基准境界）；
/// - id 类字段标 monospace，方便核对；
/// - 玩家很少改的参数放"高级"分区。
library;

import 'field_spec.dart';
import 'models.dart';

const List<FieldOption> qualityOptions = <FieldOption>[
  (value: '凡品', label: '凡品'),
  (value: '黄品', label: '黄品'),
  (value: '玄品', label: '玄品'),
  (value: '地品', label: '地品'),
  (value: '天品', label: '天品'),
  (value: '仙品', label: '仙品'),
  (value: '神品', label: '神品'),
  (value: '道品', label: '道品'),
  (value: '纪元', label: '纪元'),
];

const List<FieldOption> slotOptions = <FieldOption>[
  (value: 'weapon', label: '主武器'),
  (value: 'armor', label: '上衣'),
  (value: 'bracer', label: '护腕'),
  (value: 'boots', label: '鞋履'),
  (value: 'ring', label: '戒指'),
  (value: 'jade', label: '玉佩'),
  (value: 'amulet', label: '护身符'),
  (value: 'helmet', label: '头饰'),
  (value: 'pants', label: '下装'),
  (value: 'sub', label: '副器'),
  (value: 'artifact', label: '本命法宝'),
];

const List<FieldOption> affixOptions = <FieldOption>[
  (value: 'atk', label: '攻击'),
  (value: 'hp', label: '气血'),
  (value: 'def', label: '防御'),
  (value: 'spd', label: '速度'),
  (value: 'crit', label: '暴击'),
  (value: 'breakAtk', label: '破防'),
  (value: 'heal', label: '治疗'),
  (value: 'shield', label: '护盾'),
];

const List<FieldOption> schoolOptions = <FieldOption>[
  (value: '吐纳', label: '吐纳'),
  (value: '剑诀', label: '剑诀'),
  (value: '御火', label: '御火'),
  (value: '玄水', label: '玄水'),
  (value: '护阵', label: '护阵'),
  (value: '炼体', label: '炼体'),
  (value: '符箓', label: '符箓'),
];

const List<FieldOption> actOptions = <FieldOption>[
  (value: 'main', label: '主行动'),
  (value: 'support', label: '支援行动'),
  (value: 'passive', label: '被动'),
];

const List<FieldOption> targetOptions = <FieldOption>[
  (value: 'enemy', label: '敌方单体'),
  (value: 'self', label: '自身'),
  (value: 'team', label: '我方全体'),
];

const List<FieldOption> itemCategoryOptions = <FieldOption>[
  (value: 'material', label: '材料'),
  (value: 'consumable', label: '消耗品'),
  (value: 'battle', label: '战斗道具'),
  (value: 'explore', label: '探索道具'),
  (value: 'cultivate', label: '修炼道具'),
  (value: 'cosmetic', label: '外观'),
];

const List<FieldOption> useInOptions = <FieldOption>[
  (value: 'battle', label: '战斗中'),
  (value: 'field', label: '场景中'),
  (value: 'craft', label: '制作时'),
  (value: 'none', label: '不可使用'),
];

const List<FieldOption> tierOptions = <FieldOption>[
  (value: 'normal', label: '普通'),
  (value: 'elite', label: '精英'),
  (value: 'boss', label: '首领'),
  (value: 'shura', label: '修罗'),
];

const List<FieldOption> currencyOptions = <FieldOption>[
  (value: 'stones', label: '灵石'),
  (value: 'honor', label: '功勋'),
  (value: 'season', label: '季节点'),
  (value: 'frag', label: '碎片'),
];

const List<FieldOption> periodOptions = <FieldOption>[
  (value: 'none', label: '不限购'),
  (value: 'daily', label: '每日'),
  (value: 'weekly', label: '每周'),
  (value: 'monthly', label: '每月'),
];

// ---------------------------------------------------------------------------
// 装备
// ---------------------------------------------------------------------------

List<FieldSpec<Equipment>> equipmentSpecs() => <FieldSpec<Equipment>>[
      FieldSpec<Equipment>(
        label: '名称',
        kind: FieldKind.text,
        section: '基础',
        read: (e) => e.name,
        write: (e, v) => e.name = v as String,
        hint: '玩家看到的',
      ),
      FieldSpec<Equipment>(
        label: 'id',
        kind: FieldKind.text,
        section: '基础',
        monospace: true,
        read: (e) => e.id,
        write: (e, v) => e.id = (v as String).trim(),
        hint: '小写字母开头，发布后别改',
      ),
      FieldSpec<Equipment>(
        label: '品级',
        kind: FieldKind.choice,
        section: '基础',
        options: qualityOptions,
        read: (e) => e.quality,
        write: (e, v) => e.quality = v as String,
      ),
      FieldSpec<Equipment>(
        label: '部位',
        kind: FieldKind.choice,
        section: '基础',
        options: slotOptions,
        read: (e) => e.slot,
        write: (e, v) => e.slot = v as String,
      ),
      FieldSpec<Equipment>(
        label: '描述',
        kind: FieldKind.longText,
        section: '基础',
        read: (e) => e.description,
        write: (e, v) => e.description = v as String,
      ),
      FieldSpec<Equipment>(
        label: '攻击加成',
        kind: FieldKind.integer,
        section: '属性加成',
        min: 0,
        max: 10000,
        hint: '基点，300 = 3%',
        read: (e) => e.bonus['atk'] ?? 0,
        write: (e, v) => _setBonus(e.bonus, 'atk', v),
      ),
      FieldSpec<Equipment>(
        label: '气血加成',
        kind: FieldKind.integer,
        section: '属性加成',
        min: 0,
        max: 10000,
        read: (e) => e.bonus['hp'] ?? 0,
        write: (e, v) => _setBonus(e.bonus, 'hp', v),
      ),
      FieldSpec<Equipment>(
        label: '防御加成',
        kind: FieldKind.integer,
        section: '属性加成',
        min: 0,
        max: 10000,
        read: (e) => e.bonus['def'] ?? 0,
        write: (e, v) => _setBonus(e.bonus, 'def', v),
      ),
      FieldSpec<Equipment>(
        label: '暴击加成',
        kind: FieldKind.integer,
        section: '属性加成',
        min: 0,
        max: 10000,
        read: (e) => e.bonus['crit'] ?? 0,
        write: (e, v) => _setBonus(e.bonus, 'crit', v),
      ),
      FieldSpec<Equipment>(
        label: '可洗词条',
        kind: FieldKind.multiChoice,
        section: '词条与强化',
        options: affixOptions,
        read: (e) => e.affixPool,
        write: (e, v) => e.affixPool = (v as List).cast<String>(),
      ),
      FieldSpec<Equipment>(
        label: '强化上限',
        kind: FieldKind.integer,
        section: '词条与强化',
        min: 0,
        max: 10,
        read: (e) => e.maxEnhance,
        write: (e, v) => e.maxEnhance = v as int,
      ),
      FieldSpec<Equipment>(
        label: '境界需求',
        kind: FieldKind.integer,
        section: '词条与强化',
        min: 1,
        max: 31,
        hint: '1-31',
        read: (e) => e.realmMin,
        write: (e, v) => e.realmMin = v as int,
      ),
      FieldSpec<Equipment>(
        label: '来源说明',
        kind: FieldKind.text,
        section: '高级',
        read: (e) => e.source,
        write: (e, v) => e.source = v as String,
        hint: '如「烬河守卫掉落」',
      ),
    ];

void _setBonus(Map<String, int> map, String key, Object? v) {
  final n = v as int;
  if (n == 0) {
    map.remove(key);
  } else {
    map[key] = n;
  }
}

// ---------------------------------------------------------------------------
// 功法
// ---------------------------------------------------------------------------

List<FieldSpec<Technique>> techniqueSpecs() => <FieldSpec<Technique>>[
      FieldSpec<Technique>(
        label: '名称',
        kind: FieldKind.text,
        section: '基础',
        read: (t) => t.name,
        write: (t, v) => t.name = v as String,
      ),
      FieldSpec<Technique>(
        label: 'id',
        kind: FieldKind.text,
        section: '基础',
        monospace: true,
        read: (t) => t.id,
        write: (t, v) => t.id = (v as String).trim(),
      ),
      FieldSpec<Technique>(
        label: '品级',
        kind: FieldKind.choice,
        section: '基础',
        options: qualityOptions,
        read: (t) => t.quality,
        write: (t, v) => t.quality = v as String,
      ),
      FieldSpec<Technique>(
        label: '流派',
        kind: FieldKind.choice,
        section: '基础',
        options: schoolOptions,
        read: (t) => t.school,
        write: (t, v) => t.school = v as String,
      ),
      FieldSpec<Technique>(
        label: '描述',
        kind: FieldKind.longText,
        section: '基础',
        read: (t) => t.description,
        write: (t, v) => t.description = v as String,
      ),
      FieldSpec<Technique>(
        label: '阶数上限',
        kind: FieldKind.integer,
        section: '修炼',
        min: 1,
        max: 9,
        read: (t) => t.rankMax,
        write: (t, v) => t.rankMax = v as int,
      ),
      FieldSpec<Technique>(
        label: '攻击加成',
        kind: FieldKind.integer,
        section: '常驻加成',
        min: 0,
        max: 5000,
        hint: '基点，300 = 3%',
        read: (t) => t.passive['atkPct'] ?? 0,
        write: (t, v) => _setBonus(t.passive, 'atkPct', v),
      ),
      FieldSpec<Technique>(
        label: '气血加成',
        kind: FieldKind.integer,
        section: '常驻加成',
        min: 0,
        max: 5000,
        read: (t) => t.passive['hpPct'] ?? 0,
        write: (t, v) => _setBonus(t.passive, 'hpPct', v),
      ),
      FieldSpec<Technique>(
        label: '防御加成',
        kind: FieldKind.integer,
        section: '常驻加成',
        min: 0,
        max: 5000,
        read: (t) => t.passive['defPct'] ?? 0,
        write: (t, v) => _setBonus(t.passive, 'defPct', v),
      ),
      FieldSpec<Technique>(
        label: '灵力上限加成',
        kind: FieldKind.integer,
        section: '常驻加成',
        min: 0,
        max: 5,
        read: (t) => t.passive['mpBonus'] ?? 0,
        write: (t, v) => _setBonus(t.passive, 'mpBonus', v),
      ),
      FieldSpec<Technique>(
        label: '满阶解锁技能',
        kind: FieldKind.text,
        section: '高级',
        monospace: true,
        read: (t) => t.unlocksSkill,
        write: (t, v) => t.unlocksSkill = (v as String).trim(),
        hint: '技能 id，可留空',
      ),
      FieldSpec<Technique>(
        label: '来源说明',
        kind: FieldKind.text,
        section: '高级',
        read: (t) => t.source,
        write: (t, v) => t.source = v as String,
      ),
    ];

// ---------------------------------------------------------------------------
// 技能
// ---------------------------------------------------------------------------

List<FieldSpec<Skill>> skillSpecs() => <FieldSpec<Skill>>[
      FieldSpec<Skill>(
        label: '名称',
        kind: FieldKind.text,
        section: '基础',
        read: (s) => s.name,
        write: (s, v) => s.name = v as String,
      ),
      FieldSpec<Skill>(
        label: 'id',
        kind: FieldKind.text,
        section: '基础',
        monospace: true,
        read: (s) => s.id,
        write: (s, v) => s.id = (v as String).trim(),
      ),
      FieldSpec<Skill>(
        label: '品级',
        kind: FieldKind.choice,
        section: '基础',
        options: qualityOptions,
        read: (s) => s.quality,
        write: (s, v) => s.quality = v as String,
      ),
      FieldSpec<Skill>(
        label: '类型',
        kind: FieldKind.choice,
        section: '基础',
        options: actOptions,
        read: (s) => s.act,
        write: (s, v) => s.act = v as String,
      ),
      FieldSpec<Skill>(
        label: '目标',
        kind: FieldKind.choice,
        section: '基础',
        options: targetOptions,
        read: (s) => s.target,
        write: (s, v) => s.target = v as String,
      ),
      FieldSpec<Skill>(
        label: '描述',
        kind: FieldKind.longText,
        section: '基础',
        read: (s) => s.description,
        write: (s, v) => s.description = v as String,
      ),
      FieldSpec<Skill>(
        label: '灵力消耗',
        kind: FieldKind.integer,
        section: '数值',
        min: 0,
        max: 10,
        read: (s) => s.cost,
        write: (s, v) => s.cost = v as int,
      ),
      FieldSpec<Skill>(
        label: '冷却回合',
        kind: FieldKind.integer,
        section: '数值',
        min: 0,
        max: 20,
        read: (s) => s.cd,
        write: (s, v) => s.cd = v as int,
      ),
      FieldSpec<Skill>(
        label: '伤害系数',
        kind: FieldKind.decimal,
        section: '数值',
        min: 0,
        max: 1000,
        hint: '0 表示不造成伤害',
        read: (s) => s.dmg,
        write: (s, v) => s.dmg = v as double,
      ),
      FieldSpec<Skill>(
        label: '护盾',
        kind: FieldKind.decimal,
        section: '附加效果',
        min: 0,
        max: 1000,
        read: (s) => s.effect.shield,
        write: (s, v) => s.effect.shield = v as double,
      ),
      FieldSpec<Skill>(
        label: '治疗',
        kind: FieldKind.decimal,
        section: '附加效果',
        min: 0,
        max: 1000,
        read: (s) => s.effect.heal,
        write: (s, v) => s.effect.heal = v as double,
      ),
      FieldSpec<Skill>(
        label: '破防积累',
        kind: FieldKind.decimal,
        section: '附加效果',
        min: 0,
        max: 100,
        read: (s) => s.effect.breakPrep,
        write: (s, v) => s.effect.breakPrep = v as double,
      ),
      FieldSpec<Skill>(
        label: '可打断敌方',
        kind: FieldKind.toggle,
        section: '附加效果',
        read: (s) => s.effect.interrupt,
        write: (s, v) => s.effect.interrupt = v as bool,
      ),
      FieldSpec<Skill>(
        label: '可脱离战斗',
        kind: FieldKind.toggle,
        section: '附加效果',
        read: (s) => s.effect.flee,
        write: (s, v) => s.effect.flee = v as bool,
      ),
    ];

// ---------------------------------------------------------------------------
// 道具
// ---------------------------------------------------------------------------

List<FieldSpec<GameItem>> itemSpecs() => <FieldSpec<GameItem>>[
      FieldSpec<GameItem>(
        label: '名称',
        kind: FieldKind.text,
        section: '基础',
        read: (i) => i.name,
        write: (i, v) => i.name = v as String,
      ),
      FieldSpec<GameItem>(
        label: 'id',
        kind: FieldKind.text,
        section: '基础',
        monospace: true,
        read: (i) => i.id,
        write: (i, v) => i.id = (v as String).trim(),
      ),
      FieldSpec<GameItem>(
        label: '分类',
        kind: FieldKind.choice,
        section: '基础',
        options: itemCategoryOptions,
        read: (i) => i.category,
        write: (i, v) => i.category = v as String,
      ),
      FieldSpec<GameItem>(
        label: '品级',
        kind: FieldKind.choice,
        section: '基础',
        options: qualityOptions,
        read: (i) => i.quality,
        write: (i, v) => i.quality = v as String,
      ),
      FieldSpec<GameItem>(
        label: '描述',
        kind: FieldKind.longText,
        section: '基础',
        read: (i) => i.description,
        write: (i, v) => i.description = v as String,
      ),
      FieldSpec<GameItem>(
        label: '堆叠上限',
        kind: FieldKind.integer,
        section: '规则',
        min: 1,
        max: 99999,
        read: (i) => i.stackMax,
        write: (i, v) => i.stackMax = v as int,
      ),
      FieldSpec<GameItem>(
        label: '绑定不可交易',
        kind: FieldKind.toggle,
        section: '规则',
        read: (i) => i.bind,
        write: (i, v) => i.bind = v as bool,
      ),
      FieldSpec<GameItem>(
        label: '可用场景',
        kind: FieldKind.multiChoice,
        section: '规则',
        options: useInOptions,
        read: (i) => i.useIn,
        write: (i, v) => i.useIn = (v as List).cast<String>(),
      ),
      FieldSpec<GameItem>(
        label: '恢复气血 %',
        kind: FieldKind.decimal,
        section: '使用效果',
        min: 0,
        max: 100,
        read: (i) => i.effect.healPct,
        write: (i, v) => i.effect.healPct = v as double,
      ),
      FieldSpec<GameItem>(
        label: '获得修为 %',
        kind: FieldKind.decimal,
        section: '使用效果',
        min: 0,
        max: 100,
        read: (i) => i.effect.expPct,
        write: (i, v) => i.effect.expPct = v as double,
      ),
      FieldSpec<GameItem>(
        label: '恢复体力',
        kind: FieldKind.integer,
        section: '使用效果',
        min: 0,
        max: 200,
        read: (i) => i.effect.stamina,
        write: (i, v) => i.effect.stamina = v as int,
      ),
      FieldSpec<GameItem>(
        label: '破防积累',
        kind: FieldKind.decimal,
        section: '使用效果',
        min: 0,
        max: 100,
        read: (i) => i.effect.breakPrep,
        write: (i, v) => i.effect.breakPrep = v as double,
      ),
      FieldSpec<GameItem>(
        label: '复活回复 %',
        kind: FieldKind.decimal,
        section: '使用效果',
        min: 0,
        max: 100,
        read: (i) => i.effect.revive,
        write: (i, v) => i.effect.revive = v as double,
      ),
      FieldSpec<GameItem>(
        label: '可脱离战斗',
        kind: FieldKind.toggle,
        section: '使用效果',
        read: (i) => i.effect.flee,
        write: (i, v) => i.effect.flee = v as bool,
      ),
    ];

// ---------------------------------------------------------------------------
// 境界（系统配置）
// ---------------------------------------------------------------------------

List<FieldSpec<RealmDef>> realmSpecs() => <FieldSpec<RealmDef>>[
      FieldSpec<RealmDef>(
        label: '境界序号',
        kind: FieldKind.integer,
        section: '基础',
        min: 1,
        max: 31,
        read: (r) => r.realm,
        write: (r, v) => r.realm = v as int,
      ),
      FieldSpec<RealmDef>(
        label: '境界名',
        kind: FieldKind.text,
        section: '基础',
        read: (r) => r.name,
        write: (r, v) => r.name = v as String,
        hint: '如「引气」',
      ),
      FieldSpec<RealmDef>(
        label: '升级所需修为',
        kind: FieldKind.text,
        section: '基础',
        monospace: true,
        read: (r) => r.expNeed,
        write: (r, v) => r.expNeed = (v as String).trim(),
        hint: '大整数，用字符串存',
        help: '超过 2^53 的整数必须用字符串，否则 JSON 解析会丢精度。',
      ),
      FieldSpec<RealmDef>(
        label: '基础气血',
        kind: FieldKind.integer,
        section: '属性',
        min: 1,
        max: 1000000000,
        read: (r) => r.hpBase,
        write: (r, v) => r.hpBase = v as int,
      ),
      FieldSpec<RealmDef>(
        label: '基础攻击',
        kind: FieldKind.integer,
        section: '属性',
        min: 0,
        max: 1000000000,
        read: (r) => r.atkBase,
        write: (r, v) => r.atkBase = v as int,
      ),
      FieldSpec<RealmDef>(
        label: '基础防御',
        kind: FieldKind.integer,
        section: '属性',
        min: 0,
        max: 1000000000,
        read: (r) => r.defBase,
        write: (r, v) => r.defBase = v as int,
      ),
      FieldSpec<RealmDef>(
        label: '突破成功率 %',
        kind: FieldKind.integer,
        section: '突破',
        min: 0,
        max: 100,
        read: (r) => r.breakthroughPct,
        write: (r, v) => r.breakthroughPct = v as int,
      ),
      FieldSpec<RealmDef>(
        label: '解锁内容',
        kind: FieldKind.text,
        section: '突破',
        read: (r) => r.unlock,
        write: (r, v) => r.unlock = v as String,
        hint: '如「开启秘境」',
      ),
    ];

// ---------------------------------------------------------------------------
// 商店（系统配置）
// ---------------------------------------------------------------------------

List<FieldSpec<ShopEntry>> shopSpecs() => <FieldSpec<ShopEntry>>[
      FieldSpec<ShopEntry>(
        label: '展示名',
        kind: FieldKind.text,
        section: '基础',
        read: (s) => s.name,
        write: (s, v) => s.name = v as String,
      ),
      FieldSpec<ShopEntry>(
        label: '商品 id',
        kind: FieldKind.text,
        section: '基础',
        monospace: true,
        read: (s) => s.id,
        write: (s, v) => s.id = (v as String).trim(),
      ),
      FieldSpec<ShopEntry>(
        label: '发放物品',
        kind: FieldKind.text,
        section: '基础',
        monospace: true,
        read: (s) => s.item,
        write: (s, v) => s.item = (v as String).trim(),
        hint: '内置或本包物品 id',
      ),
      FieldSpec<ShopEntry>(
        label: '价格',
        kind: FieldKind.integer,
        section: '交易',
        min: 0,
        max: 10000000,
        read: (s) => s.price,
        write: (s, v) => s.price = v as int,
      ),
      FieldSpec<ShopEntry>(
        label: '货币',
        kind: FieldKind.choice,
        section: '交易',
        options: currencyOptions,
        read: (s) => s.currency,
        write: (s, v) => s.currency = v as String,
      ),
      FieldSpec<ShopEntry>(
        label: '限购周期',
        kind: FieldKind.choice,
        section: '交易',
        options: periodOptions,
        read: (s) => s.period,
        write: (s, v) => s.period = v as String,
      ),
      FieldSpec<ShopEntry>(
        label: '每周期限购',
        kind: FieldKind.integer,
        section: '交易',
        min: 0,
        max: 999,
        hint: '0 表示不限',
        read: (s) => s.periodLimit,
        write: (s, v) => s.periodLimit = v as int,
      ),
      FieldSpec<ShopEntry>(
        label: '备注',
        kind: FieldKind.text,
        section: '高级',
        read: (s) => s.note,
        write: (s, v) => s.note = v as String,
      ),
    ];

// ---------------------------------------------------------------------------
// 掉落条目（子表单，在怪物编辑器里用）
// ---------------------------------------------------------------------------

List<FieldSpec<DropEntry>> dropSpecs() => <FieldSpec<DropEntry>>[
      FieldSpec<DropEntry>(
        label: '物品 id',
        kind: FieldKind.text,
        section: '掉落',
        monospace: true,
        read: (d) => d.item,
        write: (d, v) => d.item = (v as String).trim(),
        hint: '如 m_base_引息 / equip_frag',
      ),
      FieldSpec<DropEntry>(
        label: '最小数量',
        kind: FieldKind.integer,
        section: '掉落',
        min: 0,
        max: 9999,
        read: (d) => d.min,
        write: (d, v) => d.min = v as int,
      ),
      FieldSpec<DropEntry>(
        label: '最大数量',
        kind: FieldKind.integer,
        section: '掉落',
        min: 0,
        max: 9999,
        read: (d) => d.max,
        write: (d, v) => d.max = v as int,
      ),
      FieldSpec<DropEntry>(
        label: '掉落概率 %',
        kind: FieldKind.decimal,
        section: '掉落',
        min: 0,
        max: 100,
        read: (d) => d.chance,
        write: (d, v) => d.chance = v as double,
      ),
      FieldSpec<DropEntry>(
        label: '保底次数',
        kind: FieldKind.integer,
        section: '高级',
        min: 0,
        max: 999,
        hint: '0 表示无保底',
        read: (d) => d.pity,
        write: (d, v) => d.pity = v as int,
      ),
      FieldSpec<DropEntry>(
        label: '备注',
        kind: FieldKind.text,
        section: '高级',
        read: (d) => d.note,
        write: (d, v) => d.note = v as String,
      ),
    ];

// ---------------------------------------------------------------------------
// 奖励条目（活动编辑器里用）
// ---------------------------------------------------------------------------

List<FieldSpec<RewardEntry>> rewardSpecs() => <FieldSpec<RewardEntry>>[
      FieldSpec<RewardEntry>(
        label: '物品 id',
        kind: FieldKind.text,
        section: '奖励',
        monospace: true,
        read: (r) => r.item,
        write: (r, v) => r.item = (v as String).trim(),
      ),
      FieldSpec<RewardEntry>(
        label: '数量',
        kind: FieldKind.integer,
        section: '奖励',
        min: 1,
        max: 99999,
        read: (r) => r.amount,
        write: (r, v) => r.amount = v as int,
      ),
      FieldSpec<RewardEntry>(
        label: '备注',
        kind: FieldKind.text,
        section: '高级',
        read: (r) => r.note,
        write: (r, v) => r.note = v as String,
      ),
    ];
