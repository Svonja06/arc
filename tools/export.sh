#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT_BIN="${GODOT_BIN:-godot}"
PRESETS="$ROOT/export_presets.cfg"
TEMPLATE="$ROOT/export_presets.template.cfg"

if [[ ! -f "$PRESETS" ]]; then
  cp "$TEMPLATE" "$PRESETS"
  echo "Created export_presets.cfg from template."
fi

# Keep local and CI Web exports GitHub Pages-compatible (no SharedArrayBuffer).
if grep -q '^variant/thread_support=' "$PRESETS"; then
  sed -i 's/^variant\/thread_support=.*/variant\/thread_support=false/' "$PRESETS"
else
  echo "variant/thread_support=false" >> "$PRESETS"
fi

mkdir -p "$ROOT/builds/web" "$ROOT/builds/android"

echo "Exporting Web (single-threaded HTML5)..."
"$GODOT_BIN" --headless --path "$ROOT" --export-release "Web" "$ROOT/builds/web/index.html"

echo "Exporting Android APK..."
if "$GODOT_BIN" --headless --path "$ROOT" --export-release "Android" "$ROOT/builds/android/arc.apk"; then
  echo "Android export complete: builds/android/arc.apk"
else
  echo "Android export failed. Install the Android SDK, JDK, and a debug keystore, then retry."
  echo "Web build is still available under builds/web/."
  exit 1
fi

echo "Done."
echo "Web:     builds/web/index.html"
echo "Android: builds/android/arc.apk"
