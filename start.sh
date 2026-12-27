#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
windows=false
if [[ "${1:-}" == --windows ]]; then
  shift
  windows=true
  binary="$root/builds/windows/ShatterShot.exe"
  if [[ ! -f "$binary" || ! -f "$root/builds/windows/ShatterShot.pck" ]]; then
    echo "Build the Windows release first. See EXPORTING.md." >&2
    exit 1
  fi
  if [[ ! -x "$binary" ]]; then
    echo "Enable execution in WSL with chmod u+x \"$binary\"" >&2
    exit 1
  fi
elif [[ "${1:-}" == --release ]]; then
  shift
  binary="$root/builds/linux/ShatterShot.x86_64"
  if [[ ! -x "$binary" || ! -f "$root/builds/linux/ShatterShot.pck" ]]; then
    echo "Build the Linux release first. See EXPORTING.md." >&2
    exit 1
  fi
else
  binary="${GODOT_BIN:-}"
  if [[ -z "$binary" ]]; then
    for candidate in "$root/../Godot_v4.5.1" "$root/builds/tools/Godot_v4.5.1" godot; do
      if command -v "$candidate" >/dev/null; then
        binary="$candidate"
        break
      fi
    done
  fi
  if ! binary="$(command -v "$binary")" || [[ ! -x "$binary" ]]; then
    echo "Set GODOT_BIN to an executable Godot 4.5.1 binary." >&2
    exit 1
  fi
  if [[ "$binary" != /* ]]; then binary="$PWD/$binary"; fi
  if [[ "${1:-}" == --print-binary ]]; then
    echo "$binary"
    exit
  fi
  cache="$root/.godot/global_script_class_cache.cfg"
  if [[ " $* " != *" --import "* ]] && {
    [[ ! -e "$cache" ]] || [[ -n "$(find "$root/scripts" "$root/assets" -type f -newer "$cache" -print -quit)" ]]
  }; then
    "$binary" --path "$root" --headless --import
  fi
fi
# Godot consumes these flags before exposing the command line to scripts.
for arg in "$@"; do
  case "$arg" in
    --windowed|--fullscreen|--resolution|-w|-f) export SHATTERSHOT_WINDOW_OVERRIDE=1 ;;
  esac
done
if [[ "$windows" == true ]]; then
  # Forward explicit window flags to App.gd across WSL interop.
  if [[ -n "${SHATTERSHOT_WINDOW_OVERRIDE:-}" ]]; then
    export WSLENV="${WSLENV:+$WSLENV:}SHATTERSHOT_WINDOW_OVERRIDE/w"
  fi
  exec "$binary" "$@"
fi
exec "$root/tools/launch-godot.sh" "$binary" --path "$root" "$@"
