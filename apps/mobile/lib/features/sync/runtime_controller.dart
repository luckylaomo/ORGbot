import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../data/store.dart';

/// 机器人运行状态。
enum RuntimeState { unknown, stopped, starting, running, error }

/// APP 侧的运行时控制器。
///
/// 架构变化：不再依赖 shell 脚本或系统守护进程。**APP 就是控制面**——
/// 由它发起启动、停止、重载、健康检查，并把日志拉回来展示。
///
/// 前提：机器人侧提供 `/studio/runtime/*` 接口（见 docs/runtime-in-app.md）。
/// 之所以仍然需要一个进程宿主，是因为官方机器人是 Node.js 程序，Flutter
/// APP 无法在同一进程内运行它。三种可行的宿主形态在文档里对比。
class RuntimeController extends ChangeNotifier {
  RuntimeController._();

  static final RuntimeController instance = RuntimeController._();

  RuntimeState _state = RuntimeState.unknown;
  String? _detail;
  DateTime? _since;
  final List<String> _logs = <String>[];
  Timer? _poll;

  RuntimeState get state => _state;
  String? get detail => _detail;
  DateTime? get since => _since;
  List<String> get logs => List<String>.unmodifiable(_logs);
  bool get isRunning => _state == RuntimeState.running;

  /// 每 10 秒轮询一次状态，只在页面可见时调用 [startPolling]。
  void startPolling() {
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 10), (_) => refresh());
    refresh();
  }

  void stopPolling() {
    _poll?.cancel();
    _poll = null;
  }

  @override
  void dispose() {
    stopPolling();
    super.dispose();
  }

  String get _base {
    final host = PackStore.instance.settings.botHost.trim();
    return host.replaceAll(RegExp(r'/+$'), '');
  }

  String get _token => PackStore.instance.settings.botToken.trim();

  Future<HttpClientResponse> _request(String method, String path, {Object? body}) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    final uri = Uri.parse('$_base$path');
    final req = switch (method) {
      'POST' => await client.postUrl(uri),
      'PUT' => await client.putUrl(uri),
      _ => await client.getUrl(uri),
    };
    if (_token.isNotEmpty) req.headers.set('X-Studio-Token', _token);
    if (body != null) {
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(body));
    }
    final res = await req.close().timeout(const Duration(seconds: 10));
    return res;
  }

  Future<void> refresh() async {
    if (_base.isEmpty) {
      _set(RuntimeState.unknown, '未配置机器人地址');
      return;
    }
    try {
      final res = await _request('GET', '/studio/runtime/status');
      final text = await res.transform(utf8.decoder).join();
      if (res.statusCode != 200) {
        _set(RuntimeState.error, 'HTTP ${res.statusCode}：$text');
        return;
      }
      final data = jsonDecode(text) as Map<String, dynamic>;
      final s = (data['state'] as String?) ?? 'unknown';
      _set(
        switch (s) {
          'running' => RuntimeState.running,
          'starting' => RuntimeState.starting,
          'stopped' => RuntimeState.stopped,
          _ => RuntimeState.unknown,
        },
        (data['detail'] as String?) ?? (data['pid'] != null ? 'pid ${data['pid']}' : null),
      );
    } catch (err) {
      _set(RuntimeState.error, '无法连接：$err');
    }
  }

  Future<bool> start() async {
    _set(RuntimeState.starting, '正在启动…');
    final ok = await _command('/studio/runtime/start');
    await refresh();
    return ok;
  }

  Future<bool> stop() async {
    final ok = await _command('/studio/runtime/stop');
    await refresh();
    return ok;
  }

  Future<bool> restart() async {
    _set(RuntimeState.starting, '正在重启…');
    final ok = await _command('/studio/runtime/restart');
    await refresh();
    return ok;
  }

  Future<bool> reloadPacks() async => _command('/studio/runtime/reload');

  Future<bool> _command(String path) async {
    try {
      final res = await _request('POST', path);
      final text = await res.transform(utf8.decoder).join();
      if (res.statusCode >= 200 && res.statusCode < 300) {
        _appendLog('$path → 200');
        return true;
      }
      _set(RuntimeState.error, 'HTTP ${res.statusCode}：$text');
      return false;
    } catch (err) {
      _set(RuntimeState.error, '命令失败：$err');
      return false;
    }
  }

  /// 拉取最近日志。机器人侧只需返回纯文本。
  Future<void> fetchLogs() async {
    if (_base.isEmpty) return;
    try {
      final res = await _request('GET', '/studio/runtime/logs?lines=200');
      if (res.statusCode != 200) return;
      final text = await res.transform(utf8.decoder).join();
      _logs
        ..clear()
        ..addAll(text.split('\n').where((l) => l.trim().isNotEmpty).toList());
      notifyListeners();
    } catch (_) {}
  }

  void _appendLog(String line) {
    final ts = DateTime.now().toIso8601String().substring(11, 19);
    _logs.add('$ts  $line');
    if (_logs.length > 300) _logs.removeRange(0, _logs.length - 300);
    notifyListeners();
  }

  void _set(RuntimeState state, String? detail) {
    if (_state != state || _detail != detail) {
      if (state != _state) _since = DateTime.now();
      _state = state;
      _detail = detail;
      notifyListeners();
    }
  }
}
