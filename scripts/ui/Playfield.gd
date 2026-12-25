extends Polygon2D

const RAILS: Array[Color] = [Color("ffa465"), Color("4dd6de"), Color("c699ff")]
const TINTS: Array[Color] = [Color("1c1319cd"), Color("021a2cf0"), Color("100c26f5")]
var act: int = 1

func set_act(index: int) -> void:
	act = clampi(index, 1, TINTS.size())
	color = TINTS[act - 1]
	queue_redraw()

func _draw() -> void:
	if polygon.is_empty():
		return
	var bounds: Rect2 = Rect2(polygon[0], polygon[2] - polygon[0])
	var bottom: float = bounds.end.y - 212.0
	var rail: Color = RAILS[act - 1]
	# Cache static scenery in the canvas item until the act or bounds change.
	draw_set_transform(bounds.position)
	var field: Vector2 = Vector2(bounds.size.x, bottom - bounds.position.y)
	match act:
		1: _foundry(field, rail)
		2: _abyss(field, rail)
		3: _orrery(field, rail)
	draw_set_transform(Vector2.ZERO)
	var span: int = floori(bounds.end.x / 48.0) * 48
	for x in range(-span, span + 1, 48):
		for y in range(int(bounds.position.y + 64), int(bottom), 48):
			draw_circle(Vector2(x, y), 1.1, Color(rail, 0.18))
	for side in [-1, 1]:
		var edge: float = bounds.size.x * 0.5 * side
		draw_line(Vector2(edge, bounds.position.y), Vector2(edge, bottom), Color(rail, 0.4), 2.0)
		for y in range(int(bounds.position.y + 80), int(bottom), 40):
			draw_line(Vector2(edge, y), Vector2(edge - 6 * side, y), Color(rail, 0.45))
	draw_line(Vector2(bounds.position.x, bottom), Vector2(bounds.end.x, bottom), Color(rail, 0.3))

func _foundry(field: Vector2, rail: Color) -> void:
	var steel: Color = Color("0e121bee")
	var axis: Vector2 = Vector2(field.x * 0.5, field.y * 0.65)
	for radius: int in [114, 125, 152]:
		draw_arc(axis, radius, 0, TAU, 96, Color(rail, 0.1), 3.0, true)
	for i: int in 24:
		var ray: Vector2 = Vector2.RIGHT.rotated(TAU * i / 24)
		draw_line(axis + ray * 130, axis + ray * 146, Color(rail, 0.1), 8)
	for side: int in [-1, 1]:
		for i: int in 5:
			var x: float = axis.x + side * (190 + i * 76)
			var y: float = field.y * (0.69 - 0.09 * ((i * 3) % 5))
			var stack: Rect2 = Rect2(x - 20, y, 40, field.y - y)
			draw_rect(stack, steel)
			draw_rect(Rect2(x - 25, y, 50, 9), Color("35222a"))
			draw_line(Vector2(x - 18, y + 12), Vector2(x + 18, y + 12), Color(rail, 0.25), 3)
			for vent: int in 4:
				draw_rect(Rect2(x - 9, y + 30 + vent * 9, 18, 3), Color(rail, 0.16))
			var pipe_y: float = field.y - 40 - 28 * i
			draw_line(Vector2(x, pipe_y), Vector2(x + side * 80, pipe_y), steel, 13)

func _abyss(field: Vector2, rail: Color) -> void:
	for i: int in 7:
		var x: float = field.x * i / 6.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(x, 0), Vector2(x + 44, 0),
			Vector2(x - 70, field.y), Vector2(x - 220, field.y)
		]), Color(rail, 0.035))
	for i: int in 34:
		var point: Vector2 = Vector2(fmod(i * 239, field.x), fmod(i * 107, field.y))
		draw_circle(point, 3 + i % 8, Color(rail, 0.11), false, 1.2, true)
	for layer: int in 3:
		var ridge: PackedVector2Array = [Vector2(0, field.y)]
		for i: int in 65:
			var x: float = field.x * i / 64
			var y: float = field.y - 105 + layer * 32 + 26 * sin(i * 0.29 + layer) + 8 * sin(i * 1.7)
			ridge.append(Vector2(x, y))
		ridge.append(Vector2(field.x, field.y))
		draw_colored_polygon(ridge, Color("03112090"))
		draw_polyline(ridge, Color(rail, 0.1), 2.0, true)

func _orrery(field: Vector2, rail: Color) -> void:
	var center: Vector2 = Vector2(field.x * 0.5, field.y * 0.52)
	for i: int in 128:
		var star: Vector2 = Vector2(fmod(i * 237.7, field.x), fmod(i * i * 31.1, field.y))
		draw_circle(star, 0.65 + (i % 3) * 0.38, Color(rail, 0.29))
	for i: int in 4:
		var radius: float = 94 + 58 * i
		draw_arc(center, radius, 0, TAU, 128, Color(rail, 0.13), 1.5, true)
		var planet: Vector2 = center + Vector2.RIGHT.rotated(i * 2.3 + 0.6) * radius
		draw_circle(planet, 9 + i * 2, Color("211635"))
		draw_circle(planet, 9 + i * 2, Color(rail, 0.28), false, 2, true)
	for i: int in 8:
		var ray: Vector2 = Vector2.RIGHT.rotated(i * PI / 4)
		var wing: Vector2 = ray.orthogonal() * 17
		draw_colored_polygon(PackedVector2Array([
			center + ray * 15, center + ray * 48 + wing,
			center + ray * (88 if i % 2 else 126), center + ray * 48 - wing
		]), Color(rail, 0.11))
