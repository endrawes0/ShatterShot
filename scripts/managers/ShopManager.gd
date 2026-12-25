extends Node
class_name ShopManager

signal purchase_completed
signal purchase_failed(reason: String)

var hud_controller: HudController
var shop_cards_buttons: Container
var shop_buffs_buttons: Container
var shop_ball_mods_buttons: Container

var card_data: Dictionary = {}
var card_price: int = 0
var max_card_offers: int = 0
var remove_price: int = 0
var upgrade_price: int = 0
var upgrade_hand_bonus: int = 0
var max_hand_size: int = 0
var vitality_price: int = 0
var vitality_max_hp_bonus: int = 0
var vitality_heal: int = 0
var energy_buff_price: int = 0
var energy_buff_bonus: int = 0
var paddle_width_price: int = 0
var paddle_width_bonus: float = 0.0
var paddle_speed_price: int = 0
var paddle_speed_bonus_percent: float = 0.0
var reserve_ball_price: int = 0
var reserve_ball_bonus: int = 0
var shop_discount_price: int = 0
var shop_discount_percent: float = 0.0
var shop_discount_max: int = 0
var shop_discount_purchases: int = 0
var shop_entry_card_price: int = 0
var shop_entry_card_count: int = 0
var reroll_base_price: int = 0
var reroll_multiplier: float = 1.0
var ball_mod_data: Dictionary = {}
var ball_mod_order: Array[String] = []
var ball_mod_counts: Dictionary = {}
var ball_mod_colors: Dictionary = {}

var _game: GameRun
var card_offers: Array[String] = []
var reroll_count: int = 0

func setup(game: GameRun) -> void:
	_game = game
	hud_controller = game.hud_controller
	shop_cards_buttons = game.shop_cards_buttons
	shop_buffs_buttons = game.shop_buffs_buttons
	shop_ball_mods_buttons = game.shop_ball_mods_buttons
	card_data = game.card_data
	ball_mod_data = game.ball_mod_data
	ball_mod_order = game.ball_mod_order
	ball_mod_counts = game.ball_mod_counts
	ball_mod_colors = game.ball_mod_colors
	var config: Dictionary = game.balance_data.shop_data
	max_card_offers = config.max_cards
	upgrade_hand_bonus = config.upgrade_hand_bonus
	max_hand_size = config.max_hand_size
	vitality_max_hp_bonus = config.vitality_max_hp_bonus
	vitality_heal = config.vitality_heal
	energy_buff_bonus = config.energy_bonus
	paddle_width_bonus = config.paddle_width_bonus
	paddle_speed_bonus_percent = config.paddle_speed_bonus_percent
	reserve_ball_bonus = config.reserve_ball_bonus
	shop_discount_price = config.discount_price
	shop_discount_percent = config.discount_percent
	shop_discount_max = config.discount_max
	shop_entry_card_count = config.entry_card_count
	reroll_base_price = config.reroll_base_price
	reroll_multiplier = config.reroll_multiplier
	refresh_prices()

func _price(base: int) -> int:
	return maxi(1, roundi(base * _game.run.shop_discount_multiplier)) if base > 0 else base

func refresh_prices() -> void:
	var config: Dictionary = _game.balance_data.shop_data
	card_price = _price(config.card_price)
	remove_price = _price(config.remove_price)
	upgrade_price = _price(config.upgrade_price)
	vitality_price = _price(config.vitality_price)
	energy_buff_price = _price(config.energy_price)
	paddle_width_price = _price(config.paddle_width_price)
	paddle_speed_price = _price(config.paddle_speed_price)
	reserve_ball_price = _price(config.reserve_ball_price)
	shop_entry_card_price = _price(config.entry_card_price)

func confirm_removal(deck: DeckManager, instance_id: int) -> String:
	if not _game._can_afford(remove_price):
		return ""
	for card: Dictionary in deck.deck:
		if card.id == instance_id:
			deck.remove_card_instance_from_all(instance_id)
			_game._spend_gold(remove_price, "Removed " + card_data[card.card_id].name)
			_game._update_labels()
			purchase_completed.emit()
			return card.card_id
	return ""

func reset_offers(pick_card: Callable, offer_count: int = 2) -> void:
	reroll_count = 0
	card_offers = _roll_shop_card_offers(pick_card, offer_count)

func reroll_offers(pick_card: Callable, offer_count: int = 2) -> void:
	reroll_count += 1
	card_offers = _roll_shop_card_offers(pick_card, offer_count)

func add_card_offers(pick_card: Callable, offer_count: int = 1) -> Array[String]:
	var remaining: int = offer_count
	if max_card_offers > 0:
		remaining = min(remaining, max_card_offers - card_offers.size())
	if remaining <= 0:
		return []
	var offers: Array[String] = _roll_shop_card_offers(pick_card, remaining)
	for card_id in offers:
		card_offers.append(card_id)
	return offers

func get_card_offers() -> Array[String]:
	return card_offers.duplicate()

func get_reroll_price() -> int:
	var multiplier_value: float = pow(reroll_multiplier, reroll_count)
	return _price(roundi(float(reroll_base_price) * multiplier_value))

func _get_discount_remaining() -> int:
	if shop_discount_max <= 0:
		return -1
	return max(0, shop_discount_max - shop_discount_purchases)

func build_shop_buttons() -> void:
	if shop_cards_buttons == null or shop_buffs_buttons == null or shop_ball_mods_buttons == null:
		return
	_clear_shop_buttons()
	build_shop_card_buttons()
	_build_shop_buff_buttons()
	_build_shop_mod_buttons()

func build_shop_card_buttons() -> void:
	_clear_shop_card_buttons()
	if shop_cards_buttons == null or hud_controller == null:
		return
	var reroll_price: int = get_reroll_price()
	for card_id in card_offers:
		var shop_card_id := card_id
		var button := hud_controller.create_card_button(card_id)
		var card_button := button
		hud_controller.set_card_button_desc(button, "%s\nPrice: %dg" % [card_data[card_id]["desc"], card_price])
		button.pressed.connect(func() -> void:
			if card_button.is_queued_for_deletion():
				return
			if _game._can_afford(card_price):
				_game._spend_gold(card_price, card_data[shop_card_id].name)
				_game.deck_manager.add_card(shop_card_id)
				_remove_card_offer(shop_card_id)
				_game._set_info_text("Purchased %s." % card_data[shop_card_id]["name"])
				_game._update_labels()
				card_button.queue_free()
				purchase_completed.emit()
			else:
				_game._set_info_text("Not enough gold.")
				purchase_failed.emit("gold")
		)
		shop_cards_buttons.add_child(button)
	var remove := Button.new()
	remove.text = "Remove a card (%dg)" % remove_price
	remove.pressed.connect(func() -> void:
		var deck_size: int = _game.deck_manager.deck.size()
		if _game._can_afford(remove_price) and deck_size > 0:
			_game._show_remove_card_panel()
		else:
			_game._set_info_text("Cannot remove.")
			purchase_failed.emit("remove")
	)
	App.apply_neutral_button_style(remove)
	App.bind_button_feedback(remove)
	shop_cards_buttons.add_child(remove)
	var reroll := Button.new()
	reroll.text = "Reroll Cards (%dg)" % reroll_price
	reroll.pressed.connect(_game._reroll_shop_cards)
	App.apply_neutral_button_style(reroll)
	App.bind_button_feedback(reroll)
	shop_cards_buttons.add_child(reroll)

func _build_shop_buff_buttons() -> void:
	if shop_buffs_buttons == null:
		return
	var upgrade_text := "Upgrade starting hand (+%d) (%dg)" % [upgrade_hand_bonus, upgrade_price]
	if max_hand_size > 0:
		var hand_remaining: int = _get_hand_remaining()
		upgrade_text = "%s (%d remaining)" % [upgrade_text, hand_remaining]
	_add_shop_buff_button(
		upgrade_text,
		Callable(self, "_handle_upgrade_hand"),
		_is_hand_maxed(),
		"Starting hand is at max size."
	)

	var vitality_text := "Vitality (+%d max HP, heal %d) (%dg)" % [
		vitality_max_hp_bonus,
		vitality_heal,
		vitality_price
	]
	_add_shop_buff_button(vitality_text, Callable(self, "_handle_vitality"))

	if energy_buff_bonus > 0:
		var max_energy_remaining: int = _get_energy_remaining()
		var energy_text := "Surge (+%d max energy) (%dg)" % [energy_buff_bonus, energy_buff_price]
		energy_text = "%s (%d remaining)" % [energy_text, max(0, max_energy_remaining)]
		_add_shop_buff_button(
			energy_text,
			Callable(self, "_handle_surge"),
			max_energy_remaining <= 0,
			"Max energy bonus is capped at 2."
		)

	if paddle_width_bonus > 0.0:
		var width_text := "Wider Paddle (+%d width) (%dg)" % [int(round(paddle_width_bonus)), paddle_width_price]
		_add_shop_buff_button(width_text, Callable(self, "_handle_paddle_width"))

	if paddle_speed_bonus_percent > 0.0:
		var speed_text := "Paddle Speed (+%d%%) (%dg)" % [int(round(paddle_speed_bonus_percent)), paddle_speed_price]
		_add_shop_buff_button(speed_text, Callable(self, "_handle_paddle_speed"))

	if reserve_ball_bonus > 0:
		var reserve_remaining: int = _get_reserve_remaining()
		var reserve_text := "Reserve Ball (+%d per volley) (%dg)" % [reserve_ball_bonus, reserve_ball_price]
		reserve_text = "%s (%d remaining)" % [reserve_text, max(0, reserve_remaining)]
		_add_shop_buff_button(
			reserve_text,
			Callable(self, "_handle_reserve_ball"),
			reserve_remaining <= 0,
			"Reserve ball bonus is maxed out."
		)

	if shop_discount_percent > 0.0:
		var remaining_discounts: int = _get_discount_remaining()
		var discount_text := "Shop Discount (-%d%% prices) (%dg)" % [int(round(shop_discount_percent)), shop_discount_price]
		if shop_discount_max > 0:
			discount_text = "%s (%d remaining)" % [discount_text, remaining_discounts]
		var discount_disabled := shop_discount_max > 0 and remaining_discounts <= 0
		_add_shop_buff_button(
			discount_text,
			Callable(self, "_handle_shop_discount"),
			discount_disabled,
			"Shop discounts are maxed out."
		)

	if shop_entry_card_count > 0:
		var remaining_offers: int = _get_entry_remaining()
		var entry_text := "Shop Scribe (+%d card on entry) (%dg)" % [shop_entry_card_count, shop_entry_card_price]
		if max_card_offers > 0:
			entry_text = "%s (%d remaining)" % [entry_text, max(0, remaining_offers)]
		var entry_disabled := max_card_offers > 0 and remaining_offers <= 0
		_add_shop_buff_button(
			entry_text,
			Callable(self, "_handle_shop_scribe"),
			entry_disabled,
			"Shop is at max card offers."
		)

func _build_shop_mod_buttons() -> void:
	if shop_ball_mods_buttons == null:
		return
	for mod_id in ball_mod_order:
		var count: int = int(ball_mod_counts.get(mod_id, 0))
		var mod: Dictionary = ball_mod_data[mod_id]
		var shop_mod_id := mod_id
		var cost: int = _price(mod["cost"])
		var button := Button.new()
		if count > 0:
			button.text = "%s x%d (+1) (%dg)" % [mod["name"], count, cost]
		else:
			button.text = "%s x0 (+1) (%dg)" % [mod["name"], cost]
		button.tooltip_text = mod["desc"]
		if ball_mod_colors.has(mod_id):
			button.self_modulate = ball_mod_colors[mod_id]
		button.pressed.connect(func() -> void:
			if _game._can_afford(cost):
				_game._spend_gold(cost, mod.name)
				var new_count: int = int(ball_mod_counts.get(shop_mod_id, 0)) + 1
				ball_mod_counts[shop_mod_id] = new_count
				_game._set_info_text("%s buff acquired." % mod["name"])
				_game._refresh_mod_buttons()
				_game._update_labels()
				button.text = "%s x%d (+1) (%dg)" % [mod["name"], new_count, cost]
				purchase_completed.emit()
			else:
				_game._set_info_text("Not enough gold.")
				purchase_failed.emit("gold")
		)
		App.apply_neutral_button_style(button)
		App.bind_button_feedback(button)
		shop_ball_mods_buttons.add_child(button)

func _get_hand_remaining() -> int:
	if max_hand_size <= 0:
		return 0
	return max(0, max_hand_size - _game.run.starting_hand_size)

func _is_hand_maxed() -> bool:
	return max_hand_size > 0 and _game.run.starting_hand_size >= max_hand_size

func _get_energy_remaining() -> int:
	return max(0, 2 - _game.run.max_energy_bonus)

func _get_reserve_remaining() -> int:
	return max(0, 1 - _game.run.volley_ball_bonus_base)

func _get_entry_remaining() -> int:
	if max_card_offers <= 0:
		return 0
	return maxi(0, max_card_offers - maxi(card_offers.size(), 2 + _game.run.shop_entry_card_bonus))

func _handle_upgrade_hand() -> void:
	if _is_hand_maxed():
		_game._set_info_text("Starting hand is at max size.")
		purchase_failed.emit("hand_max")
		return
	_attempt_purchase(upgrade_price, func() -> void:
		var new_size: int = _game._upgrade_starting_hand(upgrade_hand_bonus)
		_game._set_info_text("Starting hand increased to %d." % new_size)
		_game._build_shop_buttons()
	)

func _handle_vitality() -> void:
	_attempt_purchase(vitality_price, func() -> void:
		var new_max: int = _game._apply_vitality(vitality_max_hp_bonus, vitality_heal)
		_game._set_info_text("Max HP increased to %d." % new_max)
	)

func _handle_surge() -> void:
	if _game.run.max_energy_bonus >= 2:
		_game._set_info_text("Max energy bonus is capped.")
		purchase_failed.emit("energy_max")
		return
	_attempt_purchase(energy_buff_price, func() -> void:
		var new_max: int = _game._apply_max_energy_buff(energy_buff_bonus)
		_game._set_info_text("Max energy increased to %d." % new_max)
		_game._build_shop_buttons()
	)

func _handle_paddle_width() -> void:
	_attempt_purchase(paddle_width_price, func() -> void:
		var new_width: float = _game._apply_paddle_width_buff(paddle_width_bonus)
		_game._set_info_text("Base paddle width increased to %d." % int(round(new_width)))
	)

func _handle_paddle_speed() -> void:
	_attempt_purchase(paddle_speed_price, func() -> void:
		var new_speed: float = _game._apply_paddle_speed_buff(paddle_speed_bonus_percent)
		_game._set_info_text("Paddle speed increased to %d." % int(round(new_speed)))
	)

func _handle_reserve_ball() -> void:
	if _game.run.volley_ball_bonus_base >= 1:
		_game._set_info_text("Reserve ball bonus is maxed out.")
		purchase_failed.emit("reserve_max")
		return
	_attempt_purchase(reserve_ball_price, func() -> void:
		var new_bonus: int = _game._apply_reserve_ball_buff(reserve_ball_bonus)
		_game._set_info_text("Reserve balls per volley increased to %d." % new_bonus)
		_game._build_shop_buttons()
	)

func _handle_shop_discount() -> void:
	var remaining: int = _get_discount_remaining()
	if shop_discount_max > 0 and remaining <= 0:
		_game._set_info_text("Shop discounts are maxed out.")
		purchase_failed.emit("discount_max")
		return
	_attempt_purchase(shop_discount_price, func() -> void:
		shop_discount_purchases += 1
		_game._apply_shop_discount(shop_discount_percent)
		_game._set_info_text("Shop prices discounted by %d%%." % int(round(shop_discount_percent)))
	)

func _handle_shop_scribe() -> void:
	if max_card_offers > 0 and _get_entry_remaining() == 0:
		_game._set_info_text("Shop has the max card offers.")
		purchase_failed.emit("max_cards")
		return
	_attempt_purchase(shop_entry_card_price, func() -> void:
		_game._apply_shop_entry_cards(shop_entry_card_count)
	)

func _attempt_purchase(price: int, on_success: Callable, fail_reason: String = "gold", fail_text: String = "Not enough gold.") -> void:
	var affordable: bool = _game._can_afford(price)
	if affordable:
		_game._spend_gold(price)
		if on_success.is_valid():
			on_success.call()
			_game.readout.record(_game.info_label.text)
		_game._update_labels()
		purchase_completed.emit()
	else:
		_game._set_info_text(fail_text)
		purchase_failed.emit(fail_reason)

func _add_shop_buff_button(text: String, pressed_action: Callable, is_disabled: bool = false, tooltip_text: String = "") -> Button:
	var button := Button.new()
	button.text = text
	if is_disabled:
		button.disabled = true
		if tooltip_text != "":
			button.tooltip_text = tooltip_text
	if pressed_action.is_valid():
		button.pressed.connect(pressed_action)
	App.apply_neutral_button_style(button)
	App.bind_button_feedback(button)
	shop_buffs_buttons.add_child(button)
	return button

func _clear_shop_buttons() -> void:
	if shop_cards_buttons == null or shop_buffs_buttons == null or shop_ball_mods_buttons == null:
		return
	for child in shop_cards_buttons.get_children():
		child.queue_free()
	for child in shop_buffs_buttons.get_children():
		child.queue_free()
	for child in shop_ball_mods_buttons.get_children():
		child.queue_free()

func _clear_shop_card_buttons() -> void:
	if shop_cards_buttons == null:
		return
	for child in shop_cards_buttons.get_children():
		child.queue_free()

func _roll_shop_card_offers(pick_card: Callable, offer_count: int) -> Array[String]:
	var offers: Array[String] = []
	if not pick_card.is_valid():
		return offers
	for _i in range(offer_count):
		var card_id: String = String(pick_card.call())
		if card_id != "":
			offers.append(card_id)
	return offers

func _remove_card_offer(card_id: String) -> void:
	if card_id == "" or card_offers.is_empty():
		return
	for i in range(card_offers.size()):
		if card_offers[i] == card_id:
			card_offers.remove_at(i)
			return
