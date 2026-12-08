#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="h-edit"
DIST_DIR="$ROOT_DIR/dist"
APP_DIR="$DIST_DIR/$APP_NAME.app"
ICNS_PATH="$DIST_DIR/AppIcon.icns"

INSTALL=false
SET_DEFAULT=false
for arg in "$@"; do
  case "$arg" in
    --install) INSTALL=true ;;
    --set-default) SET_DEFAULT=true ;;
  esac
done

cd "$ROOT_DIR"
swift build -c release ${SWIFT_BUILD_FLAGS:-}

BIN_DIR="$(swift build -c release ${SWIFT_BUILD_FLAGS:-} --show-bin-path)"
BIN_PATH="$BIN_DIR/$APP_NAME"

rm -rf "$APP_DIR" "$ICNS_PATH"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources/web"

swift "$ROOT_DIR/scripts/generate_icon.swift" "$ICNS_PATH"

cp "$BIN_PATH" "$APP_DIR/Contents/MacOS/$APP_NAME"
cp "$ROOT_DIR/Resources/Info.plist" "$APP_DIR/Contents/Info.plist"
cp "$ICNS_PATH" "$APP_DIR/Contents/Resources/AppIcon.icns"
cp -R "$ROOT_DIR/Sources/HEdit/Resources/web/" "$APP_DIR/Contents/Resources/web/"
rm -f "$ICNS_PATH"

codesign --force --deep --sign - "$APP_DIR" >/dev/null 2>&1 || true

echo "Built: $APP_DIR"

if [ "$INSTALL" = true ]; then
  TARGET_APP="/Applications/$APP_NAME.app"
  rm -rf "$TARGET_APP"
  cp -R "$APP_DIR" "$TARGET_APP"
  echo "Installed: $TARGET_APP"

  CLI_DIR="$HOME/.local/bin"
  if [ -w "/usr/local/bin" ]; then
    CLI_DIR="/usr/local/bin"
  else
    mkdir -p "$CLI_DIR"
  fi
  cp "$ROOT_DIR/scripts/hedit" "$CLI_DIR/hedit"
  chmod +x "$CLI_DIR/hedit"
  echo "Installed CLI: $CLI_DIR/hedit"

  if [ "$SET_DEFAULT" = true ]; then
    "$CLI_DIR/hedit" --set-default
  fi
fi
