extends Node
class_name HudController

var game: GameRun
var _retained: Dictionary = {}
const EXTRA_ART: Texture2D = preload("res://assets/Expansion.png")
const EXTRA_CELLS: Array[String] = [
	"charge", "ricochet", "salvage", "overclock", "fortify", "magnet", "purge",
	"cascade", "shield_bash", "quickdraw", "barrage", "last_stand", "capacitor"
]
var energy_label: Label
var deck_label: Label
var discard_label: Label
var deck_button: Button
var discard_button: Button
var hp_label: Label
var gold_label: Label
var shop_gold_label: Label
var threat_label: Label
var floor_label: Label

var map_panel: Panel
var reward_panel: Panel
var treasure_panel: Panel
var shop_panel: Panel
var deck_panel: Panel
var gameover_panel: Panel

var hand_container: Container

var card_data: Dictionary = {}
var card_type_colors: Dictionary = {}
var card_button_size: Vector2 = Vector2(110, 154)
const CARD_ART: Texture2D = preload("res://assets/CardArt.png")
const ART_CELLS: Array[String] = [
	"bomb", "focus", "guard", "haste",
	"moab", "parry", "punch", "rally",
	"riposte", "slow", "twin", "what_doesnt_kill_us",
	"widen", "wound"
]
const HAND_HOVER_SCALE: float = 1.18
const HAND_HOVER_TIME: float = 0.08

func setup(hud_nodes: Dictionary, data: Dictionary, type_colors: Dictionary, button_size: Vector2) -> void:
	energy_label = hud_nodes.get("energy_label")
	deck_label = hud_nodes.get("deck_label")
	discard_label = hud_nodes.get("discard_label")
	deck_button = hud_nodes.get("deck_button")
	discard_button = hud_nodes.get("discard_button")
	hp_label = hud_nodes.get("hp_label")
	gold_label = hud_nodes.get("gold_label")
	shop_gold_label = hud_nodes.get("shop_gold_label")
	threat_label = hud_nodes.get("threat_label")
	floor_label = hud_nodes.get("floor_label")
	map_panel = hud_nodes.get("map_panel")
	reward_panel = hud_nodes.get("reward_panel")
	treasure_panel = hud_nodes.get("treasure_panel")
	shop_panel = hud_nodes.get("shop_panel")
	deck_panel = hud_nodes.get("deck_panel")
	gameover_panel = hud_nodes.get("gameover_panel")
	hand_container = hud_nodes.get("hand_container")
	card_data = data
	card_type_colors = type_colors
	card_button_size = button_size

func hide_all_panels() -> void:
	if map_panel:
		map_panel.visible = false
	if reward_panel:
		reward_panel.visible = false
	if treasure_panel:
		treasure_panel.visible = false
	if shop_panel:
		shop_panel.visible = false
	if deck_panel:
		deck_panel.visible = false
	if gameover_panel:
		gameover_panel.visible = false

func update_labels(energy: int, max_energy: int, draw_count: int, discard_count: int, hp: int, max_hp: int, gold: int, threat: int, floor_index: int, max_floors: int) -> void:
	if energy_label:
		energy_label.text = "Energy: %d/%d" % [energy, max_energy]
	if deck_label:
		deck_label.text = "Draw: %d" % draw_count
	if discard_label:
		discard_label.text = "Discard: %d" % discard_count
	if deck_button:
		deck_button.text = "Draw\n%d" % draw_count
	if discard_button:
		discard_button.text = "Discard\n%d" % discard_count
	if hp_label:
		hp_label.text = "HP: %d/%d" % [hp, max_hp]
	if gold_label:
		gold_label.text = "Gold: %d" % gold
	if shop_gold_label:
		shop_gold_label.text = "Gold: %d" % gold
	if threat_label:
		threat_label.text = "Threat: %d" % threat
	if floor_label:
		var display_floor: int = min(max(1, floor_index), max_floors)
		floor_label.text = "Floor %d/%d" % [display_floor, max_floors]

func mark_retained(cards: Array) -> void:
	_retained.clear()
	for card: Dictionary in cards:
		_retained[card.id] = true

func play_feedback(id: int) -> void:
	game.readout.preview(id, "")
	for button: Button in hand_container.get_children():
		if button.get_meta("instance_id") == id:
			CardFeedback.animate_play(button, discard_button.get_global_rect().get_center())
			break

func set_face(button: Button, instance: Dictionary, hand: bool) -> void:
	var data: Dictionary = CardData.describe(card_data, instance)
	var name_label: Label = button.get_node("CardLayout/NameFrame/NameLabel")
	var held: bool = hand and _retained.has(instance.id)
	name_label.text = "%s\n%d EN  %s" % [data.name, data.cost, "· HELD" if held else ""]
	name_label.add_theme_color_override("font_color", Color("ffcf77") if data.upgraded else Color("ecf8ff"))
	set_card_button_desc(button, data.desc)
	var hint: String = "%s   /   %s\n%s" % [data.name, String(data.get("rarity", "common")).capitalize(), data.desc]
	if hand and game.card_context != null:
		var advice: Dictionary = CardFeedback.hint(game, instance, data)
		button.disabled = button.disabled or not advice.allowed
		button.modulate = Color.WHITE if advice.allowed else Color(0.62, 0.69, 0.74)
		button.set_meta("advice", advice.text)
		hint += "\n" + advice.text
		if (button.is_hovered() or button.has_focus()) and game._is_planning_state():
			game.readout.preview(instance.id, advice.text)
	button.tooltip_text = hint

func _preview(button: Button, show: bool) -> void:
	if game._is_planning_state():
		game.readout.preview(button.get_meta("instance_id"), button.get_meta("advice", "") if show else "")

func _settle_card(button: Button, previous_x: float) -> void:
	if not is_instance_valid(button) or not button.is_inside_tree() or not App.get_vfx_enabled():
		return
	var layout: Control = button.get_node("CardLayout")
	var drift: float = previous_x - button.position.x
	if absf(drift) < 1:
		return
	layout.position.x = 6 + drift
	button.create_tween().tween_property(layout, "position:x", 6.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func refresh_hand(cards: Array, disabled: bool, on_pressed: Callable) -> void:
	if hand_container == null:
		return
	var existing: Dictionary = {}
	for child: Button in hand_container.get_children():
		existing[child.get_meta("instance_id")] = child
	for index: int in cards.size():
		var card: Dictionary = cards[index]
		var id: int = card.id
		var button: Button = existing.get(id)
		if button == null:
			button = create_card_button(card.card_id)
			button.set_meta("instance_id", id)
			button.set_meta("card_id", card.card_id)
			button.pressed.connect(on_pressed.bind(id))
			hand_container.add_child(button)
			button.mouse_entered.connect(_preview.bind(button, true))
			button.mouse_exited.connect(_preview.bind(button, false))
			button.focus_entered.connect(_preview.bind(button, true))
			button.focus_exited.connect(_preview.bind(button, false))
			if App.get_vfx_enabled():
				var layout: Control = button.get_node("CardLayout")
				layout.position.y += 26
				layout.modulate.a = 0.0
				var arrival: Tween = layout.create_tween().set_parallel()
				arrival.tween_property(layout, "position:y", 6.0, 0.18).set_delay(index * 0.025)
				arrival.tween_property(layout, "modulate:a", 1.0, 0.13).set_delay(index * 0.025)
		else:
			if cards.size() != hand_container.get_child_count() or index != button.get_index():
				_settle_card.call_deferred(button, button.position.x)
			existing.erase(id)
		button.disabled = disabled
		set_face(button, card, true)
		if button.get_index() != index:
			hand_container.move_child(button, index)
	for stale: Button in existing.values():
		_preview(stale, false)
		hand_container.remove_child(stale)
		stale.queue_free()

func populate_card_container(container: Container, cards: Array, on_pressed: Callable = Callable(), disabled: bool = false, columns: int = 0) -> void:
	_clear_container(container)
	var target_container: Container = container
	if columns > 0:
		var grid := GridContainer.new()
		grid.columns = columns
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		container.add_child(grid)
		target_container = grid
	for card in cards:
		var card_id: String = ""
		var instance_id: int = -1
		if card is Dictionary:
			card_id = String(card.get("card_id", ""))
			instance_id = int(card.get("id", -1))
		else:
			card_id = String(card)
		var button := create_card_button(card_id)
		button.set_meta("card_id", card_id)
		if instance_id >= 0:
			button.set_meta("instance_id", instance_id)
			set_face(button, card, false)
		button.disabled = disabled
		if on_pressed.is_valid():
			button.pressed.connect(func() -> void:
				if instance_id >= 0:
					on_pressed.call(instance_id)
				else:
					on_pressed.call(card_id)
			)
		target_container.add_child(button)

func create_card_button(card_id: String) -> Button:
	var button := Button.new()
	button.text = ""
	button.tooltip_text = _card_tooltip(card_id)
	button.clip_text = false
	_apply_card_style(button, card_id)
	_apply_card_button_size(button)
	_wire_hand_hover(button)

	var layout := VBoxContainer.new()
	layout.name = "CardLayout"
	layout.set_anchors_preset(Control.PRESET_FULL_RECT)
	layout.offset_left = 6.0
	layout.offset_top = 6.0
	layout.offset_right = -6.0
	layout.offset_bottom = -6.0
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.alignment = BoxContainer.ALIGNMENT_BEGIN
	layout.add_theme_constant_override("separation", 4)
	button.add_child(layout)

	var name_frame := Control.new()
	name_frame.name = "NameFrame"
	name_frame.custom_minimum_size = Vector2(0.0, 30.0)
	name_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(name_frame)

	var name_label := Label.new()
	name_label.name = "NameLabel"
	name_label.text = _card_label(card_id)
	name_label.add_theme_font_size_override("font_size", 9 if card_id == "what_doesnt_kill_us" else 11)
	name_label.add_theme_constant_override("line_spacing", -2)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	name_label.clip_text = true
	name_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_frame.add_child(name_label)

	var art: TextureRect = TextureRect.new()
	art.name = "Art"
	art.custom_minimum_size.y = 48.0
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var index: int = ART_CELLS.find(card_id)
	var atlas: Texture2D = CARD_ART
	var region: Rect2
	if index == -1:
		index = EXTRA_CELLS.find(card_id)
		atlas = EXTRA_ART
		# This painted sheet has uneven vertical gutters.
		var row: int = floori(index / 4.0)
		var rows: Array[int] = [0, 305, 590, 890, 1254]
		region = Rect2((index % 4) * 313.5, rows[row], 313.5, rows[row + 1] - rows[row])
	else:
		var cell: Vector2 = atlas.get_size() / 4.0
		region = Rect2(Vector2(index % 4, floori(index / 4.0)) * cell, cell)
	if index >= 0:
		var texture: AtlasTexture = AtlasTexture.new()
		texture.atlas = atlas
		texture.region = region
		texture.filter_clip = true
		art.texture = texture
	layout.add_child(art)

	var desc_frame := Control.new()
	desc_frame.name = "DescFrame"
	desc_frame.custom_minimum_size = Vector2(0.0, 50.0)
	desc_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(desc_frame)

	var desc_label := Label.new()
	desc_label.name = "DescLabel"
	desc_label.text = card_data[card_id]["desc"]
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	desc_label.add_theme_font_size_override("font_size", 10)
	desc_label.add_theme_constant_override("line_spacing", -2)
	desc_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	desc_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc_frame.add_child(desc_label)

	return button

func set_card_button_desc(button: Button, text: String) -> void:
	var layout: VBoxContainer = button.get_node("CardLayout") as VBoxContainer
	if layout == null:
		return
	var desc_label: Label = layout.get_node("DescFrame/DescLabel") as Label
	if desc_label:
		desc_label.text = text

func _card_label(card_id: String) -> String:
	var card: Dictionary = card_data[card_id]
	return "%s\n%d energy" % [card["name"], card["cost"]]

func _card_tooltip(card_id: String) -> String:
	var card: Dictionary = card_data[card_id]
	return "%s (%d energy)  ·  %s\n%s" % [card["name"], card["cost"], String(card.get("rarity", "common")).capitalize(), card["desc"]]

func _apply_card_style(button: Button, card_id: String) -> void:
	var card_type: String = card_data[card_id].get("type", "utility")
	var accent: Color = card_type_colors.get(card_type, Color.WHITE)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.bg_color = Color("020914").lerp(accent, 0.2 if state == "hover" else 0.04)
		box.border_color = accent.darkened(0.45) if state == "disabled" else accent
		box.set_border_width_all(1)
		box.border_width_top = 3
		var rarity: String = card_data[card_id].get("rarity", "common")
		if rarity in ["rare", "uncommon"]:
			box.border_width_bottom = 3
			box.shadow_color = Color("ffb649") if rarity == "rare" else Color("648bee")
			box.shadow_size = 2
		box.set_corner_radius_all(6)
		button.add_theme_stylebox_override(state, box)

func _apply_card_button_size(button: Button) -> void:
	button.custom_minimum_size = card_button_size
	button.pivot_offset = card_button_size * 0.5

func _clear_container(container: Node) -> void:
	for child in container.get_children():
		child.queue_free()

func _wire_hand_hover(button: Button) -> void:
	button.z_as_relative = true
	button.mouse_entered.connect(func() -> void:
		button.z_index = 10
		_tween_card_scale(button, Vector2.ONE * HAND_HOVER_SCALE)
	)
	button.mouse_exited.connect(func() -> void:
		button.z_index = 0
		_tween_card_scale(button, Vector2.ONE)
	)

func _tween_card_scale(button: Button, target: Vector2) -> void:
	if button.has_meta("hover_tween"):
		var existing: Variant = button.get_meta("hover_tween")
		if existing is Tween:
			(existing as Tween).kill()
	var tween := button.create_tween()
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(button, "scale", target, HAND_HOVER_TIME)
	button.set_meta("hover_tween", tween)
