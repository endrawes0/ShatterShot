extends "res://scripts/Ball.gd"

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
