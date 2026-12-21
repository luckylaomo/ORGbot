/// ORG bot 设置页。
library;

import 'package:flutter/material.dart';

import '../../data/org/bot.dart';
import '../../data/org/node_host.dart';
import '../../data/org/node_runtime.dart';
import '../../data/org/settings.dart';
import '../../org/theme.dart';
import 'mcp_page.dart';
import 'plugin_docs_page.dart';
import '../../org/ui.dart';

class OrgSettingsPage extends StatefulWidget {
  const OrgSettingsPage({super.key});

  @override
  State<OrgSettingsPage> createState() => _OrgSettingsPageState();
}

class _OrgSettingsPageState extends State<OrgSettingsPage> {
  bool _rootMode = false;

  OrgSettings get _s => OrgSettings.instance;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(D.pageInset, D.s2, D.pageInset, D.bottomSpace),
        children: <Widget>[
          _Card(
            title: '外观',
            children: <Widget>[
              ListenableBuilder(
                listenable: _s,
                builder: (context, _) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('主题'),
                  subtitle: Text(_s.themeModeLabel),
                  trailing: const Icon(Icons.chevron_right, size: 18),
                  onTap: () => _pickTheme(context),
                ),
              ),
              ListenableBuilder(
                listenable: _s,
                builder: (context, _) => SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _s.animations,
                  title: const Text('界面动画'),
                  subtitle: const Text('关闭后列表不再错峰入场，弱机型更省电'),
                  onChanged: _s.setAnimations,
                ),
              ),
            ],
          ),
          const SizedBox(height: D.s3),
          _Card(
            title: '权限模式',
            children: <Widget>[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _rootMode,
                title: const Text('root 增强'),
                subtitle: const Text('仅解锁系统保活、忽略电池优化、开机自启的快捷入口'),
                onChanged: (v) => setState(() => _rootMode = v),
              ),
              if (_rootMode)
                Padding(
                  padding: const EdgeInsets.only(bottom: D.s2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      _ShortcutRow(
                        icon: Icons.battery_alert_outlined,
                        title: '忽略电池优化',
                        desc: '避免系统休眠时杀掉运行中的机器人',
                        onTap: () => _toast('请在系统设置 → 电池 → 应用 里手动设置'),
                      ),
                      _ShortcutRow(
                        icon: Icons.rocket_launch_outlined,
                        title: '开机自启',
                        desc: '重启手机后自动恢复运行',
                        onTap: () => _toast('请在系统设置 → 应用 → 自启动 里手动开启'),
                      ),
                      _ShortcutRow(
                        icon: Icons.push_pin_outlined,
                        title: '后台保活',
                        desc: '锁定后台任务，减少被清理',
                        onTap: () => _toast('请在最近任务里长按本应用锁定'),
                      ),
                      const SizedBox(height: D.s2),
                      Text(
                        'APP 只提供跳转入口，不会自动修改系统配置，也不会申请 root 权限。',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: D.s3),
          _Card(
            title: '开发者',
            children: <Widget>[
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.smart_toy_outlined, size: 20),
                title: const Text('AI 接入（MCP）'),
                subtitle: const Text('让电脑上的 AI 连过来，一句话帮你做出插件'),
                trailing: const Icon(Icons.chevron_right, size: 18),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const McpPage()),
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.menu_book_outlined, size: 20),
                title: const Text('插件开发文档'),
                subtitle: const Text('目录结构、字段类型、卡片、打包与分发'),
                trailing: const Icon(Icons.chevron_right, size: 18),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const PluginDocsPage()),
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.code, size: 20),
                title: const Text('插件格式版本'),
                trailing: const Text('orgVersion 1'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.memory, size: 20),
                title: const Text('内嵌运行时自检'),
                subtitle: const Text('逐项检查运行时能力：启动、数据库、压缩解压、长连接'),
                trailing: const Icon(Icons.chevron_right, size: 18),
                onTap: () => _runNodeCheck(context),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.bug_report_outlined, size: 20),
                title: const Text('启动预检'),
                subtitle: const Text('真跑一遍机器人，抓全部输出，用来看崩在哪一步'),
                trailing: const Icon(Icons.chevron_right, size: 18),
                onTap: () => _runStartupProbe(context),
              ),
            ],
          ),
          const SizedBox(height: D.s3),
          _Card(
            title: '关于',
            children: <Widget>[
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('版本'),
                trailing: const Text('0.2.0'),
              ),
              Padding(
                padding: const EdgeInsets.only(top: D.s2),
                child: Text(
                  'ORG bot 是机器人管理客户端：机器人跑在 ORG Runtime 宿主上，'
                  'APP 负责可视化配置、插件管理与下发。',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.6,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }
}

class _Card extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _Card({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(D.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: D.s2),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _ShortcutRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String desc;
  final VoidCallback onTap;

  const _ShortcutRow({
    required this.icon,
    required this.title,
    required this.desc,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, size: 20),
      title: Text(title, style: theme.textTheme.bodyLarge),
      subtitle: Text(desc, style: const TextStyle(fontSize: 12)),
      trailing: const Icon(Icons.open_in_new, size: 16),
      onTap: onTap,
    );
  }
}

/// 主题选择：模式 + 强调色。
void _pickTheme(BuildContext context) {
  final settings = OrgSettings.instance;
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(D.pageInset, 0, D.pageInset, D.s4),
        child: ListenableBuilder(
          listenable: settings,
          builder: (ctx, _) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text('外观', style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: D.s3),
              SegmentedButton<ThemeMode>(
                segments: const <ButtonSegment<ThemeMode>>[
                  ButtonSegment<ThemeMode>(value: ThemeMode.system, label: Text('跟随系统')),
                  ButtonSegment<ThemeMode>(value: ThemeMode.light, label: Text('浅色')),
                  ButtonSegment<ThemeMode>(value: ThemeMode.dark, label: Text('深色')),
                ],
                selected: <ThemeMode>{settings.themeMode},
                showSelectedIcon: false,
                onSelectionChanged: (v) => settings.setThemeMode(v.first),
              ),
              const SizedBox(height: D.s4),
              Text('强调色', style: Theme.of(ctx).textTheme.bodySmall),
              const SizedBox(height: D.s2),
              Wrap(
                spacing: D.s3,
                runSpacing: D.s3,
                children: D.accentPresets.asMap().entries.map((e) {
                  final selected = e.key == settings.accentIndex;
                  return GestureDetector(
                    onTap: () => settings.setAccent(e.key),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: e.value,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: selected
                              ? Theme.of(ctx).colorScheme.onSurface
                              : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                      child: selected
                          ? const Icon(Icons.check, size: 20, color: Colors.white)
                          : null,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: D.s2),
            ],
          ),
        ),
      ),
    ),
  );
}

/// 内嵌运行时自检：跑一段脚本，把结果原样显示出来。
void _runNodeCheck(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  messenger.showSnackBar(const SnackBar(content: Text('正在检查…')));
  final projectDir = await NodeHost.instance.anyProjectDir();
  final result = await NodeRuntime.selfCheck(projectDir: projectDir);
  if (!context.mounted) return;
  final failed = result.items.where((i) => !i.ok).toList();
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(result.ok ? '运行时可用' : '运行时有问题'),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SelectableText(
              result.output,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12, height: 1.6),
            ),
            if (!result.ok) ...<Widget>[
              const SizedBox(height: 12),
              Text(
                failed.isEmpty
                    ? '上面标 ✗ 的项不可用。把这段内容发我，我按缺失的能力调整。'
                    : '有 ${failed.length} 项不可用：${failed.map((i) => i.label).join('、')}',
                style: const TextStyle(fontSize: 12),
              ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('关闭')),
      ],
    ),
  );
}

/// 启动预检：把机器人真拉起来几秒，输出原样显示。
void _runStartupProbe(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final dir = await NodeHost.instance.anyProjectDir();
  if (dir == null) {
    messenger.showSnackBar(
      const SnackBar(content: Text('还没有解压过机器人代码，先到机器人详情页点一次「启动」')),
    );
    return;
  }
  messenger.showSnackBar(const SnackBar(content: Text('正在预检，约 5 秒…')));
  final running = await _anyBotRunning();
  final output = await NodeRuntime.startupProbe(projectDir: dir, botRunning: running);
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('启动预检结果'),
      content: SingleChildScrollView(
        child: SelectableText(
          output,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 11, height: 1.5),
        ),
      ),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('关闭')),
      ],
    ),
  );
}

/// 是否有机器人正在运行（预检前要确认，避免两个实例抢数据库）。
Future<bool> _anyBotRunning() async {
  for (final bot in BotStore.instance.bots) {
    if (NodeHost.instance.isRunning(bot.id)) return true;
  }
  return false;
}
