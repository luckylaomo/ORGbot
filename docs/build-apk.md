# 打包 APK

## 先说结论：不能在手机上打包

Flutter 官方 Linux SDK 只发布 x86_64 包，Android SDK 的 `aapt2` / `zipalign`
也是 x86_64 二进制。在 Android 手机（aarch64）上的 proot 环境里运行
`flutter build apk`，会在 aapt2 阶段报 `cannot execute binary file`。

这不是配置问题，是上游没有这个架构的产物。所以打包必须在 x86_64 环境完成。

## 三种方式，按省事程度排序

### 1. GitHub Actions（推荐，零环境）

仓库已配好 `.github/workflows/ci.yml`，push 即构建。

```bash
git init
git add .
git commit -m "init: changsheng studio"
git remote add origin git@github.com:<你的账号>/changsheng-studio.git
git push -u origin main
```

然后：

1. 打开仓库 **Actions** → 选 `CI` → 等 `构建 Android APK` 变绿
2. 在该次运行底部 **Artifacts** 下载 `changsheng-studio-apk`
3. 解压得到三个 APK，装 `arm64-v8a` 那个

要发正式版：

```bash
git tag v0.1.0
git push origin v0.1.0
```

会自动创建 Release 并附上 APK。

### 2. 自己的电脑

装好 Flutter ≥ 3.27、Android SDK、JDK 17 后：

```bash
git clone <你的仓库>
cd changsheng-studio
./tools/build_apk.sh          # 三种架构分开打包，体积小
./tools/build_apk.sh --fat    # 单个通用包，兼容性最好
```

产物在 `apps/mobile/build/app/outputs/flutter-apk/`。

### 3. 只改代码先看界面

不用打包，直接跑：

```bash
cd apps/mobile
flutter run
```

## 生成的包是什么

- 包名：`com.changsheng.changsheng_studio`
- 体积：split 后每个架构约 8–9 MB；fat 包约 20 MB
- 最低 Android 版本：Flutter 3.27 默认 `minSdk 21`
- 权限：默认只申请 INTERNET（因为要连机器人）；不申请存储、定位、通讯录

## 为什么 android/ 目录不在仓库里

仓库只提交 `lib/` 与 `pubspec.yaml`，`android/` 由构建时
`flutter create --platforms=android` 生成。这样做的好处：

- 仓库里没有 Gradle 二进制、没有图标按钮位图，diff 干净
- 换 Flutter 版本时不会因为旧的 Gradle 配置卡住
- 想改包名/图标时，在本地生成后按需提交覆盖

如果你更希望 `android/` 入库（比如要自定义图标和签名），在本地跑一次
`flutter create --platforms=android --org com.changsheng --project-name changsheng_studio .`
然后把生成的 `android/` 一起提交即可，CI 会自动复用它。

## 签名

CI 产出的是 **debug 签名**的 release 包，能安装、能长期使用，但不能上架
应用商店。自己发布要配置正式签名：

```bash
keytool -genkey -v -keystore ~/studio.jks -keyalg RSA -keysize 2048 \
  -validity 10000 -alias studio
```

然后按 Flutter 官方文档填写 `android/key.properties` 与 `android/app/build.gradle`。
**不要**把 `.jks` 和密码提交到仓库。

## 常见失败

| 现象 | 原因 | 处理 |
|---|---|---|
| `aapt2: cannot execute binary file` | 在 arm64 上构建 | 换 x86_64 机器或走 Actions |
| `No pubspec.yaml` | 工作目录不对 | 必须在 `apps/mobile` 里执行 |
| `Could not resolve path_provider` | 没联网拉包 | 首次 `flutter pub get` 需要网络 |
| `CardTheme` 类型报错 | Flutter 版本过低/过高 | 用 3.27.x，或按提示改成 `CardThemeData` |
| Gradle 下载卡住 | 网络 | 配国内镜像或重试 |
