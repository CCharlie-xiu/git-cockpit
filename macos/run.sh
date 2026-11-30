#!/bin/zsh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

ICON_SRC_CANDIDATES=(
  "$ROOT/Sources/DesktopCockpit/Resources/AppIcon-1024.png"
  "/Users/wuch/.grok/agent-host-daemon/projects/Users-wuch-lab-desktop-cockpit-macos/assets/DesktopCockpit-icon-1024.jpg"
)

prepare_icon() {
  local dest_icns="$ROOT/Sources/DesktopCockpit/Resources/AppIcon.icns"
  local work="$ROOT/.build/icon-work"
  local src=""
  for c in "${ICON_SRC_CANDIDATES[@]}"; do
    if [[ -f "$c" ]]; then src="$c"; break; fi
  done
  if [[ -z "$src" ]]; then
    echo "WARN: no icon source found, packing without AppIcon.icns"
    return 0
  fi

  mkdir -p "$work/AppIcon.iconset" "$ROOT/Sources/DesktopCockpit/Resources"
  local master="$work/master-1024.png"
  sips -s format png "$src" --out "$master" >/dev/null
  sips -z 1024 1024 "$master" --out "$master" >/dev/null

  local sizes=(16 32 128 256 512)
  for s in "${sizes[@]}"; do
    sips -z "$s" "$s" "$master" --out "$work/AppIcon.iconset/icon_${s}x${s}.png" >/dev/null
    local dbl=$((s * 2))
    sips -z "$dbl" "$dbl" "$master" --out "$work/AppIcon.iconset/icon_${s}x${s}@2x.png" >/dev/null
  done
  # 1024 仅 @2x（512@2x）
  cp "$master" "$ROOT/Sources/DesktopCockpit/Resources/AppIcon-1024.png"
  iconutil -c icns "$work/AppIcon.iconset" -o "$dest_icns"
  echo "Icon ready: $dest_icns"
}

prepare_icon

swift build -c release
BIN="$ROOT/.build/release/DesktopCockpit"
BUNDLE="$ROOT/.build/release/DesktopCockpit_DesktopCockpit.bundle"
HTML_SRC="$ROOT/Sources/DesktopCockpit/Resources/maplibre-cockpit.html"
ICON_ICNS="$ROOT/Sources/DesktopCockpit/Resources/AppIcon.icns"
APP="$ROOT/.build/git驾驶舱.app"
LEGACY_APP="$ROOT/.build/DesktopCockpit.app"

mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/DesktopCockpit"
cp "$ROOT/Sources/DesktopCockpit/Info.plist" "$APP/Contents/Info.plist"
cp "$HTML_SRC" "$APP/Contents/Resources/maplibre-cockpit.html"
if [[ -f "$ICON_ICNS" ]]; then
  cp "$ICON_ICNS" "$APP/Contents/Resources/AppIcon.icns"
fi

rm -rf "$APP/Contents/MacOS/DesktopCockpit_DesktopCockpit.bundle"
if [[ -d "$BUNDLE" ]]; then
  cp -R "$BUNDLE" "$APP/Contents/MacOS/DesktopCockpit_DesktopCockpit.bundle"
fi

# 清理旧包名，避免 Dock 残留两套
rm -rf "$LEGACY_APP"

codesign --force --deep --sign - \
  --identifier "lab.wuch.DesktopCockpit" \
  "$APP" >/dev/null
codesign -dv "$APP" 2>&1 | grep -E 'Identifier=|Info.plist|Signature=' || true

pkill -f "Contents/MacOS/DesktopCockpit" 2>/dev/null || true

# 刷新图标：改版本号 + 重注册 LaunchServices
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
if [[ -x "$LSREGISTER" ]]; then
  "$LSREGISTER" -f -R "$APP" 2>/dev/null || true
fi

if [[ "${SKIP_OPEN:-0}" != "1" ]]; then
  open "$APP"
  echo "Launched: $APP"
else
  echo "Built: $APP (SKIP_OPEN=1)"
fi
