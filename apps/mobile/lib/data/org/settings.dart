/// 应用级设置：主题、强调色、动效开关。
///
/// 之前这些只存在设置页的 setState 里，切走就丢，而且入口点了没反应
/// 是因为根本没有可绑定的状态。这里做成全局单例 + 落盘，设置页只改它。
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

class OrgSettings extends ChangeNotifier {
  OrgSettings._();

  static final OrgSettings instance = OrgSettings._();

  ThemeMode themeMode = ThemeMode.system;
  int accentIndex = 0;

  /// 关闭后列表不再错峰入场，弱机型更省电。
  bool animations = true;

  /// 是否已加载完成，避免首帧闪一下默认主题。
  bool ready = false;

  File? _file;

  Future<void> init() async {
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory('${docs.path}/orgbot');
      await dir.create(recursive: true);
      _file = File('${dir.path}/settings.json');
      if (await _file!.exists()) {
        final raw = await _file!.readAsString();
        if (raw.trim().isNotEmpty) {
          final j = jsonDecode(raw) as Map<String, dynamic>;
          themeMode = ThemeMode.values.firstWhere(
            (m) => m.name == j['themeMode'],
            orElse: () => ThemeMode.system,
          );
          accentIndex = (j['accentIndex'] as num?)?.toInt() ?? 0;
          animations = (j['animations'] as bool?) ?? true;
        }
      }
    } catch (_) {
      // 设置读失败不应该阻塞启动，用默认值继续。
    }
    ready = true;
    notifyListeners();
  }

  Future<void> _persist() async {
    try {
      await _file?.writeAsString(jsonEncode(<String, dynamic>{
        'themeMode': themeMode.name,
        'accentIndex': accentIndex,
        'animations': animations,
      }));
    } catch (_) {}
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode = mode;
    await _persist();
  }

  Future<void> setAccent(int index) async {
    accentIndex = index;
    await _persist();
  }

  Future<void> setAnimations(bool value) async {
    animations = value;
    await _persist();
  }

  String get themeModeLabel => switch (themeMode) {
        ThemeMode.system => '跟随系统',
        ThemeMode.light => '浅色',
        ThemeMode.dark => '深色',
      };
}
