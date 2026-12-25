extends Polygon2D

func _draw() -> void:
	if polygon.is_empty():
		return
	var bounds: Rect2 = Rect2(polygon[0], polygon[2] - polygon[0])
	var bottom: float = bounds.end.y - 212.0
	var rail: Color = Color("4dd6de")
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
