extends RefCounted
class_name BallModController

var game: GameRun

func _init(owner_game: GameRun) -> void:
	game = owner_game

func consume(mod_id: String) -> void:
	if game.active_ball_mod != mod_id:
		return
	game.readout.record("%s   −1 charge" % game.ball_mod_data[mod_id].name)
	if game.ball_mod_counts.has(mod_id):
		game.ball_mod_counts[mod_id] = max(0, int(game.ball_mod_counts[mod_id]) - 1)
	if persist_enabled() and int(game.ball_mod_counts.get(mod_id, 0)) > 0:
		game.active_ball_mod = mod_id
	else:
		game.active_ball_mod = ""
	apply_selection()
	refresh()

func refresh() -> void:
	for child: Node in game.mods_buttons.get_children():
		game.mods_buttons.remove_child(child)
		child.queue_free()
	var has_buffs: bool = false
	for mod_id: String in game.ball_mod_order:
		if int(game.ball_mod_counts.get(mod_id, 0)) > 0:
			has_buffs = true
			break
	game.mods_panel.visible = has_buffs
	if not has_buffs:
		return
	for mod_id: String in game.ball_mod_order:
		var count: int = int(game.ball_mod_counts.get(mod_id, 0))
		if count <= 0:
			continue
		var mod: Dictionary = game.ball_mod_data[mod_id]
		var active_mod_id: String = mod_id
		var button: Button = Button.new()
		button.text = "%s ×%d" % [mod["name"], count]
		button.set_meta("mod_id", mod_id)
		button.toggle_mode = true
		button.set_pressed_no_signal(game.active_ball_mod == mod_id)
		button.tooltip_text = mod["desc"]
		if game.ball_mod_colors.has(mod_id):
			button.self_modulate = game.ball_mod_colors[mod_id]
		button.pressed.connect(func() -> void:
			select(active_mod_id)
		)
		App.apply_neutral_button_style(button)
		var active_style: StyleBoxFlat = StyleBoxFlat.new()
		active_style.bg_color = Color("1b4852")
		active_style.set_border_width_all(2)
		active_style.border_color = Color.WHITE
		active_style.set_corner_radius_all(4)
		button.add_theme_stylebox_override("pressed", active_style)
		button.add_theme_stylebox_override("hover_pressed", active_style)
		App.bind_button_feedback(button)
		game.mods_buttons.add_child(button)
	var clear_button: Button = Button.new()
	clear_button.text = "Clear"
	clear_button.pressed.connect(func() -> void:
		game.active_ball_mod = ""
		apply_selection()
		refresh()
	)
	App.apply_neutral_button_style(clear_button)
	App.bind_button_feedback(clear_button)
	game.mods_buttons.add_child(clear_button)

func select(mod_id: String) -> void:
	if int(game.ball_mod_counts.get(mod_id, 0)) <= 0:
		return
	game.active_ball_mod = mod_id
	apply_selection()

func apply_selection() -> void:
	for item: Button in game.mods_buttons.get_children():
		if item.has_meta("mod_id"):
			item.set_pressed_no_signal(item.get_meta("mod_id") == game.active_ball_mod)
	game.readout.refresh()
	for ball: Ball in game.combat.active_balls:
		ball.set_ball_mod(game.active_ball_mod)

func persist_enabled() -> bool:
	if game.mods_persist_checkbox:
		return game.mods_persist_checkbox.button_pressed
	return game.persist_ball_mods
