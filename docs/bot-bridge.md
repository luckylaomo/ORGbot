# 机器人侧配置接口

APP 不运行游戏，配置的"下发"依赖机器人在本机/局域网暴露三个只读+写入接口。
这一层刻意做得很薄：**不改变游戏逻辑，只接管"内容从哪来"**。

## 为什么需要这一层

QQ 官方机器人接口只能收发消息，没有"下发游戏配置"的概念。所以：

- 想即时生效 → 需要一个本地 HTTP 接口（本文档）
- 想零改动 → 导出 JSON 手动放进机器人的 `data/packs/`，重启进程

两种方式产出的是**同一份 JSON**，不冲突。

## 接口定义

### `GET /studio/schema`

返回当前支持的格式版本，供 APP 判断是否兼容。

```json
{ "schemaVersion": 1, "gameVersion": "0.2.0", "packs": 3 }
```

### `GET /studio/packs`

列出已安装的包。

```json
{ "packs": [ { "id": "sample.monsters.ember-warden", "version": "1.0.0", "priority": 50 } ] }
```

### `PUT /studio/packs/{id}`

写入一个包。`id` 必须与 body 里 `manifest.id` 一致，否则返回 400。

- 校验通过 → `200`，落盘到 `data/packs/{id}.json`
- 校验失败 → `422`，body 为问题列表，不落盘
- `id` 与路径不符 → `400`

```json
{ "issues": [ { "path": "/monsters/0/stats/hp", "message": "生命至少为 1" } ] }
```

### `POST /studio/packs/{id}/reload`

热重载：重新读取 `data/packs/`，重建内存中的内容表，**不重启进程**。
写操作需要幂等——重复调用结果一致。

```json
{ "reloaded": true, "packs": 3, "entities": 42 }
```

### `DELETE /studio/packs/{id}`

删除包并热重载。返回 `204`。

## 鉴权

所有接口检查请求头 `X-Studio-Token`。机器人侧配置：

```bash
STUDIO_TOKEN=your-random-token
STUDIO_HOST=0.0.0.0   # 默认 127.0.0.1，只在需要局域网访问时才改
STUDIO_PORT=8788
```

三条安全约束，实现时不要放宽：

1. **默认只监听 `127.0.0.1`**。要局域网访问必须显式设置 `STUDIO_HOST`，
   并同时设置 `STUDIO_TOKEN`；没有 token 时拒绝启动监听。
2. **只允许写 `data/packs/*.json`**。路径由 `manifest.id` 经过正则白名单
   校验后拼接，不接受任何用户提供的路径片段。
3. **不提供执行、求值、任意读文件的能力**。配置里的表达式只做白名单解析。

## 实现参考（约 60 行，基于 node:http）

```js
// src/studio/server.js
import http from 'node:http';
import fs from 'node:fs/promises';
import path from 'node:path';

const ID_RE = /^[a-z][a-z0-9_.-]{2,63}$/;

export function startStudio({ port, host, token, packsDir, validate, reload }) {
  if (host !== '127.0.0.1' && !token) {
    throw new Error('监听非本机地址时必须设置 STUDIO_TOKEN');
  }
  const server = http.createServer(async (req, res) => {
    const send = (code, body) => {
      res.writeHead(code, { 'Content-Type': 'application/json' });
      res.end(JSON.stringify(body));
    };
    if (token && req.headers['x-studio-token'] !== token) {
      return send(401, { error: 'unauthorized' });
    }
    const url = new URL(req.url, 'http://localhost');
    const m = url.pathname.match(/^\/studio\/packs\/([^/]+)(\/reload)?$/);

    if (req.method === 'GET' && url.pathname === '/studio/schema') {
      return send(200, { schemaVersion: 1 });
    }
    if (req.method === 'PUT' && m && !m[2]) {
      const id = decodeURIComponent(m[1]);
      if (!ID_RE.test(id)) return send(400, { error: 'bad id' });
      const chunks = [];
      for await (const c of req) chunks.push(c);
      let pack;
      try { pack = JSON.parse(Buffer.concat(chunks).toString('utf8')); }
      catch { return send(400, { error: 'invalid json' }); }
      if (pack?.manifest?.id !== id) return send(400, { error: 'id mismatch' });
      const issues = validate(pack);
      if (issues.length) return send(422, { issues });
      await fs.mkdir(packsDir, { recursive: true });
      await fs.writeFile(path.join(packsDir, `${id}.json`), JSON.stringify(pack, null, 2));
      return send(200, { ok: true });
    }
    if (req.method === 'POST' && m && m[2]) {
      await reload();
      return send(200, { reloaded: true });
    }
    return send(404, { error: 'not found' });
  });
  server.listen(port, host);
  return server;
}
```

## 与游戏内容的合并

启动顺序决定优先级：

1. 读取内置 `data/*.json`（游戏自带内容）
2. 读取 `data/packs/*.json`，按 `manifest.priority` 升序覆盖
3. 同一 id 冲突时保留 priority 高的一方，并记录一条日志

这样社区包可以覆盖内置内容做平衡调整，也能只增不覆盖。

## 未接入这一层时

APP 的「导出 → 复制 JSON」依然完全可用：把内容保存成 `data/packs/xxx.json`
再重启机器人即可。这不影响编辑器、校验、预览、版本历史任何功能。
