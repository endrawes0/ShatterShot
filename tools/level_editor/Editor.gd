extends ColorRect

const Level = preload("Level.gd")
const Campaign = preload("res://scripts/data/Campaign.gd")
const Grid = preload("Grid.gd")
const MINT: Color = Color("75f5cf")
const MUTED: Color = Color("a1bbcf")
const EXPAND: int = Control.SIZE_EXPAND_FILL

var manager: EncounterManager = EncounterManager.new()
var level: EncounterConfig
var grid: Grid
var history: Array[EncounterConfig] = []
var future: Array[EncounterConfig] = []
var brush: Dictionary = {"hp": 1}
var saved_board: EncounterConfig
var dirty: bool = false
var stroke_recorded: bool = false
var source: OptionButton
var target: Label
var random_traits: CheckBox
var restoring: bool = false
var act: SpinBox
var level_floor: SpinBox
var rows: SpinBox
var cols: SpinBox
var rule: OptionButton
var mode: OptionButton
var kind: OptionButton
var drop: CheckBox
var boost: OptionButton
var hp: SpinBox
var group: SpinBox
var regen: SpinBox
var cursed: CheckBox
var core: CheckBox
var badge: OptionButton
var shields: Dictionary = {}
var summary: Label
var location: Label
var status: Label
var undo: Button
var redo: Button
var clipboard: EncounterConfig
var copy_paste: Button
var clear_clipboard: Button
var clipboard_source: Label
var dialog: ConfirmationDialog
var pending: Callable

func _ready() -> void:
	add_child(manager)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() == 1 and args[0] == "campaign":
		get_tree().change_scene_to_file.call_deferred("res://scenes/MainMenu.tscn")
		return
	if args.size() == 2 and args[0] == "preview":
		hide()
		_preview.call_deferred(args[1])
		return
	get_window().title = "ShatterShot  /  Campaign Editor"
	get_window().mode = Window.MODE_WINDOWED
	get_window().content_scale_size = Vector2i(1240, 780)
	if DisplayServer.get_name() != "headless":
		var usable: Rect2i = DisplayServer.screen_get_usable_rect(get_window().current_screen)
		get_window().size = Vector2i(1240, 780).min(usable.size - Vector2i(40, 80))
		get_window().move_to_center()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_window().min_size = Vector2i(930, 585)
	get_window().close_requested.disconnect(App.request_quit)
	get_window().close_requested.connect(func() -> void: _confirm_close())
	grid = Grid.new()
	dialog = ConfirmationDialog.new()
	add_child(dialog)
	dialog.confirmed.connect(func() -> void: pending.call())
	manager.load_configs_from_dir(GameRun.ENCOUNTER_CONFIG_DIR)
	manager.rng.randomize()
	_build_ui()
	var overlay: CanvasLayer = CanvasLayer.new()
	overlay.layer = 1025
	add_child(overlay)
	overlay.add_child(preload("Pointer.gd").new())
	_open_campaign()

func _preview(path: String) -> void:
	var board: EncounterConfig = load(path)
	if board == null or Campaign.validate(board) != "":
		push_error("Cannot preview this level")
		get_tree().quit(1)
		return
	if path.begins_with("user://preview_") and path.get_base_dir() == "user://":
		DirAccess.remove_absolute(path)
	get_window().title = "ShatterShot  /  Playtest"
	App.start_practice(board.encounter_kind, board.act, board.pattern_id, board.level_floor, board)

func _confirm_close() -> void:
	if dirty:
		_confirm("Discard unsaved edits and close?", App.request_quit)
	else:
		App.request_quit()

func _confirm(message: String, action: Callable) -> void:
	dialog.dialog_text = message
	pending = action
	dialog.popup_centered()

func _row(parent: Control) -> HBoxContainer:
	var box: HBoxContainer = HBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	parent.add_child(box)
	return box

func _panel(parent: Control) -> VBoxContainer:
	var panel: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color("0e2434")
	style.set_corner_radius_all(9)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	return box

func _label(parent: Control, caption: String, tint: Color = MUTED, size_px: int = 14) -> Label:
	var label: Label = Label.new()
	label.text = caption
	label.add_theme_color_override("font_color", tint)
	label.add_theme_font_size_override("font_size", size_px)
	parent.add_child(label)
	return label

func _button(parent: Control, caption: String, action: Callable) -> Button:
	var button: Button = Button.new()
	button.text = caption
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _choice(parent: Control, items: Array) -> OptionButton:
	var field: OptionButton = OptionButton.new()
	for item: String in items:
		field.add_item(item)
	parent.add_child(field)
	return field

func _number(parent: Control, caption: String, low: int, high: int) -> SpinBox:
	var line: HBoxContainer = _row(parent)
	_label(line, caption).size_flags_horizontal = EXPAND
	var spin: SpinBox = SpinBox.new()
	spin.min_value = low
	spin.max_value = high
	spin.custom_minimum_size.x = 94
	line.add_child(spin)
	return spin

func _check(parent: Control, caption: String) -> CheckBox:
	var check: CheckBox = CheckBox.new()
	check.text = caption
	parent.add_child(check)
	return check

func _build_ui() -> void:
	var stack: VBoxContainer = VBoxContainer.new()
	add_child(stack)
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 20)
	stack.add_theme_constant_override("separation", 14)
	var bar: HBoxContainer = _row(stack)
	_label(bar, "SHATTERSHOT", MINT, 22)
	_label(bar, " /  Level editor", Color.WHITE, 20).size_flags_horizontal = EXPAND
	undo = _button(bar, "Undo", _undo)
	redo = _button(bar, "Redo", _redo)
	var modifier: String = "Cmd" if OS.has_feature("macos") else "Ctrl"
	undo.tooltip_text = modifier + "+Z"
	redo.tooltip_text = modifier + "+Y or " + modifier + "+Shift+Z"
	target = _label(bar, "", MINT, 15)
	_button(bar, "Save campaign", _save)
	_button(bar, "Run campaign", _run_campaign)
	_button(bar, "Playtest", _play).modulate = MINT
	var body: HBoxContainer = _row(stack)
	body.size_flags_vertical = EXPAND
	var left: VBoxContainer = _panel(body)
	left.custom_minimum_size.x = 214
	_label(left, "CAMPAIGN LEVEL", MINT)
	act = _number(left, "Act", 1, 3)
	kind = _choice(left, ["Combat", "Elite", "Boss"])
	level_floor = _number(left, "Fight", 1, 6)
	level_floor.tooltip_text = "Fight number across the run, including elite and boss fights."
	act.value_changed.connect(_open_campaign)
	kind.item_selected.connect(_open_campaign)
	level_floor.value_changed.connect(_open_campaign)
	_button(left, "Reload from campaign", _open_campaign)
	_label(left, "LAYOUT", MINT)
	var patterns: Array = manager.pattern_registry._patterns.keys()
	source = _choice(left, patterns.map(func(key: String) -> String: return key.capitalize()))
	_button(left, "Replace layout", _generate)
	_label(left, "BOARD", MINT)
	rule = _choice(left, Campaign.RULES.values())
	drop = _check(left, "Descend on ball loss")
	boost = _choice(left, ["Speed boost · Random", "Speed boost · Off", "Speed boost · On"])
	rows = _number(left, "Rows", 1, 10)
	cols = _number(left, "Columns", 1, 12)
	_button(left, "Resize board", _resize_board)
	rule.item_selected.connect(_change_rule)
	drop.toggled.connect(func(value: bool) -> void:
		_record()
		level.descend = value
		_refresh()
	)
	boost.item_selected.connect(func(index: int) -> void:
		_record()
		level.roll_speed = index == 0
		level.speed_boost = index == 2
		_refresh()
	)
	var center: VBoxContainer = _panel(body)
	center.get_parent().size_flags_horizontal = EXPAND
	var toolbar: HBoxContainer = _row(center)
	mode = _choice(toolbar, ["Select", "Paint", "Erase"])
	_label(toolbar, "Right-click to erase   ·   F8 cursor").size_flags_horizontal = EXPAND
	_button(toolbar, "Clear board", _clear)
	var transfers: HBoxContainer = _row(center)
	copy_paste = _button(transfers, "Copy level", _copy_or_paste)
	clear_clipboard = _button(transfers, "Clear clipboard", _clear_clipboard)
	clipboard_source = _label(transfers, "", MINT)
	_clear_clipboard()
	grid.size_flags_vertical = EXPAND
	center.add_child(grid)
	grid.touched.connect(_touch)
	summary = _label(center, "", Color.WHITE, 16)
	_label(center, "F  Fuse     L  Link     R  Relay     C  Curse     +  Regen     K  Core")
	_label(center, "White edges show shields. Red blocks are locked cores.")
	var right: VBoxContainer = _panel(body)
	right.custom_minimum_size.x = 215
	location = _label(right, "BLOCK BRUSH", MINT)
	hp = _number(right, "Hit points", 1, 999)
	random_traits = _check(right, "Roll traits in campaign")
	random_traits.toggled.connect(_edit_block)
	regen = _number(right, "Regen per loss", 0, 99)
	cursed = _check(right, "Cursed")
	_label(right, "SPECIAL", MINT)
	badge = _choice(right, ["None", "Fuse", "Relay", "Link 1", "Link 2", "Link 3"])
	_label(right, "SHIELDED SIDES", MINT)
	var pairs: GridContainer = GridContainer.new()
	pairs.columns = 2
	right.add_child(pairs)
	for side: String in Campaign.SIDES:
		shields[side] = _check(pairs, side.capitalize())
		shields[side].toggled.connect(_fix_traits)
	_label(right, "ARMOR", MINT)
	core = _check(right, "Locked core")
	group = _number(right, "Group", -1, 99)
	_label(right, "−1 means no group. Guards\nunlock cores in their group.")
	_button(right, "Remove selected", _remove)
	_label(right, "Select a block to edit it.\nClick an empty cell to place.\nDrag in Paint or Erase mode.")
	regen.value_changed.connect(_fix_traits)
	cursed.toggled.connect(_fix_traits)
	for field: SpinBox in [hp, group]:
		field.value_changed.connect(_edit_block)
	core.toggled.connect(_edit_block)
	badge.item_selected.connect(_edit_block)
	status = _label(stack, "", Color.WHITE)
	status.clip_text = true

func _shortcut_input(event: InputEvent) -> void:
	if level == null or dialog.visible or not event is InputEventKey:
		return
	if not event.pressed or event.echo or event.alt_pressed or not event.is_command_or_control_pressed():
		return
	if event.keycode == KEY_Z and not event.shift_pressed:
		_undo()
	elif event.keycode == KEY_Y or (event.keycode == KEY_Z and event.shift_pressed):
		_redo()
	else:
		return
	get_viewport().set_input_as_handled()

func _record() -> void:
	if level != null:
		history.append(level.duplicate(true))
		if history.size() > 80:
			history.pop_front()
	future.clear()
	dirty = true

func _undo() -> void:
	if not history.is_empty():
		future.append(level.duplicate(true))
		_restore(history.pop_back())

func _redo() -> void:
	if not future.is_empty():
		history.append(level.duplicate(true))
		_restore(future.pop_back())

func _restore(board: EncounterConfig) -> void:
	level = board
	grid.dragging = false
	brush = {"hp": 1}
	grid.selected = Grid.NONE
	dirty = level.speed_boost != saved_board.speed_boost
	for field: String in Campaign.FIELDS:
		if level.get(field) != saved_board.get(field):
			dirty = true
			break
	rows.value = level.rows
	cols.value = level.cols
	_select_target(level.act, level.level_floor, level.encounter_kind)
	source.selected = manager.pattern_registry._patterns.keys().find(level.pattern_id)
	_refresh()

func _select_target(number: int, fight: int, room: String) -> void:
	restoring = true
	act.value = number
	kind.selected = ["combat", "elite", "boss"].find(room)
	_limits()
	level_floor.value = fight
	restoring = false

func _limits() -> void:
	var plan: FloorPlanGeneratorConfig = load(GameRun.FLOOR_PLAN_GENERATOR_CONFIG_PATH)
	var maximum: int = 0
	for i: int in int(act.value):
		maximum += int(plan.acts[i].floors) + 2 # Opening fight, map rows and boss
	level_floor.get_parent().visible = kind.selected != 2
	level_floor.max_value = maximum if kind.selected == 2 else maximum - 1
	level_floor.min_value = maximum if kind.selected == 2 else 2 * (int(act.value) - 1) + 1 + kind.selected

func _open_campaign(_index: Variant = null) -> void:
	if restoring: return
	restoring = true
	_limits()
	restoring = false
	var room: String = kind.get_item_text(kind.selected).to_lower()
	var load_target: Callable = _load_target.bind(int(act.value), int(level_floor.value), room)
	if dirty:
		_select_target(level.act, level.level_floor, level.encounter_kind)
		_confirm("Discard unsaved edits to %s?" % target.text, load_target)
	else:
		load_target.call()

func _load_target(number: int, fight: int, room: String) -> void:
	history.clear()
	future.clear()
	saved_board = Level.open_campaign(manager, number, fight, room)
	_restore(saved_board.duplicate(true))

func _clear_clipboard() -> void:
	clipboard = null
	copy_paste.text = "Copy level"
	clear_clipboard.disabled = true
	clipboard_source.text = ""

func _copy_or_paste() -> void:
	if clipboard == null:
		clipboard = level.duplicate(true)
		copy_paste.text = "Paste level"
		clear_clipboard.disabled = false
		clipboard_source.text = "From   " + target.text
		return
	_record()
	Campaign.apply_layout(level, clipboard)
	_clear_clipboard()
	_restore(level)

func _generate() -> void:
	var pattern: String = manager.pattern_registry._patterns.keys()[source.selected]
	_record()
	_restore(Level.open_campaign(manager, level.act, level.level_floor, level.encounter_kind, pattern))

func _change_rule(index: int) -> void:
	_record()
	Level.set_rule(level, Campaign.RULES.keys()[index])
	_refresh()

func _clear() -> void:
	if level.cells.is_empty(): return
	_record()
	level.cells.clear()
	grid.selected = Grid.NONE
	_refresh()

func _resize_board() -> void:
	if level.rows == int(rows.value) and level.cols == int(cols.value): return
	_record()
	level.rows = int(rows.value)
	level.cols = int(cols.value)
	for cell: Vector2i in level.cells.keys():
		if cell.x >= level.rows or cell.y >= level.cols:
			level.cells.erase(cell)
	grid.selected = Grid.NONE
	_refresh()

func _remove() -> void:
	if grid.selected != Grid.NONE:
		_touch(grid.selected, true, true)

func _touch(cell: Vector2i, erase: bool, first: bool) -> void:
	if first:
		stroke_recorded = false
	elif mode.selected == 0 and not erase:
		return
	var removing: bool = erase or mode.selected == 2
	var exists: bool = level.cells.has(cell)
	if removing and not exists:
		return
	if removing or not exists or (mode.selected == 1 and level.cells[cell] != brush):
		if not stroke_recorded:
			_record()
			stroke_recorded = true
		if removing:
			level.cells.erase(cell)
		else:
			level.cells[cell] = brush.duplicate(true)
	grid.selected = Grid.NONE if removing else cell
	if not removing:
		brush = level.cells[cell].duplicate(true)
	_refresh()

func _fix_traits(value: Variant) -> void:
	random_traits.set_pressed_no_signal(false)
	_edit_block(value)

func _edit_block(_value: Variant) -> void:
	var sides: Array[String] = []
	for side: String in shields:
		if shields[side].button_pressed:
			sides.append(side)
	brush = {
		"roll_variants": random_traits.button_pressed, "hp": int(hp.value), "regen_on_drop": regen.value > 0, "regen_amount": int(regen.value),
		"is_cursed": cursed.button_pressed, "shielded_sides": sides,
		"core_cluster_id": int(group.value), "is_armor_core": core.button_pressed,
		"core_locked": core.button_pressed, "badge": Campaign.BADGES[badge.selected]
	}
	if random_traits.button_pressed:
		for field: String in ["regen_on_drop", "regen_amount", "is_cursed", "shielded_sides"]:
			brush.erase(field)
	if grid.selected != Grid.NONE:
		_record()
		level.cells[grid.selected] = brush.duplicate(true)
	_refresh()

func _refresh() -> void:
	grid.config = level
	grid.queue_redraw()
	undo.disabled = history.is_empty()
	redo.disabled = future.is_empty()
	rule.selected = Campaign.RULES.keys().find(level.behavior)
	kind.selected = ["combat", "elite", "boss"].find(level.encounter_kind)
	drop.set_pressed_no_signal(level.descend)
	boost.selected = 0 if level.roll_speed else (2 if level.speed_boost else 1)
	random_traits.set_pressed_no_signal(brush.get("roll_variants", false))
	target.text = "Act %d  /  %s" % [level.act, level.encounter_kind.capitalize()]
	if not level.is_boss:
		target.text += "  /  Fight %d" % level.level_floor
	var cell: Vector2i = grid.selected
	location.text = "BLOCK BRUSH" if cell == Grid.NONE else "ROW %d   /   COLUMN %d" % [cell.x + 1, cell.y + 1]
	hp.set_value_no_signal(brush.hp)
	regen.set_value_no_signal(brush.get("regen_amount", 1) if brush.get("regen_on_drop", false) else 0)
	group.set_value_no_signal(brush.get("core_cluster_id", -1))
	core.set_pressed_no_signal(brush.get("is_armor_core", false))
	cursed.set_pressed_no_signal(brush.get("is_cursed", false))
	badge.selected = Campaign.BADGES.find(brush.get("badge", ""))
	for side: String in shields:
		shields[side].set_pressed_no_signal(side in brush.get("shielded_sides", []))
		shields[side].disabled = level.behavior in ["boss_act1", "boss_act2"]
	var total: int = 0
	for block: Dictionary in level.cells.values():
		total += block.hp
	summary.text = "%s      •      %d blocks      •      %d HP" % [level.pattern_id.capitalize(), level.cells.size(), total]
	var issue: String = Campaign.validate(level)
	_message(issue if issue != "" else "Ready   /   " + level.pattern_id.capitalize(), issue != "")

func _message(message: String, warning: bool = false) -> void:
	status.text = message
	status.modulate = Color("ffb974") if warning else MINT
	get_window().title = "ShatterShot  /  Campaign Editor" + ("  *" if dirty else "")

func _valid() -> bool:
	var issue: String = Campaign.validate(level)
	if issue != "":
		_message(issue, true)
	return issue == ""

func _save() -> void:
	if not _valid(): return
	var error: Error = Campaign.write(level, manager.campaign_directory)
	if error != OK:
		_message("Campaign save failed: " + error_string(error), true)
		return
	saved_board = level.duplicate(true)
	dirty = false
	_message("Saved campaign   /   " + manager.campaign_directory.path_join(Campaign.key(level)))

func _run_campaign() -> void:
	if dirty:
		_confirm("Save this campaign level before launching?", func() -> void:
			_save()
			if not dirty: _launch(["campaign"])
		)
	else:
		_launch(["campaign"])

func _play() -> void:
	if not _valid(): return
	var path: String = "user://preview_%d_%d.tres" % [OS.get_process_id(), Time.get_ticks_usec()]
	var preview: EncounterConfig = level.duplicate(true)
	if preview.roll_speed:
		preview.speed_boost = manager.rng.randf() < preview.speed_boost_chance
	if ResourceSaver.save(preview, path) != OK:
		_message("Could not write preview.", true)
		return
	_launch(["preview", path])

func _launch(command: PackedStringArray) -> void:
	var args: PackedStringArray = ["--windowed", "--audio-driver", "Dummy"]
	if OS.has_feature("editor"):
		args.append_array(["--path", ProjectSettings.globalize_path("res://"), "res://tools/level_editor/Editor.tscn"])
	# Keep WSLg on the same display and rendering backend as the editor.
	if OS.has_feature("linux"):
		args.append_array(["--display-driver", DisplayServer.get_name().to_lower(), "--rendering-method", RenderingServer.get_current_rendering_method()])
	args.append("--")
	args.append_array(command)
	var pid: int = OS.create_instance(args)
	_message("Opening game…" if pid > 0 else "Could not start the game.", pid <= 0)
