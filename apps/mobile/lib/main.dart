import 'package:flutter/material.dart';

import 'core/theme.dart';
import 'data/store.dart';
import 'features/home_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await PackStore.instance.init();
  runApp(const ChangshengStudioApp());
}

class ChangshengStudioApp extends StatelessWidget {
  const ChangshengStudioApp({super.key});

  @override
  Widget build(BuildContext context) {
    final store = PackStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final settings = store.settings;
        final seed = D.accentPresets[settings.accentIndex.clamp(0, D.accentPresets.length - 1)];
        return MaterialApp(
          title: '长生渡 Studio',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(seed),
          darkTheme: AppTheme.dark(seed),
          themeMode: switch (settings.themeMode) {
            ThemeModePref.light => ThemeMode.light,
            ThemeModePref.dark => ThemeMode.dark,
            ThemeModePref.system => ThemeMode.system,
          },
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            return MediaQuery(
              data: mq.copyWith(
                textScaler: TextScaler.linear(settings.fontScale.clamp(0.85, 1.3)),
              ),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: const HomeShell(),
        );
      },
    );
  }
}
