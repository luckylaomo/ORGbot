import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/store.dart';
import '../../widgets/common.dart';
import 'runtime_controller.dart';

/// 同步页：配置机器人地址、测试连通性、把包推送到机器人。
///
/// 机器人侧需要提供 `/studio/*` 接口（见 docs/bot-bridge.md）。
/// 连不上时不影响本地编辑与导出。
class SyncPage extends StatefulWidget {
  const SyncPage({super.key});

  @override
  State<SyncPage> createState() => _SyncPageState();
}

class _SyncPageState extends State<SyncPage> {
  final PackStore _store = PackStore.instance;
  final TextEditingController _host = TextEditingController();
  final TextEditingController _token = TextEditingController();

  bool _testing = false;
  String? _status;
  bool _statusOk = false;

  @override
  void initState() {
    super.initState();
    _host.text = _store.settings.botHost;
    _token.text = _store.settings.botToken;
    RuntimeController.instance.startPolling();
  }

  @override
  void dispose() {
    RuntimeController.instance.stopPolling();
    _host.dispose();
    _token.dispose();
    super.dispose();
  }

  Future<void> _testConnection() async {
    setState(() {
      _testing = true;
      _status = '正在连接…';
      _statusOk = false;
    });
    final host = _host.text.trim();
    final token = _token.text.trim();
    try {
      final uri = Uri.parse('${host.replaceAll(RegExp(r'/+$'), '')}/studio/schema');
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
      final req = await client.getUrl(uri);
      if (token.isNotEmpty) req.headers.set('X-Studio-Token', token);
      final res = await req.close().timeout(const Duration(seconds: 8));
      final body = await res.transform(utf8.decoder).join();
      client.close(force: true);
      if (res.statusCode == 200) {
        Map<String, dynamic> info = <String, dynamic>{};
        try {
          info = jsonDecode(body) as Map<String, dynamic>;
        } catch (_) {}
        setState(() {
          _statusOk = true;
          _status = '连接成功 · schemaVersion ${info['schemaVersion'] ?? '?'}';
        });
      } else if (res.statusCode == 401 || res.statusCode == 403) {
        setState(() {
          _statusOk = false;
          _status = '鉴权失败（$body）。检查 Token。';
        });
      } else {
        setState(() {
          _statusOk = false;
          _status = 'HTTP ${res.statusCode}：$body';
        });
      }
    } catch (err) {
      setState(() {
        _statusOk = false;
        _status = '连接失败：$err';
      });
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _push(Pack pack) async {
    final host = _host.text.trim();
    final token = _token.text.trim();
    if (host.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('先填写机器人地址')),
      );
      return;
    }
    setState(() => _status = '正在推送「${pack.manifest.name}」…');
    try {
      final uri = Uri.parse(
        '${host.replaceAll(RegExp(r'/+$'), '')}/studio/packs/${Uri.encodeComponent(pack.manifest.id)}',
      );
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
      final req = await client.putUrl(uri);
      req.headers.set('Content-Type', 'application/json');
      if (token.isNotEmpty) req.headers.set('X-Studio-Token', token);
      req.write(jsonEncode(pack.toJson()));
      final res = await req.close().timeout(const Duration(seconds: 15));
      final body = await res.transform(utf8.decoder).join();
      client.close(force: true);
      final ok = res.statusCode == 200 || res.statusCode == 201 || res.statusCode == 204;
      setState(() {
        _statusOk = ok;
        _status = ok ? '「${pack.manifest.name}」已推送' : '推送失败 HTTP ${res.statusCode}：$body';
      });
    } catch (err) {
      setState(() {
        _statusOk = false;
        _status = '推送失败：$err';
      });
    }
  }

  Future<void> _saveSettings() async {
    _store.settings.botHost = _host.text.trim();
    _store.settings.botToken = _token.text.trim();
    await _store.saveSettings();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('连接设置已保存')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('同步')),
      body: ListenableBuilder(
        listenable: _store,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(T.s4, T.s2, T.s4, T.bottomBarSpace),
          children: <Widget>[
            SectionCard(
              title: '机器人连接',
              subtitle: _statusOk ? '已连通' : '未验证',
              icon: Icons.dns_outlined,
              children: <Widget>[
                LabeledField(
                  label: '地址',
                  hint: '形如 http://192.168.1.10:8788',
                  child: TextField(
                    controller: _host,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(hintText: 'http://127.0.0.1:8788'),
                  ),
                ),
                LabeledField(
                  label: 'Token',
                  hint: '机器人侧配置的 X-Studio-Token',
                  child: TextField(
                    controller: _token,
                    obscureText: true,
                    decoration: const InputDecoration(hintText: '留空表示机器人未开启鉴权'),
                  ),
                ),
                if (_status != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: T.s3),
                    child: Text(
                      _status!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: _statusOk ? const Color(0xFF3F8F5F) : theme.colorScheme.error,
                      ),
                    ),
                  ),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _testing ? null : _testConnection,
                        icon: _testing
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.wifi_tethering, size: 18),
                        label: const Text('测试连接'),
                      ),
                    ),
                    const SizedBox(width: T.s2),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _saveSettings,
                        icon: const Icon(Icons.save_outlined, size: 18),
                        label: const Text('保存设置'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: T.s3),
            const _RuntimeCard(),
            const SizedBox(height: T.s3),
            SectionCard(
              title: '推送到机器人',
              subtitle: '把本地包写入机器人的 data/packs/',
              icon: Icons.cloud_upload_outlined,
              initiallyExpanded: true,
              children: <Widget>[
                if (_store.packs.isEmpty)
                  Text('还没有配置包。', style: theme.textTheme.bodySmall)
                else
                  ..._store.packs.map((pack) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.folder_outlined, size: 20),
                        title: Text(pack.manifest.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(
                          '${pack.summary} · v${pack.manifest.version}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: TextButton(
                          onPressed: () => _push(pack),
                          child: const Text('推送'),
                        ),
                      )),
              ],
            ),
            const SizedBox(height: T.s3),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(T.s4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('机器人侧需要什么', style: theme.textTheme.titleMedium),
                    const SizedBox(height: T.s2),
                    Text(
                      '官方机器人负责底层运行，APP 只做配置。推送依赖机器人提供三个接口：\n'
                      '· GET  /studio/schema\n'
                      '· PUT  /studio/packs/{id}\n'
                      '· POST /studio/packs/{id}/reload\n\n'
                      '详见仓库 docs/bot-bridge.md。接口未接入时，导出 JSON 手动放置同样可用。',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        height: 1.6,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 运行控制卡：启动 / 停止 / 重启 / 重载 / 日志。
class _RuntimeCard extends StatelessWidget {
  const _RuntimeCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rt = RuntimeController.instance;
    return ListenableBuilder(
      listenable: rt,
      builder: (context, _) {
        final (label, color) = switch (rt.state) {
          RuntimeState.running => ('运行中', const Color(0xFF3F8F5F)),
          RuntimeState.starting => ('启动中…', const Color(0xFFC79A3E)),
          RuntimeState.stopped => ('已停止', theme.colorScheme.onSurfaceVariant),
          RuntimeState.error => ('异常', theme.colorScheme.error),
          RuntimeState.unknown => ('未知', theme.colorScheme.onSurfaceVariant),
        };
        return SectionCard(
          title: '游戏运行',
          subtitle: rt.detail ?? label,
          icon: Icons.memory,
          initiallyExpanded: true,
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          children: <Widget>[
            Text(
              '由 APP 直接控制机器人进程：启动、停止、重载、看日志。\n'
              '不需要终端，也不需要系统守护脚本。',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.6,
              ),
            ),
            const SizedBox(height: T.s3),
            Row(
              children: <Widget>[
                Expanded(
                  child: FilledButton.icon(
                    onPressed: rt.isRunning
                        ? null
                        : () async {
                            final ok = await rt.start();
                            if (context.mounted) {
                              _toast(context, ok ? '已发送启动指令' : '启动失败');
                            }
                          },
                    icon: const Icon(Icons.play_arrow, size: 18),
                    label: const Text('启动'),
                  ),
                ),
                const SizedBox(width: T.s2),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: rt.isRunning
                        ? () async {
                            final ok = await rt.stop();
                            if (context.mounted) {
                              _toast(context, ok ? '已停止' : '停止失败');
                            }
                          }
                        : null,
                    icon: const Icon(Icons.stop, size: 18),
                    label: const Text('停止'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: T.s2),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final ok = await rt.restart();
                      if (context.mounted) _toast(context, ok ? '正在重启' : '重启失败');
                    },
                    icon: const Icon(Icons.restart_alt, size: 18),
                    label: const Text('重启'),
                  ),
                ),
                const SizedBox(width: T.s2),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final ok = await rt.reloadPacks();
                      if (context.mounted) _toast(context, ok ? '配置已重载' : '重载失败');
                    },
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text('重载配置'),
                  ),
                ),
              ],
            ),
            const Divider(height: T.s6),
            Row(
              children: <Widget>[
                Text('运行日志', style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                )),
                const Spacer(),
                TextButton(
                  onPressed: rt.fetchLogs,
                  child: const Text('刷新'),
                ),
              ],
            ),
            if (rt.logs.isEmpty)
              Text('（暂无日志）', style: theme.textTheme.bodySmall)
            else
              Container(
                constraints: const BoxConstraints(maxHeight: 180),
                width: double.infinity,
                padding: const EdgeInsets.all(T.s2),
                decoration: BoxDecoration(
                  color: theme.inputDecorationTheme.fillColor,
                  borderRadius: BorderRadius.circular(T.radiusSm),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    rt.logs.join('\n'),
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 11, height: 1.5),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  static void _toast(BuildContext context, String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }
}
