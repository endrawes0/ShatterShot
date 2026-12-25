#!/usr/bin/env bash
# Shared display selection for the game and the MCP player.
set -euo pipefail
binary="$1"
shift
flags=()
if [[ -d /mnt/wslg && "${PULSE_SERVER:-}" == unix:/mnt/wslg/PulseServer &&
      " $* " != *" --headless "* && " $* " != *" --audio-driver "* ]]; then
  tools_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  # WSLg may accept the short probe, then stall a second client during mixer
  # setup. Hold an advisory lock across exec. Process exit releases it.
  exec {audio_guard}<"$tools_dir/probe_audio.gd"
  if command -v flock >/dev/null && ! flock -n "$audio_guard"; then
    echo "Another ShatterShot window is using WSLg audio. Starting this one without sound." >&2
    flags+=(--audio-driver Dummy)
    exec {audio_guard}<&-
  else
    # A stale socket can accept connections but never answer Godot.
    probe_log="$(mktemp)"
    if ! timeout -k 1 2 "$binary" --path "$tools_dir/.." --log-file "$probe_log" \
        --display-driver headless --audio-driver PulseAudio --script "$tools_dir/probe_audio.gd" \
        >/dev/null 2>&1; then
      echo "WSLg audio is unavailable. Starting ShatterShot without sound for this session." >&2
      flags+=(--audio-driver Dummy)
      exec {audio_guard}<&-
    fi
    rm -- "$probe_log"
  fi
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
