extends Node

const MENU_SCENE: PackedScene = preload("res://scenes/MainMenu.tscn")
const RUN_SCENE: PackedScene = preload("res://scenes/Main.tscn")
const HELP_SCENE: PackedScene = preload("res://scenes/Help.tscn")
const SETTINGS_SCENE: PackedScene = preload("res://scenes/Settings.tscn")
const FALLBACK_BASE_RESOLUTION: Vector2i = Vector2i(800, 600)
const UI_SCALE: float = 0.75
const UI_PARTICLE_IGNORE_GROUP: String = ButtonFeedback.UI_PARTICLE_IGNORE_GROUP
const UnlockManagerScript = preload("res://scripts/managers/UnlockManager.gd")

var run_archive: RunArchive = RunArchive.new()
var menu_instance: Node = null
var run_instance: Node = null
var help_instance: Node = null
var settings_instance: Node = null
var _layout_resolution_cache: Vector2i = Vector2i.ZERO
var _layout_size_cache: Vector2 = Vector2.ZERO
var _global_theme: Theme = null
var _feedback: ButtonFeedback = ButtonFeedback.new()
var _menu_music_restart_after_run: bool = false
var _rest_music_active_until_planning: bool = false
var _settings: GameSettings
var _test_lab_unlocked: bool = false
var _quitting: bool = false
var _native_tooltip: PopupPanel
var _pointer: Vector2
var unlock_manager: UnlockManager = null

func _ready() -> void:
	# Godot 4.5 Linux exports disconnect embedded Popup handlers twice.
	# https://github.com/godotengine/godot/issues/89657
	set_process_input(false)
	if OS.has_feature("linux") and OS.has_feature("template"):
		if DisplayServer.get_name() == "headless":
			get_tree().root.gui_embed_subwindows = false
		elif DisplayServer.has_feature(DisplayServer.FEATURE_SUBWINDOWS):
			set_process_input(true)
			get_tree().node_added.connect(_configure_popup)
	add_child(_feedback)
	_ensure_spacebar_not_ui_select()
	_ensure_paddle_keyboard_inputs()
	_apply_global_theme()
	_apply_saved_settings()
	_ensure_unlock_manager()
	_refresh_layout_cache()
	_connect_window_signals()
	get_tree().auto_accept_quit = false
	get_tree().root.close_requested.connect(request_quit)

func _configure_popup(node: Node) -> void:
	# Include automatic tooltips and OptionButton menus, keeping their
	# ConfirmationDialog owners embedded in the game.
	if node is Popup and not node.visible:
		node.force_native = true
		if node is PopupPanel and node.theme_type_variation == &"TooltipPanel":
			node.visibility_changed.connect(_show_tooltip.bind(node))

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_pointer = event.position
		if is_instance_valid(_native_tooltip) and _native_tooltip.visible:
			_place_tooltip(_native_tooltip)

func _show_tooltip(panel: PopupPanel) -> void:
	if panel.visible:
		_native_tooltip = panel
		_place_tooltip(panel)
	elif panel == _native_tooltip:
		_native_tooltip = null

func _place_tooltip(panel: PopupPanel) -> void:
	# Embedded owners report canvas units. A native tooltip needs absolute
	# desktop pixels, including the game's current stretch and window origin.
	var window: Window = get_tree().root
	var mouse: Vector2i = window.position + Vector2i((window.get_screen_transform() * _pointer).round())
	if panel.get_parent().get_viewport() != window:
		# Embedded dialogs receive pointer events in their own viewport.
		mouse = DisplayServer.mouse_get_position()
	var bounds: Rect2i = Rect2i(window.position, window.size)
	var screen: int = DisplayServer.get_screen_from_rect(Rect2i(mouse, Vector2i.ONE))
	if screen >= 0:
		bounds = bounds.intersection(DisplayServer.screen_get_usable_rect(screen))
	panel.position = _tooltip_position(mouse, panel.size, bounds)

func _tooltip_position(mouse: Vector2i, extent: Vector2i, bounds: Rect2i) -> Vector2i:
	const GAP: int = 12
	var pos: Vector2i = mouse + Vector2i(GAP, GAP)
	if pos.x + extent.x > bounds.end.x:
		pos.x = mouse.x - extent.x - GAP
	if pos.y + extent.y > bounds.end.y:
		pos.y = mouse.y - extent.y - GAP
	return pos.min(bounds.end - extent).max(bounds.position)

func request_quit() -> void:
	if _quitting:
		return
	_quitting = true
	prepare_shutdown()
	# Audio advances on wall time. A long initial frame or fixed FPS can
	# expire a scene timer before the mixer has retired a single voice.
	var deadline: int = Time.get_ticks_msec() + 220
	while Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	get_tree().quit()

func prepare_shutdown() -> void:
	# No new collisions or cues while the mixer retires the last playback buffers.
	if has_run():
		run_instance.process_mode = Node.PROCESS_MODE_DISABLED
	_audio_call("stop_all_music")
	for player: AudioStreamPlayer in get_tree().root.find_children("*", "AudioStreamPlayer", true, false):
		player.stop()

func _ensure_spacebar_not_ui_select() -> void:
	if not InputMap.has_action("ui_select"):
		return
	var events: Array[InputEvent] = InputMap.action_get_events("ui_select")
	for input_event: InputEvent in events:
		if not (input_event is InputEventKey):
			continue
		var key_event: InputEventKey = input_event as InputEventKey
		if key_event.keycode == KEY_SPACE or key_event.physical_keycode == KEY_SPACE:
			InputMap.action_erase_event("ui_select", input_event)

func _ensure_paddle_keyboard_inputs() -> void:
	_ensure_action_key("ui_left", KEY_A)
	_ensure_action_key("ui_right", KEY_D)
	_ensure_action_key("paddle_slow", KEY_CTRL)

func _ensure_action_key(action: String, keycode: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	if _action_has_key(action, keycode):
		return
	var event := InputEventKey.new()
	event.keycode = keycode
	InputMap.action_add_event(action, event)

func _action_has_key(action: String, keycode: int) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey and (event as InputEventKey).keycode == keycode:
			return true
	return false

func has_run() -> bool:
	return run_instance != null and is_instance_valid(run_instance)

func is_practice_run() -> bool:
	if not has_run():
		return false
	if run_instance == null or not is_instance_valid(run_instance):
		return false
	if run_instance.has_method("is_practice_mode"):
		return bool(run_instance.call("is_practice_mode"))
	return bool(run_instance.get("practice_mode"))

func set_test_lab_unlocked(unlocked: bool) -> void:
	_test_lab_unlocked = unlocked

func is_test_lab_unlocked() -> bool:
	return _test_lab_unlocked

func reset_progress() -> void:
	_ensure_unlock_manager()
	if unlock_manager != null:
		unlock_manager.reset_progress()

func get_unlock_manager() -> UnlockManager:
	_ensure_unlock_manager()
	return unlock_manager

func _ensure_unlock_manager() -> void:
	if unlock_manager != null and is_instance_valid(unlock_manager):
		return
	unlock_manager = UnlockManagerScript.new()
	add_child(unlock_manager)
	unlock_manager.load_progress()

func _dispose_run() -> void:
	if has_run():
		unlock_manager.unbind_run_context()
		run_instance.process_mode = Node.PROCESS_MODE_DISABLED
		run_instance.queue_free()
		run_instance = null

func _prepare_run() -> void:
	_menu_music_restart_after_run = false
	stop_combat_music()
	stop_shop_music()
	stop_rest_music()
	_dispose_run()
	run_instance = RUN_SCENE.instantiate()
	run_instance.set_test_lab_enabled(_test_lab_unlocked, false)

func _enter_run() -> void:
	get_tree().root.add_child(run_instance)
	SceneNavigation.switch_to_scene(run_instance)

func is_expert_unlocked() -> bool:
	return run_archive.expert_unlocked

func has_saved_run() -> bool:
	return not run_archive.checkpoint.is_empty()

func resume_run() -> void:
	if has_run() or not has_saved_run():
		return
	_prepare_run()
	run_instance.pending_checkpoint = run_archive.checkpoint
	run_instance.run.difficulty = run_archive.checkpoint.run.difficulty
	run_instance.set_pending_seed(run_archive.checkpoint.seed)
	_enter_run()
	if not run_instance.pending_checkpoint.is_empty():
		_dispose_run()
		run_archive.notice = "Saved route or deck is incompatible with this build."
		show_menu()

func start_new_run(seed_value: int = 0, difficulty: int = 0) -> void:
	_prepare_run()
	run_instance.run.difficulty = 1 if difficulty == 1 and is_expert_unlocked() else 0
	run_instance.set_pending_seed(seed_value)
	_enter_run()

func start_practice(room_type: String, act_index: int, layout_id: String, floor_index: int = 1) -> void:
	_prepare_run()
	run_instance.start_practice(room_type, act_index, layout_id, floor_index)
	_enter_run()

func end_run_to_menu() -> void:
	if has_run() and run_instance.can_archive() and has_saved_run():
		run_archive.abandon()
	_menu_music_restart_after_run = false
	stop_combat_music()
	stop_shop_music()
	stop_rest_music()
	_dispose_run()
	show_menu()
	start_menu_music()

func continue_run() -> void:
	if not has_run():
		return
	_menu_music_restart_after_run = false
	stop_rest_music()
	if run_instance.has_method("on_menu_closed"):
		run_instance.on_menu_closed()
	SceneNavigation.switch_to_scene(run_instance)

func show_menu() -> void:
	_ensure_menu()
	if _menu_music_restart_after_run:
		start_menu_music()
		_menu_music_restart_after_run = false
	if run_instance and is_instance_valid(run_instance):
		if run_instance.has_method("on_menu_opened"):
			run_instance.on_menu_opened()
		SceneNavigation.show_menu_overlay()
		return
	SceneNavigation.switch_to_scene(menu_instance)

func _ensure_menu() -> void:
	if menu_instance == null or not is_instance_valid(menu_instance):
		menu_instance = MENU_SCENE.instantiate()
		get_tree().root.add_child(menu_instance)

func show_help() -> void:
	_ensure_help()
	if run_instance and is_instance_valid(run_instance):
		SceneNavigation.show_menu_overlay()
	else:
		_ensure_menu()
		SceneNavigation.set_scene_active(menu_instance, true)
	_show_help_overlay()

func show_settings() -> void:
	_ensure_settings()
	if run_instance and is_instance_valid(run_instance):
		SceneNavigation.show_menu_overlay()
	else:
		_ensure_menu()
		SceneNavigation.set_scene_active(menu_instance, true)
	_show_settings_overlay()

func close_settings() -> void:
	if settings_instance and is_instance_valid(settings_instance):
		SceneNavigation.set_scene_active(settings_instance, false)
	if run_instance and is_instance_valid(run_instance):
		SceneNavigation.show_menu_overlay()
		return
	_ensure_menu()
	SceneNavigation.set_scene_active(menu_instance, true)

func close_help() -> void:
	if help_instance and is_instance_valid(help_instance):
		SceneNavigation.set_scene_active(help_instance, false)
	if run_instance and is_instance_valid(run_instance):
		SceneNavigation.show_menu_overlay()
		return
	_ensure_menu()
	SceneNavigation.set_scene_active(menu_instance, true)

func _show_settings_overlay() -> void:
	if settings_instance == null or not is_instance_valid(settings_instance):
		return
	settings_instance.visible = true
	settings_instance.process_mode = Node.PROCESS_MODE_INHERIT
	if get_tree() and get_tree().root:
		var root: Window = get_tree().root
		root.move_child(settings_instance, root.get_child_count() - 1)

func _show_help_overlay() -> void:
	if help_instance == null or not is_instance_valid(help_instance):
		return
	help_instance.visible = true
	help_instance.process_mode = Node.PROCESS_MODE_INHERIT
	if get_tree() and get_tree().root:
		var root: Window = get_tree().root
		root.move_child(help_instance, root.get_child_count() - 1)

func show_test_lab() -> void:
	_prepare_run()
	stop_menu_music()
	run_instance.set_test_lab_enabled(true, true)
	_enter_run()

func _ensure_help() -> void:
	if help_instance == null or not is_instance_valid(help_instance):
		help_instance = HELP_SCENE.instantiate()
		get_tree().root.add_child(help_instance)

func _ensure_settings() -> void:
	if settings_instance == null or not is_instance_valid(settings_instance):
		settings_instance = SETTINGS_SCENE.instantiate()
		get_tree().root.add_child(settings_instance)

func _apply_saved_settings() -> void:
	_settings = GameSettings.new()
	_audio_call("set_audio_levels", [_settings.master, _settings.music, _settings.sfx])
	# Explicit launch flags override saved preferences for this session only.
	_apply_graphics_settings(OS.get_environment("SHATTERSHOT_WINDOW_OVERRIDE") != "1")

func _apply_global_theme() -> void:
	if get_tree() == null or get_tree().root == null:
		return
	var theme_path := String(ProjectSettings.get_setting("gui/theme/custom", ""))
	if theme_path.is_empty():
		return
	var loaded := ResourceLoader.load(theme_path, "", ResourceLoader.CACHE_MODE_IGNORE)
	if loaded is Theme:
		_global_theme = loaded
		get_tree().root.theme = loaded

func get_global_theme() -> Theme:
	return _global_theme

func bind_button_feedback(root: Node) -> void:
	_feedback.bind_button_feedback(root)

func apply_neutral_button_style(button: BaseButton) -> void:
	_feedback.apply_neutral_button_style(button)

func apply_neutral_button_style_no_hover(button: BaseButton) -> void:
	_feedback.apply_neutral_button_style_no_hover(button)

func get_base_resolution() -> Vector2i:
	var width: int = int(ProjectSettings.get_setting(
		"display/window/size/window_width_override",
		FALLBACK_BASE_RESOLUTION.x
	))
	var height: int = int(ProjectSettings.get_setting(
		"display/window/size/window_height_override",
		FALLBACK_BASE_RESOLUTION.y
	))
	if width <= 0 or height <= 0:
		width = int(ProjectSettings.get_setting(
			"display/window/size/viewport_width",
			FALLBACK_BASE_RESOLUTION.x
		))
		height = int(ProjectSettings.get_setting(
			"display/window/size/viewport_height",
			FALLBACK_BASE_RESOLUTION.y
		))
	if width <= 0 or height <= 0:
		return FALLBACK_BASE_RESOLUTION
	return Vector2i(width, height)

func get_layout_resolution() -> Vector2i:
	if _layout_resolution_cache != Vector2i.ZERO:
		return _layout_resolution_cache
	var base: Vector2i = get_base_resolution()
	var scale: float = max(0.1, UI_SCALE)
	_layout_resolution_cache = Vector2i(int(round(base.x / scale)), int(round(base.y / scale)))
	_layout_size_cache = Vector2(_layout_resolution_cache)
	return _layout_resolution_cache

func get_layout_size() -> Vector2:
	if _layout_size_cache != Vector2.ZERO:
		return _layout_size_cache
	_layout_size_cache = Vector2(get_layout_resolution())
	return _layout_size_cache

func refresh_layout_cache() -> void:
	_layout_resolution_cache = Vector2i.ZERO
	_layout_size_cache = Vector2.ZERO
	_layout_resolution_cache = get_layout_resolution()
	_layout_size_cache = Vector2(_layout_resolution_cache)

func _refresh_layout_cache() -> void:
	refresh_layout_cache()

func _connect_window_signals() -> void:
	if get_tree() and get_tree().root:
		var root := get_tree().root
		if not root.size_changed.is_connected(_refresh_layout_cache):
			root.size_changed.connect(_refresh_layout_cache)

func _apply_graphics_settings(apply_window: bool = true) -> void:
	if apply_window:
		DisplayServer.window_set_mode(_settings.window_mode)
	if apply_window and _settings.window_mode == DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_RESIZE_DISABLED, false)
		if _settings.resolution.x > 0 and _settings.resolution.y > 0:
			DisplayServer.window_set_size(_settings.resolution)
	if get_tree() and get_tree().root:
		var root := get_tree().root
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		root.content_scale_size = Vector2(get_layout_resolution())

func notify_run_completed() -> void:
	_menu_music_restart_after_run = true

func _save_settings() -> void:
	_settings.master = get_audio_master()
	_settings.music = get_audio_music()
	_settings.sfx = get_audio_sfx()
	var error: Error = _settings.save()
	if error != OK:
		push_error("Cannot save settings: " + error_string(error))

func set_graphics_settings(window_mode: int, resolution: Vector2i) -> void:
	_settings.window_mode = window_mode
	if resolution.x > 0 and resolution.y > 0:
		_settings.resolution = resolution
	_apply_graphics_settings()
	_save_settings()

func get_graphics_window_mode() -> int:
	return _settings.window_mode

func get_graphics_resolution() -> Vector2i:
	return _settings.resolution

func set_audio_levels(master: float, music: float, sfx: float) -> void:
	_audio_call("set_audio_levels", [master, music, sfx])
	_save_settings()

func get_audio_master() -> float:
	return _audio_get_float("get_audio_master", 1.0)

func get_audio_music() -> float:
	return _audio_get_float("get_audio_music", 1.0)

func get_audio_sfx() -> float:
	return _audio_get_float("get_audio_sfx", 1.0)

func start_combat_music() -> void:
	_audio_call("start_combat_music")

func stop_combat_music() -> void:
	_audio_call("stop_combat_music")

func start_shop_music() -> void:
	_audio_call("start_shop_music")

func stop_shop_music() -> void:
	_audio_call("stop_shop_music")

func start_rest_music() -> void:
	_rest_music_active_until_planning = true
	_audio_call("start_rest_music")

func stop_rest_music() -> void:
	_rest_music_active_until_planning = false
	_audio_call("stop_rest_music")

func is_rest_music_active() -> bool:
	return _rest_music_active_until_planning

func start_menu_music() -> void:
	_audio_call("start_menu_music")

func stop_menu_music() -> void:
	_audio_call("stop_menu_music")

func play_bounce_sfx(player: AudioStreamPlayer) -> void:
	_audio_call("play_bounce_sfx", [player])

func play_boss_drop_sfx(player: AudioStreamPlayer) -> void:
	_audio_call("play_boss_drop_sfx", [player])

func _audio_node() -> Node:
	return get_node_or_null("/root/Audio")

func _audio_call(method: String, args: Array = []) -> void:
	var audio := _audio_node()
	if audio == null or not audio.has_method(method):
		return
	audio.callv(method, args)

func _audio_get_float(method: String, default_value: float) -> float:
	var audio := _audio_node()
	if audio == null or not audio.has_method(method):
		return default_value
	var value: Variant = audio.call(method)
	return float(value)

func set_vfx_enabled(enabled: bool) -> void:
	_settings.vfx_enabled = enabled
	_save_settings()

func set_vfx_intensity(intensity: float) -> void:
	_settings.vfx_intensity = clampf(intensity, 0.0, 1.0)
	_save_settings()

func get_vfx_enabled() -> bool:
	return _settings.vfx_enabled

func get_vfx_intensity() -> float:
	return _settings.vfx_intensity

func get_vfx_count(base_count: int) -> int:
	if not _settings.vfx_enabled:
		return 0
	return int(round(float(base_count) * _settings.vfx_intensity))

func set_gameplay_speed_settings(ball_multiplier: float, paddle_multiplier: float) -> void:
	_settings.ball_speed_multiplier = clampf(ball_multiplier, 0.5, 1.5)
	_settings.paddle_speed_multiplier = clampf(paddle_multiplier, 0.5, 1.5)
	_save_settings()
	if run_instance and is_instance_valid(run_instance):
		if run_instance.has_method("apply_gameplay_settings"):
			run_instance.apply_gameplay_settings()

func get_ball_speed_multiplier() -> float:
	return _settings.ball_speed_multiplier

func get_paddle_speed_multiplier() -> float:
	return _settings.paddle_speed_multiplier
