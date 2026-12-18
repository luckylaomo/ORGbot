import 'package:flutter/material.dart';

import '../data/store.dart';
import '../features/library/library_page.dart';
import '../features/templates/template_gallery.dart';
import '../features/packs/packs_page.dart';
import '../features/settings/settings_page.dart';
import '../features/sync/sync_page.dart';

/// 四个 Tab 的容器。用 IndexedStack 保活，切换时列表状态与滚动位置不丢。
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  static const List<Widget> _pages = <Widget>[
    PacksPage(),
    LibraryPage(),
    SyncPage(),
    SettingsPage(),
  ];

  bool _onboarded = false;

  @override
  void initState() {
    super.initState();
    // 首次启动（一个包都没有）直接进模板库，避免空白首屏。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final store = PackStore.instance;
      if (store.ready && store.packs.isEmpty && !_onboarded) {
        _onboarded = true;
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const TemplateGalleryPage(asRoot: true),
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _index, children: _pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.layers_outlined),
            selectedIcon: Icon(Icons.layers),
            label: '配置包',
          ),
          NavigationDestination(
            icon: Icon(Icons.grid_view_outlined),
            selectedIcon: Icon(Icons.grid_view),
            label: '内容库',
          ),
          NavigationDestination(
            icon: Icon(Icons.sync_outlined),
            selectedIcon: Icon(Icons.sync),
            label: '同步',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: '设置',
          ),
        ],
      ),
    );
  }
}
