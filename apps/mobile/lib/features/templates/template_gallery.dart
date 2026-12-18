import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/store.dart';
import '../../data/templates.dart';
import '../../widgets/common.dart';
import '../packs/pack_detail_page.dart';

/// 模板库：首次启动的入口，也是"新建"的入口。
///
/// 玩家不需要有 JSON。选一个模板 → 自动复制成自己的包 → 直接进编辑器改。
class TemplateGalleryPage extends StatefulWidget {
  /// 是否作为首屏显示（决定是否显示返回按钮）。
  final bool asRoot;

  const TemplateGalleryPage({super.key, this.asRoot = false});

  @override
  State<TemplateGalleryPage> createState() => _TemplateGalleryPageState();
}

class _TemplateGalleryPageState extends State<TemplateGalleryPage> {
  final PackStore _store = PackStore.instance;
  String _category = '全部';

  List<String> get _categories {
    final set = <String>{'全部'};
    for (final t in kTemplates) {
      set.add(t.category);
    }
    return set.toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final list = _category == '全部'
        ? kTemplates
        : kTemplates.where((t) => t.category == _category).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('从模板开始'),
        automaticallyImplyLeading: !widget.asRoot,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(D.s4, D.s2, D.s4, D.bottomBarSpace),
        children: <Widget>[
          Text(
            '选一个起点，点一下就会复制成你自己的配置包，之后随便改。',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: D.s3),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _categories
                  .map((c) => Padding(
                        padding: const EdgeInsets.only(right: D.s2),
                        child: ChoiceChip(
                          label: Text(c),
                          selected: _category == c,
                          onSelected: (_) => setState(() => _category = c),
                        ),
                      ))
                  .toList(),
            ),
          ),
          const SizedBox(height: D.s3),
          ...list.map((tpl) => Padding(
                padding: const EdgeInsets.only(bottom: D.s3),
                child: _TemplateCard(
                  template: tpl,
                  onUse: () => _useTemplate(tpl),
                  onPreview: () => _previewTemplate(tpl),
                ),
              )),
        ],
      ),
    );
  }

  Future<void> _useTemplate(PackTemplate tpl) async {
    final pack = tpl.build();
    // 模板 id 会重复，加时间戳后缀保证每次都是新包。
    final stamp = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    pack.manifest.id = '${tpl.id}.$stamp';
    pack.manifest.name = tpl.name;
    pack.manifest.version = '0.1.0';
    pack.manifest.author = 'local';

    await _store.save(pack);
    if (!mounted) return;

    if (widget.asRoot) {
      // 首屏创建后直接替换成详情页，避免用户按返回又回到模板库。
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => PackDetailPage(packId: pack.manifest.id),
        ),
      );
    } else {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PackDetailPage(packId: pack.manifest.id),
        ),
      );
    }
  }

  void _previewTemplate(PackTemplate tpl) {
    final pack = tpl.build();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(D.s4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(tpl.name, style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: D.s1),
              Text(tpl.summary, style: Theme.of(ctx).textTheme.bodySmall),
              const SizedBox(height: D.s3),
              _summaryRows(ctx, pack),
              const SizedBox(height: D.s3),
              FilledButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  _useTemplate(tpl);
                },
                child: const Text('用这个模板'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _summaryRows(BuildContext context, Pack pack) {
    final theme = Theme.of(context);
    final rows = <String, int>{
      '境界': pack.realms.length,
      '怪物': pack.monsters.length,
      '装备': pack.equipments.length,
      '功法': pack.techniques.length,
      '技能': pack.skills.length,
      '道具': pack.items.length,
      '活动': pack.activities.length,
      '商品': pack.shop.length,
    }..removeWhere((_, v) => v == 0);

    if (rows.isEmpty) {
      return Text('空包', style: theme.textTheme.bodySmall);
    }
    return Wrap(
      spacing: D.s2,
      runSpacing: D.s2,
      children: rows.entries
          .map((e) => Container(
                padding: const EdgeInsets.symmetric(horizontal: D.s2 + 2, vertical: D.s1),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${e.key} ${e.value}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ))
          .toList(),
    );
  }
}

class _TemplateCard extends StatelessWidget {
  final PackTemplate template;
  final VoidCallback onUse;
  final VoidCallback onPreview;

  const _TemplateCard({
    required this.template,
    required this.onUse,
    required this.onPreview,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPreview,
        child: Padding(
          padding: const EdgeInsets.all(D.s4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(template.name, style: theme.textTheme.titleMedium),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: D.s2, vertical: 2),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      template.category,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: D.s1),
              Text(
                template.summary,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: D.s2),
              Wrap(
                spacing: D.s2,
                runSpacing: D.s1,
                children: template.highlights
                    .map((h) => Text(
                          '· $h',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ))
                    .toList(),
              ),
              const SizedBox(height: D.s2),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.tonal(
                  onPressed: onUse,
                  child: const Text('使用'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
