class_name StitchFrame
extends Control
## Dashed stitching around the leather book cover.
func _draw() -> void:
	var r := Rect2(Vector2(10, 10), size - Vector2(20, 20))
	var col := Color(0.85, 0.7, 0.5, 0.55)
	var dash := 14.0
	for side in 4:
		var a: Vector2; var b: Vector2
		match side:
			0: a = r.position; b = Vector2(r.end.x, r.position.y)
			1: a = Vector2(r.end.x, r.position.y); b = r.end
			2: a = r.end; b = Vector2(r.position.x, r.end.y)
			3: a = Vector2(r.position.x, r.end.y); b = r.position
		var L := a.distance_to(b)
		var t := 0.0
		while t < L:
			draw_line(a.lerp(b, t / L), a.lerp(b, minf(t + dash * 0.6, L) / L), col, 2.0)
			t += dash
