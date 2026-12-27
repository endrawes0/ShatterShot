extends SceneTree

const Phase = StateManager.GameState
var app: Node
var game: Node
var checks: int = 0
var failed: bool = false

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failed = true
		push_error(label)

func _fresh(room: String) -> void:
	app.start_new_run(12345)
	game = app.run_instance
	game._enter_room(room)
	await process_frame
	await process_frame

func _run() -> void:
	app = root.get_node("App")
	app.show_menu()
	app.show_help()
	var help: String = app.help_instance.get_node("Panel/HelpText").get_parsed_text()
	_check("Ricochet" in help and "Shield Bash" in help and "{catalog}" not in help, "Help reads the current card catalog")
	app.close_help()
	await _workshop()
	await _choices()
	await _feedback()
	await _relics()
	await _planning_catch_and_focus()
	app._dispose_run()
	root.get_node("Audio").stop_all_music()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if not failed:
		print("Journey tests OK (%d checks)" % checks)
	quit(1 if failed else 0)

func _workshop() -> void:
	await _fresh("rest")
	var deck: Node = game.deck_manager
	var initial: int = deck.deck.size()
	_check(game.state == Phase.REST and game.journey._buttons.size() == 3, "Workshop offers three services")
	game.journey._buttons[1].pressed.emit()
	var option: Button = game.journey._buttons[0]
	option.pressed.emit()
	option.pressed.emit()
	var upgrades: int = deck.deck.filter(func(c: Dictionary) -> bool: return c.get("upgraded", false)).size()
	_check(game.state == Phase.MAP and upgrades == 1 and deck.deck.size() == initial, "Upgrade only the selected instance")
	game._enter_room("rest")
	game.journey._buttons[2].pressed.emit()
	game.journey.choose_first()
	_check(game.state == Phase.MAP and deck.deck.size() == initial - 1, "Recycle removes one card")
	game.run.hp -= 30
	for i: int in 6:
		deck.add_card("wound")
	game._enter_room("rest")
	game.journey.choose_first()
	_check(game.run.hp == game.run.max_hp and deck.deck.size() == initial, "Recover heals and removes five wounds")
	_check(game.readout.events.front().contains("+30 HP"), "Recover records effective healing")

func _choices() -> void:
	await _fresh("event")
	var gold: int = game.run.gold
	game.journey._buttons.back().pressed.emit()
	_check(game.state == Phase.MAP and game.run.gold == gold + 12, "Safe salvage pays exactly once")
	game._enter_room("challenge")
	var floor_before: int = game.run.floor_index
	game.journey._buttons.back().pressed.emit()
	_check(game.state == Phase.MAP and game.run.floor_index == floor_before, "Decline challenge for free")
	game._enter_room("challenge")
	game.journey.choose_first()
	_check(game.current_is_elite and game.state == Phase.PLANNING and game.journey.challenge, "Challenge starts an elite")
	_check(is_equal_approx(game.act_threat_multiplier, game.act_manager.get_block_threat_multiplier() * game.balance_data.challenge_threat), "Challenge risk applied")
	var expected: int = game.run.gold + game._get_encounter_gold_reward() + game.balance_data.challenge_gold
	game._transition_event("launch_volley")
	for brick: Node in game.encounter_manager.get_bricks():
		brick.suppress_curse()
		brick.apply_damage(999)
	_check(game.run.gold == expected and not game.journey.challenge and game.run.relics.size() == 1, "Challenge pays both rewards exactly once")
	game._end_encounter()
	_check(game.run.gold == expected and game.run.relics.size() == 1, "Repeated completion ignored")

func _feedback() -> void:
	await _fresh("combat")
	var deck: Node = game.deck_manager
	var guard: int = deck.add_card_to_hand_with_instance_id("guard")
	var rally: int = deck.add_card_to_hand_with_instance_id("rally")
	var combo: int = deck.add_card_to_hand_with_instance_id("what_doesnt_kill_us")
	game._refresh_hand()
	var feedback: Script = load("res://scripts/ui/CardFeedback.gd")
	var hint: Dictionary = feedback.hint(game, deck.get_hand_instance(rally), game.card_data.rally)
	_check(hint.text.contains("Draw 1"), "Full hand preview uses the vacated slot")
	game._play_card(rally)
	_check(deck.hand.size() == 7 and deck.get_hand_instance(rally).is_empty(), "Rally replaces itself")
	var energy: int = game.run.energy
	game._play_card(combo)
	_check(game.run.energy == energy and deck.get_hand_instance(combo).size() > 0, "Rejected combo costs nothing")
	var before: int = game.readout._stats[5]
	hint = feedback.hint(game, deck.get_hand_instance(guard), game.card_data.guard)
	game._play_card(guard)
	_check(hint.text.contains("Incoming %d → %d" % [before, game.readout._stats[5]]), "Guard forecast matches net threat")
	_check(game.readout.events.front().contains("+5 block"), "Guard receipt identifies source and block")
	game._transition_event("launch_volley")
	game.journey.toggle_inventory()
	_check(game.journey.inventory_open and not game.combat.can_process() and not game.bricks_root.can_process(), "Inventory pauses active physics")
	game.journey.toggle_inventory()
	_check(game.combat.can_process() and game.bricks_root.can_process(), "Close resumes the board")
	var hp: int = game.run.hp
	var incoming: int = game.readout._stats[5]
	_check(incoming > before - 5, "Drop adds regeneration to forecast")
	game._on_ball_lost(game.combat.active_balls[0])
	_check(hp - game.run.hp == incoming, "HUD includes uncapped drop growth before block")
	_check(not deck.get_hand_instance(combo).is_empty(), "Unplayed combo survives the volley")

func _relics() -> void:
	await _fresh("event")
	for i: int in game.journey.RELICS.size():
		game.journey.grant_relic()
	var before: int = game.run.gold
	game.journey.grant_relic()
	_check(game.run.relics.size() == 6 and game.run.gold == before + 45, "Unique relics then fallback payout")
	game.journey._buttons.back().pressed.emit()
	game._enter_room("combat")
	_check(game.run.energy == game.run.max_energy + 1 and game.run.block == 3 and game.combat.damage_bonus == 1, "First turn relic effects")
	game._transition_event("launch_volley")
	var ball: Node = game.combat.active_balls[0]
	game._on_ball_caught(ball)
	game._on_ball_caught(ball)
	_check(game.run.block == 7, "Echo bell grants block only once")
	game._on_ball_lost(ball)
	_check(game.run.energy == game.run.max_energy and game.run.block == 3, "Coil ends and Bastion refreshes")

func _planning_catch_and_focus() -> void:
	app.start_new_run(12345)
	game = app.run_instance
	await process_frame
	await process_frame
	var selected: Control = root.gui_get_focus_owner()
	_check(selected != null and game.map_buttons.is_ancestor_of(selected), "Map starts with focus")
	for i: int in 2:
		var key: InputEventKey = InputEventKey.new()
		key.keycode = KEY_I
		key.pressed = true
		game._input(key)
	_check(root.gui_get_focus_owner() == selected, "Inventory returns keyboard focus to the previous map choice")
	game.run.relics.append("bastion")
	game.run.relics.append("bell")
	game._enter_room("combat")
	game.deck_manager.add_card_to_hand("shield_bash")
	game.deck_manager.add_card_to_hand("guard")
	game._refresh_hand()
	var bash: Button = game.hand_container.get_child(-2)
	var guard: Button = game.hand_container.get_child(-1)
	_check(bash.disabled and game.run.block == 3, "Bash needs more block")
	var bonus: Node = load("res://scenes/BounceBall.tscn").instantiate()
	game.bricks_root.add_child(bonus)
	bonus.caught.emit(bonus)
	_check(game.run.block == 7 and not bash.disabled, "Planning bonus catch enables Bash")
	_check("Block 7 → 12" in guard.get_meta("advice"), "Catch updates Guard forecast")
