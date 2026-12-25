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
			var result: CardResolution = _play(id)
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
	_play("charge")
	_check(combat.damage_bonus == 3, "Charge caps at two bonuses")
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
	_deal(["purge", "wound", "wound", "shield_bash"])
	_play("purge")
	_play("shield_bash")
	_check(deck.deck.size() == 2 and run.block == 5 and combat.damage_bonus == 2, "Purge feeds Shield Bash")
	_deal(["fortify", "capacitor"])
	_play("fortify")
	_play("capacitor")
	_check(run.energy == 0 and run.block == 7, "Fortify protects immediately")
	run.begin_turn()
	context.begin_turn()
	_check(run.block == 7 and run.energy == 5, "Next turn gains both bonuses")
	run.begin_turn()
	context.begin_turn()
	_check(run.block == 0 and run.energy == 3, "Next turn bonuses expire")
	_deal(["last_stand"])
	run.hp = 75
	_play("last_stand")
	_check(run.block == 12, "Last Stand at half HP")
	_deal(["barrage", "cascade"])
	run.energy = 4
	_play("barrage")
	_check(combat.extra_balls == 2 and combat.damage_bonus == 1 and _play("cascade").destroy_count == 4, "Launches amplify Cascade")

func _exhaust() -> void:
	_deal(["overclock"])
	_play("overclock")
	deck.draw_cards(7)
	_check(run.energy == 5 and deck.hand.size() == 1 and context.find_in_hand("wound") != -1, "Overclock adds Wound and exhausts")
	deck.reset_piles()
	deck.draw_cards(7)
	_check(context.find_in_hand("overclock") != -1 and deck.hand.size() == 2, "Exhausted card returns next encounter")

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
	for id: String in ["ricochet", "salvage", "magnet"]:
		game._play_card(game.card_context.find_in_hand(id))
	_check(game.paddle.half_width == game.run.base_paddle_half_width + 30 and game.combat.speed_multiplier == 0.7, "Magnet buffs paddle and slows balls")
	var gold: int = game.run.gold
	var normal: CharacterBody2D = load("res://scenes/Ball.tscn").instantiate()
	var bonus: CharacterBody2D = load("res://scenes/BounceBall.tscn").instantiate()
	game.add_child(normal)
	game.add_child(bonus)
	game._on_ball_caught(normal)
	_check(normal.damage == 2 and normal.base_damage == 1 and game.run.gold == gold, "Ricochet changes return only")
	game._on_ball_caught(bonus)
	game._on_ball_caught(bonus)
	_check(game.run.gold == gold + 8, "Salvage pays only once on bonus catches")
	game._start_turn()
	_check(game.card_context.return_damage == 0 and game.paddle.half_width == game.run.base_paddle_half_width, "Volley effects expire")
	app._dispose_run()
	for player: Node in root.get_node("Audio").get_children():
		if player is AudioStreamPlayer:
			player.stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
