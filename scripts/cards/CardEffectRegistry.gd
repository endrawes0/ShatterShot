extends RefCounted

# Resolve requirements before committing energy or moving cards. Return only
# the scene commands and feedback that need to be handled by the caller.
static func play(context: CardContext, catalog: Dictionary, instance_id: int) -> CardResolution:
	var result: CardResolution = CardResolution.new()
	var instance: Dictionary = context.deck.get_hand_instance(instance_id)
	var card: Dictionary = CardData.describe(catalog, instance)
	if card.is_empty():
		return result.reject("Card unavailable.")
	result.card_id = String(instance["card_id"])
	var cost: int = int(card["cost"])
	if context.run.energy < cost:
		return result.reject("Not enough energy.")
	var power: int = int(card.get("power", 0))
	var draw_count: int = 0
	match result.card_id:
		"punch", "charge":
			context.combat.damage_bonus += power
		"twin":
			context.combat.extra_balls += power
		"guard":
			context.run.block += power
		"widen":
			result.widen_turns = power
		"bomb", "moab":
			result.destroy_count = power
		"parry":
			result.parry = true
		"rally":
			draw_count = power
		"riposte":
			var parry_id: int = context.find_in_hand("parry")
			if parry_id == -1:
				return result.reject("Riposte requires a Parry in hand.")
			context.deck.discard_card_instance(parry_id)
			result.parry = true
			result.riposte = true
		"focus":
			context.run.energy += power
		"haste":
			result.haste_turns = power
		"slow", "magnet":
			if result.card_id == "magnet":
				result.widen_turns = power
			context.combat.speed_multiplier = minf(context.combat.speed_multiplier, 0.7)
		"what_doesnt_kill_us":
			var wound_id: int = context.find_in_hand("wound")
			if wound_id == -1:
				return result.reject("Requires a Wound in hand.")
			context.deck.remove_card_instance_from_all(wound_id)
			context.run.energy += power
			result.message = "Wound removed. +%d energy." % power
		"ricochet":
			context.return_damage += power
		"salvage":
			context.salvage_gold += power
		"overclock":
			context.run.energy += power
			context.deck.add_card("wound")
		"fortify":
			context.run.block += power
			context.next_block += power
		"purge":
			var removed: int = 0
			for target: Dictionary in context.deck.hand.duplicate():
				if target["card_id"] == "wound":
					context.deck.remove_card_instance_from_all(int(target["id"]))
					removed += 1
			if removed == 0:
				return result.reject("Requires a Wound in hand.")
			context.run.block += removed * power
			result.message = "Purged %d. +%d block." % [removed, removed * power]
		"cascade":
			result.destroy_count = power + mini(3, context.combat.extra_balls)
		"shield_bash":
			if context.run.block < 5:
				return result.reject("Shield Bash requires 5 block.")
			context.run.block -= 5
			context.combat.damage_bonus += power
		"quickdraw":
			context.run.block += power
			draw_count = 1
		"barrage":
			context.combat.extra_balls += power
			context.combat.damage_bonus += 1
		"last_stand":
			context.run.block += power * (3 if context.run.hp * 2 <= context.run.max_hp else 1)
		"capacitor":
			context.next_energy += power
		"wound":
			result.message = "Wound removed from your deck."
		_:
			return result.reject("Unknown card.")
	context.run.energy -= cost
	if result.card_id == "wound":
		context.deck.remove_card_instance_from_all(instance_id)
	else:
		context.deck.finish_play(instance_id, draw_count, bool(card.get("exhaust", false)))
	return result
