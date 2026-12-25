# Development

## Requirements
- Godot `4.5.1` (project targets Godot `4.5`).

## Run Locally
- Import `project.godot` in the Godot editor and press Play.
- Linux/macOS: `./start.sh` (expects a Godot binary at `../Godot_v4.5.1`; edit `start.sh` if your path differs).

## Inputs
- The paddle uses Godot actions `ui_left` / `ui_right`. `scripts/App.gd` ensures `A` and `D` are bound at runtime; arrow keys work via Godot’s defaults.
- Combat flow uses `ui_accept` (launch volley / launch reserve ball) along with mouse UI for cards and buttons.

## Settings
- Saved settings live at `user://settings.cfg` (see `scripts/App.gd`).

## Play through MCP

The project registers `shattershot` in `.codex/config.toml`. Other stdio clients can run `uv run --script tools/shattershot_mcp.py` from the repository root. The server looks for Godot in `GODOT_BIN`, `../Godot_v4.5.1`, `builds/tools/Godot_v4.5.1`, then `godot` on PATH.

The server starts a headless copy by default. Use `new_run(seed=12345, windowed=true)` to watch the MCP player in a desktop window. Both modes wait between commands. Switching modes or reconnecting loads a fresh copy with isolated progress.

1. Call `new_run(seed=12345)` and pass the Combat action ID to `press`.
2. Use `observe` to inspect the current actions and board. Pass a card's action ID to `press`, then use `press(action="launch")`.
3. Use `advance(frames=30, target_x=408)` to steer for half a second, or set `follow_ball=true` to follow a descending ball. The simulation stops early on a phase change.
4. Check `bonus_balls` for balls spawned by broken bricks. The same steering controls work while `post_clear` is true. Catch a bonus ball then to heal, or a regular ball to bank an extra launch. The run reports combat returns in `bonus_returns`, post-clear bonus catches in `bonus_heals` (even at full health), and banked launches in `next_launch_bonus`.
5. Use the latest action IDs for rewards, map routes and shop purchases.

## Project Layout
- `scenes/`: gameplay and UI scenes (`MainMenu`, `Main`, `Shop`, `Settings`, etc.).
- `scripts/`: gameplay logic and managers; `scripts/Main.gd` coordinates the run loop.
- `data/`: balancing and run content (encounters, variant policies, floor plans).
- `themes/`: UI theme resources.
- `assets/`: icons, logo, card art, and audio.
