extends SceneTree

const Phase = StateManager.GameState

var app: Node
var game: Node
var failures: int = 0
var checks: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)

func _frames(count: int) -> void:
	for i: int in count:
		await process_frame

func _fresh(room: String = "combat") -> void:
	app.start_new_run(12345)
	game = app.run_instance
	if not room.is_empty():
		game._enter_room(room)
	await _frames(2)

func _key(code: Key) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = code
	event.pressed = true
	return event

func _clear() -> void:
	# Cores may be protected on the first pass.
	for pass_index: int in 2:
		for brick: Node in game.encounter_manager.get_bricks():
			brick.suppress_curse()
			brick.apply_damage(999)

func _run() -> void:
	app = root.get_node("App")
	app.show_menu()
	await _physics()
	await _variants()
	await _volley_input()
	await _turns()
	await _overlays()
	await _shop()
	await _unlocks()
	await _late_clear()
	await _route()
	app.show_test_lab()
	game = app.run_instance
	game.test_lab_jump(Phase.ENCOUNTER_ELITE)
	_check(game.state == Phase.PLANNING and game.current_is_elite, "Test lab enters elite")
	game.test_lab_jump(Phase.SHOP)
	_check(game.state == Phase.SHOP and game.encounter_manager.calculate_threat() == 0, "Test lab clears combat before shop")
	app.start_practice("boss", 3, "boss_act3", 5)
	await _frames(3)
	game = app.run_instance
	_check(game.practice_mode and game.current_pattern == "boss_act3" and game.run.floor_index == 5, "Practice setup")
	app._dispose_run()
	for player: Node in root.get_node("Audio").get_children():
		if player is AudioStreamPlayer:
			player.stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if failures == 0:
		print("Regression tests OK (%d checks)" % checks)
	quit(0 if failures == 0 else 1)

func _physics() -> void:
	for scene: String in ["Ball", "BounceBall"]:
		var a: CharacterBody2D = load("res://scenes/Ball.tscn").instantiate()
		var b: CharacterBody2D = load("res://scenes/%s.tscn" % scene).instantiate()
		for ball: CharacterBody2D in [a, b]:
			root.add_child(ball)
			ball.launched = true
			ball.speed = 400
		if scene == "BounceBall":
			_check(b.rect.visible and b.get_node("CollisionShape2D").shape is RectangleShape2D, "Rectangular bonus")
		# This pair previously moved less than one pixel for 15 consecutive ticks.
		a.position = Vector2(400, 300)
		b.position = Vector2(416.4247, 296.0564)
		a.velocity = Vector2(323.3362, -235.4861)
		b.velocity = Vector2(-392.4841, -77.17667)
		await physics_frame
		for tick: int in 6:
			var before: Vector2 = a.position
			var other: Vector2 = b.position
			await physics_frame
			_check(before.distance_to(a.position) > 1 and other.distance_to(b.position) > 1, "Pair stuck on tick %d" % tick)
		_check(is_equal_approx(a.velocity.length(), a.speed) and is_equal_approx(b.velocity.length(), b.speed), "Pair speeds")
		a.queue_free()
		b.queue_free()
		await physics_frame

	# Opposing vertical velocities exchange their normal components at 45 degrees.
	var left: CharacterBody2D = load("res://scenes/Ball.tscn").instantiate()
	var right: CharacterBody2D = load("res://scenes/Ball.tscn").instantiate()
	root.add_child(left)
	root.add_child(right)
	left.velocity = Vector2.DOWN * left.speed
	right.velocity = Vector2.UP * right.speed
	left._resolve_pair(right, Vector2(1, -1).normalized())
	_check(absf(left.velocity.y) < 0.001 and absf(right.velocity.y) < 0.001, "A pair can depart horizontally")
	left._recover_stalled_path(1.0)
	_check(absf(left.velocity.y) < 0.001, "Leave brief shallow shots alone")
	left._recover_stalled_path(0.6)
	_check(left.velocity.y > 0 and is_equal_approx(left.speed, left.velocity.length()), "Recover a stalled path at its own speed")
	left.queue_free()
	right.queue_free()

	await _fresh()
	var ceiling: float = game.readout.BAR_HEIGHT
	var first: Node2D = game.encounter_manager.bricks[0]
	_check(first.position.y - game.brick_size.y * 0.5 > ceiling + 16, "Bank shots fit above the first row")
	for scene: String in ["Ball", "BounceBall"]:
		var shot: CharacterBody2D = load("res://scenes/%s.tscn" % scene).instantiate()
		shot.position = Vector2(first.position.x, ceiling + 16)
		game.add_child(shot)
		await physics_frame
		shot.velocity = Vector2.UP * shot.speed
		shot._move_ball(10.0 / shot.speed)
		_check(shot.velocity.y > 0 and shot.global_position.y - 8 >= ceiling, "%s rebounds below the HUD" % scene)
		shot.queue_free()
		await physics_frame

func _variants() -> void:
	var drops: Array = []
	for vfx: bool in [true, false]:
		app.set_vfx_enabled(vfx)
		await _fresh()
		var manager: Node = game.encounter_manager
		var target: Node = manager.bricks[0]
		target.setup(3, Color.WHITE, {"shielded_sides": ["left"], "regen_on_drop": true})
		var before: int = manager.calculate_threat()
		target.apply_damage_with_overkill(1, Vector2.LEFT)
		_check(manager.calculate_threat() == before, "Shield prevents damage")
		target.apply_damage(1)
		_check(manager.calculate_threat() == before - 1, "Threat tracks damage")
		target.on_ball_drop()
		_check(manager.calculate_threat() == before, "Threat tracks regeneration")
		game._transition_event("launch_volley")
		_clear()
		var spawned: Array = []
		for bonus: Node in get_nodes_in_group("bounce_balls"):
			spawned.append([bonus.position, bonus.velocity])
		drops.append(spawned)
	_check(not drops[0].is_empty() and drops[0] == drops[1], "Cosmetic settings leave seeded drops unchanged")
	app.set_vfx_enabled(true)
	await _fresh()
	var bonus: CharacterBody2D = load("res://scenes/BounceBall.tscn").instantiate()
	game.bricks_root.add_child(bonus)
	bonus.position = game.paddle.position + Vector2.DOWN * 24
	bonus.setup(Color.WHITE, Vector2.UP * 320)
	var catches: Array = []
	bonus.caught.connect(func(_ball: Node) -> void: catches.append(true))
	await _frames(5)
	_check(catches.is_empty() and bonus.velocity.y > 0, "No underside catches")
	bonus.position = game.paddle.position + Vector2.UP * 24
	bonus.velocity = Vector2.DOWN * 320
	await _frames(5)
	_check(catches.size() == 1 and bonus.velocity.y < 0, "Single catch on paddle surface")
	await _fresh()
	var cursed: Node = game.encounter_manager.bricks[0]
	cursed.is_cursed = true
	game.parry_wound_active = true
	game.riposte_wound_active = true
	var count: int = game.encounter_manager.bricks.size()
	cursed.apply_damage(999)
	_check(game.encounter_manager.bricks.size() <= count - 2 and game.deck_manager.deck.size() == 10, "Immediate Riposte")
	await _fresh()
	count = game.encounter_manager.bricks.size()
	await _frames(125)
	_check(game.encounter_manager.bricks.size() == count, "No delayed damage in the next run")

func _volley_input() -> void:
	await _fresh()
	var first: Button = game.hand_container.get_child(0)
	var second: Button = game.hand_container.get_child(1)
	first.grab_focus()
	root.push_input(_key(KEY_RIGHT))
	_check(second.has_focus(), "Arrows navigate cards during planning")
	game._unhandled_input(_key(KEY_SPACE))
	var start_x: float = game.paddle.position.x
	var right: InputEventKey = _key(KEY_RIGHT)
	Input.parse_input_event(right)
	await _frames(4)
	var release: InputEventKey = _key(KEY_RIGHT)
	release.pressed = false
	Input.parse_input_event(release)
	await _frames(2)
	_check(game.state == Phase.VOLLEY and game.paddle.position.x > start_x, "Right steers the paddle during a volley")
	_check(root.gui_get_focus_owner() == null, "Steering cannot focus a card")
	for button: Button in [first, second, game.deck_button, game.discard_button]:
		_check(button.get_focus_mode_with_override() == Control.FOCUS_NONE, "Hand and piles excluded from volley focus")
	var repeat_left: InputEventKey = _key(KEY_LEFT)
	repeat_left.echo = true
	root.push_input(repeat_left)
	_check(root.gui_get_focus_owner() == null, "Held arrows cannot focus a card")
	game.deck_button.pressed.emit()
	_check(game.deck_panel.visible, "Draw remains clickable during a volley")
	for code: Key in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
		root.push_input(_key(code))
		var focus: Control = root.gui_get_focus_owner()
		_check(focus == null or not game.hand_bar.is_ancestor_of(focus), "Preview arrows never select the hand behind it")
	game._close_deck_panel()
	game.combat.reserve = 1
	game._on_ball_lost(game.combat.active_balls[0])
	_check(game.deck_button.get_focus_mode_with_override() == Control.FOCUS_NONE, "Reserve wait keeps the hand locked")
	root.push_input(_key(KEY_LEFT))
	game._forfeit_volley()
	_check(second.has_focus(), "Returning to planning restores the saved card selection")
	root.push_input(repeat_left)
	_check(second.has_focus(), "Repeating the last steering key cannot move the next hand")
	release = _key(KEY_LEFT)
	release.pressed = false
	root.push_input(release)
	var bonus: Node = load("res://scenes/BounceBall.tscn").instantiate()
	game.bricks_root.add_child(bonus)
	bonus.setup(Color.WHITE, Vector2(0, 200))
	root.push_input(_key(KEY_LEFT))
	_check(second.has_focus(), "Steering for a surviving bonus ball leaves the hand alone")
	bonus.queue_free()
	root.push_input(release)
	root.push_input(_key(KEY_LEFT))
	_check(first.has_focus(), "Planning permits navigation again")

func _turns() -> void:
	await _fresh()
	var hand: Array = game.deck_manager.hand.duplicate(true)
	var threat: int = game.encounter_manager.calculate_threat()
	game._input(_key(KEY_TAB))
	_check(game.run.hp == 150 - threat and game.deck_manager.hand.size() == 4, "Tab ends one turn")
	_check(game.deck_manager.discard_pile == hand, "Tab discards the previous hand")
	var saved: Array = game.deck_manager.hand.duplicate(true)
	game._unhandled_input(_key(KEY_SPACE))
	game._on_ball_lost(game.combat.active_balls[0])
	_check(game.state == Phase.PLANNING and game.deck_manager.hand.size() == 7, "Volley draws up to the hand limit")
	_check(game.deck_manager.hand.slice(0, saved.size()) == saved, "Unplayed cards keep their IDs and order")
	var full_hand: Array = game.deck_manager.hand.duplicate(true)
	game.combat.extra_balls = 1
	game._unhandled_input(_key(KEY_SPACE))
	game._on_ball_lost(game.combat.active_balls[0])
	_check(game.state == Phase.VOLLEY and game.deck_manager.hand == full_hand, "Waiting for a reserve launch keeps the hand")
	game._forfeit_volley()
	_check(game.state == Phase.PLANNING and game.deck_manager.hand == full_hand, "Forfeiting a reserve keeps a full hand intact")
	game._apply_vitality(25, 30)
	game._apply_max_energy_buff(1)
	game._apply_reserve_ball_buff(1)
	game._apply_shop_entry_cards(1)
	game._apply_paddle_width_buff(10)
	game._apply_paddle_speed_buff(10)
	game.run.hp = 1
	game._end_turn()
	_check(game.state == Phase.GAME_OVER, "Defeat")
	game.restart_button.pressed.emit()
	game = app.run_instance
	game._enter_room("combat")
	_check(game.run_seed == 12345 and hand == game.deck_manager.hand, "Seeded retry")
	_check(game.run.hp == 150 and game.run.max_energy == 3 and game.run.gold == 60, "Reset stats")
	_check(game.paddle.half_width == 60 and game.paddle.speed == 420 and game.combat.extra_balls == 0 and game.run.shop_entry_card_bonus == 0, "Reset upgrades")
	var brick: Node = game.encounter_manager.bricks[0]
	brick.is_cursed = true
	brick.apply_damage(999)
	_check(game.deck_manager.deck.size() == 11, "Wound added on hit")
	game.act_transition_manager.apply_rest_rewards()
	await _frames(100)
	_check(game.deck_manager.deck.size() == 10, "Flyout cannot add a wound after rest")

func _overlays() -> void:
	await _fresh()
	game.paddle.position.x = 190
	for brick: Node in game.encounter_manager.get_bricks():
		if brick.position.x > 670:
			brick.apply_damage(999)
	var left: Node = game.encounter_manager.bricks[0]
	var pos: Vector2 = left.position
	app.show_menu()
	app.continue_run()
	game._fit_to_viewport()
	_check(game.paddle.position.x == 190 and left.position == pos, "Resume and resize preserve positions")
	game._unhandled_input(_key(KEY_SPACE))
	var ball: Node = game.combat.active_balls[0]
	_check(ball.z_index > game.playfield.z_index, "Live balls draw over the playfield")
	pos = ball.position
	game._toggle_map_preview()
	await _frames(10)
	_check(game.map_panel.visible and ball.position == pos, "Map pauses physics")
	game._toggle_map_preview()
	game._show_discard_panel()
	await _frames(10)
	_check(game.deck_panel.visible and ball.position == pos, "Discard pauses physics")
	game._close_deck_panel()
	await _frames(4)
	_check(ball.position != pos, "Resume physics")
	_clear()
	var offer: Node = game.reward_buttons.get_child(0)
	game._toggle_map_preview()
	game._toggle_map_preview()
	app.show_menu()
	app.continue_run()
	await _frames(2)
	_check(game.reward_panel.visible and is_instance_valid(offer) and game.reward_buttons.get_child(0) == offer, "Offers persist")

func _shop() -> void:
	await _fresh("shop")
	var balance: Label = game.shop_gold_label
	var inventory: Button = game.hud.get_node("Inventory")
	_check(balance.is_visible_in_tree() and balance.text == "Gold: 60", "Shop shows current gold")
	_check(balance.get_global_rect().end.x < inventory.get_global_rect().position.x, "Shop gold clears the Run button")
	var remove: Button
	for child: Button in game.shop_cards_buttons.get_children():
		if child.text.begins_with("Remove"):
			remove = child
	remove.pressed.emit()
	game._close_deck_panel()
	_check(game.run.gold == 60 and game.deck_manager.deck.size() == 10, "Free cancellation")
	remove.pressed.emit()
	var id: int = game.deck_manager.deck[0].id
	game._on_remove_card_selected(id)
	game._on_remove_card_selected(id)
	_check(game.run.gold == 30 and game.deck_manager.deck.size() == 9, "Single removal charge")
	_check(balance.is_visible_in_tree() and balance.text == "Gold: 30", "Shop balance updates after removal")
	game.run.gold = 1000
	for i: int in 5:
		game.shop_manager._handle_shop_discount()
	game._on_shop_leave_pressed()
	game._enter_room("shop")
	game.shop_manager._handle_shop_discount()
	_check(game.run.gold == 750 and game.shop_manager.shop_discount_purchases == 5, "Run discount limit")

	_check(game.shop_manager.get_reroll_price() == 12, "Rerolls respect discounts")
	game.shop_manager._handle_shop_scribe()
	game._reroll_shop_cards()
	_check(balance.text == "Gold: %d" % game.run.gold, "Reroll refreshes shop balance")
	_check(game.shop_manager.get_card_offers().size() == 3, "Reroll preserves Scribe")
	game._build_reward_buttons()
	await _frames(2)
	var offers: Array = []
	for button: Button in game.reward_buttons.get_children():
		offers.append(button.tooltip_text)
	_check(offers.size() == 3 and offers[0] != offers[1] and offers[1] != offers[2] and offers[0] != offers[2], "Distinct rewards")

func _unlocks() -> void:
	await _fresh()
	var manager: Node = game.unlock_manager
	manager.reset_progress()
	for i: int in 4:
		manager.record_card_played("bomb")
	game._play_card(game.deck_manager.add_card_to_hand_with_instance_id("bomb"))
	await _frames(45)
	game._unhandled_input(_key(KEY_SPACE))
	_check(manager.is_hand_interaction_locked() and game.state == Phase.PLANNING, "Launch blocked during unlock")
	app.show_menu()
	await _fresh()
	await _frames(155)
	_check(not manager.is_hand_interaction_locked() and game.deck_manager.hand.size() == 4, "No stale gift or lock")
	manager.load_progress()
	_check(manager.is_card_unlocked("moab"), "Unlock persisted")
	var rewards: Array[String] = ["riposte"]
	manager.enqueue_unlock_rewards(rewards)
	await _frames(160)
	_check(game.deck_manager.hand.size() == 5 and not manager.is_hand_interaction_locked(), "Normal gift completes")

func _late_clear() -> void:
	await _fresh()
	game._transition_event("launch_volley")
	game.run.hp = 1
	game._apply_volley_threat()
	_clear()
	await _frames(5)
	_check(game.state == Phase.REWARD and game.run.hp == 25 and game.run.gold == 85, "Single revive and reward")
	await _fresh("boss")
	var manager: Node = game.encounter_manager
	for i: int in 40:
		manager.drop_bricks_one_row(game.paddle.position.y - 48)
	var bottom: float = 0
	for brick: Node in manager.bricks:
		bottom = maxf(bottom, brick.position.y + 12)
	_check(bottom < game.paddle.position.y - 48, "Boss drop leaves launch lane free")
	game._transition_event("launch_volley")
	var last: Node = manager.bricks[0]
	for brick: Node in manager.get_bricks():
		if brick != last:
			brick.apply_damage(999)
	for bonus: Node in get_nodes_in_group("bounce_balls"):
		bonus.queue_free()
	last.setup(1, Color.WHITE, {})
	await _frames(2)
	var bonus: CharacterBody2D = load("res://scenes/BounceBall.tscn").instantiate()
	game.bricks_root.add_child(bonus)
	bonus.position = last.position + Vector2(0, 32)
	bonus.setup(Color.WHITE, Vector2(0, -320))
	game.run.hp = 1
	game._apply_volley_threat()
	await _frames(650)
	_check(game.map_manager.active_act_index == 1 and game.run.gold == 110 and game.run.hp == 25, "Late boss clear once")
	_check(game.act_transition_manager.current_step() == game.act_transition_manager.Step.BUFF, "Act reward after revive")

func _route() -> void:
	await _fresh("")
	var bosses: int = 0
	for action: int in 120:
		await _frames(2)
		if game.state == Phase.VICTORY:
			break
		var step: int = game.act_transition_manager.current_step()
		if step == game.act_transition_manager.Step.BUFF:
			game._toggle_map_preview()
			app.show_menu()
			app.continue_run()
			_check(game.treasure_panel.visible, "Buff selection persists")
			game.treasure_rewards.get_child(0).pressed.emit()
			continue
		elif step == game.act_transition_manager.Step.TREASURE:
			game.treasure_continue_button.pressed.emit()
			await _frames(740)
			_check(game.state == Phase.SHOP, "Intermission shop")
			continue
		match game.state:
			Phase.MAP:
				game.map_buttons.get_child(0).pressed.emit()
			Phase.PLANNING:
				game._transition_event("launch_volley")
				_clear()
				if game.current_is_boss:
					bosses += 1
					await _frames(220)
			Phase.REST:
				game.journey.choose_first()
			Phase.REWARD:
				game.reward_skip_button.pressed.emit()
			Phase.TREASURE:
				game.treasure_continue_button.pressed.emit()
			Phase.SHOP:
				game.shop_leave_button.pressed.emit()
			_:
				break
	_check(bosses == 3 and game.state == Phase.VICTORY, "Seeded route reaches victory through three bosses")
