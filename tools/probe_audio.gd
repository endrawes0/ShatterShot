extends SceneTree

# The launcher bounds this separate process because audio starts before the scene tree.
func _initialize() -> void:
	quit(0 if AudioServer.get_driver_name() == "PulseAudio" else 1)
