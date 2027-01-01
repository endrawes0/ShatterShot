@echo off
setlocal
pushd "%~dp0"
if not defined GODOT_BIN set "GODOT_BIN=godot"
"%GODOT_BIN%" --headless --import || exit /b 1
"%GODOT_BIN%" --windowed --resolution 1240x780 --audio-driver Dummy res://tools/level_editor/Editor.tscn
popd
