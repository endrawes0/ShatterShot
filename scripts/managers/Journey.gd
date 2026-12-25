extends Node
class_name Journey

# Map decisions live outside the combat state. The checkpoint advances only after a choice.
const Phase = StateManager.GameState
const RELICS: Dictionary = {
	"bastion": ["Cold steel", "Start every turn with 3 block."],
	"coil": ["Spark coil", "Start each battle with 1 extra energy."],
	"prism": ["Prism", "Choose from one more card after combat."],
	"siphon": ["Siphon", "Catching a rectangular bonus ball earns 2 gold."],
	"bell": ["Echo bell", "Your first paddle catch each turn gives 4 block."],
	"ember": ["Live ember", "Every launch deals 1 extra damage."]
}
var game: GameRun
var first_turn: bool = true
var challenge: bool = false
var inventory_open: bool = false
var _caught: bool = false
var _notice: Label
var _veil: ColorRect
var _stack: VBoxContainer
var _gear: Button
var _buttons: Array[Button] = []
var _epoch: int = 0
var _return_focus: Control

func setup(owner_game: GameRun) -> void:
	game = owner_game
	_gear = Button.new()
	_gear.name = "Inventory"
	_gear.text = "Run  [I]"
	_gear.tooltip_text = "Relics, permanent upgrades and recent changes"
	_gear.focus_mode = Control.FOCUS_NONE
	_gear.custom_minimum_size = Vector2(84, 31)
	_gear.add_theme_font_size_override("font_size", 13)
	_gear.pressed.connect(toggle_inventory)
	game.hud.add_child(_gear)
	_gear.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_gear.position = Vector2(game.get_viewport_rect().size.x - 96, 6)
	_gear.size = _gear.custom_minimum_size
	_veil = ColorRect.new()
	_veil.name = "JourneyPanel"
	_veil.color = Color("020c15eb")
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.hide()
	game.hud.add_child(_veil)
	var center: CenterContainer = CenterContainer.new()
	_veil.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel: PanelContainer = PanelContainer.new()
	center.add_child(panel)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color("091d2b")
	style.border_color = Color("287987")
	style.set_border_width_all(1)
	style.border_width_top = 3
	style.set_corner_radius_all(12)
	style.set_content_margin_all(25)
	panel.add_theme_stylebox_override("panel", style)
	_stack = VBoxContainer.new()
	_stack.custom_minimum_size.x = 610
	_stack.add_theme_constant_override("separation", 10)
	panel.add_child(_stack)
	game.state_manager.state_changed.connect(_update_gear)
	_update_gear(0, 0, {})

func _update_gear(_previous: int, _next: int, _context: Dictionary) -> void:
	_gear.visible = game.state in [Phase.PLANNING, Phase.VOLLEY, Phase.MAP, Phase.REWARD, Phase.SHOP, Phase.TREASURE]

func _heading(title: String, subtitle: String) -> void:
	_epoch += 1
	_buttons.clear()
	for child: Node in _stack.get_children():
		_stack.remove_child(child)
		child.queue_free()
	_veil.show()
	_line(title, 25, Color("ffcc78"))
	_line(subtitle, 15, Color("a6d9e5"))

func _line(content: String, font_size: int = 15, color: Color = Color("e4f6fa")) -> void:
	var label: Label = Label.new()
	label.text = content
	label.clip_text = true
	label.tooltip_text = content
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	_stack.add_child(label)

func _option(title: String, action: Callable, available: bool = true) -> void:
	var button: Button = Button.new()
	button.text = title
	button.custom_minimum_size.y = 46
	button.disabled = not available
	button.add_theme_font_size_override("font_size", 16)
	App.apply_neutral_button_style(button)
	var opened: int = _epoch
	button.pressed.connect(func() -> void:
		if opened != _epoch or button.disabled or not _veil.visible:
			return
		_epoch += 1
		action.call()
	)
	_stack.add_child(button)
	if available:
		if _buttons.is_empty():
			button.grab_focus()
		_buttons.append(button)

func choose_first() -> void:
	if _veil.visible and not _buttons.is_empty():
		_buttons[0].pressed.emit()

func show_room(kind: String) -> void:
	game._hide_all_panels()
	game.info_label.text = ""
	match kind:
		"challenge":
			_heading("Overload chamber", "Accept an elite fight with %d%% more threat for a relic and %d bonus gold." % [roundi(100 * (game.balance_data.challenge_threat - 1)), game.balance_data.challenge_gold])
			_option("Take the challenge", _challenge)
			_option("Leave safely", _leave)
		"event":
			_event()
		_:
			_rest()

func _rest() -> void:
	_heading("Workshop", "Choose one service before you leave.")
	_option("Recover   /   Fully heal and remove up to five Wounds", _recover)
	var can_upgrade: bool = false
	for card: Dictionary in game.deck_manager.deck:
		can_upgrade = can_upgrade or game.deck_manager.can_upgrade_card(card.id)
	_option("Reforge   /   Upgrade one card for the rest of this run", _cards.bind(true), can_upgrade)
	_option("Recycle   /   Permanently remove a card", _cards.bind(false), game.deck_manager.deck.size() > 1)

func _cards(upgrade: bool) -> void:
	_heading("Reforge" if upgrade else "Recycle", "Select an individual copy. This choice lasts for the run.")
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(640, 380)
	_stack.add_child(scroll)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(grid)
	var opened: int = _epoch
	for card: Dictionary in game.deck_manager.deck:
		var id: int = card.id
		if upgrade and not game.deck_manager.can_upgrade_card(id):
			continue
		var button: Button = game.hud_controller.create_card_button(card.card_id)
		var face: Dictionary = card.duplicate()
		if upgrade:
			face.upgraded = true
		game.hud_controller.set_face(button, face, false)
		button.pressed.connect(_choose_card.bind(id, upgrade, opened))
		grid.add_child(button)
		_buttons.append(button)
	_option("Back", _rest)
	_buttons[0].grab_focus()

func _choose_card(id: int, upgrade: bool, opened: int) -> void:
	if opened != _epoch or game.state != Phase.REST:
		return
	var label: String = ""
	for item: Dictionary in game.deck_manager.deck:
		if item.id == id:
			label = CardData.describe(game.card_data, item).name
			break
	if label.is_empty():
		return
	if upgrade:
		if not game.deck_manager.upgrade_card(id):
			return
	else:
		game.deck_manager.remove_card_instance_from_all(id)
	game.readout.record("Reforged   %s+" % label if upgrade else "Recycled   %s" % label)
	_leave()

func _recover() -> void:
	var hp: int = game.run.hp
	var size: int = game.deck_manager.deck.size()
	game.act_transition_manager.apply_rest_rewards()
	game.readout.record("Workshop   +%d HP   −%d Wounds" % [game.run.hp - hp, size - game.deck_manager.deck.size()])
	_leave()

func _challenge() -> void:
	_veil.hide()
	challenge = true
	game.run.floor_index += 1
	game._transition_event("accept_challenge")

func _event() -> void:
	var run: RunState = game.run
	match game.run_rng.randi_range(0, 2):
		0:
			_heading("Cracked turbine", "A hot extractor still holds a charge. You have %d HP." % run.hp)
			_option("Reach inside   /   Lose %d HP and gain a relic" % game.balance_data.event_hp_cost, _trade.bind("risk"), run.hp > game.balance_data.event_hp_cost)
		1:
			_heading("Night market", "A broker offers black-market parts. You have %d gold." % run.gold)
			_option("Buy a sealed case   /   Pay 35 gold for a relic", _trade.bind("buy"), run.gold >= 35)
		_:
			_heading("Unstable cache", "The vault is contaminated.")
			_option("Break the seal   /   Gain 60 gold and add a Wound", _trade.bind("wound"))
	_option("Salvage safely   /   Gain 12 gold", _trade.bind("safe"))

func _trade(deal: String) -> void:
	match deal:
		"risk":
			game.run.hp -= game.balance_data.event_hp_cost
			game.readout.record("Turbine   −%d HP" % game.balance_data.event_hp_cost)
			grant_relic()
		"buy":
			game.run.gold -= 35
			game.readout.record("Night market   −35 gold")
			grant_relic()
		"wound":
			game.run.gold += 60
			game.readout.record("Unstable cache   +60 gold   +1 Wound")
			game.deck_manager.add_card("wound")
		"safe":
			game.run.gold += 12
			game.readout.record("Salvaged   +12 gold")
	_leave()

func _leave() -> void:
	_epoch += 1
	_veil.hide()
	game._update_labels()
	game._go_to_map()

func grant_relic() -> void:
	var possible: Array = RELICS.keys()
	for id: String in game.run.relics:
		possible.erase(id)
	var note: String
	if possible.is_empty():
		game.run.gold += 45
		note = "Relic collection complete   +45 gold"
	else:
		var id: String = possible[game.run_rng.randi_range(0, possible.size() - 1)]
		game.run.relics.append(id)
		note = "%s   /   %s" % RELICS[id]
	game.readout.record(note)
	# A cosmetic pickup must never delay a room transition.
	if is_instance_valid(_notice):
		_notice.queue_free()
	_notice = Label.new()
	_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice.text = note
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.add_theme_color_override("font_color", Color("ffcc78"))
	_notice.add_theme_color_override("font_outline_color", Color("05151f"))
	_notice.add_theme_constant_override("outline_size", 6)
	game.hud.add_child(_notice)
	game.hud.move_child(_notice, _veil.get_index())
	_notice.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_notice.position.y = 72
	var fade: Tween = _notice.create_tween()
	fade.tween_interval(2.5)
	fade.tween_property(_notice, "modulate:a", 0.0, 0.4)
	fade.tween_callback(_notice.queue_free)

func begin_turn() -> void:
	_caught = false
	var run: RunState = game.run
	if "bastion" in run.relics:
		run.block += 3
	if "ember" in run.relics:
		game.combat.damage_bonus += 1
	if "coil" in run.relics and first_turn:
		run.energy += 1
	first_turn = false

func on_catch(ball: Node) -> void:
	if ball.is_in_group("bounce_balls") and "siphon" in game.run.relics:
		game.run.gold += 2
		game.readout.record("Siphon   +2 gold")
		game.readout.popup("+2 gold", game.paddle.global_position + Vector2.UP * 34, Color("ffcf74"))
	if not game.post_clear_catch_active and not _caught and "bell" in game.run.relics:
		game.run.block += 4
		game.readout.record("Echo bell   +4 block")
		_caught = true
		game.readout.popup("+4 block", game.paddle.global_position + Vector2.UP * 60, Color("80dafa"))

func toggle_inventory() -> void:
	if inventory_open:
		_epoch += 1
		_veil.hide()
		inventory_open = false
		game._set_board_paused(false)
		if is_instance_valid(_return_focus) and _return_focus.is_visible_in_tree() and not _return_focus.is_queued_for_deletion():
			_return_focus.grab_focus()
		elif game.map_panel.visible:
			game._focus_map_buttons()
		elif game.shop_panel.visible:
			game._focus_shop_buttons()
		else:
			for panel: Control in [game.reward_panel, game.treasure_panel]:
				if panel.visible:
					var actions: Array[BaseButton] = []
					game._collect_buttons(panel, actions)
					game._apply_focus_chain(actions)
		_return_focus = null
		return
	if not _gear.visible or game._actions_blocked() or game.act_transition_manager.current_step() != ActTransitionManager.Step.NONE:
		return
	inventory_open = true
	_return_focus = game.get_viewport().gui_get_focus_owner()
	game._set_board_paused(true)
	var run: RunState = game.run
	_heading("Run inventory", "%s    /    Seed %d    /    %d cards    /    %d gold" % ["Expert" if run.difficulty else "Standard", game.run_seed, game.deck_manager.deck.size(), run.gold])
	_line("Draw %d    ·    Max energy %d    ·    Extra launches %d    ·    Max HP %d" % [run.starting_hand_size, run.max_energy, run.volley_ball_bonus_base, run.max_hp])
	_line("Paddle %d px    ·    Speed %d    ·    Shop discount %d%%    ·    Scribe +%d" % [run.base_paddle_half_width * 2, run.base_paddle_speed, roundi(100 * (1 - run.shop_discount_multiplier)), run.shop_entry_card_bonus])
	_line("RELICS", 13, Color("6edde8"))
	if run.relics.is_empty():
		_line("Clear an elite or challenge room to find your first relic.")
	for key: String in run.relics:
		if RELICS.has(key):
			_line("%s   /   %s" % RELICS[key])
	_line("RECENT CHANGES", 13, Color("6edde8"))
	for entry: String in game.readout.events.slice(0, 7):
		_line(entry, 14)
	_option("Back   [I]", toggle_inventory)
