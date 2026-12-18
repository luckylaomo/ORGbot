# 让 APP 成为唯一的运行控制面

目标：用户只打开 APP，就能启动、停止、查看状态、看日志、重载配置。
不再需要用户去终端敲 `node src/main.js --bot`，也不需要 shell 守护脚本。

## 一个必须先说清的事实

官方机器人是 **Node.js 程序**。Flutter APP 运行在 Dart VM 里，**无法在同一个
进程内执行 Node 代码**。所以"APP 运行游戏"在工程上有三种落法，差别是
"运行宿放在哪"。

| 方案 | 运行宿主 | 用户体验 | 代价 |
|---|---|---|---|
| **A. 同机 SSH/本地代理**（当前） | 机器人进程跑在同一台设备，由 APP 通过 `127.0.0.1` 控制 | 打开 APP 点"启动"即可，无终端 | 需要机器人侧有 `/studio/runtime/*` |
| **B. 内嵌 Node 运行时** | nodejs-mobile 把 Node 编进 APK，与 APP 同进程组 | 真正的"APP 即游戏"，离线可跑 | 需 NDK 构建 x86_64 产物；包体积 +25MB；插件维护成本 |
| **C. 独立宿主（PC/树莓派）** | 机器人跑在另一台机器 | APP 远程管理 | 需要一台常开设备 |

**当前实现走 A**：它对用户来说已经是"只开 APP"。B 是终局形态，附录给了
接入步骤。

## A 方案需要的接口

机器人侧新增（与 `/studio/packs` 同一个 HTTP 服务）：

### `GET /studio/runtime/status`

```json
{ "state": "running", "pid": 12345, "uptimeSec": 812, "detail": null }
```

`state` 取值：`running` / `starting` / `stopped` / `error`。

### `POST /studio/runtime/start`

启动机器人子进程（幂等：已在运行则直接返回 200）。
必须**用当前进程的用户身份**启动，绝不使用 root 提权。

```json
{ "state": "starting" }
```

### `POST /studio/runtime/stop`

优雅停止：先发 SIGTERM，等待最多 10 秒，超时才 SIGKILL。
只对自己记录过的 PID 操作，**不要按进程名杀**（会误伤）。

### `POST /studio/runtime/restart`

等价于 stop + start，用于"改了代码/配置后重来"。

### `POST /studio/runtime/reload`

只重载配置包，不重启进程（对应 `POST /studio/packs/{id}/reload` 的全局版）。

### `GET /studio/runtime/logs?lines=200`

返回纯文本，最后 N 行。APP 直接显示，不做解析。

## 参考实现（约 70 行）

```js
// src/studio/runtime.js
import { spawn } from 'node:child_process';
import fs from 'node:fs';

export function createRuntimeManager({ projectDir, logFile, nodeBin = process.execPath }) {
  let child = null;
  let startedAt = 0;
  let lastError = null;

  const state = () => {
    if (lastError && !child) return 'error';
    if (!child) return 'stopped';
    return Date.now() - startedAt < 1500 ? 'starting' : 'running';
  };

  function start() {
    if (child && child.exitCode === null) return { state: state() };
    lastError = null;
    const out = fs.openSync(logFile, 'a');
    child = spawn(nodeBin, ['src/main.js', '--bot'], {
      cwd: projectDir,
      stdio: ['ignore', out, out],
      env: process.env,
    });
    startedAt = Date.now();
    child.on('exit', (code) => {
      lastError = code === 0 ? null : `exit ${code}`;
      child = null;
    });
    return { state: state(), pid: child.pid };
  }

  async function stop() {
    if (!child) return { state: 'stopped' };
    const target = child;
    target.kill('SIGTERM');
    const dead = await new Promise((resolve) => {
      const timer = setTimeout(() => resolve(false), 10_000);
      target.on('exit', () => { clearTimeout(timer); resolve(true); });
    });
    if (!dead) target.kill('SIGKILL');
    child = null;
    return { state: 'stopped' };
  }

  return {
    start,
    stop,
    restart: async () => { await stop(); return start(); },
    status: () => ({
      state: state(),
      pid: child?.pid ?? null,
      uptimeSec: child ? Math.floor((Date.now() - startedAt) / 1000) : 0,
      detail: lastError,
    }),
    tail(lines = 200) {
      try {
        const text = fs.readFileSync(logFile, 'utf8');
        return text.split('\n').slice(-lines).join('\n');
      } catch { return ''; }
    },
  };
}
```

挂到现有 HTTP 服务上，并沿用同一个 `X-Studio-Token` 鉴权：

```js
const rt = createRuntimeManager({ projectDir, logFile: 'data/bot.log' });
if (m('POST', '/studio/runtime/start'))   return send(200, rt.start());
if (m('POST', '/studio/runtime/stop'))    return send(200, await rt.stop());
if (m('POST', '/studio/runtime/restart')) return send(200, await rt.restart());
if (m('GET',  '/studio/runtime/status'))  return send(200, rt.status());
if (m('GET',  '/studio/runtime/logs'))    return send(200, rt.tail(200));
```

## 安全边界（不要放宽）

1. **不提供任意命令执行**。只有 start/stop/restart/reload 四个动作，参数固定。
2. **只按自己记录的 PID 操作**，不按名称或端口杀进程。
3. **不 root**。APP 与机器人同用户；需要更高权限时由用户自己操作。
4. 默认只监听 `127.0.0.1`；对外监听必须同时设置 `STUDIO_TOKEN`。

## APP 侧

`lib/features/sync/runtime_controller.dart`：轮询状态、发命令、拉日志。
同步页顶部就是运行控制卡（启动 / 停止 / 重启 / 重载 / 日志）。

## 附录：方案 B（内嵌 Node）的接入步骤

等到需要"完全离线、无任何外部宿主"时再做，步骤是确定的：

1. 用 `nodejs-mobile` 提供的预编译库（Android 已有 aarch64/armv7/x86_64 产物），
   或按 NDK 自行编译。
2. Flutter 侧加一个 channel：`MethodChannel('studio/node')`，方法
   `start(projectPath)` / `stop()` / `log()`。
3. 把机器人源码以 assets 形式打进 APK，首次启动解压到应用私有目录，
   再以 `node.start(nodeProjectPath)` 启动。
4. 端口用 `127.0.0.1` + 随机端口，避免与其他应用冲突；token 在首次启动时随机生成。
5. 注意：Node 版本需 >= 22.5 才有 `node:sqlite`；nodejs-mobile 当前长期停在
   Node 18 分支，**需要确认 `node:sqlite` 可用性**，否则要改回 `sqlite3` 依赖
   或换用 `worker_threads` + WASM 方案。这是接入前必须先验证的一点。

第 5 条是真正的风险点，建议先做一个最小验证再决定是否投入。
