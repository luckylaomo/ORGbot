/// 机器人列表页（ORG bot 首页）。
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/org/bot.dart';
import '../../data/org/node_host.dart';
import '../../data/org/probe.dart';
import '../../org/theme.dart';
import '../../org/ui.dart';
import 'bot_create_page.dart';
import 'bot_detail_page.dart';

class BotsPage extends StatefulWidget {
  const BotsPage({super.key});

  @override
  State<BotsPage> createState() => _BotsPageState();
}

class _BotsPageState extends State<BotsPage> {
  final BotStore _store = BotStore.instance;
  bool _loading = true;
  bool _checking = false;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    // 首帧之后再读，避免 initState 里做异步导致闪烁。
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _store.init();
      if (!mounted) return;
      setState(() => _loading = false);
      // 进页面先测一次，之后每 30 秒自动刷新一次。
      await _refreshAll();
      _poll?.cancel();
      _poll = Timer.periodic(const Duration(seconds: 30), (_) {
        if (mounted && !_checking) _refreshAll();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('机器人'),
        actions: <Widget>[
          IconButton(
            tooltip: '新建',
            icon: const Icon(Icons.add_circle_outline),
            onPressed: _createBot,
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: _store,
        builder: (context, _) {
          if (_loading) return const ListSkeleton(count: 4);
          final bots = _store.bots;

          if (bots.isEmpty) {
            return EmptyView(
              icon: Icons.smart_toy_outlined,
              title: '还没有机器人',
              message: '添加一个 QQ 机器人，给它装插件，就能在这里统一管理。',
              action: FilledButton.icon(
                onPressed: _createBot,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('添加机器人'),
              ),
            );
          }

          final online = bots.where((b) => _store.statusOf(b.id).state == BotRuntimeState.online).length;

          return RefreshIndicator(
            onRefresh: _refreshAll,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(D.pageInset, D.s2, D.pageInset, D.bottomSpace),
              children: <Widget>[
                _Summary(total: bots.length, online: online),
                const SizedBox(height: D.s3),
                for (var i = 0; i < bots.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: D.s3),
                    child: StaggerIn(
                      index: i,
                      child: _BotCard(
                        bot: bots[i],
                        status: _store.statusOf(bots[i].id),
                        onTap: () => _open(bots[i]),
                        onLongPress: () => _actions(bots[i]),
                      ),
                    ),
                  ),
                if (bots.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: D.s2),
                    child: Text(
                      _checking ? '正在检测机器人状态…' : '下拉或等待 30 秒自动重新检测',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
      floatingActionButton: ListenableBuilder(
        listenable: _store,
        builder: (context, _) => _store.bots.isEmpty
            ? const SizedBox.shrink()
            : FloatingActionButton.extended(
                onPressed: _createBot,
                icon: const Icon(Icons.add),
                label: const Text('添加'),
              ),
      ),
    );
  }

  Future<BotStatus> _probe(BotConfig bot) async {
    // 本机模式：机器人跑在 APP 进程旁边，状态看进程是否存活。
    // 之前这里无脑发 HTTP，所以下拉刷新一次就把"运行中"覆盖成"已停止"。
    final host = bot.host.trim();
    final local = host.isEmpty || host.contains('127.0.0.1') || host.contains('localhost');
    if (local) {
      final proc = NodeHost.instance.processOf(bot.id);
      if (proc != null && NodeHost.instance.isRunning(bot.id)) {
        return BotStatus(
          state: BotRuntimeState.online,
          detail: '本机运行 · pid ${proc.process.pid}',
          pid: proc.process.pid,
          uptimeSec: proc.uptimeSec,
          checkedAt: DateTime.now(),
        );
      }
      return BotStatus(
        state: BotRuntimeState.offline,
        detail: '本机未启动（点进详情页按「启动」）',
        checkedAt: DateTime.now(),
      );
    }

    final result = await probeBot(bot);
    return result.toStatus();
  }

  /// 批量检测：逐台探测，边测边刷新界面，让用户看到进度。
  Future<void> _refreshAll() async {
    final bots = List<BotConfig>.from(_store.bots);
    if (bots.isEmpty) return;
    setState(() => _checking = true);
    for (final bot in bots) {
      final status = await _probe(bot);
      _store.setStatus(bot.id, status);
      if (mounted) setState(() {});
    }
    if (mounted) setState(() => _checking = false);
  }

  Future<void> _createBot() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const BotCreatePage()),
    );
  }

  Future<void> _open(BotConfig bot) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => BotDetailPage(botId: bot.id)),
    );
  }

  Future<void> _actions(BotConfig bot) async {
    final store = BotStore.instance;
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              leading: const Icon(Icons.copy_all_outlined),
              title: const Text('复制此机器人'),
              onTap: () async {
                Navigator.pop(ctx);
                await store.duplicate(bot.id);
              },
            ),
            ListTile(
              leading: const Icon(Icons.tune),
              title: const Text('编辑'),
              onTap: () {
                Navigator.pop(ctx);
                _open(bot);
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
                    title: const Text('删除机器人'),
                    content: Text('「${bot.name}」的配置会一并删除，插件本身不受影响。'),
                    actions: <Widget>[
                      TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('取消')),
                      FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: Theme.of(d).colorScheme.error),
                        onPressed: () => Navigator.pop(d, true),
                        child: const Text('删除'),
                      ),
                    ],
                  ),
                );
                if (ok == true) await store.delete(bot.id);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  final int total;
  final int online;

  const _Summary({required this.total, required this.online});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: D.s4, vertical: D.s3),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(D.radiusMd),
      ),
      child: Row(
        children: <Widget>[
          StatusDot(color: online > 0 ? D.online : D.offline),
          const SizedBox(width: D.s2),
          Text(
            '$total 个机器人 · $online 个在线',
            style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
          ),
          const Spacer(),
          Text(
            'ORG',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.primary,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _BotCard extends StatelessWidget {
  final BotConfig bot;
  final BotStatus status;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _BotCard({
    required this.bot,
    required this.status,
    required this.onTap,
    required this.onLongPress,
  });

  Color get _statusColor => switch (status.state) {
        BotRuntimeState.online => D.online,
        BotRuntimeState.starting => D.starting,
        BotRuntimeState.error => D.error,
        _ => D.offline,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final initial = bot.name.isEmpty ? '?' : bot.name.substring(0, 1);

    return Card(
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(D.s4),
          child: Row(
            children: <Widget>[
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Text(
                  initial,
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
                            bot.name,
                            style: theme.textTheme.titleMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: D.s2),
                        Tag(bot.platform.toUpperCase()),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: <Widget>[
                        StatusDot(color: _statusColor, size: 7),
                        const SizedBox(width: D.s1 + 2),
                        Text(
                          status.label,
                          style: theme.textTheme.labelSmall?.copyWith(color: _statusColor),
                        ),
                        Text(
                          ' · ${bot.plugins.length} 个插件 · ${bot.runtimeMode == 'local' ? '本机' : '远程'}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, size: 20, color: theme.colorScheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
