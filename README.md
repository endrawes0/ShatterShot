![ShatterShot Logo](assets/ShatterShot-Logo.png)

# ShatterShot Roguelike Deck Builder

## Overview
A single-player Godot project that fuses Breakout-style paddle/ball action with a roguelike deck-builder loop. Play cards to plan each volley, then use the paddle to clear bricks before threat damage wears you down. Choose a path through three acts with shops, treasure, rest stops and boss fights.

## Quick Start
Prereqs: Godot `4.5.1` (the project targets Godot `4.5`).

- Open the project by importing `project.godot` in the Godot editor.
- On Linux or macOS run `./start.sh`. Set `GODOT_BIN` to override detection. Linux players with a local export can use `./start.sh --release --windowed`.
- On WSLg, the launcher checks PulseAudio before opening the game. If the service is unavailable or another ShatterShot window already has audio, the game starts silently and retries on the next launch. An explicit `--audio-driver` overrides this fallback.

### Level editor

Run `./level-editor.sh` on Linux, WSLg or macOS, or `level-editor.cmd` on Windows with Godot 4.5.1 on PATH as `godot` or set in `GODOT_BIN`. The [level editor guide](tools/level_editor/README.md) covers layouts, block tools, board rules and playtesting.

### Controls (Defaults)
- Move paddle: `A/D` or `Left/Right`.
- Precision move: hold `Ctrl` to slow paddle.
- Launch volley / reserve ball: `Space` (Godot `ui_accept`).
- Press `I` to pause and inspect recent stat changes, upgrades and relics.
- Press `Tab` during planning to discard the hand and take threat damage.
- Press `Enter` with no active regular balls to forfeit reserve launches.
- Press `M` to preview the map. Opening a preview or pile pauses the board.
- Back/menu: `Esc` (Godot `ui_cancel`).
- UI: mouse for cards, buttons, and tooltips.

## Development Docs
- Development notes: `DEVELOPMENT.md`
- Exporting and releases: `EXPORTING.md`
- Contributing: `CONTRIBUTING.md`
- Gameplay reference (cards, mods, buffs): `GAMEPLAY.md`

## Architecture
- Godot scenes:
  - `scenes/Main.tscn`: core gameplay scene with Paddle, Bricks container, Walls, and HUD panels.
  - `scenes/Paddle.tscn`, `scenes/Ball.tscn`, `scenes/Brick.tscn`: reusable gameplay actors.
  - `scenes/MainMenu.tscn`, `scenes/Help.tscn`, `scenes/Shop.tscn`: front-end flow and shop layout.
  - `scenes/Settings.tscn`: settings menu (resolution/window mode and gameplay/VFX modifiers).
- Core scripts:
  - `scripts/Main.gd` coordinates rooms and UI. `StateManager` controls phase changes.
  - `scripts/data/RunState.gd` stores run stats and upgrades. A retry creates a fresh instance with the same map seed.
  - `scripts/managers/CombatManager.gd` manages volley bonuses, reserve launches, cooldowns and active balls.
  - `DeckManager` manages card instances in the deck, hand, draw pile and discard pile.
  - `scripts/Ball.gd`: ball physics, launch/bounce behavior, moving contacts, and loss handling.
  - `scripts/Paddle.gd`: horizontal movement, bounds clamping, and dynamic width changes.
  - `scripts/Brick.gd`: brick HP/threat, shields, regen-on-drop, and curse behavior.
- State machine:
  - `MAP -> PLANNING -> VOLLEY -> REWARD/SHOP/REST -> MAP` with a last chance to revive if a lingering bonus ball clears the room after defeat.
  - `PLANNING` is a card-play phase with energy and hand management; `VOLLEY` is the live ball phase.
- Data-driven cards:
  - Card metadata is centralized in `data/balance/cards.tres` with cost, description, and type used for UI styling and effects.
  - Deck lifecycle: draw pile, hand, discard pile, and shuffle-on-empty.

## Gameplay Loop
1. Choose your first combat from the map.
2. In combat, play cards to shape the next volley (damage, extra balls, block, buffs, etc.).
3. Launch the volley; balls collide with bricks and the paddle until they are lost or the board clears.
4. When all regular balls and reserves are spent, or you end the turn, take remaining threat damage minus block.
5. Clear the room, take a reward, and progress deeper into the run.

## Combat Details
- Bricks are spawned in patterns (grid, stagger, pyramid, zigzag, ring) with scaling HP and variant modifiers.
- Threat is the sum of remaining brick HP plus encounter modifiers; taking too much threat ends the run.
- Elites grant relics. Act bosses rotate shields, alternate exposed wings, or link their cores.
- Brick variants:
  - Bright rails block damage from the marked side.
  - A green circular arrow marks a brick that gains HP after a ball drops.
  - A red blade marks a cursed brick. Breaking it adds a Wound to your deck.
  - An amber frame marks a locked core. Clear its cluster to expose the core, shown with cyan brackets.

## Deck and Cards
- Start with a small deck of offensive, defensive, and utility cards.
- Retain unplayed cards and draw up to four more each turn, to a maximum hand of seven.

Full, up-to-date lists for cards, ball mods, and shop buffs live in `GAMEPLAY.md` (sourced from `data/balance/`).

## Progression
- Rewards after combat grant new cards or allow skips.
- Shops sell cards, buffs, and ball mod charges, and allow card removal.
- At a workshop, heal and remove up to five Wounds, upgrade a card, or recycle one.
- Events and optional challenges offer additional ways to earn gold and relics.
- Returning to the map saves your progress. History lets you replay a seed. Win once to unlock Expert.
- After clearing a room, catch rectangular bonus balls to heal up to 25 HP each. Catch regular balls to bank extra launches for the next fight.
- After a lethal turn, a lingering bonus ball can clear the room and revive you with 25 HP.
- Defeat the third boss to win.

## More Detail
See `PROJECT_DESCRIPTION.md` for the same information in a standalone description file.

## License
MIT. See `LICENSE`.
