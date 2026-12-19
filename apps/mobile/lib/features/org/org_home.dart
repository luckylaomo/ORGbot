/// ORG bot 主框架：四个 Tab。
library;

import 'package:flutter/material.dart';

import '../../data/org/bot.dart';
import '../../data/org/plugin_store.dart';
import '../../org/theme.dart';
import '../features/org/bots_page.dart';
import '../features/org/market_page.dart';
import '../features/org/plugins_page.dart';
import '../features/org/settings_page.dart';

class OrgHome extends StatefulWidget {
  const OrgHome({super.key});

  @override
  State<OrgHome> createState() => _OrgHomeState();
}

class _OrgHomeState extends State<OrgHome> {
  int _index = 0;

  static const List<Widget> _pages = <Widget>[
    BotsPage(),
    PluginsPage(),
    MarketPage(),
    OrgSettingsPage(),
  ];

  @override
  void initState() {
    super.initState();
    // 两个仓库都初始化完再显示，避免首屏出现空态闪一下。
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await BotStore.instance.init();
      await PluginStore.instance.init();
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
            icon: Icon(Icons.smart_toy_outlined),
            selectedIcon: Icon(Icons.smart_toy),
            label: '机器人',
          ),
          NavigationDestination(
            icon: Icon(Icons.extension_outlined),
            selectedIcon: Icon(Icons.extension),
            label: '插件',
          ),
          NavigationDestination(
            icon: Icon(Icons.storefront_outlined),
            selectedIcon: Icon(Icons.storefront),
            label: '市场',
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
