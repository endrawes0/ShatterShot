extends SceneTree

# Linux export templates handle embedded Popup teardown differently from the editor.
# The runner checks the engine log too, since a bad disconnect does not abort the game.
var app: Node
var tooltip: PopupPanel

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

func _check_positioning() -> void:
	var bounds: Rect2i = Rect2i(380, 170, 800, 600)
	var box: Vector2i = Vector2i(280, 80)
	if app._tooltip_position(Vector2i(400, 200), box, bounds) != Vector2i(412, 212):
		push_error("Tooltip must be beside the pointer")
	if app._tooltip_position(Vector2i(1160, 750), box, bounds) != Vector2i(868, 658):
		push_error("Tooltip must flip at the right and bottom edges")

func _hover(control: Control) -> void:
	var at: Vector2 = control.get_global_rect().get_center()
	_move_mouse(at)
	await create_timer(0.45).timeout
	if not is_instance_valid(tooltip) or not tooltip.visible:
		push_error("Missing tooltip for " + control.name)
	elif not tooltip.is_embedded() and DisplayServer.get_name() != "headless":
		for delta: Vector2 in [Vector2.ZERO, Vector2(8, 3)]:
			_move_mouse(at + delta)
			await _frames(2)
			var mouse: Vector2i = root.position + Vector2i((root.get_screen_transform() * (at + delta)).round())
			var bounds: Rect2i = Rect2i(root.position, root.size)
			var expected: Vector2i = app._tooltip_position(mouse, tooltip.size, bounds)
			if tooltip.position.distance_to(expected) > 2:
				push_error("Tooltip at %s instead of %s" % [tooltip.position, expected])
	_move_mouse(Vector2(4, 4))
	await _frames(3)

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
			tooltip = node
	)
	app.show_menu()
	var menu: Node = app.menu_instance
	await _frames(4)
	_check_positioning()
	await _hover(menu.history_button)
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
	app.start_new_run(12345)
	app.run_instance._enter_room("combat")
	await _frames(25)
	await _hover(app.run_instance.hand_container.get_child(-1))
	await _hover(app.run_instance.deck_button)
	print("Popup tests OK")
	app.request_quit()
