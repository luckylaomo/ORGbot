import 'package:flutter/material.dart';

import 'data/org/bot.dart';
import 'data/org/plugin_store.dart';
import 'data/org/settings.dart';
import 'features/org/org_home.dart';
import 'org/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await BotStore.instance.init();
  await PluginStore.instance.init();
  await OrgSettings.instance.init();
  runApp(const OrgBotApp());
}

class OrgBotApp extends StatefulWidget {
  const OrgBotApp({super.key});

  @override
  State<OrgBotApp> createState() => _OrgBotAppState();
}

class _OrgBotAppState extends State<OrgBotApp> {
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: OrgSettings.instance,
      builder: (context, _) {
        final settings = OrgSettings.instance;
        final seed = D.accentPresets[
            settings.accentIndex.clamp(0, D.accentPresets.length - 1)];
        return MaterialApp(
          title: 'ORG bot',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(seed),
          darkTheme: AppTheme.dark(seed),
          themeMode: settings.themeMode,
          home: const OrgHome(),
        );
      },
    );
  }
}
