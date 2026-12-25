extends SceneTree

# Linux export templates handle embedded Popup teardown differently from the editor.
# The runner checks the engine log too, since a bad disconnect does not abort the game.
var app: Node
var tooltip_count: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _frames(count: int) -> void:
	for i: int in count:
		await process_frame

func _move_mouse(at: Vector2) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	root.push_input(event, true)

func _cycle(option: OptionButton) -> void:
	var popup: PopupMenu = option.get_popup()
	for pass_index: int in 3:
		option.show_popup()
		if not popup.visible:
			push_error("Dropdown did not open for " + option.name)
		await _frames(2)
		popup.hide()
		await _frames(2)

func _run() -> void:
	app = root.get_node("App")
	node_added.connect(func(node: Node) -> void:
		if node is PopupPanel and node.theme_type_variation == "TooltipPanel":
			tooltip_count += 1
	)
	app.show_menu()
	var menu: Node = app.menu_instance
	await _frames(4)
	_move_mouse(menu.history_button.get_global_rect().get_center())
	await create_timer(0.45).timeout
	_move_mouse(Vector2(4, 4))
	await _frames(3)
	if tooltip_count == 0:
		push_error("No menu tooltip created")
	menu._open_seed_dialog()
	await _frames(3)
	await _cycle(menu.difficulty)
	menu.seed_dialog.hide()
	await _frames(3)
	menu._open_practice_dialog()
	await _frames(3)
	await _cycle(menu.practice_room_type_option)
	var opt: OptionButton = menu.practice_room_type_option
	opt.show_popup()
	await _frames(3)
	var choices: PopupMenu = opt.get_popup()
	choices.set_focused_item(2)
	var event: InputEventKey = InputEventKey.new()
	event.keycode = KEY_ENTER
	event.pressed = true
	event.window_id = choices.get_window_id()
	Input.parse_input_event(event)
	await _frames(4)
	if choices.visible or opt.selected != 2 or menu._practice_room_type != "boss":
		push_error("Practice selection failed")
	menu.practice_dialog.hide()
	await _frames(3)
	app.show_settings()
	await _frames(3)
	await _cycle(app.settings_instance.window_mode)
	await _cycle(app.settings_instance.resolution)
	app.close_settings()
	await _frames(3)
	print("Popup tests OK")
	app.request_quit()
