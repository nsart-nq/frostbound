class_name Scenery
extends Node3D
## Ambient life and distant scenery: far islands on the horizon, gulls over the
## coast, an eagle over the mountain and morning mist on the lake.

var birds: Array = []   # {node, center, radius, speed, phase, height}
var mist: FogVolume

func build(t: Terrain) -> void:
	_far_islands()
	var bm := Mk.bird()
	# gulls over the shipwreck coast
	for i in 7:
		_add_bird(bm, t.ship_pos + Vector3(randf_range(-40, 40), 0, randf_range(-30, 30)), randf_range(25, 60), randf_range(14, 30), randf_range(0.25, 0.45), 1.0)
	# eagles circling the mountain
	for i in 2:
		var b := _add_bird(bm, t.peak_world + Vector3(randf_range(-150, 150), -120, randf_range(-150, 150)), randf_range(90, 160), randf_range(0, 40), randf_range(0.08, 0.12), 2.4)
		b.node.get_child(0).material_override = Mk.color_mat(Color(0.18, 0.14, 0.1))
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		mist = FogVolume.new()
		mist.size = Vector3(Terrain.LAKE_R * 3.0, 14.0, Terrain.LAKE_R * 3.0)
		mist.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
		var fm := FogMaterial.new()
		fm.density = 0.0
		fm.albedo = Color(0.9, 0.92, 0.95)
		fm.height_falloff = 0.15
		mist.material = fm
		mist.position = Vector3(Terrain.LAKE_POS.x, t.lake_y + 2.0, Terrain.LAKE_POS.y)
		add_child(mist)

func _add_bird(mesh: Mesh, center: Vector3, radius: float, height: float, speed: float, size: float) -> Dictionary:
	var n := Node3D.new()
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.scale = Vector3.ONE * size
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	add_child(n)
	var b := {"node": n, "center": center, "radius": radius, "speed": speed * (1.0 if randf() < 0.5 else -1.0), "phase": randf() * TAU, "height": height}
	birds.append(b)
	return b

func _far_islands() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 77
	var nz := FastNoiseLite.new(); nz.frequency = 0.7; nz.fractal_octaves = 4
	for i in 6:
		var a := rng.randf() * TAU
		var d := rng.randf_range(3200.0, 5200.0)
		var mb := Mk.MB.new()
		var w := rng.randf_range(400, 900)
		var h := rng.randf_range(160, 520)
		mb.blob(Vector3.ZERO, Vector3(w, h, w * rng.randf_range(0.4, 0.8)), Color(0.42, 0.46, 0.5), 8, 16, nz, 0.35, 0.05)
		var mi := MeshInstance3D.new()
		mi.mesh = mb.commit(null, Mk.nature_mat(0.0, 1.0, 0.95))
		mi.position = Vector3(cos(a) * d, -h * 0.35, sin(a) * d)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for b in birds:
		var ang: float = b.phase + t * b.speed
		var c: Vector3 = b.center
		var p := c + Vector3(cos(ang) * b.radius, b.height + sin(t * 0.7 + b.phase) * 3.0, sin(ang) * b.radius)
		var n: Node3D = b.node
		var tangent := Vector3(-sin(ang), 0, cos(ang)) * signf(b.speed)
		n.position = p
		n.look_at(p + tangent, Vector3.UP)
		n.rotate_object_local(Vector3.FORWARD, 0.3 * signf(b.speed))
		var flap := sin(t * (7.0 if b.radius < 80 else 2.5) + b.phase)
		n.get_child(0).scale.x = n.get_child(0).scale.z * (0.6 + 0.4 * absf(flap)) if b.radius < 80 else n.get_child(0).scale.z
		n.get_child(0).position.y = flap * 0.08
	if mist:
		var tod := Game.time_of_day
		var morning := clampf(1.0 - absf(tod - 6.5) / 2.5, 0.0, 1.0) + (0.4 if Game.raining else 0.0)
		(mist.material as FogMaterial).density = morning * 0.06
