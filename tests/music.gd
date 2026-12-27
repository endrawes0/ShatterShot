extends SceneTree

const FIGHTS: Array[String] = ["combat", "elite", "boss1", "boss2", "boss3"]
var failed: bool = false
var music: Node
var app: Node

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, label: String) -> void:
	if not condition:
		failed = true
		push_error(label)

func _check_active(key: String) -> void:
	await create_timer(0.7).timeout
	# Timers fire before tweens. At 8x speed one frame can span the whole fade.
	await process_frame
	var active: Array[String] = []
	for name: String in music._music_players:
		var player: AudioStreamPlayer = music._music_players[name]
		if player.playing and player.volume_db > -60:
			active.append(name)
	_check(active == [key], "Expected %s, heard %s" % [key, active])

func _loop(room: String, planning: bool) -> void:
	music.stop_all_music()
	music.play_music(room, planning)
	var key: String = room + "_planning" if planning else room
	var player: AudioStreamPlayer = music._music_players[key]
	player.seek(player.stream.get_length() - 0.15)
	var playback: AudioStreamPlayback = player.get_stream_playback()
	var deadline: int = Time.get_ticks_msec() + 2500
	while playback.get_loop_count() == 0 and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(player.playing and playback.get_loop_count() > 0, "%s did not loop" % key)

func _fight(room: String) -> void:
	var boss: bool = room.begins_with("boss")
	var act: int = int(room.right(1)) if boss else 1
	app.start_practice("boss" if boss else room, act, "boss_act%d" % act if boss else "grid")
	var game: Node = app.run_instance
	var quiet: String = room + "_planning"
	await _check_active(quiet)
	var player: AudioStreamPlayer = music._music_players[quiet]
	player.seek(7.0)
	await create_timer(1.0).timeout
	game._transition_event("launch_volley")
	await _check_active(room)
	var action: AudioStreamPlayer = music._music_players[room]
	_check(is_equal_approx(player.stream.get_length(), action.stream.get_length()), room + " phase lengths")
	_check(absf(action.get_playback_position() - 7.0) < 1.5, room + " launch keeps the playhead")
	game._clear_active_balls()
	game._transition_event("volley_continue")
	await _check_active(quiet)
	_check(absf(player.get_playback_position() - 7.0) < 1.5, room + " planning keeps the playhead")

func _run() -> void:
	app = root.get_node("App")
	music = root.get_node("Audio")
	app.show_menu()
	# Exercise the actual decoder over the end of each track in wall time.
	for room: String in ["menu", "map", "shop", "rest", "victory", "defeat"]:
		await _loop(room, false)
	for room: String in FIGHTS:
		await _loop(room, true)
		await _loop(room, false)
	Engine.time_scale = 8.0
	for room: String in FIGHTS:
		await _fight(room)
	app.end_run_to_menu()
	await _check_active("menu")
	app.start_new_run(12345)
	var game: Node = app.run_instance
	await _check_active("map")
	game._enter_room("rest")
	await _check_active("rest")
	app.show_menu()
	app.continue_run()
	await _check_active("rest")
	game.journey.choose_first()
	await _check_active("map")
	game._enter_room("shop")
	await _check_active("shop")
	game._on_shop_leave_pressed()
	game._enter_room("combat")
	game._transition_event("launch_volley")
	for brick: Node in game.encounter_manager.get_bricks():
		brick.suppress_curse()
		brick.apply_damage(999)
	await _check_active("map")
	_check(game.reward_panel.visible, "Expected a reward after clearing the volley")
	for outcome: String in ["victory", "defeat"]:
		app.start_new_run(12345)
		game = app.run_instance
		game._enter_room("combat")
		game._transition_event("victory" if outcome == "victory" else "planning_lose")
		await _check_active(outcome)
		app.show_menu()
		await _check_active("menu")
		app.continue_run()
		await _check_active(outcome)
	Engine.time_scale = 1.0
	app.prepare_shutdown()
	await create_timer(0.25).timeout
	if not failed:
		print("Music tests OK")
	quit(1 if failed else 0)
