extends Node2D
class_name EncounterBoard

# Board clocks live under Bricks so deck/map previews suspend movement too.
const Block = preload("res://scripts/Brick.gd")
const RAILS: Array[String] = ["left", "top", "right", "bottom", ""]
const REINFORCEMENT_HP: int = 2
const STEP_SECONDS: float = 2.5
const BOSS_ICONS: Dictionary = {
	"boss_act1": preload("res://assets/icons/warden.svg"),
	"boss_act2": preload("res://assets/icons/leviathan.svg"),
	"boss_act3": preload("res://assets/icons/crown.svg")
}
const PAIRS: Array[Color] = [Color("79fbff"), Color("ff90ce"), Color("fff588")]

signal reinforcement_requested(cell: Vector2i)

var title: String
var detail: String
var phase: int = 1
var _pattern: String
var _bricks: Array[Node]
var _pitch: Vector2
var _guards: int
var _drift: Dictionary[Node, Vector2] = {} # Resting x, signed amplitude
var _forward: bool = true
var _blast_grid: Dictionary[Vector2, Block] = {}
var _clock: float = 0.0
var _rail_index: int = 0
var _relay: Block
var _reserve_cell: Vector2i
var _echoing: bool = false
var _intro: bool = true
var _banner_center: Vector2

func setup(config: EncounterConfig, bricks: Array[Node], pitch: Vector2, margin: float) -> void:
	set_physics_process(false)
	_bricks = bricks
	_pitch = pitch
	_banner_center = Vector2(App.get_layout_size().x * 0.5, margin + pitch.y * config.rows + 46)
	if bricks.is_empty():
		return
	if config.is_boss:
		_pattern = config.pattern_id
		match _pattern:
			"boss_act1":
				title = "THE WARDEN"
				_set_rails()
			"boss_act2":
				title = "THE LEVIATHAN"
				detail = "Clear left guards to expose the core. Locked hits heal them."
				_enable_drift()
			"boss_act3":
				title = "THE CROWN"
				_guards = _guard_count()
				detail = "I   ·   Break half the guards to ignite the rest. Locked hits heal guards."
	elif config.encounter_kind == "elite":
		match config.pattern_id:
			"elite_split_fortress":
				title = "ELITE   /   CONDUIT"
				_link_wings()
			"elite_pinwheel":
				title = "ELITE   /   CROSSWIND"
				detail = "Rows slide in opposite directions. Aim ahead of the drift."
				_enable_drift()
			"elite_ring_pylons":
				title = "ELITE   /   RESERVES"
				# The ring leaves row one, column one free.
				_reserve_cell = Vector2i(1, 1)
				_relay = bricks[bricks.size() - 1] as Block
				_relay.set_special(Block.Special.REINFORCEMENT)
				detail = "Break the green + before a drop or it calls a 2 HP guard."
			_:
				title = "ELITE   /   FUSE"
				_place_fuses()
	elif config.id == "combat_mid":
		title = "FUSE"
		_place_fuses()
	elif config.id == "combat_late":
		title = "CONDUIT"
		_link_wings()
	queue_redraw()

func set_in_flight(active: bool) -> void:
	if active and _intro:
		_intro = false
		if _pattern == "boss_act1":
			_set_rails()
		queue_redraw()
	set_physics_process(active and not _bricks.is_empty() and ((_pattern == "boss_act1" and _bricks.size() > 1) or not _drift.is_empty()))

func _physics_process(delta: float) -> void:
	var previous_tick: int = floori(_clock * 15)
	_clock += delta
	if _pattern == "boss_act1":
		if _clock >= STEP_SECONDS:
			_clock -= STEP_SECONDS
			_rail_index = (_rail_index + 1) % RAILS.size()
			_set_rails()
		if floori(_clock * 15) != previous_tick:
			queue_redraw()
	else:
		var shift: float = sin(_clock * 1.45)
		var forward: bool = cos(_clock * 1.45) > 0
		if forward != _forward:
			_forward = forward
			_update_arrows()
		for brick: Block in _drift:
			var path: Vector2 = _drift[brick]
			brick.position.x = path.x + shift * path.y

func _enable_drift() -> void:
	var first: Block = _bricks[0]
	var width: float = App.get_layout_size().x
	var swing: float = _pitch.x * 0.72
	var left: float = width
	var right: float = 0.0
	for brick: Block in _bricks:
		left = minf(left, brick.position.x - _pitch.x * 0.5)
		right = maxf(right, brick.position.x + _pitch.x * 0.5)
	# Reserve the right-hand mod panel's lane even when it opens mid-room.
	var bias: float = clampf(right + swing + 180.0 - width, 0.0, left * 0.5)
	swing = clampf(minf(left - bias, width - right + bias), 0.0, swing)
	for brick: Block in _bricks:
		var row: int = roundi((brick.position.y - first.position.y) / _pitch.y)
		brick.position.x -= bias
		_drift[brick] = Vector2(brick.position.x, swing if row % 2 == 0 else -swing)

	_update_arrows()

func _update_arrows() -> void:
	for brick: Block in _drift:
		var right: bool = (_drift[brick].y > 0) == _forward
		brick.set_special(Block.Special.MOVING_RIGHT if right else Block.Special.MOVING_LEFT)

	if _pattern == "boss_act2":
		_update_wings()

func _update_wings() -> void:
	# Only the lower face closes. Bank shots and Spikes can reach either wing.
	var left: bool = false
	var right: bool = false
	for brick: Block in _bricks:
		left = left or brick.core_cluster_id == 0
		right = right or brick.core_cluster_id == 1
	for brick: Block in _bricks:
		var shield: bool = left and right and (brick.core_cluster_id == 1) == _forward
		brick.set_rail("bottom" if shield else "")
	if left and right:
		var hint: String = "Clear the left guards. Locked hits heal them." if not _left_core_exposed() else "Core exposed."
		detail = "Open below on the %s. %s" % ["left" if _forward else "right", hint]
	else:
		detail = "Last wing open. Clear the remaining bricks."
	queue_redraw()

func _set_rails() -> void:
	if _bricks.size() == 1:
		_bricks[0].set_rail("")
		detail = "Last brick exposed."
		set_physics_process(false)
		queue_redraw()
		return
	var side: String = RAILS[_rail_index]
	for brick: Block in _bricks:
		brick.set_rail(side)
	var next: String = RAILS[(_rail_index + 1) % RAILS.size()]
	detail = "%s   →   %s" % [
		"EXPOSED" if side.is_empty() else "Shield " + side,
		"EXPOSED" if next.is_empty() else "Shield " + next
	]
	if _intro:
		detail = "Shields rotate every 2.5 s, then fall for one beat. " + detail
	queue_redraw()

func _place_fuses() -> void:
	detail = "Orange sparks explode for 2 damage to neighboring bricks."
	for i: int in range(1, _bricks.size(), 5):
		_bricks[i].set_special(Block.Special.EXPLOSIVE)

func _link_wings() -> void:
	detail = "Matching rings share hits. Each hit deals 1 extra damage to its twin."
	var count: int = mini(PAIRS.size(), _bricks.size() / 2)
	for i: int in count:
		var index: int = floori(float(i) * _bricks.size() / (2 * count))
		_link(_bricks[index], _bricks[_bricks.size() - 1 - index], PAIRS[i])

func _link(a: Block, b: Block, tint: Color) -> void:
	a.link = b
	b.link = a
	for brick: Block in [a, b]:
		brick.link_color = tint
		brick.set_special(Block.Special.LINKED)
		brick.damaged.connect(_echo_hit)

func _echo_hit(brick: Block) -> void:
	if _echoing or brick.link == null:
		return
	_echoing = true
	brick.link.apply_damage(1)
	_echoing = false

func on_removed(brick: Block) -> void:
	_drift.erase(brick)
	_blast_grid.erase(brick.position)
	if brick == _relay:
		_relay = null
		detail = "Signal broken. No reinforcements."
		queue_redraw()
	if brick.link != null:
		var twin: Block = brick.link as Block
		brick.link = null
		twin.link = null
		twin.set_special(Block.Special.NONE)
		twin.damaged.disconnect(_echo_hit)
		if not _echoing:
			twin.apply_damage(1)
	if brick.special == Block.Special.EXPLOSIVE:
		# Fuse formations use a fixed lattice. Erase on death before cascading, so
		# a chain does eight lookups per burst without copying a mutating array.
		if _blast_grid.is_empty():
			for target: Block in _bricks:
				_blast_grid[target.position] = target
		for dx: int in range(-1, 2):
			for dy: int in range(-1, 2):
				if dx == 0 and dy == 0:
					continue
				var target: Block = _blast_grid.get(brick.position + Vector2(dx, dy) * _pitch)
				if target != null and not target.is_armor_core:
					target.apply_damage(2)
	if _bricks.is_empty():
		set_physics_process(false)
		hide()
	elif _pattern == "boss_act1" and _bricks.size() == 1:
		_set_rails()
	elif _pattern == "boss_act3":
		_advance_crown()
	elif _pattern == "boss_act2":
		_update_wings()

func _left_core_exposed() -> bool:
	for brick: Block in _bricks:
		if brick.is_armor_core:
			return not brick.core_locked
	return false

func _guard_count() -> int:
	var count: int = 0
	for brick: Block in _bricks:
		if not brick.is_armor_core:
			count += 1
	return count

func _advance_crown() -> void:
	var remaining: int = maxi(0, _bricks.size() - 2) # Two locked cores outlast all guards.
	if phase == 1 and remaining * 2 <= _guards:
		phase = 2
		detail = "II   ·   Guards now explode for 2 damage. Break all to link the cores."
		for brick: Block in _bricks:
			if not brick.is_armor_core:
				brick.set_special(Block.Special.EXPLOSIVE)
		queue_redraw()
	if phase == 2 and remaining == 0:
		phase = 3
		detail = "III   ·   Cores exposed. Strikes echo for 1 damage to the twin."
		for brick: Block in _bricks:
			brick.set_rail("")
		if _bricks.size() == 2:
			_link(_bricks[0], _bricks[1], PAIRS[0])
		queue_redraw()
	elif phase == 3 and _bricks.size() == 1:
		detail = "III   ·   Last core exposed."
		queue_redraw()

func pending_guard_hp() -> int:
	return REINFORCEMENT_HP if _relay != null else 0

func on_drop() -> void:
	if _relay == null:
		return
	_relay.set_special(Block.Special.NONE)
	_relay = null
	reinforcement_requested.emit(_reserve_cell)
	detail = "Guard deployed. No further reinforcements."
	queue_redraw()

func on_descent(margin: float) -> void:
	_blast_grid.clear()
	_banner_center.y = margin + _pitch.y * 0.45
	queue_redraw()

func _draw() -> void:
	if title.is_empty():
		return
	var icon: Texture2D = BOSS_ICONS.get(_pattern)
	var large: bool = _intro and icon != null
	var accent: Color = Color("e5afff") if icon != null else Color("ffcf81")
	var font: Font = ThemeDB.fallback_font
	var heading: int = 22 if large else 14
	var text_width: float = font.get_string_size(detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var title_width: float = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, heading).x
	var width: float = maxf(text_width, title_width) + 106 if large else text_width + title_width + 52
	var box: Rect2 = Rect2(_banner_center - Vector2(width / 2, 34 if large else 13), Vector2(width, 68 if large else 26))
	draw_rect(box, Color("071724db"))
	draw_line(box.position, box.position + Vector2(0, box.size.y), accent, 3)
	var origin: Vector2 = box.position + Vector2(14, 18)
	if large:
		draw_texture_rect(icon, Rect2(box.position + Vector2(12, 10), Vector2(48, 48)), false)
		origin += Vector2(58, 12)
	draw_string(font, origin, title, HORIZONTAL_ALIGNMENT_LEFT, -1, heading, accent)
	var offset: Vector2 = Vector2(0, 22) if large else Vector2(title_width + 20, 0)
	draw_string(font, origin + offset, detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("dbf4ff"))
	if _pattern == "boss_act1":
		var start: Vector2 = Vector2(box.position.x, box.end.y)
		draw_line(start, start + Vector2(width * (1.0 - _clock / STEP_SECONDS), 0), accent, 2)
