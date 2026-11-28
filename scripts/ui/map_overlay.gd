class_name MapOverlay
extends Control
## Markers on the expedition map: player arrow, discovered places, base.

var player: Player

func _process(_d: float) -> void: queue_redraw()

func _to_map(p: Vector3) -> Vector2:
	return Vector2((p.x + Terrain.HALF) / Terrain.SIZE, (p.z + Terrain.HALF) / Terrain.SIZE) * size

func _draw() -> void:
	var t: Terrain = Game.world.terrain
	var ink := Color(0.25, 0.1, 0.06)
	var marks := [[t.ship_pos, "ship"]]
	if Game.flags.get("found_plane", false): marks.append([t.plane_pos, "plane"])
	if Game.flags.get("found_temple", false): marks.append([t.temple_pos, "temple"])
	if Game.flags.get("found_cave", false): marks.append([t.cave_pos, "cave"])
	if Game.flags.get("found_cabin", false): marks.append([t.cabin_pos, "cabin"])
	if Game.flags.get("found_camp", false): marks.append([t.camp_pos, "camp"])
	if Game.achievements_unlocked.has("summit") or Game.world.is_explored(t.peak_world): marks.append([t.peak_world, "peak"])
	for s in Game.world.structures.values():
		if s.built and s.bp in ["bed", "log_cabin", "lean_to", "leaf_bed"]:
			marks.append([s.global_position, "base"])
			break
	for m in marks:
		var q := _to_map(m[0])
		var col := ink if m[1] != "camp" else Color(0.6, 0.08, 0.05)
		# hand-drawn cross + circle
		draw_arc(q, 9, 0, TAU, 18, col, 2.0)
		draw_line(q + Vector2(-5, -5), q + Vector2(5, 5), col, 2.0)
		draw_line(q + Vector2(-5, 5), q + Vector2(5, -5), col, 2.0)
		draw_string(UiKit.font_hand, q + Vector2(12, 6), L.t("m_" + m[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, col)
	# compass rose
	var cr := Vector2(size.x - 60, 70)
	draw_line(cr + Vector2(0, 34), cr + Vector2(0, -34), ink, 2.0)
	draw_line(cr + Vector2(-26, 0), cr + Vector2(26, 0), ink, 1.5)
	draw_colored_polygon(PackedVector2Array([cr + Vector2(0, -40), cr + Vector2(-7, -18), cr + Vector2(7, -18)]), ink)
	draw_string(UiKit.font_head, cr + Vector2(-6, -46), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ink)
	# player arrow (red pencil)
	if player:
		var pp := _to_map(player.global_position) if not Game.world.underground else _to_map(t.cave_pos)
		var fwd := Vector2(-sin(player.yaw), -cos(player.yaw))
		var side := Vector2(-fwd.y, fwd.x)
		var red := Color(0.8, 0.12, 0.08)
		draw_colored_polygon(PackedVector2Array([pp + fwd * 14, pp - fwd * 8 + side * 8, pp - fwd * 4, pp - fwd * 8 - side * 8]), red)
		draw_arc(pp, 18, 0, TAU, 24, Color(red.r, red.g, red.b, 0.35), 2.0)
	# scale bar: 500 m
	var px500 := 500.0 / Terrain.SIZE * size.x
	var sb := Vector2(24, size.y - 28)
	draw_line(sb, sb + Vector2(px500, 0), ink, 3.0)
	draw_line(sb + Vector2(0, -6), sb + Vector2(0, 6), ink, 2.0)
	draw_line(sb + Vector2(px500, -6), sb + Vector2(px500, 6), ink, 2.0)
	draw_string(UiKit.font_hand, sb + Vector2(px500 * 0.5 - 22, -10), "500 m", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, ink)
