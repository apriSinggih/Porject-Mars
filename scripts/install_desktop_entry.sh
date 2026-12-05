#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_ID="io.github.aprisinggih.mars"
DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}"
APPS_DIR="$DATA_DIR/applications"
ICONS_DIR="$DATA_DIR/icons/hicolor"

ICON_SVG="$ROOT_DIR/flutter_app/assets/icons/mars_icon.svg"
ICON_PNG="$ROOT_DIR/flutter_app/assets/icons/mars_icon.png"
DESKTOP_TEMPLATE="$ROOT_DIR/flutter_app/linux/${APP_ID}.desktop"

RELEASE_BIN="$ROOT_DIR/flutter_app/build/linux/x64/release/bundle/mars_flutter_app"
DEBUG_BIN="$ROOT_DIR/flutter_app/build/linux/x64/debug/bundle/mars_flutter_app"

if [[ -x "$RELEASE_BIN" ]]; then
  EXEC_PATH="$RELEASE_BIN"
elif [[ -x "$DEBUG_BIN" ]]; then
  EXEC_PATH="$DEBUG_BIN"
else
  EXEC_PATH="mars_flutter_app"
fi

mkdir -p \
  "$APPS_DIR" \
  "$ICONS_DIR/scalable/apps" \
  "$ICONS_DIR/256x256/apps" \
  "$ICONS_DIR/128x128/apps" \
  "$ICONS_DIR/48x48/apps"

if [[ -f "$ICON_SVG" ]]; then
  cp "$ICON_SVG" "$ICONS_DIR/scalable/apps/${APP_ID}.svg"
fi

if [[ -f "$ICON_PNG" ]]; then
  cp "$ICON_PNG" "$ICONS_DIR/256x256/apps/${APP_ID}.png"
  if command -v magick >/dev/null 2>&1; then
    magick "$ICON_PNG" -resize 128x128 "$ICONS_DIR/128x128/apps/${APP_ID}.png"
    magick "$ICON_PNG" -resize 48x48 "$ICONS_DIR/48x48/apps/${APP_ID}.png"
  elif command -v convert >/dev/null 2>&1; then
    convert "$ICON_PNG" -resize 128x128 "$ICONS_DIR/128x128/apps/${APP_ID}.png"
    convert "$ICON_PNG" -resize 48x48 "$ICONS_DIR/48x48/apps/${APP_ID}.png"
  fi
fi

# Ensure hicolor index.theme exists so gtk-update-icon-cache and KDE recognize icons.
if [[ ! -f "$ICONS_DIR/index.theme" && -f "/usr/share/icons/hicolor/index.theme" ]]; then
  cp "/usr/share/icons/hicolor/index.theme" "$ICONS_DIR/index.theme"
fi

DESKTOP_OUT="$APPS_DIR/${APP_ID}.desktop"
sed "s|^Exec=.*|Exec=${EXEC_PATH}|" "$DESKTOP_TEMPLATE" > "$DESKTOP_OUT"
chmod 644 "$DESKTOP_OUT"

if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  gtk-update-icon-cache -f -t "$ICONS_DIR" >/dev/null 2>&1 || true
fi

if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database "$APPS_DIR" >/dev/null 2>&1 || true
fi

if command -v kbuildsycoca6 >/dev/null 2>&1; then
  kbuildsycoca6 --noincremental >/dev/null 2>&1 || true
elif command -v kbuildsycoca5 >/dev/null 2>&1; then
  kbuildsycoca5 --noincremental >/dev/null 2>&1 || true
fi

echo "Installed desktop entry: $DESKTOP_OUT (Exec=$EXEC_PATH)"
echo "Installed icons under: $ICONS_DIR/*/${APP_ID}.*"
