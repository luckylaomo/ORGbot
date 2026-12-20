/// 存档导入：把外部数据库文件导入到机器人实例的数据目录。
///
/// 为什么需要：插件包里只带内容配置（境界、物品这些），不带玩家存档。
/// 换手机、或者想接着以前的进度玩，就得把老的 .db 文件导进来。
///
/// 安全前提：**机器人必须在停止状态**。SQLite 打开着的时候替换文件，
/// 轻则数据丢失，重则文件损坏——所以导入前会检查进程状态。
library;

import 'dart:io';

import 'package:file_picker/file_picker.dart';

import 'bot.dart';
import 'node_host.dart';

/// 导入结果。
class ImportResult {
  final bool ok;
  final String message;

  const ImportResult(this.ok, this.message);
}

class SaveImporter {
  /// 找一个 .db 文件并导入到指定机器人的数据目录。
  ///
  /// 返回结果字符串由调用方展示。原有数据库会被备份成 `.db.bak-<时间>`，
  /// 导错了还能拿回来。
  static Future<ImportResult> pickAndImport(BotConfig bot) async {
    // 先卡住运行状态：数据库在被占用时替换文件会损坏。
    if (NodeHost.instance.isRunning(bot.id)) {
      return const ImportResult(
        false,
        '机器人正在运行，没法导入存档。请先在详情页点「停止」再试。',
      );
    }

    PlatformFile? picked;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        // 有些文件管理器把 .db 识别成 application/octet-stream，
        // 这里放开 any 让用户能选到，后面再校验内容。
        allowedExtensions: <String>['db', 'sqlite', 'sqlite3'],
        withData: true,
        allowMultiple: false,
      );
      if (result == null || result.files.isEmpty) {
        return const ImportResult(false, '已取消');
      }
      picked = result.files.first;
    } catch (err) {
      return ImportResult(false, '选择文件失败：$err');
    }

    var bytes = picked.bytes;
    if (bytes == null && picked.path != null) {
      try {
        bytes = await File(picked.path!).readAsBytes();
      } catch (err) {
        return ImportResult(false, '读不到文件内容：$err');
      }
    }
    if (bytes == null || bytes.isEmpty) {
      return const ImportResult(false, '文件是空的');
    }

    // SQLite 文件头是 "SQLite format 3\0"，对一下，防止选错文件。
    const magic = 'SQLite format 3';
    if (bytes.length < magic.length + 1) {
      return const ImportResult(false, '这不是数据库文件（文件太小）');
    }
    final head = String.fromCharCodes(bytes.take(magic.length));
    if (head != magic) {
      return const ImportResult(false, '这不是 SQLite 数据库文件，请选 .db 文件');
    }

    return _install(bot, bytes, picked.name);
  }

  /// 真正落盘：备份旧的，写新的，清掉可能残留的日志文件。
  static Future<ImportResult> _install(
    BotConfig bot,
    List<int> bytes,
    String fileName,
  ) async {
    try {
      final dir = await NodeHost.instance.projectDirOf(bot);
      if (dir == null) {
        return const ImportResult(
          false,
          '还没解压过机器人代码。先到详情页点一次「启动」，让它准备好目录再来导入。',
        );
      }

      // 数据目录：机器人项目的 data/ 下，文件名沿用 orange.db。
      // 从现有配置里读，或者按默认。
      final dataDir = Directory('${dir.path}/data');
      await dataDir.create(recursive: true);
      final target = File('${dataDir.path}/orange.db');

      String? backupPath;
      if (await target.exists()) {
        final stamp = DateTime.now()
            .toIso8601String()
            .replaceAll(':', '')
            .replaceAll('.', '')
            .split('T')
            .join('-');
        final backup = File('${target.path}.bak-$stamp');
        await target.rename(backup.path);
        backupPath = backup.path;
      }

      // WAL 残留文件必须清掉：只换主库、留着旧 -wal，
      // SQLite 会把旧日志回放到新库上，直接写坏。
      for (final suffix in <String>['-wal', '-shm']) {
        final f = File('${target.path}$suffix');
        if (await f.exists()) {
          try {
            await f.delete();
          } catch (_) {
            // 删不掉也继续，主库已经换好了
          }
        }
      }

      await target.writeAsBytes(bytes, flush: true);

      final mb = (bytes.length / 1024 / 1024).toStringAsFixed(2);
      return ImportResult(
        true,
        backupPath == null
            ? '已导入 $fileName（$mb MB）'
            : '已导入 $fileName（$mb MB），原存档已备份',
      );
    } catch (err) {
      return ImportResult(false, '导入失败：$err');
    }
  }
}
