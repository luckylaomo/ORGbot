/// 给 AI 看的插件开发规范。
///
/// 这些内容通过 MCP 的 resources 暴露，AI 连上后第一件事就能读到，
/// 不需要用户手动复制文档。这是"小白也能上手"的关键。
///
/// 写法要求：面向 AI，直说怎么做，不要修辞。
library;

class McpDoc {
  final String uri;
  final String name;
  final String description;
  final String body;

  const McpDoc({
    required this.uri,
    required this.name,
    required this.description,
    required this.body,
  });
}

class McpDocs {
  static McpDoc? find(String uri) {
    for (final d in resources) {
      if (d.uri == uri) return d;
    }
    // 容错：docs://plugin 也能拿到全部
    if (uri == 'docs://plugin') return resources.first;
    return null;
  }

  /// 握手时返回给客户端的说明。
  static const String instructions = '''
这是 ORG bot 的插件开发服务。你可以通过工具直接创建、修改、打包、安装插件。

推荐流程：
1. 先调 get_docs 读规范（必做，否则容易写错格式）
2. create_plugin 建骨架
3. write_plugin_file 填业务逻辑
4. validate_plugin 检查
5. package_plugin 打包安装
6. 如果用户有机器人，attach_plugin 关联，bot_control 启动，bot_logs 看日志

注意：插件是独立的程序，不是配置。运行时用内置 Node 跑 runtime/src/main.js，
工作目录就是插件根目录，所以 ./data/xxx 能直接读到数据。
''';

  static const List<McpDoc> resources = <McpDoc>[
    McpDoc(
      uri: 'docs://plugin/all',
      name: '插件开发完整规范',
      description: '清单字段、目录结构、运行时约定、数据规则、后台接口',
      body: _all,
    ),
    McpDoc(
      uri: 'docs://plugin/manifest',
      name: '清单字段',
      description: 'org.plugin.json 每个字段的含义',
      body: _manifest,
    ),
    McpDoc(
      uri: 'docs://plugin/runtime',
      name: '运行时约定',
      description: '程序放哪、怎么启动、怎么读数据和凭证',
      body: _runtime,
    ),
    McpDoc(
      uri: 'docs://plugin/admin',
      name: '管理后台',
      description: '后台声明方式与通用数据接口',
      body: _admin,
    ),
  ];

  static const String _manifest = '''
# org.plugin.json

插件根目录必须有这个文件，否则 APP 不认。

## 必填

```json
{
  "orgVersion": 1,
  "id": "mybot",
  "name": "我的机器人",
  "version": "1.0.0"
}
```

- `id`：小写字母开头，只含小写字母/数字/下划线，2-48 位。发布后不要改，改了等于新插件。
- `name`：显示名。
- `version`：语义化版本。升级时改这个，APP 会据此判断要不要更新程序。

## 运行时（有程序就填）

```json
"runtime": {
  "entry": "runtime/src/main.js",
  "node": ">=22.5.0",
  "db": "app.db"
}
```

- `entry`：入口脚本，相对插件根目录。
- `db`：数据库文件名。不填则用 `data.db`。

## 其他

```json
"description": "一句话说明",
"author": "你的名字",
"tags": ["工具"],
"license": "MIT",
"dataDir": "data",
"permissions": ["config:read", "config:write", "message:send"]
```

## 后台（可选）

见 docs://plugin/admin。
''';

  static const String _runtime = '''
# 运行时约定

## 目录

插件包内：

```
org.plugin.json
runtime/
  package.json
  src/main.js      入口
data/
  *.json           数据
```

安装后，APP 把 `runtime/` 整份复制到机器人目录：

```
bots/<机器人>/runtime/
  src/main.js      程序
  data/            数据（.db 永不覆盖）
  .env             凭证（每次启动重写）
  .org_run.log     运行日志
```

## 关键：工作目录

**运行时的工作目录就是 `runtime/`。**

所以程序里：

```js
const ROOT = process.cwd();
const DATA = join(ROOT, 'data');      // 数据
const env  = readFileSync(join(ROOT, '.env'), 'utf8');  // 凭证
```

用相对路径 `./data/xxx` 也能读到。

## 注入的环境变量

APP 会写一份 `.env`：

```
QQ_APP_ID=...
QQ_APP_SECRET=...
RUN_MODE=bot
DB_PATH=./data/app.db
BRIDGE_PORT=...
```

## 数据保护

- 插件包里的 `*.db` 只在目标不存在时复制，已有数据**永不覆盖**
- 插件包里的其他 `data/` 文件只补缺失的，用户改过的不动
- 程序文件在插件版本变化时整体替换

所以升级插件不会丢数据。

## 入口骨架

```js
export function onMessage(text, ctx) {
  // 返回字符串就回复，返回 null 不回复
  return null;
}

export function onStart() {
  console.log('started');
}
```
''';

  static const String _admin = '''
# 管理后台

插件可以自带一个网页后台。声明后，APP 的插件页与机器人页会出现「打开后台」。

## 声明

```json
"admin": {
  "port": 8888,
  "path": "/",
  "label": "管理后台",
  "desc": "一句话说明",
  "collections": ["items", "orders"],
  "actions": ["grant-all"]
}
```

- `port`：监听端口。0 或不填则不显示入口。
- `collections`：你能管哪些数据集合。
- `actions`：你提供哪些批量操作。

## 通用接口

后台不预设业务类型，全部是通用数据操作：

```
GET    /api/admin/meta                    元数据
GET    /api/admin/collections/:name       读集合（?page=&size=&q=&sort=）
GET    /api/admin/collections/:name/:id   读单条
PATCH  /api/admin/collections/:name/:id   改单条
POST   /api/admin/collections/:name       新增
DELETE /api/admin/collections/:name/:id   删除
POST   /api/admin/actions/:name           执行动作
GET    /api/admin/audit                   操作记录
```

## 约定

- 分页从 1 开始，size 由服务端限上限
- 修改走字段白名单，不在白名单的键忽略
- 每次写操作记一条审计（改前改后）
- 默认监听 0.0.0.0，只想本机访问就设 127.0.0.1
''';

  static const String _all = '''
$_manifest

---

$_runtime

---

$_admin

---

# 数据文件

放在 `data/` 下，一个文件一类内容。

顶层结构二选一：

- 列表 `[{"id":"a"},{"id":"b"}]` — 每个元素一条，必须有唯一 `id`
- 对象 `{"key":{...}}` — 适合分组配置

不要嵌套太深，APP 的面板只能编辑一层列表。

# 打包与安装

用工具 `package_plugin` 一步完成打包和安装。

也可以手工：把插件目录压成 zip（清单在根目录），用 APP 的「导入插件」装。

# 常见错误

- 清单 id 用了大写或短横线 → 只能小写字母、数字、下划线
- runtime.entry 指向的文件不存在 → 检查路径
- JSON 末尾多了逗号 → 严格 JSON，不允许尾逗号
- 数据文件 id 重复 → 每个元素要有唯一 id
''';
}
