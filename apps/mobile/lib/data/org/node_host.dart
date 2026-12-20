/// 在 APP 内直接跑机器人。
///
/// 流程：
///   1. 首次启动时把 assets/bot.zip 解压到 `<应用支持目录>/bots/<botId>/`
///   2. 用 APP 里填的 AppID/AppSecret 生成 `.env`
///   3. 用 APK 内置的 libnode.so 启动 `src/main.js --bot`
///   4. 捕获 stdout/stderr 供日志面板显示
///
/// 为什么不用 HTTP 中转：机器人就在本进程旁边跑，没必要再起一个守护服务。
/// 只有"远程宿主"模式才需要走 HTTP。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'bot.dart';
import 'node_runtime.dart';
import 'zip_reader.dart';

/// 一个正在运行的机器人实例。
class BotProcess {
  final Process process;
  final Directory dir;
  final DateTime startedAt;
  final List<String> logs = <String>[];

  BotProcess({required this.process, required this.dir}) : startedAt = DateTime.now();

  /// 进程是否还活着。Android 上有 /proc，直接看目录最稳（不会给进程发信号）。
  bool get alive => aliveByPid;

  bool get aliveByPid {
    try {
      return Directory('/proc/${process.pid}').existsSync();
    } catch (_) {
      return false;
    }
  }

  int get uptimeSec => DateTime.now().difference(startedAt).inSeconds;
}

/// 全进程唯一的机器人进程管理。
class NodeHost {
  NodeHost._();

  static final NodeHost instance = NodeHost._();

  final Map<String, BotProcess> _running = <String, BotProcess>{};

  bool isRunning(String botId) {
    final p = _running[botId];
    if (p == null) return false;
    if (!p.aliveByPid) {
      _running.remove(botId);
      return false;
    }
    return true;
  }

  BotProcess? processOf(String botId) => _running[botId];

  /// 日志快照。
  List<String> logsOf(String botId) => _running[botId]?.logs ?? const <String>[];

  /// 启动一个机器人。
  Future<String?> start(BotConfig bot) async {
    if (isRunning(bot.id)) return null;

    final node = NodeRuntime.nodePath();
    if (node == null) {
      return 'APK 里没有 Node 运行时（libnode.so），无法在本机启动';
    }

    final dir = await _prepareProject(bot);
    if (dir == null) return '解压机器人代码失败';

    try {
      final proc = await Process.start(
        node,
        <String>['src/main.js', '--bot'],
        workingDirectory: dir.path,
        environment: <String, String>{
          if (NodeRuntime.libcxxPath() != null)
            'LD_LIBRARY_PATH': NodeRuntime.nativeLibDir()!,
        },
      );

      final bp = BotProcess(process: proc, dir: dir);
      _running[bot.id] = bp;

      void collect(String chunk) {
        for (final line in chunk.split('\n')) {
          if (line.trim().isEmpty) continue;
          bp.logs.add(line);
        }
        if (bp.logs.length > 400) bp.logs.removeRange(0, bp.logs.length - 400);
      }

      proc.stdout.transform(utf8.decoder).listen(collect);
      proc.stderr.transform(utf8.decoder).listen(collect);
      proc.exitCode.then((code) {
        bp.logs.add('[host] 进程退出，退出码 $code');
        _running.remove(bot.id);
      });

      return null;
    } catch (err) {
      return '启动失败：$err';
    }
  }

  /// 停止。
  Future<void> stop(String botId) async {
    final p = _running.remove(botId);
    if (p == null) return;
    try {
      p.process.kill(ProcessSignal.sigterm);
      // 给它 3 秒优雅退出，然后强杀。
      await p.process.exitCode.timeout(const Duration(seconds: 3));
    } catch (_) {
      try {
        p.process.kill(ProcessSignal.sigkill);
      } catch (_) {}
    }
  }

  /// 解压项目并写入 .env。已存在则跳过解压（保留玩家改过的数据）。
  Future<Directory?> _prepareProject(BotConfig bot) async {
    try {
      final docs = await getApplicationSupportDirectory();
      final dir = Directory('${docs.path}/bots/${bot.id}');
      final marker = File('${dir.path}/.ready');

      if (!await marker.exists()) {
        final raw = await rootBundle.load('assets/bot.zip');
        final archive = readZip(Uint8List.sublistView(raw));
        for (final entry in archive.entries) {
          final target = File('${dir.path}/${entry.path}');
          await target.parent.create(recursive: true);
          await target.writeAsBytes(entry.bytes, flush: true);
        }
        await dir.create(recursive: true);
        await marker.writeAsString(DateTime.now().toIso8601String());
      }

      // 每次启动都重写 .env：玩家可能刚改过凭证。
      final env = File('${dir.path}/.env');
      await env.writeAsString(<String>[
        'QQ_APP_ID=${bot.appId}',
        'QQ_APP_SECRET=${bot.appSecret}',
        'RUN_MODE=bot',
        'DB_PATH=./data/changsheng.db',
        'LOG_LEVEL=info',
        // 本机模式下机器人不需要对外开端口，避免和远程模式冲突。
        'BRIDGE_ENABLED=false',
      ].join('\n'));

      return dir;
    } catch (err) {
      return null;
    }
  }
}
