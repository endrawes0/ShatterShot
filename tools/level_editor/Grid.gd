extends Control

signal touched(cell: Vector2i, erase: bool, first: bool)

const NONE: Vector2i = Vector2i(-1, -1)
const INK: Color = Color("06131f")
var config: EncounterConfig
var selected: Vector2i = NONE
var hover: Vector2i = NONE
var dragging: bool = false
var pitch: Vector2
var origin: Vector2

func _ready() -> void:
	mouse_exited.connect(func() -> void:
		hover = NONE
		queue_redraw()
	)
	mouse_default_cursor_shape = Control.CURSOR_CROSS

func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouse or pitch.x <= 0:
		return
	var point: Vector2 = ((event.position - origin) / pitch).floor()
	var cell: Vector2i = Vector2i(point.y, point.x)
	if cell.x < 0 or cell.y < 0 or cell.x >= config.rows or cell.y >= config.cols:
		cell = NONE
	var changed: bool = cell != hover
	hover = cell
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		dragging = event.pressed and cell != NONE
		if dragging:
			touched.emit(cell, event.button_index == MOUSE_BUTTON_RIGHT, true)
	elif changed and dragging and cell != NONE and event.button_mask != 0:
		touched.emit(cell, bool(event.button_mask & MOUSE_BUTTON_MASK_RIGHT), false)
	queue_redraw()

func _draw() -> void:
	if config == null:
		return
	var font: Font = ThemeDB.fallback_font
	var width: float = minf(104, minf((size.x - 28) / config.cols, (size.y - 36) * 1.95 / config.rows))
	pitch = Vector2(width, width / 1.95)
	origin = (size - pitch * Vector2(config.cols, config.rows)) / 2 + Vector2(10, 10)
	for row: int in config.rows:
		for col: int in config.cols:
			var cell: Vector2i = Vector2i(row, col)
			var rect: Rect2 = Rect2(origin + Vector2(col, row) * pitch, pitch).grow(-3)
			var pos: Vector2 = rect.position
			if row == 0:
				draw_string(font, pos + Vector2(0, -8), str(col + 1), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 12, Color("87aabf"))
			if col == 0:
				draw_string(font, pos + Vector2(-24, rect.size.y / 2 + 5), str(row + 1), HORIZONTAL_ALIGNMENT_CENTER, 20, 12, Color("87aabf"))
			var block: Dictionary = config.cells.get(cell, {})
			draw_rect(rect, Color("162f41"))
			if not block.is_empty():
				var tint: Color = GameRun.ROW_PALETTE[row % GameRun.ROW_PALETTE.size()]
				if block.get("is_armor_core", false):
					tint = Color("ff657d")
				draw_rect(rect, tint)
				draw_rect(Rect2(pos, Vector2(rect.size.x, 3)), Color(1, 1, 1, 0.32))
				var flags: String = {"Fuse":"F", "Relay":"R", "1":"L1", "2":"L2", "3":"L3"}.get(block.get("badge", ""), "")
				if block.get("is_cursed", false): flags += "C"
				if block.get("regen_on_drop", false): flags += "+"
				if block.get("is_armor_core", false): flags += "K"
				var mid: float = rect.size.y / 2
				var small: bool = rect.size.y < 32
				var caption: String = str(block.hp)
				if small: caption += flags
				draw_string(font, pos + Vector2(0, mid + (5 if flags == "" or small else 1)), caption, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 12 if small else 17, INK)
				if not small and flags != "":
					draw_string(font, pos + Vector2(0, mid + 13), flags, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 11, INK)
				for side: String in block.get("shielded_sides", []):
					var end: Vector2 = rect.end
					match side:
						"left": draw_line(pos, Vector2(pos.x, end.y), Color.WHITE, 4)
						"top": draw_line(pos, Vector2(end.x, pos.y), Color.WHITE, 4)
						"right": draw_line(Vector2(end.x, pos.y), end, Color.WHITE, 4)
						"bottom": draw_line(Vector2(pos.x, end.y), end, Color.WHITE, 4)
			if cell == selected or cell == hover:
				draw_rect(rect.grow(2), Color.WHITE if cell == selected else Color("81ffe4"), false, 2)
