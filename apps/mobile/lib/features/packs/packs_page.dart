import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/store.dart';
import '../../widgets/common.dart';
import '../templates/template_gallery.dart';
import 'import_sheet.dart';
import 'pack_detail_page.dart';

/// 配置包列表：APP 的首页。
class PacksPage extends StatefulWidget {
  const PacksPage({super.key});

  @override
  State<PacksPage> createState() => _PacksPageState();
}

class _PacksPageState extends State<PacksPage> {
  final PackStore _store = PackStore.instance;
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('配置包'),
        actions: <Widget>[
          IconButton(
            tooltip: '模板库',
            icon: const Icon(Icons.dashboard_customize_outlined),
            onPressed: () => _openTemplates(context),
          ),
          IconButton(
            tooltip: '导入 JSON',
            icon: const Icon(Icons.file_download_outlined),
            onPressed: () => ImportSheet.show(context),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openTemplates(context),
        icon: const Icon(Icons.add),
        label: const Text('新建'),
      ),
      body: ListenableBuilder(
        listenable: _store,
        builder: (context, _) {
          final all = _store.packs;
          final list = _query.isEmpty
              ? all
              : all.where((p) =>
                  p.manifest.name.contains(_query) ||
                  p.manifest.id.toLowerCase().contains(_query.toLowerCase())).toList();

          return RefreshIndicator(
            onRefresh: () async {
              await _store.init();
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(T.s4, T.s2, T.s4, T.bottomBarSpace),
              children: <Widget>[
                const _ConnectionBanner(),
                const SizedBox(height: T.s3),
                TextField(
                  controller: _search,
                  decoration: InputDecoration(
                    hintText: '搜索包名或 id',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () {
                              _search.clear();
                              setState(() => _query = '');
                            },
                          ),
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
                const SizedBox(height: T.s3),
                if (_store.loadError != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: T.s3),
                    child: Text(
                      _store.loadError!,
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
                    ),
                  ),
                if (list.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: T.s8),
                    child: EmptyState(
                      icon: Icons.auto_awesome_outlined,
                      title: _query.isEmpty ? '从一个模板开始' : '没有匹配的配置包',
                      message: _query.isEmpty
                          ? '内置境界、怪物、装备、功法、技能、活动、商店七类模板。\n选一个复制成自己的，直接改数值，不需要写 JSON。'
                          : '换个关键词试试。',
                      action: _query.isEmpty
                          ? FilledButton.icon(
                              onPressed: () => _openTemplates(context),
                              icon: const Icon(Icons.dashboard_customize_outlined, size: 18),
                              label: const Text('浏览模板库'),
                            )
                          : null,
                    ),
                  )
                else
                  ...list.map((pack) => Padding(
                        padding: const EdgeInsets.only(bottom: T.s3),
                        child: _PackCard(pack: pack),
                      )),
              ],
            ),
          );
        },
      ),
    );
  }

  void _openTemplates(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const TemplateGalleryPage()),
    );
  }

  Future<void> _createPack() async {
    final controller = TextEditingController(text: '未命名配置包');
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('新建配置包'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: '包名'),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('创建'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    final pack = _store.blankPack(name: name);
    await _store.save(pack);
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => PackDetailPage(packId: pack.manifest.id)),
    );
  }
}

class _ConnectionBanner extends StatelessWidget {
  const _ConnectionBanner();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final store = PackStore.instance;
    final host = store.settings.botHost;
    final configured = store.settings.botToken.isNotEmpty;
    final color = configured ? const Color(0xFF3F8F5F) : theme.colorScheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: T.s3, vertical: T.s2 + 2),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(T.radiusSm),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: T.s2),
          Expanded(
            child: Text(
              configured ? '已配置机器人与 $host' : '未配置机器人 · 在「同步」里填写地址',
              style: theme.textTheme.bodySmall?.copyWith(color: color),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _PackCard extends StatelessWidget {
  final Pack pack;

  const _PackCard({required this.pack});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final store = PackStore.instance;
    final issues = store.validate(pack);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => PackDetailPage(packId: pack.manifest.id)),
        ),
        onLongPress: () => _showActions(context),
        child: Padding(
          padding: const EdgeInsets.all(T.s4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      pack.manifest.name,
                      style: theme.textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: T.s2),
                  _VersionBadge(version: pack.manifest.version),
                ],
              ),
              const SizedBox(height: T.s1),
              Text(
                pack.manifest.id,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: T.s2),
              Text(
                pack.summary,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: T.s3),
              Row(
                children: <Widget>[
                  IssueChip(issueCount: issues.length),
                  const Spacer(),
                  if (pack.manifest.author.isNotEmpty)
                    Text(
                      pack.manifest.author,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showActions(BuildContext context) async {
    final store = PackStore.instance;
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              leading: const Icon(Icons.copy_all_outlined),
              title: const Text('复制此包'),
              onTap: () async {
                Navigator.pop(ctx);
                await store.duplicate(pack.manifest.id);
              },
            ),
            ListTile(
              leading: const Icon(Icons.share_outlined),
              title: const Text('复制 JSON 到剪贴板'),
              onTap: () async {
                Navigator.pop(ctx);
                await Clipboard.setData(ClipboardData(text: store.exportString(pack)));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('已复制，可直接粘贴到 GitHub 或聊天')),
                  );
                }
              },
            ),
            ListTile(
              leading: Icon(Icons.delete_outline, color: Theme.of(ctx).colorScheme.error),
              title: Text('删除', style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
              onTap: () async {
                Navigator.pop(ctx);
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (d) => AlertDialog(
                    title: const Text('删除配置包'),
                    content: Text('「${pack.manifest.name}」及其历史版本会一起删除，不可恢复。'),
                    actions: <Widget>[
                      TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('取消')),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: Theme.of(d).colorScheme.error,
                        ),
                        onPressed: () => Navigator.pop(d, true),
                        child: const Text('删除'),
                      ),
                    ],
                  ),
                );
                if (ok == true) await store.delete(pack.manifest.id);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _VersionBadge extends StatelessWidget {
  final String version;

  const _VersionBadge({required this.version});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: T.s2, vertical: 2),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        'v$version',
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
