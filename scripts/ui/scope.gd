class_name ScopeOverlay
extends Control

func _process(_d: float) -> void:
	if visible: queue_redraw()

func _draw() -> void:
	var s := size
	var c := s * 0.5
	var r := minf(s.x, s.y) * 0.42
	var pts := PackedVector2Array()
	# black surround
	draw_rect(Rect2(0, 0, c.x - r, s.y), Color.BLACK)
	draw_rect(Rect2(c.x + r, 0, s.x - c.x - r, s.y), Color.BLACK)
	for i in 64:
		var a := TAU * i / 64.0
		var a2 := TAU * (i + 1) / 64.0
		var p1 := c + Vector2(cos(a), sin(a)) * r
		var p2 := c + Vector2(cos(a2), sin(a2)) * r
		var o1 := c + Vector2(cos(a), sin(a)) * r * 2.5
		var o2 := c + Vector2(cos(a2), sin(a2)) * r * 2.5
		draw_colored_polygon(PackedVector2Array([p1, o1, o2, p2]), Color.BLACK)
	var _u = pts
	draw_line(Vector2(c.x - r, c.y), Vector2(c.x + r, c.y), Color(0, 0, 0, 0.85), 1.5)
	draw_line(Vector2(c.x, c.y - r), Vector2(c.x, c.y + r), Color(0, 0, 0, 0.85), 1.5)
	for i in range(1, 5):
		draw_line(Vector2(c.x - 6, c.y + i * 18), Vector2(c.x + 6, c.y + i * 18), Color(0, 0, 0, 0.85), 1.5)
	draw_arc(c, r, 0, TAU, 96, Color(0.1, 0.1, 0.1), 6.0)
