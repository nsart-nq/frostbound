class_name Crosshair
extends Control

func _process(_d: float) -> void: queue_redraw()

func _draw() -> void:
	var p: Player = Game.player
	var col := Color(1, 1, 1, 0.75)
	if p and p.prompt != "": col = UiKit.ACCENT
	draw_circle(Vector2.ZERO, 2.5, Color(0, 0, 0, 0.4))
	draw_circle(Vector2.ZERO, 1.8, col)
	if p and p.builder.active:
		draw_arc(Vector2.ZERO, 10, 0, TAU, 24, Color(1, 1, 1, 0.4), 1.0)
