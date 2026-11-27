extends Node
## Procedural mesh + material factory. Everything in the game is built from code,
## so there are no external model files to manage.

var _mat_cache := {}
var nature_shader: Shader
var noise_tex: NoiseTexture2D
var normal_tex: NoiseTexture2D

class MB:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()

	func vert(p: Vector3, nn: Vector3, col: Color, t: Vector2 = Vector2.INF) -> int:
		v.append(p); n.append(nn); c.append(col)
		if t == Vector2.INF:
			# default: box mapping in object space (meters)
			var an := nn.abs()
			if an.x >= an.y and an.x >= an.z: t = Vector2(p.z, -p.y)
			elif an.y >= an.z: t = Vector2(p.x, p.z)
			else: t = Vector2(p.x, -p.y)
		uv.append(t)
		return v.size() - 1

	func tri(a: int, b: int, cc: int) -> void:
		# Godot treats clockwise triangles as front faces; our builders emit CCW.
		idx.append(a); idx.append(cc); idx.append(b)

	func quad(a: int, b: int, cc: int, d: int) -> void:
		tri(a, b, cc); tri(a, cc, d)

	## flat-shaded triangle
	func ftri(a: Vector3, b: Vector3, cc: Vector3, col: Color) -> void:
		var nn := (b - a).cross(cc - a).normalized()
		var i := vert(a, nn, col); vert(b, nn, col); vert(cc, nn, col)
		tri(i, i + 1, i + 2)

	func fquad(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, col: Color) -> void:
		ftri(a, b, cc, col); ftri(a, cc, d, col)

	func box(center: Vector3, size: Vector3, col: Color, basis: Basis = Basis()) -> void:
		var h := size * 0.5
		var p := [Vector3(-h.x,-h.y,-h.z), Vector3(h.x,-h.y,-h.z), Vector3(h.x,h.y,-h.z), Vector3(-h.x,h.y,-h.z),
			Vector3(-h.x,-h.y,h.z), Vector3(h.x,-h.y,h.z), Vector3(h.x,h.y,h.z), Vector3(-h.x,h.y,h.z)]
		for i in 8: p[i] = center + basis * p[i]
		fquad(p[4], p[5], p[6], p[7], col) # +z
		fquad(p[1], p[0], p[3], p[2], col) # -z
		fquad(p[5], p[1], p[2], p[6], col) # +x
		fquad(p[0], p[4], p[7], p[3], col) # -x
		fquad(p[7], p[6], p[2], p[3], col.lightened(0.04)) # +y
		fquad(p[0], p[1], p[5], p[4], col.darkened(0.1)) # -y

	## smooth cylinder / cone along an arbitrary axis
	func cyl(a: Vector3, b: Vector3, ra: float, rb: float, seg: int, col: Color, col_b: Color = Color(-1,0,0), caps: bool = true) -> void:
		if col_b.r < 0: col_b = col
		var ax := (b - a).normalized()
		var side := ax.cross(Vector3.UP if absf(ax.y) < 0.95 else Vector3.RIGHT).normalized()
		var fwd := ax.cross(side).normalized()
		var base := v.size()
		var L := a.distance_to(b)
		var wraps := maxf(1.0, roundf(TAU * maxf(ra, rb) * 1.2))
		for i in seg + 1:
			var ang := TAU * float(i) / seg
			var dir := side * cos(ang) + fwd * sin(ang)
			var nn := (dir + ax * (ra - rb) / maxf(L, 0.001)).normalized()
			var u := float(i) / seg * wraps
			vert(a + dir * ra, nn, col, Vector2(u, 0.0))
			vert(b + dir * rb, nn, col_b, Vector2(u, L))
		for i in seg:
			var k := base + i * 2
			quad(k, k + 2, k + 3, k + 1)
		if caps:
			var ca := vert(a, -ax, col, Vector2(0.5, 0.5)); var cb := vert(b, ax, col_b, Vector2(0.5, 0.5))
			for i in seg:
				var k := base + i * 2
				var a0 := TAU * float(i) / seg; var a1 := TAU * float(i + 1) / seg
				var ia := vert(v[k], -ax, col, Vector2(0.5 + cos(a0) * 0.48, 0.5 + sin(a0) * 0.48))
				var ia2 := vert(v[k + 2], -ax, col, Vector2(0.5 + cos(a1) * 0.48, 0.5 + sin(a1) * 0.48))
				tri(ca, ia2, ia)
				var ib := vert(v[k + 1], ax, col_b, Vector2(0.5 + cos(a0) * 0.48, 0.5 + sin(a0) * 0.48))
				var ib2 := vert(v[k + 3], ax, col_b, Vector2(0.5 + cos(a1) * 0.48, 0.5 + sin(a1) * 0.48))
				tri(cb, ib, ib2)

	## displaced icosphere-like blob (lat/long sphere)
	func blob(center: Vector3, radius: Vector3, col: Color, rings: int, segs: int, noise: FastNoiseLite, amp: float, col_var: float = 0.08) -> void:
		var base := v.size()
		for r in rings + 1:
			var phi := PI * float(r) / rings
			for s in segs + 1:
				var th := TAU * float(s) / segs
				var dir := Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
				var dn := 1.0
				if noise: dn += noise.get_noise_3dv(dir * 2.0 + center) * amp
				var p := center + dir * radius * dn
				var cc := col
				if noise: cc = col.darkened(clampf(-noise.get_noise_3dv(dir * 5.0 + center) * col_var * 4.0, 0.0, 0.3))
				vert(p, dir, cc, Vector2(float(s) / segs * 3.0, float(r) / rings * 1.5))
		for r in rings:
			for s in segs:
				var a := base + r * (segs + 1) + s
				var b := a + segs + 1
				quad(a, a + 1, b + 1, b)

	func commit(mesh: ArrayMesh = null, mat: Material = null, tangents: bool = false) -> ArrayMesh:
		if mesh == null: mesh = ArrayMesh.new()
		if v.size() == 0: return mesh
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_INDEX] = idx
		if tangents:
			var st := SurfaceTool.new()
			st.create_from_arrays(arr)
			st.generate_tangents()
			arr = st.commit_to_arrays()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		if mat: mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
		return mesh

func _ready() -> void:
	nature_shader = load("res://shaders/nature.gdshader")
	noise_tex = NoiseTexture2D.new()
	noise_tex.width = 512; noise_tex.height = 512; noise_tex.seamless = true
	var fn := FastNoiseLite.new(); fn.frequency = 0.008; fn.fractal_octaves = 5
	noise_tex.noise = fn
	normal_tex = NoiseTexture2D.new()
	normal_tex.width = 512; normal_tex.height = 512; normal_tex.seamless = true
	normal_tex.as_normal_map = true; normal_tex.bump_strength = 6.0
	var fn2 := FastNoiseLite.new(); fn2.frequency = 0.03; fn2.fractal_octaves = 4
	normal_tex.noise = fn2

## Vertex-colored standard material (props, tools)
func vc_mat(rough: float = 0.8, metal: float = 0.0, emission: Color = Color.BLACK) -> StandardMaterial3D:
	var key := "vc_%s_%s_%s" % [rough, metal, emission]
	if _mat_cache.has(key): return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = rough
	m.metallic = metal
	if emission != Color.BLACK:
		m.emission_enabled = true
		m.emission = emission
	_mat_cache[key] = m
	return m

## Photo-textured material (CC0 textures in assets/textures). Vertex colour tints it (white = neutral).
func tex_mat(name: String, uv_scale: float = 1.0, rough: float = 0.85, metal: float = 0.0, snow: bool = true, boost: float = 1.0) -> ShaderMaterial:
	var key := "t_%s_%s_%s_%s_%s_%s" % [name, uv_scale, rough, metal, snow, boost]
	if _mat_cache.has(key): return _mat_cache[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/prop.gdshader")
	m.set_shader_parameter("albedo_tex", load("res://assets/textures/%s_albedo.jpg" % name))
	var nt := "res://assets/textures/%s_normal.jpg" % name
	if ResourceLoader.exists(nt):
		m.set_shader_parameter("normal_tex", load(nt))
		m.set_shader_parameter("use_normal", true)
	m.set_shader_parameter("uv_scale", uv_scale)
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("metal", metal)
	m.set_shader_parameter("snow_amount", 1.0 if snow else 0.0)
	m.set_shader_parameter("tint_boost", boost)
	_mat_cache[key] = m
	return m

## Triplanar rock material (same CC0 photo rock as the cliffs) with moss and snow on top.
func rock_mat(moss: float = 0.6) -> ShaderMaterial:
	var key := "rock_%s" % moss
	if _mat_cache.has(key): return _mat_cache[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/rock.gdshader")
	m.set_shader_parameter("albedo_arr", load("res://assets/textures/terrain_albedo.jpg"))
	m.set_shader_parameter("normal_arr", load("res://assets/textures/terrain_normal.jpg"))
	m.set_shader_parameter("moss", moss)
	_mat_cache[key] = m
	return m

func color_mat(col: Color, rough: float = 0.8, metal: float = 0.0) -> StandardMaterial3D:
	var key := "c_%s_%s_%s" % [col, rough, metal]
	if _mat_cache.has(key): return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col; m.roughness = rough; m.metallic = metal
	_mat_cache[key] = m
	return m

func glow_mat(col: Color, energy: float = 2.0) -> StandardMaterial3D:
	var key := "g_%s_%s" % [col, energy]
	if _mat_cache.has(key): return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_cache[key] = m
	return m

func nature_mat(sway: float, snow: float, rough: float = 0.85) -> ShaderMaterial:
	var key := "n_%s_%s_%s" % [sway, snow, rough]
	if _mat_cache.has(key): return _mat_cache[key]
	var m := ShaderMaterial.new()
	m.shader = nature_shader
	m.set_shader_parameter("sway", sway)
	m.set_shader_parameter("snow_amount", snow)
	m.set_shader_parameter("rough", rough)
	_mat_cache[key] = m
	return m

# ---------------------------------------------------------------- vegetation

func foliage_mat(tex: String, translucency: float = 0.55, sway: float = 1.0, flutter: float = 0.4, alpha_cut: float = 0.42, snow: float = 1.0) -> ShaderMaterial:
	var key := "f_%s_%s_%s_%s_%s_%s" % [tex, translucency, sway, flutter, alpha_cut, snow]
	if _mat_cache.has(key): return _mat_cache[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/foliage.gdshader")
	m.set_shader_parameter("albedo_tex", load("res://assets/textures/%s_albedo.png" % tex))
	m.set_shader_parameter("translucency", translucency)
	m.set_shader_parameter("sway", sway)
	m.set_shader_parameter("flutter", flutter)
	m.set_shader_parameter("alpha_cut", alpha_cut)
	m.set_shader_parameter("snow_amount", snow)
	var far := "res://assets/textures/%s_far_albedo.png" % tex
	if ResourceLoader.exists(far):
		m.set_shader_parameter("far_tex", load(far))
		m.set_shader_parameter("has_far", true)
	_mat_cache[key] = m
	return m

func bark_mat(tex: String, uv_scale: Vector2 = Vector2(1.0, 0.5), sway: float = 1.0) -> ShaderMaterial:
	var key := "b_%s_%s_%s" % [tex, uv_scale, sway]
	if _mat_cache.has(key): return _mat_cache[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/bark.gdshader")
	m.set_shader_parameter("albedo_tex", load("res://assets/textures/%s_albedo.jpg" % tex))
	m.set_shader_parameter("normal_tex", load("res://assets/textures/%s_normal.jpg" % tex))
	m.set_shader_parameter("uv_scale", uv_scale)
	m.set_shader_parameter("sway", sway)
	_mat_cache[key] = m
	return m

## A bent alpha card from `base` to `tip`, `side` gives the card's width direction.
## UV: u along the card (0 base .. 1 tip), v across (0..1). `rect` selects a sub-rect of the texture.
func card(mb: MB, base: Vector3, tip: Vector3, side: Vector3, w0: float, w1: float, lift: float, ao0: float, nrm: Vector3, rect: Rect2 = Rect2(0, 0, 1, 1), segs: int = 2, flip_v: bool = false, swap: bool = false) -> void:
	var prev_l := -1; var prev_r := -1
	for k in segs + 1:
		var t := float(k) / segs
		var p := base.lerp(tip, t) + Vector3(0, sin(t * PI) * lift, 0)
		var w := lerpf(w0, w1, t) * (0.6 + 0.4 * sin(minf(t * 1.3, 1.0) * PI * 0.5 + 0.6))
		var ao := lerpf(ao0, 1.0, t)
		var col := Color(ao, ao, ao, t)
		var u := rect.position.x + rect.size.x * t
		var v0 := rect.position.y; var v1 := rect.position.y + rect.size.y
		if flip_v: var tmp := v0; v0 = v1; v1 = tmp
		var ta := Vector2(u, v0); var tb := Vector2(u, v1)
		if swap:
			ta = Vector2(0.0, 1.0 - t); tb = Vector2(1.0, 1.0 - t)
		var il := vert_n(mb, p + side * w * 0.5, nrm, col, ta)
		var ir := vert_n(mb, p - side * w * 0.5, nrm, col, tb)
		if k > 0:
			mb.tri(prev_l, il, ir); mb.tri(prev_l, ir, prev_r)
		prev_l = il; prev_r = ir

func vert_n(mb: MB, p: Vector3, nrm: Vector3, col: Color, t: Vector2) -> int:
	return mb.vert(p, nrm, col, t)

func spruce(lod: int = 0, variant: int = 0) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = 101 + variant * 7
	var bark := MB.new()
	var nee := MB.new()
	var H := 11.0 + variant * 1.3
	var bark_col := Color(0.9, 0.88, 0.85)
	var up := Vector3.UP
	bark.cyl(Vector3(0, -0.6, 0), Vector3(0, H * 0.93, 0), 0.32, 0.05, 9 if lod == 0 else 5, bark_col, bark_col, false)
	var tiers := 17 if lod == 0 else 11
	var rot := rng.randf() * TAU
	for t in tiers:
		var f := float(t) / (tiers - 1)
		var y := 1.3 + pow(f, 0.9) * (H - 2.0)
		var r := lerpf(3.3, 0.55, pow(f, 0.8)) * rng.randf_range(0.85, 1.1)
		var nb := (8 - int(f * 4.0)) if lod == 0 else (6 - int(f * 2.0))
		rot += 2.39996
		for b in nb:
			var a := rot + TAU * float(b) / nb + rng.randf_range(-0.25, 0.25)
			var dir := Vector3(cos(a), 0, sin(a))
			var side := dir.cross(up).normalized()
			var rr := r * rng.randf_range(0.8, 1.1)
			var droop := lerpf(1.1, 0.35, f) * rng.randf_range(0.8, 1.2) * rr / 3.0 + 0.15
			var base := dir * 0.12 + Vector3(0, y, 0)
			var tip := dir * rr + Vector3(0, y - droop, 0)
			var nrm := (dir * 0.55 + up * 0.8).normalized()
			var ao := lerpf(0.45, 0.75, f)
			var roll := rng.randf_range(-0.35, 0.35)
			var s1 := side.rotated(dir, roll)
			card(nee, base, tip, s1, rr * (0.38 if lod == 0 else 0.6), rr * (0.62 if lod == 0 else 0.85), rr * 0.08, ao, nrm, Rect2(0, 0, 1, 1), 2 if lod == 0 else 1, rng.randf() < 0.5)
			if lod == 0:
				# second, steeper card for volume
				var s2 := side.rotated(dir, 1.15 + roll)
				card(nee, base + Vector3(0, -0.05, 0), tip + Vector3(0, -0.1, 0), s2, rr * 0.28, rr * 0.45, rr * 0.05, ao * 0.9, nrm, Rect2(0, 0, 1, 1), 2, rng.randf() < 0.5)
	# leader at the top: crossed vertical cards
	for k in 2:
		var sd := Vector3(cos(k * PI * 0.5 + rot), 0, sin(k * PI * 0.5 + rot))
		card(nee, Vector3(0, H - 2.4, 0), Vector3(0, H + 0.3, 0), sd, 1.0, 0.5, 0.0, 0.7, (up * 0.7 + sd.cross(up) * 0.3).normalized(), Rect2(0, 0, 1, 1), 1)
	var mesh := bark.commit(null, bark_mat("bark_spruce", Vector2(1.0, 0.45), 0.6), true)
	nee.commit(mesh, foliage_mat("spruce_branch", 0.45, 1.0, 0.25, 0.42))
	return mesh

func birch(lod: int = 0, variant: int = 0) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = 501 + variant * 13
	var bark := MB.new(); var leaf := MB.new()
	var H := 9.0 + variant
	var segs := 7 if lod == 0 else 4
	var y := -0.4
	var x := 0.0
	var pts: Array[Vector3] = []
	for i in 7:
		pts.append(Vector3(x, y, 0)); y += H * 0.13; x += rng.randf_range(-0.12, 0.12)
	for i in pts.size() - 1:
		var r0 := lerpf(0.2, 0.06, float(i) / pts.size()); var r1 := lerpf(0.2, 0.06, float(i + 1) / pts.size())
		bark.cyl(pts[i], pts[i + 1], r0, r1, segs, Color(1, 1, 1), Color(1, 1, 1), false)
	var top := pts[pts.size() - 1]
	var crown_c := top + Vector3(0, -2.0, 0)
	var clusters := 16 if lod == 0 else 7
	for b in clusters:
		var a := rng.randf() * TAU
		var hgt := rng.randf_range(-3.2, 1.4)
		var rad := (1.0 - absf(hgt + 1.0) / 3.4) * 2.0 + 0.6
		var c := crown_c + Vector3(cos(a) * rad, hgt, sin(a) * rad)
		var start := Vector3(top.x * 0.5, c.y - 0.6, 0)
		if lod == 0 and b % 2 == 0:
			bark.cyl(start, c, 0.05, 0.02, 4, Color(1, 1, 1), Color(1, 1, 1), false)
		var out := (c - crown_c).normalized()
		var sz := rng.randf_range(1.6, 2.3)
		var nrm := (out * 0.7 + Vector3.UP * 0.5).normalized()
		for k in (2 if lod == 0 else 1):
			var sd := out.cross(Vector3.UP).normalized().rotated(out, k * PI * 0.5 + rng.randf_range(-0.3, 0.3))
			if sd.length() < 0.1: sd = Vector3.RIGHT
			# card grows from the branch (texture bottom = twig base) outwards and up
			var base := c - out * sz * 0.35 - Vector3(0, sz * 0.3, 0)
			var tip := c + out * sz * 0.4 + Vector3(0, sz * 0.55, 0)
			card(leaf, base, tip, sd, sz, sz, 0.1, 0.6, nrm, Rect2(0, 0, 1, 1), 1, false, true)
	var mesh := bark.commit(null, bark_mat("birch_bark", Vector2(1.0, 0.35), 0.5), true)
	leaf.commit(mesh, foliage_mat("birch_leaves", 0.7, 1.2, 0.8, 0.45, 0.6))
	return mesh

func dead_tree(variant: int = 0) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = 900 + variant
	var bark := MB.new()
	var col := Color(0.72, 0.7, 0.68)
	bark.cyl(Vector3(0, -0.5, 0), Vector3(0.2, 7.5, 0), 0.28, 0.05, 7, col, col, false)
	for i in 9:
		var y := rng.randf_range(2.0, 7.0)
		var a := rng.randf() * TAU
		var l := rng.randf_range(0.8, 2.2) * (1.2 - y / 8.0)
		bark.cyl(Vector3(0.1, y, 0), Vector3(cos(a) * l, y + l * 0.5, sin(a) * l), 0.07, 0.02, 4, col, col, false)
	return bark.commit(null, bark_mat("bark_spruce", Vector2(1.0, 0.45), 0.2), true)

func rock(variant: int = 0, lod: int = 0) -> ArrayMesh:
	var mb := MB.new()
	var nz := FastNoiseLite.new(); nz.seed = 33 + variant; nz.frequency = 0.6; nz.fractal_octaves = 3
	var col := Color(0.55, 0.54, 0.52).lerp(Color(0.47, 0.46, 0.43), float(variant % 3) / 2.0)
	mb.blob(Vector3(0, 0.15, 0), Vector3(1.0, 0.62, 0.85), Color(1, 1, 1), 8 if lod == 0 else 4, 12 if lod == 0 else 6, nz, 0.42, 0.0)
	return mb.commit(null, rock_mat(0.7))

func bush(variant: int = 0, berries: bool = false) -> ArrayMesh:
	## low shrub (blueberry / willow scrub) from leaf cards
	var rng := RandomNumberGenerator.new(); rng.seed = 77 + variant
	var mb := MB.new()
	for i in 9:
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		var sz := rng.randf_range(0.9, 1.3)
		var base := d * rng.randf_range(0.0, 0.25)
		var tip := d * sz * 0.45 + Vector3(0, sz * 0.95, 0)
		var side := d.cross(Vector3.UP).normalized()
		var nrm := (d * 0.5 + Vector3.UP * 0.8).normalized()
		card(mb, base, tip, side, sz * 0.9, sz * 1.1, 0.05, 0.55, nrm, Rect2(0, 0, 1, 1), 1, false, true)
	var m := mb.commit(null, foliage_mat("birch_leaves", 0.6, 0.8, 0.9, 0.45, 0.8))
	if berries:
		var bm := MB.new()
		for i in 22:
			var a2 := rng.randf() * TAU; var r := rng.randf_range(0.25, 0.6)
			bm.blob(Vector3(cos(a2) * r, rng.randf_range(0.35, 0.85), sin(a2) * r), Vector3.ONE * 0.05, Color(0.25, 0.3, 0.6) if variant % 2 == 0 else Color(0.6, 0.06, 0.12), 3, 4, null, 0.0)
		bm.commit(m, vc_mat(0.35))
	return m

var _fern_rects: Array = []
func fern() -> ArrayMesh:
	if _fern_rects.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://assets/textures/fern_rects.json"))
		var sz: Array = d.size
		for r in d.rects:
			if r[3] > 400: _fern_rects.append(Rect2(r[0] / sz[0], r[1] / sz[1], r[2] / sz[0], r[3] / sz[1]))
	var rng := RandomNumberGenerator.new(); rng.seed = 12
	var mb := MB.new()
	var n := 9
	for i in n:
		var a := TAU * i / n + rng.randf_range(-0.2, 0.2)
		var d := Vector3(cos(a), 0, sin(a))
		var L := rng.randf_range(0.7, 1.05)
		var r: Rect2 = _fern_rects[rng.randi() % _fern_rects.size()]
		# frond texture is vertical (base at bottom): map u along frond -> texture y (bottom->top)
		var base := Vector3(0, 0.05, 0) + d * 0.05
		var tip := d * L * 0.85 + Vector3(0, L * 0.25, 0)
		var side := d.cross(Vector3.UP).normalized()
		var prev_l := -1; var prev_r := -1
		for k in 4:
			var t := float(k) / 3.0
			var p := base.lerp(tip, t) + Vector3(0, sin(t * PI) * L * 0.35, 0)
			var w := L * 0.32 * (0.5 + 0.5 * sin(t * PI * 0.9 + 0.2))
			var vtex := r.position.y + r.size.y * (1.0 - t)
			var col := Color(0.9, 0.95, 0.9, t)
			var nrm := (Vector3.UP * 0.8 + d * 0.4).normalized()
			var il := mb.vert(p + side * w * 0.5, nrm, col, Vector2(r.position.x, vtex))
			var ir := mb.vert(p - side * w * 0.5, nrm, col, Vector2(r.position.x + r.size.x, vtex))
			if k > 0:
				mb.tri(prev_l, il, ir); mb.tri(prev_l, ir, prev_r)
			prev_l = il; prev_r = ir
	return mb.commit(null, foliage_mat("fern", 0.6, 1.5, 0.8, 0.4, 0.5))

func fireweed() -> ArrayMesh:
	## Alaska's iconic pink wildflower: tall stalks with a spike of blossoms
	var rng := RandomNumberGenerator.new(); rng.seed = 41
	var mb := MB.new()
	var fl := MB.new()
	for i in 7:
		var base := Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35))
		var h := rng.randf_range(0.7, 1.25)
		var top := base + Vector3(rng.randf_range(-0.08, 0.08), h, rng.randf_range(-0.08, 0.08))
		mb.cyl(base, top, 0.012, 0.008, 4, Color(0.25, 0.35, 0.12, 0.3), Color(0.35, 0.3, 0.15, 1.0), false)
		for k in 4:
			var t := 0.25 + k * 0.15
			var lp := base.lerp(top, t)
			var a := rng.randf() * TAU
			mb.ftri(lp, lp + Vector3(cos(a) * 0.16, 0.05, sin(a) * 0.16), lp + Vector3(cos(a + 0.4) * 0.1, 0.09, sin(a + 0.4) * 0.1), Color(0.22, 0.36, 0.12, 0.7))
		for k in 7:
			var t2 := 0.62 + k * 0.055
			var bp := base.lerp(top, t2)
			var a2 := rng.randf() * TAU
			var r := 0.05 * (1.0 - (t2 - 0.62) * 1.6) + 0.015
			var pink := Color(0.85, 0.28, 0.55).lerp(Color(0.72, 0.2, 0.5), rng.randf())
			fl.blob(bp + Vector3(cos(a2) * r, 0, sin(a2) * r), Vector3.ONE * (0.03 + r * 0.25), pink, 2, 4, null, 0.0)
	var m := mb.commit(null, nature_mat(1.6, 0.0, 0.8))
	fl.commit(m, nature_mat(1.6, 0.0, 0.6))
	return m

func fallen_log(variant: int = 0) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = 300 + variant
	var mb := MB.new()
	var L := rng.randf_range(5.0, 8.0)
	var bark := Color(0.30, 0.24, 0.18)
	mb.cyl(Vector3(-L * 0.5, 0.25, 0), Vector3(L * 0.5, 0.22, 0.2), 0.3, 0.22, 8, bark, bark.darkened(0.1), true)
	for i in 3:
		var x := rng.randf_range(-L * 0.4, L * 0.4)
		mb.cyl(Vector3(x, 0.35, 0), Vector3(x + rng.randf_range(-0.4, 0.4), 1.0, rng.randf_range(-0.6, 0.6)), 0.05, 0.02, 4, bark)
	var nz := FastNoiseLite.new(); nz.frequency = 2.0
	for i in 5:
		var x2 := rng.randf_range(-L * 0.45, L * 0.45)
		mb.blob(Vector3(x2, 0.48, 0.05), Vector3(rng.randf_range(0.3, 0.7), 0.08, 0.22), Color(0.22, 0.34, 0.1), 3, 6, nz, 0.3)
	return mb.commit(null, nature_mat(0.0, 1.0, 0.95))

func stump() -> ArrayMesh:
	var mb := MB.new()
	mb.cyl(Vector3(0, -0.2, 0), Vector3(0, 0.45, 0), 0.38, 0.32, 8, Color(0.3, 0.23, 0.17), Color(0.32, 0.25, 0.18), false)
	mb.cyl(Vector3(0, 0.44, 0), Vector3(0, 0.46, 0), 0.31, 0.31, 8, Color(0.62, 0.5, 0.34), Color(0.62, 0.5, 0.34), true)
	return mb.commit(null, nature_mat(0.0, 1.0, 0.9))

func bird() -> ArrayMesh:
	var mb := MB.new()
	var c := Color(0.85, 0.86, 0.88)
	mb.ftri(Vector3(0, 0, -0.25), Vector3(0.05, 0, 0.2), Vector3(-0.05, 0, 0.2), c)
	mb.ftri(Vector3(0, 0, -0.05), Vector3(0.6, 0.08, 0.05), Vector3(0, 0, 0.1), c)
	mb.ftri(Vector3(0, 0, -0.05), Vector3(0, 0, 0.1), Vector3(-0.6, 0.08, 0.05), c)
	return mb.commit(null, nature_mat(0.0, 0.0, 0.8))

var _grass_rects: Array = []
func grass_clump() -> ArrayMesh:
	## three crossed alpha cards with photo grass tufts (Poly Haven grass_medium_01)
	if _grass_rects.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://assets/textures/grass_rects.json"))
		var sz: Array = d.size
		for r in d.rects:
			if r[2] < 420 and r[3] >= 100:
				_grass_rects.append(Rect2(r[0] / sz[0], r[1] / sz[1], r[2] / sz[0], r[3] / sz[1]))
	var mb := MB.new()
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	for i in 3:
		var a := PI * i / 3.0 + rng.randf_range(-0.2, 0.2)
		var r: Rect2 = _grass_rects[i % _grass_rects.size()]
		var aspect := (r.size.x * 1024.0) / (r.size.y * 307.0)
		var w := 1.0 * aspect * 0.5
		var d := Vector3(cos(a), 0, sin(a)) * w
		var shade := Color(1, 1, 1, 1)
		var o := Vector3(rng.randf_range(-0.1, 0.1), 0, rng.randf_range(-0.1, 0.1))
		var i0 := mb.vert(o - d, Vector3.UP, Color(0.7, 0.7, 0.7, 0), Vector2(r.position.x, r.end.y))
		var i1 := mb.vert(o + d, Vector3.UP, Color(0.7, 0.7, 0.7, 0), Vector2(r.end.x, r.end.y))
		var i2 := mb.vert(o + d + Vector3(0, 1.0, 0), Vector3.UP, shade, Vector2(r.end.x, r.position.y))
		var i3 := mb.vert(o - d + Vector3(0, 1.0, 0), Vector3.UP, shade, Vector2(r.position.x, r.position.y))
		mb.tri(i0, i1, i2); mb.tri(i0, i2, i3)
	return mb.commit()

# ---------------------------------------------------------------- tools & items

## Extrude a star-shaped 2D outline (XY) with per-point half thickness in Z.
func extrude(mb: MB, pts: Array, th: Array, col: Color, edge_col: Color = Color(-1, 0, 0)) -> void:
	var n := pts.size()
	var c := Vector2.ZERO
	for p in pts: c += p
	c /= n
	var cth := 0.0
	for t in th: cth = maxf(cth, t)
	for side in [1.0, -1.0]:
		var cen := Vector3(c.x, c.y, cth * side)
		for i in n:
			var a: Vector2 = pts[i]; var b: Vector2 = pts[(i + 1) % n]
			var pa := Vector3(a.x, a.y, th[i] * side); var pb := Vector3(b.x, b.y, th[(i + 1) % n] * side)
			if side > 0: mb.ftri(cen, pa, pb, col)
			else: mb.ftri(cen, pb, pa, col)
	for i in n:
		var a2: Vector2 = pts[i]; var b2: Vector2 = pts[(i + 1) % n]
		var ec := edge_col if edge_col.r >= 0.0 and th[i] < 0.006 and th[(i + 1) % n] < 0.006 else col
		mb.fquad(Vector3(a2.x, a2.y, th[i]), Vector3(a2.x, a2.y, -th[i]), Vector3(b2.x, b2.y, -th[(i + 1) % n]), Vector3(b2.x, b2.y, th[(i + 1) % n]), ec)

func axe() -> ArrayMesh:
	var mb := MB.new()
	var wood := Color(1.0, 0.82, 0.62)
	var pts: Array[Vector3] = []
	for i in 7:
		var t := float(i) / 6.0
		pts.append(Vector3(sin(t * PI) * 0.012 - t * 0.01, -0.06 + t * 0.72, 0))
	for i in 6:
		mb.cyl(pts[i], pts[i + 1], lerpf(0.02, 0.016, float(i) / 6.0), lerpf(0.02, 0.016, float(i + 1) / 6.0), 8, wood, wood, false)
	var m := mb.commit(null, tex_mat("planks", 2.0, 0.6, 0.0, false, 1.4), true)
	var grip := MB.new()
	grip.cyl(Vector3(0, -0.07, 0), Vector3(0, 0.12, 0), 0.023, 0.022, 8, Color(0.12, 0.1, 0.09))
	grip.cyl(Vector3(0, -0.075, 0), Vector3(0, -0.06, 0), 0.026, 0.026, 8, Color(0.1, 0.08, 0.07))
	grip.commit(m, vc_mat(0.8))
	var hb := MB.new()
	var steel := Color(0.62, 0.63, 0.65)
	var outline := [Vector2(-0.045, 0.665), Vector2(-0.045, 0.545), Vector2(0.03, 0.55), Vector2(0.12, 0.49), Vector2(0.185, 0.465), Vector2(0.192, 0.565), Vector2(0.185, 0.70), Vector2(0.12, 0.685), Vector2(0.03, 0.655)]
	var thick := [0.024, 0.024, 0.02, 0.012, 0.003, 0.002, 0.003, 0.012, 0.02]
	extrude(hb, outline, thick, steel, Color(1.0, 1.0, 1.0))
	hb.commit(m, tex_mat("metal_plate", 6.0, 0.35, 0.75, false, 1.1), true)
	return m

func knife() -> ArrayMesh:
	var mb := MB.new()
	mb.cyl(Vector3(0, -0.01, 0), Vector3(0, 0.11, 0), 0.016, 0.014, 8, Color(0.55, 0.38, 0.25))
	var m := mb.commit(null, tex_mat("planks", 3.0, 0.6, 0.0, false, 1.0), true)
	var g := MB.new()
	for i in 4: g.cyl(Vector3(0, 0.01 + i * 0.025, 0), Vector3(0, 0.016 + i * 0.025, 0), 0.0175, 0.0175, 8, Color(0.2, 0.16, 0.12))
	g.box(Vector3(0, 0.115, 0), Vector3(0.045, 0.01, 0.024), Color(0.35, 0.35, 0.36))
	g.commit(m, vc_mat(0.6, 0.5))
	var b := MB.new()
	var outline := [Vector2(-0.012, 0.12), Vector2(0.014, 0.12), Vector2(0.016, 0.2), Vector2(0.008, 0.27), Vector2(-0.006, 0.30), Vector2(-0.012, 0.22)]
	var th := [0.0035, 0.001, 0.001, 0.0008, 0.0005, 0.0035]
	extrude(b, outline, th, Color(0.75, 0.77, 0.8), Color(1.0, 1.0, 1.0))
	b.commit(m, tex_mat("metal_plate", 8.0, 0.25, 0.85, false, 1.2), true)
	return m

func arm() -> ArrayMesh:
	## sleeve + glove, pointing along -Z, unit length (scaled at runtime)
	var mb := MB.new()
	var jacket := Color(0.62, 0.24, 0.13)
	mb.cyl(Vector3(0, 0, -0.08), Vector3(0, 0, -1.0), 0.045, 0.06, 10, jacket.darkened(0.1), jacket)
	mb.cyl(Vector3(0, 0, -0.06), Vector3(0, 0, -0.13), 0.05, 0.05, 10, jacket.darkened(0.3), jacket.darkened(0.3))
	var m := mb.commit(null, tex_mat("fabric", 8.0, 0.95, 0.0, false, 1.3), true)
	var g := MB.new()
	g.blob(Vector3(0, 0, -0.02), Vector3(0.042, 0.035, 0.06), Color(0.24, 0.2, 0.16), 4, 7, null, 0.0)
	g.commit(m, vc_mat(0.8))
	return m

func flint() -> ArrayMesh:
	var mb := MB.new()
	var nz := FastNoiseLite.new(); nz.frequency = 3.0
	mb.blob(Vector3.ZERO, Vector3(0.045, 0.03, 0.035), Color(0.22, 0.22, 0.25), 4, 6, nz, 0.3)
	mb.box(Vector3(0.0, 0.0, 0.08), Vector3(0.02, 0.012, 0.09), Color(0.35, 0.35, 0.37))
	return mb.commit(null, vc_mat(0.5, 0.4))

func spear() -> ArrayMesh:
	var mb := MB.new()
	mb.cyl(Vector3(0, -0.8, 0), Vector3(0, 0.95, 0), 0.02, 0.016, 6, Color(0.5, 0.38, 0.22))
	mb.cyl(Vector3(0, 0.95, 0), Vector3(0, 1.15, 0), 0.02, 0.0, 6, Color(0.62, 0.5, 0.3))
	mb.cyl(Vector3(0, 0.82, 0), Vector3(0, 0.95, 0), 0.024, 0.024, 6, Color(0.55, 0.45, 0.32))
	return mb.commit(null, vc_mat(0.8))

func bow() -> ArrayMesh:
	var mb := MB.new()
	var col := Color(0.45, 0.3, 0.16)
	var prev := Vector3(0, -0.6, 0.12)
	for i in 1:
		pass
	var pts: Array[Vector3] = []
	for i in 9:
		var t := float(i) / 8.0
		var y := lerpf(-0.6, 0.6, t)
		pts.append(Vector3(0, y, 0.12 * (1.0 - pow(2.0 * t - 1.0, 2.0)) - 0.0))
	for i in pts.size() - 1:
		mb.cyl(pts[i], pts[i + 1], 0.016, 0.016, 5, col, col, false)
	mb.cyl(pts[0], pts[pts.size() - 1], 0.003, 0.003, 3, Color(0.85, 0.82, 0.7), Color(0.85, 0.82, 0.7), false)
	var _p = prev
	return mb.commit(null, vc_mat(0.7))

func torch() -> ArrayMesh:
	var mb := MB.new()
	mb.cyl(Vector3(0, -0.15, 0), Vector3(0, 0.38, 0), 0.02, 0.025, 6, Color(0.4, 0.28, 0.16))
	mb.cyl(Vector3(0, 0.3, 0), Vector3(0, 0.42, 0), 0.04, 0.035, 6, Color(0.25, 0.2, 0.15))
	return mb.commit(null, vc_mat(0.9))

func rifle() -> ArrayMesh:
	var mb := MB.new()
	var wood := Color(0.33, 0.2, 0.11)
	var metal := Color(0.13, 0.13, 0.14)
	mb.box(Vector3(0, -0.02, 0.1), Vector3(0.05, 0.09, 0.42), wood)       # stock
	mb.box(Vector3(0, -0.07, 0.26), Vector3(0.045, 0.08, 0.14), wood)     # butt
	mb.box(Vector3(0, 0.02, -0.15), Vector3(0.04, 0.05, 0.3), metal)      # receiver
	var m := mb.commit(null, vc_mat(0.7))
	var mm := MB.new()
	mm.cyl(Vector3(0, 0.03, -0.3), Vector3(0, 0.03, -0.95), 0.012, 0.01, 8, metal)
	mm.cyl(Vector3(0, 0.1, -0.05), Vector3(0, 0.1, -0.32), 0.022, 0.022, 10, Color(0.06, 0.06, 0.07)) # scope
	mm.cyl(Vector3(0, 0.1, -0.32), Vector3(0, 0.1, -0.36), 0.027, 0.027, 10, Color(0.06, 0.06, 0.07))
	mm.box(Vector3(0, 0.065, -0.18), Vector3(0.02, 0.03, 0.03), metal)
	mm.box(Vector3(0.03, 0.03, -0.05), Vector3(0.03, 0.01, 0.01), metal)
	mm.commit(m, vc_mat(0.35, 0.8))
	return m

func log_mesh(length: float = 4.0, radius: float = 0.22) -> ArrayMesh:
	var mb := MB.new()
	mb.cyl(Vector3(0, 0, -length * 0.5), Vector3(0, 0, length * 0.5), radius, radius * 0.92, 8, Color(0.30, 0.22, 0.15), Color(0.28, 0.2, 0.14), false)
	var m := mb.commit(null, vc_mat(0.9))
	var cap := MB.new()
	cap.cyl(Vector3(0, 0, -length * 0.5 - 0.005), Vector3(0, 0, -length * 0.5), radius * 0.97, radius * 0.97, 8, Color(0.75, 0.6, 0.4), Color(0.75, 0.6, 0.4), true)
	cap.cyl(Vector3(0, 0, length * 0.5), Vector3(0, 0, length * 0.5 + 0.005), radius * 0.9, radius * 0.9, 8, Color(0.75, 0.6, 0.4), Color(0.75, 0.6, 0.4), true)
	cap.commit(m, vc_mat(0.8))
	return m

func stick_mesh() -> ArrayMesh:
	var mb := MB.new()
	mb.cyl(Vector3(0, 0, -0.55), Vector3(0.03, 0, 0.55), 0.025, 0.018, 5, Color(0.42, 0.31, 0.2))
	mb.cyl(Vector3(0.01, 0, 0.1), Vector3(0.15, 0.02, 0.3), 0.012, 0.006, 4, Color(0.42, 0.31, 0.2))
	return mb.commit(null, vc_mat(0.9))

func stone_mesh() -> ArrayMesh:
	var mb := MB.new()
	var nz := FastNoiseLite.new(); nz.frequency = 2.0
	mb.blob(Vector3(0, 0.05, 0), Vector3(0.13, 0.08, 0.1), Color(0.45, 0.44, 0.42), 4, 7, nz, 0.3)
	return mb.commit(null, vc_mat(0.85))

func crate_mesh(col: Color = Color(0.4, 0.3, 0.18)) -> ArrayMesh:
	var mb := MB.new()
	var t := Color(col.r * 2.2, col.g * 2.2, col.b * 2.2)
	mb.box(Vector3(0, 0.3, 0), Vector3(0.9, 0.6, 0.6), t)
	for x in [-0.42, 0.42]:
		mb.box(Vector3(x, 0.3, 0), Vector3(0.07, 0.62, 0.62), t.darkened(0.3))
	mb.box(Vector3(0, 0.3, 0), Vector3(0.92, 0.08, 0.62), t.darkened(0.25))
	return mb.commit(null, tex_mat("planks", 1.6, 0.85, 0.0, true, 1.0), true)

func generic_item(col: Color, size: Vector3 = Vector3(0.2, 0.12, 0.15)) -> ArrayMesh:
	var mb := MB.new()
	mb.box(Vector3(0, size.y * 0.5, 0), size, col)
	return mb.commit(null, vc_mat(0.7))

func solar_panel_mesh() -> ArrayMesh:
	var mb := MB.new()
	mb.box(Vector3(0, 0.02, 0), Vector3(1.0, 0.04, 0.6), Color(0.7, 0.72, 0.75))
	var m := mb.commit(null, vc_mat(0.4, 0.7))
	var g := MB.new()
	for i in 6:
		for j in 3:
			g.box(Vector3(-0.42 + i * 0.168, 0.045, -0.2 + j * 0.2), Vector3(0.155, 0.01, 0.185), Color(0.05, 0.09, 0.2))
	g.commit(m, vc_mat(0.15, 0.6))
	return m
