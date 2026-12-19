/// 插件列表页：已装插件 + 导入 zip。
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/org/plugin.dart';
import '../../data/org/plugin_store.dart';
import '../../org/theme.dart';
import '../../org/ui.dart';
import 'plugin_detail_page.dart';

class PluginsPage extends StatefulWidget {
  const PluginsPage({super.key});

  @override
  State<PluginsPage> createState() => _PluginsPageState();
}

class _PluginsPageState extends State<PluginsPage> {
  final PluginStore _store = PluginStore.instance;
  bool _loading = true;
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _store.init();
      if (mounted) setState(() => _loading = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('插件'),
        actions: <Widget>[
          IconButton(
            tooltip: '导入插件包',
            icon: const Icon(Icons.file_upload_outlined),
            onPressed: _pickAndInstall,
          ),
          IconButton(
            tooltip: '开发文档',
            icon: const Icon(Icons.menu_book_outlined),
            onPressed: () => _openDocs(context),
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'path') _importFromPathManually();
              if (v == 'docs') _openDocs(context);
            },
            itemBuilder: (ctx) => const <PopupMenuEntry<String>>[
              PopupMenuItem<String>(value: 'path', child: Text('按路径导入（进阶）')),
              PopupMenuItem<String>(value: 'docs', child: Text('插件开发文档')),
            ],
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: _store,
        builder: (context, _) {
          if (_loading) return const ListSkeleton(count: 3);
          final all = _store.plugins;
          final list = _query.isEmpty
              ? all
              : all
                  .where((p) =>
                      p.manifest.name.contains(_query) ||
                      p.manifest.id.toLowerCase().contains(_query.toLowerCase()))
                  .toList();

          if (all.isEmpty) {
            return EmptyView(
              icon: Icons.extension_outlined,
              title: '还没有插件',
              message: '插件是一个 zip 包，里面有界面定义和内容数据。\n可以从市场下载，或导入本地文件。',
              action: FilledButton.icon(
                onPressed: _pickAndInstall,
                icon: const Icon(Icons.file_upload_outlined, size: 18),
                label: const Text('导入插件包'),
              ),
            );
          }

          return Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(D.pageInset, D.s2, D.pageInset, D.s2),
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: '搜索插件',
                    prefixIcon: Icon(Icons.search, size: 20),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              Expanded(
                child: list.isEmpty
                    ? const EmptyView(icon: Icons.search_off, title: '没有匹配的插件')
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(
                            D.pageInset, 0, D.pageInset, D.bottomSpace),
                        itemCount: list.length,
                        separatorBuilder: (_, __) => const SizedBox(height: D.s3),
                        itemBuilder: (_, i) {
                          final p = list[i];
                          return StaggerIn(
                            index: i,
                            child: _PluginCard(
                              plugin: p,
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => PluginDetailPage(pluginId: p.id),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _pickAndInstall,
        icon: const Icon(Icons.add),
        label: const Text('导入'),
      ),
    );
  }

  void _openDocs(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const PluginDocsPage()),
    );
  }

  /// 通过系统文件选择器导入。
  ///
  /// 为什么必须用它：Android 11+ 启用了分区存储，App 即使拿到
  /// READ_EXTERNAL_STORAGE 也无法用普通路径打开共享存储里的任意文件，
  /// 直接 File(path) 读会抛 Permission denied (errno 13)。
  /// SAF（Storage Access Framework）由系统代为授权，不需要任何存储权限。
  Future<void> _pickAndInstall() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: <String>['zip'],
        withData: true, // 直接拿字节，避免再走一次路径读取
        allowMultiple: false,
      );
      if (result == null || result.files.isEmpty) return; // 用户取消

      final file = result.files.first;
      var bytes = file.bytes;

      // 个别机型只返回路径不给字节，这时才回退到读文件。
      if (bytes == null && file.path != null) {
        final f = File(file.path!);
        if (await f.exists()) bytes = await f.readAsBytes();
      }
      if (bytes == null) {
        _toast('读不到文件内容');
        return;
      }
      await _installBytes(bytes, file.name);
    } on PluginFormatException catch (err) {
      _toast('不是有效的插件包：${err.message}');
    } catch (err) {
      _toast('导入失败：$err');
    }
  }

  Future<void> _installBytes(Uint8List bytes, String name) async {
    if (bytes.isEmpty) {
      _toast('$name 是空文件');
      return;
    }
    final installed = await _store.installFromZip(bytes);
    if (!mounted) return;
    _toast('已安装「${installed.manifest.name}」');
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PluginDetailPage(pluginId: installed.id),
      ),
    );
  }

  /// 备用导入：手工填路径。
  ///
  /// 只在文件位于 App 自己的目录（可以读）时有用。共享存储的路径会失败，
  /// 所以这里把原因写清楚，避免再次出现"导入失败"却不知道为什么。
  Future<void> _importFromPathManually() async {
    final controller = TextEditingController();
    final path = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('按路径导入'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Text(
              'Android 11 起，系统不允许 App 直接读取下载目录里的文件。\n'
              '请优先用「选择文件」导入。\n\n'
              '只有位于 App 私有目录的文件可以用路径读取。',
              style: TextStyle(fontSize: 12.5, height: 1.5),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              decoration: const InputDecoration(hintText: '/数据/路径/xxx.zip'),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('读取'),
          ),
        ],
      ),
    );
    if (path == null || path.isEmpty) return;
    try {
      final file = File(path);
      if (!await file.exists()) {
        _toast('找不到文件');
        return;
      }
      await _installBytes(await file.readAsBytes(), path.split('/').last);
    } on PathAccessException {
      _toast('系统拒绝了访问该路径，请改用「选择文件」');
    } on PluginFormatException catch (err) {
      _toast('不是有效的插件包：${err.message}');
    } catch (err) {
      _toast('导入失败：$err');
    }
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }
}

class _PluginCard extends StatelessWidget {
  final InstalledPlugin plugin;
  final VoidCallback onTap;

  const _PluginCard({required this.plugin, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final m = plugin.manifest;

    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(D.s4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  m.name.isEmpty ? '?' : m.name.substring(0, 1),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: D.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            m.name,
                            style: theme.textTheme.titleMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: D.s2),
                        Tag('v${m.version}'),
                      ],
                    ),
                    if (m.description.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        m.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: D.s2),
                    Wrap(
                      spacing: D.s1 + 2,
                      runSpacing: D.s1,
                      children: <Widget>[
                        for (final tag in m.tags.take(3)) Tag(tag, color: theme.colorScheme.onSurfaceVariant),
                        Tag('${plugin.panels.sections.length} 个分区', color: theme.colorScheme.onSurfaceVariant),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// APP 内置的插件开发文档。
class PluginDocsPage extends StatelessWidget {
  const PluginDocsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('插件开发')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(D.pageInset, D.s2, D.pageInset, D.bottomSpace),
        children: const <Widget>[
          _DocBlock('插件是什么', '一个 zip 文件就是一个插件。APP 不含任何插件的硬编码，'
              '所有界面都由插件自带的 panels.json 描述。'),
          _DocBlock('目录结构', 'org.plugin.json   清单\n'
              'ui/panels.json    界面定义\n'
              'data/*.json       内容数据\n'
              'runtime/src/      服务端逻辑（可选）\n'
              'README.md         说明'),
          _DocBlock('org.plugin.json', '必须包含 id、name、version。\n'
              'panels 指向界面定义，dataDir 指向数据目录，\n'
              'runtime.entry 指向入口脚本，permissions 声明权限。'),
          _DocBlock('panels.json', 'sections 数组，每个分区描述一类内容：\n'
              'id / label / icon / mode / source / fields。\n'
              'mode 为 list（可增删条目）或 singleton（单份配置）。\n'
              'source 是 data/ 下的文件名。'),
          _DocBlock('字段类型', 'text 单行文本\n'
              'longText 多行文本\n'
              'integer 整数（可设 min/max）\n'
              'decimal 小数\n'
              'toggle 开关\n'
              'choice 单选（options 列表）\n'
              'multiChoice 多选'),
          _DocBlock('字段示例', '{\n'
              '  "key": "hpBase",\n'
              '  "label": "基础气血",\n'
              '  "kind": "integer",\n'
              '  "section": "数值",\n'
              '  "min": 1\n'
              '}'),
          _DocBlock('打包与分发', '仓库里 tools/build-plugins.mjs 可以把一个机器人项目\n'
              '打成 zip。也可以手工按上面的结构压包。\n'
              '上传到 GitHub Release，市场即可索引。'),
          _DocBlock('注意事项', '· data/ 里的文件原样保留，APP 只读取不裁剪\n'
              '· 未知字段不会被删除，保存时原样写回\n'
              '· id 一旦发布不要修改，否则视为新插件'),
        ],
      ),
    );
  }
}

class _DocBlock extends StatelessWidget {
  final String title;
  final String body;

  const _DocBlock(this.title, this.body);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: D.s4),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(D.s4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: theme.textTheme.titleMedium),
              const SizedBox(height: D.s2),
              SelectableText(
                body,
                style: theme.textTheme.bodySmall?.copyWith(height: 1.6),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
