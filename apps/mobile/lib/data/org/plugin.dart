/// ORG 插件模型。
///
/// 一个插件 = 一个 zip，里面是：
///   org.plugin.json   清单
///   ui/panels.json    界面定义（声明式，APP 据此生成编辑器）
///   data/*.json       内容数据
///   runtime/          可选的服务端逻辑
///
/// 关键设计：**界面由插件自带的 panels.json 描述，APP 不含任何插件的硬编码**。
/// 这样新插件上架不需要发版，也满足"预留接口、别写死"的要求。
library;

import 'zip_reader.dart';

/// 字段类型。与 `widgets/spec_form.dart` 的渲染分支一一对应。
enum PluginFieldKind { text, longText, integer, decimal, toggle, choice, multiChoice }

PluginFieldKind _kindFrom(String? raw) => switch (raw) {
      'longText' => PluginFieldKind.longText,
      'integer' => PluginFieldKind.integer,
      'decimal' => PluginFieldKind.decimal,
      'toggle' => PluginFieldKind.toggle,
      'choice' => PluginFieldKind.choice,
      'multiChoice' => PluginFieldKind.multiChoice,
      _ => PluginFieldKind.text,
    };

/// 一个可编辑字段的声明。
class PluginField {
  final String key;
  final String label;
  final PluginFieldKind kind;
  final String section;
  final String? hint;
  final String? help;
  final int? min;
  final int? max;
  final List<String> options;
  final bool monospace;

  const PluginField({
    required this.key,
    required this.label,
    required this.kind,
    this.section = '基础',
    this.hint,
    this.help,
    this.min,
    this.max,
    this.options = const <String>[],
    this.monospace = false,
  });

  factory PluginField.fromJson(Map<String, dynamic> j) => PluginField(
        key: (j['key'] as String?) ?? '',
        label: (j['label'] as String?) ?? (j['key'] as String?) ?? '',
        kind: _kindFrom(j['kind'] as String?),
        section: (j['section'] as String?) ?? '基础',
        hint: j['hint'] as String?,
        help: j['help'] as String?,
        min: (j['min'] as num?)?.toInt(),
        max: (j['max'] as num?)?.toInt(),
        options: (j['options'] as List?)?.whereType<String>().toList() ?? const <String>[],
        monospace: (j['monospace'] as bool?) ?? false,
      );
}

/// 一个内容分区（境界、怪物、装备……）。
class PluginSection {
  final String id;
  final String label;
  final String icon;
  final String mode; // list | singleton
  final String source; // data/ 下的文件名
  final String titleField;
  final List<String> subtitleFields;
  final List<PluginField> fields;

  const PluginSection({
    required this.id,
    required this.label,
    required this.icon,
    required this.mode,
    required this.source,
    required this.titleField,
    this.subtitleFields = const <String>[],
    this.fields = const <PluginField>[],
  });

  bool get isList => mode != 'singleton';

  factory PluginSection.fromJson(Map<String, dynamic> j) => PluginSection(
        id: (j['id'] as String?) ?? '',
        label: (j['label'] as String?) ?? (j['id'] as String?) ?? '',
        icon: (j['icon'] as String?) ?? 'widgets_outlined',
        mode: (j['mode'] as String?) ?? 'list',
        source: (j['source'] as String?) ?? '',
        titleField: (j['titleField'] as String?) ?? 'name',
        subtitleFields:
            (j['subtitleFields'] as List?)?.whereType<String>().toList() ?? const <String>[],
        fields: (j['fields'] as List?)
                ?.whereType<Map>()
                .map((e) => PluginField.fromJson(e.cast<String, dynamic>()))
                .toList() ??
            const <PluginField>[],
      );
}

/// 插件里声明的一张卡片。
class PluginCardRef {
  final String id;
  final String name;
  final String file;

  const PluginCardRef({required this.id, required this.name, required this.file});

  factory PluginCardRef.fromJson(Map<String, dynamic> j) => PluginCardRef(
        id: (j['id'] as String?) ?? '',
        name: (j['name'] as String?) ?? (j['id'] as String?) ?? '',
        file: (j['file'] as String?) ?? '',
      );
}

/// 插件声明的一个可触发事件。
///
/// 卡片按钮如果只能手打事件名，玩家一定会拼错，然后"点了没反应"。
/// 插件在这里列出支持的事件，编辑器就能做成下拉选择。
class PluginEvent {
  final String name;
  final String label;

  /// 该事件支持的参数名（编辑器据此生成 key 输入框）。
  final List<String> params;

  const PluginEvent({required this.name, this.label = '', this.params = const <String>[]});

  factory PluginEvent.fromJson(Map<String, dynamic> j) => PluginEvent(
        name: (j['name'] as String?) ?? '',
        label: (j['label'] as String?) ?? (j['name'] as String?) ?? '',
        params: (j['params'] as List?)?.whereType<String>().toList() ?? const <String>[],
      );

  String get displayLabel => label.isEmpty ? name : '$label（$name）';
}

/// 面板定义。
class PluginPanels {
  final int version;
  final List<PluginSection> sections;
  /// 卡片声明。没声明就是空列表，老插件不受影响。
  final List<PluginCardRef> cards;

  /// 可触发事件声明。没声明就是空列表，卡片按钮退回手输。
  final List<PluginEvent> events;

  const PluginPanels({
    this.version = 1,
    this.sections = const <PluginSection>[],
    this.cards = const <PluginCardRef>[],
    this.events = const <PluginEvent>[],
  });

  factory PluginPanels.fromJson(Map<String, dynamic> j) => PluginPanels(
        version: (j['version'] as num?)?.toInt() ?? 1,
        sections: (j['sections'] as List?)
                ?.whereType<Map>()
                .map((e) => PluginSection.fromJson(e.cast<String, dynamic>()))
                .toList() ??
            const <PluginSection>[],
        cards: (j['cards'] as List?)
                ?.whereType<Map>()
                .map((e) => PluginCardRef.fromJson(e.cast<String, dynamic>()))
                .where((e) => e.id.isNotEmpty && e.file.isNotEmpty)
                .toList() ??
            const <PluginCardRef>[],
        events: (j['events'] as List?)
                ?.whereType<Map>()
                .map((e) => PluginEvent.fromJson(e.cast<String, dynamic>()))
                .where((e) => e.name.isNotEmpty)
                .toList() ??
            const <PluginEvent>[],
      );

  PluginSection? byId(String id) {
    for (final s in sections) {
      if (s.id == id) return s;
    }
    return null;
  }
}

/// 插件清单。
/// 插件自带的后台声明。
///
/// 有这个声明的插件，装完之后插件页会出现「打开后台」入口；
/// 没有声明的插件，那个入口根本不显示——避免出现点了没反应的按钮。
///
/// 后台由插件自己的运行时提供（机器人跑起来后监听某个端口），
/// APP 只负责拼地址、调起浏览器。
class PluginAdmin {
  /// 端口。空表示由插件运行时自己决定（APP 不显示入口）。
  final int port;

  /// 路径，默认跟站根。
  final String path;

  /// 入口显示名。
  final String label;

  /// 一句话说明。
  final String desc;

  /// 可管理的数据集合名。后台据此列出有哪些表可管，
  /// 不预设是"玩家"还是"订单"——插件声明什么就管什么。
  final List<String> collections;

  /// 插件提供的自定义动作名（如发放、重置、结算），后台会生成对应按钮。
  final List<String> actions;

  const PluginAdmin({
    this.port = 0,
    this.path = '/',
    this.label = '管理后台',
    this.desc = '',
    this.collections = const <String>[],
    this.actions = const <String>[],
  });

  bool get usable => port > 0;

  factory PluginAdmin.fromJson(Map<String, dynamic> j) => PluginAdmin(
        port: (j['port'] as num?)?.toInt() ?? 0,
        path: (j['path'] as String?) ?? '/',
        label: (j['label'] as String?) ?? '管理后台',
        desc: (j['desc'] as String?) ?? '',
        collections:
            (j['collections'] as List?)?.whereType<String>().toList() ?? const <String>[],
        actions: (j['actions'] as List?)?.whereType<String>().toList() ?? const <String>[],
      );
}

class PluginManifest {
  final int orgVersion;
  final String id;
  final String name;
  final String version;
  final String author;
  final String description;
  final List<String> tags;
  final String license;
  final String? icon;
  final String panelsPath;
  final String dataDir;
  final String? runtimeEntry;
  final String? runtimeNode;

  /// 插件用的数据库文件名（放在机器人 data/ 下）。
  /// 声明了就用它；没声明且插件带 .db 就用那个文件名；都没有就用 data.db。
  final String? runtimeDb;
  final List<String> permissions;
  final List<String> platforms;

  /// 插件自带的后台；null 表示这个插件没有后台。
  final PluginAdmin? admin;

  const PluginManifest({
    this.orgVersion = 1,
    required this.id,
    required this.name,
    required this.version,
    this.author = '',
    this.description = '',
    this.tags = const <String>[],
    this.license = 'MIT',
    this.icon,
    this.panelsPath = 'ui/panels.json',
    this.dataDir = 'data',
    this.runtimeEntry,
    this.runtimeNode,
    this.runtimeDb,
    this.permissions = const <String>[],
    this.platforms = const <String>[],
    this.admin,
  });

  factory PluginManifest.fromJson(Map<String, dynamic> j) {
    final runtime = j['runtime'];
    final rt = runtime is Map ? runtime.cast<String, dynamic>() : const <String, dynamic>{};
    return PluginManifest(
      orgVersion: (j['orgVersion'] as num?)?.toInt() ?? 1,
      id: (j['id'] as String?) ?? '',
      name: (j['name'] as String?) ?? '',
      version: (j['version'] as String?) ?? '0.0.0',
      author: (j['author'] as String?) ?? '',
      description: (j['description'] as String?) ?? '',
      tags: (j['tags'] as List?)?.whereType<String>().toList() ?? const <String>[],
      license: (j['license'] as String?) ?? 'MIT',
      icon: j['icon'] as String?,
      panelsPath: (j['panels'] as String?) ?? 'ui/panels.json',
      dataDir: (j['dataDir'] as String?) ?? 'data',
      runtimeEntry: rt['entry'] as String?,
      runtimeNode: rt['node'] as String?,
      runtimeDb: rt['db'] as String?,
      permissions:
          (j['permissions'] as List?)?.whereType<String>().toList() ?? const <String>[],
      platforms: (j['platforms'] as List?)?.whereType<String>().toList() ??
          (j['platform'] as List?)?.whereType<String>().toList() ??
          const <String>[],
      admin: j['admin'] is Map
          ? PluginAdmin.fromJson((j['admin'] as Map).cast<String, dynamic>())
          : null,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'orgVersion': orgVersion,
        'id': id,
        'name': name,
        'version': version,
        if (author.isNotEmpty) 'author': author,
        if (description.isNotEmpty) 'description': description,
        if (tags.isNotEmpty) 'tags': tags,
        'license': license,
        if (icon != null) 'icon': icon,
        'panels': panelsPath,
        'dataDir': dataDir,
        if (runtimeEntry != null)
          'runtime': {
            'entry': runtimeEntry,
            if (runtimeNode != null) 'node': runtimeNode,
            if (runtimeDb != null) 'db': runtimeDb,
          },
        if (permissions.isNotEmpty) 'permissions': permissions,
        if (platforms.isNotEmpty) 'platforms': platforms,
        if (admin != null && admin!.usable)
          'admin': {
            'port': admin!.port,
            'path': admin!.path,
            'label': admin!.label,
            if (admin!.desc.isNotEmpty) 'desc': admin!.desc,
            if (admin!.collections.isNotEmpty) 'collections': admin!.collections,
            if (admin!.actions.isNotEmpty) 'actions': admin!.actions,
          },
      };

  /// 权限的中文说明，用于安装时展示。
  static const Map<String, String> permissionLabels = <String, String>{
    'config:read': '读取配置',
    'config:write': '修改配置',
    'message:send': '发送消息',
    'message:receive': '接收消息',
    'storage:read': '读取本地数据',
    'storage:write': '写入本地数据',
    'network': '访问网络',
    'root': '请求 root 权限',
  };

  String permissionLabel(String key) => permissionLabels[key] ?? key;
}

/// 已解析的插件（清单 + 面板 + 数据）。
class LoadedPlugin {
  final PluginManifest manifest;
  final PluginPanels panels;
  final Map<String, dynamic> data; // 文件名 -> 解析后的内容

  const LoadedPlugin({
    required this.manifest,
    required this.panels,
    required this.data,
  });

  /// 某个分区的数据。
  Object? sectionData(PluginSection section) => data[section.source];

  /// 从 zip 解析出插件。清单或面板缺失时抛 [PluginFormatException]。
  static LoadedPlugin fromZip(ZipArchive zip) {
    final manifestEntry = zip['org.plugin.json'];
    if (manifestEntry == null) {
      throw const PluginFormatException('缺少 org.plugin.json，不是 ORG 插件包');
    }
    final manifestJson = manifestEntry.json;
    if (manifestJson is! Map) {
      throw const PluginFormatException('org.plugin.json 不是合法 JSON');
    }
    final manifest = PluginManifest.fromJson(manifestJson.cast<String, dynamic>());
    if (manifest.id.isEmpty) throw const PluginFormatException('清单缺少 id');
    if (manifest.name.isEmpty) throw const PluginFormatException('清单缺少 name');

    final panelsEntry = zip[manifest.panelsPath];
    var panels = const PluginPanels();
    if (panelsEntry != null) {
      final pj = panelsEntry.json;
      if (pj is Map) panels = PluginPanels.fromJson(pj.cast<String, dynamic>());
    }

    final data = <String, dynamic>{};
    for (final section in panels.sections) {
      final entry = zip['${manifest.dataDir}/${section.source}'];
      if (entry == null) continue;
      final parsed = entry.json;
      if (parsed != null) data[section.source] = parsed;
    }

    return LoadedPlugin(manifest: manifest, panels: panels, data: data);
  }
}

class PluginFormatException implements Exception {
  final String message;
  const PluginFormatException(this.message);
  @override
  String toString() => message;
}

/// 把插件重新打回 zip 用的编码器（导出时用）。
/// 与 Node 侧的 tools/lib/zip.mjs 结构一致，互相可读。
String describePlugin(LoadedPlugin plugin) =>
    '${plugin.manifest.name} v${plugin.manifest.version} · '
    '${plugin.panels.sections.length} 个分区 · '
    '${plugin.data.length} 份数据';
