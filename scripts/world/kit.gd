class_name Kit
extends RefCounted
## Helper to assemble static landmark geometry: batches meshes per material and
## collects box colliders, then emits a single Node3D.

var mbs := {}      # material key -> MB
var mats := {}     # material key -> Material
var boxes := []    # [Transform3D, size]
var root: Node3D

func _init() -> void:
	root = Node3D.new()

func mb(key: String = "default", mat: Material = null) -> Mk.MB:
	if not mbs.has(key):
		mbs[key] = Mk.MB.new()
		mats[key] = mat if mat else Mk.vc_mat(0.85)
	return mbs[key]

func box(center: Vector3, size: Vector3, col: Color, key: String = "default", basis: Basis = Basis(), collide: bool = true) -> void:
	mb(key).box(center, size, col, basis)
	if collide: boxes.append([Transform3D(basis, center), size])

func collider(center: Vector3, size: Vector3, basis: Basis = Basis()) -> void:
	boxes.append([Transform3D(basis, center), size])

func finish(xf: Transform3D, solid_meta: String = "") -> Node3D:
	root.transform = xf
	for k in mbs.keys():
		var mi := MeshInstance3D.new()
		mi.mesh = mbs[k].commit(null, mats[k])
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
