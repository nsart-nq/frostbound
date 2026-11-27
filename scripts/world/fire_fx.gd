class_name FireFx
extends Node3D
## Flickering fire: flame particles, embers, smoke, warm light and crackle.

var light: OmniLight3D
var flames: GPUParticles3D
var embers: GPUParticles3D
var smoke: GPUParticles3D
var sound: AudioStreamPlayer3D
var lit := false
var size := 1.0
var _t := 0.0

func _ready() -> void:
	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.22)
	light.omni_range = 11.0
	light.shadow_enabled = true
	light.position = Vector3(0, 0.8, 0)
	add_child(light)
	flames = _particles(48, 0.7, Color(1.0, 0.6, 0.15), Vector2(0.5, 0.5), Vector3(0, 1.6, 0), 0.25, true)
	embers = _particles(24, 1.6, Color(1.0, 0.5, 0.1), Vector2(0.05, 0.05), Vector3(0, 2.5, 0), 0.3, true)
	smoke = _particles(18, 5.0, Color(0.25, 0.25, 0.25, 0.35), Vector2(1.2, 1.2), Vector3(0.2, 1.2, 0), 0.2, false)
	set_lit(false)

func _particles(n: int, life: float, col: Color, sz: Vector2, vel: Vector3, spread_r: float, additive: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = n; p.lifetime = life
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = spread_r
	pm.direction = Vector3(0, 1, 0); pm.spread = 15.0
	pm.initial_velocity_min = vel.length() * 0.6; pm.initial_velocity_max = vel.length() * 1.2
	pm.gravity = Vector3(vel.x * 0.3, 0.5, 0)
	var c := Curve.new(); c.add_point(Vector2(0, 0.6)); c.add_point(Vector2(0.3, 1.0)); c.add_point(Vector2(1, 0.0))
	var ct := CurveTexture.new(); ct.curve = c
	pm.scale_curve = ct
	var g := Gradient.new()
	g.set_color(0, Color(col.r, col.g, col.b, 0.0))
	g.add_point(0.15, col)
	g.set_color(g.get_point_count() - 1, Color(col.r * 0.6, col.g * 0.3, col.b * 0.2, 0.0))
	var gt := GradientTexture1D.new(); gt.gradient = g
	pm.color_ramp = gt
	p.process_material = pm
	var q := QuadMesh.new(); q.size = sz
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = Landmarks._soft_tex()
	q.material = m
	p.draw_pass_1 = q
	p.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 12, 8))
	add_child(p)
	return p

func set_lit(v: bool, s: float = -1.0) -> void:
	lit = v
	if s > 0.0: size = s
	flames.emitting = v; embers.emitting = v; smoke.emitting = v
	scale = Vector3.ONE * size
	if v and sound == null:
		sound = AudioStreamPlayer3D.new()
		sound.stream = Sfx.ambience["fire"]
		sound.max_distance = 22.0; sound.unit_size = 3.0; sound.volume_db = -2.0
		add_child(sound); sound.play()
	elif not v and sound:
		sound.queue_free(); sound = null
	light.visible = v

func _process(delta: float) -> void:
	if not lit: return
	_t += delta
	light.light_energy = 2.2 + sin(_t * 13.0) * 0.25 + sin(_t * 7.3) * 0.2 + randf() * 0.15
	light.position = Vector3(sin(_t * 5.0) * 0.05, 0.8 + sin(_t * 9.0) * 0.04, cos(_t * 6.0) * 0.05)
