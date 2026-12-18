import 'package:flutter_test/flutter_test.dart';
import 'package:changsheng_studio/data/models.dart';
import 'package:changsheng_studio/data/validator.dart';

void main() {
  group('配置包校验', () {
    test('空包只报 manifest 的问题', () {
      final pack = Pack(manifest: PackManifest(id: '', name: '', version: '1'));
      final issues = PackValidator().validate(pack);
      expect(issues, isNotEmpty);
      expect(issues.any((i) => i.path == '/manifest/id'), isTrue);
      expect(issues.any((i) => i.path == '/manifest/version'), isTrue);
    });

    test('合法包通过校验', () {
      final pack = Pack(
        manifest: PackManifest(id: 'local.pack.demo', name: '演示包', version: '1.0.0'),
        monsters: <Monster>[
          Monster(
            id: 'mob_one',
            name: '测试怪',
            tier: 'normal',
            stats: Stats(hp: 100, atk: 10, def: 5, spd: 50),
            drops: <DropEntry>[DropEntry(item: 'equip_frag', min: 1, max: 2)],
          ),
        ],
      );
      expect(PackValidator().validate(pack), isEmpty);
    });

    test('引用了不存在的技能会被拦下', () {
      final pack = Pack(
        manifest: PackManifest(id: 'local.pack.bad', name: '坏包', version: '1.0.0'),
        monsters: <Monster>[
          Monster(id: 'mob_two', name: '怪', stats: Stats(), skills: <String>['nope_skill']),
        ],
      );
      final issues = PackValidator().validate(pack);
      expect(issues.any((i) => i.message.contains('nope_skill')), isTrue);
    });

    test('掉落 min 大于 max 会被拦下', () {
      final pack = Pack(
        manifest: PackManifest(id: 'local.pack.range', name: '区间包', version: '1.0.0'),
        monsters: <Monster>[
          Monster(
            id: 'mob_three',
            name: '怪',
            stats: Stats(),
            drops: <DropEntry>[DropEntry(item: 'equip_frag', min: 5, max: 1)],
          ),
        ],
      );
      final issues = PackValidator().validate(pack);
      expect(issues.any((i) => i.message.contains('min(5)')), isTrue);
    });

    test('内置境界材料视为合法引用', () {
      expect(isBuiltinItem('m_base_引息'), isTrue);
      expect(isBuiltinItem('m_stage_合道'), isTrue);
      expect(isBuiltinItem('not_a_real_item'), isFalse);
    });
  });

  group('序列化往返', () {
    test('导出再导入后结构一致', () {
      final pack = Pack(
        manifest: PackManifest(id: 'local.pack.roundtrip', name: '往返', version: '2.0.0'),
        skills: <Skill>[Skill(id: 'sk_one', name: '技能', dmg: 120)],
      );
      final json = pack.toJson();
      final back = Pack.fromJson(json);
      expect(back.manifest.id, pack.manifest.id);
      expect(back.manifest.version, '2.0.0');
      expect(back.skills.single.dmg, 120);
    });

    test('x-ext 扩展字段不会丢失', () {
      final pack = Pack(
        manifest: PackManifest(id: 'local.pack.ext', name: '扩展', version: '1.0.0'),
        xExt: <String, dynamic>{'community_note': 'hello'},
      );
      final back = Pack.fromJson(pack.toJson());
      expect(back.xExt['community_note'], 'hello');
    });
  });
}
