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
        // 运行根目录是 runtime/，入口在它下面
        final runRoot = Directory('${e.path}/runtime');
        if (!await runRoot.exists()) continue;
        await for (final f in runRoot.list(recursive: true)) {
          if (f is File && f.path.endsWith('main.js')) return runRoot.path;
        }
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
      // 运行根目录是 runtime/：插件里的程序就放在那儿，
      // 数据与 .env 也都在同一级，运行时按自己的 ROOT 找得到。
      final runRoot = '${dir.path}/runtime';
      final entryRel = _entryOf(bot).replaceFirst(RegExp(r'^runtime/'), '');
      final proc = await Process.start(
        node,
        <String>[entryRel, '--bot'],
        workingDirectory: runRoot,
        environment: <String, String>{
          if (NodeRuntime.libcxxPath() != null)
            'LD_LIBRARY_PATH': NodeRuntime.nativeLibDir()!,
          // 机器人自己写一份同步日志，方便出问题时回看。
          'ORG_LOG_FILE': '$runRoot/.org_run.log',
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
  /// 机器人入口脚本的相对路径（相对机器人目录）。
  static String _entryOf(BotConfig bot) {
    for (final id in bot.plugins) {
      final p = PluginStore.instance.byId(id);
      final e = p?.manifest.runtimeEntry;
      if (e != null && e.trim().isNotEmpty) return e.trim();
    }
    return 'runtime/src/main.js';
  }

  /// 这个机器人用的数据库文件名。
  ///
  /// 优先级：插件清单里声明的 runtime.db → 插件包里带的 .db 文件名 → data.db。
  /// APP 不再认识任何具体玩法的库名，全部由插件决定。
  static String dbNameFor(BotConfig bot) {
    for (final id in bot.plugins) {
      final p = PluginStore.instance.byId(id);
      if (p == null) continue;
      final declared = p.manifest.runtimeDb;
      if (declared != null && declared.trim().isNotEmpty) return declared.trim();
    }
    return 'data.db';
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
      final root = Directory('${docs.path}/bots/${bot.id}');
      if (!await root.exists()) return null;
      // 运行根目录是 runtime/，数据和程序都在它下面
      final runRoot = Directory('${root.path}/runtime');
      if (!await runRoot.exists()) return null;
      return runRoot;
    } catch (_) {
      return null;
    }
  }

  /// 解压项目并写入 .env。已存在则跳过解压（保留玩家改过的数据）。
  /// 准备机器人目录：从插件复制程序，保护已存在的数据库。
  ///
  /// 目录结构：
  ///   bots/<id>/runtime/src/main.js   程序（来自插件，可覆盖）
  ///   bots/<id>/data/*.json           插件配置（可覆盖）
  ///   bots/<id>/data/*.db             数据（永不覆盖）
  ///   bots/<id>/.env                  每次启动重写
  ///
  /// 关键原则：**程序可以重装，数据不能丢**。
  /// 所以复制前记下现有 db 的名字，复制后原样保留，绝不覆盖。
  Future<Directory?> _prepareProject(BotConfig bot) async {
    try {
      final docs = await getApplicationSupportDirectory();
      final dir = Directory('${docs.path}/bots/${bot.id}');
      final dataDir = Directory('${dir.path}/data');

      // 1) 找到这个机器人装的插件（取第一个带运行时的）
      InstalledPlugin? plugin;
      for (final id in bot.plugins) {
        final candidate = PluginStore.instance.byId(id);
        if (candidate != null && candidate.manifest.runtimeEntry != null) {
          plugin = candidate;
          break;
        }
      }
      if (plugin == null) return null; // 没装插件就没有程序可跑

      // 插件里的程序放在 runtime/ 下，所以运行根目录就是 runtime/。
      // 数据、配置、.env 必须都放进这个根目录，否则运行时按自己的 ROOT
      // （config.js 的上一级 = runtime/）去找，会找不到数据也读不到凭证。
      final runRoot = Directory('${dir.path}/runtime');
      final runData = Directory('${runRoot.path}/data');
      await runRoot.create(recursive: true);
      await runData.create(recursive: true);

      // 2) 先记下已有数据库的名字，复制程序时全部跳过
      final existingDbs = <String>{};
      if (await runData.exists()) {
        await for (final e in runData.list()) {
          if (e is File && e.path.toLowerCase().endsWith('.db')) {
            existingDbs.add(e.uri.pathSegments.last);
          }
        }
      }

      // 3) 版本标记：插件 id + 版本。插件升级才重装程序，数据不受影响。
      final wantMark = '${plugin.id}@${plugin.manifest.version}';
      final marker = File('${dir.path}/.ready');
      final haveMark = await marker.exists() ? (await marker.readAsString()).trim() : '';

      if (haveMark != wantMark) {
        // 程序：runtime/ 整份复制（src 等）
        final srcRuntime = Directory('${plugin.dir.path}/runtime');
        if (await srcRuntime.exists()) {
          await for (final e in srcRuntime.list(recursive: true)) {
            if (e is! File) continue;
            final rel = e.path.substring(srcRuntime.path.length + 1);
            if (rel.toLowerCase().endsWith('.db')) continue; // 数据不跟程序走
            final target = File('${runRoot.path}/$rel');
            await target.parent.create(recursive: true);
            await e.copy(target.path);
          }
        }

        // 配置 json：只补不覆盖，别冲掉用户改过的内容
        final pluginData = Directory('${plugin.dir.path}/data');
        if (await pluginData.exists()) {
          await for (final e in pluginData.list()) {
            if (e is! File) continue;
            final name = e.uri.pathSegments.last;
            if (name.toLowerCase().endsWith('.db')) continue;
            final target = File('${runData.path}/$name');
            if (await target.exists()) continue;
            await e.copy(target.path);
          }
        }

        await marker.writeAsString(wantMark);
      }

      // 4) 数据库：只补缺失的，已有数据绝不覆盖
      final pluginData = Directory('${plugin.dir.path}/data');
      if (await pluginData.exists()) {
        await for (final e in pluginData.list()) {
          if (e is! File) continue;
          final name = e.uri.pathSegments.last;
          if (!name.toLowerCase().endsWith('.db')) continue;
          if (existingDbs.contains(name)) continue;
          await e.copy('${runData.path}/$name');
        }
      }

      // 5) 入口校验（相对 runtime/）
      final entryRel = _entryOf(bot).replaceFirst(RegExp(r'^runtime/'), '');
      final entry = File('${runRoot.path}/$entryRel');
      if (!await entry.exists()) return null;

      // 6) 每次启动重写 .env：放在运行根目录，运行时才读得到
      final dbName = dbNameFor(bot);
      await File('${runRoot.path}/.env').writeAsString(<String>[
        'QQ_APP_ID=${bot.appId}',
        'QQ_APP_SECRET=${bot.appSecret}',
        'RUN_MODE=bot',
        'DB_PATH=./data/$dbName',
        'LOG_LEVEL=info',
        'BRIDGE_PORT=${bot.port}',
        'BRIDGE_ENABLED=false',
      ].join('\n'));

      return dir;
    } catch (err) {
      return null;
    }
  }
}
