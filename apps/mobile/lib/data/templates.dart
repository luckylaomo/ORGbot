/// 内置模板库。
///
/// 玩家第一次打开 APP 时不该看到空白页。这里提供一批可直接用的起点，
/// 每个模板是一个完整、校验通过的配置包，点一下复制成自己的包。
///
/// 模板刻意做得"小而有代表性"：够看清结构，又不会大到难以修改。
library;

import 'dart:convert';

import 'models.dart';

/// 模板元信息 + 生成函数。
class PackTemplate {
  final String id;
  final String name;
  final String summary;
  final String category;
  final List<String> highlights;
  final Pack Function() build;

  const PackTemplate({
    required this.id,
    required this.name,
    required this.summary,
    required this.category,
    required this.highlights,
    required this.build,
  });
}

/// 全部模板。
final List<PackTemplate> kTemplates = <PackTemplate>[
  PackTemplate(
    id: 'tpl.realm.standard',
    name: '境界体系 · 标准曲线',
    summary: '31 境 × 9 阶的修为曲线与突破门槛，可直接调数值',
    category: '系统配置',
    highlights: <String>['31 个境界', '修为曲线', '突破成功率'],
    build: _buildRealmTemplate,
  ),
  PackTemplate(
    id: 'tpl.monster.trio',
    name: '怪物图鉴 · 三档样板',
    summary: '普通、精英、首领各一只，含技能、意图链与掉落',
    category: '怪物',
    highlights: <String>['3 只怪物', '意图链', '掉落保底'],
    build: _buildMonsterTemplate,
  ),
  PackTemplate(
    id: 'tpl.equip.set',
    name: '装备套装 · 六件套',
    summary: '武器、上衣、护腕、鞋履、戒指、玉佩，带词条池',
    category: '装备',
    highlights: <String>['6 件装备', '词条池', '强化上限'],
    build: _buildEquipmentTemplate,
  ),
  PackTemplate(
    id: 'tpl.technique.seven',
    name: '功法流派 · 七派',
    summary: '吐纳、剑诀、御火、玄水、护阵、炼体、符箓各一',
    category: '功法',
    highlights: <String>['7 部功法', '常驻加成', '满阶解锁'],
    build: _buildTechniqueTemplate,
  ),
  PackTemplate(
    id: 'tpl.skill.basic',
    name: '技能卡组 · 基础套',
    summary: '主行动、支援、被动三类，含护盾治疗破防',
    category: '技能',
    highlights: <String>['6 个技能', '三类行动', '附加效果'],
    build: _buildSkillTemplate,
  ),
  PackTemplate(
    id: 'tpl.activity.festival',
    name: '活动模板 · 三阶段',
    summary: '带时间窗、触发条件、阶段奖励与剧情分支',
    category: '活动',
    highlights: <String>['3 阶段', '剧情分支', '参与奖'],
    build: _buildActivityTemplate,
  ),
  PackTemplate(
    id: 'tpl.shop.basic',
    name: '商店定价 · 基础货架',
    summary: '材料、丹药、碎片三类商品，含周期限购',
    category: '系统配置',
    highlights: <String>['6 件商品', '周期限购', '多货币'],
    build: _buildShopTemplate,
  ),
  PackTemplate(
    id: 'tpl.empty',
    name: '空白配置包',
    summary: '什么都不带，从零开始',
    category: '空白',
    highlights: <String>['空包'],
    build: () => Pack(manifest: PackManifest(id: 'local.pack.blank', name: '空白配置包', version: '0.1.0')),
  ),
];

// ---------------------------------------------------------------------------
// 模板构造
// ---------------------------------------------------------------------------

Pack _manifest(String id, String name, String desc, List<String> tags) => Pack(
      manifest: PackManifest(
        id: id,
        name: name,
        version: '1.0.0',
        author: 'template',
        description: desc,
        license: 'MIT',
        tags: tags,
      ),
    );

/// 31 境名称，按修真常见序列。
const List<String> _realmNames = <String>[
  '引气', '凝气', '筑基', '开光', '胎息', '辟谷', '金丹', '元婴', '化神', '炼虚',
  '合体', '大乘', '渡劫', '散仙', '地仙', '天仙', '玄仙', '金仙', '太乙', '大罗',
  '混元', '造化', '永恒', '不朽', '无漏', '无相', '无量', '无极', '太初', '混沌', '合道',
];

Pack _buildRealmTemplate() {
  final pack = _manifest(
    'tpl.realm.standard',
    '境界体系 · 标准曲线',
    '31 境修为曲线，每境 9 阶。修为需求按 1.55 倍递增，突破成功率逐境下降。',
    <String>['模板', '境界'],
  );
  var exp = BigInt.from(1200);
  for (var i = 1; i <= 31; i++) {
    pack.realms.add(RealmDef(
      realm: i,
      name: _realmNames[i - 1],
      expNeed: exp.toString(),
      hpBase: 100 + i * 45,
      atkBase: 10 + i * 6,
      defBase: 5 + i * 4,
      breakthroughPct: i <= 6 ? 100 : (100 - (i - 6) * 3).clamp(40, 100),
      unlock: i == 4
          ? '开启秘境'
          : i == 7
              ? '开启宗门'
              : i == 10
                  ? '开启团本'
                  : '',
    ));
    exp = exp * BigInt.from(155) ~/ BigInt.from(100);
  }
  return pack;
}

Pack _buildMonsterTemplate() {
  final pack = _manifest(
    'tpl.monster.trio',
    '怪物图鉴 · 三档样板',
    '三只可直接用的怪物，展示普通/精英/首领的数值梯度、意图链与掉落保底。',
    <String>['模板', '怪物'],
  );

  pack.skills.addAll(<Skill>[
    Skill(id: 'tpl_strike', name: '裂石击', description: '朴实的正面一击。', quality: '黄品', cost: 0, dmg: 110),
    Skill(id: 'tpl_guard', name: '铁壁', description: '举盾格挡，获得护盾。', quality: '黄品', cost: 1, cd: 2, effect: SkillEffect(shield: 60), target: 'self'),
    Skill(id: 'tpl_roar', name: '震慑', description: '怒吼打断敌方蓄力。', quality: '玄品', cost: 1, cd: 3, effect: SkillEffect(interrupt: true, breakPrep: 20)),
    Skill(id: 'tpl_heal', name: '回元', description: '恢复自身气血。', quality: '玄品', cost: 1, cd: 3, effect: SkillEffect(heal: 150), target: 'self'),
  ]);

  pack.items.addAll(<GameItem>[
    GameItem(id: 'tpl_hide', name: '兽皮', description: '常见的制甲材料。', category: 'material', quality: '凡品', stackMax: 999, useIn: <String>['craft']),
    GameItem(id: 'tpl_core', name: '妖核', description: '妖兽体内凝结的灵核。', category: 'material', quality: '玄品', stackMax: 99, useIn: <String>['craft']),
  ]);

  pack.monsters.addAll(<Monster>[
    Monster(
      id: 'tpl_wolf',
      name: '灰背狼',
      description: '成群出没的低阶妖兽。',
      tier: 'normal',
      stats: Stats(hp: 320, atk: 42, def: 18, spd: 62),
      skills: <String>['tpl_strike'],
      ai: AiSpec(
        telegraph: true,
        intents: <AiIntent>[
          AiIntent(id: 'bite', label: '撕咬', skill: 'tpl_strike', weight: 5, text: '它压低了身体。'),
        ],
      ),
      drops: <DropEntry>[
        DropEntry(item: 'tpl_hide', min: 1, max: 2, chance: 100),
        DropEntry(item: 'equip_frag', min: 1, max: 1, chance: 25, pity: 8),
      ],
      spawn: Spawn(scene: '荒野', intervalMinutes: 30, dailyLimit: 10),
    ),
    Monster(
      id: 'tpl_ironback',
      name: '铁背熊',
      description: '皮糙肉厚，善用格挡拖垮对手。',
      tier: 'elite',
      stats: Stats(hp: 1600, atk: 120, def: 90, spd: 38),
      skills: <String>['tpl_strike', 'tpl_guard'],
      ai: AiSpec(
        telegraph: true,
        interruptible: <String>['charge'],
        intents: <AiIntent>[
          AiIntent(id: 'swipe', label: '横扫', skill: 'tpl_strike', weight: 5, text: '它抬起了前掌。'),
          AiIntent(id: 'charge', label: '蓄力', skill: 'tpl_strike', weight: 2, when: 'turn % 4 == 0', text: '它在积攒力气。'),
          AiIntent(id: 'smash', label: '重砸', skill: 'tpl_strike', weight: 6, after: 'charge', text: '蓄满的一击。'),
          AiIntent(id: 'brace', label: '格挡', skill: 'tpl_guard', weight: 3, when: 'hpPct < 60', text: '它缩起了身体。'),
        ],
      ),
      drops: <DropEntry>[
        DropEntry(item: 'tpl_hide', min: 2, max: 4, chance: 100),
        DropEntry(item: 'tpl_core', min: 1, max: 1, chance: 45, pity: 5),
        DropEntry(item: 'equip_frag', min: 1, max: 2, chance: 60),
      ],
      spawn: Spawn(scene: '铁背岭', intervalMinutes: 120, dailyLimit: 5),
    ),
    Monster(
      id: 'tpl_warden',
      name: '守墓人',
      description: '守着无名古墓的沉默存在，会自我治疗。',
      tier: 'boss',
      stats: Stats(hp: 9800, atk: 380, def: 260, spd: 70),
      scaling: Scaling(mode: 'realm', base: 5, perStage: 0.06),
      skills: <String>['tpl_strike', 'tpl_roar', 'tpl_heal'],
      ai: AiSpec(
        telegraph: true,
        interruptible: <String>['gather'],
        intents: <AiIntent>[
          AiIntent(id: 'cleave', label: '横斩', skill: 'tpl_strike', weight: 5, text: '刀锋横过。'),
          AiIntent(id: 'gather', label: '聚气', skill: 'tpl_heal', weight: 2, when: 'turn % 5 == 0', text: '它在聚集灵气。'),
          AiIntent(id: 'mend', label: '自愈', skill: 'tpl_heal', weight: 4, after: 'gather', when: 'hpPct < 70', text: '伤口在合拢。'),
          AiIntent(id: 'shout', label: '怒吼', skill: 'tpl_roar', weight: 3, when: 'hpPct < 40', text: '它发出了怒吼。'),
        ],
      ),
      drops: <DropEntry>[
        DropEntry(item: 'tpl_core', min: 2, max: 3, chance: 100),
        DropEntry(item: 'equip_frag', min: 2, max: 4, chance: 100),
        DropEntry(item: 'm_stage_引息', min: 3, max: 6, chance: 100),
      ],
      spawn: Spawn(scene: '无名古墓', intervalMinutes: 360, dailyLimit: 2),
    ),
  ]);
  return pack;
}

Pack _buildEquipmentTemplate() {
  final pack = _manifest(
    'tpl.equip.set',
    '装备套装 · 六件套',
    '一套完整的六件装备，展示部位、品级、加成基点与词条池的配法。',
    <String>['模板', '装备'],
  );

  void add(String id, String name, String slot, String quality, Map<String, int> bonus, List<String> pool, int enhance, int realm, String desc) {
    pack.equipments.add(Equipment(
      id: id,
      name: name,
      description: desc,
      quality: quality,
      slot: slot,
      bonus: bonus,
      affixPool: pool,
      maxEnhance: enhance,
      realmMin: realm,
      source: '模板',
    ));
  }

  add('tpl_sword', '青锋剑', 'weapon', '玄品', <String, int>{'atk': 420, 'crit': 150}, <String>['atk', 'crit', 'breakAtk'], 5, 3, '剑身泛着淡淡青光。');
  add('tpl_robe', '云纹道袍', 'armor', '玄品', <String, int>{'hp': 700, 'def': 260}, <String>['hp', 'def', 'shield'], 5, 3, '袍角绣着看不清的云纹。');
  add('tpl_bracer', '玄铁护腕', 'bracer', '黄品', <String, int>{'def': 180}, <String>['def', 'hp'], 3, 1, '沉甸甸的护腕。');
  add('tpl_boots', '踏云靴', 'boots', '黄品', <String, int>{'spd': 120}, <String>['spd', 'def'], 3, 1, '踩上去几乎没有声音。');
  add('tpl_ring', '聚灵戒', 'ring', '地品', <String, int>{'atk': 300, 'heal': 200}, <String>['atk', 'heal', 'crit'], 7, 8, '戒面嵌着一颗暗色灵石。');
  add('tpl_jade', '护心玉佩', 'jade', '地品', <String, int>{'hp': 900, 'shield': 250}, <String>['hp', 'shield', 'def'], 7, 8, '贴身佩戴，微微发暖。');

  return pack;
}

Pack _buildTechniqueTemplate() {
  final pack = _manifest(
    'tpl.technique.seven',
    '功法流派 · 七派',
    '七个流派各一部代表功法，展示常驻加成与满阶解锁的写法。',
    <String>['模板', '功法'],
  );

  void add(String id, String name, String school, String quality, int atk, int hp, int def, int mp, int rank) {
    pack.techniques.add(Technique(
      id: id,
      name: name,
      description: '$school一脉的基础功法。',
      quality: quality,
      school: school,
      rankMax: rank,
      passive: <String, int>{
        if (atk != 0) 'atkPct': atk,
        if (hp != 0) 'hpPct': hp,
        if (def != 0) 'defPct': def,
        if (mp != 0) 'mpBonus': mp,
      },
      source: '模板',
    ));
  }

  add('tpl_tuna', '吐纳诀', '吐纳', '黄品', 120, 300, 0, 1, 5);
  add('tpl_jian', '青锋剑诀', '剑诀', '玄品', 420, 0, 0, 0, 6);
  add('tpl_huo', '焚天诀', '御火', '玄品', 380, 0, 0, 0, 6);
  add('tpl_shui', '玄水真解', '玄水', '玄品', 0, 500, 180, 1, 6);
  add('tpl_zhen', '护山阵图', '护阵', '玄品', 0, 400, 350, 0, 5);
  add('tpl_ti', '锻体真经', '炼体', '黄品', 0, 800, 200, 0, 5);
  add('tpl_fu', '符箓初解', '符箓', '黄品', 200, 0, 100, 1, 5);

  return pack;
}

Pack _buildSkillTemplate() {
  final pack = _manifest(
    'tpl.skill.basic',
    '技能卡组 · 基础套',
    '六个技能覆盖主行动、支援、被动三类，含护盾、治疗、破防、打断。',
    <String>['模板', '技能'],
  );

  pack.skills.addAll(<Skill>[
    Skill(id: 'tpl_slash', name: '斩击', description: '基础攻击。', quality: '凡品', act: 'main', cost: 0, dmg: 100),
    Skill(id: 'tpl_pierce', name: '穿刺', description: '高伤但消耗灵力。', quality: '黄品', act: 'main', cost: 1, cd: 1, dmg: 160),
    Skill(id: 'tpl_break', name: '破甲', description: '积累破防值。', quality: '玄品', act: 'main', cost: 1, cd: 2, dmg: 80, effect: SkillEffect(breakPrep: 35)),
    Skill(id: 'tpl_shield', name: '护体', description: '为自身加护盾。', quality: '黄品', act: 'support', cost: 1, cd: 2, effect: SkillEffect(shield: 120), target: 'self'),
    Skill(id: 'tpl_mend', name: '疗伤', description: '恢复气血。', quality: '黄品', act: 'support', cost: 1, cd: 3, effect: SkillEffect(heal: 200), target: 'self'),
    Skill(id: 'tpl_calm', name: '静心', description: '被动提升灵力上限。', quality: '玄品', act: 'passive', cost: 0),
  ]);

  return pack;
}

Pack _buildActivityTemplate() {
  final pack = _manifest(
    'tpl.activity.festival',
    '活动模板 · 三阶段',
    '带时间窗、触发条件、三阶段流程、参与奖与剧情分支的完整活动。',
    <String>['模板', '活动'],
  );

  pack.items.add(GameItem(
    id: 'tpl_token',
    name: '活动凭证',
    description: '活动期间获得的纪念凭证。',
    category: 'material',
    quality: '黄品',
    stackMax: 999,
    useIn: <String>['craft'],
  ));

  pack.activities.add(Activity(
    id: 'tpl_festival',
    name: '示例活动',
    description: '一个可以直接改的三阶段活动。',
    window: ActivityWindow(
      startAt: '2026-12-20T00:00:00+08:00',
      endAt: '2026-12-27T23:59:59+08:00',
      repeat: 'none',
    ),
    trigger: ActivityTrigger(kind: 'firstLoginOfDay'),
    stages: <ActivityStage>[
      ActivityStage(
        id: 'stage_one',
        title: '第一阶段 · 起',
        story: '故事从这里开始。',
        goal: '完成一次修炼',
        rewards: <RewardEntry>[RewardEntry(item: 'tpl_token', amount: 1)],
      ),
      ActivityStage(
        id: 'stage_two',
        title: '第二阶段 · 承',
        story: '事情开始变得复杂。',
        goal: '完成一次副本',
        rewards: <RewardEntry>[RewardEntry(item: 'tpl_token', amount: 2)],
      ),
      ActivityStage(
        id: 'stage_three',
        title: '第三阶段 · 合',
        story: '一切在这里收束。',
        goal: '累计获得 3 枚凭证',
        rewards: <RewardEntry>[RewardEntry(item: 'wudao_page', amount: 1)],
      ),
    ],
    rewards: ActivityRewards(
      participation: <RewardEntry>[RewardEntry(item: 'huichun', amount: 2)],
      finalRewards: <RewardEntry>[RewardEntry(item: 'tpl_token', amount: 3)],
    ),
    storyNodes: <StoryNode>[
      StoryNode(
        id: 'start',
        speaker: '旁白',
        text: '你要继续吗？',
        options: <StoryOption>[
          StoryOption(label: '继续', next: 'go'),
          StoryOption(label: '离开', next: 'leave'),
        ],
      ),
      StoryNode(id: 'go', speaker: '旁白', text: '你迈出了一步。'),
      StoryNode(id: 'leave', speaker: '旁白', text: '你转身离开。', next: 'start'),
    ],
  ));

  return pack;
}

Pack _buildShopTemplate() {
  final pack = _manifest(
    'tpl.shop.basic',
    '商店定价 · 基础货架',
    '六件商品覆盖材料、丹药、碎片，展示价格与周期限购的配法。',
    <String>['模板', '商店'],
  );

  void add(String id, String item, String name, int price, String currency, String period, int limit) {
    pack.shop.add(ShopEntry(
      id: id,
      item: item,
      name: name,
      price: price,
      currency: currency,
      period: period,
      periodLimit: limit,
    ));
  }

  add('tpl_shop_mat', 'm_base_引息', '引息灵材', 120, 'stones', 'daily', 5);
  add('tpl_shop_herb', 'herb', '灵田药草', 80, 'stones', 'daily', 10);
  add('tpl_shop_potion', 'huichun', '回春符', 300, 'stones', 'daily', 3);
  add('tpl_shop_frag', 'equip_frag', '装备碎片', 500, 'stones', 'weekly', 2);
  add('tpl_shop_page', 'wudao_page', '悟道页', 800, 'honor', 'weekly', 1);
  add('tpl_shop_seed', 'seed_rice', '青灵稻种', 200, 'stones', 'daily', 5);

  return pack;
}

/// 把模板转成可分享的 JSON（用于「复制模板」）。
String templateToJson(PackTemplate tpl) =>
    const JsonEncoder.withIndent('  ').convert(tpl.build().toJson());
