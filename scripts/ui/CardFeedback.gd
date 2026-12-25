extends RefCounted
class_name CardFeedback

# Only deterministic outcomes appear as numbers. Random targets are described in words.
static func hint(game: GameRun, instance: Dictionary, data: Dictionary) -> Dictionary:
	var id: String = instance.card_id
	var run: RunState = game.run
	var reason: String = ""
	var cost: int = data.cost
	if cost > run.energy:
		reason = "Need %d more energy" % (cost - run.energy)
	elif id == "riposte" and game.card_context.find_in_hand("parry") < 0:
		reason = "Requires Parry in hand"
	elif id == "what_doesnt_kill_us" and game.card_context.find_in_hand("wound") < 0:
		reason = "Requires a Wound in hand"
	if reason != "":
		return {"allowed": false, "text": "%s   /   %s" % [data.name, reason]}
	var energy: int = run.energy - cost
	var value: int = data.get("power", 0)
	var effect: String = data.desc
	match id:
		"guard":
			var threat: int = game.encounter_manager.calculate_threat(game.act_threat_multiplier)
			effect = "Block %d → %d     Incoming %d → %d" % [run.block, run.block + value, maxi(0, threat - run.block), maxi(0, threat - run.block - value)]
		"punch", "charge":
			var damage: int = 1 + game.combat.damage_bonus
			effect = "Damage %d → %d" % [damage, damage + value]
		"twin":
			var count: int = 1 + game.combat.extra_balls
			effect = "Launches %d → %d" % [count, count + value]
		"rally":
			var deck: DeckManager = game.deck_manager
			var draw: int = mini(value, mini(DeckManager.MAX_HAND_SIZE - deck.hand.size() + 1, deck.draw_pile.size() + deck.discard_pile.size()))
			effect = "Draw %d     Hand %d → %d" % [maxi(0, draw), deck.hand.size(), deck.hand.size() - 1 + maxi(0, draw)]
		"focus", "what_doesnt_kill_us":
			energy += value
	return {"allowed": true, "text": "%s   /   Energy %d → %d     %s" % [data.name, run.energy, energy, effect]}

static func animate_play(button: Button, destination: Vector2) -> void:
	if not App.get_vfx_enabled() or not button.is_visible_in_tree():
		return
	var art: TextureRect = button.get_node("CardLayout/Art")
	var ghost: TextureRect = TextureRect.new()
	ghost.texture = art.texture
	ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ghost.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.get_parent().get_parent().add_child(ghost)
	ghost.size = art.size
	ghost.global_position = art.global_position
	ghost.pivot_offset = ghost.size * 0.5
	ghost.z_index = 12
	var tween: Tween = ghost.create_tween().set_parallel()
	tween.tween_property(ghost, "global_position", destination - ghost.pivot_offset, 0.30).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(ghost, "scale", Vector2.ONE * 0.36, 0.30)
	tween.tween_property(ghost, "modulate:a", 0.0, 0.16).set_delay(0.14)
	tween.chain().tween_callback(ghost.queue_free)
