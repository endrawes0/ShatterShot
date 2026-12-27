extends RefCounted
class_name GameSettings

# Keep file compatibility and validation here. App applies the values to live nodes.
var window_mode: int = DisplayServer.WINDOW_MODE_FULLSCREEN
var resolution: Vector2i = DisplayServer.screen_get_size()
var master: float = 1.0
var music: float = 1.0
var sfx: float = 1.0
var vfx_enabled: bool = true
var vfx_intensity: float = 1.0
var ball_speed_multiplier: float = 1.0
var paddle_speed_multiplier: float = 1.0
var _config: ConfigFile = ConfigFile.new()
var _path: String

func _init(path: String = "user://settings.cfg") -> void:
	_path = path
	if _config.load(path) != OK:
		return
	var mode: Variant = _config.get_value("graphics", "window_mode", window_mode)
	if mode is int and mode in [DisplayServer.WINDOW_MODE_WINDOWED, DisplayServer.WINDOW_MODE_FULLSCREEN]:
		window_mode = mode
	var size: Variant = _config.get_value("graphics", "resolution", resolution)
	if size is Vector2i and size.x > 0 and size.y > 0:
		resolution = size
	var effects: Variant = _config.get_value("visual", "vfx_enabled", true)
	if effects is bool:
		vfx_enabled = effects
	master = _number("audio", "master")
	music = _number("audio", "music")
	sfx = _number("audio", "sfx")
	vfx_intensity = _number("visual", "vfx_intensity")
	ball_speed_multiplier = _number("gameplay", "ball_speed_multiplier", 0.5, 1.5)
	paddle_speed_multiplier = _number("gameplay", "paddle_speed_multiplier", 0.5, 1.5)

func _number(section: String, key: String, low: float = 0.0, high: float = 1.0) -> float:
	var value: Variant = _config.get_value(section, key, 1.0)
	if not (value is float or value is int) or not is_finite(value):
		return 1.0
	return clampf(value, low, high)

func save() -> Error:
	_config.set_value("graphics", "window_mode", window_mode)
	_config.set_value("graphics", "resolution", resolution)
	_config.set_value("audio", "master", master)
	_config.set_value("audio", "music", music)
	_config.set_value("audio", "sfx", sfx)
	_config.set_value("visual", "vfx_enabled", vfx_enabled)
	_config.set_value("visual", "vfx_intensity", vfx_intensity)
	_config.set_value("gameplay", "ball_speed_multiplier", ball_speed_multiplier)
	_config.set_value("gameplay", "paddle_speed_multiplier", paddle_speed_multiplier)
	return _config.save(_path)
