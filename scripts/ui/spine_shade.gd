class_name SpineShade
extends Control
## Shadowed gutter between the two pages of the book.
func _draw() -> void:
	var w := size.x
	for i in int(w):
		var t := float(i) / w
		var dark := pow(1.0 - absf(t - 0.5) * 2.0, 1.5)
		draw_line(Vector2(i, 0), Vector2(i, size.y), Color(0.12, 0.08, 0.05, 0.25 + dark * 0.55), 1.0)
