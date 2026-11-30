class_name FallingTree
extends Node3D
## Animated falling tree that turns into logs when it hits the ground.

var t := 0.0
var axis := Vector3.RIGHT
var forest: Forest
var data: Dictionary
var mi: MeshInstance3D
var done := false
var tree_id := -1

func setup(mesh: Mesh, tr: Dictionary, from: Vector3, f: Forest) -> void:
	forest = f; data = tr
	position = tr.p
	mi = MeshInstance3D.new()
	mi.mesh = mesh
	mi.scale = Vector3.ONE * tr.s
	mi.rotation.y = tr.r
	add_child(mi)
	var away := Vector3(tr.p.x - from.x, 0, tr.p.z - from.z).normalized()
	if away.length() < 0.1: away = Vector3.FORWARD
	axis = Vector3.UP.cross(away).normalized()
	Sfx.play_at("tree_fall", tr.p)

func _process(delta: float) -> void:
	if done: return
	t += delta
	var ang := minf(pow(t * 0.75, 2.2), 1.0) * (PI * 0.48)
	basis = Basis(axis, ang)
	if ang >= PI * 0.479:
		done = true
		Sfx.play_at("tree_land", global_position)
		var dir := (basis * Vector3.UP).normalized()
		var n := 2 if data.t == Forest.T_DEAD else (3 if data.s > 1.0 else 2)
		if data.t == Forest.T_BIRCH: n = 2
		for i in n:
			var p: Vector3 = data.p + dir * (2.5 + i * 3.2) * data.s
			p.y = forest.terrain.get_height(p.x, p.z) + 0.25
			var log_node := Pickup.create("log", 1, p, atan2(dir.x, dir.z))
			forest.add_drop_node(log_node, "t%d_%d" % [tree_id, i])
		for i in 3:
			var p2: Vector3 = data.p + dir * randf_range(3.0, 8.0) + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
			p2.y = forest.terrain.get_height(p2.x, p2.z) + 0.05
			forest.add_child(Pickup.create("stick", 1, p2, randf() * TAU))
		var tw := create_tween()
		tw.tween_property(mi, "scale", Vector3.ZERO, 0.5).set_delay(0.3)
		tw.tween_callback(queue_free)
