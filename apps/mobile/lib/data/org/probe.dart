/// 机器人状态探测。
///
/// 之前这里是个空壳，永远返回「未检测」——下拉刷新看着在转，其实什么都没查。
///
/// 现在分三级，逐级降级，每一级失败都能说清原因：
///   L1 TCP 能否建连        → 连不上就是宿主没起（离线）
///   L2 GET /health 或 /studio/runtime/status → 拿到 uptime / 玩家数（在线）
///   L3 连上了但不像我们的服务 → 端口被别的程序占用（异常，带原因）
///
/// 只做只读 GET，不发送任何写操作，也不会执行远端指令。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'bot.dart';

/// 探测结果。
class ProbeResult {
  final BotRuntimeState state;

  /// 给人看的一句话。
  final String detail;

  final int? pid;
  final int? uptimeSec;
  final int? players;

  const ProbeResult({
    required this.state,
    required this.detail,
    this.pid,
    this.uptimeSec,
    this.players,
  });

  BotStatus toStatus() => BotStatus(
        state: state,
        detail: detail,
        pid: pid,
        uptimeSec: uptimeSec,
        checkedAt: DateTime.now(),
      );
}

/// 探测一台机器人。
Future<ProbeResult> probeBot(BotConfig bot) async {
  final host = bot.host.trim();
  if (host.isEmpty) {
    return const ProbeResult(
      state: BotRuntimeState.unknown,
      detail: '还没填运行时地址（不是 QQ AppID，是运行时的 http 地址）',
    );
  }

  Uri base;
  try {
    base = Uri.parse(host);
  } catch (_) {
    return const ProbeResult(
      state: BotRuntimeState.error,
      detail: '地址格式不对，应形如 http://127.0.0.1:8788',
    );
  }
  if (!base.hasScheme || base.host.isEmpty) {
    return const ProbeResult(
      state: BotRuntimeState.error,
      detail: '地址缺少 http:// 前缀或主机名',
    );
  }

  final port = base.hasPort ? base.port : (base.scheme == 'https' ? 443 : 80);

  // L1：TCP 连通性。连不上就不用再试 HTTP 了，直接判定宿主没运行。
  try {
    final socket = await Socket.connect(base.host, port, timeout: const Duration(seconds: 3));
    socket.destroy();
  } on SocketException catch (err) {
    final reason = err.osError?.message ?? err.message;
    return ProbeResult(
      state: BotRuntimeState.offline,
      detail: '连不上 $host（$reason）。填了 QQ 凭证不会自动上线——'
          '需要先在宿主上运行 node src/runtime.js',
    );
  } catch (err) {
    return ProbeResult(state: BotRuntimeState.offline, detail: '连接失败：$err');
  }

  // L2：依次尝试两个路径，兼容"只有 /health"和"只有 /studio"两种实现。
  final paths = <String>['/health', '/studio/runtime/status'];
  String? lastBody;
  int? lastCode;

  for (final path in paths) {
    final uri = base.replace(path: path);
    try {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
      final req = await client.getUrl(uri);
      req.headers.set('Accept', 'application/json');
      if (bot.token.trim().isNotEmpty) {
        req.headers.set('Authorization', 'Bearer ${bot.token.trim()}');
        req.headers.set('X-Org-Token', bot.token.trim());
      }
      final res = await req.close().timeout(const Duration(seconds: 6));
      final body = await res.transform(utf8.decoder).join();
      client.close(force: true);
      lastCode = res.statusCode;
      lastBody = body;

      if (res.statusCode == 401 || res.statusCode == 403) {
        return const ProbeResult(
          state: BotRuntimeState.error,
          detail: '服务在，但访问令牌不对（检查 Token）',
        );
      }
      if (res.statusCode != 200) continue;

      Map<String, dynamic>? json;
      try {
        final decoded = jsonDecode(body);
        if (decoded is Map) json = decoded.cast<String, dynamic>();
      } catch (_) {
        json = null;
      }
      if (json == null) continue;

      final ok = json['ok'] ?? true;
      if (ok != true) {
        return ProbeResult(
          state: BotRuntimeState.error,
          detail: '服务返回异常：${json['error'] ?? '未知原因'}',
        );
      }

      final uptimeMs = (json['uptimeMs'] as num?)?.toInt();
      final state = _parseState(json['state'] as String?);
      final name = (json['name'] as String?) ?? bot.name;
      final players = (json['players'] as num?)?.toInt();
      final gateway = json['gateway'] as String?;

      final bits = <String>[name];
      if (gateway != null) bits.add(gateway == 'ready' ? '网关已连接' : '网关连接中');
      if (players != null) bits.add('$players 名玩家');
      if (uptimeMs != null) bits.add('已运行 ${_fmtUptime(uptimeMs ~/ 1000)}');

      return ProbeResult(
        state: state,
        detail: bits.join(' · '),
        pid: (json['pid'] as num?)?.toInt(),
        uptimeSec: uptimeMs == null ? null : uptimeMs ~/ 1000,
        players: players,
      );
    } on TimeoutException {
      lastBody = '请求超时';
      continue;
    } catch (err) {
      lastBody = '$err';
      continue;
    }
  }

  // L3：端口开着，但没有我们认识的端点。
  return ProbeResult(
    state: BotRuntimeState.error,
    detail: lastCode == null
        ? '端口能连上，但没有响应（${lastBody ?? '未知'}）'
        : '端口能连上，但返回 $lastCode，不像是 ORG 运行时（${_short(lastBody)}）',
  );
}

BotRuntimeState _parseState(String? raw) => switch (raw) {
      'running' || 'online' => BotRuntimeState.online,
      'starting' => BotRuntimeState.starting,
      'stopped' || 'offline' => BotRuntimeState.offline,
      'error' => BotRuntimeState.error,
      _ => BotRuntimeState.online, // /health 返回 200 即视为在线
    };

String _short(String? body) {
  if (body == null || body.isEmpty) return '空响应';
  final t = body.replaceAll(RegExp(r'\s+'), ' ').trim();
  return t.length <= 40 ? t : '${t.substring(0, 40)}…';
}

String _fmtUptime(int sec) {
  if (sec < 60) return '$sec 秒';
  if (sec < 3600) return '${sec ~/ 60} 分钟';
  if (sec < 86400) return '${sec ~/ 3600} 小时';
  return '${sec ~/ 86400} 天';
}
