extends CharacterBody2D
class_name Ball

const BallModEffect = preload("res://scripts/ball_mods/BallModEffect.gd")
const ExplosiveMod = preload("res://scripts/ball_mods/ExplosiveMod.gd")
const SpikesMod = preload("res://scripts/ball_mods/SpikesMod.gd")
const MiracleMod = preload("res://scripts/ball_mods/MiracleMod.gd")

signal lost(ball: Node)
signal mod_consumed(mod_id: String)
signal caught(ball: Node)
signal pierced(at: Vector2, direction: Vector2, carry: int)

@export var speed: float = 320.0

@onready var bounce_player: AudioStreamPlayer = $BounceSfx
@onready var rect: ColorRect = $Rect

var launched: bool = false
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
const MAX_GHOSTS: int = 16
var _trail: Array[Vector3] = [] # Local x, y, and remaining lifetime.
var _ghost_last_pos: Vector2 = Vector2.ZERO
var _shallow_seconds: float = 0.0
var _blocked_contacts: int = 0

func _enter_tree() -> void:
	add_to_group("balls")

func _ready() -> void:
	# Both ball types must render above the board and shard effects.
	z_index = 2
	base_damage = damage
	_init_mod_effects()
	_update_ball_color()
	_ghost_last_pos = position

func _physics_process(delta: float) -> void:
	if not launched or is_queued_for_deletion():
		return
	_move_ball(delta)
	if is_queued_for_deletion():
		return
	_recover_stalled_path(delta)
	_update_ghosts(delta)
	if velocity.y > 0.0 and position.y > App.get_layout_size().y + 40:
		var mod_effect: BallModEffect = active_mod_effect
		if mod_effect != null and mod_effect.on_ball_lost(self):
			return
		_reset()
		emit_signal("lost", self)

func _recover_stalled_path(delta: float) -> void:
	# A glancing pair collision can leave a ball travelling sideways forever.
	# Preserve shallow shots that are still crossing the board or dealing damage.
	if absf(velocity.y) < speed * 0.025:
		_shallow_seconds += delta
	else:
		_shallow_seconds = 0.0
	if _shallow_seconds < 1.5 and _blocked_contacts < 12:
		return
	var x_sign: float = -1.0 if velocity.x < 0.0 else 1.0
	velocity = Vector2(x_sign * maxf(absf(velocity.x), speed * 0.25),
		maxf(absf(velocity.y), speed * 0.32)).normalized() * speed
	_shallow_seconds = 0.0
	_blocked_contacts = 0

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
			_blocked_contacts = 0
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
	var prior_hp: int = brick.hp
	var effect: BallModEffect = active_mod_effect
	var context: Dictionary = {}
	if effect != null:
		context = effect.on_before_damage(self, brick, hit)
	var ignore_shield: bool = effect != null and effect.get_overkill_flag(self, brick, hit)
	var remaining: int = brick.apply_damage_with_overkill(damage, hit.get_normal(), ignore_shield)
	if brick.hp < prior_hp:
		_shallow_seconds = 0.0
		_blocked_contacts = 0
	else:
		_blocked_contacts += 1
	if effect != null:
		effect.on_after_overkill(self, brick, hit, remaining, context)
	if remaining > 0 or context.get("used_spikes", false):
		pierced.emit(hit.get_position(), velocity.normalized(), remaining)
		Audio.impacts.play("pierce")
	elif brick.hp == prior_hp:
		Audio.impacts.play("shield")
	elif brick.is_cursed:
		Audio.impacts.play("curse")
	elif brick.regen_on_drop:
		Audio.impacts.play("regen")
	elif brick.special == brick.Special.EXPLOSIVE:
		Audio.impacts.play("blast")
	elif brick.special != brick.Special.NONE:
		Audio.impacts.play("link")
	if remaining > 0:
		damage = remaining
	else:
		velocity = velocity.bounce(hit.get_normal())

func launch_with_angle(angle: float) -> void:
	launched = true
	_ghost_last_pos = position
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
	for sample: Vector3 in _trail:
		var offset: Vector2 = Vector2(sample.x, sample.y) - position
		var tint: Color = Color(rect.color, GHOST_ALPHA * sample.z / GHOST_LIFETIME)
		if rect.visible:
			draw_rect(Rect2(offset - rect.size * 0.5, rect.size), tint)
		else:
			draw_circle(offset, radius, tint)
	if rect.visible:
		return
	if App.get_vfx_enabled():
		draw_circle(Vector2.ZERO, radius * 1.8, Color(rect.color, 0.14))
	draw_circle(Vector2.ZERO, radius, rect.color, true, -1.0, true)
	draw_circle(Vector2.ZERO, radius * 0.66, rect.color.lightened(0.5))
	draw_circle(Vector2(-2, -2), radius * 0.35, Color.WHITE)

func _update_ghosts(delta: float) -> void:
	var intensity: float = App.get_vfx_intensity() if App.get_vfx_enabled() else 0.0
	if intensity <= 0.0:
		if not _trail.is_empty():
			_trail.clear()
			queue_redraw()
		return
	for i: int in _trail.size():
		_trail[i].z -= delta
	while not _trail.is_empty() and _trail[0].z <= 0.0:
		_trail.pop_front()
	var spacing: float = GHOST_SPACING / maxf(0.1, intensity)
	if _ghost_last_pos.distance_squared_to(position) >= spacing * spacing:
		if _trail.size() == MAX_GHOSTS:
			_trail.pop_front()
		_trail.append(Vector3(_ghost_last_pos.x, _ghost_last_pos.y, GHOST_LIFETIME))
		_ghost_last_pos = position
	queue_redraw()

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
