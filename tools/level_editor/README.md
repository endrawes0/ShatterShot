# ShatterShot level editor

Launch the editor from the project root with `./level-editor.sh` or `level-editor.cmd`. It runs in its own Godot 4.5.1 process. On Windows, set `GODOT_BIN` to the path of the Godot executable if `godot` is unavailable on PATH.

## Start a level

Choose a **Source layout**, act and floor, then click **Load layout**. The game generates the same 17 layouts available in Practice. Combat floors 1–2 use the early template, 3–4 use the middle template and 5 onward use the late template. Selecting a boss layout sets its usual act. Loading again rerolls random attributes. **Clear board** gives you a blank grid with the current rules.

Change rows and columns and press **Resize board**. Shrinking removes cells outside the new bounds. Undo restores them.

## Edit blocks

- **Select** a block to change it immediately and copy its properties to the brush. Click an empty cell to place a copy.
- **Paint** by dragging across cells. **Erase** or right-drag to remove blocks. Undo and Redo work on whole strokes.
- Set hit points, regeneration per lost ball, curse and shielded sides. A regeneration value of zero disables healing.
- Choose **Fuse** for an exploding block, **Relay** for a reinforcement, or a matching link number for two blocks that share damage. Leave row 2, column 2 empty for the relay. Each level can have one relay and three linked pairs.
- Set **Group** to the same number on a locked core and its guards. Destroying all the guards unlocks that group's cores. Use −1 for an independent block.

## Change board rules

Combat, Elite and Boss select the practice room type. **Descend on ball loss** moves the formation one row per missed ball until it reaches the safe limit above the paddle. Regeneration and reinforcements work independently of descent. **Speed boost** changes launch speed.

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

Enter a name and click **Save**. The status line shows the file path. **Saved levels → Open level** restores the exact blocks and rules. Use another name to keep both versions. The editor stores Godot resources under `user://levels/` in ShatterShot's local data directory. Only use trusted project resources.

**Playtest** opens the current board in a separate, silent Practice window. Unsaved edits are included. Close the practice window to return to editing. Saved levels stay separate from campaign selection and the released game's files.

## Native Windows build and pointer visibility

From a Linux or WSL checkout with Godot 4.5.1 and its export templates installed, run `tools/level_editor/build-windows.sh arm64` for Windows on ARM or `tools/level_editor/build-windows.sh x86_64` for Intel and AMD PCs. The script stages the editor separately so the game keeps its normal startup scene. Copy **both** files from `builds/level-editor-<architecture>/` into one Windows folder and launch `ShatterShotEditor.exe`. This build runs without a Godot installation on Windows.

Press **F8** to toggle a high-contrast ring around the mouse pointer. It starts enabled in WSL. The Windows and WSL versions have separate local libraries. Copy trusted level files between their respective `user://levels/` folders to share edits.
