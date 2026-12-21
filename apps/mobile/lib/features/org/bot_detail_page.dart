/// 机器人详情：运行控制、插件管理、连接设置、root 增强。
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/org/bot.dart';
import '../../data/org/node_host.dart';
import '../../data/org/probe.dart';
import '../../data/org/save_importer.dart';
import '../../data/org/runtime.dart';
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

  bool _busy = false;
  String? _lastAction;
  bool _lastOk = true;

  /// 日志：只保留最近 300 行，够看问题又不吃内存。
  final List<String> _logs = <String>[];
  LogStream? _logStream;
  Timer? _localLogTimer;
  bool _logOpen = false;

  @override
  void dispose() {
    _logStream?.dispose();
    _localLogTimer?.cancel();
    super.dispose();
  }

  /// 导入玩家存档。
  Future<void> _importSave(BotConfig bot) async {
    final result = await SaveImporter.pickAndImport(bot);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        backgroundColor: result.ok ? null : Theme.of(context).colorScheme.error,
      ),
    );
  }

  /// 复制插件后台地址。端口取自插件声明，不写死。
  Future<void> _copyAdminAddress(BotConfig bot, InstalledPlugin plugin) async {
    final admin = plugin.admin;
    if (admin == null || !admin.usable) return;
    final addresses = <String>[
      'http://127.0.0.1:${admin.port}${admin.path}',
    ];
    try {
      for (final list in (await NetworkInterface.list()).map((i) => i.addresses)) {
        for (final a in list) {
          if (a.type == InternetAddressType.IPv4 && !a.isLoopback) {
            addresses.add('http://${a.address}:${admin.port}${admin.path}');
          }
        }
      }
    } catch (_) {
      // 拿不到局域网 IP 就只给本机地址
    }

    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text('${admin.label}地址（先在详情页点「启动」）'),
            ),
            for (final a in addresses)
              ListTile(
                title: Text(a, style: const TextStyle(fontFamily: 'monospace', fontSize: 13)),
                subtitle: a.contains('127.0.0.1')
                    ? const Text('本机浏览器打开', style: TextStyle(fontSize: 12))
                    : const Text('同一 WiFi 的电脑/手机打开', style: TextStyle(fontSize: 12)),
                trailing: const Icon(Icons.copy, size: 18),
                onTap: () async {
                  await Clipboard.setData(ClipboardData(text: a));
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('已复制 $a')),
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

  /// 复制插件后台地址。端口取自插件声明，不写死。
  Future<void> _copyAdminAddress(BotConfig bot, InstalledPlugin plugin) async {
    final admin = plugin.admin;
    if (admin == null || !admin.usable) return;
    final addresses = <String>[
      'http://127.0.0.1:${admin.port}${admin.path}',
    ];
    try {
      for (final list in (await NetworkInterface.list()).map((i) => i.addresses)) {
        for (final a in list) {
          if (a.type == InternetAddressType.IPv4 && !a.isLoopback) {
            addresses.add('http://${a.address}:${admin.port}${admin.path}');
          }
        }
      }
    } catch (_) {
      // 拿不到局域网 IP 就只给本机地址
    }

    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text('${admin.label}地址（先在详情页点「启动」）'),
            ),
            for (final a in addresses)
              ListTile(
                title: Text(a, style: const TextStyle(fontFamily: 'monospace', fontSize: 13)),
                subtitle: a.contains('127.0.0.1')
                    ? const Text('本机浏览器打开', style: TextStyle(fontSize: 12))
                    : const Text('同一 WiFi 的电脑/手机打开', style: TextStyle(fontSize: 12)),
                trailing: const Icon(Icons.copy, size: 18),
                onTap: () async {
                  await Clipboard.setData(ClipboardData(text: a));
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('已复制 $a')),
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

  /// 复制插件后台地址。端口取自插件声明，不写死。
  Future<void> _copyAdminAddress(BotConfig bot, InstalledPlugin plugin) async {
    final admin = plugin.admin;
    if (admin == null || !admin.usable) return;
    final addresses = <String>[
      'http://127.0.0.1:${admin.port}${admin.path}',
    ];
    try {
      for (final list in (await NetworkInterface.list()).map((i) => i.addresses)) {
        for (final a in list) {
          if (a.type == InternetAddressType.IPv4 && !a.isLoopback) {
            addresses.add('http://${a.address}:${admin.port}${admin.path}');
          }
        }
      }
    } catch (_) {
      // 拿不到局域网 IP 就只给本机地址
    }

    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text('${admin.label}地址（先在详情页点「启动」）'),
            ),
            for (final a in addresses)
              ListTile(
                title: Text(a, style: const TextStyle(fontFamily: 'monospace', fontSize: 13)),
                subtitle: a.contains('127.0.0.1')
                    ? const Text('本机浏览器打开', style: TextStyle(fontSize: 12))
                    : const Text('同一 WiFi 的电脑/手机打开', style: TextStyle(fontSize: 12)),
                trailing: const Icon(Icons.copy, size: 18),
                onTap: () async {
                  await Clipboard.setData(ClipboardData(text: a));
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('已复制 $a')),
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

  /// 复制插件后台地址。端口取自插件声明，不写死。
  Future<void> _copyAdminAddress(BotConfig bot, InstalledPlugin plugin) async {
    final admin = plugin.admin;
    if (admin == null || !admin.usable) return;
    final addresses = <String>[
      'http://127.0.0.1:${admin.port}${admin.path}',
    ];
    try {
      for (final list in (await NetworkInterface.list()).map((i) => i.addresses)) {
        for (final a in list) {
          if (a.type == InternetAddressType.IPv4 && !a.isLoopback) {
            addresses.add('http://${a.address}:${admin.port}${admin.path}');
          }
        }
      }
    } catch (_) {
      // 拿不到局域网 IP 就只给本机地址
    }

    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text('${admin.label}地址（先在详情页点「启动」）'),
            ),
            for (final a in addresses)
              ListTile(
                title: Text(a, style: const TextStyle(fontFamily: 'monospace', fontSize: 13)),
                subtitle: a.contains('127.0.0.1')
                    ? const Text('本机浏览器打开', style: TextStyle(fontSize: 12))
                    : const Text('同一 WiFi 的电脑/手机打开', style: TextStyle(fontSize: 12)),
                trailing: const Icon(Icons.copy, size: 18),
                onTap: () async {
                  await Clipboard.setData(ClipboardData(text: a));
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('已复制 $a')),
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

  /// 是否本机模式（地址空或指向本机）。
  bool _isLocal(BotConfig bot) {
    final host = bot.host.trim();
    return host.isEmpty || host.contains('127.0.0.1') || host.contains('localhost');
  }

  /// 状态说明文案。
  ///
  /// 本机模式不能显示 HTTP 探测的报错（那是远程模式的东西），
  /// 否则会出现"已在本机启动"和"连不上 8788"同时出现的矛盾画面。
  String? _statusDetail(BotStatus status) {
    final bot = _bots.byId(widget.botId);
    if (bot == null) return status.detail;
    if (!_isLocal(bot)) return status.detail;
    if (status.state == BotRuntimeState.online) {
      final proc = NodeHost.instance.processOf(bot.id);
      return proc == null ? '本机运行中' : '本机运行 · pid ${proc.process.pid} · 已运行 ${status.uptimeLabel}';
    }
    return '本机未启动。点「启动」在 APP 内直接运行，不需要外部 Node。';
  }

  /// 执行启动/停止/重启，并把结果写到界面上。
  Future<void> _control(String action, String okText) async {
    final bot = _bots.byId(widget.botId);
    if (bot == null) return;
    setState(() {
      _busy = true;
      _lastAction = null;
    });
    // 本机模式直接用内嵌 Node 跑，不走 HTTP。
    if (_isLocal(bot)) {
      final err = switch (action) {
        'start' => await NodeHost.instance.start(bot),
        'stop' => await NodeHost.instance.stop(bot.id).then((_) => null),
        _ => await NodeHost.instance
            .stop(bot.id)
            .then((_) => NodeHost.instance.start(bot)),
      };
      if (!mounted) return;
      final running = NodeHost.instance.isRunning(bot.id);
      // 启动失败时把原因塞进日志区并自动展开，省得玩家到处找。
      if (err != null) {
        setState(() {
          _logs
            ..clear()
            ..addAll(err.split('\n'));
          _logOpen = true;
        });
        _startLocalLogSync(bot.id);
      }
      setState(() {
        _busy = false;
        _lastOk = err == null;
        _lastAction = err == null ? '已在本机启动' : err.split('\n').first;
      });
      // 启动后把本机进程数写进日志，便于确认有没有多实例。
      if (err == null) {
        final count = NodeHost.instance.findBotProcesses().length + 1;
        _logs.add('[host] 本机机器人进程数：$count');
      }
      _bots.setStatus(
        bot.id,
        running
            ? BotStatus(
                state: BotRuntimeState.online,
                detail: '本机运行 · pid ${NodeHost.instance.processOf(bot.id)?.process.pid}',
                uptimeSec: NodeHost.instance.processOf(bot.id)?.uptimeSec,
                checkedAt: DateTime.now(),
              )
            : BotStatus(state: BotRuntimeState.offline, detail: err, checkedAt: DateTime.now()),
      );
      return;
    }

    final client = RuntimeClient(bot);
    final result = switch (action) {
      'start' => await client.start(),
      'stop' => await client.stop(),
      _ => await client.restart(),
    };
    if (!mounted) return;
    setState(() {
      _busy = false;
      _lastOk = result.ok;
      _lastAction = result.ok ? okText : result.message;
    });
    // 操作完立刻重新探测，让状态点马上变。
    final probed = await probeBot(bot);
    _bots.setStatus(bot.id, probed.toStatus());
  }

  /// 本机模式：定时把进程缓冲同步到界面。
  void _startLocalLogSync(String botId) {
    _logStream?.stop();
    _logStream = null;
    _localLogTimer?.cancel();
    _localLogTimer = Timer.periodic(const Duration(milliseconds: 800), (_) {
      if (!mounted) return;
      final host = NodeHost.instance.logsOf(botId);
      final exit = NodeHost.instance.lastExitOf(botId);
      // 把最近一次退出信息拼到末尾，进程崩了能看到退出码。
      final merged = <String>[...host];
      if (exit != null && !host.any((l) => l.contains('退出码 ${exit.code}'))) {
        merged.add('[host] 进程已退出，退出码 ${exit.code}');
      }
      if (merged.length == _logs.length) return;
      setState(() {
        _logs
          ..clear()
          ..addAll(merged.length > 300 ? merged.sublist(merged.length - 300) : merged);
      });
    });
  }

  /// 开关日志面板。打开时启动增量拉取。
  void _toggleLogs() {
    final bot = _bots.byId(widget.botId);
    if (bot == null) return;
    if (_logOpen) {
      _logStream?.stop();
      _localLogTimer?.cancel();
      setState(() => _logOpen = false);
      return;
    }
    if (_isLocal(bot)) {
      setState(() => _logOpen = true);
      _startLocalLogSync(bot.id);
      return;
    }

    final stream = LogStream(
      client: RuntimeClient(bot),
      onLines: (lines) {
        if (!mounted) return;
        setState(() {
          _logs.addAll(lines);
          if (_logs.length > 300) _logs.removeRange(0, _logs.length - 300);
        });
      },
    );
    setState(() => _logOpen = true);
    _logStream = stream..start();
  }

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
              _StatusCard(
                bot: bot,
                status: status,
                busy: _busy,
                lastAction: _lastAction,
                lastOk: _lastOk,
                localMode: _isLocal(bot),
                detailText: _statusDetail(status),
                onControl: _control,
              ),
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
                  _kv('服务端口', '${bot.port}'),
                  // 后台入口由插件声明决定：装了带后台的插件才显示，
                  // 没有就完全不出现，避免点开一片空白。
                  for (final p in installed)
                    if (p.admin != null && p.admin!.usable)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.admin_panel_settings_outlined, size: 20),
                        title: Text(p.admin!.label),
                        subtitle: Text(
                          p.admin!.desc.isEmpty
                              ? '${p.manifest.name} 的后台·同一 WiFi 下手机电脑都能打开'
                              : p.admin!.desc,
                        ),
                        trailing: const Icon(Icons.copy, size: 18),
                        onTap: () => _copyAdminAddress(bot, p),
                      ),
                  _kv('地址', bot.hostBase),
                  _kv('令牌', bot.token.isEmpty ? '未设置' : '已设置'),
                ],
              ),
              const SizedBox(height: D.s3),
              _Section(
                title: '存档',
                children: <Widget>[
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.file_upload_outlined, size: 20),
                    title: const Text('导入玩家存档'),
                    subtitle: const Text('从手机里选一个 .db 数据库文件导进来；需先停止机器人'),
                    trailing: const Icon(Icons.chevron_right, size: 18),
                    onTap: () => _importSave(bot),
                  ),
                ],
              ),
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
              const SizedBox(height: D.s3),
              _LogSection(
                open: _logOpen,
                logs: _logs,
                onToggle: _toggleLogs,
                onClear: () => setState(_logs.clear),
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
  final bool busy;
  final String? lastAction;
  final bool lastOk;
  final bool localMode;
  final String? detailText;
  final void Function(String action, String okText) onControl;

  const _StatusCard({
    required this.bot,
    required this.status,
    required this.busy,
    required this.onControl,
    required this.localMode,
    this.detailText,
    this.lastAction,
    this.lastOk = true,
  });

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
            if (detailText != null) ...<Widget>[
              const SizedBox(height: D.s1),
              Text(
                detailText!,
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
                    onPressed: busy || status.state == BotRuntimeState.online
                        ? null
                        : () => onControl('start', '已发送启动指令'),
                    icon: const Icon(Icons.play_arrow, size: 18),
                    label: const Text('启动'),
                  ),
                ),
                const SizedBox(width: D.s2),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: busy || status.state != BotRuntimeState.online
                        ? null
                        : () => onControl('stop', '已停止'),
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
                onPressed: busy ? null : () => onControl('restart', '正在重启'),
                icon: const Icon(Icons.restart_alt, size: 18),
                label: const Text('重启'),
              ),
            ),
            if (lastAction != null) ...<Widget>[
              const SizedBox(height: D.s2),
              Text(
                lastAction!,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: lastOk ? const Color(0xFF3F8F5F) : theme.colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: D.s2),
            Text(
              // 本机模式直接跑 APK 内置的 Node，不需要任何外部程序。
              localMode
                  ? '本机模式：机器人跑在 APP 内，无需外部 Node 或端口。'
                  : '远程模式：在宿主上执行 node src/runtime.js，地址填它监听的端口（默认 8788）。',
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

/// 实时日志面板。
///
/// 展开时才拉取，收起就停——不然挂在后台一直轮询会耗电。
class _LogSection extends StatelessWidget {
  final bool open;
  final List<String> logs;
  final VoidCallback onToggle;
  final VoidCallback onClear;

  const _LogSection({
    required this.open,
    required this.logs,
    required this.onToggle,
    required this.onClear,
  });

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
                Text('运行日志', style: theme.textTheme.titleMedium),
                const SizedBox(width: D.s2),
                if (logs.isNotEmpty) Tag('${logs.length}'),
                const Spacer(),
                if (open && logs.isNotEmpty)
                  TextButton(onPressed: onClear, child: const Text('清空')),
                TextButton(
                  onPressed: onToggle,
                  child: Text(open ? '收起' : '展开'),
                ),
              ],
            ),
            if (!open)
              Text(
                '展开后实时拉取运行时日志（每 1.5 秒增量更新）。',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              )
            else if (logs.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: D.s3),
                child: Text(
                  '还没有日志。启动机器人后这里会滚动显示。',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxHeight: 260),
                padding: const EdgeInsets.all(D.s2),
                decoration: BoxDecoration(
                  color: theme.inputDecorationTheme.fillColor,
                  borderRadius: BorderRadius.circular(D.radiusSm),
                ),
                child: ListView.builder(
                  reverse: true,
                  shrinkWrap: true,
                  itemCount: logs.length,
                  itemBuilder: (context, i) {
                    final line = logs[logs.length - 1 - i];
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 1),
                      child: SelectableText(
                        line,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                          height: 1.5,
                          color: _colorFor(theme, line),
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// 错误行标红，方便一眼定位。
  static Color _colorFor(ThemeData theme, String line) {
    final lower = line.toLowerCase();
    if (lower.contains('error') || lower.contains('失败') || lower.contains('错误')) {
      return theme.colorScheme.error;
    }
    if (lower.contains('warn') || lower.contains('警告')) {
      return const Color(0xFFC79A3E);
    }
    return theme.colorScheme.onSurfaceVariant;
  }
}
