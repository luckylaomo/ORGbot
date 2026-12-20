/// ORG Runtime 客户端：启动 / 停止 / 重启 / 拉日志。
///
/// 之前详情页的按钮全是 `() {}` 空实现，点了没反应。这里把它们接上真接口。
///
/// 日志用「游标增量拉取」而不是 WebSocket：
///  - 手机切后台再回来，WebSocket 会断，游标还在，能续上；
///  - 断线重连不需要额外状态机；
///  - 服务端只需要一个 `since` 参数，实现简单。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'bot.dart';

/// 一次日志增量。
class LogChunk {
  final int cursor;
  final List<String> lines;

  const LogChunk({required this.cursor, required this.lines});
}

/// 运行时操作结果。
class RuntimeResult {
  final bool ok;
  final String message;

  const RuntimeResult(this.ok, this.message);
}

class RuntimeClient {
  final BotConfig bot;

  RuntimeClient(this.bot);

  String get _base => bot.host.trim().replaceAll(RegExp(r'/+$'), '');

  bool get _configured => _base.isNotEmpty;

  Future<HttpClientResponse> _open(String method, String path) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    final uri = Uri.parse('$_base$path');
    final req = switch (method) {
      'POST' => await client.postUrl(uri),
      _ => await client.getUrl(uri),
    };
    req.headers.set('Accept', 'application/json');
    if (bot.token.trim().isNotEmpty) {
      req.headers.set('Authorization', 'Bearer ${bot.token.trim()}');
      req.headers.set('X-Org-Token', bot.token.trim());
    }
    return req.close().timeout(const Duration(seconds: 10));
  }

  Future<RuntimeResult> _post(String path, String okText) async {
    if (!_configured) return const RuntimeResult(false, '还没填运行时地址');
    try {
      final res = await _open('POST', path);
      final body = await res.transform(utf8.decoder).join();
      if (res.statusCode >= 200 && res.statusCode < 300) {
        return RuntimeResult(true, okText);
      }
      if (res.statusCode == 401 || res.statusCode == 403) {
        return const RuntimeResult(false, '访问令牌不对');
      }
      return RuntimeResult(false, 'HTTP ${res.statusCode}：${_short(body)}');
    } on SocketException {
      return const RuntimeResult(false, '连不上运行时，先在宿主上启动 node src/runtime.js');
    } catch (err) {
      return RuntimeResult(false, '请求失败：$err');
    }
  }

  Future<RuntimeResult> start() => _post('/org/start', '已发送启动指令');
  Future<RuntimeResult> stop() => _post('/org/stop', '已停止');
  Future<RuntimeResult> restart() => _post('/org/restart', '正在重启');

  /// 拉取 since 之后的日志。
  Future<LogChunk?> logs(int since) async {
    if (!_configured) return null;
    try {
      final res = await _open('GET', '/org/logs?since=$since');
      if (res.statusCode != 200) return null;
      final body = await res.transform(utf8.decoder).join();
      final json = jsonDecode(body);
      if (json is! Map) return null;
      final cursor = (json['cursor'] as num?)?.toInt() ?? since;
      final lines = (json['lines'] as List?)?.whereType<String>().toList() ?? const <String>[];
      return LogChunk(cursor: cursor, lines: lines);
    } catch (_) {
      return null;
    }
  }

  static String _short(String? body) {
    if (body == null || body.isEmpty) return '空响应';
    final t = body.replaceAll(RegExp(r'\s+'), ' ').trim();
    return t.length <= 60 ? t : '${t.substring(0, 60)}…';
  }
}

/// 日志流：定时增量拉取，供详情页实时显示。
class LogStream {
  final RuntimeClient client;
  final void Function(List<String> lines) onLines;

  Timer? _timer;
  int _cursor = 0;
  bool _busy = false;

  LogStream({required this.client, required this.onLines});

  int get cursor => _cursor;

  /// 开始轮询。间隔 1.5 秒——够"实时"，又不会把手机电池吃光。
  void start({Duration interval = const Duration(milliseconds: 1500)}) {
    _timer?.cancel();
    _tick();
    _timer = Timer.periodic(interval, (_) => _tick());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _tick() async {
    if (_busy) return;
    _busy = true;
    try {
      final chunk = await client.logs(_cursor);
      if (chunk != null && chunk.lines.isNotEmpty) {
        _cursor = chunk.cursor;
        onLines(chunk.lines);
      } else if (chunk != null) {
        _cursor = chunk.cursor;
      }
    } finally {
      _busy = false;
    }
  }

  void dispose() => stop();
}
