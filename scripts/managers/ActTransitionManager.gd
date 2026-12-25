extends Node
class_name ActTransitionManager

enum Step { NONE, BUFF, TREASURE, REST, SHOP }

const DEFAULT_FADE_SECONDS: float = 4.0
const DEFAULT_PAUSE_SECONDS: float = 4.0
const DEFAULT_BUFF_CHOICES: int = 3

var _main: GameRun
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _pending: bool = false
var _step: int = Step.NONE
var _prev_plan: Dictionary = {}
var _next_plan: Dictionary = {}
var _map_label_override_act_index: int = -1

var _fade_overlay: ColorRect

func setup(main: GameRun) -> void:
	_main = main
	_rng = main.run_rng
	_ensure_fade_overlay()

func queue_sequence(prev_plan: Dictionary, next_plan: Dictionary) -> void:
	_prev_plan = prev_plan.duplicate(true) if prev_plan != null else {}
	_next_plan = next_plan.duplicate(true) if next_plan != null else {}
	_pending = true

func has_pending() -> bool:
	return _pending

func maybe_start_sequence() -> bool:
	if not _pending:
		return false
	_pending = false
	_step = Step.BUFF
	_show_buff_choice()
	return true

func current_step() -> int:
	return _step

func map_label_override_act_index() -> int:
	return _map_label_override_act_index

func handle_treasure_continue() -> bool:
	if _step != Step.TREASURE:
		return false
	_step = Step.REST
	_main.treasure_continue_button.visible = false
	call_deferred("_run_rest_transition")
	return true

func handle_shop_continue() -> bool:
	if _step != Step.SHOP:
		return false
	_step = Step.NONE
	_map_label_override_act_index = -1
	if _main.shop_leave_button != null:
		_main.shop_leave_button.text = "Leave"
	_main._transition_event("go_to_map")
	return true

func _clear_children(container: Node) -> void:
	if container == null:
		return
	for child in container.get_children():
		child.queue_free()

func _buff_candidates() -> Array[Dictionary]:
	if _main == null:
		return []
	var options: Array[Dictionary] = []

	var shop_upgrade_hand_bonus: int = int(_main.shop_manager.upgrade_hand_bonus)
	var shop_max_hand_size: int = int(_main.shop_manager.max_hand_size)
	var starting_hand_size: int = int(_main.run.starting_hand_size)
	options.append({
		"id": "upgrade_hand",
		"text": "Upgrade starting hand (+%d)" % shop_upgrade_hand_bonus,
		"enabled": shop_upgrade_hand_bonus > 0 and (shop_max_hand_size <= 0 or starting_hand_size < shop_max_hand_size)
	})

	var shop_vitality_max_hp_bonus: int = int(_main.shop_manager.vitality_max_hp_bonus)
	var shop_vitality_heal: int = int(_main.shop_manager.vitality_heal)
	options.append({
		"id": "vitality",
		"text": "Vitality (+%d max HP, heal %d)" % [shop_vitality_max_hp_bonus, shop_vitality_heal],
		"enabled": shop_vitality_max_hp_bonus > 0 or shop_vitality_heal > 0
	})

	var shop_energy_bonus: int = int(_main.shop_manager.energy_buff_bonus)
	var max_energy_bonus: int = int(_main.run.max_energy_bonus)
	options.append({
		"id": "surge",
		"text": "Surge (+%d max energy)" % shop_energy_bonus,
		"enabled": shop_energy_bonus > 0 and max_energy_bonus < 2
	})

	var shop_paddle_width_bonus: float = float(_main.shop_manager.paddle_width_bonus)
	options.append({
		"id": "paddle_width",
		"text": "Wider Paddle (+%d width)" % int(round(shop_paddle_width_bonus)),
		"enabled": shop_paddle_width_bonus > 0.0
	})

	var shop_paddle_speed_bonus_percent: float = float(_main.shop_manager.paddle_speed_bonus_percent)
	options.append({
		"id": "paddle_speed",
		"text": "Paddle Speed (+%d%%)" % int(round(shop_paddle_speed_bonus_percent)),
		"enabled": shop_paddle_speed_bonus_percent > 0.0
	})

	var shop_reserve_ball_bonus: int = int(_main.shop_manager.reserve_ball_bonus)
	var volley_ball_bonus_base: int = int(_main.run.volley_ball_bonus_base)
	options.append({
		"id": "reserve_ball",
		"text": "Reserve Ball (+%d per volley)" % shop_reserve_ball_bonus,
		"enabled": shop_reserve_ball_bonus > 0 and volley_ball_bonus_base < 1
	})

	var shop_discount_percent: float = float(_main.shop_manager.shop_discount_percent)
	options.append({
		"id": "shop_discount",
		"text": "Shop Discount (-%d%% prices)" % int(round(shop_discount_percent)),
		"enabled": shop_discount_percent > 0.0
	})

	var shop_entry_card_count: int = int(_main.shop_manager.shop_entry_card_count)
	options.append({
		"id": "shop_scribe",
		"text": "Shop Scribe (+%d card on entry)" % shop_entry_card_count,
		"enabled": shop_entry_card_count > 0
	})

	return options

func apply_rest_rewards() -> void:
	if _main == null:
		return
	_main.run.hp = int(_main.run.max_hp)
	var removed: int = 0
	var deck_manager: DeckManager = _main.deck_manager
	if deck_manager == null:
		return
	var wound_instance_ids: Array[int] = []
	for card in deck_manager.deck:
		if card is Dictionary and String(card.get("card_id", "")) == "wound":
			wound_instance_ids.append(int(card.get("id", -1)))
	for instance_id in wound_instance_ids:
		if removed >= 5:
			break
		deck_manager.remove_card_instance_from_all(instance_id, true)
		removed += 1

func _apply_buff(buff_id: String) -> void:
	if _main == null:
		return
	match buff_id:
		"upgrade_hand":
			_main._upgrade_starting_hand(int(_main.shop_manager.upgrade_hand_bonus))
		"vitality":
			_main._apply_vitality(int(_main.shop_manager.vitality_max_hp_bonus), int(_main.shop_manager.vitality_heal))
		"surge":
			_main._apply_max_energy_buff(int(_main.shop_manager.energy_buff_bonus))
		"paddle_width":
			_main._apply_paddle_width_buff(float(_main.shop_manager.paddle_width_bonus))
		"paddle_speed":
			_main._apply_paddle_speed_buff(float(_main.shop_manager.paddle_speed_bonus_percent))
		"reserve_ball":
			_main._apply_reserve_ball_buff(int(_main.shop_manager.reserve_ball_bonus))
		"shop_discount":
			_main._apply_shop_discount(float(_main.shop_manager.shop_discount_percent))
		"shop_scribe":
			_main._apply_shop_entry_cards(int(_main.shop_manager.shop_entry_card_count))

func _roll_buffs(count: int) -> Array[Dictionary]:
	var candidates := _buff_candidates()
	var enabled: Array[Dictionary] = []
	for option in candidates:
		if bool(option.get("enabled", true)):
			enabled.append(option)
	var picked: Array[Dictionary] = []
	if enabled.is_empty():
		return picked
	var target: int = min(count, enabled.size())
	while picked.size() < target:
		var idx: int = _rng.randi_range(0, enabled.size() - 1)
		picked.append(enabled.pop_at(idx))
	return picked

func _show_buff_choice() -> void:
	_main._show_single_panel(_main.treasure_panel)
	if _main.treasure_label != null:
		_main.treasure_label.text = "Act Rewards: Buff"
	if _main.treasure_continue_button != null:
		_main.treasure_continue_button.visible = false
	_clear_children(_main.treasure_rewards)

	var buffs := _roll_buffs(DEFAULT_BUFF_CHOICES)
	if buffs.is_empty():
		_step = Step.TREASURE
		_show_treasure_step()
		return
	for buff in buffs:
		var buff_id: String = String(buff.get("id", ""))
		var text: String = String(buff.get("text", buff_id))
		var button := Button.new()
		button.text = text
		button.pressed.connect(func() -> void:
			if _step != Step.BUFF:
				return
			_apply_buff(buff_id)
			_main._update_labels()
			_step = Step.TREASURE
			_show_treasure_step()
		)
		App.apply_neutral_button_style(button)
		App.bind_button_feedback(button)
		if _main.treasure_rewards != null:
			_main.treasure_rewards.add_child(button)

func _show_treasure_step() -> void:
	_main._show_treasure_panel(true)
	if _main.treasure_label != null:
		_main.treasure_label.text = "Act Rewards: Treasure"
	if _main.treasure_continue_button != null:
		_main.treasure_continue_button.text = "Continue"
		_main.treasure_continue_button.visible = true

func _run_rest_transition() -> void:
	var fade_seconds: float = DEFAULT_FADE_SECONDS
	var pause_seconds: float = DEFAULT_PAUSE_SECONDS

	App.stop_menu_music()
	App.stop_combat_music()
	App.stop_shop_music()
	App.start_rest_music()

	if not _prev_plan.is_empty():
		_show_map_preview_from_plan(_prev_plan)
	else:
		_map_label_override_act_index = -1
		_main._hide_all_panels()

	_sync_fade_overlay_rect()
	_fade_overlay.visible = true
	var tween: Tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_fade_overlay, "color:a", 1.0, fade_seconds)
	tween.tween_callback(_grant_rest)
	tween.tween_interval(pause_seconds)
	tween.tween_callback(_preview_next_act)
	tween.tween_property(_fade_overlay, "color:a", 0.0, fade_seconds)
	tween.tween_callback(_enter_shop_step)

func _grant_rest() -> void:
	apply_rest_rewards()
	_main._update_labels()

func _preview_next_act() -> void:
	if not _next_plan.is_empty():
		_show_map_preview_from_plan(_next_plan)
	else:
		_map_label_override_act_index = -1

func _enter_shop_step() -> void:
	_fade_overlay.visible = false
	_step = Step.SHOP
	_main._transition_event("enter_room_shop")
	if _main.shop_label != null:
		_main.shop_label.text = "Act Rewards: Shop"
	if _main.shop_info_label != null:
		_main.shop_info_label.text = "Spend gold, then continue."
	if _main.shop_leave_button != null:
		_main.shop_leave_button.visible = true
		_main.shop_leave_button.text = "Continue"
	_main._update_volley_prompt_visibility()

func _show_map_preview_from_plan(plan: Dictionary) -> void:
	if _main.map_panel == null:
		return
	_main._hide_all_panels()
	_main.map_panel.visible = true
	_main._clear_map_buttons()
	if _main.map_graph != null and _main.map_graph.has_method("set_plan"):
		var no_choices: Array[Dictionary] = []
		_main.map_graph.call("set_plan", plan, no_choices)
	_map_label_override_act_index = int(plan.get("active_act_index", -1))
	if _main.map_label != null and _map_label_override_act_index >= 0:
		_main.map_label.text = "Act %d Map" % (_map_label_override_act_index + 1)

func _ensure_fade_overlay() -> void:
	if _fade_overlay != null:
		return
	if _main.hud == null:
		return
	var overlay := ColorRect.new()
	overlay.name = "FadeOverlay"
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.top_level = true
	overlay.color = Color(0.0, 0.0, 0.0, 0.0)
	overlay.visible = false
	_main.hud.add_child(overlay)
	overlay.z_index = 1000
	_fade_overlay = overlay
	_sync_fade_overlay_rect()

func _sync_fade_overlay_rect() -> void:
	if _fade_overlay == null:
		return
	var viewport := get_viewport()
	if viewport == null and _main.hud != null:
		viewport = _main.hud.get_viewport()
	var rect := viewport.get_visible_rect() if viewport != null else Rect2(Vector2.ZERO, Vector2(0.0, 0.0))
	_fade_overlay.position = Vector2.ZERO
	_fade_overlay.size = rect.size
