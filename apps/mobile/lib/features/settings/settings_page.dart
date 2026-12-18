import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/store.dart';
import '../../widgets/common.dart';

/// 设置：主题、字号、校验开关、关于。
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = PackStore.instance;
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final s = store.settings;
          final theme = Theme.of(context);
          return ListView(
            padding: const EdgeInsets.fromLTRB(T.s4, T.s2, T.s4, T.bottomBarSpace),
            children: <Widget>[
              SectionCard(
                title: '外观',
                icon: Icons.palette_outlined,
                children: <Widget>[
                  LabeledField(
                    label: '主题',
                    child: SegmentedButton<ThemeModePref>(
                      segments: const <ButtonSegment<ThemeModePref>>[
                        ButtonSegment<ThemeModePref>(
                            value: ThemeModePref.system, label: Text('跟随系统')),
                        ButtonSegment<ThemeModePref>(
                            value: ThemeModePref.light, label: Text('浅色')),
                        ButtonSegment<ThemeModePref>(
                            value: ThemeModePref.dark, label: Text('深色')),
                      ],
                      selected: <ThemeModePref>{s.themeMode},
                      showSelectedIcon: false,
                      onSelectionChanged: (v) async {
                        s.themeMode = v.first;
                        await store.saveSettings();
                      },
                    ),
                  ),
                  LabeledField(
                    label: '主色',
                    child: Wrap(
                      spacing: T.s2,
                      runSpacing: T.s2,
                      children: T.accentPresets.asMap().entries.map((e) {
                        final selected = e.key == s.accentIndex;
                        return GestureDetector(
                          onTap: () async {
                            s.accentIndex = e.key;
                            await store.saveSettings();
                          },
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: e.value,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: selected
                                    ? theme.colorScheme.onSurface
                                    : Colors.transparent,
                                width: 2,
                              ),
                            ),
                            child: selected
                                ? const Icon(Icons.check, size: 18, color: Colors.white)
                                : null,
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  LabeledField(
                    label: '字号',
                    hint: '${(s.fontScale * 100).toStringAsFixed(0)}%',
                    child: Slider(
                      value: s.fontScale,
                      min: 0.85,
                      max: 1.3,
                      divisions: 9,
                      label: '${(s.fontScale * 100).toStringAsFixed(0)}%',
                      onChanged: (v) {
                        s.fontScale = v;
                        store.saveSettings();
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: T.s3),
              SectionCard(
                title: '编辑',
                icon: Icons.edit_outlined,
                children: <Widget>[
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: s.autoValidate,
                    title: const Text('保存时自动校验'),
                    subtitle: const Text('关闭后只在打开包时校验一次，适合超大型包'),
                    onChanged: (v) async {
                      s.autoValidate = v;
                      await store.saveSettings();
                    },
                  ),
                ],
              ),
              const SizedBox(height: T.s3),
              SectionCard(
                title: '数据',
                icon: Icons.storage_outlined,
                children: <Widget>[
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('配置包数量'),
                    trailing: Text('${store.packs.length}'),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('存储位置'),
                    subtitle: const Text('应用私有目录，卸载 APP 即删除'),
                  ),
                ],
              ),
              const SizedBox(height: T.s3),
              SectionCard(
                title: '关于',
                icon: Icons.info_outline,
                children: <Widget>[
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('版本'),
                    trailing: const Text('0.1.0'),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('schemaVersion'),
                    trailing: Text('${kSchemaVersionForUi}'),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('开源许可'),
                    trailing: const Text('MIT'),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: T.s2),
                    child: Text(
                      '长生渡 Studio 是官方机器人的配置管理前端。'
                      'APP 不运行游戏、不保存玩家账号，只负责编辑并导出标准 JSON。',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        height: 1.6,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// 从 models 暴露给 UI 的 schema 版本号（避免 UI 直接依赖整包 models）。
const int kSchemaVersionForUi = 1;
