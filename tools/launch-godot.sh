#!/usr/bin/env bash
# Shared display selection for the game and the MCP player.
set -euo pipefail
binary="$1"
shift
flags=()
if [[ -d /mnt/wslg && "${PULSE_SERVER:-}" == unix:/mnt/wslg/PulseServer &&
      " $* " != *" --headless "* && " $* " != *" --audio-driver "* ]]; then
  # A stale WSLg socket can accept connections but never answer Godot.
  tools_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  probe_log="$(mktemp)"
  if ! timeout -k 1 2 "$binary" --path "$tools_dir/.." --log-file "$probe_log" \
      --display-driver headless --audio-driver PulseAudio --script "$tools_dir/probe_audio.gd" \
      >/dev/null 2>&1; then
    echo "WSLg audio is unavailable. Starting ShatterShot without sound for this session." >&2
    flags+=(--audio-driver Dummy)
  fi
  rm -- "$probe_log"
fi
if [[ -n "${WAYLAND_DISPLAY:-}" && -d /mnt/wslg && " $* " != *" --headless "* && " $* " != *" --display-driver "* ]]; then
  # WSLg's native Wayland EGL probe can block before the first frame.
  # Only use :0 when the socket actually belongs to WSLg.
  if [[ -S /tmp/.X11-unix/X0 && /tmp/.X11-unix/X0 -ef /mnt/wslg/.X11-unix/X0 ]]; then
    export DISPLAY=:0
    unset LIBGL_ALWAYS_INDIRECT
    if [[ -c /dev/dxg && -f /usr/lib/x86_64-linux-gnu/dri/d3d12_dri.so && -z "${LIBGL_ALWAYS_SOFTWARE:-}" ]]; then
      export GALLIUM_DRIVER="${GALLIUM_DRIVER:-d3d12}"
    fi
    flags+=(--display-driver x11)
  else
    flags+=(--display-driver wayland --rendering-driver opengl3_es)
  fi
  if [[ " $* " != *" --rendering-method "* && " $* " != *" --rendering-driver "* ]]; then
    flags+=(--rendering-method gl_compatibility)
  fi
fi
exec "$binary" "${flags[@]}" "$@"
