extends SceneTree

const SAVE: String = "user://test-runs.dat"
const SEED: int = 9007199254741027
const Phase = StateManager.GameState

var app: Node
var game: Node
var archive_script: Script
var checks: int = 0
var failures: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)

func _clean() -> void:
	for suffix: String in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(SAVE + suffix):
			DirAccess.remove_absolute(SAVE + suffix)

func _reload() -> void:
	app._dispose_run()
	await process_frame
	app.run_archive = archive_script.new(SAVE)
	app.show_menu()
	await process_frame

func _run() -> void:
	app = root.get_node("App")
	_settings_round_trip()
	archive_script = app.run_archive.get_script()
	_clean()
	app.run_archive = archive_script.new(SAVE)
	app.show_menu()
	app.menu_instance._open_seed_dialog()
	_check(app.menu_instance.difficulty.is_item_disabled(1), "Expert locked before first win")
	app.menu_instance.seed_dialog.hide()
	app.start_new_run(SEED, 1)
	game = app.run_instance
	_check(game.run.difficulty == 0, "Cannot start Expert before a win")
	_check(FileAccess.file_exists(SAVE) and FileAccess.file_exists(SAVE + ".bak"), "First checkpoint written twice")
	_check(game.run.gold_earned == 0, "Starting funds excluded")
	var start_id: String = game.map_manager.get_start_room_choice().id
	game.map_manager.advance_to_room(start_id)
	game._enter_room("combat")
	await process_frame
	var brick: Node = game.encounter_manager.get_bricks().front()
	brick.apply_damage(1)
	_check(game.run.damage_dealt == 1, "Counts actual HP lost by bricks")
	game._on_ball_caught(game.paddle)
	game.deck_manager.add_card_to_hand_with_instance_id("guard", true)
	game._play_card(game.deck_manager.hand.back().id)
	_check(game.run.cards_played == 1 and game.run.catches == 1, "Successful play and catch")
	game.run.gold += 35
	game.run.gold -= 10
	game.run.hp -= 17
	game.run.hp += 4
	game.deck_manager.deck[0]["upgraded"] = true
	game.ball_mod_counts["pierce"] = 2
	game.run.relics.append("test_relic")
	game.card_pool.reverse()
	game.pending_next_encounter_bonus_balls = 3
	game.encounter_manager.bonus_rng.randi()
	game._reset_deck_for_next_floor()
	game._transition_event("volley_win")
	_check(app.run_archive.checkpoint.run.floor_index == 0, "Unfinished reward keeps previous map checkpoint")
	game._go_to_map()
	var saved: Dictionary = app.run_archive.checkpoint.duplicate(true)
	_check(saved.run.gold_earned == 35 and saved.run.damage_taken == 17, "Spending and healing do not erase totals")
	_check(saved.route == [start_id], "Room boundary saved")
	game.run.gold = 0
	game._enter_room("combat")
	var expected: Array = game.deck_manager.hand.duplicate(true)
	await _reload()
	_check(not app.has_run() and app.has_saved_run() and app.menu_instance.continue_button.text == "Resume", "Resume visible on disk reload")
	app.menu_instance.continue_button.pressed.emit()
	game = app.run_instance
	_check(game != null, "Resume starts game")
	if game == null:
		quit(1)
		return
	_check(game.state == Phase.MAP and game.run_seed == SEED, "Resume preserves full 64-bit seed")
	_check(game.map_manager.current_room_id == start_id and game.map_manager.discovered_rooms.has(start_id), "Route restored")
	_check(game.run.hp == saved.run.hp and game.run.gold == saved.run.gold, "Restore discards mid-room changes")
	_check(game.run_rng.state == saved.rng and game.encounter_manager.bonus_rng.state == saved.bonus_rng, "Both RNG states restored")
	_check(game.deck_manager.deck == saved.deck and game.deck_manager.next_card_instance_id == saved.next_id, "Upgrades and instance IDs survive")
	_check(game.card_pool == saved.pool, "Reward pool order survives resume")
	_check(game.run.relics == ["test_relic"], "Typed relic list persists")
	_check(game.ball_mod_counts == saved.mods and game.pending_next_encounter_bonus_balls == 3, "Mods and reserve restored")
	game._enter_room("combat")
	_check(game.deck_manager.hand == expected, "Next hand matches uninterrupted play")
	game._transition_event("planning_lose")
	await process_frame
	_check(not app.has_saved_run() and app.run_archive.history.size() == 1, "Defeat closes save exactly once")
	_check(game.gameover_panel.has_node("Report") and game.gameover_label.text == "DEFEAT", "Defeat report")
	game._end_encounter()
	_check(app.run_archive.history.is_empty() and app.has_saved_run(), "Late clear rolls back defeat")
	game._go_to_map()
	game._enter_room("combat")
	game._transition_event("victory")
	await process_frame
	_check(game.gameover_label.text == "VICTORY" and app.run_archive.history.front().won, "Victory report")
	await _reload()
	_check(not app.has_saved_run() and app.run_archive.history.size() == 1, "History survives restart without reviving run")
	_check(app.is_expert_unlocked(), "Winning unlocks Expert after restart")
	app.menu_instance._open_seed_dialog()
	_check(not app.menu_instance.difficulty.is_item_disabled(1), "Expert available in new-run dialog")
	app.menu_instance.difficulty.select(1)
	app.menu_instance.seed_input.text = str(SEED)
	app.menu_instance._start_game()
	_check(app.run_instance.run.difficulty == 1 and app.run_instance.run.relics.is_empty(), "New Expert run starts clean")
	await _reload()
	app.resume_run()
	game = app.run_instance
	_check(game.run.difficulty == 1, "Resume preserves Expert")
	game._enter_room("combat")
	game._transition_event("planning_lose")
	game._go_to_menu()
	_check(app.run_archive.history.front().difficulty == 1, "Expert difficulty saved in history")
	app.menu_instance.history_button.pressed.emit()
	await process_frame
	var dialog: ConfirmationDialog = app.menu_instance.get_node("RunHistory")
	dialog.get_ok_button().pressed.emit()
	await process_frame
	_check(app.run_instance.run.difficulty == 1, "History replay preserves Expert")
	_check(app.has_run() and app.run_instance.run_seed == SEED and app.run_instance.run.floor_index == 0, "Replay starts same seed from beginning")
	app.start_practice("combat", 1, "grid")
	await process_frame
	await process_frame
	app.end_run_to_menu()
	_check(app.has_saved_run() and app.run_archive.checkpoint.seed == SEED, "Practice preserves save")
	app.show_test_lab()
	app.end_run_to_menu()
	_check(app.run_archive.checkpoint.seed == SEED and app.run_archive.history.size() == 2, "Test lab preserves save")
	DirAccess.rename_absolute(SAVE, SAVE + ".tmp")
	await _reload()
	_check(app.has_saved_run() and app.run_archive.checkpoint.run.difficulty == 1, "Interrupted rename recovers staged data")
	DirAccess.rename_absolute(SAVE + ".tmp", SAVE)
	_damage(SAVE)
	await _reload()
	_check(app.has_saved_run() and not app.run_archive.notice.is_empty(), "Bad checksum recovers backup")
	app.resume_run()
	app.end_run_to_menu()
	await _reload()
	_check(not app.has_saved_run() and app.run_archive.history.size() == 2, "Abandon clears save but keeps history")
	await _resume_shop_and_revival()
	_damage(SAVE)
	_damage(SAVE + ".bak")
	await _reload()
	_check(not app.has_saved_run() and not app.run_archive.notice.is_empty(), "Corrupt copies safely rejected")
	_clean()
	var future: String = Marshalls.variant_to_base64({"version": 999})
	var file: FileAccess = FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_line(future.sha256_text())
	file.store_string(future)
	file.close()
	await _reload()
	_check(not app.has_saved_run() and not app.run_archive.abandon(), "Newer version opens read-only")
	_check(FileAccess.get_file_as_string(SAVE).ends_with(future), "Newer version never overwritten")
	_clean()
	for player: Node in root.get_node("Audio").get_children():
		if player is AudioStreamPlayer:
			player.stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if failures == 0:
		print("Save tests OK (%d checks)" % checks)
	quit(0 if failures == 0 else 1)

func _damage(path: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("truncated")
	file.close()

func _settings_round_trip() -> void:
	var path: String = "user://test-settings.cfg"
	var config: ConfigFile = ConfigFile.new()
	config.set_value("graphics", "window_mode", -9)
	config.set_value("graphics", "resolution", "invalid")
	config.set_value("gameplay", "ball_speed_multiplier", 5)
	config.set_value("gameplay", "paddle_speed_multiplier", 0.1)
	config.set_value("visual", "vfx_enabled", "invalid")
	config.set_value("visual", "vfx_intensity", -1)
	config.set_value("audio", "master", 2.0)
	config.set_value("custom", "keep", "yes")
	_check(config.save(path) == OK, "Write settings fixture")
	var previous: GameSettings = app._settings
	app._settings = GameSettings.new(path)
	_check(app.get_graphics_resolution() == DisplayServer.screen_get_size() and app.get_graphics_window_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN, "Invalid graphics preferences use defaults")
	_check(app.get_ball_speed_multiplier() == 1.5 and app.get_paddle_speed_multiplier() == 0.5, "Speed preferences clamped")
	_check(app.get_vfx_enabled() and app.get_vfx_intensity() == 0.0 and app._settings.master == 1.0, "Invalid effects and audio preferences sanitized")
	app._settings.resolution = Vector2i(1280, 720)
	app._settings.window_mode = DisplayServer.WINDOW_MODE_WINDOWED
	app.set_audio_levels(0.25, 0.5, 0.75)
	app.set_vfx_enabled(false)
	app.set_vfx_intensity(0.5)
	app.set_gameplay_speed_settings(1.25, 0.75)
	var saved: GameSettings = GameSettings.new(path)
	_check(saved.resolution == Vector2i(1280, 720) and saved.window_mode == DisplayServer.WINDOW_MODE_WINDOWED, "Graphics round trip")
	_check(saved.master == 0.25 and saved.music == 0.5 and saved.sfx == 0.75, "Audio round trip")
	_check(not saved.vfx_enabled and saved.vfx_intensity == 0.5, "VFX round trip")
	_check(saved.ball_speed_multiplier == 1.25 and saved.paddle_speed_multiplier == 0.75, "Speed round trip")
	config.clear()
	_check(config.load(path) == OK and config.get_value("custom", "keep") == "yes", "Unrelated keys survive settings writes")
	app._settings = previous
	DirAccess.remove_absolute(path)

func _resume_shop_and_revival() -> void:
	app.start_new_run(SEED)
	game = app.run_instance
	game.run.gold = 400
	game._enter_room("shop")
	game.shop_manager._handle_shop_discount()
	game._on_shop_leave_pressed()
	await _reload()
	app.resume_run()
	game = app.run_instance
	game._enter_room("shop")
	_check(game.shop_manager.card_price == 36 and game.shop_manager._get_discount_remaining() == 4, "Restore discount price and paid count")
	game.shop_ball_mods_buttons.get_child(0).pressed.emit()
	_check(game.run.gold == 305 and game.ball_mod_counts.get("explosive", 0) == 1, "Resumed shop delivers paid mod to active inventory")
	game._on_shop_leave_pressed()
	await _reload()
	app.resume_run()
	game = app.run_instance
	_check(game.ball_mod_counts.get("explosive", 0) == 1, "Purchase survives another reload")
	var archive: RefCounted = app.run_archive
	var record: Dictionary = archive.history.front()
	while archive.history.size() < archive.HISTORY_LIMIT:
		var copy: Dictionary = record.duplicate()
		copy.seed = archive.history.size() + 1
		archive.history.append(copy)
	var previous: Array = archive.history.duplicate(true)
	game._enter_room("combat")
	game._transition_event("planning_lose")
	game._end_encounter()
	await _reload()
	_check(app.run_archive.history == previous, "Revival restores displaced oldest run after disk reload")
