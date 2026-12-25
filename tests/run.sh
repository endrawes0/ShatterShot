#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"
godot="$(./start.sh --print-binary)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
export XDG_DATA_HOME="$work/user"
mkdir "$work/game"
cp -R assets data scenes scripts themes project.godot export_presets.cfg "$work/game"
cd "$work/game"

check() {
  local marker="$1"
  shift
  if ! timeout 75 "$godot" --headless "$@" >"$work/log" 2>&1 ||
     grep -Eq 'ERROR:|WARNING: ObjectDB instances leaked' "$work/log" ||
     ! grep -Fq "$marker" "$work/log"; then
    cat "$work/log" >&2
    exit 1
  fi
  echo "OK  $*"
}

check '' --import
check 'Scene validation OK' --script res://scripts/validate_scenes.gd
check 'Regression tests OK' --fixed-fps 60 --script "$root/tests/gameplay.gd"
check 'Quit requested with a paused run' --script "$root/tests/quit.gd"
check 'Quit requested with a paused run' --script "$root/tests/quit.gd" -- window
for preset in Linux Windows macOS; do
  pack="$work/$preset.pck"
  check '' --export-pack "$preset" "$pack"
  check 'Scene validation OK' --main-pack "$pack" --script res://scripts/validate_scenes.gd
  check 'Packed boss OK' --main-pack "$pack" --script "$root/tests/pack.gd"
done
