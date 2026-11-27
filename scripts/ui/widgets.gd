class_name StatPanel
extends Control
## Survival bars: health, food, water, warmth, wetness, stamina.

var player: Player
const ROWS := [
	["health", Color(0.86, 0.25, 0.22)],
	["food", Color(0.9, 0.62, 0.25)],
	["water", Color(0.35, 0.65, 0.95)],
	["warmth", Color(0.98, 0.78, 0.35)],
	["wet", Color(0.45, 0.75, 0.9)],
	["stamina", Color(0.55, 0.85, 0.45)],
]

func _process(_d: float) -> void:
	queue_redraw()

func _draw() -> void:
	if player == null: return
	var y := 0.0
	var font := UiKit.font_head
	draw_rect(Rect2(-12, -12, 300, 188), Color(0.03, 0.05, 0.07, 0.45))
	for r in ROWS:
		var key: String = r[0]
		var col: Color = r[1]
		var v: float = player.get(key)
		var show := v
		if key == "warmth" and v < 30.0: col = Color(0.55, 0.8, 1.0)
		var low := (key != "wet" and v < 25.0) or (key == "wet" and v > 70.0)
		_icon(key, Vector2(10, y + 10), col if not low or int(Time.get_ticks_msec() / 300) % 2 == 0 else Color.WHITE)
		draw_string(font, Vector2(28, y + 16), L.t("s_" + key).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, 90, 13, Color(0.8, 0.85, 0.9, 0.8))
		var bx := 118.0; var bw := 150.0
		draw_rect(Rect2(bx, y + 6, bw, 8), Color(1, 1, 1, 0.1))
		draw_rect(Rect2(bx, y + 6, bw * clampf(show / 100.0, 0.0, 1.0), 8), col)
		for i in range(1, 4):
			draw_line(Vector2(bx + bw * i / 4.0, y + 6), Vector2(bx + bw * i / 4.0, y + 14), Color(0, 0, 0, 0.4), 1.0)
		y += 28.0

func _icon(k: String, c: Vector2, col: Color) -> void:
	match k:
		"health":
			draw_rect(Rect2(c - Vector2(2.5, 7), Vector2(5, 14)), col)
			draw_rect(Rect2(c - Vector2(7, 2.5), Vector2(14, 5)), col)
		"food":
			draw_circle(c + Vector2(1, -1), 5.5, col)
			draw_line(c + Vector2(-2, 2), c + Vector2(-7, 7), col, 3.0)
		"water":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8), c + Vector2(5, 1), c + Vector2(0, 6), c + Vector2(-5, 1)]), col)
			draw_circle(c + Vector2(0, 1.5), 4.8, col)
		"warmth":
			draw_rect(Rect2(c + Vector2(-2, -8), Vector2(4, 10)), col)
			draw_circle(c + Vector2(0, 4), 4.0, col)
		"wet":
			for o in [Vector2(-4, -2), Vector2(4, 2)]:
				draw_circle(c + o + Vector2(0, 1.5), 3.0, col)
				draw_colored_polygon(PackedVector2Array([c + o + Vector2(0, -4), c + o + Vector2(2.8, 1), c + o + Vector2(-2.8, 1)]), col)
		"stamina":
			draw_colored_polygon(PackedVector2Array([c + Vector2(2, -8), c + Vector2(-5, 1), c + Vector2(0, 1), c + Vector2(-2, 8), c + Vector2(5, -1), c + Vector2(0, -1)]), col)
