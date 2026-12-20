/// 新建机器人向导：平台 → 凭证 → 运行方式。
library;

import 'package:flutter/material.dart';

import '../../data/org/bot.dart';
import '../../org/theme.dart';
import '../../org/ui.dart';

class BotCreatePage extends StatefulWidget {
  const BotCreatePage({super.key});

  @override
  State<BotCreatePage> createState() => _BotCreatePageState();
}

class _BotCreatePageState extends State<BotCreatePage> {
  final _name = TextEditingController(text: '我的机器人');
  final _appId = TextEditingController();
  final _secret = TextEditingController();
  final _host = TextEditingController(text: 'http://127.0.0.1:8788');
  final _token = TextEditingController();

  int _step = 0;
  String _runtimeMode = 'local';
  bool _rootEnhanced = false;
  bool _obscure = true;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _appId.dispose();
    _secret.dispose();
    _host.dispose();
    _token.dispose();
    super.dispose();
  }

  bool get _canNext => switch (_step) {
        0 => _name.text.trim().isNotEmpty,
        1 => _appId.text.trim().isNotEmpty && _secret.text.trim().isNotEmpty,
        _ => _host.text.trim().isNotEmpty,
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('添加机器人'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: (_step + 1) / 3),
            duration: D.normal,
            curve: Curves.easeOut,
            builder: (context, v, _) => LinearProgressIndicator(value: v, minHeight: 3),
          ),
        ),
      ),
      body: AnimatedSwitcher(
        duration: D.normal,
        child: KeyedSubtree(key: ValueKey<int>(_step), child: _stepBody()),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(D.pageInset),
          child: Row(
            children: <Widget>[
              if (_step > 0)
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() => _step -= 1),
                    child: const Text('上一步'),
                  ),
                ),
              if (_step > 0) const SizedBox(width: D.s3),
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: !_canNext || _saving
                      ? null
                      : () {
                          if (_step < 2) {
                            setState(() => _step += 1);
                          } else {
                            _submit();
                          }
                        },
                  child: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(_step < 2 ? '下一步' : '创建'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stepBody() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(D.pageInset, D.s4, D.pageInset, D.s4),
      children: switch (_step) {
        0 => _stepPlatform(),
        1 => _stepCredentials(),
        _ => _stepRuntime(),
      },
    );
  }

  List<Widget> _stepPlatform() => <Widget>[
        Text('选择平台', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: D.s3),
        Card(
          child: ListTile(
            leading: const Icon(Icons.chat_bubble_outline),
            title: const Text('QQ 官方机器人'),
            subtitle: const Text('通过 QQ 开放平台接入，支持群聊与单聊'),
            trailing: const Icon(Icons.check_circle, color: D.online),
            // 目前只支持 QQ 官方机器人，点击给个明确反馈，不要静默无响应。
            onTap: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('当前版本只支持 QQ 官方机器人')),
            ),
          ),
        ),
        const SizedBox(height: D.s3),
        Card(
          child: ListTile(
            enabled: false,
            leading: const Icon(Icons.forum_outlined),
            title: const Text('Discord'),
            subtitle: const Text('接口已预留，后续版本支持'),
          ),
        ),
        const SizedBox(height: D.s5),
        Text('给这个机器人起个名字', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: D.s2),
        TextField(
          controller: _name,
          decoration: const InputDecoration(hintText: '例如：长生渡 · 一号机'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: D.s2),
        Text(
          '名字只在本机显示，不会同步给 QQ。',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      ];

  List<Widget> _stepCredentials() => <Widget>[
        Text('填写 QQ 机器人凭证', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: D.s2),
        Text(
          '在 QQ 开放平台 → 你的机器人 → 开发设置 里可以找到。',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: D.s4),
        TextField(
          controller: _appId,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'AppID',
            hintText: '纯数字',
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: D.s3),
        TextField(
          controller: _secret,
          obscureText: _obscure,
          decoration: InputDecoration(
            labelText: 'AppSecret',
            hintText: '机器人密钥',
            suffixIcon: IconButton(
              icon: Icon(_obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 20),
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: D.s3),
        Container(
          padding: const EdgeInsets.all(D.s3),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(D.radiusSm),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(Icons.lock_outline, size: 16, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: D.s2),
              Expanded(
                child: Text(
                  '凭证只保存在本机应用私有目录，不会上传到任何服务器。',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(height: 1.5),
                ),
              ),
            ],
          ),
        ),
      ];

  List<Widget> _stepRuntime() => <Widget>[
        Text('机器人跑在哪里', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: D.s3),
        SegmentedButton<String>(
          segments: const <ButtonSegment<String>>[
            ButtonSegment<String>(value: 'local', label: Text('本机')),
            ButtonSegment<String>(value: 'remote', label: Text('远程')),
          ],
          selected: <String>{_runtimeMode},
          showSelectedIcon: false,
          onSelectionChanged: (v) => setState(() => _runtimeMode = v.first),
        ),
        const SizedBox(height: D.s3),
        TextField(
          controller: _host,
          keyboardType: TextInputType.url,
          decoration: InputDecoration(
            labelText: 'ORG Runtime 地址',
            hintText: _runtimeMode == 'local' ? 'http://127.0.0.1:8788' : 'https://your-server:8788',
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: D.s3),
        TextField(
          controller: _token,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: '访问令牌（可选）',
            hintText: '运行时开启了鉴权才需要填',
          ),
        ),
        const SizedBox(height: D.s5),
        Card(
          child: SwitchListTile(
            value: _rootEnhanced,
            onChanged: (v) => setState(() => _rootEnhanced = v),
            title: const Text('启用 root 增强'),
            subtitle: const Text('仅用于系统保活、忽略电池优化、开机自启等设置；不参与运行机器人，也不改变凭证存放位置'),
          ),
        ),
      ];

  Future<void> _submit() async {
    setState(() => _saving = true);
    // 端口冲突先拦下来：两台机器人抢同一个端口，后面启动时必然互相干扰。
    final port = Uri.tryParse(_host.text.trim())?.port ?? 8788;
    final conflict = await BotStore.instance.checkPort(port);
    if (conflict != null) {
      if (!mounted) return;
      setState(() => _saving = false);
      final suggest = BotStore.instance.nextFreePort();
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('端口被占用'),
          content: Text('$conflict\n\n可以改用 $suggest 端口。'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('我自己改'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                setState(() {
                  _host.text = 'http://127.0.0.1:$suggest';
                });
              },
              child: Text('用 $suggest'),
            ),
          ],
        ),
      );
      return;
    }

    try {
      await BotStore.instance.create(
        name: _name.text.trim(),
        appId: _appId.text.trim(),
        appSecret: _secret.text.trim(),
        host: _host.text.trim(),
        token: _token.text.trim(),
        runtimeMode: _runtimeMode,
        rootEnhanced: _rootEnhanced,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已添加「${_name.text.trim()}」')),
      );
    } catch (err) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('创建失败：$err')),
      );
    }
  }
}
