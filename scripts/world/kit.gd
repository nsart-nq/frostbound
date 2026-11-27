class_name Kit
extends RefCounted
## Helper to assemble static landmark geometry: batches meshes per material and
## collects box colliders, then emits a single Node3D.

var mbs := {}      # material key -> MB
var mats := {}     # material key -> Material
var boxes := []    # [Transform3D, size]
var root: Node3D
var cell := 0.0    # >0: split box geometry into spatial cells (better light culling)

func _init() -> void:
	root = Node3D.new()

func mb(key: String = "default", mat: Material = null) -> Mk.MB:
	if not mbs.has(key):
		mbs[key] = Mk.MB.new()
		var base := key.split("@")[0]
		if mat: mats[base] = mat
		elif not mats.has(base): mats[base] = Mk.vc_mat(0.85)
	return mbs[key]

func box(center: Vector3, size: Vector3, col: Color, key: String = "default", basis: Basis = Basis(), collide: bool = true) -> void:
	var k := key
	if key == "concrete" and size.y < 0.6 and size.x > 1.5 and size.z > 1.5:
		k = "concrete_floor"
		if not mats.has("concrete_floor"): mats["concrete_floor"] = Mk.tex_mat("concrete_floor", 0.25, 0.8, 0.0, false, 1.6)
	if cell > 0.0 and maxf(size.x, size.z) < cell * 2.5:
		k = "%s@%d_%d_%d" % [key, floori(center.x / cell), floori(center.y / cell), floori(center.z / cell)]
	mb(k).box(center, size, col, basis)
	if collide: boxes.append([Transform3D(basis, center), size])

func collider(center: Vector3, size: Vector3, basis: Basis = Basis()) -> void:
	boxes.append([Transform3D(basis, center), size])

func finish(xf: Transform3D, solid_meta: String = "") -> Node3D:
	root.transform = xf
	for k in mbs.keys():
		var mi := MeshInstance3D.new()
		var mat: Material = mats[k.split("@")[0]]
		mi.mesh = mbs[k].commit(null, mat, mat is ShaderMaterial)
		root.add_child(mi)
	if boxes.size() > 0:
		var body := StaticBody3D.new()
		if solid_meta != "": body.set_meta("kind", solid_meta)
		for b in boxes:
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new(); sh.size = b[1]
			cs.shape = sh; cs.transform = b[0]
			body.add_child(cs)
		root.add_child(body)
	return root
