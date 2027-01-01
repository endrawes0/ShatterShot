#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
exec ./start.sh --windowed --resolution 1240x780 --audio-driver Dummy res://tools/level_editor/Editor.tscn "$@"
