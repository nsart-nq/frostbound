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
	var idx := PackedInt32Array()

	func vert(p: Vector3, nn: Vector3, col: Color) -> int:
		v.append(p); n.append(nn); c.append(col)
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
		for i in seg + 1:
			var ang := TAU * float(i) / seg
			var dir := side * cos(ang) + fwd * sin(ang)
			var nn := (dir + ax * (ra - rb) / maxf(a.distance_to(b), 0.001)).normalized()
			vert(a + dir * ra, nn, col)
			vert(b + dir * rb, nn, col_b)
		for i in seg:
			var k := base + i * 2
			quad(k, k + 2, k + 3, k + 1)
		if caps:
			var ca := vert(a, -ax, col); var cb := vert(b, ax, col_b)
			for i in seg:
				var k := base + i * 2
				var ia := vert(v[k], -ax, col); var ia2 := vert(v[k + 2], -ax, col)
				tri(ca, ia2, ia)
				var ib := vert(v[k + 1], ax, col_b); var ib2 := vert(v[k + 3], ax, col_b)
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
				vert(p, dir, cc)
		for r in rings:
			for s in segs:
				var a := base + r * (segs + 1) + s
				var b := a + segs + 1
				quad(a, a + 1, b + 1, b)

	func commit(mesh: ArrayMesh = null, mat: Material = null, smooth_normals: bool = false) -> ArrayMesh:
		if mesh == null: mesh = ArrayMesh.new()
		if v.size() == 0: return mesh
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_INDEX] = idx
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

func spruce(lod: int = 0, variant: int = 0) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = 101 + variant * 7
	var bark := MB.new()
	var nee := MB.new()
	var H := 11.0 + variant * 1.2
	var bark_col := Color(0.33, 0.25, 0.19)
	var dark := Color(0.07, 0.14, 0.08, 0.0)
	if lod == 0:
		bark.cyl(Vector3(0, -0.5, 0), Vector3(0, H * 0.9, 0), 0.30, 0.04, 7, bark_col, bark_col.lightened(0.1), false)
		var tiers := 15
		var rot := rng.randf() * TAU
		for t in tiers:
			var f := float(t) / (tiers - 1)
			var y := 1.6 + pow(f, 0.92) * (H - 2.0)
			var r := lerpf(3.1, 0.35, pow(f, 0.8)) * rng.randf_range(0.85, 1.1)
			var nb := 10 - int(f * 5.0)
			rot += 2.39996
			for b in nb:
				var a := rot + TAU * float(b) / nb + rng.randf_range(-0.25, 0.25)
				var dir := Vector3(cos(a), 0, sin(a))
				var side := Vector3(-dir.z, 0, dir.x)
				var rr := r * rng.randf_range(0.75, 1.1)
				var droop := lerpf(0.9, 0.3, f) * rng.randf_range(0.8, 1.2)
				var tipc := Color(0.20, 0.33, 0.17, 1.0).lerp(Color(0.27, 0.38, 0.17, 1.0), rng.randf())
				# frond: curved strip from trunk to tip, rising slightly then drooping
				var segs := 3
				var prev_l := Vector3(0, y, 0)
				var prev_r := Vector3(0, y, 0)
				var prev_c := dark
				for k in segs:
					var t1 := float(k + 1) / segs
					var p := dir * rr * t1 + Vector3(0, y + sin(t1 * PI * 0.6) * 0.25 - droop * t1 * t1, 0)
					var w := rr * 0.22 * (1.0 - t1 * 0.75) + 0.05
					var cl := p + side * w
					var cr := p - side * w
					var col := dark.lerp(tipc, t1); col.a = t1
					var up := (Vector3(0, 1, 0) + dir * 0.5).normalized()
					var i0 := nee.vert(prev_l, up, prev_c); var i1 := nee.vert(cl, up, col)
					var i2 := nee.vert(cr, up, col); var i3 := nee.vert(prev_r, up, prev_c)
					nee.tri(i0, i1, i2); nee.tri(i0, i2, i3)
					# needle tufts hanging off the edges for a ragged silhouette
					var hang := Vector3(0, -0.28 - rr * 0.05, 0)
					nee.ftri(cl, cl + hang + dir * 0.1 + side * 0.08, p + dir * 0.05, col.darkened(0.15))
					nee.ftri(cr, p + dir * 0.05, cr + hang + dir * 0.1 - side * 0.08, col.darkened(0.15))
					prev_l = cl; prev_r = cr; prev_c = col
				# tip
				var tip := dir * (rr + 0.35) + Vector3(0, y - droop - 0.1, 0)
				var it := nee.vert(tip, Vector3.UP, tipc)
				var il := nee.vert(prev_l, Vector3.UP, prev_c); var ir := nee.vert(prev_r, Vector3.UP, prev_c)
				nee.tri(il, it, ir)
		nee.cyl(Vector3(0, H - 1.8, 0), Vector3(0, H - 0.1, 0), 0.38, 0.0, 6, Color(0.12, 0.2, 0.12, 0.3), Color(0.22, 0.32, 0.17, 1), false)
	else:
		bark.cyl(Vector3(0, -0.5, 0), Vector3(0, 2.5, 0), 0.32, 0.25, 5, bark_col, bark_col, false)
		var cones := 5
		for k in cones:
			var f := float(k) / cones
			var y0 := 1.4 + f * (H - 2.2)
			var r := lerpf(3.0, 0.8, f)
			var y1 := y0 + (H - 1.5) / cones * 1.6
			var base := nee.v.size()
			var top := nee.vert(Vector3(0, y1, 0), Vector3.UP, Color(0.2, 0.32, 0.17, 1))
			var pts := 12
			for i in pts:
				var a := TAU * i / pts
				var rj := r * (1.0 if i % 2 == 0 else 0.72)
				var pp := Vector3(cos(a) * rj, y0 - (0.35 if i % 2 == 0 else 0.0), sin(a) * rj)
				nee.vert(pp, (Vector3(cos(a), 0.6, sin(a))).normalized(), Color(0.1, 0.18, 0.1, 0.5))
			for i in pts:
				nee.tri(top, base + 1 + (i + 1) % pts, base + 1 + i)
	var mesh := bark.commit(null, nature_mat(0.6, 0.0, 0.95))
	nee.commit(mesh, nature_mat(1.0, 1.0, 0.85))
	return mesh

func birch(lod: int = 0, variant: int = 0) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = 501 + variant * 13
	var bark := MB.new(); var leaf := MB.new()
	var H := 9.0 + variant
	var nz := FastNoiseLite.new(); nz.seed = variant; nz.frequency = 1.2
	var segs := 6 if lod == 0 else 4
	# trunk with black marks via vertex colors per segment
	var y := -0.4
	var x := 0.0
	var pts: Array[Vector3] = []
	for i in 7:
		pts.append(Vector3(x, y, 0)); y += H * 0.13; x += rng.randf_range(-0.12, 0.12)
	for i in pts.size() - 1:
		var col := Color(0.86, 0.85, 0.80) if rng.randf() > 0.3 else Color(0.2, 0.2, 0.2)
		var r0 := lerpf(0.2, 0.06, float(i) / pts.size()); var r1 := lerpf(0.2, 0.06, float(i + 1) / pts.size())
		bark.cyl(pts[i], pts[i + 1], r0, r1, segs, col, Color(0.88, 0.87, 0.82), false)
	var top := pts[pts.size() - 1]
	var blobs := 7 if lod == 0 else 3
	for b in blobs:
		var c := top + Vector3(rng.randf_range(-1.6, 1.6), rng.randf_range(-3.5, 0.6), rng.randf_range(-1.6, 1.6))
		var r := rng.randf_range(1.3, 2.1)
		var col := Color(0.30, 0.42, 0.12, 1.0).lerp(Color(0.55, 0.55, 0.15, 1.0), rng.randf() * 0.5)
		leaf.blob(c, Vector3(r, r * 0.85, r), col, 5 if lod == 0 else 3, 8 if lod == 0 else 5, nz, 0.35, 0.1)
		if lod == 0:
			bark.cyl(Vector3(top.x, c.y - 0.5, 0), c * Vector3(0.7, 1, 0.7) + Vector3(top.x * 0.3, 0, 0), 0.06, 0.02, 4, Color(0.8, 0.8, 0.75), Color(0.6, 0.6, 0.55), false)
	var mesh := bark.commit(null, nature_mat(0.4, 0.0, 0.8))
	leaf.commit(mesh, nature_mat(1.3, 0.6, 0.8))
	return mesh

func dead_tree(variant: int = 0) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = 900 + variant
	var bark := MB.new()
	var col := Color(0.36, 0.33, 0.30)
	bark.cyl(Vector3(0, -0.5, 0), Vector3(0.2, 7.5, 0), 0.28, 0.05, 6, col, col.lightened(0.1), false)
	for i in 9:
		var y := rng.randf_range(2.0, 7.0)
		var a := rng.randf() * TAU
		var l := rng.randf_range(0.8, 2.2) * (1.2 - y / 8.0)
		bark.cyl(Vector3(0.1, y, 0), Vector3(cos(a) * l, y + l * 0.5, sin(a) * l), 0.07, 0.02, 4, col, col, false)
	return bark.commit(null, nature_mat(0.2, 1.0, 0.95))

func rock(variant: int = 0, lod: int = 0) -> ArrayMesh:
	var mb := MB.new()
	var nz := FastNoiseLite.new(); nz.seed = 33 + variant; nz.frequency = 0.6; nz.fractal_octaves = 3
	var col := Color(0.55, 0.54, 0.52).lerp(Color(0.47, 0.46, 0.43), float(variant % 3) / 2.0)
	mb.blob(Vector3(0, 0.15, 0), Vector3(1.0, 0.62, 0.85), col, 7 if lod == 0 else 4, 11 if lod == 0 else 6, nz, 0.42, 0.12)
	return mb.commit(null, nature_mat(0.0, 1.0, 0.9))

func bush(variant: int = 0, berries: bool = false) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = 77 + variant
	var mb := MB.new()
	var nz := FastNoiseLite.new(); nz.seed = variant; nz.frequency = 1.5
	for i in 4:
		var c := Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(0.25, 0.55), rng.randf_range(-0.4, 0.4))
		mb.blob(c, Vector3(0.55, 0.45, 0.55) * rng.randf_range(0.8, 1.15), Color(0.2, 0.32, 0.12, 0.8), 4, 7, nz, 0.4)
	var m := mb.commit(null, nature_mat(0.8, 0.8, 0.85))
	if berries:
		var bm := MB.new()
		for i in 16:
			var a := rng.randf() * TAU; var r := rng.randf_range(0.45, 0.65)
			bm.blob(Vector3(cos(a) * r, rng.randf_range(0.3, 0.8), sin(a) * r), Vector3.ONE * 0.06, Color(0.55, 0.05, 0.12), 3, 4, null, 0.0)
		bm.commit(m, vc_mat(0.4))
	return m

func fern() -> ArrayMesh:
	var mb := MB.new()
	for i in 7:
		var a := TAU * i / 7.0
		var d := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-d.z, 0, d.x) * 0.12
		var tip := d * 0.9 + Vector3(0, 0.25, 0)
		var mid := d * 0.45 + Vector3(0, 0.45, 0)
		var col := Color(0.18, 0.30, 0.08, 1.0)
		mb.ftri(Vector3(0, 0.05, 0), mid + s, tip, col)
		mb.ftri(Vector3(0, 0.05, 0), tip, mid - s, col)
	return mb.commit(null, nature_mat(1.5, 0.5, 0.8))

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

func grass_clump() -> ArrayMesh:
	var mb := MB.new()
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	for i in 12:
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x) * 0.018
		var o := Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25))
		var h := rng.randf_range(0.45, 0.8)
		var lean := d * rng.randf_range(0.05, 0.2)
		var shade := Color(rng.randf_range(0.6, 1.0), 0, 0)
		# vertex y used as normalized height in shader (0..1), scaled via instance transform
		var i0 := mb.vert(o - side, Vector3.UP, shade)
		var i1 := mb.vert(o + side, Vector3.UP, shade)
		var i2 := mb.vert(o + lean * 0.5 + side * 0.6 + Vector3(0, 0.5, 0), Vector3.UP, shade)
		var i3 := mb.vert(o + lean * 0.5 - side * 0.6 + Vector3(0, 0.5, 0), Vector3.UP, shade)
		var i4 := mb.vert(o + lean + Vector3(0, 1.0, 0), Vector3.UP, shade)
		mb.quad(i0, i1, i2, i3); mb.tri(i3, i2, i4)
		var _u = h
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
	var wood := Color(0.50, 0.33, 0.18)
	var pts: Array[Vector3] = []
	for i in 7:
		var t := float(i) / 6.0
		pts.append(Vector3(sin(t * PI) * 0.012 - t * 0.01, -0.06 + t * 0.72, 0))
	for i in 6:
		mb.cyl(pts[i], pts[i + 1], lerpf(0.02, 0.016, float(i) / 6.0), lerpf(0.02, 0.016, float(i + 1) / 6.0), 7, wood.darkened(0.05 * (i % 2)), wood, false)
	mb.cyl(Vector3(0, -0.07, 0), Vector3(0, 0.12, 0), 0.023, 0.022, 7, Color(0.12, 0.1, 0.09)) # grip wrap
	mb.cyl(Vector3(0, -0.075, 0), Vector3(0, -0.06, 0), 0.026, 0.026, 7, Color(0.1, 0.08, 0.07))
	var m := mb.commit(null, vc_mat(0.75))
	var hb := MB.new()
	var steel := Color(0.46, 0.48, 0.5)
	var outline := [Vector2(-0.045, 0.665), Vector2(-0.045, 0.545), Vector2(0.03, 0.55), Vector2(0.12, 0.49), Vector2(0.185, 0.465), Vector2(0.192, 0.565), Vector2(0.185, 0.70), Vector2(0.12, 0.685), Vector2(0.03, 0.655)]
	var thick := [0.024, 0.024, 0.02, 0.012, 0.003, 0.002, 0.003, 0.012, 0.02]
	extrude(hb, outline, thick, steel, Color(0.82, 0.83, 0.85))
	hb.commit(m, vc_mat(0.4, 0.3))
	return m

func knife() -> ArrayMesh:
	var mb := MB.new()
	mb.cyl(Vector3(0, -0.01, 0), Vector3(0, 0.11, 0), 0.016, 0.014, 8, Color(0.14, 0.11, 0.09))
	for i in 4: mb.cyl(Vector3(0, 0.01 + i * 0.025, 0), Vector3(0, 0.016 + i * 0.025, 0), 0.0175, 0.0175, 8, Color(0.3, 0.22, 0.14))
	mb.box(Vector3(0, 0.115, 0), Vector3(0.045, 0.01, 0.024), Color(0.35, 0.35, 0.36))
	var m := mb.commit(null, vc_mat(0.6))
	var b := MB.new()
	var outline := [Vector2(-0.012, 0.12), Vector2(0.014, 0.12), Vector2(0.016, 0.2), Vector2(0.008, 0.27), Vector2(-0.006, 0.30), Vector2(-0.012, 0.22)]
	var th := [0.0035, 0.001, 0.001, 0.0008, 0.0005, 0.0035]
	extrude(b, outline, th, Color(0.62, 0.64, 0.67), Color(0.85, 0.86, 0.88))
	b.commit(m, vc_mat(0.25, 0.7))
	return m

func arm() -> ArrayMesh:
	## sleeve + glove, pointing along -Z, unit length (scaled at runtime)
	var mb := MB.new()
	var jacket := Color(0.55, 0.22, 0.12)
	mb.cyl(Vector3(0, 0, -0.08), Vector3(0, 0, -1.0), 0.045, 0.06, 8, jacket.darkened(0.1), jacket)
	mb.cyl(Vector3(0, 0, -0.06), Vector3(0, 0, -0.13), 0.05, 0.05, 8, jacket.darkened(0.3), jacket.darkened(0.3))
	var m := mb.commit(null, vc_mat(0.9))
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
	mb.box(Vector3(0, 0.3, 0), Vector3(0.9, 0.6, 0.6), col)
	for x in [-0.42, 0.42]:
		mb.box(Vector3(x, 0.3, 0), Vector3(0.07, 0.62, 0.62), col.darkened(0.3))
	mb.box(Vector3(0, 0.3, 0), Vector3(0.92, 0.08, 0.62), col.darkened(0.25))
	return mb.commit(null, vc_mat(0.85))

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
