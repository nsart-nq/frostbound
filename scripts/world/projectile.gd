class_name Projectile
extends Node3D
## Arrow in flight (simple ballistic ray-marching).

var vel := Vector3.ZERO
var dmg := 40.0
var shooter: Node
var life := 6.0
var stuck := false

func setup(p: Vector3, v: Vector3, d: float, s: Node, _k: String) -> void:
	position = p; vel = v; dmg = d; shooter = s
	var mi := MeshInstance3D.new()
	var mb := Mk.MB.new()
	mb.cyl(Vector3(0, 0, 0.35), Vector3(0, 0, -0.35), 0.008, 0.008, 4, Color(0.55, 0.42, 0.25))
	mb.cyl(Vector3(0, 0, -0.35), Vector3(0, 0, -0.42), 0.015, 0.0, 4, Color(0.4, 0.4, 0.4))
	mi.mesh = mb.commit(null, Mk.vc_mat(0.8))
	add_child(mi)

func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0: queue_free(); return
	if stuck: return
	vel.y -= 9.8 * delta
	var from := global_position
	var to := from + vel * delta
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 4)
	if shooter: q.exclude = [shooter.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		global_position = hit.position
		stuck = true
		if hit.collider is Creature:
			(hit.collider as Creature).hurt(dmg, shooter.global_position if shooter else from)
			queue_free()
		else:
			life = 20.0
			Game.world.forest.spawn_drop("arrow", 1, hit.position) if randf() < 0.6 else null
			queue_free()
		return
	global_position = to
	if vel.length() > 0.1: look_at(to + vel, Vector3.UP)
