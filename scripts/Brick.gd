extends StaticBody2D

signal threat_changed(delta: int)
signal destroyed(brick: Node)
signal damaged(brick: Node)
signal core_blocked_hit(brick: Node)

const BOUNCE_BALL_SCENE := preload("res://scenes/BounceBall.tscn")

const CURSE_ICON: Texture2D = preload("res://assets/icons/curse.svg")
const REGEN_ICON: Texture2D = preload("res://assets/icons/regen.svg")
const LOCKED_CORE: Texture2D = preload("res://assets/icons/locked.svg")
const EXPOSED_CORE: Texture2D = preload("res://assets/icons/exposed.svg")

@onready var rect: ColorRect = $Rect
@onready var hp_label: Label = $Rect/HpLabel
@onready var indicators: Control = $Rect/Indicators

var hp: int = 1:
	set(value):
		var previous: int = hp
		hp = maxi(0, value)
		if hp != previous:
			threat_changed.emit(hp - previous)
var max_hp: int = 1
var shielded_sides: Array = []
var regen_on_drop: bool = false
var regen_amount: int = 1
var is_cursed: bool = false
var is_armor_core: bool = false
var core_cluster_id: int = -1
var core_locked: bool = false
var suppress_curse_on_destroy: bool = false
# Specials occupy the left badge. Moving rows and rotating rails are board rules.
enum Special { NONE, EXPLOSIVE, LINKED, REINFORCEMENT, MOVING_LEFT, MOVING_RIGHT }
var special: Special = Special.NONE
var link: Node = null
var link_color: Color = Color.WHITE
var bonus_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var shards: BrickShards

func _ready() -> void:
	indicators.draw.connect(_draw_indicators)

func setup(new_hp: int, color: Color, data: Dictionary = {}) -> void:
	if rect == null:
		rect = get_node("Rect") as ColorRect
	if hp_label == null and rect != null:
		hp_label = rect.get_node("HpLabel") as Label
	max_hp = max(1, new_hp)
	hp = max_hp
	shielded_sides = data.get("shielded_sides", [])
	regen_on_drop = data.get("regen_on_drop", false)
	regen_amount = data.get("regen_amount", 1)
	is_cursed = data.get("is_cursed", false)
	is_armor_core = data.get("is_armor_core", false)
	core_cluster_id = int(data.get("core_cluster_id", -1))
	core_locked = data.get("core_locked", false)
	if rect != null:
		rect.color = color
	if indicators != null:
		indicators.queue_redraw()
	_update_label()

func set_special(kind: Special) -> void:
	special = kind
	indicators.queue_redraw()

func set_rail(side: String) -> void:
	shielded_sides = [] if side.is_empty() else [side]
	indicators.queue_redraw()

func apply_damage(amount: int) -> void:
	apply_damage_with_overkill(amount)

func apply_damage_with_overkill(amount: int, normal: Vector2 = Vector2.ZERO, ignore_shield: bool = false) -> int:
	if hp <= 0 or is_queued_for_deletion():
		return 0
	if is_armor_core and core_locked:
		core_blocked_hit.emit(self)
		damaged.emit(self)
		return 0
	if _is_shielded(normal, ignore_shield):
		return 0
	var damage: int = max(1, amount)
	var hp_before: int = hp
	hp -= damage
	if hp <= 0:
		_spawn_hit_particles(_destroy_particle_count(damage))
		_spawn_bounce_particle()
		emit_signal("destroyed", self)
		queue_free()
		return max(0, damage - hp_before)
	emit_signal("damaged", self)
	_spawn_hit_particles(_damage_particle_count(damage))
	_update_label()
	return 0

func _update_label() -> void:
	if hp_label != null:
		hp_label.text = "%d" % hp

func on_ball_drop() -> void:
	if regen_on_drop and hp > 0:
		hp += regen_amount
		_update_label()

func restore_to_max() -> void:
	# Locked cores heal surviving guards without undoing uncapped drop growth.
	if hp <= 0 or hp >= max_hp:
		return
	hp = max_hp
	_update_label()

func _is_shielded(normal: Vector2, ignore_shield: bool = false) -> bool:
	if ignore_shield:
		return false
	if shielded_sides.is_empty() or normal == Vector2.ZERO:
		return false
	var side: String = ""
	if absf(normal.x) > absf(normal.y):
		side = "left" if normal.x < 0.0 else "right"
	else:
		side = "top" if normal.y < 0.0 else "bottom"
	return shielded_sides.has(side)

func is_shielded(normal: Vector2) -> bool:
	return _is_shielded(normal, false)

func _draw_indicators() -> void:
	# Reserve the middle for HP even when every modifier is active.
	if special != Special.NONE:
		_draw_special()
	if regen_on_drop:
		var size: float = 16.0 if special == Special.NONE else 10.0
		indicators.draw_texture_rect(REGEN_ICON, Rect2(20 - size, 20 - size, size, size), false)
	if is_cursed:
		indicators.draw_texture_rect(CURSE_ICON, Rect2(44, 4, 16, 16), false)
	if is_armor_core:
		var frame: Texture2D = LOCKED_CORE if core_locked else EXPOSED_CORE
		indicators.draw_texture_rect(frame, Rect2(20, 2, 24, 20), false)
	for side: String in shielded_sides:
		match side:
			"left": _draw_rail(Vector2(1, 1), Vector2(1, 23))
			"right": _draw_rail(Vector2(63, 1), Vector2(63, 23))
			"top": _draw_rail(Vector2(1, 1), Vector2(63, 1))
			"bottom": _draw_rail(Vector2(1, 23), Vector2(63, 23))

func _draw_special() -> void:
	var center: Vector2 = Vector2(11, 12) if not regen_on_drop else Vector2(8, 8)
	var radius: float = 8.0 if not regen_on_drop else 5.0
	indicators.draw_circle(center, radius, Color("10172d"))
	var arm: float = radius * 0.64
	match special:
		Special.MOVING_LEFT, Special.MOVING_RIGHT:
			var tip: Vector2 = Vector2.RIGHT * arm * (0.6 if special == Special.MOVING_RIGHT else -0.6)
			for side: int in [-1, 1]:
				indicators.draw_line(center - tip + Vector2.UP * arm * side, center + tip, Color("94edff"), 2)
		Special.EXPLOSIVE:
			for i: int in 4:
				var axis: Vector2 = Vector2.RIGHT.rotated(i * PI / 4.0) * arm
				indicators.draw_line(center - axis, center + axis, Color("ffb34d"), 1.6)
		Special.LINKED:
			for side: int in [-1, 1]:
				indicators.draw_circle(center + Vector2(side * arm * 0.44, 0), arm * 0.58, link_color, false, 1.5)
		Special.REINFORCEMENT:
			for axis: Vector2 in [Vector2.RIGHT, Vector2.UP]:
				indicators.draw_line(center - axis * arm, center + axis * arm, Color("84ffcb"), 2.5)

func _draw_rail(start: Vector2, end: Vector2) -> void:
	var inset: Vector2 = (end - start).normalized() * 3.0
	indicators.draw_line(start, end, Color("071924"), 5.0)
	indicators.draw_line(start, end, Color("68bdde"), 3.0)
	indicators.draw_line(start + inset, end - inset, Color("ecfcff"), 2.0)

func suppress_curse() -> void:
	suppress_curse_on_destroy = true

func set_core_locked(locked: bool) -> void:
	core_locked = locked
	if indicators != null:
		indicators.queue_redraw()

func _spawn_hit_particles(count: int) -> void:
	if shards != null:
		shards.burst(position, rect.color, count)

func _spawn_bounce_particle() -> void:
	if bonus_rng.randf() > 0.1:
		return
	var bonus: Node2D = BOUNCE_BALL_SCENE.instantiate()
	get_parent().add_child(bonus)
	bonus.global_position = global_position
	var velocity: Vector2 = Vector2(bonus_rng.randf_range(-160.0, 160.0), bonus_rng.randf_range(-420.0, -220.0))
	bonus.setup(rect.color, velocity)

func _damage_particle_count(damage: int) -> int:
	return clamp(3 + damage, 3, 18)

func _destroy_particle_count(damage: int) -> int:
	return clamp(6 + damage * 2, 6, 30)
