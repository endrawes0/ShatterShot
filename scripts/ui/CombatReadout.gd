extends Control
class_name CombatReadout

# Only combat replaces the old top bar. The map, shop and rewards keep their own HUD.
const Phase = StateManager.GameState
const BAR_HEIGHT: float = 64.0
const MINT := Color("68f4cb")
const RED := Color("ff7665")
const CYAN := Color("75dbff")
const GOLD := Color("ffca70")
const INK := Color("05151f")
const LABELS := ["HEALTH", "GOLD", "ENERGY", "THREAT", "BLOCK", "INCOMING", "DAMAGE", "LAUNCHES"]
const TINTS := [MINT, GOLD, CYAN, GOLD, CYAN, RED, Color("ffa16c"), MINT]
const MAX_FLOATS: int = 22
const LIFETIME: float = 0.85

var game: GameRun
var events: Array[String] = []
var _stats: Array[int] = []
var _changes: Dictionary = {}
var _floats: Array[Dictionary] = []
var _preview: String = ""
var _status: String = ""
var _drop_cost: int = 0
var _top: Control
var _was_visible: bool = false
var _source_id: int = -1

func setup(owner_game: GameRun) -> void:
	game = owner_game
	name = "CombatReadout"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top = game.hp_label.get_parent()
	game.hud.add_child(self)
	game.hud.move_child(self, _top.get_index())
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	set_process(false)
	game.bricks_root.child_entered_tree.connect(_watch_brick)
	game.combat.child_entered_tree.connect(_watch_ball)
	game.state_manager.state_changed.connect(_phase_changed)

func _phase_changed(_old: int, _new: int, _context: Dictionary) -> void:
	_preview = ""
	_source_id = -1
	refresh()

func _watch_ball(node: Node) -> void:
	if node is Ball:
		node.pierced.connect(_pierce)

func _pierce(at: Vector2, direction: Vector2, carry: int) -> void:
	if not visible or not App.get_vfx_enabled():
		return
	popup("Pierce  %d left" % carry if carry else "Shield pierced", at - Vector2(0, 22), CYAN)
	_floats.back()["direction"] = direction

func _watch_brick(brick: Node) -> void:
	_watch_ball(brick)
	if brick.has_signal("threat_changed"):
		# The first setup establishes HP. Attach only after setup to skip spawn numbers.
		_listen.call_deferred(weakref(brick))

func _listen(ref: WeakRef) -> void:
	var brick: Node = ref.get_ref()
	if is_instance_valid(brick) and not brick.is_queued_for_deletion():
		brick.threat_changed.connect(_brick_changed.bind(brick))

func _brick_changed(amount: int, brick: Node2D) -> void:
	if visible:
		popup("%+d" % amount, brick.global_position, GOLD if amount < 0 else RED)

func record(message: String) -> void:
	if message.is_empty():
		return
	events.push_front(message)
	if events.size() > 10:
		events.pop_back()

func card_played(card: String) -> void:
	var log_line: String = game.card_data[card].name
	if not _stats.is_empty():
		var changes: PackedStringArray = []
		var values: Array[int] = [game.run.hp, game.run.gold, game.run.energy, game.encounter_manager.calculate_threat(game.act_threat_multiplier),
			game.run.block, 0, (1 + game.combat.damage_bonus) * game.combat.damage_multiplier, 1 + game.combat.extra_balls]
		values[5] = maxi(0, values[3] - values[4])
		for i: int in values.size():
			if values[i] != _stats[i]:
				changes.append("%+d %s" % [values[i] - _stats[i], LABELS[i].to_lower()])
		if not changes.is_empty():
			log_line += "   " + "   ".join(changes)
	record(log_line)
	game.info_label.text = log_line

func popup(message: String, at: Vector2, tint: Color = MINT) -> void:
	if not App.get_vfx_enabled() or not visible:
		return
	if _floats.size() >= MAX_FLOATS:
		_floats.pop_front()
	_floats.append({"text": message, "at": at, "tint": tint, "life": LIFETIME})
	set_process(true)
	queue_redraw()

func refresh() -> void:
	var active: bool = game.state in [Phase.PLANNING, Phase.VOLLEY] and not game.post_clear_catch_active
	visible = active
	_top.visible = not active
	game.info_label.visible = not active
	if active and game.state == Phase.VOLLEY:
		_preview = ""
	if not active:
		_preview = ""
		_stats.clear()
		_changes.clear()
		_floats.clear()
		_was_visible = false
		set_process(false)
		return
	var run: RunState = game.run
	var threat: int = game.encounter_manager.calculate_threat(game.act_threat_multiplier)
	var flying: bool = game.state == Phase.VOLLEY and not game.combat.active_balls.is_empty()
	_drop_cost = game.encounter_manager.threat_after_drop(game.act_threat_multiplier) - threat
	var incoming: int = maxi(0, threat + (_drop_cost if flying else 0) - run.block)
	var launches: int = game.combat.reserve if game.state == Phase.VOLLEY else 1 + game.combat.extra_balls
	var next: Array[int] = [run.hp, run.gold, run.energy, threat, run.block, incoming, (1 + game.combat.damage_bonus) * game.combat.damage_multiplier, launches]
	if _was_visible:
		if next[0] != _stats[0]:
			popup("%+d HP" % (next[0] - _stats[0]), game.paddle.global_position - Vector2(0, 32), MINT if next[0] > _stats[0] else RED)
		for i: int in next.size():
			var delta: int = next[i] - _stats[i]
			if delta != 0:
				if _changes.has(i) and _changes[i].life > 0.52:
					delta += int(_changes[i].amount)
				_changes[i] = {"amount": delta, "life": LIFETIME}
				set_process(true)
	_stats = next
	_was_visible = true
	_status = _effects()
	queue_redraw()

func _effects() -> String:
	var lines: PackedStringArray = []
	if _drop_cost > 0:
		lines.append("Drop +%d threat" % _drop_cost)
	if game.active_ball_mod != "":
		var key: String = game.active_ball_mod
		lines.append("%s ×%d" % [game.ball_mod_data[key].name, game.ball_mod_counts[key]])
	if game.paddle_buff_turns > 0:
		lines.append("Wide %dt" % game.paddle_buff_turns)
	if game.paddle_speed_buff_turns > 0:
		lines.append("Haste %dt" % game.paddle_speed_buff_turns)
	if game.riposte_wound_active:
		lines.append("Riposte")
	elif game.parry_wound_active:
		lines.append("Parry")
	if not is_equal_approx(game.combat.speed_multiplier, 1.0):
		lines.append("Speed ×%.2f" % game.combat.speed_multiplier)
	var effects: CardContext = game.card_context
	if effects != null:
		if effects.retain_block:
			lines.append("Fortify")
		if effects.magnet_radius > 0:
			lines.append("Magnet")
		if effects.return_damage > 0:
			lines.append("Ricochet +%d" % effects.return_damage)
		if effects.salvage_gold > 0:
			lines.append("Salvage +%dg" % effects.salvage_gold)
		if effects.cascade_damage > 0:
			lines.append("Cascade %d/3" % effects.cascade_count)
		if effects.next_energy > 0:
			lines.append("Next +%d EN" % effects.next_energy)
	if game.state == Phase.VOLLEY:
		lines.append("%d in flight" % game.combat.active_balls.size())
	return "   /   ".join(lines)

func preview(id: int, message: String) -> void:
	if message.is_empty() and _source_id != id:
		return
	_preview = message
	_source_id = id if not message.is_empty() else -1
	queue_redraw()

func _process(delta: float) -> void:
	for i: int in _changes.keys():
		_changes[i].life -= delta
		if _changes[i].life <= 0:
			_changes.erase(i)
	for entry: Dictionary in _floats:
		entry.life -= delta
	while not _floats.is_empty() and _floats[0].life <= 0:
		_floats.pop_front()
	if _changes.is_empty() and _floats.is_empty():
		set_process(false)
	queue_redraw()

func _text(text: String, pos: Vector2, width: float, font_size: int, color: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(get_theme_default_font(), pos, text, align, width, font_size, color)

func _draw() -> void:
	if _stats.is_empty():
		return
	var width: float = size.x
	var cell: float = (width - 110.0) / LABELS.size()
	var lethal: bool = _stats[5] >= _stats[0] and _stats[5] > 0
	draw_rect(Rect2(0, 0, width, BAR_HEIGHT), Color("05141eee"))
	draw_line(Vector2(0, BAR_HEIGHT), Vector2(width, BAR_HEIGHT), Color("275364"))
	for i: int in LABELS.size():
		var x: float = 12 + cell * i
		var color: Color = TINTS[i]
		var value: String = str(_stats[i])
		var caption: String = LABELS[i]
		match i:
			0: value += "/%d" % game.run.max_hp
			2: value += "/%d" % game.run.max_energy
			5:
				if _drop_cost and game.state == Phase.VOLLEY and not game.combat.active_balls.is_empty():
					caption = "ON DROP"
				if lethal:
					draw_rect(Rect2(x, 1, cell, 42), Color("782331"))
					caption = "LETHAL"
					color = Color.WHITE
				elif _stats[i] == 0:
					color = MINT
			6:
				if game.state == Phase.VOLLEY:
					caption = "LAUNCH DMG"
			7:
				if game.state == Phase.VOLLEY:
					caption = "RESERVE"
		draw_line(Vector2(x, 8), Vector2(x, 37), Color("24505e"))
		_text(caption, Vector2(x + 10, 15), cell - 13, 11, Color("b7ced8"))
		_text(value, Vector2(x + 10, 36), cell - 13, 19, color)
		if i == 0 or i == 2:
			var cap: int = game.run.max_hp if i == 0 else game.run.max_energy
			var ratio: float = clampf(float(_stats[i]) / maxi(1, cap), 0.0, 1.0)
			draw_rect(Rect2(x + 10, 40, cell - 20, 2), Color("244452"))
			draw_rect(Rect2(x + 10, 40, (cell - 20) * ratio, 2), color)
		if _changes.has(i) and _changes[i].amount != 0 and (i != 0 or cell > 124):
			var amount: int = _changes[i].amount
			var positive: bool = (amount > 0) != (i == 3 or i == 5)
			var accent: Color = MINT if positive else RED
			accent.a = minf(1.0, _changes[i].life * 3)
			_text("%+d" % amount, Vector2(x, 34), cell - 9, 13, accent, HORIZONTAL_ALIGNMENT_RIGHT)
	var floor_name: String = "A%d  /  F%d" % [game.active_act_config.act_index, maxi(1, game.run.floor_index)]
	_text(floor_name, Vector2(22, 59), 103, 12, GOLD)
	if _preview != "" and game.state == Phase.PLANNING:
		_text(_preview, Vector2(125, 59), width - 144, 13, MINT)
	else:
		var effects_width: float = get_theme_default_font().get_string_size(_status, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		_text(game.info_label.text, Vector2(125, 59), maxf(0, width - 157 - effects_width), 12, Color("cee1ea"))
		_text(_status, Vector2(119, 59), width - 140, 12, CYAN, HORIZONTAL_ALIGNMENT_RIGHT)
	for event: Dictionary in _floats:
		var tint: Color = event.tint
		tint.a = minf(1, event.life * 3.5)
		if event.has("direction"):
			var t: float = (LIFETIME - event.life) * 4
			if t < 1.0:
				var axis: Vector2 = event.direction
				var center: Vector2 = event.at + axis * (t * 34)
				draw_arc(center, 5 + t * 17, 0, TAU, 24, Color(CYAN, 1 - t), 2, true)
				draw_line(center - axis * 18, center + axis * 22, Color(Color.WHITE, 1 - t), 3, true)
		var pos: Vector2 = event.at - Vector2(70, 4 + (LIFETIME - event.life) * 38)
		pos.x = clampf(pos.x, 0, width - 140)
		pos.y = maxf(BAR_HEIGHT + 16.0, pos.y)
		draw_string_outline(get_theme_default_font(), pos, event.text, HORIZONTAL_ALIGNMENT_CENTER, 140, 16, 4, Color(INK, tint.a))
		_text(event.text, pos, 140, 16, tint, HORIZONTAL_ALIGNMENT_CENTER)
