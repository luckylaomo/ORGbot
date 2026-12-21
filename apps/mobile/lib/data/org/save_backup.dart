/// 存档备份：把机器人当前的数据库打包成 zip 存到手机上。
///
/// 什么时候用：恢复旧存档之前，先留一份现有的，导错了还能拿回来。
/// 也支持手动备份（以后玩家自己想存个档）。
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'plugin_store.dart';

/// 备份结果。
class BackupResult {
  final bool ok;
  final String message;
  /// 备份文件的完整路径（失败时为 null）。
  final String? path;

  const BackupResult(this.ok, this.message, [this.path]);
}

class SaveBackup {
  /// 备份机器人当前的数据库。
  ///
  /// 优先写到手机下载目录，方便用户用文件管理器找到；
  /// 没有权限时退回应用外部目录，并在提示里说明实际路径。
  static Future<BackupResult> backup({
    required String botId,
    required String botName,
    required String dbName,
  }) async {
    final docs = await getApplicationSupportDirectory();
    // 运行根目录是 runtime/，数据库在它下面的 data/ 里
    final dir = Directory('${docs.path}/bots/$botId/runtime');
    if (!await dir.exists()) {
      return const BackupResult(false, '机器人目录还没准备好，没法备份');
    }

    final db = File('${dir.path}/data/$dbName');
    if (!await db.exists()) {
      return const BackupResult(false, '当前没有数据库文件，不需要备份');
    }

    // 主库 + WAL + SHM 一起打进去，单独一个 .db 可能缺最近提交的数据。
    final files = <({String path, Uint8List bytes})>[];
    for (final name in <String>[dbName, '$dbName-wal', '$dbName-shm']) {
      final f = File('${dir.path}/data/$name');
      if (await f.exists()) {
        files.add((path: name, bytes: await f.readAsBytes()));
      }
    }
    if (files.isEmpty) {
      return const BackupResult(false, '读不到数据库内容');
    }

    final stamp = _stamp();
    final zipName = '$botName-$stamp.zip';
    final bytes = writeZip(files);

    // 先试公开下载目录，失败退回应用外部目录
    for (final target in await _candidates(zipName)) {
      try {
        await target.parent.create(recursive: true);
        await target.writeAsBytes(bytes, flush: true);
        final kb = (bytes.length / 1024).toStringAsFixed(0);
        return BackupResult(true, '已备份到\n${target.path}（$kb KB）', target.path);
      } catch (_) {
        // 换个位置再试
      }
    }
    return const BackupResult(false, '备份失败：没有可写的目录');
  }

  /// 导出机器人当前数据库到手机可见目录。
  ///
  /// 和备份的区别：备份是覆盖前留底，导出是主动拿走一份给用户。
  /// 内容一致（主库 + WAL + SHM），只是落点和提示语不同。
  static Future<BackupResult> exportDb({
    required String botId,
    required String botName,
    required String dbName,
  }) async {
    final docs = await getApplicationSupportDirectory();
    // 运行根目录是 runtime/，数据库在它下面的 data/ 里
    final runRoot = Directory('${docs.path}/bots/$botId/runtime');
    final db = File('${runRoot.path}/data/$dbName');
    if (!await db.exists()) {
      return const BackupResult(false, '当前没有数据库文件可导出');
    }

    // 主库与 WAL/SHM 一起打，单独一个 .db 可能缺最近提交的数据
    final files = <({String path, Uint8List bytes})>[];
    for (final name in <String>[dbName, '$dbName-wal', '$dbName-shm']) {
      final f = File('${runRoot.path}/data/$name');
      if (await f.exists()) {
        files.add((path: name, bytes: await f.readAsBytes()));
      }
    }
    if (files.isEmpty) {
      return const BackupResult(false, '读不到数据库内容');
    }

    final bytes = writeZip(files);
    final zipName = '$botName-导出-${_stamp()}.zip';

    // 导出优先放公开下载目录，用户用文件管理器就能找到
    final targets = <File>[
      File('/storage/emulated/0/Download/DSH-Go/导出/$zipName'),
    ];
    try {
      final ext = await getExternalStorageDirectory();
      if (ext != null) targets.add(File('${ext.path}/export/$zipName'));
    } catch (_) {
      // 没有外部目录就跳过
    }
    try {
      final d = await getApplicationDocumentsDirectory();
      targets.add(File('${d.path}/org_bot/export/$zipName'));
    } catch (_) {
      // 同上
    }

    for (final t in targets) {
      try {
        await t.parent.create(recursive: true);
        await t.writeAsBytes(bytes, flush: true);
        final kb = (bytes.length / 1024).toStringAsFixed(0);
        return BackupResult(true, '已导出到\n${t.path}（$kb KB）', t.path);
      } catch (_) {
        // 换个位置再试
      }
    }
    return const BackupResult(false, '导出失败：没有可写的目录');
  }

  static Future<List<File>> _candidates(String name) async {
    final list = <File>[];
    // 统一放在应用根目录的 backup/ 下：所有备份、导入导出都在一处，
    // 不用去系统下载目录里翻。
    try {
      final docs = await getApplicationDocumentsDirectory();
      list.add(File('${docs.path}/org_bot/backup/$name'));
    } catch (_) {
      // 拿不到文档目录就试外部目录
    }
    try {
      final ext = await getExternalStorageDirectory();
      if (ext != null) list.add(File('${ext.path}/backup/$name'));
    } catch (_) {
      // 没有外部目录就跳过
    }
    return list;
  }

  static String _stamp() {
    final n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${n.year}${two(n.month)}${two(n.day)}-${two(n.hour)}${two(n.minute)}${two(n.second)}';
  }
}
