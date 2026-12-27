extends "res://scripts/Ball.gd"

var magnet_target: Node2D
var card_context: CardContext

func _physics_process(delta: float) -> void:
	if launched and card_context != null and card_context.magnet_radius > 0.0 and is_instance_valid(magnet_target):
		_steer_toward(magnet_target.global_position, card_context.magnet_radius, delta)
	super._physics_process(delta)

func _steer_toward(target: Vector2, radius: float, delta: float) -> void:
	var offset: Vector2 = target - global_position
	if velocity.y <= 0.0 or offset.y <= 0.0 or offset.length_squared() > radius * radius:
		return
	var turn: float = clampf(velocity.angle_to(offset), -5.0 * delta, 5.0 * delta)
	velocity = velocity.rotated(turn)

func _enter_tree() -> void:
	add_to_group("bounce_balls")
	super._enter_tree()

func setup(color: Color, initial_velocity: Vector2) -> void:
	if rect:
		rect.color = color
	if initial_velocity.length() > 0.0:
		speed = initial_velocity.length()
		velocity = initial_velocity
		_ghost_last_pos = position
		launched = true

func _reset() -> void:
	queue_free()
