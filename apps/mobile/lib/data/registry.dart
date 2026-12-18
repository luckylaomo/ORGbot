/// 全部实体的「类型定义」注册表。
///
/// 有了它，配置包详情页只要遍历这个列表就能渲染出所有内容分区，
/// 新增一类实体只需要在这里加一项，不用改详情页。
library;

import 'package:flutter/material.dart';

import 'models.dart';
import 'specs.dart';
import 'field_spec.dart';

/// 一类可编辑内容。
class EntityRegistryEntry {
  final String key;

  /// 分区标题，如「怪物」。
  final String label;

  final IconData icon;

  /// 该实体是否属于"系统配置"（全局单例性质，玩家改数值而不是增删）。
  final bool system;

  /// 统计数量。
  final int Function(Pack pack) countOf;

  const EntityRegistryEntry({
    required this.key,
    required this.label,
    required this.icon,
    required this.countOf,
    this.system = false,
  });
}

/// 一类实体的编辑描述：列表怎么取、新建什么、用什么字段、怎么识别。
class EntityKind<T> {
  final String label;
  final String addLabel;
  final List<T> Function(Pack pack) listOf;
  final T Function() create;
  final String Function(T item) titleOf;
  final String Function(T item) subtitleOf;
  final List<FieldSpec<T>> Function() specs;
  final String Function(T item) idOf;

  const EntityKind({
    required this.label,
    required this.addLabel,
    required this.listOf,
    required this.create,
    required this.titleOf,
    required this.subtitleOf,
    required this.specs,
    required this.idOf,
  });
}

/// 内容类实体（可自由增删）。
const List<EntityRegistryEntry> kContentEntities = <EntityRegistryEntry>[
  EntityRegistryEntry(
    key: 'monsters',
    label: '怪物',
    icon: Icons.cruelty_free_outlined,
    countOf: _countMonsters,
  ),
  EntityRegistryEntry(
    key: 'activities',
    label: '活动',
    icon: Icons.event_outlined,
    countOf: _countActivities,
  ),
  EntityRegistryEntry(
    key: 'equipments',
    label: '装备',
    icon: Icons.shield_outlined,
    countOf: _countEquipments,
  ),
  EntityRegistryEntry(
    key: 'techniques',
    label: '功法',
    icon: Icons.menu_book_outlined,
    countOf: _countTechniques,
  ),
  EntityRegistryEntry(
    key: 'skills',
    label: '技能',
    icon: Icons.auto_awesome_outlined,
    countOf: _countSkills,
  ),
  EntityRegistryEntry(
    key: 'items',
    label: '道具',
    icon: Icons.inventory_2_outlined,
    countOf: _countItems,
  ),
  EntityRegistryEntry(
    key: 'dropTables',
    label: '掉落表',
    icon: Icons.list_alt_outlined,
    countOf: _countDropTables,
  ),
];

/// 系统配置类实体。
const List<EntityRegistryEntry> kSystemEntities = <EntityRegistryEntry>[
  EntityRegistryEntry(
    key: 'realms',
    label: '境界体系',
    icon: Icons.trending_up,
    system: true,
    countOf: _countRealms,
  ),
  EntityRegistryEntry(
    key: 'shop',
    label: '商店定价',
    icon: Icons.storefront_outlined,
    system: true,
    countOf: _countShop,
  ),
];

int _countMonsters(Pack p) => p.monsters.length;
int _countActivities(Pack p) => p.activities.length;
int _countEquipments(Pack p) => p.equipments.length;
int _countTechniques(Pack p) => p.techniques.length;
int _countSkills(Pack p) => p.skills.length;
int _countItems(Pack p) => p.items.length;
int _countDropTables(Pack p) => p.dropTables.length;
int _countRealms(Pack p) => p.realms.length;
int _countShop(Pack p) => p.shop.length;

// ---------------------------------------------------------------------------
// 各实体的 EntityKind（供列表页使用）
// ---------------------------------------------------------------------------

/// 装备
final EntityKind<Equipment> equipmentKind = EntityKind<Equipment>(
  label: '装备',
  addLabel: '新建装备',
  listOf: (p) => p.equipments,
  create: () => Equipment(id: 'new_equipment', name: '新装备'),
  titleOf: (e) => e.name.isEmpty ? e.id : e.name,
  subtitleOf: (e) => '${e.slotLabel} · ${e.quality} · 强化至 +${e.maxEnhance}',
  specs: equipmentSpecs,
  idOf: (e) => e.id,
);

/// 功法
final EntityKind<Technique> techniqueKind = EntityKind<Technique>(
  label: '功法',
  addLabel: '新建功法',
  listOf: (p) => p.techniques,
  create: () => Technique(id: 'new_technique', name: '新功法'),
  titleOf: (t) => t.name.isEmpty ? t.id : t.name,
  subtitleOf: (t) => '${t.school} · ${t.quality} · ${t.rankMax} 阶',
  specs: techniqueSpecs,
  idOf: (t) => t.id,
);

/// 技能
final EntityKind<Skill> skillKind = EntityKind<Skill>(
  label: '技能',
  addLabel: '新建技能',
  listOf: (p) => p.skills,
  create: () => Skill(id: 'new_skill', name: '新技能'),
  titleOf: (s) => s.name.isEmpty ? s.id : s.name,
  subtitleOf: (s) => '灵力 ${s.cost} · 冷却 ${s.cd} · 系数 ${s.dmg}',
  specs: skillSpecs,
  idOf: (s) => s.id,
);

/// 道具
final EntityKind<GameItem> itemKind = EntityKind<GameItem>(
  label: '道具',
  addLabel: '新建道具',
  listOf: (p) => p.items,
  create: () => GameItem(id: 'new_item', name: '新道具'),
  titleOf: (i) => i.name.isEmpty ? i.id : i.name,
  subtitleOf: (i) => '${i.categoryLabel} · ${i.quality} · 堆叠 ${i.stackMax}',
  specs: itemSpecs,
  idOf: (i) => i.id,
);

/// 境界
final EntityKind<RealmDef> realmKind = EntityKind<RealmDef>(
  label: '境界',
  addLabel: '新增境界',
  listOf: (p) => p.realms,
  create: () => RealmDef(realm: 1, name: '新境界'),
  titleOf: (r) => '第 ${r.realm} 境 · ${r.name}',
  subtitleOf: (r) => '气血 ${r.hpBase} · 攻击 ${r.atkBase} · 突破 ${r.breakthroughPct}%',
  specs: realmSpecs,
  idOf: (r) => '${r.realm}',
);

/// 商店
final EntityKind<ShopEntry> shopKind = EntityKind<ShopEntry>(
  label: '商品',
  addLabel: '新增商品',
  listOf: (p) => p.shop,
  create: () => ShopEntry(id: 'new_shop_item', item: 'huichun', name: '新商品'),
  titleOf: (s) => s.name.isEmpty ? s.id : s.name,
  subtitleOf: (s) => '${s.price} ${s.currencyLabel} · ${s.periodLabel} ${s.periodLimit}',
  specs: shopSpecs,
  idOf: (s) => s.id,
);

/// 掉落表
final EntityKind<DropTable> dropTableKind = EntityKind<DropTable>(
  label: '掉落表',
  addLabel: '新建掉落表',
  listOf: (p) => p.dropTables,
  create: () => DropTable(id: 'new_drop_table', name: '新掉落表'),
  titleOf: (d) => d.name.isEmpty ? d.id : d.name,
  subtitleOf: (d) => '${d.entries.length} 项掉落',
  specs: () => <FieldSpec<DropTable>>[
    FieldSpec<DropTable>(
      label: '名称',
      kind: FieldKind.text,
      section: '基础',
      read: (d) => d.name,
      write: (d, v) => d.name = v as String,
    ),
    FieldSpec<DropTable>(
      label: 'id',
      kind: FieldKind.text,
      section: '基础',
      monospace: true,
      read: (d) => d.id,
      write: (d, v) => d.id = (v as String).trim(),
    ),
  ],
  idOf: (d) => d.id,
);
