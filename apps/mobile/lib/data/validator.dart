/// 客户端校验：[cli.mjs] 的 Dart 镜像，用于编辑时即时反馈。
///
/// 与 Node 版保持同一套规则，避免"APP 说没问题、机器人拒收"。
/// 差异：这里不解析 JSON Schema 文件，规则直接写成代码，速度快、可离线。
library;

import 'models.dart';

class Issue {
  final String path;
  final String message;

  const Issue(this.path, this.message);

  @override
  String toString() => '$path: $message';
}

const Set<String> kBuiltinItems = {
  'huichun', 'pozhen_ding', 'zhenmai', 'dunying_fu', 'huanhun', 'jujing',
  'wudao_page', 'wudao_sha', 'xi_gen_sha', 'chuan_cheng_shi', 'tanmai', 'bidu',
  'huicheng', 'equip_frag', 'wash_sand', 'seed_rice', 'seed_huoling', 'seed_ninglu',
  'herb', 'herb_rare', 'meal', 'g_herb_spirit', 'g_ore_iron', 'g_ore_copper',
  'g_fish_river', 'g_relic_clue', 'boss_token', 'relic_frag', 'season_token', 'raid_mat',
};

const Set<String> kBuiltinSkills = {'yinqi', 'diaoxi', 'guanmai', 'lieyan', 'xuangui'};

final RegExp _idPattern = RegExp(r'^[a-z][a-z0-9_\u4e00-\u9fff]{1,47}$');
final RegExp _packIdPattern = RegExp(r'^[a-z][a-z0-9_.-]{2,63}$');
final RegExp _semverPattern = RegExp(r'^\d+\.\d+\.\d+$');
final RegExp _builtinItemPattern = RegExp(r'^m_(base|stage|elite|boss)_[^\s]{1,8}$');

bool isBuiltinItem(String id) => kBuiltinItems.contains(id) || _builtinItemPattern.hasMatch(id);

const Set<String> kQualities = {
  '凡品', '黄品', '玄品', '地品', '天品', '仙品', '神品', '道品', '纪元',
};

class PackValidator {
  final List<Issue> issues = <Issue>[];

  void _add(String path, String message) => issues.add(Issue(path, message));

  void _checkId(String path, String id) {
    if (!_idPattern.hasMatch(id)) _add(path, 'id 需小写字母开头，只含小写字母/数字/下划线，长度 2-48');
  }

  void _checkName(String path, String name) {
    if (name.trim().isEmpty) _add(path, '名称不能为空');
    if (name.runes.length > 24) _add(path, '名称最多 24 个字符');
  }

  void _checkQuality(String path, String quality) {
    if (!kQualities.contains(quality)) _add(path, '品级必须是 ${kQualities.join(' / ')}，实际是 "$quality"');
  }

  void _checkDuplicateIds<T>(String label, List<T> list, String Function(T) idOf) {
    final seen = <String, int>{};
    for (var i = 0; i < list.length; i++) {
      final id = idOf(list[i]);
      if (seen.containsKey(id)) {
        _add('/$label/$i/id', 'id "$id" 与第 ${seen[id]} 项重复');
      } else {
        seen[id] = i;
      }
    }
  }

  /// 执行完整校验。返回问题列表（空表示通过）。
  List<Issue> validate(Pack pack) {
    issues.clear();
    _manifest(pack.manifest);
    _entities(pack);
    _crossReferences(pack);
    return List<Issue>.unmodifiable(issues);
  }

  void _manifest(PackManifest m) {
    if (!_packIdPattern.hasMatch(m.id)) {
      _add('/manifest/id', '包 id 需小写字母开头，建议使用 作者.内容名 形式');
    }
    if (m.name.trim().isEmpty) _add('/manifest/name', '包名不能为空');
    if (!_semverPattern.hasMatch(m.version)) _add('/manifest/version', '版本号必须形如 1.0.0');
    if (m.schemaVersion < 1 || m.schemaVersion > 99) {
      _add('/manifest/schemaVersion', 'schemaVersion 需在 1-99 之间');
    }
    if (m.priority < 0 || m.priority > 100) _add('/manifest/priority', '优先级需在 0-100 之间');
  }

  void _entities(Pack p) {
    _checkDuplicateIds('monsters', p.monsters, (Monster e) => e.id);
    _checkDuplicateIds('skills', p.skills, (Skill e) => e.id);
    _checkDuplicateIds('equipments', p.equipments, (Equipment e) => e.id);
    _checkDuplicateIds('techniques', p.techniques, (Technique e) => e.id);
    _checkDuplicateIds('items', p.items, (GameItem e) => e.id);
    _checkDuplicateIds('activities', p.activities, (Activity e) => e.id);
    _checkDuplicateIds('dropTables', p.dropTables, (DropTable e) => e.id);

    for (var i = 0; i < p.monsters.length; i++) {
      final m = p.monsters[i];
      _checkId('/monsters/$i/id', m.id);
      _checkName('/monsters/$i/name', m.name);
      if (m.stats.hp < 1) _add('/monsters/$i/stats/hp', '生命至少为 1');
      if (m.stats.atk < 0) _add('/monsters/$i/stats/atk', '攻击不能为负');
      if (m.stats.def < 0) _add('/monsters/$i/stats/def', '防御不能为负');
      if (m.stats.spd < 0) _add('/monsters/$i/stats/spd', '速度不能为负');
      if (!Monster.tierLabels.containsKey(m.tier)) {
        _add('/monsters/$i/tier', 'tier 必须是 normal / elite / boss / shura');
      }
      if (m.scaling != null && m.scaling!.mode == 'realm') {
        if (m.scaling!.base < 1 || m.scaling!.base > 31) {
          _add('/monsters/$i/scaling/base', '基准境界需在 1-31 之间');
        }
        if (m.scaling!.perStage < 0 || m.scaling!.perStage > 5) {
          _add('/monsters/$i/scaling/perStage', '每阶增幅需在 0-5 之间');
        }
      }
      for (var j = 0; j < m.drops.length; j++) {
        final d = m.drops[j];
        if (d.min > d.max) _add('/monsters/$i/drops/$j', 'min(${d.min}) 不能大于 max(${d.max})');
        if (d.chance < 0 || d.chance > 100) _add('/monsters/$i/drops/$j/chance', '概率需在 0-100');
      }
    }

    for (var i = 0; i < p.skills.length; i++) {
      final s = p.skills[i];
      _checkId('/skills/$i/id', s.id);
      _checkName('/skills/$i/name', s.name);
      _checkQuality('/skills/$i/quality', s.quality);
      if (!['main', 'support', 'passive'].contains(s.act)) {
        _add('/skills/$i/act', 'act 必须是 main / support / passive');
      }
      if (s.cost < 0 || s.cost > 10) _add('/skills/$i/cost', '灵力消耗需在 0-10');
      if (s.cd < 0 || s.cd > 20) _add('/skills/$i/cd', '冷却需在 0-20');
    }

    for (var i = 0; i < p.equipments.length; i++) {
      final e = p.equipments[i];
      _checkId('/equipments/$i/id', e.id);
      _checkName('/equipments/$i/name', e.name);
      _checkQuality('/equipments/$i/quality', e.quality);
      if (!Equipment.slotLabels.containsKey(e.slot)) {
        _add('/equipments/$i/slot', '未知部位 "${e.slot}"');
      }
      if (e.maxEnhance < 0 || e.maxEnhance > 10) _add('/equipments/$i/maxEnhance', '强化上限需在 0-10');
      if (e.realmMin < 1 || e.realmMin > 31) _add('/equipments/$i/realmMin', '境界需求需在 1-31');
    }

    for (var i = 0; i < p.techniques.length; i++) {
      final t = p.techniques[i];
      _checkId('/techniques/$i/id', t.id);
      _checkName('/techniques/$i/name', t.name);
      _checkQuality('/techniques/$i/quality', t.quality);
      if (t.rankMax < 1 || t.rankMax > 9) _add('/techniques/$i/rankMax', '阶数上限需在 1-9');
    }

    for (var i = 0; i < p.items.length; i++) {
      final it = p.items[i];
      _checkId('/items/$i/id', it.id);
      _checkName('/items/$i/name', it.name);
      _checkQuality('/items/$i/quality', it.quality);
      if (!GameItem.categoryLabels.containsKey(it.category)) {
        _add('/items/$i/category', '未知分类 "${it.category}"');
      }
      if (it.stackMax < 1 || it.stackMax > 99999) _add('/items/$i/stackMax', '堆叠上限需在 1-99999');
    }

    for (var i = 0; i < p.realms.length; i++) {
      final r = p.realms[i];
      if (r.realm < 1 || r.realm > 31) _add('/realms/$i/realm', '境界序号需在 1-31 之间');
      if (r.name.trim().isEmpty) _add('/realms/$i/name', '境界名不能为空');
      if (!RegExp(r'^\d+$').hasMatch(r.expNeed)) {
        _add('/realms/$i/expNeed', '修为需求必须是非负整数字符串');
      }
      if (r.hpBase < 1) _add('/realms/$i/hpBase', '基础气血至少为 1');
      if (r.atkBase < 0) _add('/realms/$i/atkBase', '基础攻击不能为负');
      if (r.defBase < 0) _add('/realms/$i/defBase', '基础防御不能为负');
      if (r.breakthroughPct < 0 || r.breakthroughPct > 100) {
        _add('/realms/$i/breakthroughPct', '突破成功率需在 0-100 之间');
      }
    }

    for (var i = 0; i < p.shop.length; i++) {
      final sh = p.shop[i];
      _checkId('/shop/$i/id', sh.id);
      if (sh.item.trim().isEmpty) _add('/shop/$i/item', '必须指定发放物品');
      if (sh.price < 0) _add('/shop/$i/price', '价格不能为负');
      if (!ShopEntry.currencyLabels.containsKey(sh.currency)) {
        _add('/shop/$i/currency', '未知货币 "${sh.currency}"');
      }
      if (!ShopEntry.periodLabels.containsKey(sh.period)) {
        _add('/shop/$i/period', '未知限购周期 "${sh.period}"');
      }
      if (sh.periodLimit < 0) _add('/shop/$i/periodLimit', '限购数量不能为负');
    }

    for (var i = 0; i < p.activities.length; i++) {
      final a = p.activities[i];
      _checkId('/activities/$i/id', a.id);
      _checkName('/activities/$i/name', a.name);
      if (a.stages.isEmpty) _add('/activities/$i/stages', '活动至少需要一个阶段');
      if (!ActivityTrigger.kindLabels.containsKey(a.trigger.kind)) {
        _add('/activities/$i/trigger/kind', '未知触发方式 "${a.trigger.kind}"');
      }
      for (var j = 0; j < a.stages.length; j++) {
        _checkId('/activities/$i/stages/$j/id', a.stages[j].id);
        _checkName('/activities/$i/stages/$j/title', a.stages[j].title);
      }
    }
  }

  void _crossReferences(Pack p) {
    final itemIds = p.items.map((e) => e.id).toSet();
    final skillIds = p.skills.map((e) => e.id).toSet();
    bool itemExists(String id) => itemIds.contains(id) || isBuiltinItem(id);
    bool skillExists(String id) => skillIds.contains(id) || kBuiltinSkills.contains(id);

    // id 不能跨类别重复，否则机器人加载时会互相覆盖。
    final global = <String, String>{};
    void claim(List<String> ids, String label) {
      for (final id in ids) {
        final prev = global[id];
        if (prev != null && prev != label) {
          _add('/', 'id "$id" 同时出现在 $prev 与 $label');
        } else {
          global[id] = label;
        }
      }
    }

    claim(p.monsters.map((e) => e.id).toList(), 'monsters');
    claim(p.skills.map((e) => e.id).toList(), 'skills');
    claim(p.equipments.map((e) => e.id).toList(), 'equipments');
    claim(p.techniques.map((e) => e.id).toList(), 'techniques');
    claim(p.items.map((e) => e.id).toList(), 'items');
    claim(p.activities.map((e) => e.id).toList(), 'activities');
    claim(p.dropTables.map((e) => e.id).toList(), 'dropTables');

    // 境界序号必须唯一，否则加载时后一个会覆盖前一个。
    final realmSeen = <int, int>{};
    for (var i = 0; i < p.realms.length; i++) {
      final n = p.realms[i].realm;
      if (realmSeen.containsKey(n)) {
        _add('/realms/$i/realm', '境界序号 $n 与第 ${realmSeen[n]} 项重复');
      } else {
        realmSeen[n] = i;
      }
    }

    for (var i = 0; i < p.shop.length; i++) {
      final sh = p.shop[i];
      if (sh.item.isNotEmpty && !itemExists(sh.item)) {
        _add('/shop/$i/item', '商品发放的物品 "${sh.item}" 不存在');
      }
    }

    for (var i = 0; i < p.monsters.length; i++) {
      final m = p.monsters[i];
      for (var j = 0; j < m.skills.length; j++) {
        if (!skillExists(m.skills[j])) {
          _add('/monsters/$i/skills/$j', '技能 "${m.skills[j]}" 既不在本包，也不是内置技能');
        }
      }
      for (var j = 0; j < m.drops.length; j++) {
        if (!itemExists(m.drops[j].item)) {
          _add('/monsters/$i/drops/$j/item', '物品 "${m.drops[j].item}" 不存在');
        }
      }
      final ai = m.ai;
      if (ai != null) {
        final intentIds = ai.intents.map((e) => e.id).toSet();
        for (var j = 0; j < ai.intents.length; j++) {
          final intent = ai.intents[j];
          if (intent.after.isNotEmpty && !intentIds.contains(intent.after)) {
            _add('/monsters/$i/ai/intents/$j/after', '前置意图 "${intent.after}" 未定义');
          }
          if (intent.skill.isNotEmpty && !skillExists(intent.skill)) {
            _add('/monsters/$i/ai/intents/$j/skill', '意图技能 "${intent.skill}" 不存在');
          }
        }
        for (var j = 0; j < ai.interruptible.length; j++) {
          if (!intentIds.contains(ai.interruptible[j])) {
            _add('/monsters/$i/ai/interruptible/$j', '可打断意图 "${ai.interruptible[j]}" 未定义');
          }
        }
      }
    }

    for (var i = 0; i < p.realms.length; i++) {
      final r = p.realms[i];
      if (r.realm < 1 || r.realm > 31) _add('/realms/$i/realm', '境界序号需在 1-31 之间');
      if (r.name.trim().isEmpty) _add('/realms/$i/name', '境界名不能为空');
      if (!RegExp(r'^\d+$').hasMatch(r.expNeed)) {
        _add('/realms/$i/expNeed', '修为需求必须是非负整数字符串');
      }
      if (r.hpBase < 1) _add('/realms/$i/hpBase', '基础气血至少为 1');
      if (r.atkBase < 0) _add('/realms/$i/atkBase', '基础攻击不能为负');
      if (r.defBase < 0) _add('/realms/$i/defBase', '基础防御不能为负');
      if (r.breakthroughPct < 0 || r.breakthroughPct > 100) {
        _add('/realms/$i/breakthroughPct', '突破成功率需在 0-100 之间');
      }
    }

    for (var i = 0; i < p.shop.length; i++) {
      final sh = p.shop[i];
      _checkId('/shop/$i/id', sh.id);
      if (sh.item.trim().isEmpty) _add('/shop/$i/item', '必须指定发放物品');
      if (sh.price < 0) _add('/shop/$i/price', '价格不能为负');
      if (!ShopEntry.currencyLabels.containsKey(sh.currency)) {
        _add('/shop/$i/currency', '未知货币 "${sh.currency}"');
      }
      if (!ShopEntry.periodLabels.containsKey(sh.period)) {
        _add('/shop/$i/period', '未知限购周期 "${sh.period}"');
      }
      if (sh.periodLimit < 0) _add('/shop/$i/periodLimit', '限购数量不能为负');
    }

    for (var i = 0; i < p.activities.length; i++) {
      final a = p.activities[i];
      final nodeIds = a.storyNodes.map((e) => e.id).toSet();
      for (var j = 0; j < a.storyNodes.length; j++) {
        final n = a.storyNodes[j];
        if (n.next.isNotEmpty && !nodeIds.contains(n.next)) {
          _add('/activities/$i/storyNodes/$j/next', 'next 指向的节点 "${n.next}" 不存在');
        }
        for (var k = 0; k < n.options.length; k++) {
          final o = n.options[k];
          if (o.next.isNotEmpty && !nodeIds.contains(o.next)) {
            _add('/activities/$i/storyNodes/$j/options/$k/next', '选项指向的节点 "${o.next}" 不存在');
          }
        }
      }
      void checkRewards(List<RewardEntry> list, String path) {
        for (var r = 0; r < list.length; r++) {
          if (!itemExists(list[r].item)) {
            _add('$path/$r/item', '奖励物品 "${list[r].item}" 不存在');
          }
          if (list[r].amount < 1) _add('$path/$r/amount', '数量至少为 1');
        }
      }

      for (var s = 0; s < a.stages.length; s++) {
        checkRewards(a.stages[s].rewards, '/activities/$i/stages/$s/rewards');
      }
      checkRewards(a.rewards.participation, '/activities/$i/rewards/participation');
      checkRewards(a.rewards.finalRewards, '/activities/$i/rewards/final');
    }
  }
}
