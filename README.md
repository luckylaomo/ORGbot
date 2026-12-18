# 长生渡 Studio

官方机器人配套的**配置管理 APP**。机器人负责底层运行，APP 负责可视化 DIY：
怪物、活动、装备、功法、技能、道具、掉落，全部用表单配置，不写代码。

```
┌─────────────────┐   导出的同一个 pack.json    ┌──────────────────┐
│  Studio (APP)   │ ─────────────────────────▶ │  官方机器人       │
│  编辑 / 校验     │   PUT /studio/packs/{id}    │  读取 data/packs/ │
│  预览 / 版本     │ ◀───────────────────────── │  热重载           │
└─────────────────┘                             └──────────────────┘
```

导出的 JSON 与手动放进机器人目录的 JSON 完全一致——所以即使不接本地接口，
APP 也照样能用。

## 目录结构

```
changsheng-studio/
├── apps/mobile/              Flutter 客户端
│   └── lib/
│       ├── core/theme.dart   设计令牌（颜色/间距/圆角/动效）
│       ├── data/             数据模型、校验、存储、内置示例
│       ├── features/         按功能分组的页面
│       │   ├── packs/        配置包列表、详情、导入
│       │   ├── monster/      怪物编辑器
│       │   ├── activity/     活动编辑器
│       │   ├── library/      跨包内容库
│       │   ├── preview/      QQ 卡片预览
│       │   ├── sync/         连接与推送
│       │   └── settings/     主题与数据
│       └── widgets/          通用组件
├── packages/schema/          JSON Schema（唯一真相）
├── packages/samples/         示例配置包
├── packages/validator/       零依赖校验 CLI + 测试
├── docs/                     数据格式、机器人接口
└── .github/workflows/ci.yml  校验 + 构建 APK
```

## 运行方式

APP 是**唯一的控制面**：启动、停止、重启、重载配置、看日志，全在 APP 里点，
不需要终端，也不需要系统守护脚本。

```text
┌──────────┐   /studio/runtime/*   ┌────────────┐
│  Studio   │ ────────────────────▶ │ 机器人进程  │
│  启动/停止 │ ◀──────────────────── │ (Node.js)  │
└──────────┘      状态 / 日志        └────────────┘
```

之所以仍然有一个"机器人进程"，是因为官方机器人是 Node.js 程序，Flutter
APP 无法在同一进程内执行它。三种宿主形态（本机代理 / 内嵌 Node / 远程宿主）
以及内嵌方案的接入步骤见 [docs/runtime-in-app.md](docs/runtime-in-app.md)。

## 打包 APK

**手机（aarch64）上无法本地打包**——Flutter 官方 Linux SDK 和 Android
build-tools 只提供 x86_64 产物。请走 GitHub Actions 或一台 x86_64 电脑，
详见 [docs/build-apk.md](docs/build-apk.md)。

仓库已配好 CI：push 后在 Actions 里下载 `changsheng-studio-apk` 即可；
打 `v*` tag 会自动创建 Release 并附上 APK。

## 快速开始

### 只想要 APP

到 Releases 下载 `app-arm64-v8a-release.apk` 安装。打开后：

1. 首页点「导入示例包」→ 选一个内置示例
2. 点进去改数值，右上「预览」看玩家视角的卡片
3. 右上「导出」复制 JSON

### 开发 APP

```bash
cd apps/mobile
flutter pub get
flutter run              # 连真机或模拟器
flutter analyze          # 静态检查
flutter build apk --release --split-per-abi
```

要求 Flutter **3.27+**（用到 `withValues` 与新版 M3 组件）。CI 固定 3.27.3。

### 校验配置包（不需要 Flutter）

```bash
npm test                 # 校验器自测
npm run validate         # 校验 packages/samples/*
node packages/validator/cli.mjs path/to/your.pack.json
```

校验器零依赖，只要有 Node 22+。

## 核心概念

### 配置包（pack）

一份 JSON 就是一个包，包含 `manifest` 和若干内容数组。包可以导出、分享、
提交到 Git。社区分享时把 `pack.json` 发出去即可，别人在 APP 里「导入」就能用。

### 校验

两处实现、同一套规则：

- `packages/validator/cli.mjs`（Node，用于 CI 和命令行）
- `apps/mobile/lib/data/validator.dart`（Dart，用于编辑时即时反馈）

规则一致才能保证"APP 说没问题"等于"机器人能收"。改规则必须同时改两处。

校验覆盖两类问题：

1. **结构**：字段类型、取值范围、id 格式、必填项、未知字段
2. **跨引用**：技能/物品是否存在、id 是否跨类别重复、剧情 `next` 是否指向
   真实节点、掉落 `min > max`

一次报全部问题，不用改一轮跑一轮。

### 预览

不连机器人也能看效果：把配置渲染成 QQ 聊天气泡样式的卡片，带血条、意图、
掉落期望。用来在保存前判断数值和文案是否合理。

### 版本历史

每次保存写一份快照（同一分钟去重），最多保留 30 份，可一键恢复。
恢复本身也是一次保存，所以恢复后还能再退回去。

## 设计取向

- **先有数据契约，再有界面。** schema 是唯一真相，UI 是它的投影。
- **不隐藏复杂度，但分层暴露。** 常用字段默认展开，高级字段（缩放、扩展
  字段、条件表达式）折叠起来。
- **错误就地显示。** 表单字段下方红字，不弹窗打断输入。
- **动效克制。** 页面 200ms、弹窗 180ms、按压 120ms，不做视差和背景动画。
- **深色优先。** 深色用墨色而非纯黑，浅色用灰白而非纯白，避免刺眼。

## 已知边界

- 装备 / 功法 / 技能 / 道具的**独立编辑页尚未实现**，目前可读可导入可导出、
  可在内容库查看；怪物编辑器已完整支持这些类型的引用。
- 社区包的模板市场尚未实现，当前分享方式是交换 JSON 文件。
- 机器人侧 `/studio/*` 接口是**参考实现**，需按你的机器人项目结构接入。
- `android/` 平台目录不入库，由构建时 `flutter create` 生成；要自定义图标或
  签名时本地生成后按需提交。

## 许可

MIT，见 [LICENSE](LICENSE)。
