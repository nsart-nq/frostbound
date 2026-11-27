class_name SkyEnv
extends Node3D
## Day/night cycle, sun & moon light, weather (clear, cloudy, rain, storm,
## snow at altitude), fog and post-processing.

var env: Environment
var world_env: WorldEnvironment
var sun: DirectionalLight3D
var sky_mat: ShaderMaterial
var rain: GPUParticles3D
var snow: GPUParticles3D
var weather := "clear"          # clear, cloudy, rain, storm
var weather_timer := 240.0
var cloud_cover := 0.3
var rain_amount := 0.0
var wind := 0.6
var lightning_t := 0.0
var wet := 0.0
var _target_cloud := 0.3
var _target_rain := 0.0
var _target_wind := 0.6
var cam: Camera3D
var hi_fx := false

func _ready() -> void:
	RenderingServer.global_shader_parameter_set("g_snow_line", Terrain.SNOW_LINE)
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	var ct := NoiseTexture2D.new()
	ct.width = 512; ct.height = 512; ct.seamless = true
	var cn := FastNoiseLite.new(); cn.frequency = 0.012; cn.fractal_octaves = 5
	ct.noise = cn
	sky_mat.set_shader_parameter("cloud_tex", ct)
	var n3 := NoiseTexture3D.new()
	n3.width = 64; n3.height = 64; n3.depth = 64; n3.seamless = true
	var cn3 := FastNoiseLite.new(); cn3.noise_type = FastNoiseLite.TYPE_CELLULAR; cn3.frequency = 0.06
	cn3.fractal_type = FastNoiseLite.FRACTAL_FBM; cn3.fractal_octaves = 3
	cn3.cellular_return_type = FastNoiseLite.RETURN_DISTANCE; cn3.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	n3.noise = cn3
	n3.invert = true
	sky_mat.set_shader_parameter("cloud_noise", n3)
	sky_mat.set_shader_parameter("volumetric", Game.quality >= 1)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_REALTIME
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 8.0
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_strength = 1.1
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 1.05
	env.fog_aerial_perspective = 0.55
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.7, 0.8)
	env.fog_density = 0.0011
	env.fog_sky_affect = 0.35
	env.fog_aerial_perspective = 0.4
	env.fog_height = 60.0
	env.fog_height_density = 0.004
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.18
	hi_fx = RenderingServer.get_current_rendering_method() == "forward_plus"
	if hi_fx:
		env.ssao_enabled = true
		env.ssao_radius = 1.0
		env.ssao_intensity = 0.9
		env.ssao_power = 1.6
		env.ssao_detail = 0.6
		env.ssil_enabled = Game.quality >= 2
		env.ssil_intensity = 0.8
		env.volumetric_fog_enabled = Game.quality >= 1
		env.volumetric_fog_density = 0.006
		env.volumetric_fog_albedo = Color(0.85, 0.9, 1.0)
		env.volumetric_fog_anisotropy = 0.65
		env.volumetric_fog_length = 180.0
		env.volumetric_fog_detail_spread = 2.0
		env.volumetric_fog_ambient_inject = 0.4
		env.volumetric_fog_sky_affect = 0.0
		env.fog_density = 0.0005
		env.sdfgi_enabled = false
	env.adjustment_color_correction = load("res://assets/textures/grade_lut.png")
	world_env = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 220.0
	sun.directional_shadow_split_1 = 0.06
	sun.directional_shadow_split_2 = 0.2
	sun.directional_shadow_split_3 = 0.5
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.5
	sun.light_angular_distance = 0.5
	add_child(sun)
	_make_precip()
	var rays := MeshInstance3D.new()
	var qm := QuadMesh.new(); qm.size = Vector2(1, 1)
	rays.mesh = qm
	var rm := ShaderMaterial.new(); rm.shader = load("res://shaders/godrays.gdshader")
	rm.render_priority = 120
	rays.material_override = rm
	rays.custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))
	rays.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rays)

func _make_precip() -> void:
	rain = GPUParticles3D.new()
	rain.amount = 5000
	rain.lifetime = 1.2
	rain.visibility_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(30, 1, 30)
	pm.direction = Vector3(0.1, -1, 0.05)
	pm.spread = 3.0
	pm.initial_velocity_min = 22.0; pm.initial_velocity_max = 26.0
	pm.gravity = Vector3(0, -10, 0)
	rain.process_material = pm
	var qm := QuadMesh.new(); qm.size = Vector2(0.015, 0.6)
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.75, 0.8, 0.9, 0.35)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	qm.material = rm
	rain.draw_pass_1 = qm
	rain.emitting = false
	add_child(rain)
	snow = GPUParticles3D.new()
	snow.amount = 4000
	snow.lifetime = 6.0
	snow.visibility_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
	var sm := ParticleProcessMaterial.new()
	sm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	sm.emission_box_extents = Vector3(28, 2, 28)
	sm.direction = Vector3(0.3, -1, 0.1)
	sm.spread = 25.0
	sm.initial_velocity_min = 1.5; sm.initial_velocity_max = 3.0
	sm.gravity = Vector3(1.2, -1.6, 0.4)
	sm.turbulence_enabled = true
	sm.turbulence_noise_strength = 2.0
	sm.turbulence_influence_min = 0.05
	sm.turbulence_influence_max = 0.15
	snow.process_material = sm
	var sq := QuadMesh.new(); sq.size = Vector2(0.06, 0.06)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(1, 1, 1, 0.9)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sq.material = smat
	snow.draw_pass_1 = sq
	snow.emitting = false
	add_child(snow)

func set_weather(w: String) -> void:
	weather = w
	match w:
		"clear": _target_cloud = 0.18; _target_rain = 0.0; _target_wind = 0.45
		"cloudy": _target_cloud = 0.6; _target_rain = 0.0; _target_wind = 0.8
		"rain": _target_cloud = 0.85; _target_rain = 0.7; _target_wind = 1.1
		"storm": _target_cloud = 0.97; _target_rain = 1.0; _target_wind = 1.8

func _process(delta: float) -> void:
	var gdelta := delta * Game.time_scale_factor()
	weather_timer -= gdelta
	if weather_timer <= 0.0 and not Game.weather_locked:
		weather_timer = randf_range(200.0, 520.0)
		var r := randf()
		if r < 0.42: set_weather("clear")
		elif r < 0.72: set_weather("cloudy")
		elif r < 0.92: set_weather("rain")
		else: set_weather("storm")
	cloud_cover = move_toward(cloud_cover, _target_cloud, delta * 0.02)
	rain_amount = move_toward(rain_amount, _target_rain, delta * 0.05)
	wind = move_toward(wind, _target_wind, delta * 0.1)
	var tod: float = Game.time_of_day  # hours 0..24
	# Sun position for ~61°N in late summer: low sun, long golden hours (sunrise ~5:30, sunset ~20:30)
	var lat := deg_to_rad(61.0); var dec := deg_to_rad(12.0)
	var ha := (tod - 13.0) / 24.0 * TAU
	var el := asin(sin(lat) * sin(dec) + cos(lat) * cos(dec) * cos(ha))
	var az := atan2(sin(ha), cos(ha) * sin(lat) - tan(dec) * cos(lat))  # 0 = south, + = west
	var sun_dir := Vector3(-sin(az) * cos(el), sin(el), cos(az) * cos(el)).normalized()
	var moon_dir := Vector3(-sun_dir.x, maxf(-sun_dir.y, 0.0) * 0.9 + 0.25, -sun_dir.z).normalized()
	var daylight := smoothstep(-0.12, 0.18, sun_dir.y)
	var sunset := clampf(1.0 - absf(sun_dir.y) / 0.28, 0.0, 1.0) * smoothstep(-0.2, 0.02, sun_dir.y)
	var storm := clampf((cloud_cover - 0.6) / 0.4, 0.0, 1.0)
	var cam_y := 0.0
	if cam: cam_y = cam.global_position.y
	var light_dir := sun_dir if sun_dir.y > -0.05 else moon_dir
	sun.look_at_from_position(Vector3.ZERO, -light_dir, Vector3.UP if absf(light_dir.y) < 0.99 else Vector3.FORWARD)
	if sun_dir.y > -0.05:
		var warm := Color(1.0, 0.62, 0.35).lerp(Color(1.0, 0.96, 0.9), smoothstep(0.0, 0.35, sun_dir.y))
		sun.light_color = warm
		sun.light_energy = smoothstep(-0.05, 0.15, sun_dir.y) * 1.75 * (1.0 - storm * 0.65)
	else:
		sun.light_color = Color(0.55, 0.65, 0.95)
		sun.light_energy = 0.55 * smoothstep(0.0, 0.3, moon_dir.y) * (1.0 - storm * 0.8)
	sun.shadow_opacity = 1.0 - storm * 0.5
	sky_mat.set_shader_parameter("sun_dir", sun_dir)
	RenderingServer.global_shader_parameter_set("g_sun_dir", sun_dir)
	var sc := Color(1.0, 0.62, 0.32).lerp(Color(1.0, 0.92, 0.75), smoothstep(0.0, 0.4, sun_dir.y))
	RenderingServer.global_shader_parameter_set("g_sun_color", Vector3(sc.r, sc.g, sc.b))
	var ray_amt := smoothstep(-0.05, 0.08, sun_dir.y) * (1.0 - storm * 0.8) * (0.7 + cloud_cover * 0.5 + sunset * 0.6)
	if Game.world and Game.world.underground: ray_amt = 0.0
	RenderingServer.global_shader_parameter_set("g_rays", ray_amt)
	sky_mat.set_shader_parameter("moon_dir", moon_dir)
	sky_mat.set_shader_parameter("daylight", daylight)
	sky_mat.set_shader_parameter("sunset", sunset)
	sky_mat.set_shader_parameter("clouds", cloud_cover)
	sky_mat.set_shader_parameter("storm", storm)
	# lightning flashes during storms
	if weather == "storm" and randf() < delta * 0.06:
		lightning_t = 0.25
		Game.emit_signal("thunder")
	lightning_t = maxf(lightning_t - delta, 0.0)
	var flash := 0.0
	if lightning_t > 0.0: flash = 3.0 * (sin(lightning_t * 60.0) * 0.5 + 0.5)
	if daylight > 0.35:
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_sky_contribution = lerpf(0.6, 0.85, smoothstep(0.1, 0.5, sun_dir.y))
		env.ambient_light_color = Color(0.55, 0.6, 0.72).lerp(Color(0.75, 0.62, 0.58), sunset)
		env.ambient_light_energy = (0.95 + sunset * 0.25) * (1.0 - storm * 0.3) + flash
	else:
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.2, 0.25, 0.4).lerp(Color(0.62, 0.6, 0.68), daylight / 0.35)
		env.ambient_light_energy = 1.4 + flash
	var fog_day := Color(0.58, 0.68, 0.82).lerp(Color(0.92, 0.66, 0.46), sunset * 0.7)
	var fog_col := Color(0.05, 0.07, 0.12).lerp(fog_day, daylight).lerp(Color(0.35, 0.37, 0.4) * (0.2 + daylight), storm * 0.7)
	env.fog_light_color = fog_col
	var alt_snow := smoothstep(Terrain.SNOW_LINE - 20.0, Terrain.SNOW_LINE + 80.0, cam_y)
	env.fog_density = 0.0011 + cloud_cover * 0.0006 + rain_amount * 0.0022 + alt_snow * 0.0006 * (0.3 + cloud_cover)
	env.fog_sun_scatter = 0.35 * daylight * (1.0 - storm)
	env.fog_height = 40.0
	env.fog_height_density = 0.003
	env.tonemap_exposure = lerpf(1.5, 0.9, daylight)
	if hi_fx:
		sun.light_energy *= 0.8
		env.tonemap_exposure *= 0.82
		env.fog_density *= 0.55
		env.volumetric_fog_density = 0.0006 + cloud_cover * 0.0012 + rain_amount * 0.012 + alt_snow * 0.008 + (1.0 - daylight) * 0.002
		env.volumetric_fog_albedo = fog_col.lerp(Color(0.9, 0.92, 0.95), 0.4)
		env.volumetric_fog_emission = Color(0, 0, 0)
	if Game.world and Game.world.underground:
		sun.light_energy = 0.0
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.32, 0.3, 0.28) if Game.player and Game.player.global_position.z < Landmarks.UNDER.z - 74.0 else Color(0.16, 0.17, 0.21)
		env.ambient_light_energy = 0.8
		env.fog_light_color = Color(0.02, 0.02, 0.03)
		env.fog_density = 0.012
		env.fog_height_density = 0.0
		if hi_fx:
			env.volumetric_fog_density = 0.02
			env.volumetric_fog_albedo = Color(0.3, 0.3, 0.32)
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.0, 0.0, 0.0)
		env.tonemap_exposure = 1.1
	else:
		env.background_mode = Environment.BG_SKY
	RenderingServer.global_shader_parameter_set("g_wind", wind)
	wet = move_toward(wet, 1.0 if rain_amount > 0.2 else 0.0, delta * (0.02 if rain_amount > 0.2 else 0.006))
	RenderingServer.global_shader_parameter_set("g_wet", wet * 0.8)
	if cam:
		var p := cam.global_position
		var snowing := cam_y > Terrain.SNOW_LINE - 40.0
		rain.global_position = p + Vector3(0, 14, 0)
		snow.global_position = p + Vector3(0, 10, 0)
		rain.emitting = rain_amount > 0.1 and not snowing and not Game.player_indoors
		rain.amount_ratio = clampf(rain_amount, 0.1, 1.0)
		snow.emitting = (snowing or (Game.time_of_day < 4.0 and cloud_cover > 0.7)) and not Game.player_indoors
		snow.amount_ratio = clampf(0.25 + rain_amount * 0.75 + alt_snow * 0.4, 0.1, 1.0)
	Game.daylight = daylight
	Game.raining = rain_amount > 0.25
	Game.wind = wind
