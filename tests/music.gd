extends SceneTree

var failed: bool = false
var music: Node

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, label: String) -> void:
	if not condition:
		failed = true
		push_error(label)

func _check_active(key: String, label: String) -> void:
	var active: Array[String] = []
	for name: String in music._music_players:
		var player: AudioStreamPlayer = music._music_players[name]
		if player.playing and player.volume_db > -60:
			active.append(name)
	_check(active == [key], "%s expected %s, heard %s" % [label, key, active])

func _run() -> void:
	var app: Node = root.get_node("App")
	music = root.get_node("Audio")
	app.show_menu()
	# Exercise the actual decoder across the end of each track. Audio mixing
	# runs on wall time even when the scene tree runs faster.
	for key: String in music._all_music_keys():
		music.stop_all_music()
		music._start_music_with_config(key)
		var player: AudioStreamPlayer = music._get_music_player(key)
		var length: float = player.stream.get_length()
		player.seek(length - 0.15)
		var playback: AudioStreamPlayback = player.get_stream_playback()
		var deadline: int = Time.get_ticks_msec() + 2500
		while playback.get_loop_count() == 0 and Time.get_ticks_msec() < deadline:
			await process_frame
		_check(player.playing and playback.get_loop_count() > 0, "%s did not loop" % key)

	Engine.time_scale = 8.0
	app.start_new_run(12345)
	var game: Node = app.run_instance
	game._enter_room("rest")
	await create_timer(1.2).timeout
	app.show_menu()
	app.continue_run()
	await create_timer(4.2).timeout
	_check_active("rest", "Resume in workshop")
	game.journey.choose_first()
	game._enter_room("combat")
	game._transition_event("launch_volley")
	await create_timer(0.3).timeout
	for brick: Node in game.encounter_manager.get_bricks():
		brick.suppress_curse()
		brick.apply_damage(999)
	await create_timer(4.2).timeout
	_check(game.reward_panel.visible, "Expected a reward after clearing the volley")
	_check_active("menu", "Reward selection")
	Engine.time_scale = 1.0
	app.prepare_shutdown()
	await create_timer(0.25).timeout
	if not failed:
		print("Music tests OK")
	quit(1 if failed else 0)
