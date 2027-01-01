extends ColorRect

const Level = preload("Level.gd")
const Grid = preload("Grid.gd")
const MINT: Color = Color("75f5cf")
const MUTED: Color = Color("a1bbcf")
const EXPAND: int = Control.SIZE_EXPAND_FILL

var manager: EncounterManager = EncounterManager.new()
var level: EncounterConfig
var grid: Grid = Grid.new()
var history: Array[Dictionary] = []
var future: Array[Dictionary] = []
var brush: Dictionary = {"hp": 1}
var dirty: bool = false
var source: OptionButton
var library: OptionButton
var filename: LineEdit
var act: SpinBox
var level_floor: SpinBox
var rows: SpinBox
var cols: SpinBox
var rule: OptionButton
var mode: OptionButton
var kind: OptionButton
var drop: CheckBox
var boost: CheckBox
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
var dialog: ConfirmationDialog = ConfirmationDialog.new()
var pending: Callable

func _ready() -> void:
	add_child(manager)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "preview":
		hide()
		_preview.call_deferred(args[1])
		return
	get_window().title = "ShatterShot  /  Level Editor"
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
	add_child(dialog)
	dialog.confirmed.connect(func() -> void: pending.call())
	manager.load_configs_from_dir(GameRun.ENCOUNTER_CONFIG_DIR)
	manager.rng.randomize()
	_build_ui()
	var overlay: CanvasLayer = CanvasLayer.new()
	overlay.layer = 1025
	add_child(overlay)
	overlay.add_child(preload("Pointer.gd").new())
	_refresh_files()
	_generate()

func _preview(path: String) -> void:
	var board: EncounterConfig = load(path)
	if board == null or Level.validate(board) != "":
		push_error("Cannot preview this level")
		get_tree().quit(1)
		return
	if path.begins_with("user://preview_") and path.get_base_dir() == "user://":
		DirAccess.remove_absolute(path)
	get_window().title = "ShatterShot  /  Playtest"
	App.start_practice(board.encounter_kind, board.act, board.pattern_id, board.level_floor)
	App.run_instance.practice_board = board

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
	filename = LineEdit.new()
	filename.placeholder_text = "Level name"
	filename.custom_minimum_size.x = 210
	bar.add_child(filename)
	_button(bar, "Save", _save)
	_button(bar, "Playtest", _play).modulate = MINT
	var body: HBoxContainer = _row(stack)
	body.size_flags_vertical = EXPAND
	var left: VBoxContainer = _panel(body)
	left.custom_minimum_size.x = 214
	_label(left, "SOURCE LAYOUT", MINT)
	var patterns: Array = manager.pattern_registry._patterns.keys()
	source = _choice(left, patterns.map(func(key: String) -> String: return key.capitalize()))
	source.selected = 2
	source.item_selected.connect(func(index: int) -> void:
		if patterns[index].begins_with("boss_act"):
			act.value = int(patterns[index].right(1))
	)
	act = _number(left, "Act", 1, 3)
	level_floor = _number(left, "Floor", 1, 99)
	_button(left, "Load layout", _generate)
	_label(left, "SAVED LEVELS", MINT)
	library = _choice(left, [])
	library.fit_to_longest_item = false
	_button(left, "Open level", _open)
	_label(left, "BOARD", MINT)
	kind = _choice(left, ["Combat", "Elite", "Boss"])
	rule = _choice(left, Level.RULES.values())
	drop = _check(left, "Descend on ball loss")
	boost = _check(left, "Speed boost")
	rows = _number(left, "Rows", 1, 10)
	cols = _number(left, "Columns", 1, 12)
	_button(left, "Resize board", _resize_board)
	kind.item_selected.connect(_change_kind)
	rule.item_selected.connect(_change_rule)
	drop.toggled.connect(func(value: bool) -> void:
		_record()
		level.descend = value
		_refresh()
	)
	boost.toggled.connect(func(value: bool) -> void:
		_record()
		level.speed_boost = value
		_refresh()
	)
	var center: VBoxContainer = _panel(body)
	center.get_parent().size_flags_horizontal = EXPAND
	var toolbar: HBoxContainer = _row(center)
	mode = _choice(toolbar, ["Select", "Paint", "Erase"])
	_label(toolbar, "Right-click to erase   ·   F8 cursor").size_flags_horizontal = EXPAND
	_button(toolbar, "Clear board", _clear)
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
	regen = _number(right, "Regen per loss", 0, 99)
	cursed = _check(right, "Cursed")
	_label(right, "SPECIAL", MINT)
	badge = _choice(right, ["None", "Fuse", "Relay", "Link 1", "Link 2", "Link 3"])
	_label(right, "SHIELDED SIDES", MINT)
	var pairs: GridContainer = GridContainer.new()
	pairs.columns = 2
	right.add_child(pairs)
	for side: String in Level.SIDES:
		shields[side] = _check(pairs, side.capitalize())
		shields[side].toggled.connect(_edit_block)
	_label(right, "ARMOR", MINT)
	core = _check(right, "Locked core")
	group = _number(right, "Group", -1, 99)
	_label(right, "−1 means no group. Guards\nunlock cores in their group.")
	_button(right, "Remove selected", _remove)
	_label(right, "Select a block to edit it.\nClick an empty cell to place.\nDrag in Paint or Erase mode.")
	for field: SpinBox in [hp, regen, group]:
		field.value_changed.connect(_edit_block)
	for check: CheckBox in [cursed, core]:
		check.toggled.connect(_edit_block)
	badge.item_selected.connect(_edit_block)
	status = _label(stack, "", Color.WHITE)
	status.clip_text = true

func _snapshot() -> Dictionary:
	return {"board": level.duplicate(true), "filename": filename.text}

func _record() -> void:
	if level != null:
		history.append(_snapshot())
		if history.size() > 80:
			history.pop_front()
	future.clear()
	dirty = true

func _undo() -> void:
	if not history.is_empty():
		future.append(_snapshot())
		_recall(history.pop_back())

func _redo() -> void:
	if not future.is_empty():
		history.append(_snapshot())
		_recall(future.pop_back())

func _recall(snapshot: Dictionary) -> void:
	filename.text = snapshot.filename
	_restore(snapshot.board)

func _restore(board: EncounterConfig) -> void:
	level = board
	brush = {"hp": 1}
	dirty = true
	grid.selected = Grid.NONE
	rows.value = level.rows
	cols.value = level.cols
	act.value = level.act
	level_floor.value = level.level_floor
	source.selected = manager.pattern_registry._patterns.keys().find(level.pattern_id)
	_refresh()

func _generate() -> void:
	var pattern: String = manager.pattern_registry._patterns.keys()[source.selected]
	_record()
	_restore(Level.generate(manager, pattern, int(act.value), int(level_floor.value)))
	filename.text = pattern + "_copy"
	dirty = not history.is_empty()
	_refresh()

func _change_kind(index: int) -> void:
	_record()
	level.encounter_kind = kind.get_item_text(index).to_lower()
	level.is_boss = index == 2
	_refresh()

func _change_rule(index: int) -> void:
	_record()
	Level.set_rule(level, Level.RULES.keys()[index])
	_refresh()

func _clear() -> void:
	_record()
	level.cells.clear()
	grid.selected = Grid.NONE
	_refresh()

func _resize_board() -> void:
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
	if not first and mode.selected == 0 and not erase:
		return
	if erase or mode.selected == 2:
		if first: _record()
		level.cells.erase(cell)
		grid.selected = Grid.NONE
	else:
		if mode.selected == 1 or not level.cells.has(cell):
			if first: _record()
			level.cells[cell] = brush.duplicate(true)
		grid.selected = cell
		brush = level.cells[cell].duplicate(true)
	_refresh()

func _edit_block(_value: Variant) -> void:
	var sides: Array[String] = []
	for side: String in shields:
		if shields[side].button_pressed:
			sides.append(side)
	brush = {
		"hp": int(hp.value), "regen_on_drop": regen.value > 0, "regen_amount": int(regen.value),
		"is_cursed": cursed.button_pressed, "shielded_sides": sides,
		"core_cluster_id": int(group.value), "is_armor_core": core.button_pressed,
		"core_locked": core.button_pressed, "badge": Level.BADGES[badge.selected]
	}
	if grid.selected != Grid.NONE:
		_record()
		level.cells[grid.selected] = brush.duplicate(true)
	_refresh()

func _refresh() -> void:
	grid.config = level
	grid.queue_redraw()
	undo.disabled = history.is_empty()
	redo.disabled = future.is_empty()
	rule.selected = Level.RULES.keys().find(level.behavior)
	kind.selected = ["combat", "elite", "boss"].find(level.encounter_kind)
	drop.set_pressed_no_signal(level.descend)
	boost.set_pressed_no_signal(level.speed_boost)
	var cell: Vector2i = grid.selected
	location.text = "BLOCK BRUSH" if cell == Grid.NONE else "ROW %d   /   COLUMN %d" % [cell.x + 1, cell.y + 1]
	hp.set_value_no_signal(brush.hp)
	regen.set_value_no_signal(brush.get("regen_amount", 1) if brush.get("regen_on_drop", false) else 0)
	group.set_value_no_signal(brush.get("core_cluster_id", -1))
	core.set_pressed_no_signal(brush.get("is_armor_core", false))
	cursed.set_pressed_no_signal(brush.get("is_cursed", false))
	badge.selected = Level.BADGES.find(brush.get("badge", ""))
	for side: String in shields:
		shields[side].set_pressed_no_signal(side in brush.get("shielded_sides", []))
		shields[side].disabled = level.behavior in ["boss_act1", "boss_act2"]
	var total: int = 0
	for block: Dictionary in level.cells.values():
		total += block.hp
	summary.text = "Act %d   /   Floor %d      •      %d blocks      •      %d HP" % [level.act, level.level_floor, level.cells.size(), total]
	var issue: String = Level.validate(level)
	_message(issue if issue != "" else "Ready   /   " + level.pattern_id.capitalize(), issue != "")

func _message(message: String, warning: bool = false) -> void:
	status.text = message
	status.modulate = Color("ffb974") if warning else MINT
	get_window().title = "ShatterShot  /  Level Editor" + ("  *" if dirty else "")

func _refresh_files() -> void:
	library.clear()
	if DirAccess.dir_exists_absolute(Level.DIRECTORY):
		for file: String in DirAccess.get_files_at(Level.DIRECTORY):
			if file.ends_with(".tres"):
				library.add_item(file.get_basename())
	library.disabled = library.item_count == 0

func _open() -> void:
	if library.selected < 0:
		_message("Save a level first.", true)
		return
	var key: String = library.get_item_text(library.selected)
	var board: EncounterConfig = ResourceLoader.load(Level.DIRECTORY.path_join(key + ".tres"), "", ResourceLoader.CACHE_MODE_IGNORE) as EncounterConfig
	if board == null or Level.validate(board) != "":
		_message("Cannot open this level.", true)
		return
	_record()
	_restore(board)
	filename.text = key
	dirty = false
	_message("Opened " + key)

func _valid() -> bool:
	var issue: String = Level.validate(level)
	if issue != "":
		_message(issue, true)
	return issue == ""

func _save() -> void:
	if not _valid(): return
	var key: String = filename.text.strip_edges()
	if not key.is_valid_filename() or key.begins_with("."):
		_message("Choose a valid file name.", true)
		return
	var path: String = Level.DIRECTORY.path_join(key + ".tres")
	if FileAccess.file_exists(path):
		_confirm("Replace the saved level “%s”?" % key, _write.bind(path))
	else:
		_write(path)

func _write(path: String) -> void:
	var error: Error = DirAccess.make_dir_recursive_absolute(Level.DIRECTORY)
	if error == OK:
		error = ResourceSaver.save(level, path)
	if error != OK:
		_message(error_string(error), true)
		return
	_refresh_files()
	for i: int in library.item_count:
		if library.get_item_text(i) == path.get_file().get_basename():
			library.selected = i
	dirty = false
	_message("Saved   /   " + ProjectSettings.globalize_path(path))

func _play() -> void:
	if not _valid(): return
	var path: String = "user://preview_%d_%d.tres" % [OS.get_process_id(), Time.get_ticks_usec()]
	if ResourceSaver.save(level, path) != OK:
		_message("Could not write preview.", true)
		return
	var args: PackedStringArray = ["--windowed", "--audio-driver", "Dummy"]
	if OS.has_feature("editor"):
		args.append_array(["--path", ProjectSettings.globalize_path("res://"), "res://tools/level_editor/Editor.tscn"])
	# Keep WSLg on the same display and rendering backend as the editor.
	if OS.has_feature("linux"):
		args.append_array(["--display-driver", DisplayServer.get_name().to_lower(), "--rendering-method", RenderingServer.get_current_rendering_method()])
	args.append_array(["--", "preview", path])
	var pid: int = OS.create_instance(args)
	_message("Opening practice window…" if pid > 0 else "Could not start practice.", pid <= 0)
