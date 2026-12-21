/// 插件详情：分区入口、数据统计、安装到机器人、导出与卸载。
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/org/bot.dart';
import '../../data/org/plugin.dart';
import '../../data/org/node_host.dart';
import '../../data/org/plugin_save.dart';
import '../../data/org/save_backup.dart';
import '../../data/org/plugin_store.dart';
import '../../org/theme.dart';
import '../../org/ui.dart';
import 'card_editor_page.dart';
import 'plugin_data_page.dart';
import 'plugin_content_page.dart';

class PluginDetailPage extends StatefulWidget {
  final String pluginId;
  final String? botId;

  const PluginDetailPage({super.key, required this.pluginId, this.botId});

  @override
  State<PluginDetailPage> createState() => _PluginDetailPageState();
}

class _PluginDetailPageState extends State<PluginDetailPage> {
  final PluginStore _plugins = PluginStore.instance;
  final BotStore _bots = BotStore.instance;
  Map<String, int> _stats = <String, int>{};
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadStats());
  }

  Future<void> _loadStats() async {
    final stats = await _plugins.stats(widget.pluginId);
    if (mounted) setState(() => _stats = stats);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[_plugins, _bots]),
      builder: (context, _) {
        final plugin = _plugins.byId(widget.pluginId);
        if (plugin == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const EmptyView(icon: Icons.help_outline, title: '这个插件已被卸载'),
          );
        }
        final m = plugin.manifest;
        final theme = Theme.of(context);

        return Scaffold(
          appBar: AppBar(
            title: Text(m.name, overflow: TextOverflow.ellipsis),
            actions: <Widget>[
              IconButton(
                tooltip: '导出为 zip',
                icon: const Icon(Icons.ios_share),
                onPressed: _busy ? null : () => _export(plugin),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(D.pageInset, D.s2, D.pageInset, D.bottomSpace),
            children: <Widget>[
              _Header(plugin: plugin),
              const SizedBox(height: D.s3),
              if (plugin.panels.sections.isNotEmpty) ...<Widget>[
                Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(D.s4, D.s4, D.s4, D.s2),
                        child: Text('内容', style: theme.textTheme.titleMedium),
                      ),
                      for (final section in plugin.panels.sections)
                        ListTile(
                          leading: Icon(_iconFor(section.icon), size: 20),
                          title: Text(section.label),
                          subtitle: Text(
                            section.isList ? '${_stats[section.label] ?? 0} 项' : '单份配置',
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: const Icon(Icons.chevron_right, size: 18),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => PluginContentPage(
                                pluginId: plugin.id,
                                sectionId: section.id,
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: D.s2),
                    ],
                  ),
                ),
                const SizedBox(height: D.s3),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.storage_outlined, size: 20),
                    title: const Text('数据总览'),
                    subtitle: const Text('文件统计、引用检查、单文件导出'),
                    trailing: const Icon(Icons.chevron_right, size: 18),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => PluginDataPage(pluginId: plugin.id),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: D.s3),
              ],
              if (plugin.panels.cards.isNotEmpty) ...<Widget>[
                Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(D.s4, D.s4, D.s4, D.s2),
                        child: Row(
                          children: <Widget>[
                            Text('卡片', style: theme.textTheme.titleMedium),
                            const SizedBox(width: D.s2),
                            Text(
                              '可视化编辑消息与按钮',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      for (final card in plugin.panels.cards)
                        ListTile(
                          leading: const Icon(Icons.chat_bubble_outline, size: 20),
                          title: Text(card.name),
                          subtitle: Text(card.file, style: const TextStyle(fontSize: 11)),
                          trailing: const Icon(Icons.chevron_right, size: 18),
                          onTap: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => CardEditorPage(
                                  pluginId: plugin.id,
                                  cardRef: card,
                                ),
                              ),
                            );
                            if (context.mounted) setState(() {});
                          },
                        ),
                      const SizedBox(height: D.s2),
                    ],
                  ),
                ),
                const SizedBox(height: D.s3),
              ],
              _Permissions(plugin: plugin),
              const SizedBox(height: D.s3),
              _InstallTargets(plugin: plugin, botId: widget.botId),
              const SizedBox(height: D.s3),
              Card(
                child: ListTile(
                  leading: Icon(Icons.delete_outline, color: theme.colorScheme.error),
                  title: Text('卸载插件', style: TextStyle(color: theme.colorScheme.error)),
                  subtitle: const Text('只删除插件本身，机器人配置不受影响'),
                  onTap: _busy ? null : () => _uninstall(plugin),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  IconData _iconFor(String name) => switch (name) {
        'trending_up' => Icons.trending_up,
        'shield_outlined' => Icons.shield_outlined,
        'menu_book_outlined' => Icons.menu_book_outlined,
        'auto_awesome_outlined' => Icons.auto_awesome_outlined,
        'inventory_2_outlined' => Icons.inventory_2_outlined,
        'storefront_outlined' => Icons.storefront_outlined,
        'cruelty_free_outlined' => Icons.cruelty_free_outlined,
        'map_outlined' => Icons.map_outlined,
        'pets_outlined' => Icons.pets_outlined,
        _ => Icons.widgets_outlined,
      };

  Future<void> _export(InstalledPlugin plugin) async {
    setState(() => _busy = true);
    try {
      final bytes = await _plugins.exportZip(plugin.id);
      final dir = Directory('/sdcard/Download/ORG插件');
      await dir.create(recursive: true);
      final file = File('${dir.path}/${plugin.manifest.id}-${plugin.manifest.version}.zip');
      await file.writeAsBytes(bytes, flush: true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已导出到 ${file.path}')),
      );
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('导出失败：$err')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _uninstall(InstalledPlugin plugin) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('卸载插件'),
        content: Text('「${plugin.manifest.name}」及其数据会从本机删除。'),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('卸载'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    // 先从所有机器人上解绑，再删插件目录。
    for (final bot in _bots.bots) {
      if (bot.plugins.contains(plugin.id)) {
        await _bots.detachPlugin(bot.id, plugin.id);
      }
    }
    await _plugins.uninstall(plugin.id);
    if (mounted) Navigator.pop(context);
  }
}

class _Header extends StatelessWidget {
  final InstalledPlugin plugin;

  const _Header({required this.plugin});

  /// 打开插件自带的后台。
  ///
  /// 后台由插件运行时提供，所以机器人必须先跑起来；
  /// 这里直接把可能访问到的地址列出来让用户复制，不做自动跳转——
  /// 手机上用哪个地址取决于你在本机还是局域网。
  Future<void> _openAdmin(BuildContext context) async {
    final admin = plugin.admin;
    if (admin == null || !admin.usable) return;

    final urls = <String>['http://127.0.0.1:${admin.port}${admin.path}'];
    try {
      for (final list in (await NetworkInterface.list()).map((i) => i.addresses)) {
        for (final a in list) {
          if (a.type == InternetAddressType.IPv4 && !a.isLoopback) {
            urls.add('http://${a.address}:${admin.port}${admin.path}');
          }
        }
      }
    } catch (_) {
      // 拿不到局域网地址就只给本机地址
    }

    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text('${admin.label}地址（机器人启动后可用）'),
            ),
            for (final u in urls)
              ListTile(
                title: Text(u, style: const TextStyle(fontFamily: 'monospace', fontSize: 13)),
                subtitle: Text(
                  u.contains('127.0.0.1') ? '本机浏览器打开' : '同一 WiFi 的电脑打开',
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: const Icon(Icons.copy, size: 18),
                onTap: () async {
                  await Clipboard.setData(ClipboardData(text: u));
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('已复制 $u')),
                    );
                  }
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final m = plugin.manifest;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(D.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 54,
                  height: 54,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    m.name.isEmpty ? '?' : m.name.substring(0, 1),
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
                const SizedBox(width: D.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(m.name, style: theme.textTheme.titleLarge),
                      const SizedBox(height: 2),
                      Text(
                        [m.id, 'v${m.version}', if (m.author.isNotEmpty) m.author].join(' · '),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (m.description.isNotEmpty) ...<Widget>[
              const SizedBox(height: D.s3),
              Text(m.description, style: theme.textTheme.bodySmall?.copyWith(height: 1.6)),
            ],
            // 插件自带后台才显示这个入口；没有后台的插件不该出现点不开的按钮。
            if (plugin.admin != null && plugin.admin!.usable) ...<Widget>[
              const SizedBox(height: D.s3),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  onPressed: () => _openAdmin(context),
                  icon: const Icon(Icons.dashboard_customize_outlined, size: 18),
                  label: Text(plugin.admin!.label),
                ),
              ),
              if (plugin.admin!.desc.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: D.s1),
                  child: Text(
                    plugin.admin!.desc,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
            if (m.tags.isNotEmpty) ...<Widget>[
              const SizedBox(height: D.s3),
              Wrap(
                spacing: D.s1 + 2,
                runSpacing: D.s1,
                children: m.tags.map((t) => Tag(t)).toList(),
              ),
            ],
            // 插件里带了数据库就显示恢复入口；没带就完全不出现。
            _BundledSaveSection(plugin: plugin),
          ],
        ),
      ),
    );
  }
}

class _Permissions extends StatelessWidget {
  final InstalledPlugin plugin;

  const _Permissions({required this.plugin});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final perms = plugin.manifest.permissions;
    if (perms.isEmpty) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(D.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('权限', style: theme.textTheme.titleMedium),
            const SizedBox(height: D.s2),
            for (final p in perms)
              Padding(
                padding: const EdgeInsets.only(bottom: D.s1 + 2),
                child: Row(
                  children: <Widget>[
                    Icon(Icons.check_circle_outline, size: 15, color: theme.colorScheme.primary),
                    const SizedBox(width: D.s2),
                    Text(plugin.manifest.permissionLabel(p), style: theme.textTheme.bodySmall),
                    const SizedBox(width: D.s1),
                    Text(
                      p,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _InstallTargets extends StatelessWidget {
  final InstalledPlugin plugin;
  final String? botId;

  const _InstallTargets({required this.plugin, this.botId});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bots = BotStore.instance.bots;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(D.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('安装到机器人', style: theme.textTheme.titleMedium),
            const SizedBox(height: D.s2),
            if (bots.isEmpty)
              Text(
                '还没有机器人，先去「机器人」页添加一个。',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              )
            else
              for (final bot in bots)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: bot.plugins.contains(plugin.id),
                  title: Text(bot.name),
                  subtitle: Text(
                    bot.plugins.contains(plugin.id) ? '已安装' : '未安装',
                    style: const TextStyle(fontSize: 12),
                  ),
                  onChanged: (v) async {
                    if (v) {
                      await BotStore.instance.attachPlugin(bot.id, plugin.id);
                    } else {
                      await BotStore.instance.detachPlugin(bot.id, plugin.id);
                    }
                  },
                ),
          ],
        ),
      ),
    );
  }
}

/// 插件自带存档：有 .db 才显示，点一下恢复到机器人。
class _BundledSaveSection extends StatefulWidget {
  final InstalledPlugin plugin;

  const _BundledSaveSection({required this.plugin});

  @override
  State<_BundledSaveSection> createState() => _BundledSaveSectionState();
}

class _BundledSaveSectionState extends State<_BundledSaveSection> {
  List<BundledSave> _saves = const <BundledSave>[];

  @override
  void initState() {
    super.initState();
    PluginSave.list(widget.plugin).then((v) async {
      if (mounted) setState(() => _saves = v);
      // 插件自带存档就自动应用到装了它的机器人，玩家不用再点一次。
      if (v.isNotEmpty) await _autoApply(v.first);
    });
  }

  /// 自动把插件里的数据库应用到装了它的机器人（目标没有库时才做）。
  Future<void> _autoApply(BundledSave save) async {
    for (final bot in BotStore.instance.bots) {
      if (!bot.plugins.contains(widget.plugin.id)) continue;
      final dir = await NodeHost.instance.ensureProjectDir(bot);
      if (dir == null) continue;
      final target = File('${dir.path}/data/${NodeHost.dbNameFor(bot)}');
      if (await target.exists()) continue; // 已有数据不动
      await PluginSave.restore(
        plugin: widget.plugin,
        save: save,
        projectDir: dir,
        targetName: NodeHost.dbNameFor(bot),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_saves.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SizedBox(height: D.s3),
        Text('插件自带的玩家存档', style: theme.textTheme.titleSmall),
        const SizedBox(height: D.s1),
        Text(
          '插件自带这份存档，装上它的机器人会自动用上。需要重来时点右边的按钮。',
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            height: 1.5,
          ),
        ),
        const SizedBox(height: D.s2),
        for (final s in _saves)
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            leading: const Icon(Icons.save_outlined, size: 20),
            title: Text(s.fileName, style: const TextStyle(fontFamily: 'monospace', fontSize: 13)),
            subtitle: Text(s.sizeText, style: const TextStyle(fontSize: 12)),
            trailing: FilledButton.tonal(
              onPressed: () => _restore(context, s),
              child: const Text('恢复'),
            ),
          ),
      ],
    );
  }

  Future<void> _restore(BuildContext context, BundledSave save) async {
    final messenger = ScaffoldMessenger.of(context);

    // 恢复前必须选一个机器人：存档是复制到它的数据目录里。
    final bots = BotStore.instance.bots;
    if (bots.isEmpty) {
      messenger.showSnackBar(const SnackBar(content: Text('还没有机器人，先去添加一个')));
      return;
    }

    final picked = await showModalBottomSheet<BotConfig>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('恢复到哪个机器人'),
            ),
            for (final b in bots)
              ListTile(
                title: Text(b.name),
                subtitle: Text(b.appId.isEmpty ? '未填凭证' : 'AppID ${b.appId}'),
                onTap: () => Navigator.pop(ctx, b),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked == null) return;

    if (NodeHost.instance.isRunning(picked.id)) {
      messenger.showSnackBar(
        const SnackBar(content: Text('机器人正在运行，请先点「停止」再恢复')),
      );
      return;
    }

    // 目录不存在就先解压好——恢复数据不该要求玩家先点一次启动。
    final dir = await NodeHost.instance.ensureProjectDir(picked);
    if (dir == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('准备目录失败，可能是本体文件缺失')),
      );
      return;
    }

    final targetName = NodeHost.dbNameFor(picked);
    final existing = File('${dir.path}/data/$targetName');

    // 已经有数据就先问要不要备份，别一键把现有进度冲掉。
    if (await existing.exists()) {
      final size = ((await existing.length()) / 1024 / 1024).toStringAsFixed(2);
      if (!context.mounted) return;
      final choice = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('检测到现有存档'),
          content: Text(
            '这个机器人已经有 $targetName（$size MB）。\n\n'
            '建议先备份再覆盖，备份会打包成 zip 存到手机下载目录。',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'cancel'),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'overwrite'),
              child: const Text('直接覆盖'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, 'backup'),
              child: const Text('备份并恢复'),
            ),
          ],
        ),
      );

      if (choice == null || choice == 'cancel') return;

      if (choice == 'backup') {
        final b = await SaveBackup.backup(
          botId: picked.id,
          botName: picked.name,
          dbName: targetName,
        );
        messenger.showSnackBar(SnackBar(
          content: Text(b.message),
          backgroundColor: b.ok ? null : Colors.red.shade700,
        ));
        if (!b.ok) return; // 备份失败就别覆盖了
      }
    }

    final msg = await PluginSave.restore(
      plugin: widget.plugin,
      save: save,
      projectDir: dir,
      targetName: targetName,
    );
    messenger.showSnackBar(SnackBar(content: Text(msg)));
  }
}
