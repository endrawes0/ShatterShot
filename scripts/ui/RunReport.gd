extends VBoxContainer
class_name RunReport

const GOLD: Color = Color("ffbd63")
const MINT: Color = Color("6ce5d0")
const CORAL: Color = Color("ff8879")
const INK: Color = Color("0d2733")
const PALE: Color = Color("c4dfe7")

static func present(game: GameRun, record: Dictionary) -> void:
	var panel: Panel = game.gameover_panel
	var accent: Color = MINT if record.won else CORAL
	panel.offset_left = -245
	panel.offset_right = 245
	panel.offset_top = -184
	panel.offset_bottom = 184
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color("061922fa")
	style.set_corner_radius_all(10)
	style.border_width_top = 4
	style.border_color = accent
	panel.add_theme_stylebox_override("panel", style)
	game.gameover_label.text = "VICTORY" if record.won else "DEFEAT"
	game.gameover_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game.gameover_label.add_theme_font_size_override("font_size", 28)
	game.gameover_label.add_theme_color_override("font_color", accent)
	game.gameover_label.position = Vector2(20, 15)
	game.gameover_label.size = Vector2(450, 40)
	var report: RunReport = panel.get_node_or_null("Report") as RunReport
	if not report:
		report = RunReport.new()
		report.name = "Report"
		panel.add_child(report)
	report.position = Vector2(20, 62)
	report.size = Vector2(450, 228)
	report.display(record)
	game.restart_button.text = "Retry Practice" if game.practice_mode else "Replay Seed"
	game.restart_button.position = Vector2(20, 304)
	game.menu_button.position = Vector2(250, 304)
	for button: Button in [game.restart_button, game.menu_button]:
		button.size = Vector2(220, 44)
	game.restart_button.grab_focus()

func display(record: Dictionary) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	add_theme_constant_override("separation", 10)
	var route: String = "Act %d   /   Floor %d   /   %d cards" % [record.act, record.floor, record.deck_size]
	if record.difficulty != 0:
		route += "   /   Difficulty %d" % record.difficulty
	add_child(_label(route, 16, PALE))
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	add_child(grid)
	_metric(grid, "Damage dealt", record.damage_dealt, MINT)
	_metric(grid, "Damage taken", record.damage_taken, CORAL)
	_metric(grid, "Catches", record.catches, MINT)
	_metric(grid, "Cards played", record.cards_played, PALE)
	_metric(grid, "Gold earned", record.gold_earned, GOLD)
	_metric(grid, "Gold left", record.gold, GOLD)
	add_child(_label("Seed   %d" % record.seed, 15, PALE))

func _metric(grid: GridContainer, caption: String, value: int, tint: Color) -> void:
	var tile: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = INK
	style.set_corner_radius_all(5)
	style.set_content_margin_all(6)
	tile.add_theme_stylebox_override("panel", style)
	tile.size_flags_horizontal = SIZE_EXPAND_FILL
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.add_child(_label(str(value), 22, tint))
	column.add_child(_label(caption, 14, PALE))
	tile.add_child(column)
	grid.add_child(tile)

func _label(content: String, font_size: int, tint: Color) -> Label:
	var label: Label = Label.new()
	label.text = content
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	return label
