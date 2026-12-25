# Dedicated SceneTree used only by the MCP child process.
extends SceneTree

var command_file: String = OS.get_environment("SHATTERSHOT_COMMAND")
var windowed: bool = DisplayServer.get_name() != "headless"
var last_frame: int = 0
var bonus_returns: int = 0
var bonus_heals: int = 0
var app: Node
var game: Node
var buttons: Dictionary = {}
var actions: Array[Dictionary] = []

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	app = root.get_node("App")
	node_added.connect(_track_bonus_ball)
	if windowed:
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1120, 720)
		root.title = "ShatterShot — MCP"
		process_frame.connect(_pace_frame)
	var menu: Node = load("res://scenes/MainMenu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame
	while true:
		# Block between commands so the model's thinking time costs no game time.
		var line: String
		if windowed:
			paused = true
			while not FileAccess.file_exists(command_file):
				await process_frame
			line = FileAccess.get_file_as_string(command_file)
			DirAccess.remove_absolute(command_file)
			paused = false
		else:
			line = OS.read_string_from_stdin()
		if line.is_empty():
			for child in root.get_node("Audio").get_children():
				if child is AudioStreamPlayer:
					child.stop()
			# The audio mixer runs on wall time even with fixed physics ticks.
			await process_frame
			OS.delay_msec(100)
			await process_frame
			quit()
			return
		var request: Dictionary = JSON.parse_string(line)
		var result: Dictionary = await _command(request)
		print("SHATTERSHOT ", JSON.stringify(result))

func _track_bonus_ball(node: Node) -> void:
	if node.is_in_group("bounce_balls"):
		node.caught.connect(_bonus_caught)

func _bonus_caught(_ball: Node) -> void:
	if game.post_clear_catch_active:
		bonus_heals += 1
	else:
		bonus_returns += 1

func _pace_frame() -> void:
	var remaining: int = 16667 - (Time.get_ticks_usec() - last_frame)
	if remaining > 0:
		OS.delay_usec(remaining)
	last_frame = Time.get_ticks_usec()

func _start_from_menu(seed_value: int) -> void:
	bonus_returns = 0
	bonus_heals = 0
	if app.has_run():
		app.end_run_to_menu()
	var menu: Node = app.menu_instance
	menu.start_button.pressed.emit()
	if seed_value > 0:
		menu.seed_input.text = str(seed_value)
	menu.seed_dialog.get_ok_button().pressed.emit()

func _command(request: Dictionary) -> Dictionary:
	var command: String = request.command
	if command == "new_run":
		_start_from_menu(int(request.seed))
		game = app.run_instance
		await process_frame
		await process_frame
	if not is_instance_valid(game):
		return {"phase": "MAIN_MENU", "message": "Call new_run to start."}
	var frames: int = 0
	if command == "press":
		var action: String = request.action
		if action == "end_turn" and game.state == StateManager.GameState.PLANNING and _can_launch():
			game._end_turn()
		elif action == "launch" and _can_launch():
			var key: InputEventKey = InputEventKey.new()
			key.keycode = KEY_SPACE
			key.pressed = true
			game._unhandled_input(key)
		elif buttons.has(action):
			var button: BaseButton = buttons[action]
			if button.toggle_mode:
				button.button_pressed = not button.button_pressed
			button.pressed.emit()
		else:
			return {"error": "Unavailable action. Call observe for current action IDs."}
		await process_frame
		await process_frame
		game = app.run_instance
		if not is_instance_valid(game):
			buttons.clear()
			return {"phase": "MAIN_MENU", "message": "Call new_run to start."}
	if command == "advance":
		frames = await _advance(request)
	var state: Dictionary = _snapshot()
	if command == "advance":
		state.frames_advanced = frames
	return state

func _advance(request: Dictionary) -> int:
	var initial_state: int = game.state
	var frames: int = 0
	for i in range(int(request.frames)):
		var target: Variant = request.target_x
		if request.follow_ball:
			var lowest: float = -INF
			for ball: Node in get_nodes_in_group("balls"):
				if ball.velocity.y > 0 and ball.position.y > lowest and ball.position.y < game.paddle.position.y:
					lowest = ball.position.y
					target = ball.position.x
		if target != null and (game.post_clear_catch_active or game.state in [StateManager.GameState.PLANNING, StateManager.GameState.VOLLEY]):
			var distance: float = float(target) - game.paddle.position.x
			var strength: float = minf(1.0, absf(distance) * 60.0 / game.paddle.speed)
			Input.action_press("ui_right" if distance > 0 else "ui_left", strength)
		await process_frame
		Input.action_release("ui_right")
		Input.action_release("ui_left")
		frames += 1
		if game.state != initial_state:
			break
	return frames

func _can_launch() -> bool:
	if game._actions_blocked():
		return false
	if game.state == StateManager.GameState.PLANNING:
		return true
	return game.state == StateManager.GameState.VOLLEY and game.combat.can_launch_reserve()

func _collect_buttons(node: Node) -> void:
	if node.is_queued_for_deletion():
		return
	if node is BaseButton:
		var button: BaseButton = node
		if not button.is_visible_in_tree() or button.disabled:
			return
		var id: String = str(button.get_instance_id())
		var label: String = button.text
		var description: String = button.tooltip_text
		var card_name: Label = button.get_node_or_null("CardLayout/NameFrame/NameLabel")
		if card_name:
			label = card_name.text
			description = button.get_node("CardLayout/DescFrame/DescLabel").text
		var entry: Dictionary = {"id": id, "label": label}
		if description != "":
			entry.description = description
		if button.has_meta("room_id"):
			entry.room = button.get_meta("room_id")
		if button.toggle_mode:
			entry.checked = button.button_pressed
		actions.append(entry)
		buttons[id] = button
		return
	for child in node.get_children():
		_collect_buttons(child)

func _snapshot() -> Dictionary:
	buttons.clear()
	actions.clear()
	var phase: String = StateManager.GameState.keys()[game.state]
	var state: Dictionary = {
		"phase": phase, "seed": game.run_seed, "floor": game.run.floor_index,
		"hp": game.run.hp, "max_hp": game.run.max_hp, "gold": game.run.gold, "relics": game.run.relics,
		"message": game.info_label.text, "actions": actions
	}
	if game.journey._veil.visible:
		state.message = game.journey._stack.get_child(0).text
		_collect_buttons(game.journey._veil)
	elif game.deck_panel.visible:
		state.phase = "DECK"
		_collect_buttons(game.deck_panel)
	elif game.gameover_panel.visible:
		_collect_buttons(game.gameover_panel)
	elif game.treasure_panel.visible:
		state.phase = "TREASURE"
		_collect_buttons(game.treasure_panel)
		state.rewards = game.treasure_reward_entries
	elif game.shop_panel.visible:
		state.phase = "SHOP"
		_collect_buttons(game.shop_panel)
	elif game.map_panel.visible:
		_collect_buttons(game.map_buttons)
		state.act = game.map_label.text
		var plan: Dictionary = game.map_manager.get_active_plan_summary()
		state.routes = plan.visible_edges
		var rooms: Dictionary = {}
		for room in plan.rooms:
			if room.id in plan.visible_room_ids:
				rooms[room.id] = room.type
		state.rooms = rooms
	elif game.reward_panel.visible:
		_collect_buttons(game.reward_panel)
	elif game.state in [StateManager.GameState.PLANNING, StateManager.GameState.VOLLEY]:
		if _can_launch():
			actions.append({"id": "launch", "label": "Launch ball"})
		if game.state == StateManager.GameState.PLANNING and _can_launch():
			actions.append({"id": "end_turn", "label": "End turn"})
			_collect_buttons(game.hand_container)
		_collect_buttons(game.mods_panel)
	if game.post_clear_catch_active or game.state in [StateManager.GameState.PLANNING, StateManager.GameState.VOLLEY]:
		state.merge(_combat())
	state.bonus_returns = bonus_returns
	state.bonus_heals = bonus_heals
	state.next_launch_bonus = game.pending_next_encounter_bonus_balls
	return state

func _combat() -> Dictionary:
	var paddle: Node = game.paddle
	var layout: Vector2 = app.get_layout_size()
	var balls: Array = []
	for ball: Node in game.combat.active_balls:
		balls.append([ball.position.x, ball.position.y, ball.velocity.x, ball.velocity.y, ball.damage])
	var bonus_balls: Array = []
	for ball: Node in get_nodes_in_group("bounce_balls"):
		if not ball.is_queued_for_deletion():
			bonus_balls.append([ball.position.x, ball.position.y, ball.velocity.x, ball.velocity.y, ball.damage])
	var bricks: Array = []
	for brick: Node in game.encounter_manager.get_bricks():
		var row: Array = [brick.position.x, brick.position.y, brick.hp]
		var flags: Array = brick.shielded_sides.duplicate()
		if brick.is_cursed:
			flags.append("curse")
		if brick.regen_on_drop:
			flags.append("regen")
		if brick.special != brick.Special.NONE:
			flags.append(String(brick.Special.keys()[brick.special]).to_lower())
		if brick.core_locked:
			flags.append("locked")
		if not flags.is_empty():
			row.append(flags)
		bricks.append(row)
	return {
		"energy": game.run.energy, "block": game.run.block, "pattern": game.current_pattern,
		"threat_on_drop": game.encounter_manager.threat_after_drop(game.act_threat_multiplier),
		"threat": game.encounter_manager.calculate_threat(game.act_threat_multiplier),
		"draw": game.deck_manager.draw_pile.size(), "discard": game.deck_manager.discard_pile.size(),
		"launches_left": paddle.reserve_count, "mod": game.active_ball_mod,
		"launch_damage": (1 + game.combat.damage_bonus) * game.combat.damage_multiplier, "paddle_speed": paddle.speed,
		"field": [layout.x, layout.y], "paddle": [paddle.position.x, paddle.position.y, paddle.half_width],
		"balls": balls, "bonus_balls": bonus_balls, "bricks": bricks,
		"post_clear": game.post_clear_catch_active
	}
