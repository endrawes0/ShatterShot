extends Node2D

# WSLg can lose the system cursor as it crosses into a Godot window.
# Keep native cursor shapes and add a contrasting ring around the hotspot.
var enabled: bool = OS.has_environment("WSL_DISTRO_NAME")

func _ready() -> void:
	get_window().mouse_exited.connect(hide)
	hide()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F8:
		enabled = not enabled
		visible = enabled
	elif event is InputEventMouseMotion:
		visible = enabled

func _process(_delta: float) -> void:
	if visible:
		position = get_viewport().get_mouse_position()

func _draw() -> void:
	draw_arc(Vector2.ZERO, 8, 0, TAU, 32, Color("03111b"), 5, true)
	draw_arc(Vector2.ZERO, 8, 0, TAU, 32, Color("76ffda"), 2, true)
	draw_circle(Vector2.ZERO, 2, Color.WHITE)
