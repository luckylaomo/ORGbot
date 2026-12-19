import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:changsheng_studio/data/org/card.dart';
import 'package:changsheng_studio/org/theme.dart';
import 'package:changsheng_studio/org/ui.dart';

void main() {
  group('主题构建', () {
    test('浅色与深色主题都能正常构建', () {
      for (final seed in D.accentPresets) {
        expect(AppTheme.light(seed).colorScheme.brightness, Brightness.light);
        expect(AppTheme.dark(seed).colorScheme.brightness, Brightness.dark);
      }
    });
  });

  group('卡片渲染', () {
    test('markdown 输出包含标题与进度条', () {
      final card = CardModel(
        blocks: <CardBlock>[
          CardBlock(type: CardBlockType.title, text: '第 3 回合'),
          CardBlock(
            type: CardBlockType.progress,
            label: '气血',
            value: 820,
            max: 1200,
          ),
        ],
      );
      final md = card.toMarkdown();
      expect(md.contains('第 3 回合'), isTrue);
      expect(md.contains('气血'), isTrue);
    });

    test('空卡片会报出缺少内容的问题', () {
      final card = CardModel();
      expect(card.validate(), isNotEmpty);
    });
  });

  group('通用组件', () {
    testWidgets('空状态显示标题与说明', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: EmptyView(
              icon: Icons.layers_outlined,
              title: '还没有机器人',
              message: '点右下角添加',
            ),
          ),
        ),
      );
      expect(find.text('还没有机器人'), findsOneWidget);
    });

    testWidgets('标签组件渲染文字', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: Tag(text: '在线'))),
      );
      expect(find.text('在线'), findsOneWidget);
    });
  });
}
