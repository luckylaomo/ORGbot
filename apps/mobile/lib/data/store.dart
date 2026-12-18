/// 本地配置文件存储。
///
/// 目录布局（都在应用私有目录，卸载 APP 即删除）：
///   packs/<packId>.json           当前版本
///   versions/<packId>/<ts>.json   历史快照（有改动才写，最多保留 30 份）
///   settings.json                 主题、连接信息
///
/// 设计取舍：不引入数据库。配置文件本身是 JSON，用文件保存可以让用户
/// 直接通过系统文件管理器取走，符合"可导入导出、可上 GitHub"的目标。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'models.dart';
import 'validator.dart';

/// 应用设置（不含敏感凭据明文以外的东西；token 仅存本机）。
class AppSettings {
  ThemeModePref themeMode;
  int accentIndex;
  double fontScale;
  String botHost;
  String botToken;
  bool autoValidate;

  AppSettings({
    this.themeMode = ThemeModePref.system,
    this.accentIndex = 0,
    this.fontScale = 1.0,
    this.botHost = 'http://127.0.0.1:8788',
    this.botToken = '',
    this.autoValidate = true,
  });

  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
        themeMode: ThemeModePref.values.firstWhere(
          (e) => e.name == j['themeMode'],
          orElse: () => ThemeModePref.system,
        ),
        accentIndex: (j['accentIndex'] as num?)?.toInt() ?? 0,
        fontScale: (j['fontScale'] as num?)?.toDouble() ?? 1.0,
        botHost: (j['botHost'] as String?) ?? 'http://127.0.0.1:8788',
        botToken: (j['botToken'] as String?) ?? '',
        autoValidate: (j['autoValidate'] as bool?) ?? true,
      );

  Map<String, dynamic> toJson() => {
        'themeMode': themeMode.name,
        'accentIndex': accentIndex,
        'fontScale': fontScale,
        'botHost': botHost,
        'botToken': botToken,
        'autoValidate': autoValidate,
      };
}

enum ThemeModePref { system, light, dark }

class VersionEntry {
  final String path;
  final DateTime savedAt;
  final int entityCount;

  const VersionEntry({required this.path, required this.savedAt, required this.entityCount});
}

/// 全局单例。用 [ListenableBuilder] 订阅，避免引入状态管理依赖。
class PackStore extends ChangeNotifier {
  PackStore._();

  static final PackStore instance = PackStore._();

  final PackValidator _validator = PackValidator();
  final Map<String, Pack> _packs = <String, Pack>{};
  AppSettings settings = AppSettings();
  bool _ready = false;
  String? _loadError;

  bool get ready => _ready;
  String? get loadError => _loadError;
  List<Pack> get packs => _packs.values.toList()
    ..sort((a, b) => a.manifest.name.compareTo(b.manifest.name));

  Directory? _root;

  Future<void> init() async {
    if (_ready) return;
    try {
      final docs = await getApplicationDocumentsDirectory();
      _root = Directory('${docs.path}/changsheng_studio');
      await _root!.create(recursive: true);
      await Directory(_packsDir.path).create(recursive: true);
      await Directory(_versionsRoot).create(recursive: true);
      await _loadSettings();
      await _loadPacks();
      _ready = true;
    } catch (err) {
      _loadError = '初始化失败：$err';
      _ready = true;
    }
    notifyListeners();
  }

  Directory get _packsDir => Directory('${_root!.path}/packs');
  String get _versionsRoot => '${_root!.path}/versions';
  File get _settingsFile => File('${_root!.path}/settings.json');

  Future<void> _loadSettings() async {
    try {
      if (!await _settingsFile.exists()) return;
      final raw = await _settingsFile.readAsString();
      if (raw.trim().isEmpty) return;
      settings = AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      // 设置文件损坏不应该阻塞启动，用默认值继续。
    }
  }

  Future<void> saveSettings() async {
    try {
      await _settingsFile.writeAsString(jsonEncode(settings.toJson()));
    } catch (_) {}
    notifyListeners();
  }

  Future<void> _loadPacks() async {
    final dir = _packsDir;
    if (!await dir.exists()) return;
    await for (final entity in dir.list()) {
      if (entity is! File || !entity.path.endsWith('.json')) continue;
      try {
        final raw = await entity.readAsString();
        final pack = Pack.fromJson(jsonDecode(raw) as Map<String, dynamic>);
        if (pack.manifest.id.isEmpty) continue;
        _packs[pack.manifest.id] = pack;
      } catch (_) {
        // 单个包损坏不影响其他包；在列表里忽略，用户可重新导入。
      }
    }
  }

  File _packFile(String id) => File('${_packsDir.path}/$id.json');

  Pack? byId(String id) => _packs[id];

  Future<void> save(Pack pack) async {
    _packs[pack.manifest.id] = pack;
    await _packFile(pack.manifest.id).writeAsString(const JsonEncoder.withIndent('  ').convert(pack.toJson()));
    await _snapshot(pack);
    notifyListeners();
  }

  /// 保存历史快照。同一分钟内只写一次，避免编辑时刷屏。
  Future<void> _snapshot(Pack pack) async {
    final dir = Directory('${_versionsRoot}/${pack.manifest.id}');
    await dir.create(recursive: true);
    final ts = DateTime.now();
    final key = '${ts.year}${ts.month.toString().padLeft(2, '0')}${ts.day.toString().padLeft(2, '0')}'
        '${ts.hour.toString().padLeft(2, '0')}${ts.minute.toString().padLeft(2, '0')}';
    final file = File('${dir.path}/$key.json');
    if (await file.exists()) return;
    await file.writeAsString(jsonEncode(pack.toJson()));
    await _trimVersions(dir);
  }

  Future<void> _trimVersions(Directory dir) async {
    final files = await dir.list().where((e) => e is File).cast<File>().toList();
    files.sort((a, b) => a.path.compareTo(b.path));
    const keep = 30;
    if (files.length <= keep) return;
    for (final f in files.take(files.length - keep)) {
      try {
        await f.delete();
      } catch (_) {}
    }
  }

  Future<List<VersionEntry>> versions(String packId) async {
    final dir = Directory('$_versionsRoot/$packId');
    if (!await dir.exists()) return <VersionEntry>[];
    final out = <VersionEntry>[];
    await for (final e in dir.list()) {
      if (e is! File) continue;
      try {
        final pack = Pack.fromJson(jsonDecode(await e.readAsString()) as Map<String, dynamic>);
        out.add(VersionEntry(
          path: e.path,
          savedAt: await e.lastModified(),
          entityCount: pack.totalEntities,
        ));
      } catch (_) {}
    }
    out.sort((a, b) => b.savedAt.compareTo(a.savedAt));
    return out;
  }

  Future<Pack?> readVersion(String path) async {
    try {
      final raw = await File(path).readAsString();
      return Pack.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> delete(String id) async {
    _packs.remove(id);
    try {
      final f = _packFile(id);
      if (await f.exists()) await f.delete();
    } catch (_) {}
    notifyListeners();
  }

  Future<Pack> duplicate(String id) async {
    final src = _packs[id];
    if (src == null) throw StateError('配置包不存在');
    final copy = src.copy();
    final stamp = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    copy.manifest.id = '${src.manifest.id}.copy$stamp';
    copy.manifest.name = '${src.manifest.name} 副本';
    copy.manifest.version = '0.1.0';
    await save(copy);
    return copy;
  }

  /// 导出为格式化 JSON 字符串（可直接提交到 Git）。
  String exportString(Pack pack) => const JsonEncoder.withIndent('  ').convert(pack.toJson());

  /// 从 JSON 文本导入。返回新包；与已有 id 冲突时由调用方决定覆盖或另存。
  Pack parseImport(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) throw const FormatException('顶层必须是 JSON 对象');
    final pack = Pack.fromJson(decoded.cast<String, dynamic>());
    if (pack.manifest.id.isEmpty) throw const FormatException('缺少 manifest.id');
    return pack;
  }

  /// 与已有包比较，给出导入预览用的摘要。
  ImportPreview previewImport(Pack incoming) {
    final existing = _packs[incoming.manifest.id];
    if (existing == null) {
      return ImportPreview(pack: incoming, isNew: true, changedEntities: incoming.totalEntities);
    }
    final a = jsonEncode(existing.toJson());
    final b = jsonEncode(incoming.toJson());
    return ImportPreview(pack: incoming, isNew: false, changedEntities: a == b ? 0 : incoming.totalEntities);
  }

  List<Issue> validate(Pack pack) => _validator.validate(pack);

  /// 生成一个空包骨架，作为"新建"的起点。
  Pack blankPack({String name = '未命名配置包'}) {
    final stamp = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    return Pack(
      manifest: PackManifest(
        id: 'local.pack.$stamp',
        name: name,
        version: '0.1.0',
        author: 'local',
        description: '',
      ),
    );
  }
}

class ImportPreview {
  final Pack pack;
  final bool isNew;
  final int changedEntities;

  const ImportPreview({
    required this.pack,
    required this.isNew,
    required this.changedEntities,
  });
}
