#!/usr/bin/env bash
# Stage the editor as the main scene without changing game exports.
set -euo pipefail
cd "$(dirname "$0")/../.."
arch="${1:-x86_64}"
case "$arch" in
  arm64|x86_64) ;;
  *) echo "Expected arm64 or x86_64" >&2; exit 2 ;;
esac
godot="$(./start.sh --print-binary)"
out="$PWD/builds/level-editor-$arch"
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
mkdir -p "$out" "$stage/tools"
cp -R assets data scenes scripts themes "$stage/"
cp -R tools/level_editor "$stage/tools/"
sed 's|res://scenes/MainMenu.tscn|res://tools/level_editor/Editor.tscn|' project.godot > "$stage/project.godot"
sed -e 's|exclude_filter="tools/\*,tests/\*"|exclude_filter="tests/*"|' \
    -e "s|architecture=\"x86_64\"|architecture=\"$arch\"|" \
    -e 's|application/modify_resources=true|application/modify_resources=false|' \
    export_presets.cfg > "$stage/export_presets.cfg"
"$godot" --headless --path "$stage" --import
"$godot" --headless --path "$stage" --export-release Windows "$out/ShatterShotEditor.exe"
# A locally built WSL editor writes campaign data into this checkout.
if [[ -n "${WSL_DISTRO_NAME:-}" ]]; then
  wslpath -m "$PWD" > "$out/campaign-root.txt"
fi
