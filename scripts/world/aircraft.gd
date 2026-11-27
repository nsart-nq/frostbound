class_name Aircraft
extends Node3D
## Old single-engine bush plane: visuals + a simple arcade flight model.

signal exited

var mesh_root: Node3D
var prop: Node3D
var cam: Camera3D
var speed := 0.0
var throttle := 0.0
var flying := false
var pilot: Node = null
var on_ground := true
var _yaw := 0.0
var _pitch := 0.0
var _roll := 0.0
var engine: AudioStreamPlayer
var auto_pilot := false   # used by the ending cinematic

static func build_mesh() -> Node3D:
	var root := Node3D.new()
	var mb := Mk.MB.new()
	var yel := Color(0.85, 0.65, 0.12)
	var red := Color(0.6, 0.12, 0.1)
	var dark := Color(0.12, 0.12, 0.13)
	# fuselage along -z (nose)
	mb.cyl(Vector3(0, 1.6, -3.4), Vector3(0, 1.65, -1.2), 0.62, 0.78, 12, yel, yel)
	mb.cyl(Vector3(0, 1.65, -1.2), Vector3(0, 1.7, 1.5), 0.78, 0.6, 12, yel, yel, false)
	mb.cyl(Vector3(0, 1.7, 1.5), Vector3(0, 1.95, 5.6), 0.6, 0.16, 12, yel, yel)
	mb.cyl(Vector3(0, 1.62, -3.45), Vector3(0, 1.62, -3.75), 0.5, 0.3, 12, dark, dark)
	mb.cyl(Vector3(0, 1.3, -2.0), Vector3(0, 1.4, 3.0), 0.66, 0.4, 12, red, red, false) # belly stripe
	# cockpit windows
	mb.box(Vector3(0, 2.25, -1.25), Vector3(1.3, 0.55, 0.9), Color(0.1, 0.15, 0.2), Basis(Vector3.RIGHT, -0.35))
	mb.box(Vector3(0.75, 1.95, -0.4), Vector3(0.05, 0.55, 1.2), Color(0.1, 0.15, 0.2))
	mb.box(Vector3(-0.75, 1.95, -0.4), Vector3(0.05, 0.55, 1.2), Color(0.1, 0.15, 0.2))
	# high wing
	mb.box(Vector3(0, 2.55, -0.6), Vector3(14.6, 0.18, 1.8), yel)
	mb.box(Vector3(6.9, 2.56, -0.6), Vector3(0.8, 0.2, 1.82), red)
	mb.box(Vector3(-6.9, 2.56, -0.6), Vector3(0.8, 0.2, 1.82), red)
	for s in [-1.0, 1.0]:
		mb.cyl(Vector3(s * 0.6, 1.2, -0.6), Vector3(s * 3.2, 2.5, -0.6), 0.04, 0.04, 5, dark)
		mb.cyl(Vector3(s * 0.6, 1.2, -0.2), Vector3(s * 3.2, 2.5, -0.1), 0.04, 0.04, 5, dark)
	# tail
	mb.box(Vector3(0, 2.0, 5.2), Vector3(4.6, 0.1, 1.1), yel)
	mb.box(Vector3(0, 2.8, 5.3), Vector3(0.1, 1.7, 1.2), yel, Basis(Vector3.RIGHT, -0.25))
	mb.box(Vector3(0, 3.0, 5.45), Vector3(0.12, 0.5, 0.9), red, Basis(Vector3.RIGHT, -0.25))
	# landing gear with tundra tires
	for s in [-1.0, 1.0]:
		mb.cyl(Vector3(s * 0.5, 1.15, -1.5), Vector3(s * 1.3, 0.45, -1.6), 0.05, 0.05, 5, dark)
		mb.cyl(Vector3(s * 1.15, 0.45, -1.6), Vector3(s * 1.55, 0.45, -1.6), 0.45, 0.45, 12, dark.lightened(0.05))
	mb.cyl(Vector3(-0.08, 0.18, 5.3), Vector3(0.08, 0.18, 5.3), 0.15, 0.15, 8, dark)
	var mi := MeshInstance3D.new()
	mi.mesh = mb.commit(null, Mk.vc_mat(0.45, 0.25))
	root.add_child(mi)
	var prop_n := Node3D.new(); prop_n.name = "Prop"
	prop_n.position = Vector3(0, 1.62, -3.8)
	var pm := Mk.MB.new()
	pm.box(Vector3(0, 0, 0), Vector3(0.18, 2.3, 0.04), dark)
	pm.cyl(Vector3(0, 0, -0.05), Vector3(0, 0, -0.35), 0.16, 0.02, 8, Color(0.7, 0.7, 0.7))
	var pmi := MeshInstance3D.new(); pmi.mesh = pm.commit(null, Mk.vc_mat(0.4, 0.5))
	prop_n.add_child(pmi)
	root.add_child(prop_n)
	return root

func _ready() -> void:
	mesh_root = build_mesh()
	add_child(mesh_root)
	prop = mesh_root.get_node("Prop")
	cam = Camera3D.new(); cam.far = 4000.0; cam.fov = 70.0
	add_child(cam)
	cam.position = Vector3(0, 4.5, 14.0)
	cam.rotation.x = -0.15
	engine = AudioStreamPlayer.new()
	engine.stream = Sfx.ambience["wind"]
	add_child(engine)
	var body := StaticBody3D.new()
	body.set_meta("kind", "aircraft")
	var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = Vector3(3, 2.5, 9)
	cs.shape = sh; cs.position = Vector3(0, 1.4, 1); body.add_child(cs)
	add_child(body)
	_yaw = rotation.y

func enter(p: Node) -> void:
	pilot = p
	flying = true
	cam.current = true
	engine.play()
	Game.toast(L.t("flight_help"), "info")

func leave() -> void:
	flying = false
	cam.current = false
	engine.stop()
	emit_signal("exited")

func _physics_process(delta: float) -> void:
	if prop: prop.rotate_z(delta * (8.0 + throttle * 60.0) * (1.0 if flying or auto_pilot else 0.0))
	if not flying and not auto_pilot: return
	var t := Game.world.terrain as Terrain
	if auto_pilot:
		throttle = 1.0
	else:
		if Input.is_action_pressed("sprint"): throttle = minf(throttle + delta * 0.4, 1.0)
		if Input.is_action_pressed("crouch"): throttle = maxf(throttle - delta * 0.4, 0.0)
	var target_speed := throttle * 62.0
	speed = move_toward(speed, target_speed, delta * (6.0 if target_speed > speed else 3.0))
	var lift := smoothstep(22.0, 34.0, speed)
	var pin := 0.0; var rin := 0.0
	if not auto_pilot:
		pin = Input.get_axis("move_forward", "move_back")
		rin = Input.get_axis("move_right", "move_left")
	else:
		pin = -0.25 if global_position.y < t.get_height(global_position.x, global_position.z) + 120.0 else 0.0
	_pitch = clampf(_pitch + pin * delta * 0.9 * lift, -0.6, 0.7)
	_roll = lerpf(_roll, rin * 0.7, delta * 2.0)
	_yaw += _roll * delta * 0.8 * lift + (rin * delta * 0.6 * (1.0 - lift))
	if on_ground: _pitch = maxf(_pitch, 0.0) * lift
	rotation = Vector3(_pitch, _yaw, _roll)
	var fwd := -global_transform.basis.z
	var vel := fwd * speed
	vel.y += (lift - 1.0) * 9.0
	global_position += vel * delta
	var gh := t.get_height(global_position.x, global_position.z)
	on_ground = global_position.y <= gh + 0.05
	if on_ground:
		global_position.y = gh
		if speed > 45.0 and _pitch < -0.1:
			Game.toast(L.t("crash"), "warn")
			speed = 0.0; throttle = 0.0
	engine.pitch_scale = 0.6 + throttle * 1.2
	engine.volume_db = -10.0 + throttle * 8.0
	cam.position = Vector3(0, 4.5, 14.0)
	if not auto_pilot and Input.is_action_just_pressed("interact") and speed < 3.0:
		leave()
