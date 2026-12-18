/// 配置包数据模型。
///
/// 设计与 `packages/schema/*.schema.json` 一一对应：
/// - 每个字段名与 schema 完全一致，避免导出后校验失败。
/// - 所有集合默认空、所有可选字段默认 null，保证半成品包也能保存草稿。
/// - 不认识的字段收进 [xExt]，导出时原样写回，社区扩展不会被 APP 吞掉。
library;

const int kSchemaVersion = 1;

// ---------------------------------------------------------------------------
// 解析辅助
// ---------------------------------------------------------------------------

int _asInt(Object? v, int def) {
  if (v is int) return v;
  if (v is num) return v.round();
  if (v is String) return int.tryParse(v) ?? def;
  return def;
}

double _asDouble(Object? v, double def) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? def;
  return def;
}

String _asString(Object? v, String def) => v is String ? v : def;

bool _asBool(Object? v, bool def) {
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) return v == 'true' || v == '1';
  return def;
}

List<String> _asStringList(Object? v) =>
    v is List ? v.whereType<String>().toList(growable: true) : <String>[];

Map<String, dynamic> _asMap(Object? v) =>
    v is Map ? v.map((k, val) => MapEntry(k.toString(), val)) : <String, dynamic>{};

List<Map<String, dynamic>> _asMapList(Object? v) =>
    v is List ? v.map(_asMap).toList(growable: true) : <Map<String, dynamic>>[];

/// 去掉 null / 空集合后的深拷贝，导出前调用，避免写入一堆 null。
Object? _compact(Object? v) {
  if (v == null) return null;
  if (v is Map) {
    final out = <String, dynamic>{};
    v.forEach((k, val) {
      final c = _compact(val);
      if (c == null) return;
      if (c is Map && c.isEmpty) return;
      if (c is List && c.isEmpty) return;
      out[k.toString()] = c;
    });
    return out;
  }
  if (v is List) return v.map(_compact).where((e) => e != null).toList();
  return v;
}

// ---------------------------------------------------------------------------
// 怪物
// ---------------------------------------------------------------------------

class Stats {
  int hp;
  int atk;
  int def;
  int spd;

  Stats({this.hp = 100, this.atk = 10, this.def = 5, this.spd = 50});

  factory Stats.fromJson(Map<String, dynamic> j) => Stats(
        hp: _asInt(j['hp'], 100),
        atk: _asInt(j['atk'], 10),
        def: _asInt(j['def'], 5),
        spd: _asInt(j['spd'], 50),
      );

  Map<String, dynamic> toJson() => {'hp': hp, 'atk': atk, 'def': def, 'spd': spd};

  Stats copy() => Stats(hp: hp, atk: atk, def: def, spd: spd);
}

class Scaling {
  String mode; // fixed | realm
  int base;
  double perStage;

  Scaling({this.mode = 'fixed', this.base = 1, this.perStage = 0.08});

  factory Scaling.fromJson(Map<String, dynamic> j) => Scaling(
        mode: _asString(j['mode'], 'fixed'),
        base: _asInt(j['base'], 1),
        perStage: _asDouble(j['perStage'], 0.08),
      );

  Map<String, dynamic> toJson() => {'mode': mode, 'base': base, 'perStage': perStage};

  Scaling copy() => Scaling(mode: mode, base: base, perStage: perStage);
}

class AiIntent {
  String id;
  String label;
  String skill;
  double weight;
  String when;
  String after;
  String text;

  AiIntent({
    this.id = '',
    this.label = '',
    this.skill = '',
    this.weight = 1,
    this.when = '',
    this.after = '',
    this.text = '',
  });

  factory AiIntent.fromJson(Map<String, dynamic> j) => AiIntent(
        id: _asString(j['id'], ''),
        label: _asString(j['label'], ''),
        skill: _asString(j['skill'], ''),
        weight: _asDouble(j['weight'], 1),
        when: _asString(j['when'], ''),
        after: _asString(j['after'], ''),
        text: _asString(j['text'], ''),
      );

  Map<String, dynamic> toJson() => _compact({
        'id': id,
        'label': label.isEmpty ? null : label,
        'skill': skill.isEmpty ? null : skill,
        'weight': weight,
        'when': when.isEmpty ? null : when,
        'after': after.isEmpty ? null : after,
        'text': text.isEmpty ? null : text,
      })! as Map<String, dynamic>;

  AiIntent copy() => AiIntent(
        id: id,
        label: label,
        skill: skill,
        weight: weight,
        when: when,
        after: after,
        text: text,
      );
}

class AiSpec {
  bool telegraph;
  List<String> interruptible;
  List<AiIntent> intents;

  AiSpec({
    this.telegraph = true,
    List<String>? interruptible,
    List<AiIntent>? intents,
  })  : interruptible = interruptible ?? <String>[],
        intents = intents ?? <AiIntent>[];

  factory AiSpec.fromJson(Map<String, dynamic> j) => AiSpec(
        telegraph: _asBool(j['telegraph'], true),
        interruptible: _asStringList(j['interruptible']),
        intents: _asMapList(j['intents']).map(AiIntent.fromJson).toList(),
      );

  Map<String, dynamic> toJson() => _compact({
        'telegraph': telegraph,
        'interruptible': interruptible,
        'intents': intents.map((e) => e.toJson()).toList(),
      })! as Map<String, dynamic>;

  AiSpec copy() => AiSpec(
        telegraph: telegraph,
        interruptible: List<String>.from(interruptible),
        intents: intents.map((e) => e.copy()).toList(),
      );
}

class DropEntry {
  String item;
  int min;
  int max;
  double chance;
  int pity;
  String note;

  DropEntry({
    this.item = '',
    this.min = 1,
    this.max = 1,
    this.chance = 100,
    this.pity = 0,
    this.note = '',
  });

  factory DropEntry.fromJson(Map<String, dynamic> j) => DropEntry(
        item: _asString(j['item'], ''),
        min: _asInt(j['min'], 1),
        max: _asInt(j['max'], 1),
        chance: _asDouble(j['chance'], 100),
        pity: _asInt(j['pity'], 0),
        note: _asString(j['note'], ''),
      );

  Map<String, dynamic> toJson() => _compact({
        'item': item,
        'min': min,
        'max': max,
        'chance': chance,
        'pity': pity == 0 ? null : pity,
        'note': note.isEmpty ? null : note,
      })! as Map<String, dynamic>;

  DropEntry copy() =>
      DropEntry(item: item, min: min, max: max, chance: chance, pity: pity, note: note);

  /// 期望产出（用于编辑器底部的小计）。
  double get expected => min == max ? min * chance / 100 : (min + max) / 2 * chance / 100;
}

class Spawn {
  String scene;
  int intervalMinutes;
  int dailyLimit;

  Spawn({this.scene = '', this.intervalMinutes = 0, this.dailyLimit = 0});

  factory Spawn.fromJson(Map<String, dynamic> j) => Spawn(
        scene: _asString(j['scene'], ''),
        intervalMinutes: _asInt(j['intervalMinutes'], 0),
        dailyLimit: _asInt(j['dailyLimit'], 0),
      );

  Map<String, dynamic> toJson() => _compact({
        'scene': scene,
        'intervalMinutes': intervalMinutes,
        'dailyLimit': dailyLimit,
      })! as Map<String, dynamic>;

  Spawn copy() => Spawn(scene: scene, intervalMinutes: intervalMinutes, dailyLimit: dailyLimit);
}

class Monster {
  String id;
  String name;
  String description;
  String tier; // normal | elite | boss | shura
  Stats stats;
  Scaling? scaling;
  List<String> skills;
  AiSpec? ai;
  List<DropEntry> drops;
  Spawn? spawn;
  Map<String, dynamic> xExt;

  Monster({
    this.id = '',
    this.name = '',
    this.description = '',
    this.tier = 'normal',
    Stats? stats,
    this.scaling,
    List<String>? skills,
    this.ai,
    List<DropEntry>? drops,
    this.spawn,
    Map<String, dynamic>? xExt,
  })  : stats = stats ?? Stats(),
        skills = skills ?? <String>[],
        drops = drops ?? <DropEntry>[],
        xExt = xExt ?? <String, dynamic>{};

  factory Monster.fromJson(Map<String, dynamic> j) => Monster(
        id: _asString(j['id'], ''),
        name: _asString(j['name'], ''),
        description: _asString(j['description'], ''),
        tier: _asString(j['tier'], 'normal'),
        stats: Stats.fromJson(_asMap(j['stats'])),
        scaling: j['scaling'] is Map ? Scaling.fromJson(_asMap(j['scaling'])) : null,
        skills: _asStringList(j['skills']),
        ai: j['ai'] is Map ? AiSpec.fromJson(_asMap(j['ai'])) : null,
        drops: _asMapList(j['drops']).map(DropEntry.fromJson).toList(),
        spawn: j['spawn'] is Map ? Spawn.fromJson(_asMap(j['spawn'])) : null,
        xExt: _asMap(j['x-ext']),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        if (description.isNotEmpty) 'description': description,
        'tier': tier,
        'stats': stats.toJson(),
        if (scaling != null) 'scaling': scaling!.toJson(),
        if (skills.isNotEmpty) 'skills': skills,
        if (ai != null) 'ai': ai!.toJson(),
        if (drops.isNotEmpty) 'drops': drops.map((e) => e.toJson()).toList(),
        if (spawn != null) 'spawn': spawn!.toJson(),
        if (xExt.isNotEmpty) 'x-ext': xExt,
      };

  Monster copy() => Monster(
        id: id,
        name: name,
        description: description,
        tier: tier,
        stats: stats.copy(),
        scaling: scaling?.copy(),
        skills: List<String>.from(skills),
        ai: ai?.copy(),
        drops: drops.map((e) => e.copy()).toList(),
        spawn: spawn?.copy(),
        xExt: Map<String, dynamic>.from(xExt),
      );

  static const Map<String, String> tierLabels = {
    'normal': '普通',
    'elite': '精英',
    'boss': '首领',
    'shura': '修罗',
  };

  String get tierLabel => tierLabels[tier] ?? tier;
}

// ---------------------------------------------------------------------------
// 技能 / 装备 / 功法 / 道具
// ---------------------------------------------------------------------------

class SkillEffect {
  double shield;
  double heal;
  double breakPrep;
  bool interrupt;
  double teamDr;
  bool flee;

  SkillEffect({
    this.shield = 0,
    this.heal = 0,
    this.breakPrep = 0,
    this.interrupt = false,
    this.teamDr = 0,
    this.flee = false,
  });

  factory SkillEffect.fromJson(Map<String, dynamic> j) => SkillEffect(
        shield: _asDouble(j['shield'], 0),
        heal: _asDouble(j['heal'], 0),
        breakPrep: _asDouble(j['breakPrep'], 0),
        interrupt: _asBool(j['interrupt'], false),
        teamDr: _asDouble(j['teamDr'], 0),
        flee: _asBool(j['flee'], false),
      );

  bool get isEmpty =>
      shield == 0 && heal == 0 && breakPrep == 0 && !interrupt && teamDr == 0 && !flee;

  Map<String, dynamic> toJson() => _compact({
        'shield': shield == 0 ? null : shield,
        'heal': heal == 0 ? null : heal,
        'breakPrep': breakPrep == 0 ? null : breakPrep,
        'interrupt': interrupt ? true : null,
        'teamDr': teamDr == 0 ? null : teamDr,
        'flee': flee ? true : null,
      })! as Map<String, dynamic>;

  SkillEffect copy() => SkillEffect(
        shield: shield,
        heal: heal,
        breakPrep: breakPrep,
        interrupt: interrupt,
        teamDr: teamDr,
        flee: flee,
      );
}

class Skill {
  String id;
  String name;
  String description;
  String quality;
  String act; // main | support | passive
  int cost;
  int cd;
  double dmg;
  SkillEffect effect;
  String target; // enemy | self | team
  Map<String, dynamic> xExt;

  Skill({
    this.id = '',
    this.name = '',
    this.description = '',
    this.quality = '黄品',
    this.act = 'main',
    this.cost = 1,
    this.cd = 0,
    this.dmg = 0,
    SkillEffect? effect,
    this.target = 'enemy',
    Map<String, dynamic>? xExt,
  })  : effect = effect ?? SkillEffect(),
        xExt = xExt ?? <String, dynamic>{};

  factory Skill.fromJson(Map<String, dynamic> j) => Skill(
        id: _asString(j['id'], ''),
        name: _asString(j['name'], ''),
        description: _asString(j['description'], ''),
        quality: _asString(j['quality'], '黄品'),
        act: _asString(j['act'], 'main'),
        cost: _asInt(j['cost'], 1),
        cd: _asInt(j['cd'], 0),
        dmg: _asDouble(j['dmg'], 0),
        effect: SkillEffect.fromJson(_asMap(j['effect'])),
        target: _asString(j['target'], 'enemy'),
        xExt: _asMap(j['x-ext']),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        if (description.isNotEmpty) 'description': description,
        'quality': quality,
        'act': act,
        'cost': cost,
        'cd': cd,
        if (dmg != 0) 'dmg': dmg,
        if (!effect.isEmpty) 'effect': effect.toJson(),
        'target': target,
        if (xExt.isNotEmpty) 'x-ext': xExt,
      };

  Skill copy() => Skill(
        id: id,
        name: name,
        description: description,
        quality: quality,
        act: act,
        cost: cost,
        cd: cd,
        dmg: dmg,
        effect: effect.copy(),
        target: target,
        xExt: Map<String, dynamic>.from(xExt),
      );
}

class Equipment {
  String id;
  String name;
  String description;
  String quality;
  String slot;
  Map<String, int> bonus;
  List<String> affixPool;
  int maxEnhance;
  int realmMin;
  String source;
  Map<String, dynamic> xExt;

  Equipment({
    this.id = '',
    this.name = '',
    this.description = '',
    this.quality = '黄品',
    this.slot = 'weapon',
    Map<String, int>? bonus,
    List<String>? affixPool,
    this.maxEnhance = 5,
    this.realmMin = 1,
    this.source = '',
    Map<String, dynamic>? xExt,
  })  : bonus = bonus ?? <String, int>{},
        affixPool = affixPool ?? <String>[],
        xExt = xExt ?? <String, dynamic>{};

  factory Equipment.fromJson(Map<String, dynamic> j) => Equipment(
        id: _asString(j['id'], ''),
        name: _asString(j['name'], ''),
        description: _asString(j['description'], ''),
        quality: _asString(j['quality'], '黄品'),
        slot: _asString(j['slot'], 'weapon'),
        bonus: _asMap(j['bonus']).map((k, v) => MapEntry(k, _asInt(v, 0))),
        affixPool: _asStringList(j['affixPool']),
        maxEnhance: _asInt(j['maxEnhance'], 5),
        realmMin: _asInt(j['realmMin'], 1),
        source: _asString(j['source'], ''),
        xExt: _asMap(j['x-ext']),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        if (description.isNotEmpty) 'description': description,
        'quality': quality,
        'slot': slot,
        if (bonus.isNotEmpty) 'bonus': bonus,
        if (affixPool.isNotEmpty) 'affixPool': affixPool,
        'maxEnhance': maxEnhance,
        'realmMin': realmMin,
        if (source.isNotEmpty) 'source': source,
        if (xExt.isNotEmpty) 'x-ext': xExt,
      };

  Equipment copy() => Equipment(
        id: id,
        name: name,
        description: description,
        quality: quality,
        slot: slot,
        bonus: Map<String, int>.from(bonus),
        affixPool: List<String>.from(affixPool),
        maxEnhance: maxEnhance,
        realmMin: realmMin,
        source: source,
        xExt: Map<String, dynamic>.from(xExt),
      );

  static const Map<String, String> slotLabels = {
    'weapon': '主武器',
    'armor': '上衣',
    'bracer': '护腕',
    'boots': '鞋履',
    'ring': '戒指',
    'jade': '玉佩',
    'amulet': '护身符',
    'helmet': '头饰',
    'pants': '下装',
    'sub': '副器',
    'artifact': '本命法宝',
  };

  String get slotLabel => slotLabels[slot] ?? slot;
}

class Technique {
  String id;
  String name;
  String description;
  String quality;
  String school;
  int rankMax;
  Map<String, int> passive;
  String unlocksSkill;
  String source;
  Map<String, dynamic> xExt;

  Technique({
    this.id = '',
    this.name = '',
    this.description = '',
    this.quality = '黄品',
    this.school = '吐纳',
    this.rankMax = 5,
    Map<String, int>? passive,
    this.unlocksSkill = '',
    this.source = '',
    Map<String, dynamic>? xExt,
  })  : passive = passive ?? <String, int>{},
        xExt = xExt ?? <String, dynamic>{};

  factory Technique.fromJson(Map<String, dynamic> j) => Technique(
        id: _asString(j['id'], ''),
        name: _asString(j['name'], ''),
        description: _asString(j['description'], ''),
        quality: _asString(j['quality'], '黄品'),
        school: _asString(j['school'], '吐纳'),
        rankMax: _asInt(j['rankMax'], 5),
        passive: _asMap(j['passive']).map((k, v) => MapEntry(k, _asInt(v, 0))),
        unlocksSkill: _asString(j['unlocksSkill'], ''),
        source: _asString(j['source'], ''),
        xExt: _asMap(j['x-ext']),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        if (description.isNotEmpty) 'description': description,
        'quality': quality,
        'school': school,
        'rankMax': rankMax,
        if (passive.isNotEmpty) 'passive': passive,
        if (unlocksSkill.isNotEmpty) 'unlocksSkill': unlocksSkill,
        if (source.isNotEmpty) 'source': source,
        if (xExt.isNotEmpty) 'x-ext': xExt,
      };

  Technique copy() => Technique(
        id: id,
        name: name,
        description: description,
        quality: quality,
        school: school,
        rankMax: rankMax,
        passive: Map<String, int>.from(passive),
        unlocksSkill: unlocksSkill,
        source: source,
        xExt: Map<String, dynamic>.from(xExt),
      );
}

class ItemEffect {
  double healPct;
  double expPct;
  int stamina;
  double breakPrep;
  double revive;
  bool flee;

  ItemEffect({
    this.healPct = 0,
    this.expPct = 0,
    this.stamina = 0,
    this.breakPrep = 0,
    this.revive = 0,
    this.flee = false,
  });

  factory ItemEffect.fromJson(Map<String, dynamic> j) => ItemEffect(
        healPct: _asDouble(j['healPct'], 0),
        expPct: _asDouble(j['expPct'], 0),
        stamina: _asInt(j['stamina'], 0),
        breakPrep: _asDouble(j['breakPrep'], 0),
        revive: _asDouble(j['revive'], 0),
        flee: _asBool(j['flee'], false),
      );

  bool get isEmpty =>
      healPct == 0 && expPct == 0 && stamina == 0 && breakPrep == 0 && revive == 0 && !flee;

  Map<String, dynamic> toJson() => _compact({
        'healPct': healPct == 0 ? null : healPct,
        'expPct': expPct == 0 ? null : expPct,
        'stamina': stamina == 0 ? null : stamina,
        'breakPrep': breakPrep == 0 ? null : breakPrep,
        'revive': revive == 0 ? null : revive,
        'flee': flee ? true : null,
      })! as Map<String, dynamic>;

  ItemEffect copy() => ItemEffect(
        healPct: healPct,
        expPct: expPct,
        stamina: stamina,
        breakPrep: breakPrep,
        revive: revive,
        flee: flee,
      );
}

class GameItem {
  String id;
  String name;
  String description;
  String category;
  String quality;
  int stackMax;
  bool bind;
  List<String> useIn;
  ItemEffect effect;
  String source;
  Map<String, dynamic> xExt;

  GameItem({
    this.id = '',
    this.name = '',
    this.description = '',
    this.category = 'material',
    this.quality = '黄品',
    this.stackMax = 999,
    this.bind = true,
    List<String>? useIn,
    ItemEffect? effect,
    this.source = '',
    Map<String, dynamic>? xExt,
  })  : useIn = useIn ?? <String>['none'],
        effect = effect ?? ItemEffect(),
        xExt = xExt ?? <String, dynamic>{};

  factory GameItem.fromJson(Map<String, dynamic> j) => GameItem(
        id: _asString(j['id'], ''),
        name: _asString(j['name'], ''),
        description: _asString(j['description'], ''),
        category: _asString(j['category'], 'material'),
        quality: _asString(j['quality'], '黄品'),
        stackMax: _asInt(j['stackMax'], 999),
        bind: _asBool(j['bind'], true),
        useIn: _asStringList(j['useIn']),
        effect: ItemEffect.fromJson(_asMap(j['effect'])),
        source: _asString(j['source'], ''),
        xExt: _asMap(j['x-ext']),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        if (description.isNotEmpty) 'description': description,
        'category': category,
        'quality': quality,
        'stackMax': stackMax,
        'bind': bind,
        if (useIn.isNotEmpty) 'useIn': useIn,
        if (!effect.isEmpty) 'effect': effect.toJson(),
        if (source.isNotEmpty) 'source': source,
        if (xExt.isNotEmpty) 'x-ext': xExt,
      };

  GameItem copy() => GameItem(
        id: id,
        name: name,
        description: description,
        category: category,
        quality: quality,
        stackMax: stackMax,
        bind: bind,
        useIn: List<String>.from(useIn),
        effect: effect.copy(),
        source: source,
        xExt: Map<String, dynamic>.from(xExt),
      );

  static const Map<String, String> categoryLabels = {
    'material': '材料',
    'consumable': '消耗品',
    'battle': '战斗道具',
    'explore': '探索道具',
    'cultivate': '修炼道具',
    'cosmetic': '外观',
  };

  String get categoryLabel => categoryLabels[category] ?? category;
}

// ---------------------------------------------------------------------------
// 活动
// ---------------------------------------------------------------------------

class ActivityWindow {
  String startAt;
  String endAt;
  String repeat; // none | daily | weekly | monthly

  ActivityWindow({this.startAt = '', this.endAt = '', this.repeat = 'none'});

  factory ActivityWindow.fromJson(Map<String, dynamic> j) => ActivityWindow(
        startAt: _asString(j['startAt'], ''),
        endAt: _asString(j['endAt'], ''),
        repeat: _asString(j['repeat'], 'none'),
      );

  Map<String, dynamic> toJson() => _compact({
        'startAt': startAt.isEmpty ? null : startAt,
        'endAt': endAt.isEmpty ? null : endAt,
        'repeat': repeat,
      })! as Map<String, dynamic>;

  ActivityWindow copy() => ActivityWindow(startAt: startAt, endAt: endAt, repeat: repeat);
}

class ActivityTrigger {
  String kind;
  String value;
  String expression;

  ActivityTrigger({
    this.kind = 'manual',
    this.value = '',
    this.expression = '',
  });

  factory ActivityTrigger.fromJson(Map<String, dynamic> j) => ActivityTrigger(
        kind: _asString(j['kind'], 'manual'),
        value: _asString(j['value'], ''),
        expression: _asString(j['expression'], ''),
      );

  Map<String, dynamic> toJson() => _compact({
        'kind': kind,
        'value': value.isEmpty ? null : value,
        'expression': expression.isEmpty ? null : expression,
      })! as Map<String, dynamic>;

  ActivityTrigger copy() =>
      ActivityTrigger(kind: kind, value: value, expression: expression);

  static const Map<String, String> kindLabels = {
    'manual': '手动开启',
    'firstLoginOfDay': '每日首次登录',
    'afterDungeon': '完成副本后',
    'reachRealm': '达到境界',
    'joinGroup': '入群时',
  };

  String get kindLabel => kindLabels[kind] ?? kind;
}

class RewardEntry {
  String item;
  int amount;
  String note;

  RewardEntry({this.item = '', this.amount = 1, this.note = ''});

  factory RewardEntry.fromJson(Map<String, dynamic> j) => RewardEntry(
        item: _asString(j['item'], ''),
        amount: _asInt(j['amount'], 1),
        note: _asString(j['note'], ''),
      );

  Map<String, dynamic> toJson() =>
      _compact({'item': item, 'amount': amount, 'note': note.isEmpty ? null : note})!
          as Map<String, dynamic>;

  RewardEntry copy() => RewardEntry(item: item, amount: amount, note: note);
}

class ActivityStage {
  String id;
  String title;
  String story;
  String goal;
  String goalExpression;
  List<RewardEntry> rewards;

  ActivityStage({
    this.id = '',
    this.title = '',
    this.story = '',
    this.goal = '',
    this.goalExpression = '',
    List<RewardEntry>? rewards,
  }) : rewards = rewards ?? <RewardEntry>[];

  factory ActivityStage.fromJson(Map<String, dynamic> j) => ActivityStage(
        id: _asString(j['id'], ''),
        title: _asString(j['title'], ''),
        story: _asString(j['story'], ''),
        goal: _asString(j['goal'], ''),
        goalExpression: _asString(j['goalExpression'], ''),
        rewards: _asMapList(j['rewards']).map(RewardEntry.fromJson).toList(),
      );

  Map<String, dynamic> toJson() => _compact({
        'id': id,
        'title': title,
        'story': story.isEmpty ? null : story,
        'goal': goal.isEmpty ? null : goal,
        'goalExpression': goalExpression.isEmpty ? null : goalExpression,
        'rewards': rewards.map((e) => e.toJson()).toList(),
      })! as Map<String, dynamic>;

  ActivityStage copy() => ActivityStage(
        id: id,
        title: title,
        story: story,
        goal: goal,
        goalExpression: goalExpression,
        rewards: rewards.map((e) => e.copy()).toList(),
      );
}

class StoryOption {
  String label;
  String next;

  StoryOption({this.label = '', this.next = ''});

  factory StoryOption.fromJson(Map<String, dynamic> j) =>
      StoryOption(label: _asString(j['label'], ''), next: _asString(j['next'], ''));

  Map<String, dynamic> toJson() =>
      _compact({'label': label, 'next': next.isEmpty ? null : next})! as Map<String, dynamic>;

  StoryOption copy() => StoryOption(label: label, next: next);
}

class StoryNode {
  String id;
  String speaker;
  String text;
  String next;
  List<StoryOption> options;

  StoryNode({
    this.id = '',
    this.speaker = '',
    this.text = '',
    this.next = '',
    List<StoryOption>? options,
  }) : options = options ?? <StoryOption>[];

  factory StoryNode.fromJson(Map<String, dynamic> j) => StoryNode(
        id: _asString(j['id'], ''),
        speaker: _asString(j['speaker'], ''),
        text: _asString(j['text'], ''),
        next: _asString(j['next'], ''),
        options: _asMapList(j['options']).map(StoryOption.fromJson).toList(),
      );

  Map<String, dynamic> toJson() => _compact({
        'id': id,
        'speaker': speaker.isEmpty ? null : speaker,
        'text': text,
        'next': next.isEmpty ? null : next,
        'options': options.map((e) => e.toJson()).toList(),
      })! as Map<String, dynamic>;

  StoryNode copy() => StoryNode(
        id: id,
        speaker: speaker,
        text: text,
        next: next,
        options: options.map((e) => e.copy()).toList(),
      );
}

class ActivityRewards {
  List<RewardEntry> participation;
  List<RewardEntry> finalRewards;

  ActivityRewards({List<RewardEntry>? participation, List<RewardEntry>? finalRewards})
      : participation = participation ?? <RewardEntry>[],
        finalRewards = finalRewards ?? <RewardEntry>[];

  factory ActivityRewards.fromJson(Map<String, dynamic> j) => ActivityRewards(
        participation: _asMapList(j['participation']).map(RewardEntry.fromJson).toList(),
        finalRewards: _asMapList(j['final']).map(RewardEntry.fromJson).toList(),
      );

  Map<String, dynamic> toJson() => _compact({
        'participation': participation.map((e) => e.toJson()).toList(),
        'final': finalRewards.map((e) => e.toJson()).toList(),
      })! as Map<String, dynamic>;

  ActivityRewards copy() => ActivityRewards(
        participation: participation.map((e) => e.copy()).toList(),
        finalRewards: finalRewards.map((e) => e.copy()).toList(),
      );
}

class Activity {
  String id;
  String name;
  String description;
  ActivityWindow? window;
  ActivityTrigger trigger;
  List<ActivityStage> stages;
  ActivityRewards rewards;
  List<StoryNode> storyNodes;
  Map<String, dynamic> xExt;

  Activity({
    this.id = '',
    this.name = '',
    this.description = '',
    this.window,
    ActivityTrigger? trigger,
    List<ActivityStage>? stages,
    ActivityRewards? rewards,
    List<StoryNode>? storyNodes,
    Map<String, dynamic>? xExt,
  })  : trigger = trigger ?? ActivityTrigger(),
        stages = stages ?? <ActivityStage>[],
        rewards = rewards ?? ActivityRewards(),
        storyNodes = storyNodes ?? <StoryNode>[],
        xExt = xExt ?? <String, dynamic>{};

  factory Activity.fromJson(Map<String, dynamic> j) => Activity(
        id: _asString(j['id'], ''),
        name: _asString(j['name'], ''),
        description: _asString(j['description'], ''),
        window: j['window'] is Map ? ActivityWindow.fromJson(_asMap(j['window'])) : null,
        trigger: ActivityTrigger.fromJson(_asMap(j['trigger'])),
        stages: _asMapList(j['stages']).map(ActivityStage.fromJson).toList(),
        rewards: ActivityRewards.fromJson(_asMap(j['rewards'])),
        storyNodes: _asMapList(j['storyNodes']).map(StoryNode.fromJson).toList(),
        xExt: _asMap(j['x-ext']),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        if (description.isNotEmpty) 'description': description,
        if (window != null) 'window': window!.toJson(),
        'trigger': trigger.toJson(),
        'stages': stages.map((e) => e.toJson()).toList(),
        if (rewards.participation.isNotEmpty || rewards.finalRewards.isNotEmpty)
          'rewards': rewards.toJson(),
        if (storyNodes.isNotEmpty)
          'storyNodes': storyNodes.map((e) => e.toJson()).toList(),
        if (xExt.isNotEmpty) 'x-ext': xExt,
      };

  Activity copy() => Activity(
        id: id,
        name: name,
        description: description,
        window: window?.copy(),
        trigger: trigger.copy(),
        stages: stages.map((e) => e.copy()).toList(),
        rewards: rewards.copy(),
        storyNodes: storyNodes.map((e) => e.copy()).toList(),
        xExt: Map<String, dynamic>.from(xExt),
      );
}

class DropTable {
  String id;
  String name;
  List<DropEntry> entries;

  DropTable({this.id = '', this.name = '', List<DropEntry>? entries})
      : entries = entries ?? <DropEntry>[];

  factory DropTable.fromJson(Map<String, dynamic> j) => DropTable(
        id: _asString(j['id'], ''),
        name: _asString(j['name'], ''),
        entries: _asMapList(j['entries']).map(DropEntry.fromJson).toList(),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        if (name.isNotEmpty) 'name': name,
        'entries': entries.map((e) => e.toJson()).toList(),
      };

  DropTable copy() =>
      DropTable(id: id, name: name, entries: entries.map((e) => e.copy()).toList());
}

// ---------------------------------------------------------------------------
// 配置包
// ---------------------------------------------------------------------------

class PackManifest {
  String id;
  String name;
  String version;
  int schemaVersion;
  String author;
  String description;
  String license;
  int priority;
  List<String> tags;

  PackManifest({
    this.id = '',
    this.name = '',
    this.version = '1.0.0',
    this.schemaVersion = kSchemaVersion,
    this.author = '',
    this.description = '',
    this.license = 'MIT',
    this.priority = 50,
    List<String>? tags,
  }) : tags = tags ?? <String>[];

  factory PackManifest.fromJson(Map<String, dynamic> j) => PackManifest(
        id: _asString(j['id'], ''),
        name: _asString(j['name'], ''),
        version: _asString(j['version'], '1.0.0'),
        schemaVersion: _asInt(j['schemaVersion'], kSchemaVersion),
        author: _asString(j['author'], ''),
        description: _asString(j['description'], ''),
        license: _asString(j['license'], 'MIT'),
        priority: _asInt(j['priority'], 50),
        tags: _asStringList(j['tags']),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'version': version,
        'schemaVersion': schemaVersion,
        if (author.isNotEmpty) 'author': author,
        if (description.isNotEmpty) 'description': description,
        'license': license,
        'priority': priority,
        if (tags.isNotEmpty) 'tags': tags,
      };

  PackManifest copy() => PackManifest(
        id: id,
        name: name,
        version: version,
        schemaVersion: schemaVersion,
        author: author,
        description: description,
        license: license,
        priority: priority,
        tags: List<String>.from(tags),
      );
}

/// 境界定义（系统配置，全局只有一份）。
///
/// 与怪物这类"可以有很多个"的列表不同，境界是单例配置：31 个境界固定顺序，
/// 玩家改的是每一境的数值曲线，而不是增删境界。
class RealmDef {
  int realm;
  String name;
  String expNeed; // BigInt 字符串，超出 JS 安全整数范围
  int hpBase;
  int atkBase;
  int defBase;
  int breakthroughPct;
  String unlock;

  RealmDef({
    this.realm = 1,
    this.name = '',
    this.expNeed = '0',
    this.hpBase = 100,
    this.atkBase = 10,
    this.defBase = 5,
    this.breakthroughPct = 100,
    this.unlock = '',
  });

  factory RealmDef.fromJson(Map<String, dynamic> j) => RealmDef(
        realm: _asInt(j['realm'], 1),
        name: _asString(j['name'], ''),
        expNeed: _asString(j['expNeed'], '0'),
        hpBase: _asInt(j['hpBase'], 100),
        atkBase: _asInt(j['atkBase'], 10),
        defBase: _asInt(j['defBase'], 5),
        breakthroughPct: _asInt(j['breakthroughPct'], 100),
        unlock: _asString(j['unlock'], ''),
      );

  Map<String, dynamic> toJson() => _compact({
        'realm': realm,
        'name': name,
        'expNeed': expNeed,
        'hpBase': hpBase,
        'atkBase': atkBase,
        'defBase': defBase,
        'breakthroughPct': breakthroughPct,
        'unlock': unlock.isEmpty ? null : unlock,
      })! as Map<String, dynamic>;

  RealmDef copy() => RealmDef(
        realm: realm,
        name: name,
        expNeed: expNeed,
        hpBase: hpBase,
        atkBase: atkBase,
        defBase: defBase,
        breakthroughPct: breakthroughPct,
        unlock: unlock,
      );
}

/// 商店条目（系统配置）。
class ShopEntry {
  String id;
  String item;
  String name;
  int price;
  String currency;
  String period;
  int periodLimit;
  String note;

  ShopEntry({
    this.id = '',
    this.item = '',
    this.name = '',
    this.price = 0,
    this.currency = 'stones',
    this.period = 'daily',
    this.periodLimit = 0,
    this.note = '',
  });

  factory ShopEntry.fromJson(Map<String, dynamic> j) => ShopEntry(
        id: _asString(j['id'], ''),
        item: _asString(j['item'], ''),
        name: _asString(j['name'], ''),
        price: _asInt(j['price'], 0),
        currency: _asString(j['currency'], 'stones'),
        period: _asString(j['period'], 'daily'),
        periodLimit: _asInt(j['periodLimit'], 0),
        note: _asString(j['note'], ''),
      );

  Map<String, dynamic> toJson() => _compact({
        'id': id,
        'item': item,
        'name': name,
        'price': price,
        'currency': currency,
        'period': period,
        'periodLimit': periodLimit,
        'note': note.isEmpty ? null : note,
      })! as Map<String, dynamic>;

  ShopEntry copy() => ShopEntry(
        id: id,
        item: item,
        name: name,
        price: price,
        currency: currency,
        period: period,
        periodLimit: periodLimit,
        note: note,
      );

  static const Map<String, String> currencyLabels = {
    'stones': '灵石',
    'honor': '功勋',
    'season': '季节点',
    'frag': '碎片',
  };

  String get currencyLabel => currencyLabels[currency] ?? currency;

  static const Map<String, String> periodLabels = {
    'none': '不限',
    'daily': '每日',
    'weekly': '每周',
    'monthly': '每月',
  };

  String get periodLabel => periodLabels[period] ?? period;
}

class Pack {
  PackManifest manifest;
  List<Monster> monsters;
  List<Skill> skills;
  List<Equipment> equipments;
  List<Technique> techniques;
  List<GameItem> items;
  List<Activity> activities;
  List<DropTable> dropTables;
  List<RealmDef> realms;
  List<ShopEntry> shop;
  Map<String, dynamic> xExt;

  Pack({
    PackManifest? manifest,
    List<Monster>? monsters,
    List<Skill>? skills,
    List<Equipment>? equipments,
    List<Technique>? techniques,
    List<GameItem>? items,
    List<Activity>? activities,
    List<DropTable>? dropTables,
    List<RealmDef>? realms,
    List<ShopEntry>? shop,
    Map<String, dynamic>? xExt,
  })  : manifest = manifest ?? PackManifest(),
        monsters = monsters ?? <Monster>[],
        skills = skills ?? <Skill>[],
        equipments = equipments ?? <Equipment>[],
        techniques = techniques ?? <Technique>[],
        items = items ?? <GameItem>[],
        activities = activities ?? <Activity>[],
        dropTables = dropTables ?? <DropTable>[],
        realms = realms ?? <RealmDef>[],
        shop = shop ?? <ShopEntry>[],
        xExt = xExt ?? <String, dynamic>{};

  factory Pack.fromJson(Map<String, dynamic> j) => Pack(
        manifest: PackManifest.fromJson(_asMap(j['manifest'])),
        monsters: _asMapList(j['monsters']).map(Monster.fromJson).toList(),
        skills: _asMapList(j['skills']).map(Skill.fromJson).toList(),
        equipments: _asMapList(j['equipments']).map(Equipment.fromJson).toList(),
        techniques: _asMapList(j['techniques']).map(Technique.fromJson).toList(),
        items: _asMapList(j['items']).map(GameItem.fromJson).toList(),
        activities: _asMapList(j['activities']).map(Activity.fromJson).toList(),
        dropTables: _asMapList(j['dropTables']).map(DropTable.fromJson).toList(),
        realms: _asMapList(j['realms']).map(RealmDef.fromJson).toList(),
        shop: _asMapList(j['shop']).map(ShopEntry.fromJson).toList(),
        xExt: _asMap(j['x-ext']),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'manifest': manifest.toJson(),
        if (monsters.isNotEmpty) 'monsters': monsters.map((e) => e.toJson()).toList(),
        if (skills.isNotEmpty) 'skills': skills.map((e) => e.toJson()).toList(),
        if (equipments.isNotEmpty) 'equipments': equipments.map((e) => e.toJson()).toList(),
        if (techniques.isNotEmpty) 'techniques': techniques.map((e) => e.toJson()).toList(),
        if (items.isNotEmpty) 'items': items.map((e) => e.toJson()).toList(),
        if (activities.isNotEmpty) 'activities': activities.map((e) => e.toJson()).toList(),
        if (dropTables.isNotEmpty) 'dropTables': dropTables.map((e) => e.toJson()).toList(),
        if (realms.isNotEmpty) 'realms': realms.map((e) => e.toJson()).toList(),
        if (shop.isNotEmpty) 'shop': shop.map((e) => e.toJson()).toList(),
        if (xExt.isNotEmpty) 'x-ext': xExt,
      };

  Pack copy() => Pack(
        manifest: manifest.copy(),
        monsters: monsters.map((e) => e.copy()).toList(),
        skills: skills.map((e) => e.copy()).toList(),
        equipments: equipments.map((e) => e.copy()).toList(),
        techniques: techniques.map((e) => e.copy()).toList(),
        items: items.map((e) => e.copy()).toList(),
        activities: activities.map((e) => e.copy()).toList(),
        dropTables: dropTables.map((e) => e.copy()).toList(),
        realms: realms.map((e) => e.copy()).toList(),
        shop: shop.map((e) => e.copy()).toList(),
        xExt: Map<String, dynamic>.from(xExt),
      );

  int get totalEntities =>
      monsters.length +
      skills.length +
      equipments.length +
      techniques.length +
      items.length +
      activities.length +
      dropTables.length +
      realms.length +
      shop.length;

  String get summary =>
      '${monsters.length} 怪物 · ${activities.length} 活动 · ${items.length} 道具';
}
