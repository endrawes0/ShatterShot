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
mkdir "$work/game/tools"
cp -R tools/level_editor "$work/game/tools/"
cd "$work/game"

check() {
  local marker="$1"
  shift
  if ! timeout 75 "${check_binary:-$godot}" --headless "$@" >"$work/log" 2>&1 ||
     grep -Eq 'ERROR:|WARNING: ObjectDB instances leaked' "$work/log" ||
     ! grep -Fq "$marker" "$work/log"; then
    cat "$work/log" >&2
    exit 1
  fi
  echo "OK  $*"
}

check '' --import
check 'Scene validation OK' --script res://scripts/validate_scenes.gd
check 'Popup tests OK' --fixed-fps 60 --script "$root/tests/popups.gd"
check 'Music tests OK' --script "$root/tests/music.gd"
for suite in gameplay cards encounters level_editor save journey pilot; do
  case "$suite" in
    gameplay) marker="Regression" ;;
    cards) marker="Card" ;;
    encounters) marker="Encounter" ;;
    level_editor) marker="Level editor" ;;
    save) marker="Save" ;;
    journey) marker="Journey" ;;
    pilot) marker="Pilot" ;;
  esac
  XDG_DATA_HOME="$work/user-$suite" check "$marker tests OK" --fixed-fps 60 --script "$root/tests/$suite.gd"
done
check 'Quit requested with a paused run' --script "$root/tests/quit.gd"
check 'Quit requested with a paused run' --script "$root/tests/quit.gd" -- window
# Use a known fixture in the isolated export project, leaving checkout data alone.
mkdir -p data/campaign
cat > data/campaign/act_1_combat_01.cfg <<'EOF'
[board]
pattern_id="grid"
rows=1
cols=1
behavior="plain"
descend=true
roll_speed=false
speed_boost=false
cells={Vector2i(0, 0): {"hp": 37}}
EOF
for preset in Linux Windows macOS; do
  pack="$work/$preset.pck"
  check '' --export-pack "$preset" "$pack"
  check 'Scene validation OK' --main-pack "$pack" --script res://scripts/validate_scenes.gd
  check 'Packed boss OK' --main-pack "$pack" --script "$root/tests/pack.gd"
  if [[ "$preset" == Linux && -x "$root/builds/linux/ShatterShot.x86_64" ]]; then
    check_binary="$root/builds/linux/ShatterShot.x86_64" check 'Popup tests OK' --main-pack "$pack" --fixed-fps 60 --script "$root/tests/popups.gd"
  fi
done
