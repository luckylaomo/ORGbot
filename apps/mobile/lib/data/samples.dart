/// 内置示例配置包。
///
/// 这些字符串与 `packages/samples/*.pack.json` 保持同一结构，
/// 打进 APP 里让用户离线也能"点一下就有东西看"，不需要先联网或找文件。
library;

const String kSampleMonsterPack = '''
{
  "manifest": {
    "id": "sample.monsters.ember-warden",
    "name": "示例 · 烬河守卫",
    "version": "1.0.0",
    "schemaVersion": 1,
    "author": "changsheng-studio",
    "description": "演示怪物 DIY：属性、技能、AI 意图链与掉落表。",
    "license": "MIT",
    "priority": 50,
    "tags": ["示例", "怪物"]
  },
  "skills": [
    {
      "id": "ember_slash",
      "name": "烬斩",
      "description": "挥出一道余烬，造成中等伤害并降低对方护甲。",
      "quality": "玄品",
      "act": "main",
      "cost": 0,
      "cd": 0,
      "dmg": 120,
      "target": "enemy"
    },
    {
      "id": "cinder_guard",
      "name": "灰烬护体",
      "description": "以余烬裹身，获得一层护盾。",
      "quality": "玄品",
      "act": "main",
      "cost": 1,
      "cd": 2,
      "effect": { "shield": 80 },
      "target": "self"
    }
  ],
  "items": [
    {
      "id": "ember_core",
      "name": "烬核",
      "description": "烬河守卫体内凝结的火种残核。",
      "category": "material",
      "quality": "玄品",
      "stackMax": 99,
      "bind": true,
      "useIn": ["craft"]
    }
  ],
  "monsters": [
    {
      "id": "ember_warden",
      "name": "烬河守卫",
      "description": "守在烬河桥头的铁甲残魂。",
      "tier": "boss",
      "stats": { "hp": 5200, "atk": 480, "def": 320, "spd": 90 },
      "scaling": { "mode": "realm", "base": 3, "perStage": 0.08 },
      "skills": ["ember_slash", "cinder_guard"],
      "ai": {
        "telegraph": true,
        "interruptible": ["charge"],
        "intents": [
          { "id": "slash", "label": "烬斩", "skill": "ember_slash", "weight": 5, "text": "它抬起了断剑。" },
          { "id": "charge", "label": "蓄势", "skill": "ember_slash", "weight": 3, "when": "turn % 3 == 0", "text": "余烬开始向剑锋汇聚。" },
          { "id": "burst", "label": "烬爆", "skill": "ember_slash", "weight": 6, "after": "charge", "text": "蓄满的一击。" }
        ]
      },
      "drops": [
        { "item": "ember_core", "min": 1, "max": 2, "chance": 100 },
        { "item": "equip_frag", "min": 1, "max": 1, "chance": 40, "pity": 6 },
        { "item": "m_stage_引息", "min": 2, "max": 4, "chance": 100 }
      ],
      "spawn": { "scene": "烬河桥", "intervalMinutes": 180, "dailyLimit": 3 }
    }
  ]
}
''';

const String kSampleActivityPack = '''
{
  "manifest": {
    "id": "sample.activity.lantern-festival",
    "name": "示例 · 河灯节",
    "version": "1.0.0",
    "schemaVersion": 1,
    "author": "changsheng-studio",
    "description": "演示活动配置：时间窗、触发条件、三阶段流程、剧情分支与奖励。",
    "license": "MIT",
    "tags": ["示例", "活动"]
  },
  "items": [
    {
      "id": "lantern_token",
      "name": "河灯签",
      "description": "写着祈愿的纸灯签，可在河灯节兑换纪念物。",
      "category": "material",
      "quality": "黄品",
      "stackMax": 999,
      "bind": true,
      "useIn": ["craft"]
    }
  ],
  "activities": [
    {
      "id": "lantern_festival",
      "name": "河灯节",
      "description": "烬河沿岸点起河灯，为往生者引路。",
      "window": {
        "startAt": "2026-12-20T00:00:00+08:00",
        "endAt": "2026-12-27T23:59:59+08:00",
        "repeat": "none"
      },
      "trigger": { "kind": "firstLoginOfDay" },
      "stages": [
        {
          "id": "stage_light",
          "title": "第一步 · 点灯",
          "story": "你从老船夫手里接过一盏河灯。灯芯很干，像等了很多年。",
          "goal": "完成一次修炼",
          "rewards": [{ "item": "lantern_token", "amount": 1 }]
        },
        {
          "id": "stage_float",
          "title": "第二步 · 放灯",
          "story": "河面上漂着几十盏灯，有的还亮着，有的已经沉了。",
          "goal": "完成一次副本",
          "rewards": [{ "item": "lantern_token", "amount": 1 }]
        },
        {
          "id": "stage_wish",
          "title": "第三步 · 还愿",
          "story": "灯漂远了。老船夫说，还愿的人不用说话。",
          "goal": "累计获得 3 枚河灯签",
          "rewards": [{ "item": "wudao_page", "amount": 1 }]
        }
      ],
      "rewards": {
        "participation": [{ "item": "huichun", "amount": 2 }],
        "final": [{ "item": "lantern_token", "amount": 3 }]
      },
      "storyNodes": [
        {
          "id": "start",
          "speaker": "老船夫",
          "text": "灯要灭了。你要不要接着点？",
          "options": [
            { "label": "接过灯", "next": "accept" },
            { "label": "先看看河", "next": "river" }
          ]
        },
        { "id": "river", "speaker": "玄灯", "text": "河面上没有倒影。", "next": "start" },
        { "id": "accept", "speaker": "老船夫", "text": "点吧。别回头看。" }
      ]
    }
  ]
}
''';

const String kSampleLibraryPack = '''
{
  "manifest": {
    "id": "sample.library.grey-ash",
    "name": "示例 · 灰烬套",
    "version": "1.0.0",
    "schemaVersion": 1,
    "author": "changsheng-studio",
    "description": "演示装备、功法、技能与道具的定义方式，以及它们如何互相引用。",
    "license": "MIT",
    "tags": ["示例", "装备", "功法"]
  },
  "skills": [
    {
      "id": "ash_step",
      "name": "灰步",
      "description": "踏着余烬前冲，造成伤害并短暂提升闪避。",
      "quality": "玄品",
      "act": "main",
      "cost": 1,
      "cd": 2,
      "dmg": 90,
      "target": "enemy"
    }
  ],
  "equipments": [
    {
      "id": "ash_blade",
      "name": "灰烬短刃",
      "description": "刃身覆盖一层不会冷却的余烬。",
      "quality": "玄品",
      "slot": "weapon",
      "bonus": { "atk": 400, "crit": 200 },
      "affixPool": ["atk", "crit", "breakAtk"],
      "maxEnhance": 5,
      "realmMin": 3,
      "source": "烬河守卫掉落"
    },
    {
      "id": "ash_cloak",
      "name": "灰烬披风",
      "description": "灰布上绣着看不清的纹路。",
      "quality": "黄品",
      "slot": "armor",
      "bonus": { "hp": 600, "def": 250 },
      "affixPool": ["hp", "def", "shield"],
      "maxEnhance": 3,
      "realmMin": 1,
      "source": "宗门武库"
    }
  ],
  "techniques": [
    {
      "id": "ash_breath",
      "name": "灰息诀",
      "description": "以余烬调息，攻击与气血小幅提升。",
      "quality": "玄品",
      "school": "吐纳",
      "rankMax": 5,
      "passive": { "atkPct": 300, "hpPct": 200 },
      "unlocksSkill": "ash_step",
      "source": "河灯节兑换"
    }
  ],
  "items": [
    {
      "id": "ash_dust",
      "name": "灰烬粉",
      "description": "撒出去能短暂遮蔽视线。",
      "category": "battle",
      "quality": "黄品",
      "stackMax": 99,
      "bind": true,
      "useIn": ["battle"],
      "effect": { "flee": true }
    }
  ]
}
''';

/// 一键导入时按顺序尝试的示例包。
const List<({String label, String json})> kSamples = <({String label, String json})>[
  (label: '烬河守卫（怪物）', json: kSampleMonsterPack),
  (label: '河灯节（活动）', json: kSampleActivityPack),
  (label: '灰烬套（装备功法）', json: kSampleLibraryPack),
];
