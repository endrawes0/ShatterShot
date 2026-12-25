extends CharacterBody2D

@export var speed: float = 420.0
@export var half_width: float = 60.0
@export var slow_move_multiplier: float = 0.4

@onready var rect: ColorRect = $Rect
@onready var collider: CollisionPolygon2D = $CollisionPolygon2D

var locked_y: float = 0.0
var reserve_count: int = 0
var _motion: float = 0.0
var _impact: Vector2 = Vector2.ZERO
const COLLIDER_SEGMENTS: int = 256
const RETURN_DURATION: float = 0.21

func _ready() -> void:
	locked_y = position.y
	set_half_width(half_width)

func _physics_process(delta: float) -> void:
	var right_strength: float = float(Input.get_action_strength("ui_right"))
	var left_strength: float = float(Input.get_action_strength("ui_left"))
	var direction: float = right_strength - left_strength

	var speed_multiplier: float = 1.0
	if absf(direction) > 0.001 and Input.is_action_pressed("paddle_slow"):
		speed_multiplier = clampf(slow_move_multiplier, 0.1, 1.0)
	velocity.x = direction * speed * speed_multiplier
	velocity.y = 0.0
	move_and_slide()

	var layout_width: float = App.get_layout_size().x
	var clamped_x: float = clamp(position.x, half_width, layout_width - half_width)
	position.x = clamped_x
	position.y = locked_y
	_update_effects(delta)

func _draw() -> void:
	if reserve_count == 0:
		# The center tick marks a straight return without resembling a banked ball.
		draw_line(Vector2(0, -3), Vector2(0, 3), Color("8debf1"), 2.0)
		for side: float in [-1.0, 1.0]:
			draw_line(Vector2(4.0 * side, 0), Vector2(half_width * 0.32 * side, 0), Color("267084"), 1.0, true)
		return
	# Keep the lights round and centered even on an upgraded paddle.
	var spacing: float = minf(10.0, half_width * 0.86 / reserve_count)
	var radius: float = spacing * 0.36
	for i: int in range(reserve_count):
		var center: Vector2 = Vector2((i - (reserve_count - 1) * 0.5) * spacing, 0.0)
		draw_circle(center, radius, Color("ff8d32"), true, -1.0, true)
		draw_circle(center + Vector2.UP * radius * 0.15, radius * 0.74, Color("ffcf60"), true, -1.0, true)
		draw_circle(center - Vector2.ONE * radius * 0.27, radius * 0.38, Color("fff8ce"), true, -1.0, true)

func flash_contact(world_x: float) -> void:
	if App.get_vfx_enabled():
		_impact = Vector2(world_x - global_position.x, 1.0)

func _update_effects(delta: float) -> void:
	var intensity: float = App.get_vfx_intensity() if App.get_vfx_enabled() else 0.0
	var target: float = clampf(velocity.x / maxf(speed, 1.0), -1.0, 1.0) * intensity
	if _motion != target:
		_motion = move_toward(_motion, target, delta * 12.0) if intensity > 0.0 else 0.0
		rect.material.set_shader_parameter("motion", _motion)
	if _impact.y > 0.0:
		_impact.y = maxf(0.0, _impact.y - delta / RETURN_DURATION) if intensity > 0.0 else 0.0
		rect.material.set_shader_parameter("impact", Vector2(_impact.x, _impact.y * intensity))

func set_half_width(value: float) -> void:
	half_width = max(20.0, value)
	rect.size.x = half_width * 2.0
	rect.position.x = -half_width
	rect.material.set_shader_parameter("half_size", rect.size * 0.5)
	_update_collider_polygon()
	queue_redraw()

func _update_collider_polygon() -> void:
	if collider == null:
		return
	var size: Vector2 = rect.size if rect else Vector2(half_width * 2.0, 16.0)
	var half_size: Vector2 = size * 0.5
	var points := PackedVector2Array()
	for i in range(COLLIDER_SEGMENTS):
		var angle: float = TAU * float(i) / float(COLLIDER_SEGMENTS)
		points.append(Vector2(cos(angle) * half_size.x, sin(angle) * half_size.y))
	collider.polygon = points

func set_locked_y(value: float) -> void:
	locked_y = value

func set_reserve_count(value: int) -> void:
	reserve_count = max(0, value)
	queue_redraw()
