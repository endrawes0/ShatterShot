extends CharacterBody2D
class_name Ball

const BallModEffect = preload("res://scripts/ball_mods/BallModEffect.gd")
const ExplosiveMod = preload("res://scripts/ball_mods/ExplosiveMod.gd")
const SpikesMod = preload("res://scripts/ball_mods/SpikesMod.gd")
const MiracleMod = preload("res://scripts/ball_mods/MiracleMod.gd")
const GhostShape = preload("res://scripts/effects/GhostShape.gd")

signal lost(ball: Node)
signal mod_consumed(mod_id: String)
signal caught(ball: Node)

@export var speed: float = 320.0
@export var paddle_path: NodePath

@onready var paddle: Node2D = _resolve_paddle()
@onready var bounce_player: AudioStreamPlayer = $BounceSfx
@onready var rect: ColorRect = $Rect

var launched: bool = false
const OFFSET: Vector2 = Vector2(0, -32)
var damage: int = 1
const MAX_CONTACTS: int = 6
var base_damage: int = 1
var ball_mod: String = ""
var mod_effects: Dictionary = {}
var active_mod_effect: BallModEffect = null

const EXPLOSION_RADIUS: float = 80.0
const DEFAULT_MOD_COLOR: Color = Color("ff9d38")
const GHOST_SPACING: float = 10.0
const GHOST_LIFETIME: float = 0.22
const GHOST_ALPHA: float = 0.45
var mod_colors: Dictionary = {}
var _ghost_last_pos: Vector2 = Vector2.ZERO

func _enter_tree() -> void:
	add_to_group("balls")

func _ready() -> void:
	base_damage = damage
	_init_mod_effects()
	_update_ball_color()
	_ghost_last_pos = position

func _physics_process(delta: float) -> void:
	if not launched:
		if paddle == null:
			paddle = _resolve_paddle()
			if paddle == null:
				return
		global_position = paddle.global_position + OFFSET
		_ghost_last_pos = position
		return

	_move_ball(delta)
	if is_queued_for_deletion():
		return
	_update_ghosts()
	if velocity.y > 0.0 and position.y > App.get_layout_size().y + 40:
		var mod_effect: BallModEffect = active_mod_effect
		if mod_effect != null and mod_effect.on_ball_lost(self):
			return
		_reset()
		emit_signal("lost", self)

func _move_ball(delta: float) -> void:
	var remaining_time: float = delta
	var contacts: Array[PhysicsBody2D] = []
	for iteration: int in MAX_CONTACTS:
		var motion: Vector2 = velocity * remaining_time
		if motion.is_zero_approx():
			break
		var hit: KinematicCollision2D = move_and_collide(motion)
		if hit == null:
			break
		var body: PhysicsBody2D = hit.get_collider() as PhysicsBody2D
		var normal: Vector2 = hit.get_normal()
		remaining_time *= clampf(hit.get_remainder().length() / motion.length(), 0.0, 1.0)
		if body == null:
			break
		if body.is_queued_for_deletion():
			add_collision_exception_with(body)
			continue
		if body is Ball:
			_resolve_pair(body, normal)
			# Kinematic bodies move sequentially. Do not hit the other ball's
			# stationary proxy again while consuming the rest of this motion.
			add_collision_exception_with(body)
			contacts.append(body)
			continue
		if velocity.dot(normal) >= 0.0:
			break
		_play_bounce_sfx()
		if body.is_in_group("bricks"):
			_hit_brick(body, hit)
			if body.is_queued_for_deletion():
				add_collision_exception_with(body)
		elif body.name == "Paddle" and normal.y < 0.0 and velocity.y > 0.0:
			_bounce_from_paddle(body)
			caught.emit(self)
		else:
			velocity = velocity.bounce(normal)
		if is_queued_for_deletion():
			break
	for body: PhysicsBody2D in contacts:
		remove_collision_exception_with(body)

func _resolve_pair(other: Ball, normal: Vector2) -> void:
	# Exchange normal velocity only when closing, keeping each ball's speed buff.
	var closing: float = (velocity - other.velocity).dot(normal)
	if closing >= 0.0:
		return
	var outgoing: Vector2 = velocity - closing * normal
	var other_outgoing: Vector2 = other.velocity + closing * normal
	velocity = (normal if outgoing.is_zero_approx() else outgoing.normalized()) * speed
	other.velocity = (-normal if other_outgoing.is_zero_approx() else other_outgoing.normalized()) * other.speed
	# Normalizing unequal speeds can put a faster ball back on a closing path.
	if (velocity - other.velocity).dot(normal) < 0.0:
		if velocity.dot(normal) < 0.0:
			velocity = velocity.bounce(normal)
		if other.velocity.dot(normal) > 0.0:
			other.velocity = other.velocity.bounce(normal)
	_play_bounce_sfx()

func _hit_brick(brick: PhysicsBody2D, hit: KinematicCollision2D) -> void:
	var effect: BallModEffect = active_mod_effect
	var context: Dictionary = {}
	if effect != null:
		context = effect.on_before_damage(self, brick, hit)
	var ignore_shield: bool = effect != null and effect.get_overkill_flag(self, brick, hit)
	var remaining: int = brick.apply_damage_with_overkill(damage, hit.get_normal(), ignore_shield)
	if effect != null:
		effect.on_after_overkill(self, brick, hit, remaining, context)
	if remaining > 0:
		damage = remaining
	else:
		velocity = velocity.bounce(hit.get_normal())

func launch_with_angle(angle: float) -> void:
	launched = true
	base_damage = damage
	velocity = Vector2(0, -1).rotated(angle) * speed


func _bounce_from_paddle(paddle_node: Node2D) -> void:
	var half_width := 60.0
	if paddle_node.has_method("get"):
		half_width = float(paddle_node.get("half_width"))
	var rel: float = (global_position.x - paddle_node.global_position.x) / max(1.0, half_width)
	var angle: float = clamp(rel, -1.0, 1.0) * 0.9
	damage = base_damage
	velocity = Vector2(angle, -1.0).normalized() * speed

func _reset() -> void:
	launched = false
	velocity = Vector2.ZERO
	_ghost_last_pos = position


func set_ball_mod(mod_id: String) -> void:
	if mod_effects.is_empty():
		_init_mod_effects()
	ball_mod = mod_id
	active_mod_effect = mod_effects.get(mod_id, null)
	_update_ball_color()

func set_mod_colors(colors: Dictionary) -> void:
	mod_colors = colors
	_update_ball_color()

func _resolve_paddle() -> Node2D:
	if paddle_path != NodePath(""):
		var node := get_node_or_null(paddle_path)
		if node is Node2D:
			return node
	var fallback := get_tree().root.find_child("Paddle", true, false)
	return fallback if fallback is Node2D else null

func _play_bounce_sfx() -> void:
	App.play_bounce_sfx(bounce_player)

func _update_ball_color() -> void:
	if rect == null:
		return
	var color: Color = DEFAULT_MOD_COLOR
	if not mod_colors.is_empty():
		color = mod_colors.get(ball_mod, mod_colors.get("", DEFAULT_MOD_COLOR))
	rect.color = color
	queue_redraw()

func _draw() -> void:
	if rect == null:
		return
	var radius: float = rect.size.x * 0.5
	if App.get_vfx_enabled():
		draw_circle(Vector2.ZERO, radius * 1.8, Color(rect.color, 0.14))
	draw_circle(Vector2.ZERO, radius, rect.color, true, -1.0, true)
	draw_circle(Vector2.ZERO, radius * 0.66, rect.color.lightened(0.5))
	draw_circle(Vector2(-2, -2), radius * 0.35, Color.WHITE)

func _update_ghosts() -> void:
	if not App.get_vfx_enabled():
		return
	var intensity: float = App.get_vfx_intensity()
	if intensity <= 0.0:
		return
	if _ghost_last_pos == Vector2.ZERO:
		_ghost_last_pos = position
		return
	var spacing: float = GHOST_SPACING / max(0.1, intensity)
	if _ghost_last_pos.distance_to(position) < spacing:
		return
	_ghost_last_pos = position
	_spawn_ghost()

func _spawn_ghost() -> void:
	var parent_node := get_parent()
	if parent_node == null:
		return
	var ghost := GhostShape.new()
	ghost.position = position
	ghost.z_index = rect.z_index if rect else 0
	parent_node.add_child(ghost)
	var base_color := rect.color if rect else DEFAULT_MOD_COLOR
	base_color.a = clampf(GHOST_ALPHA * App.get_vfx_intensity(), 0.0, 1.0)
	var size: Vector2 = rect.size if rect else Vector2(16, 16)
	ghost.setup(GhostShape.SHAPE_CIRCLE, size, base_color, GHOST_LIFETIME)

func _trigger_explosion(center: Vector2) -> void:
	var bricks: Array = get_tree().get_nodes_in_group("bricks")
	for brick in bricks:
		if brick is Node2D and (brick as Node2D).global_position.distance_to(center) <= EXPLOSION_RADIUS:
			_apply_explosion_damage(brick)

func _apply_explosion_damage(brick: Object) -> void:
	if brick == null:
		return
	var capped_amount: int = 999
	if brick.has_method("get"):
		var hp_value: Variant = brick.get("hp")
		if typeof(hp_value) == TYPE_INT and hp_value > 0:
			capped_amount = min(capped_amount, int(hp_value))
	if brick.has_method("apply_damage_with_overkill"):
		if brick.has_method("suppress_curse"):
			brick.suppress_curse()
		brick.apply_damage_with_overkill(capped_amount, Vector2.ZERO, true)
	elif brick.has_method("apply_damage"):
		brick.apply_damage(capped_amount)

func _consume_mod(mod_id: String) -> void:
	set_ball_mod("")
	emit_signal("mod_consumed", mod_id)

func _init_mod_effects() -> void:
	if not mod_effects.is_empty():
		return
	mod_effects = {
		"explosive": ExplosiveMod.new(),
		"spikes": SpikesMod.new(),
		"miracle": MiracleMod.new()
	}
