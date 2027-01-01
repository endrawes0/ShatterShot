# ShatterShot level editor

Launch the editor from the project root with `./level-editor.sh` or `level-editor.cmd`. It runs in its own Godot 4.5.1 process. On Windows, set `GODOT_BIN` to the path of the Godot executable if `godot` is unavailable on PATH.

## Edit a campaign level

Choose the **Act**, room type and **Fight**. The editor opens that campaign board immediately. The heading shows where **Save campaign** writes. Each act has a single boss entry.

Fight numbers count battles across the run, including elite and boss fights. Visiting a shop or resting leaves the count unchanged. For example, the opening board is **Act 1 / Combat / Fight 1**. Editing a combat board leaves the elite board for the same number untouched. Different map routes can lead to the same fight.

Use **Replace layout** to rebuild the selected campaign level from one of the 17 patterns. This resets the board and its rules. **Clear board** keeps the rules and removes all blocks. **Reload from campaign** reads the last saved version.

Change rows and columns and press **Resize board**. Shrinking removes cells outside the new bounds. Undo restores them.

## Copy a level

Click **Copy level** to capture the current board, including unsaved edits. Switch to the destination act, room type and fight, then click **Paste level**. The layout, blocks, board rule, descent and speed setting transfer together. Random rolls use the destination encounter’s probabilities.

Paste is one undoable edit. Click **Save campaign** to write it. **Clear clipboard** cancels the copy without changing the board. Both actions return the button to **Copy level**.

## Edit blocks

- **Select** a block to change it immediately and copy its properties to the brush. Click an empty cell to place a copy.
- **Paint** by dragging across cells. **Erase** or right-drag to remove blocks. Use **Ctrl+Z** to undo a stroke and **Ctrl+Y** or **Ctrl+Shift+Z** to redo it. Use Command on macOS. History resets when you reload or switch fights.
- **Roll traits in campaign** keeps the original random shield, regeneration and curse chances. Editing one of those traits switches the block to fixed settings. Changing HP alone preserves random rolls.
- Set hit points, regeneration per lost ball, curse and shielded sides. A regeneration value of zero disables healing.
- Choose **Fuse** for an exploding block, **Relay** for a reinforcement, or a matching link number for two blocks that share damage. Leave row 2, column 2 empty for the relay. Each level can have one relay and three linked pairs.
- Set **Group** to the same number on a locked core and its guards. Destroying all the guards unlocks that group's cores. Use −1 for an independent block.

## Change board rules

**Descend on ball loss** moves the formation one row per missed ball until it reaches the safe limit above the paddle. Regeneration and reinforcements work independently of descent. **Speed boost** can use the original chance or be forced on or off.

Changing the board rule resets block specials. Fuse, Conduit and Reserves place initial specials on the current blocks. Adjust them individually afterward.

| Rule | Behavior |
| --- | --- |
| Static | No automatic specials |
| Fuse | Explosive blocks damage their neighbors |
| Conduit | Up to three pairs echo damage |
| Crosswind | Rows drift in alternating directions |
| Reserves | A surviving relay calls one guard on the first miss |
| Warden | Rotating shields replace individual shields |
| Leviathan | Moving wings 0 and 1 alternate bottom shields |
| Crown | Two locked cores and their guards share group 0. Guards become explosive, then the cores link |

Crosswind, Leviathan and Crown use the block special slot during play. The status line identifies conflicting settings before saving or testing.

## Save and play

**Save campaign** writes the selected fight directly to `data/campaign/` in the project. Saving it again updates the same file. The game reads it when entering that encounter. Untouched fights use their procedural defaults. Include these files in version control to ship the edits in new exports.

**Run campaign** opens the updated game's main menu. Start or resume a run there to see campaign changes. Previously released binaries lack the campaign reader. **Playtest** launches a single practice fight with your current edits, including unsaved changes.

## Native Windows build and pointer visibility

From a Linux or WSL checkout with Godot 4.5.1 and its export templates installed, run `tools/level_editor/build-windows.sh arm64` for Windows on ARM or `tools/level_editor/build-windows.sh x86_64` for Intel and AMD PCs. The script stages the editor separately so the game keeps its normal startup scene. Copy the executable and its PCK from `builds/level-editor-<architecture>/` into one Windows folder and launch `ShatterShotEditor.exe`. This build runs without a Godot installation on Windows.

WSL builds also create `campaign-root.txt`. Keep it beside the executable to edit the source checkout. It contains the absolute Windows path of the project root. Without this file, the Windows editor and its Run campaign window use `data/campaign/` beside the executable, falling back to packaged levels.

Press **F8** to toggle a high-contrast ring around the mouse pointer. It starts enabled in WSL.
