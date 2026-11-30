class_name Landmarks
extends Node3D
## Hand-placed points of interest: shipwreck, plane crash, temple, cave,
## bunker with hangar, creature camp, trapper cabin.

const UNDER := Vector3(0.0, -900.0, 0.0)  # origin of underground areas

var terrain: Terrain
var containers := {}       # id -> Interactable
var opened := {}           # container id -> true
var panels_taken := {}
var bunker_door: Node3D
var hangar_door: Node3D
var outside_hangar_door: Node3D
var bunker_plane: Node3D
var cave_entry_point := Vector3.ZERO
var cave_exit_point := Vector3.ZERO
var bunker_spawn := Vector3.ZERO
var camp_fire_pos := Vector3.ZERO
var camp_spawns: Array = []
var map_node: Node3D

const STONE := Color(0.46, 0.45, 0.42)
const MOSS := Color(0.28, 0.34, 0.2)
const STEEL := Color(0.38, 0.4, 0.42)
const CONCRETE := Color(0.5, 0.5, 0.48)

func build(t: Terrain) -> void:
	terrain = t
	_ship()
	_plane_crash()
	_temple()
	_cave_entrance()
	_cave_interior()
	_bunker()
	_outside_hangar()
	_camp()
	_cabin()

func _ground(x: float, z: float) -> float:
	return terrain.get_height(x, z)

func _container(id: String, pos: Vector3, yaw: float, loot: Dictionary, mesh: Mesh = null, size := Vector3(0.95, 0.65, 0.65)) -> Interactable:
	var c := Interactable.make("container", size, {"id": id, "loot": loot}, true)
	c.position = pos; c.rotation.y = yaw
	var mi := MeshInstance3D.new()
	mi.mesh = mesh if mesh else Mk.crate_mesh()
	c.add_child(mi)
	add_child(c)
	containers[id] = c
	return c

func _light(pos: Vector3, col: Color, energy: float, rng: float, parent: Node = null, shadow := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = col; l.light_energy = energy; l.omni_range = rng
	l.shadow_enabled = shadow
	(parent if parent else self).add_child(l)
	l.global_position = pos if parent == null else pos
	if parent: l.position = pos
	return l

# ------------------------------------------------------------------ ship
func _ship() -> void:
	var sp := terrain.ship_pos
	var yaw := deg_to_rad(-20.0)
	var k := Kit.new()
	var red := Color(0.45, 0.12, 0.1)
	var white := Color(0.82, 0.83, 0.8)
	var rust := Color(0.42, 0.25, 0.15)
	var L_ := 26.0
	# hull: lofted cross sections, bow towards -z (the beach)
	var hull := k.mb("hull", Mk.tex_mat("metal_plate", 0.35, 0.55, 0.25, true, 1.9))
	var secs := 14
	var ring := 9
	var rows := []
	for i in secs + 1:
		var f := float(i) / secs
		var z := lerpf(L_ * 0.5, -L_ * 0.5, f)
		var bw := 3.2 * sqrt(maxf(1.0 - pow(maxf(f - 0.45, 0.0) / 0.55, 2.0), 0.02))
		if f < 0.06: bw *= 0.92 + f
		var sheer := 3.4 + pow(f, 3.0) * 1.6
		var keel := -0.6 + pow(f, 4.0) * 1.2
		var row := []
		for j in ring + 1:
			var u := float(j) / ring  # 0 = port deck edge .. 1 = starboard deck edge
			var a := lerpf(-PI * 0.5, PI * 0.5, u)
			var x := sin(a) * bw
			var y := lerpf(keel, sheer, 1.0 - pow(cos(a), 0.6))
			row.append(Vector3(x, y, z))
		rows.append(row)
	for i in secs:
		for j in ring:
			var a0: Vector3 = rows[i][j]; var a1: Vector3 = rows[i][j + 1]
			var b0: Vector3 = rows[i + 1][j]; var b1: Vector3 = rows[i + 1][j + 1]
			var hgt := (a0.y + a1.y) * 0.5
			var col := red if hgt < 1.4 else (white if hgt > 2.0 else Color(0.1, 0.1, 0.1))
			col = col.lerp(rust, clampf(randf() * 0.5 - 0.1, 0.0, 1.0) * (1.0 if hgt < 2.6 else 0.3))
			hull.fquad(a0, b0, b1, a1, col)
	# transom
	for j in ring:
		hull.ftri(Vector3(0, 2.0, L_ * 0.5), rows[0][j + 1], rows[0][j], white.darkened(0.1))
	for i in secs:
		var f2 := float(i) / secs
		var z2 := lerpf(L_ * 0.5, -L_ * 0.5, f2 + 0.5 / secs)
		var w2: float = (rows[i][ring] as Vector3).x
		k.collider(Vector3(-w2, 2.9, z2), Vector3(0.25, 1.8, L_ / secs))
		k.collider(Vector3(w2, 2.9, z2), Vector3(0.25, 1.8, L_ / secs))
	k.collider(Vector3(0, 0.6, 0), Vector3(5.0, 2.5, L_ * 0.9))
	k.mb("deck", Mk.tex_mat("planks", 0.5, 0.85, 0.0, true, 1.2))
	k.box(Vector3(0, 3.2, 0), Vector3(6.0, 0.15, L_ - 1.0), Color(1, 1, 1), "deck")
	# breach in the hull
	k.box(Vector3(3.12, 1.4, 3.0), Vector3(0.1, 1.4, 3.0), Color(0.03, 0.02, 0.02), "default", Basis(Vector3.FORWARD, -0.25), false)
	# cabin / bridge
	k.mb("cabin", Mk.tex_mat("metal_plate", 0.5, 0.6, 0.2, true, 2.0))
	k.box(Vector3(0, 4.7, 4.5), Vector3(4.6, 2.8, 6.0), white, "cabin")
	k.box(Vector3(0, 6.35, 4.5), Vector3(5.0, 0.2, 6.6), white.darkened(0.1), "cabin")
	for wz in [2.2, 4.5, 6.8]:
		k.box(Vector3(2.31, 5.1, wz), Vector3(0.05, 0.9, 1.4), Color(0.08, 0.12, 0.15), "glass", Basis(), false)
		k.box(Vector3(-2.31, 5.1, wz), Vector3(0.05, 0.9, 1.4), Color(0.08, 0.12, 0.15), "glass", Basis(), false)
	k.box(Vector3(0, 5.1, 1.49), Vector3(3.6, 1.0, 0.05), Color(0.08, 0.12, 0.15), "glass", Basis(), false)
	# mast & crane
	k.mb("metal", Mk.tex_mat("rust", 1.0, 0.6, 0.4, true, 1.3)).cyl(Vector3(0, 6.4, 5.5), Vector3(0, 12.0, 5.5), 0.12, 0.08, 8, STEEL)
	k.mb("metal").cyl(Vector3(0, 10.5, 5.5), Vector3(0, 10.5, 2.0), 0.06, 0.06, 6, STEEL)
	k.mb("metal").cyl(Vector3(0, 3.3, -6.0), Vector3(1.5, 8.0, -9.0), 0.15, 0.1, 8, Color(0.75, 0.55, 0.1))
	# railings
	for side in [-1.0, 1.0]:
		k.mb("metal").cyl(Vector3(side * 2.95, 4.2, -11.0), Vector3(side * 2.95, 4.2, 12.0), 0.04, 0.04, 5, STEEL, STEEL, false)
		for i in 12:
			k.mb("metal").cyl(Vector3(side * 2.95, 3.25, -11.0 + i * 2.0), Vector3(side * 2.95, 4.2, -11.0 + i * 2.0), 0.03, 0.03, 4, STEEL, STEEL, false)
	k.mats["glass"] = Mk.vc_mat(0.05, 0.3)
	# ramp from beach onto the deck (broken plank)
	k.box(Vector3(-1.2, 1.9, -15.2), Vector3(1.2, 0.12, 7.5), Color(0.4, 0.3, 0.2), "deck", Basis(Vector3.RIGHT, -0.36))
	# --- details: bulwark stripe, wheelhouse frames, life rings, crane, cargo, antennas
	var det := k.mb("detail", Mk.tex_mat("rust", 1.0, 0.6, 0.35, true, 1.3))
	for side in [-1.0, 1.0]:
		k.box(Vector3(side * 3.15, 3.55, 0.0), Vector3(0.08, 0.25, L_ * 0.92), Color(0.12, 0.12, 0.13), "detail", Basis(), false)
		# portholes
		for pz in [-6.0, -3.5, -1.0, 7.5, 9.5]:
			var ph := k.mb("glass")
			ph.cyl(Vector3(side * 3.05, 2.2, pz), Vector3(side * 3.25, 2.2, pz), 0.22, 0.22, 10, Color(0.05, 0.07, 0.09), Color(0.05, 0.07, 0.09), true)
			det.cyl(Vector3(side * 3.04, 2.2, pz), Vector3(side * 3.18, 2.2, pz), 0.28, 0.28, 10, Color(0.6, 0.6, 0.6), Color(0.6, 0.6, 0.6), false)
	# window frames on the wheelhouse
	for wz in [2.2, 4.5, 6.8]:
		for side2 in [-1.0, 1.0]:
			k.box(Vector3(side2 * 2.33, 5.58, wz), Vector3(0.06, 0.08, 1.5), Color(0.9, 0.9, 0.9), "cabin", Basis(), false)
			k.box(Vector3(side2 * 2.33, 4.62, wz), Vector3(0.06, 0.08, 1.5), Color(0.9, 0.9, 0.9), "cabin", Basis(), false)
	# life rings (orange torus) on the cabin walls
	var lr := k.mb("ring", Mk.vc_mat(0.6))
	for side3 in [-1.0, 1.0]:
		var c0 := Vector3(side3 * 2.36, 4.6, 7.4)
		for i in 16:
			var a0 := TAU * i / 16.0; var a1 := TAU * (i + 1) / 16.0
			var p0 := c0 + Vector3(0, cos(a0), sin(a0)) * 0.38
			var p1 := c0 + Vector3(0, cos(a1), sin(a1)) * 0.38
			lr.cyl(p0, p1, 0.08, 0.08, 6, Color(0.95, 0.35, 0.08) if (i / 2) % 2 == 0 else Color(0.95, 0.95, 0.92), Color(0.95, 0.35, 0.08) if (i / 2) % 2 == 0 else Color(0.95, 0.95, 0.92), false)
	# radar / antennas on the roof
	det.cyl(Vector3(-1.2, 6.45, 6.6), Vector3(-1.2, 7.6, 6.6), 0.05, 0.04, 6, Color(0.8, 0.8, 0.8))
	det.box(Vector3(-1.2, 7.65, 6.6), Vector3(1.4, 0.12, 0.25), Color(0.85, 0.85, 0.85))
	det.cyl(Vector3(1.3, 6.45, 7.0), Vector3(1.3, 9.0, 7.0), 0.025, 0.01, 4, Color(0.2, 0.2, 0.2))
	# cargo: crates and a tarp on the fore deck, coiled rope
	for i in 4:
		k.box(Vector3(-1.4 + (i % 2) * 1.3, 3.65 + (i / 2) * 0.8, -6.5 - (i % 2) * 0.4), Vector3(1.1, 0.8, 1.1), Color(0.8, 0.62, 0.42), "crate", Basis(Vector3.UP, randf_range(-0.2, 0.2)))
	k.mb("crate", Mk.tex_mat("planks", 1.2, 0.85, 0.0, true, 1.4))
	var rope := k.mb("rope", Mk.vc_mat(0.9))
	for i in 5:
		rope.cyl(Vector3(1.6, 3.32 + i * 0.07, -9.0), Vector3(1.6, 3.37 + i * 0.07, -9.0), 0.45 - i * 0.04, 0.45 - i * 0.04, 12, Color(0.75, 0.65, 0.45), Color(0.75, 0.65, 0.45), false)
	var xf := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, deg_to_rad(9.0)) * Basis(Vector3.RIGHT, deg_to_rad(-3.0)), Vector3(sp.x, -1.3, sp.z))
	var ship := k.finish(xf)
	ship.name = "Shipwreck"
	add_child(ship)
	# ship name painted on both sides of the bow
	for side4 in [-1.0, 1.0]:
		var lbl := Label3D.new()
		lbl.text = "KESTREL"
		lbl.font = UiKit.font_head if UiKit.font_head else null
		lbl.font_size = 96
		lbl.pixel_size = 0.006
		lbl.modulate = Color(0.92, 0.92, 0.88, 0.95)
		lbl.outline_size = 0
		lbl.shaded = true
		lbl.double_sided = false
		lbl.position = Vector3(side4 * 2.9, 2.9, -8.5)
		lbl.rotation = Vector3(0, side4 * PI * 0.5, 0)
		ship.add_child(lbl)
	_beach_dressing()
	# solar panels on the cabin roof (can be stolen with the knife or axe)
	for i in 3:
		var pz := 2.6 + i * 1.9
		var panel := Interactable.make("ship_panel", Vector3(1.6, 0.25, 1.0), {"id": "panel_%d" % i})
		panel.position = Vector3(0, 6.47, pz)
		var pm := MeshInstance3D.new(); pm.mesh = Mk.solar_panel_mesh(); pm.scale = Vector3(1.5, 1, 1.6)
		panel.add_child(pm)
		ship.add_child(panel)
	var ldr := Interactable.make("ladder", Vector3(0.8, 3.4, 0.4), {"to": Vector3(0, 6.6, 1.2)}, false)
	ldr.position = Vector3(1.0, 3.25, 1.35)
	var lm := Mk.MB.new()
	lm.cyl(Vector3(-0.3, 0, 0), Vector3(-0.3, 3.2, 0), 0.03, 0.03, 4, STEEL); lm.cyl(Vector3(0.3, 0, 0), Vector3(0.3, 3.2, 0), 0.03, 0.03, 4, STEEL)
	for i in 8: lm.cyl(Vector3(-0.3, 0.3 + i * 0.4, 0), Vector3(0.3, 0.3 + i * 0.4, 0), 0.02, 0.02, 4, STEEL)
	var lmi := MeshInstance3D.new(); lmi.mesh = lm.commit(null, Mk.vc_mat(0.5, 0.6)); ldr.add_child(lmi)
	ship.add_child(ldr)
	# cargo on deck & beach
	var deck_c := _container("ship_cabin", Vector3.ZERO, 0, {"water_bottle": 3, "canned_food": 2, "cloth": 3, "rope": 2, "note_ship": 1})
	remove_child(deck_c); ship.add_child(deck_c); deck_c.position = Vector3(-1.0, 3.3, 5.5)
	var eng := _container("ship_engine", Vector3.ZERO, 0, {"wire": 3, "battery": 2, "scrap": 4}, Mk.crate_mesh(Color(0.3, 0.32, 0.35)))
	remove_child(eng); ship.add_child(eng); eng.position = Vector3(1.4, 3.3, -3.0)
	var b := terrain.ship_beach
	_container("beach_1", Vector3(b.x + 3, _ground(b.x + 3, b.z + 2), b.z + 2), 0.4, {"energy_bar": 3, "water_bottle": 2, "bandage": 2})
	_container("beach_2", Vector3(b.x - 6, _ground(b.x - 6, b.z + 5), b.z + 5), 1.2, {"cloth": 2, "rope": 1, "stick": 4})
	# the island map lies in the sand next to the first crate
	if not Game.flags.get("map_taken", false):
		var mp := Vector3(b.x + 4.5, _ground(b.x + 4.5, b.z + 0.5) + 0.02, b.z + 0.5)
		var map_pick := Pickup.create("map", 1, mp, 0.4)
		map_node = map_pick
		map_pick.taken.connect(func(): Game.flags["map_taken"] = true; Game.toast(L.t("map_found"), "story"))
		add_child(map_pick)
	# debris
	for i in 8:
		var dp := b + Vector3(randf_range(-18, 18), 0, randf_range(-6, 14))
		dp.y = _ground(dp.x, dp.z)
		var dm := MeshInstance3D.new()
		dm.mesh = Mk.generic_item(Color(0.5, 0.42, 0.3).lerp(white, randf() * 0.5), Vector3(randf_range(0.4, 1.6), 0.08, randf_range(0.3, 0.8)))
		dm.position = dp; dm.rotation = Vector3(randf() * 0.2, randf() * TAU, randf() * 0.2)
		add_child(dm)
	Sfx.ambience_3d("ocean", b + Vector3(0, 0, 20), self, 2.0, 70.0)

func _beach_dressing() -> void:
	## driftwood, coastal boulders and kelp along the shore around the wreck
	var rng := RandomNumberGenerator.new(); rng.seed = 9001
	var sp := terrain.ship_pos
	var drift := Mk.fallen_log(2)
	var rock_meshes := [Mk.rock(0), Mk.rock(1), Mk.rock(2)]
	var kelp := Mk.MB.new()
	for i in 90:
		var x := sp.x + rng.randf_range(-170.0, 170.0)
		# walk to the waterline for this x
		var z := sp.z - 80.0
		while z < sp.z + 60.0 and terrain.get_height(x, z) > 0.6: z += 1.5
		z += rng.randf_range(-14.0, 2.0)
		var h := terrain.get_height(x, z)
		if h < -0.8 or h > 4.0: continue
		var r := rng.randf()
		if r < 0.22:
			var mi := MeshInstance3D.new(); mi.mesh = drift
			mi.position = Vector3(x, h + 0.05, z); mi.rotation = Vector3(0, rng.randf() * TAU, rng.randf_range(-0.05, 0.05))
			mi.scale = Vector3.ONE * rng.randf_range(0.5, 0.9)
			add_child(mi)
		elif r < 0.6:
			var mi2 := MeshInstance3D.new(); mi2.mesh = rock_meshes[rng.randi() % 3]
			var sc := rng.randf_range(0.6, 2.6)
			mi2.position = Vector3(x, h - sc * 0.25, z); mi2.rotation = Vector3(rng.randf() * 0.3, rng.randf() * TAU, rng.randf() * 0.3)
			mi2.scale = Vector3(sc, sc * rng.randf_range(0.5, 0.9), sc)
			add_child(mi2)
			if sc > 1.3:
				var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); var sh := SphereShape3D.new(); sh.radius = sc * 0.75
				cs.shape = sh; b.add_child(cs); b.position = mi2.position + Vector3(0, sc * 0.1, 0); b.set_meta("kind", "rock")
				add_child(b)
		else:
			# kelp strands lying on the sand
			var c := Vector3(x, h + 0.02, z)
			for k in 5:
				var a := rng.randf() * TAU
				var p0 := c + Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
				var p1 := p0 + Vector3(cos(a), 0.01, sin(a)) * rng.randf_range(0.6, 1.4)
				kelp.cyl(p0, p1, 0.04, 0.02, 4, Color(0.18, 0.2, 0.08), Color(0.25, 0.24, 0.1), false)
	var km := MeshInstance3D.new(); km.mesh = kelp.commit(null, Mk.vc_mat(0.4))
	km.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(km)

# ------------------------------------------------------------------ plane crash
func _plane_crash() -> void:
	var pp := terrain.plane_pos
	var k := Kit.new()
	var body := Color(0.72, 0.74, 0.72)
	var stripe := Color(0.65, 0.12, 0.1)
	var m := k.mb("plane", Mk.tex_mat("metal_plate", 0.4, 0.5, 0.5, true, 1.6))
	# front fuselage (tilted into the ground)
	m.cyl(Vector3(0, 1.4, 0), Vector3(0, 1.6, -9.0), 1.45, 1.4, 14, body, body, false)
	m.cyl(Vector3(0, 1.6, -9.0), Vector3(0, 1.3, -12.0), 1.4, 0.5, 14, body, body.darkened(0.2), true)
	m.cyl(Vector3(0, 2.2, -11.0), Vector3(0, 2.0, -11.8), 0.6, 0.3, 8, Color(0.1, 0.12, 0.15), Color(0.1, 0.12, 0.15), true)
	for z in [-2.0, -4.0, -6.0]:
		m.cyl(Vector3(1.42, 2.0, z), Vector3(1.47, 2.0, z), 0.25, 0.25, 8, Color(0.08, 0.1, 0.12))
		m.cyl(Vector3(-1.42, 2.0, z), Vector3(-1.47, 2.0, z), 0.25, 0.25, 8, Color(0.08, 0.1, 0.12))
	m.cyl(Vector3(0, 0.6, 0.2), Vector3(0, 0.6, -8.0), 1.46, 1.41, 14, stripe, stripe, false)
	# floor inside
	k.box(Vector3(0, 0.25, -4.5), Vector3(2.4, 0.1, 9.0), Color(0.25, 0.25, 0.25), "default")
	k.collider(Vector3(-1.45, 1.4, -4.5), Vector3(0.2, 2.8, 9.0))
	k.collider(Vector3(1.45, 1.4, -4.5), Vector3(0.2, 2.8, 9.0))
	k.collider(Vector3(0, 2.95, -4.5), Vector3(2.8, 0.2, 9.0))
	k.collider(Vector3(0, 1.4, -9.8), Vector3(2.8, 2.8, 1.0))
	# broken tail section further away
	m.cyl(Vector3(2.0, 1.2, 9.0), Vector3(4.5, 1.6, 17.0), 1.3, 0.5, 12, body, body, true)
	m.box(Vector3(4.7, 3.2, 16.5), Vector3(0.2, 3.2, 2.2), body, Basis(Vector3.FORWARD, 0.1))
	m.box(Vector3(4.6, 1.8, 16.8), Vector3(4.5, 0.12, 1.6), body)
	k.collider(Vector3(3.2, 1.3, 13.0), Vector3(2.6, 2.6, 8.5), Basis(Vector3.UP, 0.3))
	# wings
	m.box(Vector3(-7.5, 0.4, -4.0), Vector3(12.0, 0.3, 2.6), body, Basis(Vector3.FORWARD, -0.12) * Basis(Vector3.UP, 0.08))
	k.collider(Vector3(-7.5, 0.4, -4.0), Vector3(12.0, 0.3, 2.6), Basis(Vector3.FORWARD, -0.12) * Basis(Vector3.UP, 0.08))
	m.box(Vector3(9.0, 0.25, 4.0), Vector3(7.0, 0.3, 2.4), body.darkened(0.15), Basis(Vector3.UP, 0.7) * Basis(Vector3.FORWARD, 0.2))
	# engines
	m.cyl(Vector3(-4.0, 0.6, -5.6), Vector3(-4.0, 0.6, -2.4), 0.6, 0.55, 10, Color(0.3, 0.3, 0.3))
	for bl in 3:
		var a := bl * TAU / 3.0 + 0.4
		m.box(Vector3(-4.0 + cos(a) * 0.8, 0.6 + sin(a) * 0.8, -5.7), Vector3(0.2, 1.4, 0.06), Color(0.15, 0.15, 0.15), Basis(Vector3.FORWARD, a + PI * 0.5))
	var xf := Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, 0.06) * Basis(Vector3.FORWARD, 0.12), pp + Vector3(0, -0.4, 0))
	var plane := k.finish(xf)
	add_child(plane)
	# loot inside
	var c1 := _container("plane_cargo", Vector3.ZERO, 0, {"rifle": 1, "rifle_ammo": 12, "note_plane": 1}, Mk.crate_mesh(Color(0.25, 0.3, 0.2)), Vector3(1.0, 0.7, 0.7))
	remove_child(c1); plane.add_child(c1); c1.position = Vector3(0, 0.3, -6.5)
	var c2 := _container("plane_med", Vector3.ZERO, 0, {"medkit": 2, "mre": 3, "water_bottle": 2, "cloth": 2}, Mk.crate_mesh(Color(0.6, 0.6, 0.62)), Vector3(0.9, 0.6, 0.6))
	remove_child(c2); plane.add_child(c2); c2.position = Vector3(-0.4, 0.3, -2.5)
	var c3 := _container("plane_bag", Vector3.ZERO, 0, {"rope": 2, "wire": 2, "battery": 1, "energy_bar": 2}, Mk.generic_item(Color(0.3, 0.35, 0.5), Vector3(0.6, 0.4, 0.4)), Vector3(0.6, 0.4, 0.4))
	remove_child(c3); plane.add_child(c3); c3.position = Vector3(5.0, 0.0, 6.0)
	# smoke from the wreck
	var smoke := _smoke(pp + Vector3(-3, 1.5, -3))
	smoke.amount = 40

func _smoke(pos: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 60; p.lifetime = 9.0
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.2, 1, 0); pm.spread = 12.0
	pm.initial_velocity_min = 1.0; pm.initial_velocity_max = 2.0
	pm.gravity = Vector3(0.4, 0.3, 0)
	pm.scale_min = 1.0; pm.scale_max = 2.5
	var curve := CurveTexture.new(); var c := Curve.new(); c.add_point(Vector2(0, 0.3)); c.add_point(Vector2(1, 1.0)); curve.curve = c
	pm.scale_curve = curve
	var grad := Gradient.new(); grad.set_color(0, Color(0.3, 0.3, 0.3, 0.5)); grad.set_color(1, Color(0.5, 0.5, 0.5, 0.0))
	var gt := GradientTexture1D.new(); gt.gradient = grad
	pm.color_ramp = gt
	p.process_material = pm
	var q := QuadMesh.new(); q.size = Vector2(2, 2)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _soft_tex()
	q.material = mat
	p.draw_pass_1 = q
	p.position = pos
	p.visibility_aabb = AABB(Vector3(-10, -2, -10), Vector3(20, 40, 20))
	add_child(p)
	return p

static var _soft: Texture2D
static func _soft_tex() -> Texture2D:
	if _soft: return _soft
	var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new(); gt.gradient = g; gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1.0, 0.5); gt.width = 64; gt.height = 64
	_soft = gt
	return gt

# ------------------------------------------------------------------ temple
func _temple() -> void:
	var tp := terrain.temple_pos
	var k := Kit.new()
	var st := k.mb("stone", Mk.tex_mat("stone_wall", 0.35, 0.9, 0.0, true, 2.0))
	var face := atan2(-tp.x, -tp.z)  # entrance faces the island centre
	# stepped base
	for i in 4:
		var s := 26.0 - i * 5.0
		k.box(Vector3(0, i * 1.6 + 0.4, 0), Vector3(s, 1.6, s), STONE.lerp(MOSS, 0.35 - i * 0.08).darkened(randf() * 0.1), "stone")
	# stairs on the front (+z)
	for i in 8:
		k.box(Vector3(0, i * 0.8 + 0.2, 13.0 - i * 1.3), Vector3(5.0, 0.8, 1.3), STONE.darkened(0.05), "stone")
	# shrine on top
	var top := 4 * 1.6 + 0.4
	k.box(Vector3(-4.0, top + 2.5, 0), Vector3(1.2, 5.0, 8.0), STONE, "stone")
	k.box(Vector3(4.0, top + 2.5, 0), Vector3(1.2, 5.0, 8.0), STONE, "stone")
	k.box(Vector3(0, top + 2.5, -3.5), Vector3(7.0, 5.0, 1.2), STONE, "stone")
	k.box(Vector3(0, top + 5.4, 0), Vector3(10.0, 0.9, 9.5), STONE.darkened(0.08), "stone")
	k.box(Vector3(0, top + 6.3, 0), Vector3(7.0, 0.9, 6.5), STONE.darkened(0.12), "stone")
	# pillars along the terraces
	for i in 6:
		for side in [-1.0, 1.0]:
			var px = side * 11.5
			var pz := -10.0 + i * 4.0
			st.cyl(Vector3(px, 2.0, pz), Vector3(px, 7.5 - (i % 3) * 1.6, pz), 0.55, 0.5, 9, STONE.lerp(MOSS, randf() * 0.4), STONE)
			k.collider(Vector3(px, 4.0, pz), Vector3(1.0, 4.0, 1.0))
	# fallen pillar
	st.cyl(Vector3(15.0, 0.5, 6.0), Vector3(20.0, 0.6, 9.0), 0.55, 0.5, 9, STONE.lerp(MOSS, 0.4), STONE)
	# glowing runes
	var rune := k.mb("rune", Mk.glow_mat(Color(0.3, 0.9, 0.8), 2.5))
	for i in 5:
		rune.box(Vector3(-1.6 + i * 0.8, top + 3.2 + sin(i * 2.0) * 0.4, -2.88), Vector3(0.25, 0.6, 0.05), Color.WHITE)
	for side in [-1.0, 1.0]:
		rune.box(Vector3(side * 3.38, top + 3.0, 1.0), Vector3(0.05, 1.4, 0.3), Color.WHITE)
	# statues: hunched creature idols
	for side in [-1.0, 1.0]:
		var sb := Vector3(side * 4.5, top, 6.0)
		st.blob(sb + Vector3(0, 1.2, 0), Vector3(0.9, 1.3, 0.8), STONE.darkened(0.2), 5, 8, null, 0.0)
		st.blob(sb + Vector3(0, 2.8, 0.3), Vector3(0.55, 0.6, 0.55), STONE.darkened(0.25), 4, 7, null, 0.0)
		rune.box(sb + Vector3(-0.2, 2.9, 0.82), Vector3(0.1, 0.06, 0.05), Color.WHITE)
		rune.box(sb + Vector3(0.2, 2.9, 0.82), Vector3(0.1, 0.06, 0.05), Color.WHITE)
	var xf := Transform3D(Basis(Vector3.UP, face), tp + Vector3(0, -0.6, 0))
	var temple := k.finish(xf)
	add_child(temple)
	_light(Vector3(0, top + 2.5, -1.5), Color(0.3, 0.9, 0.8), 1.6, 9.0, temple)
	var altar := _container("temple_altar", Vector3.ZERO, 0, {"note_temple": 1, "herbs": 4, "bone": 4, "feather": 6, "seeds": 3}, Mk.generic_item(STONE.darkened(0.2), Vector3(1.6, 0.9, 0.9)), Vector3(1.6, 0.9, 0.9))
	remove_child(altar); temple.add_child(altar); altar.position = Vector3(0, top, -1.8)

# ------------------------------------------------------------------ cave entrance
func _cave_entrance() -> void:
	var cp := terrain.cave_pos
	var k := Kit.new()
	var rk := k.mb("rock", Mk.rock_mat(0.5))
	var nz := FastNoiseLite.new(); nz.frequency = 0.5; nz.seed = 4
	var rock_col := Color(0.36, 0.35, 0.34)
	# arch of big boulders around a dark opening facing +z
	for i in 9:
		var a := PI * float(i) / 8.0
		var p := Vector3(cos(a) * 4.2, sin(a) * 4.0, -1.0)
		rk.blob(p, Vector3(2.0, 1.8, 2.6), rock_col.darkened(randf() * 0.15), 5, 8, nz, 0.35)
	rk.blob(Vector3(0, 3.0, -5.0), Vector3(7.0, 5.0, 5.0), rock_col, 6, 10, nz, 0.3)
	k.box(Vector3(0, 1.8, -2.6), Vector3(5.4, 3.8, 0.3), Color(0.01, 0.01, 0.012), "dark", Basis(), false)
	k.mats["dark"] = Mk.glow_mat(Color(0.0, 0.0, 0.0), 0.0)
	k.collider(Vector3(-4.6, 2.0, -1.0), Vector3(2.6, 4.5, 3.0))
	k.collider(Vector3(4.6, 2.0, -1.0), Vector3(2.6, 4.5, 3.0))
	var face := 0.0
	var xf := Transform3D(Basis(Vector3.UP, face), cp + Vector3(0, -0.3, -3.0))
	var ent := k.finish(xf)
	add_child(ent)
	var door := Interactable.make("cave_enter", Vector3(4.0, 3.5, 1.2), {})
	door.position = Vector3(0, 0, -2.0)
	ent.add_child(door)
	cave_exit_point = cp + Vector3(0, 0.3, 2.5)
	# torch-like glow inside the entrance
	_light(Vector3(0, 2.0, -1.5), Color(0.5, 0.6, 0.8), 0.3, 6.0, ent)

# ------------------------------------------------------------------ cave interior
func _cave_interior() -> void:
	var O := UNDER
	var k := Kit.new()
	var rk := k.mb("rock", Mk.rock_mat(0.0))
	var nz := FastNoiseLite.new(); nz.frequency = 0.25; nz.seed = 9
	var pts: Array[Vector3] = [Vector3(0, 0, 0), Vector3(4, 0, -14), Vector3(-3, -1.5, -28), Vector3(5, -2.5, -42), Vector3(1, -3, -56), Vector3(0, -3, -70)]
	var col := Color(0.25, 0.24, 0.23)
	for i in pts.size() - 1:
		var a := pts[i]; var b := pts[i + 1]
		var mid := (a + b) * 0.5
		var dir := b - a
		var yaw := atan2(dir.x, dir.z)
		var len := Vector2(dir.x, dir.z).length() + 6.0
		var pitch := -atan2(dir.y, Vector2(dir.x, dir.z).length())
		var bas := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
		k.box(O + mid + Vector3(0, -0.5, 0), Vector3(9.0, 1.0, len), col.darkened(0.2), "floor", bas)
		k.collider(O + mid + bas * Vector3(-4.8, 3.0, 0), Vector3(1.0, 8.0, len), bas)
		k.collider(O + mid + bas * Vector3(4.8, 3.0, 0), Vector3(1.0, 8.0, len), bas)
		k.collider(O + mid + Vector3(0, 6.5, 0), Vector3(10.0, 1.0, len), bas)
		# lumpy walls & ceiling
		for j in 7:
			var t := float(j) / 6.0
			var p := a.lerp(b, t)
			for side in [-1.0, 1.0]:
				rk.blob(O + p + bas * Vector3(side * 5.2, 2.5 + randf_range(-0.5, 0.8), 0), Vector3(2.2, 3.4, 2.8), col.lerp(Color(0.3, 0.27, 0.24), randf()), 4, 7, nz, 0.4)
			rk.blob(O + p + Vector3(0, 7.0, 0), Vector3(5.5, 2.0, 3.0), col.darkened(0.1), 4, 7, nz, 0.4)
	k.mats["floor"] = Mk.rock_mat(0.0)
	# entrance chamber back wall
	rk.blob(O + Vector3(0, 3, 6), Vector3(7, 5, 2), col, 5, 8, nz, 0.3)
	k.collider(O + Vector3(0, 3, 5.0), Vector3(10, 8, 1))
	# crystals for atmosphere
	var cr := k.mb("crystal", Mk.glow_mat(Color(0.35, 0.6, 1.0), 2.0))
	for i in 16:
		var seg := randi() % (pts.size() - 1)
		var p2 := pts[seg].lerp(pts[seg + 1], randf())
		var side2 := -1.0 if randf() < 0.5 else 1.0
		var base := O + p2 + Vector3(side2 * 3.9, randf_range(-0.2, 1.5), 0)
		cr.cyl(base, base + Vector3(-side2 * randf_range(0.3, 0.8), randf_range(0.6, 1.4), randf_range(-0.3, 0.3)), 0.12, 0.0, 5, Color.WHITE, Color.WHITE, true)
	var cave := k.finish(Transform3D())
	add_child(cave)
	for i in [1, 3]:
		_light(O + pts[i] + Vector3(0, 2.5, 0), Color(0.35, 0.6, 1.0), 1.2, 14.0)
	cave_entry_point = O + Vector3(0, 0.2, 1.5)
	var ex := Interactable.make("cave_exit", Vector3(6, 4, 1.0), {})
	ex.position = O + Vector3(0, 0, 4.0)
	add_child(ex)
	Sfx.ambience_3d("cave", O + Vector3(0, 2, -30), self, -4.0, 60.0)
	# a few loot spots
	_container("cave_bones", O + pts[2] + Vector3(2.0, 0.0, 0), 0.5, {"bone": 6, "hide": 1, "arrow": 6}, Mk.generic_item(Color(0.8, 0.78, 0.7), Vector3(0.8, 0.3, 0.6)), Vector3(0.8, 0.4, 0.6))

# ------------------------------------------------------------------ bunker
func _bunker() -> void:
	var O := UNDER + Vector3(0, -3, -74)
	var k := Kit.new()
	k.cell = 12.0
	var wall := CONCRETE
	var floor_c := Color(0.32, 0.33, 0.32)
	# blast door frame at the end of the cave
	k.box(O + Vector3(0, 2.0, 0.5), Vector3(8.0, 6.0, 1.0), STEEL.darkened(0.3), "steel", Basis(), false)
	k.mats["steel"] = Mk.tex_mat("metal_plate", 0.7, 0.45, 0.6, false, 1.5)
	k.collider(O + Vector3(-3.0, 2.0, 0.5), Vector3(2.0, 6.0, 1.0))
	k.collider(O + Vector3(3.0, 2.0, 0.5), Vector3(2.0, 6.0, 1.0))
	k.collider(O + Vector3(0, 4.5, 0.5), Vector3(8.0, 1.0, 1.0))
	bunker_door = Node3D.new()
	var dm := Mk.MB.new()
	dm.cyl(Vector3(0, 0, 0), Vector3(0, 0, 0.6), 2.0, 2.0, 24, Color(0.42, 0.44, 0.46), Color(0.42, 0.44, 0.46), true)
	for i in 8:
		var a := TAU * i / 8.0
		dm.box(Vector3(cos(a) * 1.6, sin(a) * 1.6, 0.65), Vector3(0.25, 0.25, 0.2), Color(0.3, 0.3, 0.3))
	dm.box(Vector3(0, 0, 0.7), Vector3(2.2, 0.2, 0.15), Color(0.7, 0.55, 0.1))
	var dmi := MeshInstance3D.new(); dmi.mesh = dm.commit(null, Mk.vc_mat(0.3, 0.8)); bunker_door.add_child(dmi)
	var dbody := StaticBody3D.new(); var dcs := CollisionShape3D.new(); var dsh := CylinderShape3D.new(); dsh.radius = 2.0; dsh.height = 0.6
	dcs.shape = dsh; dcs.rotation.x = PI * 0.5; dcs.position.z = 0.3; dbody.add_child(dcs); bunker_door.add_child(dbody)
	bunker_door.position = O + Vector3(0, 2.0, 0.2)
	add_child(bunker_door)
	var pad := Interactable.make("keypad", Vector3(0.5, 0.7, 0.3), {})
	pad.position = O + Vector3(2.7, 1.1, 1.2)
	var pm := MeshInstance3D.new(); pm.mesh = Mk.generic_item(Color(0.15, 0.15, 0.17), Vector3(0.4, 0.55, 0.12)); pad.add_child(pm)
	var led := MeshInstance3D.new(); var lsm := SphereMesh.new(); lsm.radius = 0.03; lsm.height = 0.06
	led.mesh = lsm; led.material_override = Mk.glow_mat(Color(1, 0.1, 0.1), 4.0); led.position = Vector3(0, 0.48, 0.07); led.name = "Led"
	pad.add_child(led)
	add_child(pad)
	_light(O + Vector3(2.7, 1.6, 2.0), Color(1.0, 0.3, 0.2), 0.6, 4.0)
	# Level 1 corridor (z from O.z to O.z-56)
	var lvl := O.y
	var c0 := O.z - 1.0
	var c1 := O.z - 56.0
	var cm := (c0 + c1) * 0.5
	var clen := c0 - c1
	k.box(Vector3(O.x, lvl - 0.25, cm), Vector3(4.0, 0.5, clen), floor_c, "concrete")
	k.box(Vector3(O.x, lvl + 3.45, cm), Vector3(4.0, 0.3, clen), wall.darkened(0.1), "concrete")
	k.mats["concrete"] = Mk.tex_mat("concrete", 0.4, 0.9, 0.0, false, 1.8)
	# corridor walls with door gaps at the 4 rooms
	var gaps := [-10.0, -24.0]
	for side in [-1.0, 1.0]:
		var zs := [c0, O.z - 8.0, O.z - 12.0, O.z - 22.0, O.z - 26.0, c1]
		for i in range(0, zs.size() - 1, 2):
			var za: float = zs[i]; var zb: float = zs[i + 1]
			k.box(Vector3(O.x + side * 2.1, lvl + 1.6, (za + zb) * 0.5), Vector3(0.2, 3.5, za - zb), wall, "concrete")
	var _g = gaps
	# rooms: [side, z_center, name]
	var rooms := [[-1.0, O.z - 10.0, "dorm"], [1.0, O.z - 10.0, "store"], [-1.0, O.z - 24.0, "armory"], [1.0, O.z - 24.0, "command"]]
	for r in rooms:
		var sd: float = r[0]; var rz: float = r[1]
		var rx := O.x + sd * 8.1
		k.box(Vector3(rx, lvl - 0.25, rz), Vector3(12.0, 0.5, 11.0), floor_c, "concrete")
		k.box(Vector3(rx, lvl + 3.45, rz), Vector3(12.0, 0.3, 11.0), wall.darkened(0.1), "concrete")
		k.box(Vector3(rx + sd * 6.0, lvl + 1.6, rz), Vector3(0.2, 3.5, 11.0), wall, "concrete")
		k.box(Vector3(rx, lvl + 1.6, rz - 5.5), Vector3(12.0, 3.5, 0.2), wall, "concrete")
		k.box(Vector3(rx, lvl + 1.6, rz + 5.5), Vector3(12.0, 3.5, 0.2), wall, "concrete")
		_light(Vector3(rx, lvl + 3.0, rz), Color(1.0, 0.92, 0.8), 1.4, 12.0)
		var lamp := k.mb("lamp", Mk.glow_mat(Color(1.0, 0.95, 0.85), 3.0))
		lamp.box(Vector3(rx, lvl + 3.28, rz), Vector3(1.6, 0.06, 0.3), Color.WHITE)
		match r[2]:
			"dorm":
				for i in 3:
					var bp := Vector3(rx + sd * 4.0, lvl, rz - 3.5 + i * 3.0)
					var bed := Interactable.make("bunker_bed", Vector3(2.1, 0.6, 1.0), {}, true)
					bed.position = bp; bed.rotation.y = PI * 0.5
					var bm := MeshInstance3D.new()
					var bmesh := Mk.MB.new()
					bmesh.box(Vector3(0, 0.25, 0), Vector3(1.0, 0.5, 2.0), Color(0.3, 0.33, 0.28))
					bmesh.box(Vector3(0, 0.55, 0.2), Vector3(0.95, 0.12, 1.5), Color(0.35, 0.42, 0.32))
					bmesh.box(Vector3(0, 0.6, -0.75), Vector3(0.7, 0.12, 0.35), Color(0.85, 0.85, 0.8))
					bm.mesh = bmesh.commit(null, Mk.vc_mat(0.9))
					bed.add_child(bm)
					add_child(bed)
				_container("bunker_locker", Vector3(rx - sd * 4.0, lvl, rz - 4.0), 0, {"cloth": 6, "bandage": 4, "fur_coat": 1, "sleeping_bag": 1}, Mk.generic_item(Color(0.3, 0.4, 0.35), Vector3(1.0, 1.9, 0.6)), Vector3(1.0, 1.9, 0.6))
			"store":
				var i2 := 0
				for zz in [-3.5, 0.0, 3.5]:
					var loot := {"canned_food": 6, "water_bottle": 6, "mre": 4} if i2 != 1 else {"mre": 6, "energy_bar": 8, "water_bottle": 6, "seeds": 5}
					_container("bunker_food_%d" % i2, Vector3(rx + sd * 4.2, lvl, rz + zz), PI * 0.5, loot, Mk.crate_mesh(Color(0.3, 0.36, 0.25)))
					# shelving
					k.box(Vector3(rx + sd * 5.3, lvl + 1.2, rz + zz), Vector3(0.6, 2.4, 2.6), Color(0.35, 0.35, 0.37), "steel")
					i2 += 1
			"armory":
				_container("bunker_ammo", Vector3(rx, lvl, rz - 3.5), 0, {"rifle_ammo": 40, "arrow": 20, "medkit": 3}, Mk.crate_mesh(Color(0.25, 0.3, 0.2)))
				_container("bunker_tech", Vector3(rx + sd * 3.5, lvl, rz + 2.0), 0, {"solar_panel": 4, "battery": 4, "wire": 8, "scrap": 10}, Mk.crate_mesh(Color(0.35, 0.37, 0.4)))
				_container("bunker_tools", Vector3(rx - sd * 2.0, lvl, rz + 3.5), 0, {"lantern": 1, "rope": 6, "torch": 3}, Mk.crate_mesh(Color(0.45, 0.33, 0.2)))
				k.box(Vector3(rx, lvl + 0.45, rz), Vector3(3.0, 0.9, 1.2), Color(0.3, 0.3, 0.32), "steel")
			"command":
				for i3 in 4:
					k.box(Vector3(rx + sd * 4.5, lvl + 0.6, rz - 3.0 + i3 * 2.0), Vector3(1.0, 1.2, 1.8), Color(0.25, 0.28, 0.25), "steel")
					var scr := k.mb("screen", Mk.glow_mat(Color(0.2, 0.9, 0.4), 1.5))
					scr.box(Vector3(rx + sd * 4.0, lvl + 1.15, rz - 3.0 + i3 * 2.0), Vector3(0.05, 0.4, 1.0), Color.WHITE, Basis(Vector3.FORWARD, sd * 0.3))
				k.box(Vector3(rx - sd * 5.85, lvl + 1.8, rz), Vector3(0.05, 1.6, 3.0), Color(0.75, 0.7, 0.55), "default", Basis(), false) # wall map
				var logbook := Interactable.make("note", Vector3(0.6, 0.2, 0.4), {"note": "note_bunker"})
				logbook.position = Vector3(rx, lvl + 0.9, rz)
				var lb := MeshInstance3D.new(); lb.mesh = Mk.generic_item(Color(0.5, 0.2, 0.15), Vector3(0.4, 0.06, 0.3)); logbook.add_child(lb)
				k.box(Vector3(rx, lvl + 0.42, rz), Vector3(2.0, 0.85, 1.0), Color(0.35, 0.3, 0.25), "default")
				add_child(logbook)
	# corridor lights
	for i in 6:
		var lz := O.z - 4.0 - i * 9.0
		_light(Vector3(O.x, lvl + 3.0, lz), Color(1.0, 0.9, 0.75), 1.0, 9.0)
		k.mb("lamp").box(Vector3(O.x, lvl + 3.28, lz), Vector3(0.4, 0.06, 1.2), Color.WHITE)
	# stairs down to level 2 (hangar)
	var s0 := c1
	k.box(Vector3(O.x, lvl + 1.6, s0 - 13.0), Vector3(0.2, 3.5, 0.2), wall, "concrete", Basis(), false)
	for i in 20:
		k.box(Vector3(O.x, lvl - 0.25 - i * 0.5, s0 - 0.5 - i * 0.6), Vector3(4.0, 0.5, 0.65), floor_c, "concrete")
	k.box(Vector3(O.x - 2.1, lvl - 3.0, s0 - 6.0), Vector3(0.2, 10.0, 13.0), wall, "concrete")
	k.box(Vector3(O.x + 2.1, lvl - 3.0, s0 - 6.0), Vector3(0.2, 10.0, 13.0), wall, "concrete")
	k.box(Vector3(O.x, lvl + 3.45, s0 - 6.0), Vector3(4.0, 0.3, 13.0), wall.darkened(0.1), "concrete")
	# hangar hall (level 2)
	var hy := lvl - 10.0
	var hc := Vector3(O.x, hy, s0 - 12.0 - 22.0)
	k.box(hc + Vector3(0, -0.25, 0), Vector3(44.0, 0.5, 44.0), Color(0.28, 0.29, 0.28), "concrete")
	k.box(hc + Vector3(0, 15.0, 0), Vector3(44.0, 0.5, 44.0), wall.darkened(0.2), "concrete")
	k.box(hc + Vector3(-22.0, 7.5, 0), Vector3(0.5, 15.0, 44.0), wall, "concrete")
	k.box(hc + Vector3(22.0, 7.5, 0), Vector3(0.5, 15.0, 44.0), wall, "concrete")
	k.box(hc + Vector3(-12.0, 7.5, 22.0), Vector3(20.0, 15.0, 0.5), wall, "concrete")
	k.box(hc + Vector3(12.0, 7.5, 22.0), Vector3(20.0, 15.0, 0.5), wall, "concrete")
	k.box(hc + Vector3(0, 12.5, 22.0), Vector3(4.0, 5.0, 0.5), wall, "concrete")
	# runway markings
	var mk := k.mb("paint", Mk.vc_mat(0.6))
	for i in 8:
		mk.box(hc + Vector3(0, 0.02, 18.0 - i * 5.0), Vector3(0.4, 0.02, 2.5), Color(0.85, 0.75, 0.2))
	for i in 6:
		var lz2 := hc.z - 18.0 + i * 7.0
		for sx in [-14.0, 14.0]:
			_light(Vector3(hc.x + sx, hy + 12.0, lz2), Color(1.0, 0.92, 0.8), 1.6, 22.0)
			k.mb("lamp").box(Vector3(hc.x + sx, hy + 14.7, lz2), Vector3(1.6, 0.1, 0.6), Color.WHITE)
	k.mats["lamp"] = Mk.glow_mat(Color(1.0, 0.95, 0.85), 3.0)
	# hangar door (opens the mountain) at -z end
	hangar_door = Node3D.new()
	var hd := Mk.MB.new()
	for i in 6:
		hd.box(Vector3(0, 1.25 + i * 2.5, 0), Vector3(43.0, 2.4, 0.6), Color(0.4, 0.42, 0.38).darkened((i % 2) * 0.08))
	hd.box(Vector3(0, 7.5, 0.35), Vector3(2.0, 14.0, 0.1), Color(0.75, 0.6, 0.1))
	var hdi := MeshInstance3D.new(); hdi.mesh = hd.commit(null, Mk.vc_mat(0.5, 0.6)); hangar_door.add_child(hdi)
	var hbody := StaticBody3D.new(); var hcs := CollisionShape3D.new(); var hsh := BoxShape3D.new(); hsh.size = Vector3(43, 15, 0.6)
	hcs.shape = hsh; hcs.position = Vector3(0, 7.5, 0); hbody.add_child(hcs); hangar_door.add_child(hbody)
	hangar_door.position = hc + Vector3(0, 0, -22.0)
	add_child(hangar_door)
	# the old propeller plane
	bunker_plane = Aircraft.build_mesh()
	bunker_plane.position = hc + Vector3(0, 0, 4.0)
	bunker_plane.rotation.y = 0.0
	add_child(bunker_plane)
	var pi := Interactable.make("hangar_plane", Vector3(4, 3, 8), {})
	pi.position = hc + Vector3(0, 0, 4.0)
	add_child(pi)
	var panel := Interactable.make("hangar_panel", Vector3(0.8, 1.4, 0.5), {}, true)
	panel.position = hc + Vector3(-19.0, 0, 18.0)
	var pmi := MeshInstance3D.new(); pmi.mesh = Mk.generic_item(Color(0.3, 0.32, 0.3), Vector3(0.8, 1.4, 0.5)); panel.add_child(pmi)
	var pbtn := MeshInstance3D.new(); var pbm := BoxMesh.new(); pbm.size = Vector3(0.3, 0.3, 0.05)
	pbtn.mesh = pbm; pbtn.material_override = Mk.glow_mat(Color(1.0, 0.2, 0.1), 3.0); pbtn.position = Vector3(0, 1.1, 0.27); panel.add_child(pbtn)
	add_child(panel)
	var fuel := _container("hangar_fuel", hc + Vector3(16.0, 0, 15.0), 0.3, {"scrap": 6, "wire": 4, "battery": 2, "rifle_ammo": 20}, Mk.crate_mesh(Color(0.6, 0.15, 0.1)))
	var _f = fuel
	var bunker := k.finish(Transform3D())
	add_child(bunker)
	bunker_spawn = O + Vector3(0, 0.2, -6.0)

# ------------------------------------------------------------------ outside hangar (mountain door)
func _outside_hangar() -> void:
	var hp := terrain.hangar_pos
	var k := Kit.new()
	var rk := k.mb("rock", Mk.rock_mat(0.4))
	var nz := FastNoiseLite.new(); nz.frequency = 0.3
	for i in 7:
		var a := PI * float(i) / 6.0
		rk.blob(Vector3(cos(a) * 14.0, sin(a) * 11.0, -2.0), Vector3(5.0, 4.5, 4.0), Color(0.38, 0.37, 0.36), 5, 8, nz, 0.3)
	rk.blob(Vector3(0, 8.0, -10.0), Vector3(18.0, 12.0, 8.0), Color(0.38, 0.37, 0.36), 6, 10, nz, 0.25)
	var xf := Transform3D(Basis(), hp + Vector3(0, -0.5, -8.0))
	var node := k.finish(xf)
	add_child(node)
	outside_hangar_door = Node3D.new()
	var hd := Mk.MB.new()
	hd.box(Vector3(0, 6.0, 0), Vector3(22.0, 12.0, 0.8), Color(0.4, 0.39, 0.37))
	for i in 5: hd.box(Vector3(0, 1.0 + i * 2.4, 0.45), Vector3(22.0, 0.15, 0.1), Color(0.3, 0.3, 0.3))
	var mi := MeshInstance3D.new(); mi.mesh = hd.commit(null, Mk.vc_mat(0.8, 0.2)); outside_hangar_door.add_child(mi)
	outside_hangar_door.position = hp + Vector3(0, -0.5, -9.0)
	add_child(outside_hangar_door)

# ------------------------------------------------------------------ creature camp
func _camp() -> void:
	var cp := terrain.camp_pos
	var k := Kit.new()
	var hide := Color(0.45, 0.33, 0.22)
	var bone := Color(0.85, 0.82, 0.72)
	for i in 5:
		var a := TAU * i / 5.0 + 0.3
		var tp := Vector3(cos(a) * 11.0, 0, sin(a) * 11.0)
		tp.y = _ground(cp.x + tp.x, cp.z + tp.z) - cp.y
		var m := k.mb("hide", Mk.vc_mat(0.95))
		m.cyl(tp, tp + Vector3(0, 3.6, 0), 1.9, 0.15, 9, hide.darkened(randf() * 0.2), hide.lightened(0.1), true)
		for j in 5:
			var sa := TAU * j / 5.0
			m.cyl(tp + Vector3(cos(sa) * 1.6, 0, sin(sa) * 1.6), tp + Vector3(cos(sa) * -0.3, 4.3, sin(sa) * -0.3), 0.05, 0.03, 4, Color(0.35, 0.25, 0.15))
		k.collider(tp + Vector3(0, 1.2, 0), Vector3(2.4, 2.4, 2.4))
		camp_spawns.append(cp + tp + Vector3(cos(a) * 3.0, 0.5, sin(a) * 3.0))
	# bone totems
	for i in 4:
		var a2 := TAU * i / 4.0
		var p := Vector3(cos(a2) * 17.0, 0, sin(a2) * 17.0)
		p.y = _ground(cp.x + p.x, cp.z + p.z) - cp.y
		var bm := k.mb("bone", Mk.vc_mat(0.7))
		bm.cyl(p, p + Vector3(0, 3.0, 0), 0.1, 0.08, 5, Color(0.35, 0.25, 0.15))
		bm.blob(p + Vector3(0, 3.1, 0), Vector3(0.3, 0.35, 0.32), bone, 4, 6, null, 0.0)
		bm.cyl(p + Vector3(-0.6, 2.4, 0), p + Vector3(0.6, 2.4, 0), 0.05, 0.05, 4, bone)
	# fire pit
	var fm := k.mb("stone", Mk.vc_mat(0.9))
	for i in 10:
		var a3 := TAU * i / 10.0
		fm.blob(Vector3(cos(a3) * 1.1, 0.15, sin(a3) * 1.1), Vector3(0.25, 0.2, 0.22), Color(0.3, 0.3, 0.3), 3, 5, null, 0.0)
	var node := k.finish(Transform3D(Basis(), cp))
	add_child(node)
	camp_fire_pos = cp + Vector3(0, 0.3, 0)
	var fire := FireFx.new()
	fire.position = camp_fire_pos
	add_child(fire)
	fire.set_lit(true, 1.3)
	_container("camp_stash", cp + Vector3(3.0, 0, -4.0), 0.8, {"hide": 3, "bone": 5, "cloth": 3, "arrow": 10, "raw_meat": 2}, Mk.generic_item(hide, Vector3(1.0, 0.5, 0.8)), Vector3(1.0, 0.5, 0.8))

# ------------------------------------------------------------------ trapper cabin
func _cabin() -> void:
	var cp := terrain.cabin_pos
	var node := Structures.build_mesh("log_cabin")
	node.position = cp
	node.rotation.y = PI
	add_child(node)
	var body := StaticBody3D.new()
	Structures.add_collision(body, "log_cabin")
	node.add_child(body)
	_container("cabin_chest", cp + Vector3(1.5, 0, 1.2), 0.0, {"bow": 1, "arrow": 8, "rope": 3, "cloth": 2, "hide": 2, "waterskin": 1}, Mk.crate_mesh(Color(0.4, 0.28, 0.18)))
	var note := Interactable.make("note", Vector3(0.5, 0.2, 0.4), {"note": "note_cabin"})
	note.position = cp + Vector3(-1.5, 0.0, 1.5)
	var nm := MeshInstance3D.new(); nm.mesh = Mk.generic_item(Color(0.9, 0.86, 0.7), Vector3(0.3, 0.02, 0.4)); note.add_child(nm)
	add_child(note)
	var leaf := Interactable.make("bunker_bed", Vector3(2.1, 0.5, 1.0), {"cabin": true}, true)
	leaf.position = cp + Vector3(-1.2, 0, -1.2)
	leaf.rotation.y = PI * 0.5
	var bed_vis := Structures.build_mesh("bed"); bed_vis.rotation.y = PI * 0.5
	leaf.add_child(bed_vis)
	add_child(leaf)

func open_container(c: Interactable) -> Dictionary:
	var id: String = c.data.id
	if opened.has(id): return {}
	opened[id] = true
	c.set_meta("kind", "container_empty")
	return c.data.loot

## another player opened this container
func mark_opened(id: String) -> void:
	opened[id] = true
	if containers.has(id): containers[id].set_meta("kind", "container_empty")

func serialize() -> Dictionary:
	return {"opened": opened.keys(), "panels": panels_taken.keys()}

func restore(d: Dictionary) -> void:
	for id in d.get("opened", []):
		opened[id] = true
		if containers.has(id): containers[id].set_meta("kind", "container_empty")
	for id in d.get("panels", []):
		panels_taken[id] = true
	if Game.flags.get("map_taken", false) and is_instance_valid(map_node):
		map_node.queue_free()
	_apply_panels(self)

func _apply_panels(n: Node) -> void:
	for c in n.get_children():
		if c is Interactable and c.kind == "ship_panel" and panels_taken.has(c.data.id):
			c.queue_free()
		else:
			_apply_panels(c)
