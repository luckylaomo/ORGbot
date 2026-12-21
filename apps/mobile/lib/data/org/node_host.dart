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
import 'keep_alive.dart';
import 'node_runtime.dart';
import 'plugin_store.dart';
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

  /// 最近一次退出信息：botId → (退出码, 最后的输出)。进程崩了要能说出为什么。
  final Map<String, ({int code, List<String> tail})> _lastExit =
      <String, ({int code, List<String> tail})>{};

  /// 取最近一次退出信息。
  ({int code, List<String> tail})? lastExitOf(String botId) => _lastExit[botId];

  /// 找一个已解压的机器人项目目录，供自检在正确的模块解析环境下运行。
  /// 还没有机器人时返回 null，自检会说明"跳过"。
  Future<String?> anyProjectDir() async {
    try {
      final docs = await getApplicationSupportDirectory();
      final root = Directory('${docs.path}/bots');
      if (!await root.exists()) return null;
      await for (final e in root.list()) {
        if (e is! Directory) continue;
        // 必须有自研长连接客户端才算一个可用的项目目录。
        if (await File('${e.path}/src/gateway/mini-ws.js').exists()) return e.path;
      }
    } catch (_) {}
    return null;
  }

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

    // 凭证不全就别起进程了：机器人拿不到 AppID/密钥会立刻退出码 1，
    // 而且报错信息容易被吞掉，玩家只看到"启动失败"不知道缺什么。
    if (bot.appId.trim().isEmpty) {
      return 'AppID 是空的。请在机器人设置里补全 QQ 开放平台的 AppID。';
    }
    if (bot.appSecret.trim().isEmpty) {
      return 'AppSecret 是空的。请在机器人设置里补全密钥——只有 AppID 连不上 QQ。';
    }

    final dir = await _prepareProject(bot);
    if (dir == null) return '解压机器人代码失败';

    // 起新实例前先清掉残留进程，避免自己和自己抢网关会话。
    final orphans = killOrphanBotProcesses();
    if (orphans > 0) {
      // 等它们真的消失
      await Future<void>.delayed(const Duration(milliseconds: 600));
    }

    try {
      final proc = await Process.start(
        node,
        <String>['src/main.js', '--bot'],
        workingDirectory: dir.path,
        environment: <String, String>{
          if (NodeRuntime.libcxxPath() != null)
            'LD_LIBRARY_PATH': NodeRuntime.nativeLibDir()!,
          // 机器人自己写一份同步日志，方便出问题时回看。
          'ORG_LOG_FILE': '${dir.path}/.org_run.log',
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
        _lastExit[bot.id] = (
          code: code,
          tail: bp.logs.length > 12 ? bp.logs.sublist(bp.logs.length - 12) : List<String>.from(bp.logs),
        );
        _running.remove(bot.id);
      });

      // 进程还活着就挂上前台服务，让系统别在切后台时把它冻掉。
      // 少了这一步，用户一切走 socket 就会被掐断（日志里的 1006）。
      await KeepAlive.start(bot.name);

      // 等一小会儿：很多崩溃发生在启动后几百毫秒内（模块加载失败、缺依赖等）。
      // 立刻报"已启动"是假的，宁可多等这一下。
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      if (!isRunning(bot.id)) {
        final exit = _lastExit[bot.id];
        final tail = exit?.tail ?? const <String>[];
        final reason = exit == null ? '进程没能启动' : '进程已退出，退出码 ${exit.code}';
        return tail.isEmpty ? reason : '$reason\n${tail.join('\n')}';
      }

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
      // 给它 3 秒优雅退出。
      await p.process.exitCode.timeout(const Duration(seconds: 3));
    } catch (_) {
      // 还没退就强杀，并且要等它真的消失再返回——
      // 否则紧接着的启动会让同一个机器人出现两个实例，
      // 网关那边会报「会话已绑在另一个 IP 上」并把两边轮流踢掉。
      try {
        p.process.kill(ProcessSignal.sigkill);
      } catch (_) {}
      for (var i = 0; i < 20; i++) {
        if (!p.aliveByPid) break;
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    } finally {
      // 一个都不剩就撤掉前台服务，通知栏跟着消失。
      if (_running.isEmpty) await KeepAlive.stop();
    }
  }

  /// 扫描本机所有正在跑机器人入口的进程。
  ///
  /// 为什么要这个：如果上一次的进程没被正确杀掉（比如应用被系统回收、
  /// 或者预检残留），它会继续占着 QQ 网关的会话。新实例连上去就会被
  /// 「会话已绑在另一个 IP 上」踢掉，表现成"运行中但没反应"。
  List<int> findBotProcesses() {
    final pids = <int>[];
    try {
      for (final entry in Directory('/proc').listSync()) {
        if (entry is! Directory) continue;
        final pid = int.tryParse(entry.path.split('/').last);
        if (pid == null) continue;
        // 正在管理的进程不杀，只清残留
        if (_running.values.any((p) => p.process.pid == pid)) continue;
        try {
          // cmdline 的参数用空字节分隔
          final raw = File('${entry.path}/cmdline').readAsStringSync();
          if (raw.contains('main.js') && raw.contains('bot')) pids.add(pid);
        } catch (_) {
          // 读不到就跳过（别的应用的进程本来就读不到）
        }
      }
    } catch (_) {}
    return pids;
  }

  /// 清掉所有残留的机器人进程，返回清掉的个数。
  int killOrphanBotProcesses() {
    var killed = 0;
    for (final pid in findBotProcesses()) {
      try {
        Process.killPid(pid, ProcessSignal.sigkill);
        killed += 1;
      } catch (_) {}
    }
    return killed;
  }

  /// 根据机器人装的插件决定跑哪个本体。
  ///
  /// 装了橘子修仙传就跑橘子本体，否则跑长生渡本体。
  /// 两个本体各自带数据与玩法，互不干扰。
  /// 玩法本体选择。
  ///
  /// 优先用机器人配置里显式指定的 engine；只有设为 auto 时才靠插件判断。
  /// 之前只靠插件判断，插件装了却没关联到这台机器人时会认错，
  /// 表现成"装了橘子却跑成长生渡"。
  /// 这个机器人用的数据库文件名。
  ///
  /// 两个本体的库名不同：长生渡是 changsheng.db，橘子是 orange.db。
  /// 之前写死成 changsheng.db，导致橘子恢复的 orange.db 根本没被读——
  /// 表现就是"恢复成功了，但排行榜还是空的"。
  static String dbNameFor(BotConfig bot) {
    if (bot.engine == 'juzi') return 'orange.db';
    if (bot.engine == 'changsheng') return 'changsheng.db';
    // 自动模式跟本体走，和 _assetFor 保持一致
    final ids = <String>[...bot.plugins];
    final joined = ids.join(' ').toLowerCase();
    if (joined.contains('juzi') || joined.contains('橘子')) return 'orange.db';
    return 'changsheng.db';
  }

  static const List<String> engineOptions = <String>['auto', 'changsheng', 'juzi'];

  static String engineLabel(String engine) => switch (engine) {
        'changsheng' => '长生渡',
        'juzi' => '橘子修仙传',
        _ => '按插件自动判断',
      };

  String _assetFor(BotConfig bot) {
    if (bot.engine == 'juzi') return 'assets/bot_juzi.zip';
    if (bot.engine == 'changsheng') return 'assets/bot.zip';

    // 自动模式：先看这台机器人关联的插件，再看商店里装了哪些，
    // 只有一个玩法时直接用它，避免"装了却没关联"导致认错。
    final ids = <String>[...bot.plugins];
    if (ids.isEmpty) {
      for (final p in PluginStore.instance.plugins) {
        ids.add(p.id);
      }
    }
    final joined = ids.join(' ').toLowerCase();
    if (joined.contains('juzi') || joined.contains('橘子')) return 'assets/bot_juzi.zip';
    return 'assets/bot.zip';
  }

  /// 机器人的项目目录。已解压过就返回路径，否则 null。
  ///
  /// 存档导入需要往 data/ 里放数据库，所以要有这个公开入口。
  /// 准备好目录但不启动进程。
  ///
  /// 恢复存档用：玩家不该为了导个数据先点一次启动。
  /// 这里把本体解压好、配置写好，目录就绪后直接往 data/ 里放数据库即可。
  Future<Directory?> ensureProjectDir(BotConfig bot) async {
    if (NodeRuntime.nodePath() == null) {
      return null; // 运行时缺失，解压了也用不了
    }
    return _prepareProject(bot);
  }

  Future<Directory?> projectDirOf(BotConfig bot) async {
    try {
      final docs = await getApplicationSupportDirectory();
      final dir = Directory('${docs.path}/bots/${bot.id}');
      if (!await dir.exists()) return null;
      // 没解压过（缺入口文件）就当不存在
      if (!await File('${dir.path}/src/main.js').exists()) return null;
      return dir;
    } catch (_) {
      return null;
    }
  }

  /// 解压项目并写入 .env。已存在则跳过解压（保留玩家改过的数据）。
  Future<Directory?> _prepareProject(BotConfig bot) async {
    try {
      final docs = await getApplicationSupportDirectory();
      final dir = Directory('${docs.path}/bots/${bot.id}');
      final marker = File('${dir.path}/.ready');
      final asset = _assetFor(bot);

      // 标记里记下用的哪个本体；换了插件就重新解压。
      final wantMark = '$asset';
      final haveMark = await marker.exists() ? (await marker.readAsString()).trim() : '';
      if (haveMark != wantMark) {
        if (await dir.exists()) await dir.delete(recursive: true);
      }

      if (!await marker.exists()) {
        final raw = await rootBundle.load(_assetFor(bot));
        final archive = readZip(Uint8List.sublistView(raw));
        for (final entry in archive.entries) {
          final target = File('${dir.path}/${entry.path}');
          await target.parent.create(recursive: true);
          await target.writeAsBytes(entry.bytes, flush: true);
        }
        await dir.create(recursive: true);
        await marker.writeAsString(wantMark);
      }

      // 完整性校验：解压出来必须是可读的 JS 文本。
      // 如果 zip 解压出错（压缩方式不支持、目录穿越被拦等），这里能立刻发现，
      // 而不是等 Node 报一堆语法错误。
      final entry = File('${dir.path}/src/main.js');
      if (!await entry.exists()) return null;
      final head = await entry.readAsString().catchError((_) => '');
      // main.js 的第一行注释是稳定的特征，用它判断解压是否成功。
      if (!head.contains('终端模拟器') || !head.contains('import')) {
        return null;
      }

      // 长连接客户端必须落盘，否则连不上网关。
      if (!await File('${dir.path}/src/gateway/mini-ws.js').exists()) {
        return null;
      }

      // 每次启动都重写 .env：玩家可能刚改过凭证。
      final env = File('${dir.path}/.env');
      await env.writeAsString(<String>[
        'QQ_APP_ID=${bot.appId}',
        'QQ_APP_SECRET=${bot.appSecret}',
        'RUN_MODE=bot',
        'DB_PATH=./data/${dbNameFor(bot)}',
        'LOG_LEVEL=info',
        // 本机模式下机器人不需要对外开端口，避免和远程模式冲突。
        // 端口按机器人分配，避免多台机器人抢同一个端口。
        'BRIDGE_PORT=${bot.port}',
        'BRIDGE_ENABLED=false',
      ].join('\n'));

      return dir;
    } catch (err) {
      return null;
    }
  }
}
