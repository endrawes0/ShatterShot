extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var app: Node = root.get_node("App")
	app.start_new_run(12345)
	var game: Node = app.run_instance
	game.map_manager.set_active_act(2)
	game._enter_room("boss")
	var ok: bool = (
		game.act_manager.act_configs_by_index.size() == 3
		and game.encounter_manager.config_library.size() == 5
		and game.current_pattern == "boss_act3"
		and is_equal_approx(game.act_ball_speed_multiplier, 1.4)
		and is_equal_approx(game.act_threat_multiplier, 1.4)
		and not game.encounter_manager.check_victory()
	)
	if not ok:
		push_error("Act 3 boss resources or scaling are incorrect")
	app._dispose_run()
	for player: Node in root.get_node("Audio").get_children():
		if player is AudioStreamPlayer:
			player.stop()
	await process_frame
	OS.delay_msec(200)
	await process_frame
	if ok:
		print("Packed boss OK")
	quit(0 if ok else 1)
