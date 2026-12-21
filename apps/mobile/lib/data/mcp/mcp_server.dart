/// 内置 MCP 服务：让 AI 直接连上来开发插件。
///
/// 协议：Model Context Protocol，JSON-RPC 2.0 over HTTP。
/// 客户端（Claude Desktop、Cursor、各类 AI 编辑器）只要把
/// `http://<手机IP>:8765/mcp` 配进去，就能看到并调用这里的工具。
///
/// 为什么用 HTTP 而不是 stdio：手机上的 APP 是长驻进程，
/// stdio 要求客户端自己拉起子进程，手机上做不到。
///
/// 为什么无状态：MCP 允许服务端直接回 JSON 而不开 SSE 流。
/// 工具调用都是"一问一答"，无状态实现最简单，也最好调试。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'mcp_docs.dart';
import 'mcp_tools.dart';

/// 一次工具调用的记录，界面上用来给用户看 AI 在干什么。
class McpCallLog {
  final String tool;
  final bool ok;
  final String summary;
  final DateTime at;

  const McpCallLog({
    required this.tool,
    required this.ok,
    required this.summary,
    required this.at,
  });
}

class McpServer {
  McpServer._();

  static final McpServer instance = McpServer._();

  HttpServer? _server;
  String _token = '';
  int _port = 8765;

  /// 服务是否在运行。
  bool get running => _server != null;

  int get port => _port;

  String get token => _token;

  /// 最近若干次调用，最新的在前。
  final List<McpCallLog> recent = <McpCallLog>[];

  /// 累计调用次数（界面上显示"AI 已调用 N 次"）。
  int totalCalls = 0;

  /// 客户端最近一次连接的时间。
  DateTime? lastSeen;

  final ValueNotifier<int> revision = ValueNotifier<int>(0);

  /// 启动服务。已启动则直接返回当前端口。
  Future<int> start({int port = 8765, String? token}) async {
    if (_server != null) return _port;

    _port = port;
    _token = token ?? _newToken();

    final server = await HttpServer.bind(InternetAddress.anyIPv4, port);
    _server = server;

    server.listen(_handle, onError: (Object e) {
      debugPrint('[mcp] 连接错误: $e');
    });

    unawaited(refreshLan());
    debugPrint('[mcp] 已启动 http://0.0.0.0:$port/mcp');
    revision.value++;
    return port;
  }

  /// 停止服务。
  Future<void> stop() async {
    final s = _server;
    _server = null;
    if (s != null) await s.close(force: true);
    revision.value++;
  }

  /// 换一个新令牌（旧令牌立刻失效）。
  String rotateToken() {
    _token = _newToken();
    revision.value++;
    return _token;
  }

  String _newToken() {
    final r = Random.secure();
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    return List<String>.generate(24, (_) => chars[r.nextInt(chars.length)]).join();
  }

  /// 缓存下来的局域网地址，启动时异步取一次。
  String _lan = '127.0.0.1';

  String get lanAddress => _lan;

  /// 刷新局域网地址。NetworkInterface.list 是异步的，启动时调一次即可。
  Future<void> refreshLan() async {
    try {
      final list = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      for (final ni in list) {
        for (final a in ni.addresses) {
          if (!a.isLoopback) {
            _lan = a.address;
            revision.value++;
            return;
          }
        }
      }
    } catch (_) {
      // 保持上一次的值
    }
  }

  /// 完整的接入地址。
  String get endpoint => 'http://$_lan:$_port/mcp';

  /* ---------------------------- 请求处理 ---------------------------- */

  Future<void> _handle(HttpRequest req) async {
    final res = req.response;

    // 浏览器预检：AI 客户端有时会先发 OPTIONS
    if (req.method == 'OPTIONS') {
      _cors(res);
      res.statusCode = 204;
      await res.close();
      return;
    }

    _cors(res);

    // 探活接口：方便用户用浏览器验证服务通不通
    if (req.method == 'GET' && req.uri.path == '/mcp/info') {
      res.headers.contentType = ContentType.json;
      res.write(jsonEncode(<String, Object?>{
        'name': 'ORG bot MCP',
        'version': '1.0.0',
        'endpoint': '/mcp',
        'tools': McpTools.all.length,
        'hint': 'POST JSON-RPC 2.0 到 /mcp，需要 Authorization: Bearer <token>',
      }));
      await res.close();
      return;
    }

    if (req.uri.path != '/mcp') {
      res.statusCode = 404;
      res.write('not found');
      await res.close();
      return;
    }

    // 鉴权：令牌不对直接拒
    final auth = req.headers.value('authorization') ?? '';
    if (_token.isNotEmpty && auth != 'Bearer $_token') {
      res.statusCode = 401;
      res.headers.contentType = ContentType.json;
      res.write(jsonEncode(<String, Object?>{
        'jsonrpc': '2.0',
        'error': <String, Object?>{'code': -32001, 'message': '令牌无效'},
        'id': null,
      }));
      await res.close();
      return;
    }

    lastSeen = DateTime.now();

    String body;
    try {
      body = await utf8.decoder.bind(req).join();
    } catch (e) {
      res.statusCode = 400;
      await res.close();
      return;
    }

    Map<String, dynamic> msg;
    try {
      msg = jsonDecode(body) as Map<String, dynamic>;
    } catch (_) {
      res.statusCode = 400;
      res.headers.contentType = ContentType.json;
      res.write(jsonEncode(<String, Object?>{
        'jsonrpc': '2.0',
        'error': <String, Object?>{'code': -32700, 'message': '不是合法 JSON'},
        'id': null,
      }));
      await res.close();
      return;
    }

    final reply = await _dispatch(msg);
    // 通知类消息（没有 id）按 JSON-RPC 规范不返回内容
    if (reply == null) {
      res.statusCode = 202;
      await res.close();
      return;
    }
    res.headers.contentType = ContentType.json;
    res.write(jsonEncode(reply));
    await res.close();
    revision.value++;
  }

  void _cors(HttpResponse res) {
    res.headers.set('Access-Control-Allow-Origin', '*');
    res.headers.set('Access-Control-Allow-Headers', 'Content-Type, Authorization');
    res.headers.set('Access-Control-Allow-Methods', 'POST, GET, OPTIONS');
  }

  /// 分发一个 JSON-RPC 消息。
  Future<Map<String, Object?>?> _dispatch(Map<String, dynamic> msg) async {
    final id = msg['id'];
    final method = msg['method'] as String?;

    Map<String, Object?> ok(Object? result) =>
        <String, Object?>{'jsonrpc': '2.0', 'id': id, 'result': result};
    Map<String, Object?> err(int code, String message) => <String, Object?>{
          'jsonrpc': '2.0',
          'id': id,
          'error': <String, Object?>{'code': code, 'message': message},
        };

    try {
      switch (method) {
        case 'initialize':
          return ok(<String, Object?>{
            'protocolVersion': '2025-06-18',
            'capabilities': <String, Object?>{
              'tools': <String, Object?>{'listChanged': false},
              'resources': <String, Object?>{},
            },
            'serverInfo': <String, Object?>{
              'name': 'ORG bot',
              'version': '1.0.0',
            },
            'instructions': McpDocs.instructions,
          });

        case 'notifications/initialized':
        case 'initialized':
        case 'notifications/cancelled':
          // 通知没有 id，不回包
          return null;

        case 'ping':
          return ok(<String, Object?>{});

        case 'tools/list':
          return ok(<String, Object?>{
            'tools': McpTools.all.map((t) => t.describe()).toList(),
          });

        case 'tools/call':
          final params = msg['params'] as Map<String, dynamic>? ?? <String, dynamic>{};
          final name = params['name'] as String? ?? '';
          final args = params['arguments'] as Map<String, dynamic>? ?? <String, dynamic>{};
          final tool = McpTools.find(name);
          if (tool == null) return err(-32602, '没有这个工具：$name');

          try {
            final out = await tool.run(args);
            _log(name, true, tool.summaryOf(args));
            return ok(<String, Object?>{
              'content': <Object?>[
                <String, Object?>{'type': 'text', 'text': out},
              ],
              'isError': false,
            });
          } catch (e) {
            _log(name, false, '$e');
            return ok(<String, Object?>{
              'content': <Object?>[
                <String, Object?>{'type': 'text', 'text': '执行失败：$e'},
              ],
              'isError': true,
            });
          }

        case 'resources/list':
          return ok(<String, Object?>{
            'resources': McpDocs.resources
                .map((r) => <String, Object?>{
                      'uri': r.uri,
                      'name': r.name,
                      'description': r.description,
                      'mimeType': 'text/markdown',
                    })
                .toList(),
          });

        case 'resources/read':
          final params = msg['params'] as Map<String, dynamic>? ?? <String, dynamic>{};
          final uri = params['uri'] as String? ?? '';
          final doc = McpDocs.find(uri);
          if (doc == null) return err(-32602, '没有这个资源：$uri');
          return ok(<String, Object?>{
            'contents': <Object?>[
              <String, Object?>{
                'uri': doc.uri,
                'mimeType': 'text/markdown',
                'text': doc.body,
              },
            ],
          });

        default:
          return err(-32601, '不支持的方法：$method');
      }
    } catch (e) {
      return err(-32603, '$e');
    }
  }

  void _log(String tool, bool ok, String summary) {
    totalCalls++;
    recent.insert(
      0,
      McpCallLog(
        tool: tool,
        ok: ok,
        summary: summary,
        at: DateTime.now(),
      ),
    );
    if (recent.length > 20) recent.removeRange(20, recent.length);
    revision.value++;
  }
}
