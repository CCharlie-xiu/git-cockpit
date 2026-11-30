#!/bin/zsh
# 打可分发包：先 ./run.sh 再本脚本；或直接跑本脚本（会先构建）
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

# 构建并生成 .app（不强制 open，避免干扰打包）
SKIP_OPEN=1 ./run.sh || true
# run.sh 总会 open；再确保产物存在
APP="$ROOT/.build/git驾驶舱.app"
if [[ ! -x "$APP/Contents/MacOS/DesktopCockpit" ]]; then
  echo "ERROR: app missing: $APP" >&2
  exit 1
fi

VER=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$APP/Contents/Info.plist" 2>/dev/null || echo "0.0.0")
BUILD=$(/usr/libexec/PlistBuddy -c 'Print CFBundleVersion' "$APP/Contents/Info.plist" 2>/dev/null || echo "0")
DIST="$ROOT/../dist"
STAGE="$ROOT/.build/dist-stage"
NAME="git驾驶舱"
ZIP_NAME="${NAME}-${VER}-${BUILD}.zip"

rm -rf "$STAGE"
mkdir -p "$STAGE" "$DIST"
# 干净拷贝（保留签名与资源）
ditto "$APP" "$STAGE/${NAME}.app"

# 再签一次，避免拷贝后签名松动
codesign --force --deep --sign - \
  --identifier "lab.wuch.DesktopCockpit" \
  "$STAGE/${NAME}.app" >/dev/null

# 导出图标预览（方便确认不是旧图）
if [[ -f "$STAGE/${NAME}.app/Contents/Resources/AppIcon.icns" ]]; then
  sips -s format png \
    "$STAGE/${NAME}.app/Contents/Resources/AppIcon.icns" \
    --out "$DIST/${NAME}-icon-preview.png" >/dev/null 2>&1 || true
fi

# zip（Finder 可解压；保留 macOS 元数据）
OUT="$DIST/$ZIP_NAME"
rm -f "$OUT"
ditto -c -k --keepParent "$STAGE/${NAME}.app" "$OUT"

# 同步一份不带版本号的 latest，方便发链接
cp -f "$OUT" "$DIST/${NAME}-latest.zip"

# 刷新本机 LaunchServices / 图标缓存（尽量）
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
if [[ -x "$LSREGISTER" ]]; then
  "$LSREGISTER" -f -R "$STAGE/${NAME}.app" 2>/dev/null || true
  "$LSREGISTER" -f -R "$APP" 2>/dev/null || true
fi
rm -rf "$HOME/Library/Caches/com.apple.iconservices.store" 2>/dev/null || true
killall Dock 2>/dev/null || true

echo "----"
echo "App : $APP"
echo "Zip : $OUT"
echo "Also: $DIST/${NAME}-latest.zip"
echo "Size: $(du -h "$OUT" | awk '{print $1}')"
echo "Icon preview: $DIST/${NAME}-icon-preview.png"
open "$DIST"
