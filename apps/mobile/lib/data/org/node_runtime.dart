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
library;

import 'dart:io';

/// 一次自检的结果。
class NodeCheckResult {
  final bool ok;
  final String output;

  const NodeCheckResult(this.ok, this.output);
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
          final path = line.substring(line.indexOf('/'), idx);
          return path;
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

  /// 自检：跑一段脚本，验证 node 能启动、sqlite 可用、全局 WebSocket 存在。
  ///
  /// 这三项正好是机器人最依赖的能力，全过就说明可以往下接。
  static Future<NodeCheckResult> selfCheck() async {
    final node = nodePath();
    if (node == null) {
      final dir = nativeLibDir();
      return NodeCheckResult(
        false,
        dir == null
            ? '找不到 native 库目录（/proc/self/maps 里没有 libflutter.so）'
            : '在 $dir 里没有找到 libnode.so——说明 APK 没打进 Node 运行时',
      );
    }

    final script = File(
      '${Directory.systemTemp.path}/org_node_check.mjs',
    );
    try {
      await script.writeAsString('''
console.log('NODE_VERSION ' + process.version);
const { DatabaseSync } = await import('node:sqlite');
const db = new DatabaseSync(':memory:');
db.exec('CREATE TABLE t(a TEXT)');
db.prepare('INSERT INTO t VALUES (?)').run('ok');
console.log('SQLITE ' + db.prepare('SELECT a FROM t').get().a);
db.close();
console.log('WEBSOCKET ' + typeof WebSocket);
console.log('FETCH ' + typeof fetch);
''');

      final result = await Process.run(
        node,
        <String>[script.path],
        environment: <String, String>{
          // 让动态链接器能找到随包附带的 libc++_shared.so
          if (libcxxPath() != null) 'LD_LIBRARY_PATH': nativeLibDir()!,
        },
      ).timeout(const Duration(seconds: 20));

      final out = '${result.stdout}${result.stderr}'.trim();
      final ok = result.exitCode == 0 && out.contains('SQLITE ok');
      return NodeCheckResult(ok, out.isEmpty ? '（无输出，退出码 ${result.exitCode}）' : out);
    } catch (err) {
      return NodeCheckResult(false, '执行失败：$err');
    } finally {
      try {
        if (await script.exists()) await script.delete();
      } catch (_) {}
    }
  }
}
