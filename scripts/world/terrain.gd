class_name Terrain
extends Node3D
## Island heightmap: snowy mountain ridge in the north, forests, a lake, two
## clearings and a beach in the south where the ship ran aground.

const SIZE := 2048.0
const RES := 512
const STEP := SIZE / RES
const HALF := SIZE * 0.5
const CHUNKS := 8
const SNOW_LINE := 235.0
const ISLAND_C := Vector2(0.0, -60.0)
const PEAK_POS := Vector2(-30.0, -440.0)
const RIDGE_A := Vector2(-400.0, -390.0)
const RIDGE_B := Vector2(470.0, -480.0)
const LAKE_POS := Vector2(-420.0, 170.0)
const LAKE_R := 105.0
const SHIP_X := 140.0

var heights := PackedFloat32Array()
var lake_y := 30.0
var flat_zones: Array = []   # [Vector2, radius, height]
var scar_zones: Array = []   # dirt patches: [Vector2, radius]
var clearings: Array = [Vector3(330, 250, 95), Vector3(-170, -40, 75)] # x, z, radius
var n_hills := FastNoiseLite.new()
var n_detail := FastNoiseLite.new()
var n_ridge := FastNoiseLite.new()
var n_coast := FastNoiseLite.new()
var n_forest := FastNoiseLite.new()
var height_tex: ImageTexture
var mask_tex: ImageTexture
var mask_img: Image
var material: ShaderMaterial
var ship_pos := Vector3.ZERO
var peak_world := Vector3.ZERO
var temple_pos := Vector3.ZERO
var plane_pos := Vector3.ZERO
var camp_pos := Vector3.ZERO
var cave_pos := Vector3.ZERO
var cabin_pos := Vector3.ZERO
var ship_beach := Vector3.ZERO
var hangar_pos := Vector3.ZERO

func setup(seed_v: int) -> void:
	for nz in [n_hills, n_detail, n_ridge, n_coast, n_forest]:
		nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n_hills.seed = seed_v; n_hills.frequency = 0.0023; n_hills.fractal_octaves = 4
	n_detail.seed = seed_v + 1; n_detail.frequency = 0.03; n_detail.fractal_octaves = 3
	n_ridge.seed = seed_v + 2; n_ridge.frequency = 0.0045; n_ridge.fractal_octaves = 5
	n_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	n_coast.seed = seed_v + 3; n_coast.frequency = 0.004; n_coast.fractal_octaves = 3
	n_forest.seed = seed_v + 4; n_forest.frequency = 0.006; n_forest.fractal_octaves = 3

static func seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)

func coast_radius(p: Vector2) -> float:
	var c := p - ISLAND_C
	var ang := atan2(c.y, c.x)
	return 850.0 + n_coast.get_noise_2d(cos(ang) * 260.0, sin(ang) * 260.0) * 170.0

func base_height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var dist := p.distance_to(ISLAND_C)
	var s := (coast_radius(p) - dist) / 170.0
	var hills := (n_hills.get_noise_2d(x, z) * 0.5 + 0.5)
	hills = hills * hills * 46.0
	var h: float
	if s < 0.0:
		h = 0.5 + maxf(s, -1.0) * 30.0
	else:
		var inland := smoothstep(0.0, 1.0, minf(s, 1.0))
		h = 0.5 + minf(s, 1.0) * 5.0 + (hills + 8.0) * inland + maxf(s - 1.0, 0.0) * 6.0
	h += n_detail.get_noise_2d(x, z) * 1.2 * clampf(s * 4.0, 0.0, 1.0)
	# mountain ridge
	var md := seg_dist(p, RIDGE_A, RIDGE_B)
	var t := clampf(1.0 - md / 560.0, 0.0, 1.0)
	var ridge := n_ridge.get_noise_2d(x, z) * 0.5 + 0.5
	var mh := 250.0 * pow(t, 2.1) + ridge * 130.0 * t * t
	var dp := p.distance_to(PEAK_POS)
	var pk := clampf(1.0 - dp / 340.0, 0.0, 1.0)
	mh += 190.0 * pk * pk * pk
	h += mh
	return h

func full_height(x: float, z: float) -> float:
	var h := base_height(x, z)
	var p := Vector2(x, z)
	# lake bowl
	var ld := p.distance_to(LAKE_POS)
	if ld < LAKE_R * 1.4:
		var bowl := lake_y - 7.0 + 8.5 * pow(ld / LAKE_R, 2.0)
		var w := smoothstep(LAKE_R * 1.4, LAKE_R * 0.7, ld)
		h = lerpf(h, minf(h, bowl), w)
	for c in clearings:
		var cd := p.distance_to(Vector2(c.x, c.y))
		if cd < c.z:
			var w2 := smoothstep(c.z, c.z * 0.3, cd) * 0.75
			h = lerpf(h, base_height(c.x, c.y), w2)
	for fz in flat_zones:
		var fd: float = p.distance_to(fz[0])
		if fd < fz[1]:
			var w3 := smoothstep(fz[1], fz[1] * 0.45, fd)
			h = lerpf(h, fz[2], w3)
	return h

func add_flat_zone(pos: Vector2, radius: float, offset: float = 0.0) -> float:
	var h := full_height(pos.x, pos.y) + offset
	flat_zones.append([pos, radius, h])
	return h

func generate(seed_v: int) -> void:
	setup(seed_v)
	# lake level: lowest point on the rim, minus a margin
	var rim := 1e9
	for i in 48:
		var a := TAU * i / 48.0
		rim = minf(rim, base_height(LAKE_POS.x + cos(a) * LAKE_R * 1.15, LAKE_POS.y + sin(a) * LAKE_R * 1.15))
	lake_y = rim - 1.2
	# ship: walk south along SHIP_X until we reach the waterline
	var z := 300.0
	while z < 1100.0 and base_height(SHIP_X, z) > -1.2: z += 2.0
	ship_pos = Vector3(SHIP_X, 0.0, z)
	var beach_z := z - 30.0
	add_flat_zone(Vector2(SHIP_X - 10, beach_z - 10), 45.0)
	peak_world = Vector3(PEAK_POS.x, base_height(PEAK_POS.x, PEAK_POS.y), PEAK_POS.y)
	# find true peak nearby
	for i in 400:
		var a := float(i) * 2.39996
		var r := sqrt(float(i)) * 8.0
		var px := PEAK_POS.x + cos(a) * r; var pz := PEAK_POS.y + sin(a) * r
		var ph := base_height(px, pz)
		if ph > peak_world.y: peak_world = Vector3(px, ph, pz)
	ship_beach = Vector3(SHIP_X - 10, 0, beach_z - 10)
	_plan_landmarks()
	_build_heights()
	ship_beach.y = get_height(ship_beach.x, ship_beach.z)

func _plan_landmarks() -> void:
	var tp := Vector2(610.0, -420.0)
	temple_pos = Vector3(tp.x, add_flat_zone(tp, 46.0, 1.0), tp.y)
	var pp := Vector2(560.0, 160.0)
	plane_pos = Vector3(pp.x, add_flat_zone(pp, 26.0), pp.y)
	scar_zones.append([pp, 34.0])
	for i in 6:
		scar_zones.append([pp + Vector2(-18.0, -14.0) * (i + 1), 14.0 - i])
	var cp := Vector2(-610.0, -130.0)
	camp_pos = Vector3(cp.x, add_flat_zone(cp, 34.0), cp.y)
	scar_zones.append([cp, 22.0])
	# cave: walk up the south face of the mountain until we are high enough
	var cz := -120.0
	var cx := -150.0
	while cz > -520.0 and base_height(cx, cz) < 135.0: cz -= 2.0
	var cv := Vector2(cx, cz + 4.0)
	cave_pos = Vector3(cv.x, add_flat_zone(cv, 13.0), cv.y)
	var hz := -150.0
	while hz > -560.0 and base_height(90.0, hz) < 175.0: hz -= 2.0
	var hv := Vector2(90.0, hz + 10.0)
	hangar_pos = Vector3(hv.x, add_flat_zone(hv, 26.0), hv.y)
	var kb := Vector2(-440.0, 36.0)
	cabin_pos = Vector3(kb.x, add_flat_zone(kb, 16.0, 0.3), kb.y)

func register_landmark_zones(zones: Array) -> void:
	for zz in zones:
		flat_zones.append(zz)

func _build_heights() -> void:
	var n := RES + 1
	heights.resize(n * n)
	for j in n:
		var z := -HALF + j * STEP
		for i in n:
			heights[j * n + i] = full_height(-HALF + i * STEP, z)

func rebuild() -> void:
	_build_heights()

func get_height(x: float, z: float) -> float:
	var gx := clampf((x + HALF) / STEP, 0.0, RES - 0.001)
	var gz := clampf((z + HALF) / STEP, 0.0, RES - 0.001)
	var ix := int(gx); var iz := int(gz)
	var fx := gx - ix; var fz := gz - iz
	var n := RES + 1
	var a := heights[iz * n + ix]; var b := heights[iz * n + ix + 1]
	var c := heights[(iz + 1) * n + ix]; var d := heights[(iz + 1) * n + ix + 1]
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fz)

func get_normal(x: float, z: float) -> Vector3:
	var e := STEP
	var hl := get_height(x - e, z); var hr := get_height(x + e, z)
	var hd := get_height(x, z - e); var hu := get_height(x, z + e)
	return Vector3(hl - hr, 2.0 * e, hd - hu).normalized()

func is_lake(x: float, z: float) -> bool:
	return Vector2(x, z).distance_to(LAKE_POS) < LAKE_R * 1.3 and get_height(x, z) < lake_y

func water_level_at(x: float, z: float) -> float:
	if Vector2(x, z).distance_to(LAKE_POS) < LAKE_R * 1.5: return lake_y
	return 0.0

func forest_density(x: float, z: float) -> float:
	var f := n_forest.get_noise_2d(x, z) * 0.5 + 0.5
	f = smoothstep(0.3, 0.62, f)
	var p := Vector2(x, z)
	for c in clearings:
		var cd := p.distance_to(Vector2(c.x, c.y))
		f *= smoothstep(c.z * 0.75, c.z * 1.15, cd)
	for fz in flat_zones:
		var fd: float = p.distance_to(fz[0])
		f *= smoothstep(fz[1] * 1.0, fz[1] * 1.7, fd)
	var ld := p.distance_to(LAKE_POS)
	f *= smoothstep(LAKE_R * 1.0, LAKE_R * 1.35, ld)
	return f

func build_visuals(parent: Node3D) -> void:
	var n := RES + 1
	# normals for whole grid
	var normals := PackedVector3Array(); normals.resize(n * n)
	for j in n:
		for i in n:
			var l := heights[j * n + maxi(i - 1, 0)]; var r := heights[j * n + mini(i + 1, RES)]
			var d := heights[maxi(j - 1, 0) * n + i]; var u := heights[mini(j + 1, RES) * n + i]
			normals[j * n + i] = Vector3(l - r, 2.0 * STEP, d - u).normalized()
	material = ShaderMaterial.new()
	material.shader = load("res://shaders/terrain.gdshader")
	material.set_shader_parameter("noise_tex", Mk.noise_tex)
	material.set_shader_parameter("albedo_arr", load("res://assets/textures/terrain_albedo.jpg"))
	material.set_shader_parameter("normal_arr", load("res://assets/textures/terrain_normal.jpg"))
	_build_mask()
	material.set_shader_parameter("mask_tex", mask_tex)
	material.set_shader_parameter("lake_y", lake_y)
	material.set_shader_parameter("lake_pos", LAKE_POS)
	material.set_shader_parameter("lake_r", LAKE_R)
	var cq := RES / CHUNKS
	for cj in CHUNKS:
		for ci in CHUNKS:
			var verts := PackedVector3Array(); var norms := PackedVector3Array(); var ind := PackedInt32Array()
			var w := cq + 1
			verts.resize(w * w); norms.resize(w * w)
			for j in w:
				for i in w:
					var gi := ci * cq + i; var gj := cj * cq + j
					verts[j * w + i] = Vector3(-HALF + gi * STEP, heights[gj * n + gi], -HALF + gj * STEP)
					norms[j * w + i] = normals[gj * n + gi]
			ind.resize(cq * cq * 6)
			var k := 0
			for j in cq:
				for i in cq:
					var a := j * w + i
					ind[k] = a; ind[k + 1] = a + 1; ind[k + 2] = a + w
					ind[k + 3] = a + 1; ind[k + 4] = a + w + 1; ind[k + 5] = a + w
					k += 6
			var arr := []; arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = verts; arr[Mesh.ARRAY_NORMAL] = norms; arr[Mesh.ARRAY_INDEX] = ind
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			mesh.surface_set_material(0, material)
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			parent.add_child(mi)
	# collision
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	body.set_meta("surface", "ground")
	var cs := CollisionShape3D.new()
	var shape := HeightMapShape3D.new()
	shape.map_width = n; shape.map_depth = n
	shape.map_data = heights
	cs.shape = shape
	cs.scale = Vector3(STEP, 1.0, STEP)
	body.add_child(cs)
	parent.add_child(body)
	# height texture for water/grass shaders
	var img := Image.create_from_data(n, n, false, Image.FORMAT_RF, heights.to_byte_array())
	height_tex = ImageTexture.create_from_image(img)

func _build_mask() -> void:
	var mres := 256
	mask_img = Image.create(mres, mres, false, Image.FORMAT_RGBA8)
	for j in mres:
		for i in mres:
			var x := -HALF + (i + 0.5) / mres * SIZE
			var z := -HALF + (j + 0.5) / mres * SIZE
			var h := get_height(x, z)
			var f := forest_density(x, z) * (1.0 - smoothstep(SNOW_LINE - 90.0, SNOW_LINE - 20.0, h))
			var scar := 0.0
			for sz in scar_zones:
				var sd: float = Vector2(x, z).distance_to(sz[0])
				scar = maxf(scar, 1.0 - smoothstep(sz[1] * 0.4, sz[1], sd))
			var grass := clampf((1.0 - f * 0.75) * (1.0 - scar), 0.0, 1.0) * (0.45 + 0.55 * (n_detail.get_noise_2d(x * 0.3, z * 0.3) * 0.5 + 0.5)) * smoothstep(3.5, 7.0, h)
			mask_img.set_pixel(i, j, Color(f, scar, grass, 1.0))
	mask_tex = ImageTexture.create_from_image(mask_img)
