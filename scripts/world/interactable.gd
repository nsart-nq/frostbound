class_name Interactable
extends StaticBody3D
## Generic interactable: containers, doors, keypads, beds, notes, panels...

var kind := ""
var data := {}

static func make(k: String, size: Vector3, d: Dictionary = {}, solid: bool = false) -> Interactable:
	var it := Interactable.new()
	it.kind = k
	it.data = d
	it.set_meta("kind", k)
	it.collision_layer = 1 if solid else 2
	it.collision_mask = 0
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new(); b.size = size
	cs.shape = b; cs.position = Vector3(0, size.y * 0.5, 0)
	it.add_child(cs)
	return it
