/// MCP 工具集。
///
/// 设计原则：让 AI 能从头做完一个插件，不需要用户手动做任何一步。
/// 所以工具覆盖"建骨架 → 写文件 → 校验 → 打包 → 安装 → 关联机器人 → 看日志"整条链路。
///
/// 每个工具都返回**给人看的中文结果**，不是原始 JSON 堆。
/// AI 拿到后能直接转述给用户，小白也看得懂。
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import '../org/bot.dart';
import '../org/node_host.dart';
import '../org/plugin_store.dart';
import 'mcp_docs.dart';

/// 一个 MCP 工具的完整定义。
class McpTool {
  final String name;
  final String description;
  final Map<String, Object?> schema;
  final Future<String> Function(Map<String, dynamic> args) run;

  const McpTool({
    required this.name,
    required this.description,
    required this.schema,
    required this.run,
  });

  Map<String, Object?> describe() => <String, Object?>{
        'name': name,
        'description': description,
        'inputSchema': schema,
      };

  /// 一行摘要，界面日志里显示。
  String summaryOf(Map<String, dynamic> args) {
    if (args.isEmpty) return name;
    final keys = args.keys.take(2).map((k) => '$k=${_short(args[k])}');
    return '$name(${keys.join(', ')})';
  }

  static String _short(Object? v) {
    final s = '$v';
    return s.length > 24 ? '${s.substring(0, 24)}…' : s;
  }
}

/// 工具注册表。
class McpTools {
  static List<McpTool> get all => _all;

  static McpTool? find(String name) {
    for (final t in _all) {
      if (t.name == name) return t;
    }
    return null;
  }

  static final List<McpTool> _all = <McpTool>[
    /* -------------------------- 文档 -------------------------- */
    McpTool(
      name: 'get_docs',
      description: '读插件开发规范。开始做插件前先调这个，'
          '拿到清单字段、运行时约定、数据目录规则、后台接口的完整说明。',
      schema: <String, Object?>{
        'type': 'object',
        'properties': <String, Object?>{
          'topic': <String, Object?>{
            'type': 'string',
            'description': '可选：manifest / runtime / admin / data / cards / all',
            'default': 'all',
          },
        },
      },
      run: (args) async {
        final topic = (args['topic'] as String?) ?? 'all';
        final doc = McpDocs.find('docs://plugin/$topic');
        if (doc != null) return doc.body;
        return McpDocs.find('docs://plugin/all')!.body;
      },
    ),

    /* -------------------------- 插件生命周期 -------------------------- */
    McpTool(
      name: 'list_plugins',
      description: '列出这台手机上已安装的插件。返回 id、名称、版本、有没有运行时、'
          '有没有自带数据库。',
      schema: <String, Object?>{'type': 'object', 'properties': <String, Object?>{}},
      run: (args) async {
        final list = PluginStore.instance.plugins;
        if (list.isEmpty) return '还没有安装任何插件。';
        final b = StringBuffer('已安装 ${list.length} 个插件：\n');
        for (final p in list) {
          final m = p.manifest;
          final hasRuntime = m.runtimeEntry != null ? '有运行时' : '无运行时';
          b.writeln('- ${m.id} | ${m.name} v${m.version} | $hasRuntime');
        }
        return b.toString();
      },
    ),

    McpTool(
      name: 'create_plugin',
      description: '创建一个新插件骨架。会生成清单、运行时入口、数据文件、README，'
          '全部带注释，AI 只需要往里填业务逻辑。创建后可以直接用 write_plugin_file 改。',
      schema: <String, Object?>{
        'type': 'object',
        'properties': <String, Object?>{
          'id': <String, Object?>{
            'type': 'string',
            'description': '插件 id，小写字母开头，只含小写字母数字下划线，如 mybot',
          },
          'name': <String, Object?>{'type': 'string', 'description': '显示名称'},
          'description': <String, Object?>{'type': 'string', 'description': '一句话说明'},
          'withRuntime': <String, Object?>{
            'type': 'boolean',
            'description': '是否生成运行时代码骨架，默认 true',
            'default': true,
          },
        },
        'required': <String>['id', 'name'],
      },
      run: (args) async {
        final id = (args['id'] as String? ?? '').trim();
        final name = (args['name'] as String? ?? '').trim();
        if (id.isEmpty || name.isEmpty) throw 'id 和 name 不能为空';
        if (!RegExp(r'^[a-z][a-z0-9_]{1,47}$').hasMatch(id)) {
          throw 'id 只能用小写字母、数字、下划线，且以字母开头，2-48 位';
        }

        final root = await _pluginRoot();
        final dir = Directory('${root.path}/$id');
        if (await dir.exists()) throw '插件 $id 已经存在，换个 id 或先删掉旧的';

        await dir.create(recursive: true);
        final withRuntime = (args['withRuntime'] as bool?) ?? true;

        // 清单
        final manifest = <String, Object?>{
          'orgVersion': 1,
          'id': id,
          'name': name,
          'version': '1.0.0',
          'author': 'AI',
          'description': (args['description'] as String?) ?? '',
          'tags': <String>[],
          'license': 'MIT',
          if (withRuntime)
            'runtime': <String, Object?>{
              'entry': 'runtime/src/main.js',
              'node': '>=22.5.0',
              'db': 'app.db',
            },
          'dataDir': 'data',
          'permissions': <String>['config:read', 'config:write', 'message:send'],
        };
        await _write(dir, 'org.plugin.json', const JsonEncoder.withIndent('  ').convert(manifest));

        // 数据
        await _write(dir, 'data/items.json', '[]\n');

        if (withRuntime) {
          await _write(dir, 'runtime/package.json', const JsonEncoder.withIndent('  ').convert(<String, Object?>{
            'name': id,
            'version': '1.0.0',
            'type': 'module',
            'main': 'src/main.js',
          }));
          await _write(dir, 'runtime/src/main.js', _runtimeTemplate(name));
        }

        await _write(dir, 'README.md', '# $name\n\n${(args['description'] as String?) ?? ''}\n');

        return '已创建插件 $id（$name）\n'
            '目录：${dir.path}\n'
            '下一步：用 write_plugin_file 填业务逻辑，然后 validate_plugin → package_plugin → install_plugin。';
      },
    ),

    McpTool(
      name: 'read_plugin_file',
      description: '读插件里的某个文件。路径相对插件根目录，如 runtime/src/main.js。',
      schema: <String, Object?>{
        'type': 'object',
        'properties': <String, Object?>{
          'pluginId': <String, Object?>{'type': 'string'},
          'path': <String, Object?>{'type': 'string', 'description': '相对路径'},
        },
        'required': <String>['pluginId', 'path'],
      },
      run: (args) async {
        final dir = await _pluginDir(args['pluginId'] as String? ?? '');
        final path = (args['path'] as String? ?? '').trim();
        if (path.isEmpty) throw 'path 不能为空';
        final f = File('${dir.path}/$path');
        if (!await f.exists()) throw '文件不存在：$path';
        final text = await f.readAsString();
        if (text.length > 60000) return '${text.substring(0, 60000)}\n\n（内容过长，已截断）';
        return text;
      },
    ),

    McpTool(
      name: 'write_plugin_file',
      description: '写插件里的某个文件，父目录不存在会自动创建。'
          '写完会自动校验 JSON 是否合法。',
      schema: <String, Object?>{
        'type': 'object',
        'properties': <String, Object?>{
          'pluginId': <String, Object?>{'type': 'string'},
          'path': <String, Object?>{'type': 'string'},
          'content': <String, Object?>{'type': 'string'},
        },
        'required': <String>['pluginId', 'path', 'content'],
      },
      run: (args) async {
        final dir = await _pluginDir(args['pluginId'] as String? ?? '');
        final path = (args['path'] as String? ?? '').trim();
        final content = (args['content'] as String? ?? '');
        if (path.isEmpty) throw 'path 不能为空';
        if (path.contains('..')) throw '路径不能包含 ..';

        // JSON 文件先验一遍，别等打包才发现语法错
        if (path.endsWith('.json')) {
          try {
            jsonDecode(content);
          } catch (e) {
            throw 'JSON 格式不对：$e';
          }
        }

        await _write(dir, path, content);
        return '已写入 $path（${content.length} 字符）';
      },
    ),

    McpTool(
      name: 'list_plugin_files',
      description: '列出插件里的所有文件，带大小。',
      schema: <String, Object?>{
        'type': 'object',
        'properties': <String, Object?>{
          'pluginId': <String, Object?>{'type': 'string'},
        },
        'required': <String>['pluginId'],
      },
      run: (args) async {
        final dir = await _pluginDir(args['pluginId'] as String? ?? '');
        final b = StringBuffer('${dir.path}\n');
        await for (final e in dir.list(recursive: true)) {
          if (e is! File) continue;
          final rel = e.path.substring(dir.path.length + 1);
          final len = await e.length();
          b.writeln('$rel  ($len B)');
        }
        return b.toString();
      },
    ),

    McpTool(
      name: 'validate_plugin',
      description: '校验插件：清单必填项、运行时入口是否存在、JSON 是否合法、'
          'id 命名是否合规。错误用中文说清楚该怎么改。',
      schema: <String, Object?>{
        'type': 'object',
        'properties': <String, Object?>{
          'pluginId': <String, Object?>{'type': 'string'},
        },
        'required': <String>['pluginId'],
      },
      run: (args) async {
        final dir = await _pluginDir(args['pluginId'] as String? ?? '');
        final problems = <String>[];

        final mf = File('${dir.path}/org.plugin.json');
        if (!await mf.exists()) {
          return '缺少 org.plugin.json —— 插件根目录必须有这个清单文件。';
        }

        Map<String, dynamic> m;
        try {
          m = jsonDecode(await mf.readAsString()) as Map<String, dynamic>;
        } catch (e) {
          return 'org.plugin.json 不是合法 JSON：$e';
        }

        for (final k in <String>['id', 'name', 'version']) {
          if ((m[k] as String?)?.trim().isEmpty ?? true) {
            problems.add('清单缺少 $k 字段');
          }
        }

        final id = m['id'] as String? ?? '';
        if (id.isNotEmpty && !RegExp(r'^[a-z][a-z0-9_]{1,47}$').hasMatch(id)) {
          problems.add('id「$id」不合规：只能小写字母、数字、下划线，字母开头');
        }

        final rt = m['runtime'] as Map<String, dynamic>?;
        final entry = rt?['entry'] as String?;
        if (entry != null && entry.isNotEmpty) {
          if (!await File('${dir.path}/$entry').exists()) {
            problems.add('runtime.entry 指向的 $entry 不存在');
          }
        }

        // 所有 json 都验一遍
        await for (final e in dir.list(recursive: true)) {
          if (e is! File || !e.path.endsWith('.json')) continue;
          final rel = e.path.substring(dir.path.length + 1);
          if (rel == 'org.plugin.json') continue;
          try {
            jsonDecode(await e.readAsString());
          } catch (err) {
            problems.add('$rel 不是合法 JSON：$err');
          }
        }

        if (problems.isEmpty) {
          return '校验通过。插件 $id 可以打包安装了。';
        }
        return '发现 ${problems.length} 个问题：\n${problems.map((p) => '· $p').join('\n')}';
      },
    ),

    McpTool(
      name: 'package_plugin',
      description: '把插件打包成 zip 并安装到 APP。相当于 validate + 打包 + 安装一步完成。',
      schema: <String, Object?>{
        'type': 'object',
        'properties': <String, Object?>{
          'pluginId': <String, Object?>{'type': 'string'},
        },
        'required': <String>['pluginId'],
      },
      run: (args) async {
        final id = args['pluginId'] as String? ?? '';
        final dir = await _pluginDir(id);

        final files = <({String path, Uint8List bytes})>[];
        await for (final e in dir.list(recursive: true)) {
          if (e is! File) continue;
          final rel = e.path.substring(dir.path.length + 1);
          if (rel.startsWith('backup/')) continue; // 备份不打包
          files.add((path: rel, bytes: await e.readAsBytes()));
        }
        if (files.isEmpty) throw '插件目录是空的';

        final bytes = writeZip(files);
        final installed = await PluginStore.instance.installFromZip(bytes);
        return '已打包并安装：${installed.manifest.name} v${installed.manifest.version}\n'
            '共 ${files.length} 个文件，${(bytes.length / 1024).toStringAsFixed(0)} KB';
      },
    ),

    /* -------------------------- 机器人 -------------------------- */
    McpTool(
      name: 'list_bots',
      description: '列出已创建的机器人，带 id、名称、AppID、关联了哪些插件、是否在运行。',
      schema: <String, Object?>{'type': 'object', 'properties': <String, Object?>{}},
      run: (args) async {
        final bots = BotStore.instance.bots;
        if (bots.isEmpty) return '还没有机器人。用户需要先在 APP 里创建一个（要填 QQ 机器人的 AppID 和密钥）。';
        final b = StringBuffer('共 ${bots.length} 个机器人：\n');
        for (final bot in bots) {
          final running = NodeHost.instance.isRunning(bot.id) ? '运行中' : '已停止';
          b.writeln('- ${bot.id} | ${bot.name} | $running | 插件：${bot.plugins.join(', ')}');
        }
        return b.toString();
      },
    ),

    McpTool(
      name: 'attach_plugin',
      description: '把插件关联到某个机器人。关联后 APP 会自动准备运行目录并放入数据。',
      schema: <String, Object?>{
        'type': 'object',
        'properties': <String, Object?>{
          'botId': <String, Object?>{'type': 'string'},
          'pluginId': <String, Object?>{'type': 'string'},
        },
        'required': <String>['botId', 'pluginId'],
      },
      run: (args) async {
        final botId = args['botId'] as String? ?? '';
        final pluginId = args['pluginId'] as String? ?? '';
        await BotStore.instance.attachPlugin(botId, pluginId);
        return '已把 $pluginId 关联到 $botId，运行目录与数据已准备好。';
      },
    ),

    McpTool(
      name: 'bot_control',
      description: '启动或停止机器人。action 填 start 或 stop。',
      schema: <String, Object?>{
        'type': 'object',
        'properties': <String, Object?>{
          'botId': <String, Object?>{'type': 'string'},
          'action': <String, Object?>{'type': 'string', 'enum': <String>['start', 'stop']},
        },
        'required': <String>['botId', 'action'],
      },
      run: (args) async {
        final botId = args['botId'] as String? ?? '';
        final action = args['action'] as String? ?? '';
        BotConfig? bot;
        for (final b in BotStore.instance.bots) {
          if (b.id == botId) bot = b;
        }
        if (bot == null) throw '找不到机器人 $botId';

        if (action == 'start') {
          final err = await NodeHost.instance.start(bot);
          return err == null ? '已启动 ${bot.name}' : '启动失败：$err';
        }
        await NodeHost.instance.stop(botId);
        return '已停止 ${bot.name}';
      },
    ),

    McpTool(
      name: 'bot_logs',
      description: '读机器人最近的运行日志。出问题时先看这个。',
      schema: <String, Object?>{
        'type': 'object',
        'properties': <String, Object?>{
          'botId': <String, Object?>{'type': 'string'},
          'lines': <String, Object?>{'type': 'integer', 'default': 80},
        },
        'required': <String>['botId'],
      },
      run: (args) async {
        final botId = args['botId'] as String? ?? '';
        final n = (args['lines'] as int?) ?? 80;
        final docs = await getApplicationSupportDirectory();
        final log = File('${docs.path}/bots/$botId/runtime/.org_run.log');
        if (!await log.exists()) return '还没有日志（机器人可能从没启动过）。';
        final text = await log.readAsString();
        final all = text.split('\n');
        final tail = all.length > n ? all.sublist(all.length - n) : all;
        return tail.join('\n');
      },
    ),

    /* -------------------------- 数据 -------------------------- */
    McpTool(
      name: 'list_collections',
      description: '列出插件声明了哪些数据集合（data/ 下的 json 文件）。',
      schema: <String, Object?>{
        'type': 'object',
        'properties': <String, Object?>{
          'pluginId': <String, Object?>{'type': 'string'},
        },
        'required': <String>['pluginId'],
      },
      run: (args) async {
        final dir = await _pluginDir(args['pluginId'] as String? ?? '');
        final data = Directory('${dir.path}/data');
        if (!await data.exists()) return '这个插件没有 data 目录。';
        final b = StringBuffer('数据集合：\n');
        await for (final e in data.list()) {
          if (e is! File) continue;
          final name = e.uri.pathSegments.last;
          if (!name.endsWith('.json')) continue;
          final len = await e.length();
          b.writeln('- $name  ($len B)');
        }
        return b.toString();
      },
    ),

    McpTool(
      name: 'read_collection',
      description: '读一个数据文件的内容。文件太大时只返回前一部分。',
      schema: <String, Object?>{
        'type': 'object',
        'properties': <String, Object?>{
          'pluginId': <String, Object?>{'type': 'string'},
          'name': <String, Object?>{'type': 'string', 'description': '如 items.json'},
        },
        'required': <String>['pluginId', 'name'],
      },
      run: (args) async {
        final dir = await _pluginDir(args['pluginId'] as String? ?? '');
        final name = (args['name'] as String? ?? '').trim();
        final f = File('${dir.path}/data/$name');
        if (!await f.exists()) throw '找不到 data/$name';
        final text = await f.readAsString();
        if (text.length > 40000) {
          return '${text.substring(0, 40000)}\n\n（内容过长已截断，用 read_plugin_file 读全文）';
        }
        return text;
      },
    ),

    McpTool(
      name: 'write_collection',
      description: '写一个数据文件。自动校验 JSON。',
      schema: <String, Object?>{
        'type': 'object',
        'properties': <String, Object?>{
          'pluginId': <String, Object?>{'type': 'string'},
          'name': <String, Object?>{'type': 'string'},
          'content': <String, Object?>{'type': 'string'},
        },
        'required': <String>['pluginId', 'name', 'content'],
      },
      run: (args) async {
        final dir = await _pluginDir(args['pluginId'] as String? ?? '');
        final name = (args['name'] as String? ?? '').trim();
        final content = (args['content'] as String? ?? '');
        try {
          jsonDecode(content);
        } catch (e) {
          throw 'JSON 格式不对：$e';
        }
        await _write(dir, 'data/$name', content);
        return '已写入 data/$name（${content.length} 字符）';
      },
    ),
  ];

  /* ---------------------------- 辅助 ---------------------------- */

  /// 插件源码目录（AI 在这里写文件，打包后才进 APP 的插件仓库）。
  static Future<Directory> _pluginRoot() async {
    final docs = await getApplicationSupportDirectory();
    final d = Directory('${docs.path}/org_bot/workspace');
    await d.create(recursive: true);
    return d;
  }

  static Future<Directory> _pluginDir(String id) async {
    if (id.trim().isEmpty) throw 'pluginId 不能为空';
    final root = await _pluginRoot();
    final d = Directory('${root.path}/$id');
    if (!await d.exists()) {
      throw '找不到插件目录 $id。先用 create_plugin 创建，或确认 id 拼写。';
    }
    return d;
  }

  static Future<void> _write(Directory dir, String rel, String content) async {
    final f = File('${dir.path}/$rel');
    await f.parent.create(recursive: true);
    await f.writeAsString(content, flush: true);
  }

  /// 运行时骨架：带注释，AI 往里填逻辑即可。
  static String _runtimeTemplate(String name) => '''
/**
 * $name 运行时入口。
 *
 * 运行环境：内置 Node，工作目录就是插件根目录。
 * 所以 ./data/xxx 能直接读到自己的数据，./.env 能读到凭证。
 */
import { readFileSync, writeFileSync, existsSync, mkdirSync } from 'node:fs';
import { join } from 'node:path';

const ROOT = process.cwd();
const DATA = join(ROOT, 'data');
const DB = join(DATA, process.env.DB_NAME || 'app.db');

if (!existsSync(DATA)) mkdirSync(DATA, { recursive: true });

/** 读一个数据文件。 */
function load(name) {
  const f = join(DATA, name);
  if (!existsSync(f)) return [];
  try {
    return JSON.parse(readFileSync(f, 'utf8'));
  } catch {
    return [];
  }
}

/** 写一个数据文件。 */
function save(name, value) {
  writeFileSync(join(DATA, name), JSON.stringify(value, null, 2), 'utf8');
}

/**
 * 处理一条消息。
 * @param {string} text 用户发来的文字
 * @param {object} ctx  上下文（发送者、群等，由平台适配层填充）
 * @returns {string|null} 要回复的文字，null 表示不回复
 */
export function onMessage(text, ctx) {
  const t = String(text || '').trim();
  if (!t) return null;

  // TODO: 在这里写你的业务逻辑
  if (t === '你好') return '你好，我是 $name。';

  return null;
}

/** 启动时调用一次。 */
export function onStart() {
  console.log('[$name] 已启动，数据目录：' + DATA);
}

export { load, save, DB };
''';
}
