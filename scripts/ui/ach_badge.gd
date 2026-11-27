class_name AchBadge
extends Control
## Small drawn medal for achievements (no emoji font required).

var id := ""
var unlocked := true

func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.46
	var col := UiKit.ACCENT if unlocked else Color(0.35, 0.38, 0.4)
	var pts := PackedVector2Array()
	for i in 6:
		var a := TAU * i / 6.0 - PI * 0.5
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(pts, Color(col.r * 0.25, col.g * 0.25, col.b * 0.25, 0.9))
	pts.append(pts[0])
	draw_polyline(pts, col, 2.0)
	var ic := Color(col.r, col.g, col.b, 1.0)
	var s := r * 0.5
	match id:
		"summit":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 1.2, s * 0.7), c + Vector2(0, -s), c + Vector2(s * 1.2, s * 0.7)]), ic)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.35, -s * 0.45), c + Vector2(0, -s), c + Vector2(s * 0.35, -s * 0.45)]), Color.WHITE)
		"first_fire":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.7, s * 0.3), c + Vector2(0, s * 0.8), c + Vector2(-s * 0.7, s * 0.3)]), ic)
		"first_shelter", "bunker":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s, 0), c + Vector2(0, -s), c + Vector2(s, 0)]), ic)
			draw_rect(Rect2(c + Vector2(-s * 0.7, 0), Vector2(s * 1.4, s * 0.8)), ic)
		"plane", "escape":
			draw_line(c + Vector2(-s, 0), c + Vector2(s, 0), ic, 4.0)
			draw_line(c + Vector2(0, -s * 0.8), c + Vector2(0, s * 0.8), ic, 3.0)
		_:
			draw_circle(c, s * 0.6, ic)
