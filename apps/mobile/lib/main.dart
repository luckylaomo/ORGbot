import 'package:flutter/material.dart';

import 'data/org/bot.dart';
import 'data/org/plugin_store.dart';
import 'features/org/org_home.dart';
import 'org/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await BotStore.instance.init();
  await PluginStore.instance.init();
  runApp(const OrgBotApp());
}

class OrgBotApp extends StatefulWidget {
  const OrgBotApp({super.key});

  @override
  State<OrgBotApp> createState() => _OrgBotAppState();
}

class _OrgBotAppState extends State<OrgBotApp> {
  ThemeMode _mode = ThemeMode.system;
  int _accent = 0;

  @override
  Widget build(BuildContext context) {
    final seed = D.accentPresets[_accent.clamp(0, D.accentPresets.length - 1)];
    return MaterialApp(
      title: 'ORG bot',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(seed),
      darkTheme: AppTheme.dark(seed),
      themeMode: _mode,
      home: const OrgHome(),
    );
  }
}
