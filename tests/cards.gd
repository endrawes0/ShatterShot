extends SceneTree

# Load combat scripts after the App autoload exists in --script mode.
var registry: Script
var context_script: Script

var checks: int = 0
var failures: int = 0
var catalog: Dictionary
var deck: DeckManager
var run: RunState
var combat: Node
var context: RefCounted

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func _run() -> void:
	var balance: CardData = load("res://data/balance/cards.tres")
	catalog = balance.card_data
	deck = DeckManager.new()
	registry = load("res://scripts/cards/CardEffectRegistry.gd")
	context_script = load("res://scripts/cards/CardContext.gd")
	combat = load("res://scripts/managers/CombatManager.gd").new()
	_catalog(balance)
	_upgrades()
	_rejections()
	_draw()
	_retain()
	_combos()
	_exhaust()
	deck.free()
	combat.free()
	await _scene()
	if failures == 0:
		print("Card tests OK (%d checks)" % checks)
	quit(0 if failures == 0 else 1)

func _deal(ids: Array[String]) -> void:
	run = RunState.new()
	combat.begin_turn(0)
	context = context_script.new(run, combat, deck)
	deck.setup(ids)
	deck.draw_cards(ids.size())

func _play(id: String) -> CardResolution:
	return registry.play(context, catalog, context.find_in_hand(id))

func _catalog(balance: CardData) -> void:
	_check(catalog.size() == 27 and balance.card_pool.size() == 26, "Complete catalog")
	_check(not balance.card_pool.has("wound"), "Wounds never offered")
	for id: String in catalog:
		var instance: Dictionary = {"card_id": id}
		var base: Dictionary = CardData.describe(catalog, instance)
		var preview: Dictionary = CardData.describe(catalog, instance, true)
		if id == "wound":
			_check(base == preview, "Wound has no preview upgrade")
			continue
		_check(balance.card_pool.count(id) == 1, id + " offered once")
		_check(base.rarity in ["common", "uncommon", "rare"], id + " rarity")
		_check(preview.name == base.name + "+" and (preview.desc != base.desc or preview.cost < base.cost), id + " preview")
		for upgraded: bool in [false, true]:
			_deal([id, "wound", "parry" if id == "riposte" else "wound"])
			run.block = 5
			var instance_id: int = context.find_in_hand(id)
			if upgraded:
				_check(deck.upgrade_card(instance_id), id + " upgraded")
			if id == "purge":
				var brick: Node = load("res://scenes/Brick.tscn").instantiate()
				root.add_child(brick)
				brick.regen_on_drop = true
				context.bricks.append(brick)
			var result: CardResolution = _play(id)
			if id == "purge":
				context.bricks.front().free()
			_check(result.error.is_empty() and context.find_in_hand(id) == -1, id + " resolves")

func _upgrades() -> void:
	_deal(["guard", "guard", "wound"])
	var chosen: int = int(deck.deck[0].id)
	_check(not deck.upgrade_card(-1) and not deck.upgrade_card(context.find_in_hand("wound")), "No invalid upgrades")
	_check(deck.upgrade_card(chosen) and not deck.can_upgrade_card(chosen) and not deck.upgrade_card(chosen), "Upgrade once")
	_check(not deck.deck[1].upgraded and not catalog.guard.has("upgraded"), "Upgrade isolated to instance")
	deck.reset_piles()
	deck.draw_cards(3)
	registry.play(context, catalog, chosen)
	_check(run.block == 8 and deck.discard_pile.front().upgraded, "Upgrade survives reset and discard")
	_check(_play("guard").error.is_empty() and run.block == 13, "Other copy still grants 5")
	_deal(["parry"])
	run.energy = 0
	deck.upgrade_card(context.find_in_hand("parry"))
	_check(_play("parry").parry and run.energy == 0, "Cost upgrade affects play")

func _rejections() -> void:
	_deal(["what_doesnt_kill_us", "purge", "riposte", "shield_bash", "bomb", "unknown"])
	var before: Array = deck.hand.duplicate(true)
	run.energy = 2
	for id: String in ["what_doesnt_kill_us", "purge", "riposte", "shield_bash", "unknown", "missing"]:
		_check(not _play(id).error.is_empty(), id + " rejected")
	_check(run.energy == 2 and deck.hand == before and deck.discard_pile.is_empty(), "Rejections cost nothing")
	run.energy = 1
	_check(not _play("bomb").error.is_empty() and run.energy == 1 and deck.hand == before, "Unaffordable play rejected")

func _draw() -> void:
	_deal(["rally", "guard", "guard", "guard", "guard", "guard", "guard"])
	deck.add_card("focus")
	_play("rally")
	_check(deck.hand.size() == 7 and context.find_in_hand("focus") != -1, "Full hand Rally replaces itself")
	_check(deck.discard_pile.size() == 1 and deck.discard_pile.front().card_id == "rally", "Rally discarded once")
	_deal(["rally", "guard"])
	_play("guard")
	_play("rally")
	_check(deck.hand.size() == 1 and context.find_in_hand("guard") != -1, "Reshuffle cannot redraw resolving Rally")
	_deal(["quickdraw"])
	deck.add_card("twin")
	_play("quickdraw")
	_check(run.block == 3 and context.find_in_hand("twin") != -1, "Quickdraw draws and protects")

func _retain() -> void:
	_deal(["charge"])
	var id: int = context.find_in_hand("charge")
	deck.begin_turn(4)
	_check(CardData.describe(catalog, deck.get_hand_instance(id)).power == 2, "Retained Charge gains power")
	deck.begin_turn(4)
	deck.begin_turn(4)
	deck.begin_turn(4)
	_play("charge")
	_check(combat.damage_bonus == 4 and run.energy == 2, "Charge caps at four damage")
	deck.draw_cards(1)
	_check(not deck.get_hand_instance(id).has("charge"), "Redraw loses charge")
	deck.begin_turn(0)
	deck.discard_hand()
	_check(not deck.deck.front().has("charge"), "Tab loses charge")
	deck.draw_cards(1)
	deck.begin_turn(0)
	deck.reset_piles()
	_check(not deck.deck.front().has("charge"), "New room loses charge")

func _combos() -> void:
	_deal(["parry", "riposte"])
	var result: CardResolution = _play("riposte")
	_check(result.parry and result.riposte and deck.discard_pile.size() == 2, "Riposte consumes Parry")
	_deal(["what_doesnt_kill_us", "wound", "wound"])
	_play("what_doesnt_kill_us")
	_check(run.energy == 4 and deck.deck.size() == 2, "Convert one Wound into energy")
	_play("wound")
	_check(run.energy == 3 and deck.deck.size() == 1 and deck.hand.is_empty(), "Wound permanently removed")
	_deal(["guard", "shield_bash"])
	_play("guard")
	_play("shield_bash")
	_check(run.block == 0 and combat.damage_bonus == 2, "Guard feeds Shield Bash")
	_deal(["fortify", "capacitor"])
	_play("fortify")
	_play("capacitor")
	_check(run.energy == 0 and run.block == 12, "Fortify protects immediately")
	context.apply_threat(5)
	run.begin_turn()
	context.begin_turn()
	_check(run.block == 7 and run.energy == 5, "Fortify retains only unused block")
	context.apply_threat(0)
	run.begin_turn()
	context.begin_turn()
	_check(run.block == 0 and run.energy == 3, "Next turn bonuses expire")
	_deal(["last_stand"])
	run.hp = 75
	_play("last_stand")
	_check(run.block == 12, "Last Stand at half HP")
	_deal(["fortify"])
	_play("fortify")
	_check(context.apply_threat(15) == 3, "Fortify passes through excess damage")
	run.begin_turn()
	context.begin_turn()
	_check(run.block == 0, "No retention when block is spent")
	_deal(["overclock", "punch", "slow"])
	_play("overclock")
	_play("punch")
	_play("slow")
	_check(combat.damage_multiplier == 2 and combat.speed_multiplier == 1.4, "Overclock combines with Slow")
	_deal(["slow", "overclock"])
	_play("slow")
	_play("overclock")
	_check(combat.speed_multiplier == 1.4, "Speed effects independent of play order")

func _exhaust() -> void:
	_deal(["barrage"])
	_play("barrage")
	deck.draw_cards(7)
	_check(combat.extra_balls == 2 and combat.damage_bonus == 1 and deck.hand.is_empty(), "Barrage exhausts")
	deck.reset_piles()
	deck.draw_cards(7)
	_check(context.find_in_hand("barrage") != -1 and deck.hand.size() == 1, "Exhausted card returns next encounter")

func _board(game: Node) -> void:
	var ids: Array[String] = ["purge", "cascade"]
	game.deck_manager.setup(ids)
	game.deck_manager.draw_cards(2)
	game.run.energy = 4
	var bricks: Array[Node] = game.encounter_manager.get_bricks()
	for index: int in bricks.size():
		var brick: Node = bricks[index]
		brick.regen_on_drop = index < 4
		brick.is_cursed = false
		brick.hp = 10
		brick.regen_amount = 1
	game._play_card(game.card_context.find_in_hand("purge"))
	game.encounter_manager.regen_bricks_on_drop()
	var regenerated: int = 0
	for brick: Node in bricks:
		if brick.hp == 11:
			regenerated += 1
	_check(regenerated == 1 and game.run.energy == 3, "Purge removes exactly three regen effects, remaining regen uncapped")
	game._play_card(game.card_context.find_in_hand("cascade"))
	_check(game.run.energy == 0, "Cascade costs three")
	var neighbor: Node2D = bricks[3]
	neighbor.position = bricks[2].position + Vector2(60, 0)
	var previous: int = neighbor.hp
	for index: int in 2:
		bricks[index].apply_damage(999)
	_check(neighbor.hp == previous, "No premature Cascade")
	bricks[2].apply_damage(999)
	_check(neighbor.hp == previous - 1 and game.card_context.cascade_count == 0, "Third destruction blasts neighbors")
	# Nested deaths should count toward another blast and still clear once.
	var remaining: Array[Node] = game.encounter_manager.get_bricks()
	for brick: Node in remaining:
		brick.hp = 1
		brick.position = Vector2(400, 200)
	for index: int in 3:
		remaining[index].apply_damage(1)
	_check(game.encounter_manager.check_victory() and game.post_clear_catch_active, "Cascade chain clears the room")

func _scene() -> void:
	var app: Node = root.get_node("App")
	app.show_menu()
	app.start_new_run(12345)
	var game: Node = app.run_instance
	game._enter_room("combat")
	await process_frame
	var ids: Array[String] = ["ricochet", "salvage", "magnet", "what_doesnt_kill_us"]
	game.deck_manager.setup(ids)
	game.deck_manager.draw_cards(ids.size())
	game._play_card(game.card_context.find_in_hand("what_doesnt_kill_us"))
	_check(game.run.energy == 3 and game.deck_manager.hand.size() == 4, "Main rejects missing Wound")
	game.run.energy = 5
	for id: String in ["ricochet", "salvage", "magnet"]:
		game._play_card(game.card_context.find_in_hand(id))
	_check(game.run.energy == 0, "Ricochet, Salvage and Magnet cost five together")
	var gold: int = game.run.gold
	var normal: CharacterBody2D = load("res://scenes/Ball.tscn").instantiate()
	var bonus: CharacterBody2D = load("res://scenes/BounceBall.tscn").instantiate()
	game.add_child(normal)
	game.bricks_root.add_child(bonus)
	bonus.global_position = game.paddle.global_position + Vector2(-100, -100)
	bonus.setup(Color.WHITE, Vector2(0, 250))
	bonus._physics_process(0.016)
	_check(bonus.velocity.x > 0 and is_equal_approx(bonus.velocity.length(), 250.0), "Nearby bonus curves toward paddle at constant speed")
	bonus.velocity = Vector2(0, 250)
	bonus.global_position = game.paddle.global_position + Vector2(-400, -100)
	bonus._steer_toward(game.paddle.global_position, game.card_context.magnet_radius, 0.016)
	_check(bonus.velocity.x == 0, "Distant bonus unaffected")
	game._on_ball_caught(normal)
	game._on_ball_caught(normal)
	_check(normal.damage == 3 and normal.base_damage == 1 and game.run.gold == gold, "Ricochet stacks on each normal catch")
	bonus.caught.emit(bonus)
	_check(bonus.damage == 2 and game.run.gold == gold + 2, "Separate bonus stack and first Salvage payment")
	bonus.caught.emit(bonus)
	_check(game.run.gold == gold + 4 and bonus.damage == 3, "Salvage pays every bonus catch")
	normal.free()
	game._start_turn()
	_check(bonus.damage == 1 and game.card_context.magnet_radius == 0, "Volley effects expire on surviving bonus balls")
	var attacks: Array[String] = ["overclock", "punch"]
	game.deck_manager.setup(attacks)
	game.deck_manager.draw_cards(2)
	for id: String in attacks:
		game._play_card(game.card_context.find_in_hand(id))
	game.combat.launch(Vector2.ZERO, 1.0, "", {})
	var launched: Node = game.combat.active_balls.front()
	_check(launched.damage == 4 and launched.speed == 640, "Overclock doubles final launch speed and damage")
	game.combat.clear()
	game._start_turn()
	_check(game.combat.damage_multiplier == 1 and game.combat.speed_multiplier == 1, "Overclock expires")
	_board(game)
	app._dispose_run()
	for player: Node in root.get_node("Audio").get_children():
		if player is AudioStreamPlayer:
			player.stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
