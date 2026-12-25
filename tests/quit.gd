extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var app: Node = root.get_node("App")
	app.start_new_run(12345)
	app.run_instance._enter_room("combat")
	await process_frame
	app.show_menu()
	await process_frame
	if "window" in OS.get_cmdline_user_args():
		root.close_requested.emit()
	else:
		app.menu_instance.quit_button.pressed.emit()
	for player: Node in root.get_node("Audio").get_children():
		if player is AudioStreamPlayer and player.playing:
			push_error("Music still playing after quit request")
	print("Quit requested with a paused run")
