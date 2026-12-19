/// 机器人详情：运行控制、插件管理、连接设置、root 增强。
library;

import 'package:flutter/material.dart';

import '../../data/org/bot.dart';
import '../../data/org/plugin_store.dart';
import '../../org/theme.dart';
import '../../org/ui.dart';
import 'plugin_detail_page.dart';

class BotDetailPage extends StatefulWidget {
  final String botId;

  const BotDetailPage({super.key, required this.botId});

  @override
  State<BotDetailPage> createState() => _BotDetailPageState();
}

class _BotDetailPageState extends State<BotDetailPage> {
  final BotStore _bots = BotStore.instance;
  final PluginStore _plugins = PluginStore.instance;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[_bots, _plugins]),
      builder: (context, _) {
        final bot = _bots.byId(widget.botId);
        if (bot == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const EmptyView(icon: Icons.help_outline, title: '这个机器人已被删除'),
          );
        }
        final status = _bots.statusOf(bot.id);
        final installed = bot.plugins
            .map((id) => _plugins.byId(id))
            .whereType<InstalledPlugin>()
            .toList();

        return Scaffold(
          appBar: AppBar(
            title: Text(bot.name, overflow: TextOverflow.ellipsis),
            actions: <Widget>[
              IconButton(
                tooltip: '删除',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _delete(bot),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(D.pageInset, D.s2, D.pageInset, D.bottomSpace),
            children: <Widget>[
              _StatusCard(bot: bot, status: status),
              const SizedBox(height: D.s3),
              _Section(
                title: '已装插件',
                trailing: '${installed.length}',
                children: <Widget>[
                  if (installed.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: D.s3),
                      child: Text(
                        '还没有插件。去「插件」页安装，或从市场下载。',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                      ),
                    )
                  else
                    for (final p in installed)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: _PluginIcon(name: p.manifest.name),
                        title: Text(p.manifest.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(
                          'v${p.manifest.version} · ${p.panels.sections.length} 个分区',
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: TextButton(
                          onPressed: () async {
                            await _bots.detachPlugin(bot.id, p.id);
                          },
                          child: const Text('移除'),
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => PluginDetailPage(pluginId: p.id, botId: bot.id),
                          ),
                        ),
                      ),
                ],
              ),
              const SizedBox(height: D.s3),
              _Section(
                title: '连接',
                children: <Widget>[
                  _kv('平台', bot.platform.toUpperCase()),
                  _kv('AppID', bot.appId.isEmpty ? '未填写' : bot.appId),
                  _kv('运行方式', bot.runtimeMode == 'local' ? '本机' : '远程'),
                  _kv('地址', bot.hostBase),
                  _kv('令牌', bot.token.isEmpty ? '未设置' : '已设置'),
                ],
              ),
              const SizedBox(height: D.s3),
              _Section(
                title: '系统',
                children: <Widget>[
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: bot.rootEnhanced,
                    title: const Text('root 增强'),
                    subtitle: const Text('保活、忽略电池优化、开机自启'),
                    onChanged: (v) async {
                      bot.rootEnhanced = v;
                      await _bots.save(bot);
                    },
                  ),
                  if (bot.rootEnhanced)
                    Padding(
                      padding: const EdgeInsets.only(bottom: D.s3),
                      child: Text(
                        '这些设置需要手动在系统里开启，APP 只提供入口，不自动修改系统配置。',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                              height: 1.5,
                            ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _kv(String k, String v) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: D.s2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 84,
            child: Text(
              k,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(child: Text(v, style: theme.textTheme.bodySmall)),
        ],
      ),
    );
  }

  Future<void> _delete(BotConfig bot) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除机器人'),
        content: Text('「${bot.name}」的配置会删除，插件本身保留。'),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _bots.delete(bot.id);
    if (mounted) Navigator.pop(context);
  }
}

class _StatusCard extends StatelessWidget {
  final BotConfig bot;
  final BotStatus status;

  const _StatusCard({required this.bot, required this.status});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = switch (status.state) {
      BotRuntimeState.online => D.online,
      BotRuntimeState.starting => D.starting,
      BotRuntimeState.error => D.error,
      _ => D.offline,
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(D.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                StatusDot(color: color),
                const SizedBox(width: D.s2),
                Text(
                  status.label,
                  style: theme.textTheme.titleMedium?.copyWith(color: color),
                ),
                const Spacer(),
                if (status.uptimeSec != null)
                  Text(
                    '已运行 ${status.uptimeLabel}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
            if (status.detail != null) ...<Widget>[
              const SizedBox(height: D.s1),
              Text(
                status.detail!,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: D.s3),
            Row(
              children: <Widget>[
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: status.state == BotRuntimeState.online ? null : () {},
                    icon: const Icon(Icons.play_arrow, size: 18),
                    label: const Text('启动'),
                  ),
                ),
                const SizedBox(width: D.s2),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: status.state == BotRuntimeState.online ? () {} : null,
                    icon: const Icon(Icons.stop, size: 18),
                    label: const Text('停止'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: D.s2),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.restart_alt, size: 18),
                label: const Text('重启'),
              ),
            ),
            const SizedBox(height: D.s2),
            Text(
              '运行控制依赖 ORG Runtime 的 /org/* 接口，未接入时按钮不会生效。',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final String? trailing;
  final List<Widget> children;

  const _Section({required this.title, this.children = const <Widget>[], this.trailing});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(D.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Text(title, style: theme.textTheme.titleMedium),
                if (trailing != null) ...<Widget>[
                  const SizedBox(width: D.s2),
                  Tag(trailing!),
                ],
              ],
            ),
            const SizedBox(height: D.s2),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _PluginIcon extends StatelessWidget {
  final String name;

  const _PluginIcon({required this.name});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        name.isEmpty ? '?' : name.substring(0, 1),
        style: theme.textTheme.titleMedium?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
