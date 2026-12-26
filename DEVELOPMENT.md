# Development

## Requirements
- Godot `4.5.1` (project targets Godot `4.5`).

## Run Locally
- Import `project.godot` in the Godot editor and press Play.
- On Linux or macOS use `./start.sh`. Pass `--windowed` for a window or `--release --windowed` to launch the last Linux build. See [export instructions](EXPORTING.md).
- Use `./start.sh --print-binary` to check the selected editor. Set `GODOT_BIN` to override detection.
- On WSLg, the launcher and windowed MCP player prefer the local XWayland socket and Mesa D3D12 when available. This bypasses the native Wayland startup hang and ignores legacy indirect GL settings for the game process. Try `LIBGL_ALWAYS_SOFTWARE=1 ./start.sh --release --windowed` for software rendering. An explicit `--display-driver` bypasses automatic display selection.

## Main theme

*Afterglow* is a 32-bar lo-fi hip-hop loop in D minor at 80 BPM. The game plays `assets/music/MainMenuTheme.ogg`. The editable score and stereo synthesizer live in `tools/music/`. Only rebuilding the music requires `uv` and FFmpeg with libvorbis.

Edit the melody, chord voicings and accompaniment in `main_theme.py`. Running the following command replaces both `Afterglow.mid` and the game audio.

```sh
uv run tools/music/main_theme.py
```

To audition MIDI edits from a DAW without rewriting the score or game audio, keep the five track names, one tempo on the conductor track, and the full 32-bar loop length. Export a Type 1 MIDI file and render it with the game's instruments.

```sh
uv run tools/music/main_theme.py --from-midi tools/music/Afterglow.mid --output /tmp/preview.ogg
```

The renderer wraps note releases, echoes and room reflections across the loop boundary. Godot handles the fade when changing tracks.

## Verification
Run `tests/run.sh` on Linux with Godot 4.5.1 and GNU `timeout`. The suite copies the game to a temporary project with isolated user data. It imports assets, validates scenes, exercises physics and gameplay, and tests all three desktop packs. It requires no export templates. The route test selects map actions and applies scripted brick damage to cover the three-act progression. The input pilot also plays through actual movement, launches and menu actions. The suite checks card rules, encounters, checkpoint recovery, inventory, HUD forecasts, dense multiball physics and quit paths. Each suite gets isolated user data.

For a longer balance run, use an imported project and a disposable data directory. The pilot prints the three route outcomes and a 48-ball stress summary. The 36,000-tick limit per seed bounds runtime and may interrupt a live run. These fixed-step runs do not measure real-time FPS.

```bash
work="$(mktemp -d)"
XDG_DATA_HOME="$work" "$(./start.sh --print-binary)" --headless --fixed-fps 60 --script tests/pilot.gd -- --extended --seed=12345
```

`EncounterBoard` owns formation rules. `EncounterCompletion` settles room rewards. `Journey` manages workshops, events, relics and inventory. `CardContext` holds encounter effects, and `CardFeedback` and `CombatReadout` provide forecasts. The archive stores a versioned room snapshot and the last 30 results in `user://runs.dat` with temporary and backup files. Practice and the test lab do not checkpoint.

The CI workflow runs the same checks. Run the native builds on each target OS before distribution.

## Inputs
- The paddle uses Godot actions `ui_left` / `ui_right`. `scripts/App.gd` ensures `A` and `D` are bound at runtime; arrow keys work via Godot’s defaults.
- Combat flow uses `ui_accept` (launch volley / launch reserve ball) along with mouse UI for cards and buttons.

## Settings
- Saved settings live at `user://settings.cfg` (see `scripts/App.gd`).

## Play through MCP

The project registers `shattershot` in `.codex/config.toml`. Other stdio clients can run `uv run --script tools/shattershot_mcp.py` from the repository root. The server looks for Godot in `GODOT_BIN`, `../Godot_v4.5.1`, `builds/tools/Godot_v4.5.1`, then `godot` on PATH.

The server starts a headless copy by default. Use `new_run(seed=12345, windowed=true)` to watch the MCP player in a desktop window. Both modes wait between commands. On Linux the server uses the release executable in `builds/linux/` when present and creates a fresh pack for each session. Otherwise it runs with the editor binary. Switching modes or reconnecting loads a fresh copy with isolated progress.

1. Call `new_run(seed=12345)` and pass the Combat action ID to `press`.
2. Use `observe` to inspect the current actions and board. Pass a card's action ID to `press`, then use `press(action="launch")`. Use `press(action="end_turn")` to skip a volley.
3. Use `advance(frames=30, target_x=408)` to steer for half a second, or set `follow_ball=true` to follow a descending ball. The simulation stops early on a phase change.
4. Check `bonus_balls` for balls spawned by broken bricks. The same steering controls work while `post_clear` is true. Catch a bonus ball then to heal, or a regular ball to bank an extra launch. The run reports combat returns in `bonus_returns`, post-clear bonus catches in `bonus_heals` (even at full health), and banked launches in `next_launch_bonus`.
5. Use the latest action IDs for rewards, map routes and shop purchases.

## Project Layout
- `scenes/`: gameplay and UI scenes (`MainMenu`, `Main`, `Shop`, `Settings`, etc.).
- `scripts/`: gameplay logic and managers; `scripts/Main.gd` coordinates the run loop.
- `data/`: balancing and run content (encounters, variant policies, floor plans).
- `themes/`: UI theme resources.
- `assets/`: icons, logo, card art, and audio.
