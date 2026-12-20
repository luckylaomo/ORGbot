/// 内嵌 Node 运行时的定位与自检。
///
/// 目标：让 APP 自己跑机器人，不需要用户在外部启动 `node src/runtime.js`。
///
/// 实现要点（Android 的硬约束）：
///  - Android 10+ 禁止执行应用私有目录里写入的文件（SELinux untrusted_app），
///    所以不能把 node 复制到 getApplicationSupportDirectory 再 exec；
///  - 唯一可执行的位置是 APK 解压出来的 nativeLibraryDir（lib/arm64/）；
///  - 我们把 Node 二进制改名成 `libnode.so` 打进 jniLibs，系统会按 so 解压到那里，
///    文件权限可执行，且允许 exec。
///
/// 为什么不用平台通道拿 nativeLibraryDir：Flutter 没有现成 API，写 Kotlin 又要
/// 维护 android/ 目录。改从 /proc/self/maps 里找 libflutter.so 的路径，纯 Dart 即可。
///
/// 自检为什么逐项跑：之前把全部检查塞进一个脚本，`SQLITE ok` 之后就崩了，
/// 后面的项一个都没测到，也没法判断到底哪一步死的。现在每项单独起一个进程，
/// 谁崩了都能定位，而且不会互相掩盖。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// 单项检查结果。
class NodeCheckItem {
  final String label;
  final bool ok;
  final String detail;

  const NodeCheckItem(this.label, this.ok, this.detail);
}

/// 一次自检的结果。
class NodeCheckResult {
  final bool ok;
  final String output;
  final List<NodeCheckItem> items;

  const NodeCheckResult(this.ok, this.output, this.items);
}

class NodeRuntime {
  /// 从 /proc/self/maps 里推断 native 库目录。
  ///
  /// libflutter.so 一定被加载，且它的路径就是 `<nativeLibDir>/libflutter.so`。
  static String? nativeLibDir() {
    try {
      final maps = File('/proc/self/maps').readAsLinesSync();
      for (final line in maps) {
        final idx = line.indexOf('/libflutter.so');
        if (idx > 0) {
          return line.substring(line.indexOf('/'), idx);
        }
      }
    } catch (_) {
      // 读不到 maps 就返回 null，由调用方给出可读的错误。
    }
    return null;
  }

  /// 内嵌 node 的路径。
  static String? nodePath() {
    final dir = nativeLibDir();
    if (dir == null) return null;
    final path = '$dir/libnode.so';
    return File(path).existsSync() ? path : null;
  }

  /// 内嵌的 C++ 运行库（Node 二进制依赖它）。
  static String? libcxxPath() {
    final dir = nativeLibDir();
    if (dir == null) return null;
    final path = '$dir/libc++_shared.so';
    return File(path).existsSync() ? path : null;
  }

  /// 执行一段脚本，返回 (是否成功, 输出)。
  ///
  /// 单独起进程，超时 15 秒。崩了就是崩了，不影响别的检查。
  static Future<(bool, String)> _run(String node, String tag, String code,
      {String? workDir}) async {
    // 关键：脚本必须写在「有 node_modules 的目录」里。
    // Node 解析 import 是从**脚本所在路径**往上找 node_modules，不是看 cwd。
    // 写在系统临时目录里，import('ws') 永远找不到依赖。
    final baseDir = workDir ?? Directory.systemTemp.path;
    final file = File('$baseDir/.org_chk_$tag.mjs');
    try {
      // 包一层：异常打印出来，结尾强制 exit(0)，避免"进程不退出"被误判成失败。
      final wrapped = '''
try {
$code
} catch (e) {
  console.log('ERROR ' + (e && e.message ? e.message : e));
  process.exit(2);
}
process.exit(0);
''';
      await file.writeAsString(wrapped);
      final r = await Process.run(
        node,
        <String>[file.path],
        // 关键：在机器人项目目录里跑，import('ws') 才能解析到 node_modules/ws。
        // 放在临时目录里跑，模块解析找不到依赖，会误报"ws 不可用"。
        workingDirectory: workDir,
        environment: <String, String>{
          if (libcxxPath() != null) 'LD_LIBRARY_PATH': nativeLibDir()!,
        },
      ).timeout(const Duration(seconds: 15));

      final out = r.stdout.toString().trim();
      final err = r.stderr.toString().trim();
      if (r.exitCode == 0 && out.isNotEmpty) return (true, out);

      // 失败时优先用脚本自己打印的 ERROR 行（那是最具体的原因），
      // 其次才是 stderr 的第一行。
      final fromOut = out
          .split('\n')
          .firstWhere((l) => l.trim().startsWith('ERROR'), orElse: () => '');
      final firstErr = err.split('\n').firstWhere(
            (l) => l.trim().isNotEmpty && !l.contains('linker') && !l.contains('WARNING'),
            orElse: () => '',
          );
      final detail = fromOut.isNotEmpty
          ? fromOut.replaceFirst('ERROR ', '')
          : firstErr;
      return (false, '退出码 ${r.exitCode}${detail.isEmpty ? '' : ' · $detail'}');
    } on TimeoutException {
      return (false, '超时（15 秒无响应）');
    } catch (err) {
      return (false, '$err');
    } finally {
      try {
        if (await file.exists()) await file.delete();
      } catch (_) {}
    }
  }

  /// 启动预检：在项目目录里真跑一遍机器人，抓全部输出。
  ///
  /// 自检只能验"单个能力能不能用"，验不出"整个机器人启动会不会崩"。
  /// 这个预检会真的把机器人拉起来，等几秒，然后强制结束，把输出原样返回。
  /// 崩溃点、缺依赖、配置错误——都能从这段输出里直接看出来。
  static Future<String> startupProbe({
    required String projectDir,
    Duration wait = const Duration(seconds: 4),
    bool botRunning = false,
  }) async {
    // 机器人已经在跑的时候再预检，会启动第二个实例：
    // 两个进程抢同一个数据库文件，必然互相锁死，看到的错误全是假的。
    if (botRunning) {
      return '机器人正在运行，无法预检。\n'
          '请先在详情页点「停止」，再回来预检——'
          '同时跑两个实例会抢同一个数据库，结果不可信。';
    }

    final node = nodePath();
    if (node == null) return '找不到内嵌运行时（libnode.so）';
    if (!File('$projectDir/src/main.js').existsSync()) {
      return '项目目录里没有 src/main.js，请先启动一次以解压代码';
    }

    try {
      final buf = StringBuffer();
      // 先把环境情况打出来：进程静默退出时，这几行就是唯一的线索。
      final envFile = File('$projectDir/.env');
      buf.writeln('[预检] 运行时：${File(node).lengthSync() ~/ 1048576} MB');
      buf.writeln('[预检] 项目目录：$projectDir');
      buf.writeln('[预检] 入口文件存在：${File('$projectDir/src/main.js').existsSync()}');
      buf.writeln('[预检] 配置文件存在：${envFile.existsSync()}');
      if (envFile.existsSync()) {
        final txt = envFile.readAsStringSync();
        String pick(String key) =>
            RegExp('^$key=(.*)\$', multiLine: true).firstMatch(txt)?.group(1)?.trim() ?? '';
        final id = pick('QQ_APP_ID');
        final secret = pick('QQ_APP_SECRET');
        buf.writeln('[预检] AppID 长度：${id.length}　密钥长度：${secret.length}');
        if (secret.isEmpty) buf.writeln('[预检] ⚠ 密钥为空，机器人会直接退出');
      }
      buf.writeln('[预检] ── 以下为机器人输出 ──');

      // 用 shell 重定向把输出写进文件，再从文件读。
      // 直接读子进程的管道在某些情况下会丢输出（进程秒退时），
      // 写文件没有这个竞态，日志一定在。
      final logFile = File('$projectDir/.org_run.log');
      if (await logFile.exists()) await logFile.delete();

      final cmd = StringBuffer();
      if (libcxxPath() != null) cmd.write('LD_LIBRARY_PATH="${nativeLibDir()}" ');
      // ORG_LOG_FILE 让机器人自己用同步方式写日志。
      // 只靠 shell 重定向不够：标准输出是异步写，进程秒退会丢内容。
      cmd.write('ORG_LOG_FILE="${logFile.path}" ');
      // exec 让 node 直接替换掉 shell：进程号不变。
      // 不加 exec 的话，预检结束时杀掉的只是 shell，
      // 里面的 node 会变成孤儿继续连着网关，和正式启动的实例互相踢。
      cmd.write('exec "${node}" src/main.js --bot ');
      // 标准输出写到旁边另一个文件：同步日志已经覆盖了同样内容，
      // 写同一个文件会让每条日志出现两遍。
      cmd.write('>> "${logFile.path}.stdout" 2>&1');

      final proc = await Process.start(
        '/system/bin/sh',
        <String>['-c', cmd.toString()],
        workingDirectory: projectDir,
      );

      int? code;
      proc.exitCode.then((c) => code = c);
      await Future<void>.delayed(wait);
      if (code == null) {
        proc.kill(ProcessSignal.sigterm);
        await Future<void>.delayed(const Duration(milliseconds: 800));
        if (code == null) proc.kill(ProcessSignal.sigkill);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }

      // 给文件一点落盘时间，再读。
      await Future<void>.delayed(const Duration(milliseconds: 300));
      // 两个文件都看：同步日志由机器人自己写，标准输出是 shell 重定向。
      // 不同本体的支持程度不一样，哪个有内容就用哪个。
      final syncLog = File(logFile.path);
      final stdLog = File('${logFile.path}.stdout');
      final parts = <String>[];
      if (await syncLog.exists()) {
        final t = (await syncLog.readAsString()).trim();
        if (t.isNotEmpty) parts.add(t);
      }
      if (await stdLog.exists()) {
        final t = (await stdLog.readAsString()).trim();
        if (t.isNotEmpty) parts.add(t);
      }
      buf.writeln(parts.isEmpty
          ? '（没有任何输出：进程在打印第一行之前就被结束了）'
          : parts.join('\n'));

      final text = buf.toString().trim();
      final head = code == null ? '（预检结束，进程当时仍在运行）' : '（进程退出，退出码 $code）';
      return '$head\n$text';
    } catch (err) {
      return '预检失败：$err';
    }
  }

  /// 自检：逐项验证机器人真正依赖的能力。
  static Future<NodeCheckResult> selfCheck({String? projectDir}) async {
    final node = nodePath();
    if (node == null) {
      final dir = nativeLibDir();
      final msg = dir == null
          ? '找不到 native 库目录（/proc/self/maps 里没有 libflutter.so）'
          : '在 $dir 里没有找到 libnode.so——说明 APK 没打进 Node 运行时';
      return NodeCheckResult(false, msg, const <NodeCheckItem>[]);
    }

    final items = <NodeCheckItem>[];

    Future<void> check(String label, String tag, String code,
        {bool required = true, String? workDir}) async {
      final (ok, detail) = await _run(node, tag, code, workDir: workDir);
      items.add(NodeCheckItem(label, ok, detail));
    }

    // 1) 能不能启动
    await check('Node 启动', 'ver', 'console.log(process.version);');

    // 2) sqlite：打开、写入、读回
    await check(
      'SQLite 读写',
      'sqlite',
      "const {DatabaseSync}=await import('node:sqlite');"
          "const d=new DatabaseSync(':memory:');"
          "d.exec('CREATE TABLE t(a TEXT)');"
          "d.prepare('INSERT INTO t VALUES (?)').run('ok');"
          "const v=d.prepare('SELECT a FROM t').get().a;"
          "try { d.close(); } catch (e) { /* close 失败不影响读写能力判断 */ }"
          "console.log(v);",
    );

    // 2b) 真实文件数据库（不是内存库）。
    //     自检里 :memory: 能过，但机器人用的是带 WAL 的文件库，
    //     那是完全不同的代码路径（文件 IO + mmap），必须单独验一次。
    // 依赖类检查（文件库、长连接）必须在项目目录里跑，否则找不到依赖。
    if (projectDir == null) {
      items.add(const NodeCheckItem(
        '依赖类检查（文件库 / 长连接）',
        true,
        '跳过：还没有解压过机器人代码。先到机器人详情页点一次「启动」再回来测。',
      ));
    }

    if (projectDir != null) await check(
      '文件数据库 + WAL',
      'dbfile',
      "const {DatabaseSync}=await import('node:sqlite');"
          "const fs=await import('node:fs');"
          "const p='.org_chk.db';"
          "try{fs.unlinkSync(p)}catch{}"
          "const d=new DatabaseSync(p);"
          "d.exec('PRAGMA journal_mode=WAL');"
          "d.exec('CREATE TABLE t(a TEXT)');"
          "d.prepare('INSERT INTO t VALUES (?)').run('ok');"
          "const v=d.prepare('SELECT a FROM t').get().a;"
          "console.log(v);",
      workDir: projectDir,
    );

    // 2c) 压缩解压 —— 官方网关的部分帧是压缩过的，机器人用流式解压处理。
    //     同步解压和流式解压是两条不同路径，这里两条都验。
    await check(
      '压缩解压',
      'zlib',
      "const zlib = (await import('node:zlib')).default;"
          "const raw = Buffer.from('hello-gateway');"
          "const packed = zlib.deflateSync(raw);"
          "const back = zlib.inflateSync(packed).toString();"
          "const inf = zlib.createInflate({ flush: zlib.constants.Z_SYNC_FLUSH });"
          "let streamed = '';"
          "inf.on('data', (c) => { streamed += c.toString(); });"
          "await new Promise((done) => { inf.on('end', done); inf.end(packed); });"
          "console.log(back === 'hello-gateway' && streamed.length > 0 ? 'ok' : 'bad');",
    );

    // 3) WebSocket —— QQ 网关靠它。
    //
    // 这里刻意**不碰 globalThis.WebSocket**：这个构建上一碰就 SIGABRT（退出码 -6，
    // 连取属性描述符都会崩）。机器人已经改用随包附带的 ws 包，所以自检也应该
    // 检测 ws 能不能加载，而不是检测那个坏掉的全局对象。
    // 长连接的四个底层依赖，逐个测。
    // 之前只知道「长连接整体崩」，但不知道是哪个模块崩的——
    // 分开测才能定位到具体那一个。
    await check('网络模块', 'net', "await import('node:net'); console.log('ok');");
    await check('加密通道', 'tls', "await import('node:tls'); console.log('ok');");
    await check(
      '随机数 / 事件 / HTTP',
      'misc',
      "await import('node:crypto');await import('node:events');await import('node:http');console.log('ok');",
    );
    // 这两个之前漏测了。终端交互模块一旦不可用，
    // 入口脚本会在任何代码执行前就崩掉——表现为"退出码 1、日志空白"。
    await check('终端交互模块', 'readline', "await import('node:readline'); console.log('ok');");
    await check(
      '子进程 / 路径解析',
      'misc2',
      "await import('node:child_process');await import('node:url');await import('node:path');console.log('ok');",
    );

    // 最后再整体验一次自研客户端。
    if (projectDir != null) await check(
      '长连接客户端',
      'ws',
      "const m = await import('./src/gateway/mini-ws.js');"
          "if (typeof m.MiniSocket !== 'function') { console.log('bad'); }"
          "else { const s = new m.MiniSocket('ws://127.0.0.1:1/');"
          "console.log('ok:' + s.constructor.name); }",
      workDir: projectDir,
    );

    // 4) fetch —— 调 QQ 开放平台接口
    await check('fetch', 'fetch', "console.log(typeof fetch);");

    // 5) crypto —— 签名与随机数
    await check('crypto.subtle', 'crypto', "console.log(typeof crypto?.subtle);");

    // 6) ESM + 文件系统 —— 机器人是 ESM 模块
    // 注意：静态 import 不能写在 try 块里（语法错误），所以用 await import。
    await check(
      'ESM 与文件系统',
      'esm',
      "const fs = await import('node:fs');"
          "const os = await import('node:path');"
          "console.log(fs.default.readFileSync && os.default.join ? 'ok' : 'bad');",
    );

    final required = items.take(4).toList();
    final allOk = required.every((i) => i.ok);
    final buf = StringBuffer();
    for (final it in items) {
      buf.writeln('${it.ok ? '✓' : '✗'} ${it.label}：${it.detail}');
    }
    return NodeCheckResult(allOk, buf.toString().trimRight(), items);
  }
}
