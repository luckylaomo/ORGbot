/// AI 接入（MCP）设置页。
///
/// 用户在这里打开服务、复制地址、看 AI 在干什么。
/// 目标：小白不用懂 MCP，照着页面上的三步就能让 AI 连上来。
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/mcp/mcp_server.dart';
import '../../data/mcp/mcp_tools.dart';
import '../../org/theme.dart';
import '../../org/ui.dart';

class McpPage extends StatefulWidget {
  const McpPage({super.key});

  @override
  State<McpPage> createState() => _McpPageState();
}

class _McpPageState extends State<McpPage> {
  bool _busy = false;

  Future<void> _toggle(bool on) async {
    setState(() => _busy = true);
    try {
      if (on) {
        await McpServer.instance.start();
      } else {
        await McpServer.instance.stop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('操作失败：$e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _copy(String text, String what) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('已复制$what')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('AI 接入')),
      body: ValueListenableBuilder<int>(
        valueListenable: McpServer.instance.revision,
        builder: (context, _, __) {
          final s = McpServer.instance;
          return ListView(
            padding: const EdgeInsets.fromLTRB(D.pageInset, D.s2, D.pageInset, D.bottomSpace),
            children: <Widget>[
              _Card(
                children: <Widget>[
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: s.running,
                    title: const Text('开启 MCP 服务'),
                    subtitle: const Text('开启后，电脑上的 AI 可以连过来帮你做插件'),
                    onChanged: _busy ? null : _toggle,
                  ),
                  if (s.running) ...<Widget>[
                    const Divider(height: D.s4),
                    _row(
                      theme,
                      '地址',
                      s.endpoint,
                      trailing: IconButton(
                        icon: const Icon(Icons.copy, size: 18),
                        onPressed: () => _copy(s.endpoint, '地址'),
                      ),
                    ),
                    _row(
                      theme,
                      '令牌',
                      s.token,
                      trailing: IconButton(
                        icon: const Icon(Icons.copy, size: 18),
                        onPressed: () => _copy(s.token, '令牌'),
                      ),
                    ),
                    const SizedBox(height: D.s2),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              s.rotateToken();
                              setState(() {});
                            },
                            icon: const Icon(Icons.refresh, size: 16),
                            label: const Text('重置令牌'),
                          ),
                        ),
                        const SizedBox(width: D.s2),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              await s.refreshLan();
                              setState(() {});
                            },
                            icon: const Icon(Icons.wifi_find, size: 16),
                            label: const Text('刷新地址'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
              const SizedBox(height: D.s3),
              _Card(
                title: '怎么让 AI 连上来',
                children: <Widget>[
                  _step(theme, '1', '打开上面的开关'),
                  _step(theme, '2', '在 AI 客户端的 MCP 配置里加上这个地址'),
                  _step(theme, '3', '令牌填进 Authorization 头，格式 Bearer <令牌>'),
                  const SizedBox(height: D.s2),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(D.s2),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(D.radiusSm),
                    ),
                    child: SelectableText(
                      s.running
                          ? '{\n'
                              '  "mcpServers": {\n'
                              '    "orgbot": {\n'
                              '      "url": "${s.endpoint}",\n'
                              '      "headers": {\n'
                              '        "Authorization": "Bearer ${s.token}"\n'
                              '      }\n'
                              '    }\n'
                              '  }\n'
                              '}'
                          : '（先开启服务）',
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 11, height: 1.5),
                    ),
                  ),
                  if (s.running)
                    Padding(
                      padding: const EdgeInsets.only(top: D.s1),
                      child: TextButton.icon(
                        onPressed: () => _copy(
                          '{\n  "mcpServers": {\n    "orgbot": {\n'
                          '      "url": "${s.endpoint}",\n'
                          '      "headers": {"Authorization": "Bearer ${s.token}"}\n'
                          '    }\n  }\n}',
                          '配置',
                        ),
                        icon: const Icon(Icons.copy, size: 16),
                        label: const Text('复制整段配置'),
                      ),
                    ),
                  const SizedBox(height: D.s1),
                  Text(
                    '手机和电脑要连同一个 WiFi。想确认通不通，用浏览器打开地址后面的 /mcp/info。',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: D.s3),
              _Card(
                title: 'AI 能做什么（${McpTools.all.length} 个工具）',
                children: <Widget>[
                  for (final t in McpTools.all)
                    Padding(
                      padding: const EdgeInsets.only(bottom: D.s1 + 2),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            t.name,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            t.description,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              if (s.totalCalls > 0) ...<Widget>[
                const SizedBox(height: D.s3),
                _Card(
                  title: 'AI 的最近操作（共 ${s.totalCalls} 次）',
                  children: <Widget>[
                    for (final log in s.recent.take(10))
                      Padding(
                        padding: const EdgeInsets.only(bottom: D.s1),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Icon(
                              log.ok ? Icons.check_circle_outline : Icons.error_outline,
                              size: 14,
                              color: log.ok ? Colors.green : theme.colorScheme.error,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${_hhmm(log.at)}  ${log.summary}',
                                style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  static String _hhmm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Widget _row(ThemeData theme, String label, String value, {Widget? trailing}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 48,
            child: Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  Widget _step(ThemeData theme, String n, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: D.s1 + 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 18,
            height: 18,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Text(
              n,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
          ),
          const SizedBox(width: D.s2),
          Expanded(child: Text(text, style: theme.textTheme.bodySmall)),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final String? title;
  final List<Widget> children;

  const _Card({this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(D.s3),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(D.radiusLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (title != null) ...<Widget>[
            Text(title!, style: theme.textTheme.titleSmall),
            const SizedBox(height: D.s2),
          ],
          ...children,
        ],
      ),
    );
  }
}
