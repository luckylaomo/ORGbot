# 交接文档（HANDOFF）

> 写于 2026-12-21。下一个会话从这里接手即可，不需要重读历史对话。

---

## 一、这个 APP 是什么

**ORG bot** —— 一个跑在 Android 手机上的「机器人插件运行容器」。

它本身**不含任何具体玩法/业务逻辑**。用户装上插件（zip），APP 负责：

1. 解压插件的运行时代码到独立目录
2. 用内置 Node 运行时启动它
3. 管好数据（数据库永不覆盖）
4. 提供管理后台入口
5. **内置 MCP 服务，让电脑上的 AI 直接连过来开发新插件**

设计目标：小白不用懂代码，让 AI 通过 MCP 帮他做出一个机器人插件。

### 技术栈

| 项 | 值 |
|---|---|
| 框架 | Flutter（仅 Android） |
| 包名 | `com.changsheng.orgbot` |
| 显示名 | ORG bot |
| 版本 | `0.2.0+2`（`apps/mobile/pubspec.yaml`） |
| 内置运行时 | Node v24.18.1-pre（`Towartz/nodejs-arm`，arm64） |

### 仓库

| 项 | 值 |
|---|---|
| 远端 | `https://github.com/luckylaomo/ORGbot`（原 `changsheng-studio`，已改名） |
| 本地 | `/sdcard/Download/DSH-Go/changsheng-studio` |
| 分支 | `main` |
| Token | `/root/.ghtok` |
| 最新提交 | `8acd5c5` MCP 通知消息按规范不返回响应体 |

---

## 二、目录与关键文件

```
apps/mobile/lib/
├── data/
│   ├── org/                     插件与机器人
│   │   ├── bot.dart             机器人配置 + BotStore（attachPlugin 在此）
│   │   ├── node_host.dart       ★核心：目录准备、进程启停、.env 写入
│   │   ├── node_runtime.dart    内置 Node 运行时定位
│   │   ├── plugin.dart          插件清单模型（PluginManifest / PluginAdmin）
│   │   ├── plugin_store.dart    插件安装/卸载/打包（writeZip / installFromZip）
│   │   ├── plugin_save.dart     插件自带存档的识别与恢复
│   │   ├── save_backup.dart     备份与导出（backup / exportDb）
│   │   ├── save_importer.dart   从手机选 .db 导入
│   │   ├── zip_reader.dart      纯 Dart 解压
│   │   └── probe.dart           启动预检
│   └── mcp/                     ★内置 MCP 服务
│       ├── mcp_server.dart      HTTP + JSON-RPC 2.0 + ETag/缓存（改造中，见第五节）
│       ├── mcp_tools.dart       15 个工具实现
│       └── mcp_docs.dart        给 AI 看的开发规范（作为 MCP resource 暴露）
└── features/org/
    ├── mcp_page.dart            AI 接入设置页
    ├── settings_page.dart       设置页（含 MCP 入口）
    ├── bot_detail_page.dart     机器人详情（含导入/导出数据）
    ├── plugin_detail_page.dart  插件详情（含自带存档恢复）
    └── plugin_docs_page.dart    内置开发文档
```

### 机器人实例目录结构（重要）

```
<应用支持目录>/bots/<botId>/
└── runtime/                     ← 运行根目录（工作目录）
    ├── src/main.js              程序（从插件复制，可覆盖）
    ├── data/                    数据
    │   ├── *.json               插件配置（只补缺失，不覆盖）
    │   └── *.db                 ★数据库：永不覆盖
    ├── .env                     凭证（每次启动重写）
    └── .org_run.log             运行日志
```

**为什么数据与 .env 必须放在 `runtime/` 下**：运行时的 `config.js` 用
`path.resolve(dirname(import.meta.url), '..')` 算 ROOT，也就是 `runtime/`。
数据和凭证放在机器人根目录会导致运行时找不到（历史 bug，已修）。

---

## 三、已完成的功能

### 1. 插件驱动架构（核心）

- APP 不再内置 `bot.zip` / `bot_juzi.zip`，玩法完全由插件提供
- 插件清单声明运行时：

```json
"runtime": { "entry": "runtime/src/main.js", "node": ">=22.5.0", "db": "orange.db" }
```

- 数据库名由 `NodeHost.dbNameFor(bot)` 从插件声明读取，兜底 `data.db`
- 「玩法本体」选择项已删除，`BotConfig.engine` 字段已移除

### 2. 数据保护

`NodeHost._prepareProject`：

- 复制程序前先记下已有 `.db` 文件名
- 复制程序时跳过所有 `.db`
- 插件配置 json 只补缺失，不覆盖
- 重装判断依据 = `插件id@版本`，插件增删不触发重建

### 3. 关联插件即就绪

`BotStore.attachPlugin` 关联后立刻调 `NodeHost.ensureProjectDir(bot)`，
自动准备运行目录并放入数据。用户不需要手动操作。

### 4. 存档管理

| 功能 | 位置 | 说明 |
|---|---|---|
| 导入数据 | 机器人详情页 | 选 `.db` 导入，需先停止 |
| 导出数据 | 机器人详情页 | 打包到 `Download/DSH-Go/导出/` |
| 覆盖前备份 | 插件页恢复时 | 自动弹框，备份到 `<应用根目录>/org_bot/backup/` |
| 插件自带存档 | 插件页 | 自动应用到关联了该插件的机器人 |

### 5. 管理后台（插件声明驱动）

插件清单里写 `admin` 才显示入口，端口/名称/集合/动作都从插件读：

```json
"admin": {
  "port": 8888, "path": "/", "label": "管理后台",
  "collections": ["players", "inventory"], "actions": ["grant-all"]
}
```

后端接口已通用化为 `/api/admin/*`（在橘子本体的 `src/services/gm.js` 里）。

### 6. 内置 MCP 服务

- 地址：`http://<手机IP>:8765/mcp`
- 协议：JSON-RPC 2.0 over HTTP，无状态
- 鉴权：`Authorization: Bearer <token>`，令牌随机 24 位
- 设置页 → 开发者 → AI 接入（MCP）

**15 个工具**：

| 工具 | 作用 |
|---|---|
| `get_docs` | 读插件开发规范 |
| `list_plugins` | 列已装插件 |
| `create_plugin` | 建插件骨架（含运行时模板） |
| `read_plugin_file` / `write_plugin_file` | 读写插件文件 |
| `list_plugin_files` | 列文件 |
| `validate_plugin` | 校验，中文报错 |
| `package_plugin` | 打包并安装 |
| `list_bots` / `attach_plugin` / `bot_control` / `bot_logs` | 机器人管理 |
| `list_collections` / `read_collection` / `write_collection` | 数据操作 |

**Resources**（AI 连上后直接读规范）：

- `docs://plugin/all` / `manifest` / `runtime` / `admin`

### 7. 构建与签名

- **不能本地构建**：设备 aarch64，Flutter SDK 只有 x86_64 → 必须走 GitHub Actions
- **固定签名**：`apps/mobile/android-signing/orgbot.jks`
  - 别名 `orgbot`，密码 `orgbot2026`
  - CI 里构建后用 `apksigner` 强制重签（只配 gradle 会静默回退 debug 签名）
  - 产物证书：`META-INF/ORGBOT.RSA`
  - 证书 SHA-256：`3D:51:61:F3:C6:58:E6:8E:13:BA:15:2A:D4:99:BF:78:...`
- **应用名与图标**：CI 用正则改 `android:label="ORG bot"`，图标从 `apps/mobile/assets/icon/` 按密度映射

---

## 四、交付物位置

| 文件 | 说明 |
|---|---|
| `/sdcard/Download/DSH-Go/ORGbot-arm64.apk` | 安装包（对应提交 `8acd5c5`） |
| `/sdcard/Download/DSH-Go/插件输出/org.juzi-1.0.0.zip` | 橘子插件（自带运行时 + 26 个玩家存档） |
| `/sdcard/Download/DSH-Go/插件输出/org.changsheng-1.0.0.zip` | 长生渡插件 |

插件用 `node tools/build-plugins.mjs` 重新生成。

---

## 五、★ 中断的改动（必须先处理）

**`apps/mobile/lib/data/mcp/mcp_server.dart` 当前无法编译。**

用户要求「对话多用缓存，提高缓存率」，我在给 MCP 加响应缓存时中断，
只完成了第一步，留下了 44 行未提交的改动（`git status` 显示 `M`）。

### 现状

已加入（可用）：

- `_resultCache`、`cacheHits`、`cacheMisses`、`cacheRate`、`cacheEntries` 字段
- `_cacheGet(key, build)` 方法
- `_etagOf(String)` FNV-1a 摘要方法
- `stop()` 里清缓存

**缺失（导致编译失败）**：

1. **`_Cached` 类没有定义** —— 但第 70、246、254 行都在用
2. `_dispatch` 仍返回 `Future<Map<String, Object?>?>`，没有接入缓存
3. `tools/list`、`resources/list`、`resources/read` 没有走 `_cacheGet`
4. 请求处理没有 `If-None-Match` → 304 逻辑
5. 没有设置 `ETag` / `Cache-Control` 响应头
6. `mcp_page.dart` 没有显示缓存命中率

### 建议的补完方式

```dart
/// 缓存的已编码结果。
class _Cached {
  final String resultJson;
  final String etag;
  const _Cached(this.resultJson, this.etag);
}

/// 一个 JSON-RPC 响应（已编码，避免重复序列化）。
class _RpcReply {
  final String json;
  final String? etag;
  final int maxAge;
  const _RpcReply(this.json, {this.etag, this.maxAge = 0});
}
```

然后把 `_dispatch` 的返回类型改成 `Future<_RpcReply?>`，
三个只读方法改成：

```dart
case 'tools/list':
  final c = _cacheGet('tools/list',
      () => jsonEncode({'tools': McpTools.all.map((t) => t.describe()).toList()}));
  return _RpcReply(
    '{"jsonrpc":"2.0","id":${jsonEncode(id)},"result":${c.resultJson}}',
    etag: c.etag, maxAge: 300);
```

请求处理里加：

```dart
final inm = req.headers.value('if-none-match');
if (reply.etag != null && inm == reply.etag) {
  res.statusCode = 304;
  res.headers.set('ETag', reply.etag!);
  await res.close();
  return;
}
if (reply.etag != null) {
  res.headers.set('ETag', reply.etag!);
  res.headers.set('Cache-Control', 'private, max-age=${reply.maxAge}');
}
```

**如果不想继续这个改造**：`git checkout apps/mobile/lib/data/mcp/mcp_server.dart`
回退到 `8acd5c5` 的可编译状态即可。

---

## 六、还没做的事

### 1. MCP 缓存（进行中，见上）

### 2. 一句话生成插件（用户明确想要）

现在的流程还要用户在 AI 客户端里配 MCP 地址。更进一步：

APP 内放一个输入框 → 用户写「我要做个打卡机器人」→ APP 调已配置的模型
→ 模型通过 MCP 把插件做出来 → 用户点安装。

**完全没开始。** 需要：

- APP 内配置模型 API（key、endpoint、model）
- 一个简易的 tool-use 循环（模型返回 tool_call → APP 执行 → 回填结果）
- 进度界面

### 3. 管理后台页面仍是业务专用

接口层已通用（`/api/admin/collections/:name`），但 `gm-page.html` 的界面
还是按「玩家/物品」写的，没有根据 `admin.collections` 动态生成表单。

要让别的类型插件也能用，需要把页面改成读 `/api/admin/meta` 动态渲染。

### 4. 插件导入导出备份 UI

`PluginStore.backupDirOf(plugin)` 已实现，但插件详情页没有对应按钮。
计划加：导出插件 / 导入备份 / 查看备份列表。

### 5. 开发文档没提 MCP

`plugin_docs_page.dart` 已有运行时、数据保护、通用后台三章，
但没有 MCP 工具与 AI 开发的说明。`mcp_docs.dart` 里有一份，可以复用。

### 6. `BotConfig.engine` 字段残留

代码里已删，但老用户的 `bots.json` 里可能还有 `"engine": "auto"`，
解析时忽略即可，不影响运行。

---

## 七、环境与操作约定

### 硬约束

- 设备 **aarch64**，Flutter SDK 是 **x86_64** → **无法本地构建 APK**，只能推 GitHub Actions
- 每次 bash 调用需 `sandbox_permissions: "danger-full-access"` + 一句中文理由
- 全部中文回复

### 推送（经常失败）

`GnuTLS recv error (-110)` 很常见，用循环重试直到远端 HEAD 匹配：

```bash
export GHT=$(cat /root/.ghtok)
for i in 1 2 3; do
  timeout 200 git -c credential.helper= \
    -c http.extraheader="Authorization: Basic $(printf 'x-access-token:%s' "$GHT" | base64 -w0)" \
    push origin main 2>&1 | tail -1
  s=$(timeout 30 node -e "
const t=process.env.GHT;(async()=>{const r=await fetch('https://api.github.com/repos/luckylaomo/ORGbot/commits/main',{headers:{Authorization:'Bearer '+t,'User-Agent':'s'}});const j=await r.json();console.log(j.sha?.slice(0,7));})()")
  echo "远端=$s"; [ "$s" = "<目标sha>" ] && break; sleep 10
done
```

### 下载产物（经常卡住）

`/tmp/dl3.mjs` 是现成的下载脚本，改 `RUN` 和 `OUT` 两个常量。
下载卡在中间不动时，`pkill -f dl3.mjs` 后删文件重下。

```bash
cd /sdcard/Download/DSH-Go
sed -i "s|<旧runid>|<新runid>|; s|<旧zip>|<新zip>|g" /tmp/dl3.mjs
(nohup node /tmp/dl3.mjs > /tmp/dl.log 2>&1 &)
```

然后解压、改名：

```bash
rm -rf oX && mkdir oX && python3 -c "import zipfile;zipfile.ZipFile('orgX.zip').extractall('oX')"
mv oX/app-release.apk ORGbot-arm64.apk && rm -rf oX orgX.zip
```

### 查看构建失败原因

```bash
timeout 90 node -e "
const t=process.env.GHT;
(async()=>{
 const h={Authorization:'Bearer '+t,'User-Agent':'s'};
 const r=await fetch('https://api.github.com/repos/luckylaomo/ORGbot/actions/runs?per_page=1',{headers:h});
 const j=await r.json();const w=(j.workflow_runs||[])[0];
 console.log(w.head_sha.slice(0,7),w.status+'/'+(w.conclusion||'-'),w.id);
 if(w.conclusion==='failure'){
   const jr=await fetch('https://api.github.com/repos/luckylaomo/ORGbot/actions/runs/'+w.id+'/jobs',{headers:h});
   const jj=await jr.json();const job=(jj.jobs||[]).find(x=>x.conclusion==='failure');
   if(job){const l=await fetch('https://api.github.com/repos/luckylaomo/ORGbot/actions/jobs/'+job.id+'/logs',{headers:h,redirect:'follow'});
     const txt=await l.text();
     console.log(txt.split('\n').filter(x=>/error •|Error:/.test(x)).slice(0,15).join('\n'));}
 }
})()"
```

### 提交前自检

Flutter 本地跑不起来，所以用括号平衡检查兜底：

```bash
python3 -c "
def check(p):
    s=open(p, encoding='utf-8', errors='replace').read()
    d={'(':0,'[':0,'{':0};pairs={')':'(',']':'[','}':'{'}
    i=0;n=len(s);st=None;line=False;blk=False
    while i<n:
        c=s[i];nx=s[i+1] if i+1<n else ''
        if line:
            if c=='\n':line=False
            i+=1;continue
        if blk:
            if c=='*' and nx=='/':blk=False;i+=2;continue
            i+=1;continue
        if st is not None:
            if c=='\\\\':i+=2;continue
            if s.startswith(st,i):i+=len(st);st=None;continue
            i+=1;continue
        if c=='/' and nx=='/':line=True;i+=2;continue
        if c=='/' and nx=='*':blk=True;i+=2;continue
        if c in ('\"',\"'\"):
            st=c*3 if s.startswith(c*3,i) else c
            i+=len(st);continue
        if c in d:d[c]+=1
        elif c in pairs:d[pairs[c]]-=1
        i+=1
    bad=[k for k,v in d.items() if v!=0]
    return ('括号不平衡 '+str(d)) if bad else '正常'
print(check('路径'))
"
```

**注意**：这个检查只能发现括号问题，发现不了类型错误、未定义符号。
上次 `_Cached` 缺失就是漏过去了。改完关键文件最好直接推 CI 编译验证。

---

## 八、踩过的坑（别重复）

| 症状 | 根因 | 已修 |
|---|---|---|
| 启动就覆盖玩家数据 | 重装时 `delete(recursive: true)` 整个目录 | 只删程序，`.db` 永不覆盖 |
| 恢复存档后排行榜还是空的 | `.env` 里写死 `changsheng.db`，与插件库名不符 | 按插件 `runtime.db` 决定 |
| 启动报「缺少 QQ_APP_ID」 | 数据与 `.env` 放在机器人根目录，运行时按 `runtime/` 找 | 全部移进 `runtime/` |
| 每次构建签名都变 | gradle 配置静默回退 debug 签名 | 构建后 `apksigner` 强制重签 |
| 应用名改不掉 | `flutter create` 的 label 随 project-name 变，硬编码匹配失效 | 用正则替换 |
| 图标不生效 | `mipmap-anydpi-v26` 的自适应图标盖住 png | 构建时删掉该目录 |
| 导出功能"加了却没看到" | python 编辑没落盘，但没回头验证就报完成 | 改完立刻 grep 确认 + 看 `git show --stat` |

---

## 九、下一步建议顺序

1. **先修 `mcp_server.dart`**（要么补完缓存，要么回退），让代码能编译
2. 补 MCP 缓存 + 界面显示命中率
3. 插件导入导出备份 UI
4. 开发文档补 MCP 章节
5. 管理后台页面改成按 `collections` 动态渲染
6. 一句话生成插件（最大工程，单独排期）
