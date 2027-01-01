extends SceneTree

var failures: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _check(valid: bool, message: String) -> void:
	if not valid:
		failures += 1
		push_error(message)

func _run() -> void:
	var editor: Node = load("res://tools/level_editor/Editor.tscn").instantiate()
	root.add_child(editor)
	await process_frame
	var model: Script = load("res://tools/level_editor/Level.gd")
	var manager: Node = editor.manager
	var app: Node = root.get_node("App")
	for pattern: String in manager.pattern_registry._patterns:
		for level_floor: int in [1, 3, 5]:
			var act: int = int(pattern.right(1)) if pattern.begins_with("boss") else 2
			var config: EncounterConfig = model.generate(manager, pattern, act, level_floor)
			_check(model.validate(config) == "", "Invalid preset " + pattern)
			_check(config.descend == config.is_boss, "Default descent " + pattern)
			_check(ResourceSaver.save(config, "user://fixture.tres") == OK, "Write " + pattern)
			var copy: EncounterConfig = ResourceLoader.load("user://fixture.tres", "", ResourceLoader.CACHE_MODE_IGNORE)
			_check(config.cells == copy.cells, "Round trip " + pattern)
	editor._clear()
	editor._touch(Vector2i.ZERO, false, true)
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
	editor.filename.text = "sample"
	editor._save()
	editor._clear()
	editor._open()
	_check(editor.level.cells.size() == 1, "Reopen")
	editor._preview("user://levels/sample.tres")
	await process_frame
	await process_frame
	var game: Node = app.run_instance
	var brick: Node = game.encounter_manager.bricks.front()
	_check(game.practice_mode and game.descend_on_miss and not game.current_is_boss, "Custom descent")
	_check(brick.hp == 17 and brick.is_cursed and brick.is_shielded(Vector2.LEFT), "Block attributes")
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
