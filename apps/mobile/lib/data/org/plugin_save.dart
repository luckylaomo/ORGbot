/// 插件自带的玩家存档：查看与恢复。
///
/// 有些插件会随包带一份数据库（比如内置几个示例玩家，或者服主自己导出的存档）。
/// 这里做的事：
///  - 认出插件目录里的 .db 文件，告诉用户有哪些、多大；
///  - 一键恢复到机器人实例的数据目录（先备份旧的，避免一键清空）。
///
/// 为什么不在 APP 里硬编码某个插件的存档名：不同插件可能叫 orange.db、
/// changsheng.db 甚至带日期的备份，靠扫描 .db 后缀来认，不写死。
library;

import 'dart:io';

import 'plugin_store.dart';

/// 插件里带的一份存档。
class BundledSave {
  final String fileName;
  final int bytes;
  final File file;

  const BundledSave({
    required this.fileName,
    required this.bytes,
    required this.file,
  });

  String get sizeText {
    if (bytes >= 1024 * 1024) return '${(bytes / 1024 / 1024).toStringAsFixed(2)} MB';
    return '${(bytes / 1024).toStringAsFixed(0)} KB';
  }
}

/// 扫描插件里的存档文件。
class PluginSave {
  /// 插件 data/ 下的 .db 文件（也可能放在根目录）。
  static Future<List<BundledSave>> list(InstalledPlugin plugin) async {
    final out = <BundledSave>[];
    for (final dir in <Directory>[
      Directory('${plugin.dir.path}/data'),
      plugin.dir,
    ]) {
      if (!await dir.exists()) continue;
      try {
        await for (final e in dir.list()) {
          if (e is! File) continue;
          if (!e.path.toLowerCase().endsWith('.db')) continue;
          try {
            final len = await e.length();
            out.add(BundledSave(
              fileName: e.uri.pathSegments.last,
              bytes: len,
              file: e,
            ));
          } catch (_) {
            // 单个文件读不到就跳过
          }
        }
      } catch (_) {
        // 目录不可读就跳过
      }
    }
    return out;
  }

  /// 把插件里的存档恢复到机器人数据目录。
  ///
  /// 目标文件名保持插件里的名字，机器人默认找的就是它。
  /// 原库会备份成 `.bak-时间戳`，导错了还能拿回来。
  static Future<String> restore({
    required InstalledPlugin plugin,
    required BundledSave save,
    required Directory projectDir,
    String targetName = 'orange.db',
  }) async {
    final dataDir = Directory('${projectDir.path}/data');
    await dataDir.create(recursive: true);
    // 用机器人实际会读的文件名：插件里可能叫 backup-xxx.db，
    // 照搬名字会导致机器人读不到，白恢复一场。
    final target = File('${dataDir.path}/$targetName');

    String? backup;
    if (await target.exists()) {
      final stamp = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '')
          .replaceAll('.', '')
          .split('T')
          .join('-');
      final b = File('${target.path}.bak-$stamp');
      await target.rename(b.path);
      backup = b.path;
    }

    // WAL 残留必须清掉：只换主库留着旧 -wal，SQLite 会把旧日志回放到新库上写坏。
    for (final suffix in <String>['-wal', '-shm']) {
      final f = File('${target.path}$suffix');
      if (await f.exists()) {
        try {
          await f.delete();
        } catch (_) {
          // 删不掉也继续
        }
      }
    }

    await save.file.copy(target.path);
    return backup == null
        ? '已恢复 ${save.fileName}（${save.sizeText}）'
        : '已恢复 ${save.fileName}（${save.sizeText}），原存档已备份';
  }
}
