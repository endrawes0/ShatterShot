extends RefCounted
class_name RunSnapshot

# Whitelist persistent data. Never deserialize property names onto arbitrary nodes.
const FIELDS: Array[String] = [
	"max_hp", "hp", "gold", "floor_index", "max_energy", "energy", "base_max_energy",
	"max_energy_bonus", "block", "starting_hand_size", "volley_ball_bonus_base",
	"shop_discount_multiplier", "shop_entry_card_bonus", "base_paddle_half_width",
	"base_paddle_speed", "damage_taken", "damage_dealt", "catches", "cards_played", "gold_earned"
]
const STATS: Array[String] = ["damage_dealt", "damage_taken", "catches", "cards_played", "gold_earned"]

static func summary(game: GameRun, victory: bool) -> Dictionary:
	var result: Dictionary = {
		"won": victory, "date": Time.get_date_string_from_system(), "seed": game.run_seed,
		"act": game.map_manager.active_act_index + 1, "floor": game.run.floor_index,
		"gold": game.run.gold, "deck_size": game.deck_manager.deck.size(),
		"difficulty": game.run.difficulty
	}
	for key: String in STATS:
		result[key] = game.run.get(key)
	return result

static func capture(game: GameRun) -> Dictionary:
	var values: Dictionary = {}
	for key: String in FIELDS:
		values[key] = game.run.get(key)
	values.difficulty = game.run.difficulty
	values.relics = game.run.relics
	var map: MapManager = game.map_manager
	return {
		"run": values, "seed": game.run_seed, "rng": game.run_rng.state,
		"bonus_rng": game.encounter_manager.bonus_rng.state,
		"act": map.active_act_index, "route": map.discovered_rooms.keys(),
		"pool": game.card_pool, "deck": game.deck_manager.deck, "next_id": game.deck_manager.next_card_instance_id,
		"draw": game.deck_manager.draw_pile.map(func(card: Dictionary) -> int: return card.id),
		"discount_purchases": game.shop_manager.shop_discount_purchases,
		"mods": game.ball_mod_counts, "active_mod": game.active_ball_mod,
		"persist": game.persist_ball_mods, "reserve": game.pending_next_encounter_bonus_balls,
		"speed_setting": game.paddle_speed_setting_multiplier,
		"width_turns": game.paddle_buff_turns, "speed_turns": game.paddle_speed_buff_turns,
		"width": float(game.paddle.half_width)
	}.duplicate(true)

static func valid(data: Dictionary) -> bool:
	for key: String in ["seed", "rng", "bonus_rng", "act", "next_id", "reserve", "width_turns", "speed_turns"]:
		if not data.get(key) is int:
			return false
	if data.seed <= 0 or data.act < 0 or data.next_id < 1 or data.reserve < 0:
		return false
	if not data.get("run") is Dictionary or not data.get("mods") is Dictionary:
		return false
	if not data.get("discount_purchases", 0) is int or data.get("discount_purchases", 0) < 0:
		return false
	if not data.get("persist") is bool or not data.get("active_mod") is String:
		return false
	for key: String in ["speed_setting", "width"]:
		if not data.get(key) is float or not is_finite(data[key]) or data[key] <= 0:
			return false
	var defaults: RunState = RunState.new()
	for key: String in FIELDS:
		var value: Variant = data.run.get(key)
		if typeof(value) != typeof(defaults.get(key)) or not is_finite(value) or value < 0:
			return false
	if data.run.hp <= 0 or data.run.hp > data.run.max_hp or data.run.get("difficulty") not in [0, 1]:
		return false
	if not data.run.get("relics") is Array or not data.get("route") is Array or not data.get("pool") is Array:
		return false
	for id: Variant in data.route + data.run.relics + data.pool:
		if not id is String or id.is_empty():
			return false
	for key: Variant in data.mods:
		if not key is String or not data.mods[key] is int or data.mods[key] < 0:
			return false
	if not data.get("deck") is Array or not data.get("draw") is Array:
		return false
	var ids: Dictionary = {}
	for card: Variant in data.deck:
		if not card is Dictionary or not card.get("id") is int or not card.get("card_id") is String:
			return false
		if ids.has(card.id) or card.id < 1 or card.id >= data.next_id or not card.get("upgraded", false) is bool:
			return false
		ids[card.id] = true
	for id: Variant in data.draw:
		if not id is int or not ids.erase(id):
			return false
	return true

# Regenerate the map from its original seed and walk the visited rooms in order.
# This also re-reveals mysteries and rebuilds the discovered edge set.
static func restore(game: GameRun, data: Dictionary) -> bool:
	var map: MapManager = game.map_manager
	if not valid(data) or data.seed != game.run_seed or data.act >= map.get_act_count():
		return false
	for card: Dictionary in data.deck:
		if not game.card_data.has(card.card_id):
			return false
	for id: String in data.pool:
		if not game.card_data.has(id):
			return false
	map.set_active_act(data.act)
	for id: String in data.route:
		if map._find_room(id).is_empty():
			map.reset_run()
			return false
		map.advance_to_room(id)
		map.reveal_current_mystery_room()
	for key: String in FIELDS:
		game.run.set(key, data.run[key])
	game.run.difficulty = data.run.difficulty
	game.run.relics.assign(data.run.relics)
	# New unlocks are appended during play. Rebuilding from the catalog may
	# yield a different order and silently change the next seeded reward.
	game.card_pool.assign(data.pool)
	var deck: DeckManager = game.deck_manager
	deck.deck.assign(data.deck.duplicate(true))
	deck.next_card_instance_id = data.next_id
	var instances: Dictionary = {}
	for card: Dictionary in deck.deck:
		instances[card.id] = card
	deck.draw_pile.clear()
	for id: int in data.draw:
		deck.draw_pile.append(instances[id])
	game.shop_manager.shop_discount_purchases = data.get("discount_purchases", 0)
	game.shop_manager.refresh_prices()
	game.ball_mod_counts = data.mods.duplicate()
	game.active_ball_mod = data.active_mod
	game.persist_ball_mods = data.persist
	game.mods_persist_checkbox.button_pressed = data.persist
	game.pending_next_encounter_bonus_balls = data.reserve
	game.paddle_buff_turns = data.width_turns
	game.paddle_speed_buff_turns = data.speed_turns
	game.paddle.set_half_width(data.width)
	game.paddle_speed_setting_multiplier = data.speed_setting
	game.apply_gameplay_settings()
	game.run_rng.state = data.rng
	game.encounter_manager.bonus_rng.state = data.bonus_rng
	game._refresh_mod_buttons()
	game._update_labels()
	return true
