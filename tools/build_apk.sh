#!/usr/bin/env bash
# 在装有 Flutter 的电脑上一条命令产出 APK。
#
# 前置条件（缺一不可）：
#   · Flutter SDK >= 3.27
#   · Android SDK（含 build-tools 与 platform 34+）
#   · JDK 17
#   · 能访问 pub.dev（首次拉包）
#
# 用法：
#   ./tools/build_apk.sh            构建 split-per-abi 三种架构
#   ./tools/build_apk.sh --fat      构建单个通用包（体积大，兼容所有机型）
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP="$ROOT/apps/mobile"
cd "$APP"

if [[ "$(uname -m)" != "x86_64" && "${ALLOW_NON_X86_64:-0}" != "1" ]]; then
  cat <<'WARN'
警告：当前不是 x86_64 主机。
Flutter 官方 Linux SDK 与 Android build-tools（aapt2/zipalign）只提供 x86_64 产物，
在 arm64 上 flutter build apk 会失败（aapt2: cannot execute binary file）。
真机（Android aarch64）上无法本地打包，请改用 GitHub Actions 或一台 x86_64 电脑。
若确定你的环境已自建 aarch64 工具链，可设 ALLOW_NON_X86_64=1 跳过此检查。
WARN
  exit 1
fi

command -v flutter >/dev/null || { echo "找不到 flutter，请先安装并加入 PATH"; exit 1; }

echo "==> 生成 Android 平台目录（已有则只补缺失部分）"
flutter create --platforms=android --org com.changsheng --project-name changsheng_studio . >/dev/null

echo "==> 拉取依赖"
flutter pub get

echo "==> 静态分析"
flutter analyze --no-fatal-infos --no-fatal-warnings || true

echo "==> 构建"
if [[ "${1:-}" == "--fat" ]]; then
  flutter build apk --release
  echo "产物：build/app/outputs/flutter-apk/app-release.apk"
else
  flutter build apk --release --split-per-abi
  echo "产物："
  ls -1 build/app/outputs/flutter-apk/*.apk
fi
