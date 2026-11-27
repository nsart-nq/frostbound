class_name Compass
extends Control
## Heading strip with cardinal points and discovered places.

var player: Player

func _process(_d: float) -> void:
	queue_redraw()

func _draw() -> void:
	if player == null: return
	var w := size.x
	var yaw := fposmod(-player.yaw, TAU)  # 0 = north (-z)
	draw_rect(Rect2(0, 8, w, 26), Color(0.03, 0.05, 0.07, 0.35))
	var f := UiKit.font_head
	var fov := PI * 0.9
	for i in 72:
		var a := float(i) / 72.0 * TAU
		var d := wrapf(a - yaw, -PI, PI)
		if absf(d) > fov * 0.5: continue
		var x := w * 0.5 + d / (fov * 0.5) * w * 0.5
		var major := i % 18 == 0
		var mid := i % 9 == 0
		var alpha := 1.0 - absf(d) / (fov * 0.5)
		if major:
			var names := ["N", "E", "S", "W"]
			draw_string(f, Vector2(x - 8, 29), names[i / 18], HORIZONTAL_ALIGNMENT_CENTER, 16, 18, Color(UiKit.ACCENT.r, UiKit.ACCENT.g, UiKit.ACCENT.b, alpha))
		else:
			draw_line(Vector2(x, 14 if mid else 18), Vector2(x, 28), Color(1, 1, 1, alpha * (0.6 if mid else 0.3)), 1.0)
	# markers
	var t: Terrain = Game.world.terrain
	var marks := [[t.ship_pos, "ship", true]]
	if Game.flags.get("found_plane", false): marks.append([t.plane_pos, "plane", true])
	if Game.flags.get("found_temple", false): marks.append([t.temple_pos, "temple", true])
	if Game.flags.get("found_cave", false): marks.append([t.cave_pos, "cave", true])
	if Game.flags.get("found_cabin", false): marks.append([t.cabin_pos, "cabin", true])
	for s in Game.world.structures.values():
		if s.built and s.bp in ["bed", "log_cabin", "lean_to"]:
			marks.append([s.global_position, "base", true]); break
	for m in marks:
		var p: Vector3 = m[0]
		var dv := p - player.global_position
		var a2 := fposmod(atan2(dv.x, -dv.z), TAU)
		var d2 := wrapf(a2 - yaw, -PI, PI)
		if absf(d2) > fov * 0.5: continue
		var x2 := w * 0.5 + d2 / (fov * 0.5) * w * 0.5
		draw_colored_polygon(PackedVector2Array([Vector2(x2, 36), Vector2(x2 - 5, 44), Vector2(x2 + 5, 44)]), UiKit.ICE)
		draw_string(UiKit.font_body, Vector2(x2 - 40, 58), "%s %dm" % [L.t("m_" + m[1]), int(Vector2(dv.x, dv.z).length())], HORIZONTAL_ALIGNMENT_CENTER, 80, 12, Color(1, 1, 1, 0.7))
	draw_line(Vector2(w * 0.5, 6), Vector2(w * 0.5, 36), Color(1, 1, 1, 0.8), 2.0)
