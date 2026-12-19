/// 插件仓库：安装 / 卸载 / 持久化 / 导出。
///
/// 安装流程：zip 字节 → 解包 → 解析清单与面板 → 落盘到私有目录。
/// 导出流程：读回落盘的数据 → 重新打 zip（Node 侧 tools/lib/zip.mjs 可读）。
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'plugin.dart';
import 'zip_reader.dart';

/// 已安装插件（含落盘路径）。
class InstalledPlugin {
  final PluginManifest manifest;
  final PluginPanels panels;
  final Directory dir;

  const InstalledPlugin({
    required this.manifest,
    required this.panels,
    required this.dir,
  });

  String get id => manifest.id;

  /// 读取某个分区的数据（每次从磁盘读，保证是最新的）。
  Future<Object?> readSection(String source) async {
    final file = File('${dir.path}/data/$source');
    if (!await file.exists()) return null;
    try {
      return jsonDecode(await file.readAsString());
    } catch (_) {
      return null;
    }
  }

  Future<void> writeSection(String source, Object data) async {
    final file = File('${dir.path}/data/$source');
    await file.parent.create(recursive: true);
    await file.writeAsString(const JsonEncoder.withIndent('  ').convert(data));
  }
}

class PluginStore extends ChangeNotifier {
  PluginStore._();
  static final PluginStore instance = PluginStore._();

  final Map<String, InstalledPlugin> _plugins = <String, InstalledPlugin>{};
  Directory? _root;
  bool _ready = false;

  bool get ready => _ready;
  List<InstalledPlugin> get plugins => _plugins.values.toList()
    ..sort((a, b) => a.manifest.name.compareTo(b.manifest.name));

  InstalledPlugin? byId(String id) => _plugins[id];
  bool isInstalled(String id) => _plugins.containsKey(id);

  Future<void> init() async {
    if (_ready) return;
    final docs = await getApplicationDocumentsDirectory();
    _root = Directory('${docs.path}/org_bot/plugins');
    await _root!.create(recursive: true);
    if (await _root!.exists()) {
      await for (final entity in _root!.list()) {
        if (entity is! Directory) continue;
        final manifestFile = File('${entity.path}/org.plugin.json');
        if (!await manifestFile.exists()) continue;
        try {
          final manifest = PluginManifest.fromJson(
            jsonDecode(await manifestFile.readAsString()) as Map<String, dynamic>,
          );
          final panelsFile = File('${entity.path}/${manifest.panelsPath}');
          var panels = const PluginPanels();
          if (await panelsFile.exists()) {
            final pj = jsonDecode(await panelsFile.readAsString());
            if (pj is Map) panels = PluginPanels.fromJson(pj.cast<String, dynamic>());
          }
          _plugins[manifest.id] = InstalledPlugin(
            manifest: manifest,
            panels: panels,
            dir: entity,
          );
        } catch (_) {
          // 单个插件损坏不影响其他插件。
        }
      }
    }
    _ready = true;
    notifyListeners();
  }

  /// 从 zip 字节安装。返回安装后的插件。
  Future<InstalledPlugin> installFromZip(Uint8List bytes) async {
    final zip = readZip(bytes);
    final loaded = LoadedPlugin.fromZip(zip);
    final manifest = loaded.manifest;

    if (_root == null) throw StateError('插件仓库未初始化');
    final target = Directory('${_root!.path}/${manifest.id}');

    // 覆盖安装：先清空旧目录，避免残留已删除的分区数据。
    if (await target.exists()) await target.delete(recursive: true);
    await target.create(recursive: true);

    for (final entry in zip.entries) {
      // 防目录穿越：只接受相对路径，且不允许 ..
      if (entry.path.startsWith('/') || entry.path.contains('..')) continue;
      final file = File('${target.path}/${entry.path}');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(entry.bytes, flush: true);
    }

    final installed = InstalledPlugin(
      manifest: manifest,
      panels: loaded.panels,
      dir: target,
    );
    _plugins[manifest.id] = installed;
    notifyListeners();
    return installed;
  }

  /// 从磁盘重新读取清单（编辑面板后刷新）。
  Future<void> reload(String id) async {
    final plugin = _plugins[id];
    if (plugin == null) return;
    final panelsFile = File('${plugin.dir.path}/${plugin.manifest.panelsPath}');
    if (!await panelsFile.exists()) return;
    try {
      final pj = jsonDecode(await panelsFile.readAsString());
      if (pj is Map) {
        _plugins[id] = InstalledPlugin(
          manifest: plugin.manifest,
          panels: PluginPanels.fromJson(pj.cast<String, dynamic>()),
          dir: plugin.dir,
        );
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> uninstall(String id) async {
    final plugin = _plugins.remove(id);
    if (plugin == null) return;
    try {
      if (await plugin.dir.exists()) await plugin.dir.delete(recursive: true);
    } catch (_) {}
    notifyListeners();
  }

  /// 导出插件为 zip 字节（结构与 Node 侧构建器一致）。
  Future<Uint8List> exportZip(String id) async {
    final plugin = _plugins[id];
    if (plugin == null) throw StateError('插件不存在');
    final files = <({String path, Uint8List bytes})>[];
    await for (final entity in plugin.dir.list(recursive: true)) {
      if (entity is! File) continue;
      final rel = entity.path.substring(plugin.dir.path.length + 1);
      files.add((path: rel.replaceAll('\\', '/'), bytes: await entity.readAsBytes()));
    }
    return writeZip(files);
  }

  /// 统计插件的数据量，用于详情页展示。
  Future<Map<String, int>> stats(String id) async {
    final plugin = _plugins[id];
    if (plugin == null) return <String, int>{};
    final out = <String, int>{};
    for (final section in plugin.panels.sections) {
      final data = await plugin.readSection(section.source);
      if (data is List) out[section.label] = data.length;
    }
    return out;
  }
}

// ---------------------------------------------------------------------------
// ZIP 写入（纯 Dart，与 Node 侧结构一致）
// ---------------------------------------------------------------------------

final List<int> _crcTable = _buildCrcTable();

List<int> _buildCrcTable() {
  final table = List<int>.filled(256, 0);
  for (var i = 0; i < 256; i++) {
    var c = i;
    for (var k = 0; k < 8; k++) {
      c = (c & 1) != 0 ? 0xedb88320 ^ (c >> 1) : c >> 1;
    }
    table[i] = c;
  }
  return table;
}

int _crc32(Uint8List data) {
  var c = -1;
  for (var i = 0; i < data.length; i++) {
    c = (c >> 8) ^ _crcTable[(c ^ data[i]) & 0xff];
  }
  return (c ^ -1) & 0xffffffff;
}

/// 生成 zip 字节。用 store（不压缩）以保证纯 Dart 下最简单可靠，
/// 插件包通常只有几百 KB，体积影响可接受。
Uint8List writeZip(List<({String path, Uint8List bytes})> files) {
  final now = DateTime.now();
  final dosTime = ((now.hour & 0x1f) << 11) |
      ((now.minute & 0x3f) << 5) |
      ((now.second ~/ 2) & 0x1f);
  final dosDay = (((now.year - 1980) & 0x7f) << 9) |
      (((now.month) & 0x0f) << 5) |
      (now.day & 0x1f);

  final builder = BytesBuilder();
  final centrals = BytesBuilder();
  var offset = 0;

  for (final file in files) {
    final name = Uint8List.fromList(utf8.encode(file.path));
    final crc = _crc32(file.bytes);

    final local = ByteData(30)
      ..setUint32(0, 0x04034b50, Endian.little)
      ..setUint16(4, 20, Endian.little)
      ..setUint16(6, 0x0800, Endian.little)
      ..setUint16(8, 0, Endian.little) // store
      ..setUint16(10, dosTime, Endian.little)
      ..setUint16(12, dosDay, Endian.little)
      ..setUint32(14, crc, Endian.little)
      ..setUint32(18, file.bytes.length, Endian.little)
      ..setUint32(22, file.bytes.length, Endian.little)
      ..setUint16(26, name.length, Endian.little)
      ..setUint16(28, 0, Endian.little);

    builder.add(local.buffer.asUint8List());
    builder.add(name);
    builder.add(file.bytes);

    final central = ByteData(46)
      ..setUint32(0, 0x02014b50, Endian.little)
      ..setUint16(4, 20, Endian.little)
      ..setUint16(6, 20, Endian.little)
      ..setUint16(8, 0x0800, Endian.little)
      ..setUint16(10, 0, Endian.little)
      ..setUint16(12, dosTime, Endian.little)
      ..setUint16(14, dosDay, Endian.little)
      ..setUint32(16, crc, Endian.little)
      ..setUint32(20, file.bytes.length, Endian.little)
      ..setUint32(24, file.bytes.length, Endian.little)
      ..setUint16(28, name.length, Endian.little)
      ..setUint16(30, 0, Endian.little)
      ..setUint16(32, 0, Endian.little)
      ..setUint16(34, 0, Endian.little)
      ..setUint16(36, 0, Endian.little)
      ..setUint32(38, 0, Endian.little)
      ..setUint32(42, offset, Endian.little);

    centrals.add(central.buffer.asUint8List());
    centrals.add(name);
    offset += 30 + name.length + file.bytes.length;
  }

  final centralBytes = centrals.takeBytes();
  final end = ByteData(22)
    ..setUint32(0, 0x06054b50, Endian.little)
    ..setUint16(4, 0, Endian.little)
    ..setUint16(6, 0, Endian.little)
    ..setUint16(8, files.length, Endian.little)
    ..setUint16(10, files.length, Endian.little)
    ..setUint32(12, centralBytes.length, Endian.little)
    ..setUint32(16, offset, Endian.little)
    ..setUint16(20, 0, Endian.little);

  builder.add(centralBytes);
  builder.add(end.buffer.asUint8List());
  return builder.takeBytes();
}
