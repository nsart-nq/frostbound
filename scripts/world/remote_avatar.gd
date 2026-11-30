class_name RemoteAvatar
extends Node3D
## Another player in a multiplayer game: a simple figure in a coloured jacket
## with a name tag and the tool they hold. Positions arrive ~15 times a second
## and are smoothed here.

var peer_id := 0
var player_name := ""
var has_data := false
var dead := false
var crouching := false
var swimming := false
var underground := false
var hidden := false
var _target := Vector3.ZERO
var _yaw := 0.0
var _speed := 0.0
var _anim := 0.0
var _equipped := ""
var body: Node3D
var legs: Array[Node3D] = []
var arms: Array[Node3D] = []
var held: MeshInstance3D
var tag: Label3D

static func _mat(c: Color, rough: float = 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m

func setup(id: int, nm: String, jacket: Color) -> void:
	peer_id = id
	player_name = nm
	body = Node3D.new()
	add_child(body)
	var skin := _mat(Color(0.86, 0.68, 0.55))
	var coat := _mat(jacket)
	var pants := _mat(Color(0.2, 0.22, 0.26))
	var torso := MeshInstance3D.new()
	var cap := CapsuleMesh.new(); cap.radius = 0.27; cap.height = 0.95
	torso.mesh = cap; torso.material_override = coat; torso.position = Vector3(0, 1.22, 0)
	body.add_child(torso)
	var head := MeshInstance3D.new()
	var sph := SphereMesh.new(); sph.radius = 0.15; sph.height = 0.3
	head.mesh = sph; head.material_override = skin; head.position = Vector3(0, 1.86, 0)
	body.add_child(head)
	var hat := MeshInstance3D.new()
	var hs := SphereMesh.new(); hs.radius = 0.16; hs.height = 0.2; hs.is_hemisphere = true
	hat.mesh = hs; hat.material_override = _mat(jacket.darkened(0.35)); hat.position = Vector3(0, 1.9, 0)
	body.add_child(hat)
	for side in [-1.0, 1.0]:
		var leg := Node3D.new(); leg.position = Vector3(0.12 * side, 0.82, 0)
		var lm := MeshInstance3D.new()
		var lc := CapsuleMesh.new(); lc.radius = 0.1; lc.height = 0.82
		lm.mesh = lc; lm.material_override = pants; lm.position = Vector3(0, -0.41, 0)
		leg.add_child(lm); body.add_child(leg); legs.append(leg)
		var arm := Node3D.new(); arm.position = Vector3(0.36 * side, 1.58, 0)
		var am := MeshInstance3D.new()
		var ac := CapsuleMesh.new(); ac.radius = 0.08; ac.height = 0.7
		am.mesh = ac; am.material_override = coat; am.position = Vector3(0, -0.33, 0)
		arm.add_child(am); body.add_child(arm); arms.append(arm)
	held = MeshInstance3D.new()
	held.position = Vector3(0, -0.62, -0.08)
	held.rotation = Vector3(-PI * 0.5, 0, 0)
	arms[1].add_child(held)
	tag = Label3D.new()
	tag.text = nm
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 42
	tag.pixel_size = 0.006
	tag.outline_size = 10
	tag.modulate = jacket.lightened(0.35)
	tag.position = Vector3(0, 2.25, 0)
	add_child(tag)

func net_update(d: PackedFloat32Array, equipped: String) -> void:
	var p := Vector3(d[0], d[1], d[2])
	if not has_data: global_position = p
	has_data = true
	_target = p
	_yaw = d[3]
	dead = d[4] > 0.5
	crouching = d[5] > 0.5
	swimming = d[6] > 0.5
	underground = d[7] > 0.5
	hidden = d[8] > 0.5
	if equipped != _equipped:
		_equipped = equipped
		held.mesh = Pickup.mesh_for(equipped) if equipped != "" else null

func damage(amount: float, source: String = "") -> void:
	Net.damage_peer(peer_id, amount, source)

func _process(delta: float) -> void:
	if not has_data: return
	var before := global_position
	global_position = global_position.lerp(_target, minf(delta * 12.0, 1.0))
	if global_position.distance_to(_target) > 25.0: global_position = _target
	rotation.y = lerp_angle(rotation.y, _yaw, minf(delta * 12.0, 1.0))
	var v := Vector2(global_position.x - before.x, global_position.z - before.z).length() / maxf(delta, 0.001)
	_speed = lerpf(_speed, v, minf(delta * 8.0, 1.0))
	visible = not hidden
	# walking animation, lying down when dead
	_anim += delta * clampf(_speed, 0.0, 8.0) * 1.6
	var swing := sin(_anim) * clampf(_speed / 4.0, 0.0, 1.0) * 0.7
	legs[0].rotation.x = swing; legs[1].rotation.x = -swing
	arms[0].rotation.x = -swing * 0.8
	arms[1].rotation.x = -0.5 if _equipped != "" else swing * 0.8
	body.position.y = -0.35 if crouching else 0.0
	body.rotation.x = lerpf(body.rotation.x, -PI * 0.5 if dead else 0.0, minf(delta * 4.0, 1.0))
	if Game.world: tag.visible = global_position.distance_to(Game.player.global_position) < 120.0 if Game.player else true
