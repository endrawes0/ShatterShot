extends Node2D
class_name CombatManager

signal ball_lost(ball: Node)
signal caught(ball: Node)
signal mod_consumed(mod_id: String)

const BALL_SCENE: PackedScene = preload("res://scenes/Ball.tscn")
const LAUNCH_DELAY: float = 0.1

var damage_bonus: int = 0
var damage_multiplier: int = 1
var extra_balls: int = 0
var reserve: int = 0
var speed_multiplier: float = 1.0
var launch_cooldown: float = 0.0
var active_balls: Array[Ball] = []

func begin_turn(bonus: int) -> void:
	damage_bonus = 0
	damage_multiplier = 1
	extra_balls = bonus
	reserve = 0
	speed_multiplier = 1.0
	launch_cooldown = 0.0

func _physics_process(delta: float) -> void:
	launch_cooldown = maxf(0.0, launch_cooldown - delta)

func can_launch_reserve() -> bool:
	return reserve > 0 and launch_cooldown <= 0.0

func launch(origin: Vector2, speed_factor: float, mod_id: String, colors: Dictionary) -> void:
	launch_cooldown = LAUNCH_DELAY
	var ball: Ball = BALL_SCENE.instantiate() as Ball
	ball.damage = (1 + damage_bonus) * damage_multiplier
	ball.speed *= speed_multiplier * speed_factor
	ball.set_mod_colors(colors)
	ball.set_ball_mod(mod_id)
	add_child(ball)
	ball.global_position = origin
	ball.lost.connect(ball_lost.emit)
	ball.caught.connect(caught.emit)
	ball.mod_consumed.connect(mod_consumed.emit)
	active_balls.append(ball)
	ball.launch_with_angle(0.0)

func retire(ball: Node) -> void:
	active_balls.erase(ball)
	ball.queue_free()

func clear() -> void:
	for ball: Ball in active_balls:
		ball.queue_free()
	active_balls.clear()
	reserve = 0
