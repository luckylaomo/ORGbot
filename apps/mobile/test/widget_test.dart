import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:changsheng_studio/core/theme.dart';
import 'package:changsheng_studio/widgets/common.dart';

void main() {
  group('主题构建', () {
    test('浅色与深色主题都能正常构建', () {
      for (final seed in D.accentPresets) {
        expect(AppTheme.light(seed).colorScheme.brightness, Brightness.light);
        expect(AppTheme.dark(seed).colorScheme.brightness, Brightness.dark);
      }
    });

    test('主色预设数量与设置页选项一致', () {
      expect(D.accentPresets.length, greaterThanOrEqualTo(6));
    });
  });

  group('通用组件', () {
    testWidgets('空状态显示标题与说明', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EmptyState(
              icon: Icons.layers_outlined,
              title: '还没有配置包',
              message: '新建一个开始',
              action: FilledButton(onPressed: () {}, child: const Text('新建')),
            ),
          ),
        ),
      );
      expect(find.text('还没有配置包'), findsOneWidget);
      expect(find.text('新建一个开始'), findsOneWidget);
      expect(find.text('新建'), findsOneWidget);
    });

    testWidgets('校验芯片在通过时显示校验通过', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: IssueChip(issueCount: 0))),
      );
      expect(find.text('校验通过'), findsOneWidget);
    });

    testWidgets('校验芯片在失败时显示问题条数', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: IssueChip(issueCount: 3))),
      );
      expect(find.text('3 个问题'), findsOneWidget);
    });

    testWidgets('可折叠分区默认展开并能收起', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SectionCard(
              title: '基础',
              children: <Widget>[Text('内容一')],
            ),
          ),
        ),
      );
      expect(find.text('内容一'), findsOneWidget);
      await tester.tap(find.text('基础'));
      await tester.pumpAndSettle();
      expect(find.text('内容一'), findsNothing);
    });
  });
}
