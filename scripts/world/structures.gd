class_name Structures
extends RefCounted
## Procedural visuals + collision for everything in the build book.

static var _ends: Mk.MB

## Log with photo bark and end-grain caps (rings) as a separate surface.
static func _log(mb: Mk.MB, a: Vector3, b: Vector3, r: float = 0.2) -> void:
	var col := Color(0.95, 0.9, 0.85).lerp(Color(1.1, 1.0, 0.9), randf())
	mb.cyl(a, b, r, r * 0.95, 9, col, col, false)
	if _ends:
		var ax := (b - a).normalized()
		_ends.cyl(a - ax * 0.012, a, r * 0.97, r * 0.97, 9, Color(1, 1, 1), Color(1, 1, 1), true)
		_ends.cyl(b, b + ax * 0.012, r * 0.92, r * 0.92, 9, Color(1, 1, 1), Color(1, 1, 1), true)

static func build_mesh(id: String, ghost: bool = false) -> Node3D:
	var root := Node3D.new()
	var mb := Mk.MB.new()
	_ends = Mk.MB.new()
	var extra := Mk.MB.new()
	var extra_mat: Material = null
	seed(hash(id))
	match id:
		"campfire", "big_fire":
			var big := id == "big_fire"
			var R := 0.65 if not big else 1.1
			var n := 9 if not big else 14
			var nz := FastNoiseLite.new(); nz.frequency = 2.0
			for i in n:
				var a := TAU * i / n
				mb.blob(Vector3(cos(a) * R, 0.08, sin(a) * R), Vector3(0.16, 0.12, 0.14) * (1.4 if big else 1.0), Color(0.42, 0.41, 0.4), 3, 5, nz, 0.3)
			for i in 6:
				var a2 := TAU * i / 6.0
				var tip := Vector3(0, 0.55 if not big else 0.8, 0)
				extra.cyl(Vector3(cos(a2) * R * 0.7, 0.02, sin(a2) * R * 0.7), tip, 0.035 * (1.6 if big else 1.0), 0.02, 5, Color(0.36, 0.25, 0.15))
			extra_mat = Mk.vc_mat(0.9)
		"lean_to":
			for x in [-1.5, 1.5]:
				_log(mb, Vector3(x, 0, 1.1), Vector3(x, 2.2, -0.2), 0.12)
				_log(mb, Vector3(x, 0, -1.2), Vector3(x, 2.2, -0.2), 0.12)
			_log(mb, Vector3(-1.7, 2.15, -0.2), Vector3(1.7, 2.15, -0.2), 0.13)
			for i in 9:
				var x2 := -1.4 + i * 0.35
				extra.cyl(Vector3(x2, 0.05, 1.15), Vector3(x2, 2.15, -0.15), 0.05, 0.04, 5, Color(0.3, 0.38, 0.16).lerp(Color(0.35, 0.27, 0.15), randf() * 0.6))
			extra_mat = Mk.vc_mat(0.9)
		"log_cabin":
			var h := 0.0
			for row in 8:
				var y := 0.2 + row * 0.38
				var off := 0.0 if row % 2 == 0 else 0.15
				_log(mb, Vector3(-2.6, y, -2.4 - off), Vector3(2.6, y, -2.4 - off))
				_log(mb, Vector3(-2.4 - off, y + 0.19, -2.6), Vector3(-2.4 - off, y + 0.19, 2.6))
				_log(mb, Vector3(2.4 + off, y + 0.19, -2.6), Vector3(2.4 + off, y + 0.19, 2.6))
				if row > 5:
					_log(mb, Vector3(-2.6, y, 2.4 + off), Vector3(2.6, y, 2.4 + off))
				else:
					_log(mb, Vector3(-2.6, y, 2.4 + off), Vector3(-0.7, y, 2.4 + off))
					_log(mb, Vector3(0.7, y, 2.4 + off), Vector3(2.6, y, 2.4 + off))
				h = y
			for i in 12:
				var z := -2.8 + i * 0.51
				_log(mb, Vector3(-3.0, h + 0.3, z), Vector3(0, h + 1.6, z), 0.17)
				_log(mb, Vector3(3.0, h + 0.3, z), Vector3(0, h + 1.6, z), 0.17)
		"log_wall":
			for row in 6:
				_log(mb, Vector3(-2.0, 0.22 + row * 0.42, 0), Vector3(2.0, 0.22 + row * 0.42, 0), 0.21)
		"log_floor":
			for i in 10:
				var z3 := -1.8 + i * 0.4
				_log(mb, Vector3(-2.0, 0.3, z3), Vector3(2.0, 0.3, z3), 0.2)
			_log(mb, Vector3(-1.8, 0.1, -2.0), Vector3(-1.8, 0.1, 2.0), 0.2)
			_log(mb, Vector3(1.8, 0.1, -2.0), Vector3(1.8, 0.1, 2.0), 0.2)
		"log_stairs":
			for i in 7:
				_log(mb, Vector3(-0.8, 0.2 + i * 0.36, 1.8 - i * 0.6), Vector3(0.8, 0.2 + i * 0.36, 1.8 - i * 0.6), 0.18)
			_log(mb, Vector3(-0.85, 0.0, 2.0), Vector3(-0.85, 2.5, -2.0), 0.15)
			_log(mb, Vector3(0.85, 0.0, 2.0), Vector3(0.85, 2.5, -2.0), 0.15)
		"bed":
			_log(mb, Vector3(-0.55, 0.2, -1.05), Vector3(-0.55, 0.2, 1.05), 0.14)
			_log(mb, Vector3(0.55, 0.2, -1.05), Vector3(0.55, 0.2, 1.05), 0.14)
			_log(mb, Vector3(-0.6, 0.3, -1.0), Vector3(0.6, 0.3, -1.0), 0.12)
			_log(mb, Vector3(-0.6, 0.5, 1.05), Vector3(0.6, 0.5, 1.05), 0.1)
			extra.box(Vector3(0, 0.38, 0), Vector3(1.05, 0.14, 1.95), Color(0.55, 0.4, 0.27))
			extra.box(Vector3(0, 0.47, -0.75), Vector3(0.7, 0.1, 0.35), Color(0.7, 0.62, 0.5))
			extra.box(Vector3(0.05, 0.46, 0.25), Vector3(1.0, 0.06, 1.1), Color(0.35, 0.22, 0.14))
			extra_mat = Mk.vc_mat(0.95)
		"leaf_bed":
			for i in 14:
				var x4 := randf_range(-0.5, 0.5)
				extra.cyl(Vector3(x4, 0.1, -1.0), Vector3(x4 + randf_range(-0.2, 0.2), 0.15, 1.0), 0.06, 0.05, 4, Color(0.3, 0.4, 0.15).lerp(Color(0.45, 0.35, 0.15), randf()))
			_log(mb, Vector3(-0.6, 0.08, -1.1), Vector3(-0.6, 0.08, 1.1), 0.08)
			_log(mb, Vector3(0.6, 0.08, -1.1), Vector3(0.6, 0.08, 1.1), 0.08)
			extra_mat = Mk.vc_mat(0.95)
		"storage_box":
			for i in 4:
				_log(mb, Vector3(-0.6, 0.12 + i * 0.17, -0.35), Vector3(0.6, 0.12 + i * 0.17, -0.35), 0.08)
				_log(mb, Vector3(-0.6, 0.12 + i * 0.17, 0.35), Vector3(0.6, 0.12 + i * 0.17, 0.35), 0.08)
				_log(mb, Vector3(-0.55, 0.2 + i * 0.17, -0.4), Vector3(-0.55, 0.2 + i * 0.17, 0.4), 0.08)
				_log(mb, Vector3(0.55, 0.2 + i * 0.17, -0.4), Vector3(0.55, 0.2 + i * 0.17, 0.4), 0.08)
		"chair":
			for p in [Vector3(-0.28, 0, -0.28), Vector3(0.28, 0, -0.28), Vector3(-0.28, 0, 0.28), Vector3(0.28, 0, 0.28)]:
				_log(mb, p, p + Vector3(0, 0.45, 0), 0.04)
			for i in 6: _log(mb, Vector3(-0.32, 0.47, -0.3 + i * 0.12), Vector3(0.32, 0.47, -0.3 + i * 0.12), 0.04)
			_log(mb, Vector3(-0.28, 0.45, 0.3), Vector3(-0.28, 1.1, 0.36), 0.04)
			_log(mb, Vector3(0.28, 0.45, 0.3), Vector3(0.28, 1.1, 0.36), 0.04)
			for i in 3: _log(mb, Vector3(-0.3, 0.7 + i * 0.15, 0.33 + i * 0.01), Vector3(0.3, 0.7 + i * 0.15, 0.33 + i * 0.01), 0.035)
		"drying_rack":
			for x5 in [-0.85, 0.85]:
				_log(mb, Vector3(x5, 0, -0.35), Vector3(x5, 1.55, 0), 0.05)
				_log(mb, Vector3(x5, 0, 0.35), Vector3(x5, 1.55, 0), 0.05)
			_log(mb, Vector3(-0.95, 1.5, 0), Vector3(0.95, 1.5, 0), 0.05)
			_log(mb, Vector3(-0.95, 1.0, 0), Vector3(0.95, 1.0, 0), 0.04)
		"rain_collector":
			for i in 4:
				var a3 := TAU * i / 4.0 + 0.78
				_log(mb, Vector3(cos(a3) * 0.55, 0, sin(a3) * 0.55), Vector3(cos(a3) * 0.4, 1.2, sin(a3) * 0.4), 0.04)
			extra.cyl(Vector3(0, 0.75, 0), Vector3(0, 1.2, 0), 0.25, 0.6, 10, Color(0.5, 0.36, 0.24), Color(0.55, 0.4, 0.27), false)
			extra.cyl(Vector3(0, 0.5, 0), Vector3(0, 0.75, 0), 0.25, 0.25, 10, Color(0.45, 0.33, 0.22), Color(0.45, 0.33, 0.22), true)
			extra_mat = Mk.vc_mat(0.8)
		"planter":
			_log(mb, Vector3(-1.0, 0.15, -0.5), Vector3(1.0, 0.15, -0.5), 0.15)
			_log(mb, Vector3(-1.0, 0.15, 0.5), Vector3(1.0, 0.15, 0.5), 0.15)
			_log(mb, Vector3(-0.95, 0.15, -0.5), Vector3(-0.95, 0.15, 0.5), 0.14)
			_log(mb, Vector3(0.95, 0.15, -0.5), Vector3(0.95, 0.15, 0.5), 0.14)
			extra.box(Vector3(0, 0.2, 0), Vector3(1.8, 0.18, 0.85), Color(0.22, 0.15, 0.1))
			extra_mat = Mk.vc_mat(0.98)
		"fish_trap":
			for i in 8:
				var a4 := TAU * i / 8.0
				_log(mb, Vector3(cos(a4) * 0.6, 0, sin(a4) * 0.45), Vector3(cos(a4) * 0.5, 0.7, sin(a4) * 0.38), 0.03)
		"solar_lamp":
			extra.cyl(Vector3(0, 0, 0), Vector3(0, 2.0, 0), 0.04, 0.035, 8, Color(0.3, 0.3, 0.32))
			extra.box(Vector3(0, 2.05, 0), Vector3(0.7, 0.04, 0.45), Color(0.08, 0.12, 0.28), Basis(Vector3.RIGHT, 0.4))
			extra.box(Vector3(0, 0.25, 0), Vector3(0.3, 0.3, 0.2), Color(0.25, 0.25, 0.27))
			extra_mat = Mk.vc_mat(0.4, 0.6)
			var bulb := MeshInstance3D.new()
			var sm := SphereMesh.new(); sm.radius = 0.1; sm.height = 0.2
			bulb.mesh = sm; bulb.position = Vector3(0, 1.8, 0.2)
			bulb.material_override = Mk.glow_mat(Color(1.0, 0.9, 0.7), 3.0)
			bulb.name = "Bulb"
			root.add_child(bulb)
			_log(mb, Vector3(0, 1.85, 0), Vector3(0, 1.85, 0.2), 0.02)
		"solar_heater":
			extra.box(Vector3(0, 0.5, 0), Vector3(0.7, 1.0, 0.4), Color(0.4, 0.4, 0.42))
			extra.box(Vector3(0, 0.55, 0.205), Vector3(0.55, 0.6, 0.01), Color(0.6, 0.25, 0.1))
			extra.box(Vector3(0, 1.15, -0.3), Vector3(0.9, 0.04, 0.6), Color(0.08, 0.12, 0.28), Basis(Vector3.RIGHT, -0.6))
			extra_mat = Mk.vc_mat(0.4, 0.6)
			_log(mb, Vector3(0, 0, -0.35), Vector3(0, 1.0, -0.35), 0.04)
		"spike_wall":
			for i in 11:
				var x6 := -1.9 + i * 0.38
				_log(mb, Vector3(x6, -0.2, 0), Vector3(x6, 1.9 + (i % 2) * 0.2, 0.25), 0.12)
			_log(mb, Vector3(-2.0, 0.7, 0.05), Vector3(2.0, 0.7, 0.05), 0.1)
		"alarm":
			_log(mb, Vector3(-1.0, 0, 0), Vector3(-1.0, 1.0, 0), 0.05)
			_log(mb, Vector3(1.0, 0, 0), Vector3(1.0, 1.0, 0), 0.05)
			extra.cyl(Vector3(-1.0, 0.9, 0), Vector3(1.0, 0.9, 0), 0.01, 0.01, 3, Color(0.7, 0.6, 0.4))
			for i in 5:
				extra.blob(Vector3(-0.6 + i * 0.3, 0.75, 0), Vector3(0.05, 0.12, 0.05), Color(0.9, 0.88, 0.8), 3, 4, null, 0.0)
			extra_mat = Mk.vc_mat(0.8)
	var mi := MeshInstance3D.new()
	mi.mesh = mb.commit(null, Mk.tex_mat("bark_pine", 1.0, 0.9, 0.0, true, 1.0), true)
	_ends.commit(mi.mesh, Mk.tex_mat("end_grain", 1.0, 0.8, 0.0, true, 1.0))
	_ends = null
	root.add_child(mi)
	if extra.v.size() > 0:
		var mi2 := MeshInstance3D.new()
		mi2.mesh = extra.commit(null, extra_mat if extra_mat else Mk.vc_mat(0.9))
		root.add_child(mi2)
	return root

## Collision for a finished structure
static func add_collision(body: StaticBody3D, id: String) -> void:
	var shapes := []
	match id:
		"campfire", "big_fire": shapes.append([Vector3(1.4, 0.3, 1.4) * (1.6 if id == "big_fire" else 1.0), Vector3(0, 0.15, 0)])
		"lean_to":
			shapes.append([Vector3(3.2, 0.15, 2.5), Vector3(0, 1.07, 0.5), Vector3(1.03, 0, 0)])
		"log_cabin":
			shapes.append([Vector3(5.4, 3.2, 0.45), Vector3(0, 1.6, -2.45)])
			shapes.append([Vector3(0.45, 3.2, 5.4), Vector3(-2.45, 1.6, 0)])
			shapes.append([Vector3(0.45, 3.2, 5.4), Vector3(2.45, 1.6, 0)])
			shapes.append([Vector3(1.9, 3.2, 0.45), Vector3(-1.65, 1.6, 2.45)])
			shapes.append([Vector3(1.9, 3.2, 0.45), Vector3(1.65, 1.6, 2.45)])
			shapes.append([Vector3(5.4, 1.0, 0.45), Vector3(0, 2.9, 2.45)])
			shapes.append([Vector3(3.6, 0.3, 6.0), Vector3(-1.5, 3.8, 0), Vector3(0, 0, 0.42)])
			shapes.append([Vector3(3.6, 0.3, 6.0), Vector3(1.5, 3.8, 0), Vector3(0, 0, -0.42)])
		"log_wall": shapes.append([Vector3(4.0, 2.6, 0.42), Vector3(0, 1.3, 0)])
		"spike_wall": shapes.append([Vector3(4.0, 2.0, 0.6), Vector3(0, 1.0, 0.1)])
		"log_floor": shapes.append([Vector3(4.0, 0.5, 4.0), Vector3(0, 0.25, 0)])
		"log_stairs":
			shapes.append([Vector3(1.6, 0.3, 4.6), Vector3(0, 1.25, 0), Vector3(0.56, 0, 0)])
		"bed", "leaf_bed": shapes.append([Vector3(1.2, 0.5, 2.2), Vector3(0, 0.25, 0)])
		"storage_box": shapes.append([Vector3(1.2, 0.8, 0.8), Vector3(0, 0.4, 0)])
		"planter": shapes.append([Vector3(2.0, 0.35, 1.0), Vector3(0, 0.17, 0)])
		"solar_lamp", "solar_heater": shapes.append([Vector3(0.5, 2.0, 0.5), Vector3(0, 1.0, 0)])
		_: shapes.append([Vector3(1.0, 1.0, 1.0), Vector3(0, 0.5, 0)])
	for s in shapes:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new(); b.size = s[0]
		cs.shape = b; cs.position = s[1]
		if s.size() > 2: cs.rotation = s[2]
		body.add_child(cs)
