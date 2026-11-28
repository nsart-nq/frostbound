class_name InkLine
extends Control
## Hand-drawn wavy ink underline.
func _draw() -> void:
	var pts := PackedVector2Array()
	var n := 60
	for i in n + 1:
		var x := size.x * 0.85 * float(i) / n
		pts.append(Vector2(x, size.y * 0.5 + sin(i * 0.9) * 2.0 + sin(i * 0.31) * 1.5))
	draw_polyline(pts, Color(0.2, 0.15, 0.1, 0.7), 2.0, true)
