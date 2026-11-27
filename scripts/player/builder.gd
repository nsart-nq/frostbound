class_name Builder
extends Node3D
## Places blueprint ghosts from the build book. The placed blueprint is then
## filled with materials piece by piece until it turns into the real structure.

var player: Player
var active := false
var bp_id := ""
var ghost: Node3D
var ghost_mat: StandardMaterial3D
var rot := 0.0
var valid := false
var place_pos := Vector3.ZERO

func start(id: String) -> void:
	cancel()
	bp_id = id
	active = true
	ghost = Structures.build_mesh(id, true)
	ghost_mat = StandardMaterial3D.new()
	ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost_mat.albedo_color = Color(0.6, 0.85, 1.0, 0.35)
	_apply_mat(ghost, ghost_mat)
	get_tree().current_scene.add_child(ghost)
	Game.toast(L.t("build_hint"), "info")

func _apply_mat(n: Node, m: Material) -> void:
	if n is MeshInstance3D:
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children(): _apply_mat(c, m)

func cancel() -> void:
	if ghost: ghost.queue_free()
	ghost = null
	active = false

func rotate_ghost(dir: int) -> void:
	rot += dir * deg_to_rad(15.0)

func update_ghost(p: Player) -> void:
	if not ghost: return
	if Input.is_action_pressed("rotate_left"): rot -= get_physics_process_delta_time() * 2.0
	if Input.is_action_pressed("rotate_right"): rot += get_physics_process_delta_time() * 2.0
	var o := p.cam.global_position
	var d := -p.cam.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(o, o + d * 9.0, 1)
	q.exclude = [p.get_rid()]
	var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
	var pos: Vector3
	var normal := Vector3.UP
	if hit.is_empty():
		pos = o + d * 6.0
		pos.y = Game.world.ground_height(pos)
	else:
		pos = hit.position; normal = hit.normal
	var r := rot + p.yaw
	# snapping to existing log structures
	var snapped = Game.world.snap_structure(bp_id, pos, r)
	if snapped.size() > 0:
		pos = snapped[0]; r = snapped[1]
	place_pos = pos
	ghost.global_transform = Transform3D(Basis(Vector3.UP, r), pos)
	valid = normal.y > 0.6 and o.distance_to(pos) < 9.5 and not Game.world.blocked_for_build(pos, bp_id)
	ghost_mat.albedo_color = Color(0.6, 0.85, 1.0, 0.38) if valid else Color(1.0, 0.35, 0.3, 0.38)

func prompt() -> String:
	return L.t("build_prompt") % L.bp(bp_id)

func place() -> void:
	if not valid:
		Sfx.play("error"); return
	Game.world.place_blueprint(bp_id, ghost.global_transform)
	Sfx.play("build")
	cancel()
