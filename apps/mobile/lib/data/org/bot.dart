/// 机器人实例模型与凭证存储。
///
/// 两种模式（用户要求都要支持）：
///   · **普通模式**：凭证存应用私有目录，权限 600，不请求任何特权。
///   · **root 模式**：可选。开启后额外提供系统保活 / 忽略电池优化 / 自启动
///     的快捷设置入口。root 只用于这些系统设置，不用于跑机器人进程。
///
/// 凭证本身始终落在私有目录；root 模式不改变存储位置，只解锁系统级开关。
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// 机器人运行状态。
enum BotRuntimeState { unknown, offline, starting, online, error }

/// 一个机器人实例的配置。
class BotConfig {
  final String id;
  String name;
  String platform; // qq
  String appId;
  String appSecret;

  /// 运行宿主地址，例如 http://127.0.0.1:8788
  String host;
  String token;

  /// 运行方式：local（本机 proot/容器）或 remote（远程服务器）
  String runtimeMode;

  /// 已安装插件的 id 列表。
  List<String> plugins;

  /// 玩法本体：auto（按插件自动判断）/ changsheng / juzi。
  /// 自动判断偶尔会认错（比如插件装了但没关联到这台机器人），
  /// 所以给用户一个显式选项，出问题时可以直接指定。
  String engine;

  /// 服务端口（本机模式每台机器人各占一个，避免互相冲突）。
  int port;

  /// 是否启用 root 增强（仅系统保活相关，与凭证存储无关）
  bool rootEnhanced;

  bool enabled;

  DateTime createdAt;

  BotConfig({
    required this.id,
    required this.name,
    this.platform = 'qq',
    this.appId = '',
    this.appSecret = '',
    this.host = 'http://127.0.0.1:8788',
    this.token = '',
    this.runtimeMode = 'local',
    List<String>? plugins,
    this.engine = 'auto',
    this.port = 8788,
    this.rootEnhanced = false,
    this.enabled = true,
    DateTime? createdAt,
  })  : plugins = plugins ?? <String>[],
        createdAt = createdAt ?? DateTime.now();

  factory BotConfig.fromJson(Map<String, dynamic> j) => BotConfig(
        id: (j['id'] as String?) ?? '',
        name: (j['name'] as String?) ?? '',
        platform: (j['platform'] as String?) ?? 'qq',
        appId: (j['appId'] as String?) ?? '',
        appSecret: (j['appSecret'] as String?) ?? '',
        host: (j['host'] as String?) ?? 'http://127.0.0.1:8788',
        token: (j['token'] as String?) ?? '',
        runtimeMode: (j['runtimeMode'] as String?) ?? 'local',
        plugins: (j['plugins'] as List?)?.whereType<String>().toList(),
        engine: (j['engine'] as String?) ?? 'auto',
        port: (j['port'] as num?)?.toInt() ?? 8788,
        rootEnhanced: (j['rootEnhanced'] as bool?) ?? false,
        enabled: (j['enabled'] as bool?) ?? true,
        createdAt: DateTime.tryParse((j['createdAt'] as String?) ?? '') ?? DateTime.now(),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'platform': platform,
        'appId': appId,
        'appSecret': appSecret,
        'host': host,
        'token': token,
        'runtimeMode': runtimeMode,
        'plugins': plugins,
        'engine': engine,
        'port': port,
        'rootEnhanced': rootEnhanced,
        'enabled': enabled,
        'createdAt': createdAt.toIso8601String(),
      };

  BotConfig copy() => BotConfig(
        id: id,
        name: name,
        platform: platform,
        appId: appId,
        appSecret: appSecret,
        engine: engine,
        port: port,
        host: host,
        token: token,
        runtimeMode: runtimeMode,
        plugins: List<String>.from(plugins),
        rootEnhanced: rootEnhanced,
        enabled: enabled,
        createdAt: createdAt,
      );

  String get hostBase => host.replaceAll(RegExp(r'/+$'), '');

  /// 展示用：凭证是否填全。
  bool get hasCredentials => appId.isNotEmpty && appSecret.isNotEmpty;

  /// 展示用：地址是否配置。
  bool get hasHost => host.trim().isNotEmpty;
}

/// 机器人运行时状态（来自 /org/status）。
class BotStatus {
  final BotRuntimeState state;
  final String? detail;
  final int? pid;
  final int? uptimeSec;
  final DateTime checkedAt;

  const BotStatus({
    this.state = BotRuntimeState.unknown,
    this.detail,
    this.pid,
    this.uptimeSec,
    required this.checkedAt,
  });

  static BotStatus unknown() => BotStatus(checkedAt: DateTime.now());

  factory BotStatus.fromJson(Map<String, dynamic> j) {
    final raw = (j['state'] as String?) ?? 'unknown';
    return BotStatus(
      state: switch (raw) {
        'online' || 'running' => BotRuntimeState.online,
        'starting' => BotRuntimeState.starting,
        'offline' || 'stopped' => BotRuntimeState.offline,
        'error' => BotRuntimeState.error,
        _ => BotRuntimeState.unknown,
      },
      detail: j['detail'] as String?,
      pid: (j['pid'] as num?)?.toInt(),
      uptimeSec: (j['uptimeSec'] as num?)?.toInt(),
      checkedAt: DateTime.now(),
    );
  }

  String get label => switch (state) {
        BotRuntimeState.online => '运行中',
        BotRuntimeState.starting => '启动中',
        BotRuntimeState.offline => '已停止',
        BotRuntimeState.error => '异常',
        BotRuntimeState.unknown => '未检测',
      };

  String get uptimeLabel {
    final s = uptimeSec;
    if (s == null || s <= 0) return '—';
    if (s < 60) return '${s}s';
    if (s < 3600) return '${s ~/ 60}m';
    return '${s ~/ 3600}h${(s % 3600) ~/ 60}m';
  }
}

/// 机器人仓库：本地读写 + 状态缓存。
class BotStore extends ChangeNotifier {
  BotStore._();
  static final BotStore instance = BotStore._();

  final Map<String, BotConfig> _bots = <String, BotConfig>{};
  final Map<String, BotStatus> _status = <String, BotStatus>{};
  Directory? _root;
  bool _ready = false;

  bool get ready => _ready;
  /// 找一个没被占用的端口。本机模式下每台机器人各用各的，避免互相冲突。
  int nextFreePort() {
    final used = _bots.values.map((b) => b.port).toSet();
    var p = 8788;
    while (used.contains(p)) {
      p += 1;
      if (p > 8850) break;
    }
    return p;
  }

  /// 异步检查端口占用情况。
  ///
  /// 返回 null 表示可用；否则返回一句人类可读的原因，
  /// 如果是本 APP 里某台机器人占的，会带上它的名字。
  Future<String?> checkPort(int port, {String? excludeBotId}) async {
    for (final b in _bots.values) {
      if (b.id == excludeBotId) continue;
      if (b.port == port) {
        final running = b.enabled;
        return '端口 $port 已被机器人「${b.name}」占用'
            '${running ? '（正在运行）' : ''}，请换一个端口';
      }
    }
    try {
      final socket = await Socket.connect('127.0.0.1', port,
          timeout: const Duration(milliseconds: 500));
      socket.destroy();
      return '端口 $port 已被其他程序占用，请换一个端口';
    } on SocketException {
      return null;
    } catch (_) {
      return null;
    }
  }

  List<BotConfig> get bots => _bots.values.toList()
    ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  BotConfig? byId(String id) => _bots[id];
  BotStatus statusOf(String id) => _status[id] ?? BotStatus.unknown();

  void setStatus(String id, BotStatus status) {
    _status[id] = status;
    notifyListeners();
  }

  Future<void> init() async {
    if (_ready) return;
    final docs = await getApplicationDocumentsDirectory();
    _root = Directory('${docs.path}/org_bot');
    await _root!.create(recursive: true);
    final file = File('${_root!.path}/bots.json');
    if (await file.exists()) {
      try {
        final list = jsonDecode(await file.readAsString());
        if (list is List) {
          for (final item in list) {
            if (item is Map) {
              final bot = BotConfig.fromJson(item.cast<String, dynamic>());
              if (bot.id.isNotEmpty) _bots[bot.id] = bot;
            }
          }
        }
      } catch (_) {
        // 配置损坏时从空列表开始，不阻塞启动。
      }
    }
    _ready = true;
    notifyListeners();
  }

  Future<void> _persist() async {
    if (_root == null) return;
    final file = File('${_root!.path}/bots.json');
    final data = _bots.values.map((b) => b.toJson()).toList();
    await file.writeAsString(const JsonEncoder.withIndent('  ').convert(data));
  }

  Future<BotConfig> create({
    required String name,
    required String appId,
    required String appSecret,
    String? engine,
    int? port,
    String host = 'http://127.0.0.1:8788',
    String token = '',
    String runtimeMode = 'local',
    bool rootEnhanced = false,
    List<String> plugins = const <String>[],
  }) async {
    final id = 'bot_${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}';
    final bot = BotConfig(
      id: id,
      name: name,
      appId: appId,
      appSecret: appSecret,
      engine: engine ?? 'auto',
      // 没指定端口就自动挑一个空的，避免两台机器人抢同一个。
      port: port ?? nextFreePort(),
      host: host,
      token: token,
      runtimeMode: runtimeMode,
      rootEnhanced: rootEnhanced,
      plugins: List<String>.from(plugins),
    );
    _bots[id] = bot;
    await _persist();
    notifyListeners();
    return bot;
  }

  Future<void> save(BotConfig bot) async {
    _bots[bot.id] = bot;
    await _persist();
    notifyListeners();
  }

  Future<void> delete(String id) async {
    _bots.remove(id);
    _status.remove(id);
    await _persist();
    notifyListeners();
  }

  Future<BotConfig> duplicate(String id) async {
    final src = _bots[id];
    if (src == null) throw StateError('机器人不存在');
    final copy = src.copy();
    final newId = 'bot_${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}';
    final bot = BotConfig(
      id: newId,
      name: '${src.name} 副本',
      platform: src.platform,
      appId: src.appId,
      appSecret: src.appSecret,
      host: src.host,
      token: src.token,
      runtimeMode: src.runtimeMode,
      plugins: List<String>.from(src.plugins),
      rootEnhanced: src.rootEnhanced,
    );
    _bots[newId] = bot;
    await _persist();
    notifyListeners();
    return bot;
  }

  /// 把插件装到机器人（只记录关联，实际下发由 Runtime 负责）。
  Future<void> attachPlugin(String botId, String pluginId) async {
    final bot = _bots[botId];
    if (bot == null) return;
    if (!bot.plugins.contains(pluginId)) {
      bot.plugins.add(pluginId);
      await _persist();
      notifyListeners();
    }
  }

  Future<void> detachPlugin(String botId, String pluginId) async {
    final bot = _bots[botId];
    if (bot == null) return;
    bot.plugins.remove(pluginId);
    await _persist();
    notifyListeners();
  }
}
