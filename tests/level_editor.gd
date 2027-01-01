extends SceneTree

var failures: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _check(valid: bool, message: String) -> void:
	if not valid:
		failures += 1
		push_error(message)

func _shortcut(key: Key, shift: bool = false) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = key
	event.pressed = true
	event.ctrl_pressed = not OS.has_feature("macos")
	event.meta_pressed = OS.has_feature("macos")
	event.shift_pressed = shift
	root.push_input(event)

func _clipboard(editor: Node) -> void:
	_check(editor.copy_paste.text == "Copy level" and editor.clear_clipboard.disabled, "Clipboard starts empty")
	editor.copy_paste.pressed.emit()
	editor.clear_clipboard.pressed.emit()
	_check(editor.copy_paste.text == "Copy level" and editor.clear_clipboard.disabled, "Clear resets clipboard")
	_check(not editor.dirty and editor.undo.disabled, "Copy and clear leave board history unchanged")

	editor._load_target(3, 24, "boss")
	editor._touch(Vector2i.ZERO, false, true)
	editor.hp.value = 87
	editor.boost.item_selected.emit(1)
	var original: EncounterConfig = editor.level.duplicate(true)
	editor.copy_paste.pressed.emit()
	editor.hp.value = 88
	editor.act.value = 1
	editor.dialog.hide()
	editor.dialog.confirmed.emit()
	editor.kind.select(0)
	editor._open_campaign()
	editor.level_floor.value = 1
	var destination: EncounterConfig = editor.level.duplicate(true)
	_check(editor.copy_paste.text == "Paste level" and not editor.clear_clipboard.disabled, "Clipboard survives navigation")
	editor.copy_paste.pressed.emit()
	_check(editor.level.act == 1 and editor.level.level_floor == 1 and editor.level.encounter_kind == "combat" and not editor.level.is_boss, "Paste preserves destination")
	for field: String in editor.manager.Campaign.FIELDS:
		_check(editor.level.get(field) == original.get(field), "Paste snapshot of " + field)
	_check(not editor.level.speed_boost and editor.dirty, "Fixed speed and unsaved edits transfer")
	_check(editor.copy_paste.text == "Copy level" and editor.clear_clipboard.disabled, "Paste consumes clipboard")
	editor._undo()
	_check(editor.level.cells == destination.cells and not editor.dirty and editor.undo.disabled, "Undo paste in one step")
	editor._redo()
	_check(editor.level.cells == original.cells and editor.dirty, "Redo restores the pasted board")
	editor._undo()
	editor._open_campaign()

func _run() -> void:
	var editor: Node = load("res://tools/level_editor/Editor.tscn").instantiate()
	root.add_child(editor)
	await process_frame
	var model: Script = load("res://tools/level_editor/Level.gd")
	var manager: Node = editor.manager
	var app: Node = root.get_node("App")
	manager.campaign_directory = "user://campaign-test-%d" % OS.get_process_id()
	editor._open_campaign()
	_clipboard(editor)
	_check(editor.level.pattern_id == "stagger", "Open the real first combat layout")
	editor.kind.select(2)
	editor._open_campaign()
	_check(editor.level.pattern_id == "boss_act1", "Open Warden")
	editor.act.value = 3
	_check(editor.level.pattern_id == "boss_act3", "Open Crown")
	editor.kind.select(0)
	editor._open_campaign()
	editor.act.value = 1
	editor.level_floor.value = 1
	_check(editor.level.level_floor == 1 and editor.level.act == 1, "Return to opening combat")
	for pattern: String in manager.pattern_registry._patterns:
		for level_floor: int in [1, 3, 5]:
			var act: int = int(pattern.right(1)) if pattern.begins_with("boss") else 2
			var kind: String = "boss" if pattern.begins_with("boss") else ("elite" if pattern.begins_with("elite") else "combat")
			var config: EncounterConfig = model.open_campaign(manager, act, level_floor, kind, pattern)
			_check(manager.Campaign.validate(config) == "", "Invalid preset " + pattern)
			_check(config.descend == config.is_boss, "Default descent " + pattern)
			_check(ResourceSaver.save(config, "user://fixture.tres") == OK, "Write " + pattern)
			var copy: EncounterConfig = ResourceLoader.load("user://fixture.tres", "", ResourceLoader.CACHE_MODE_IGNORE)
			_check(config.cells == copy.cells, "Round trip " + pattern)
	_check(editor.undo.disabled and editor.redo.disabled, "Fight changes reset edit history")
	for act: int in [1, 2, 3]:
		var boss: EncounterConfig = model.open_campaign(manager, act, 7, "boss", "ring")
		_check(boss.behavior == "boss_act%d" % act and manager.Campaign.validate(boss) == "", "Ring keeps boss mechanics and cores")
	var broken: EncounterConfig = editor.level.duplicate(true)
	broken.cells[Vector2i.ZERO].badge = "1"
	_check(manager.Campaign.validate(broken) != "", "Reject links without partners")
	broken.cells[Vector2i.ZERO].badge = ""
	broken.cells[Vector2i.ZERO].shielded_sides = ["top", "bottom", "left", "right"]
	_check(manager.Campaign.validate(broken) != "", "Reject permanent four-sided shields")
	broken.cells[Vector2i.ZERO] = {"hp": 1, "is_armor_core": true, "core_locked": true, "core_cluster_id": 1}
	_check(manager.Campaign.validate(broken) != "", "Reject locked core without guards")
	broken.cells[Vector2i.ZERO] = {"hp": 1, "shielded_sides": "left"}
	var fallback: EncounterConfig = EncounterConfig.new()
	_check(manager.Campaign.write(broken, manager.campaign_directory) == OK, "Create malformed fixture")
	_check(manager.Campaign.read(fallback, manager.campaign_directory) == ERR_FILE_CORRUPT and fallback.cells.is_empty(), "Malformed traits leave generated fallback intact")
	editor._clear()
	editor.mode.selected = 1
	editor._touch(Vector2i.ZERO, false, true)
	editor._touch(Vector2i.ONE, false, false)
	_shortcut(KEY_Z)
	_check(editor.level.cells.is_empty(), "Keyboard undo reverts a whole paint stroke")
	editor._touch(Vector2i.ONE, true, true)
	_shortcut(KEY_Y)
	_check(editor.level.cells.size() == 2, "Empty erases preserve keyboard redo")
	_shortcut(KEY_Z)
	_shortcut(KEY_Z, true)
	_check(editor.level.cells.size() == 2, "Shift Z redo")
	_shortcut(KEY_Z)
	editor.mode.selected = 0
	editor._touch(Vector2i.ZERO, false, true)
	_check(editor.redo.disabled, "New edits invalidate redo")
	editor.hp.value = 17
	editor.regen.value = 2
	editor.cursed.button_pressed = true
	editor.shields.left.button_pressed = true
	editor.drop.button_pressed = true
	editor._touch(Vector2i.ONE, false, true)
	editor._remove()
	_check(editor.level.cells.size() == 1, "Erase")
	editor._undo()
	_check(editor.level.cells.size() == 2, "Undo")
	editor._redo()
	_check(editor.level.cells.size() == 1, "Redo")
	editor._save()
	editor._clear()
	_shortcut(KEY_Z)
	_check(not editor.dirty and editor.level.cells.size() == 1, "Undo to save point")
	_shortcut(KEY_Y)
	_check(editor.dirty and editor.level.cells.is_empty(), "Redo past save point")
	editor._open_campaign()
	_check(editor.dialog.visible, "Protect unsaved changes")
	editor.dialog.hide()
	editor.dialog.confirmed.emit()
	_check(editor.level.cells.size() == 1, "Reopen")
	_check(editor.level.cells[Vector2i.ZERO].hp == 17, "Campaign changes persisted")
	app.start_new_run(4271)
	await process_frame
	await process_frame
	var run: Node = app.run_instance
	run.encounter_manager.campaign_directory = manager.campaign_directory
	run.map_buttons.get_child(0).pressed.emit()
	await process_frame
	_check(not run.practice_mode and run.descend_on_miss, "Real campaign uses edited rule")
	_check(run.encounter_manager.bricks.size() == 1 and run.encounter_manager.bricks[0].hp == 17, "Real campaign uses edited cells")
	_check(manager.campaign_board(2, "combat", run.active_act_config).cells.is_empty(), "Other fights unchanged")
	app._dispose_run()
	await process_frame
	ResourceSaver.save(editor.level, "user://fixture.tres")
	editor._preview("user://fixture.tres")
	await process_frame
	await process_frame
	var game: Node = app.run_instance
	var brick: Node = game.encounter_manager.bricks.front()
	_check(game.practice_mode and game.descend_on_miss and not game.current_is_boss, "Custom descent")
	_check(brick.hp == 17 and brick.is_cursed and brick.is_shielded(Vector2.LEFT), "Block attributes")
	game._restart_run_same_seed()
	await process_frame
	await process_frame
	game = app.run_instance
	brick = game.encounter_manager.bricks.front()
	_check(game.encounter_manager.bricks.size() == 1 and brick.hp == 17 and game.descend_on_miss, "Restart retains the playtest board")
	var before: float = brick.position.y
	game.combat.reserve = 1
	game._transition_event("launch_volley")
	game._on_ball_lost(game.combat.active_balls.front())
	_check(brick.position.y == before + 32 and brick.hp == 19, "Drop and regen")
	app._dispose_run()
	editor.queue_free()
	for player: Node in root.get_node("Audio").get_children():
		if player is AudioStreamPlayer:
			player.stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if failures == 0:
		print("Level editor tests OK")
	quit(0 if failures == 0 else 1)
