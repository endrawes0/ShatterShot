# Development

## Requirements
- Godot `4.5.1` (project targets Godot `4.5`).

## Run Locally
- Import `project.godot` in the Godot editor and press Play.
- On Linux or macOS use `./start.sh`. Pass `--windowed` for a window or `--release --windowed` to launch the last Linux build. See [export instructions](EXPORTING.md).
- Use `./start.sh --print-binary` to check the selected editor. Set `GODOT_BIN` to override detection.
- If audio slows down or cuts out on WSLg, use `./start.sh --windows --windowed` to run the [Windows export](EXPORTING.md) with native Windows audio. Windows has its own saves and settings. Your Linux run stays on Linux.
- On WSLg, the launcher and windowed MCP player prefer the local XWayland socket and Mesa D3D12 when available. This bypasses the native Wayland startup hang and ignores legacy indirect GL settings for the game process. Try `LIBGL_ALWAYS_SOFTWARE=1 ./start.sh --release --windowed` for software rendering. An explicit `--display-driver` bypasses automatic display selection.

## Soundtrack

The game reads `data/music.tres` and the rendered loops in `assets/music/`. The original scores, editable Type 1 MIDI files and virtual instruments live in `tools/music/`. Only rebuilding music requires `uv` and FFmpeg with libvorbis.

| Game state | Track selector | Piece | BPM |
| --- | --- | --- | --- |
| Menu | `menu` | Afterglow | 80 |
| Map and card rewards | `map` | Waypoints | 80 |
| Planning and volley | `planning`, `combat` | Sightlines / Backspin | 120 |
| Elite | `elite_planning`, `elite` | Crosscurrent Still / Crosscurrent | 112 |
| Warden | `boss1_planning`, `boss1` | Iron Circuit Still / Iron Circuit | 104 |
| Leviathan | `boss2_planning`, `boss2` | Undertow Still / Undertow | 84 |
| Crown | `boss3_planning`, `boss3` | Twin Suns Still / Twin Suns | 128 |
| Shop | `shop` | Pocket Change | 96 |
| Rest, events and challenges | `rest` | Blue Hour | 72 |
| Victory | `victory` | First Light | 100 |
| Defeat | `defeat` | Last Ember | 64 |

Each fight has two arrangements with matching tempos, harmony and loop lengths. Launching and returning to planning crossfade at the current playhead. Keep both arrangements aligned when changing the score. Defining bars in `combat.py` or `encounters.py` supplies the harmonic timeline for both versions. The renderer wraps releases, echoes and room reflections across the loop boundary.

Use a selector to replace one MIDI and its game audio. The default is `menu`. Use `--track all` to rebuild the entire score.

```sh
uv run tools/music/main_theme.py --track shop
```

To audition edits from a DAW, keep the instrument track names, one tempo on the conductor track and the full loop length. Use both options below to preserve the original MIDI and game audio.

```sh
uv run tools/music/main_theme.py --track shop --from-midi tools/music/PocketChange.mid --output /tmp/preview.ogg
```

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
