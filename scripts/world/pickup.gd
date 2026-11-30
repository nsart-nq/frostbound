class_name Pickup
extends StaticBody3D
## A lootable item lying in the world.

signal taken

var item := "stick"
var count := 1

static func create(it: String, n: int, p: Vector3, rot: float = 0.0) -> Pickup:
	var pk := Pickup.new()
	pk.item = it; pk.count = n
	pk.position = p
	pk.rotation.y = rot
	pk.collision_layer = 2
	pk.collision_mask = 0
	var mi := MeshInstance3D.new()
	mi.mesh = Pickup.mesh_for(it)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if it in ["fiber", "herbs", "mushroom"] else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	pk.add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new(); sh.radius = 0.45 if it != "log" else 0.6
	cs.shape = sh; cs.position = Vector3(0, 0.15, 0)
	pk.add_child(cs)
	pk.set_meta("kind", "pickup")
	pk.add_to_group("pickups")
	return pk

static var _mesh_cache := {}
static func mesh_for(it: String) -> Mesh:
	if _mesh_cache.has(it): return _mesh_cache[it]
	var m: Mesh
	match it:
		"stick": m = Mk.stick_mesh()
		"stone": m = Mk.stone_mesh()
		"log": m = Mk.log_mesh(3.0, 0.22)
		"fiber", "herbs":
			var mb := Mk.MB.new()
			var col := Color(0.35, 0.5, 0.15) if it == "fiber" else Color(0.25, 0.45, 0.2)
			for i in 9:
				var a := TAU * i / 9.0
				var d := Vector3(cos(a), 0, sin(a))
				mb.ftri(Vector3(0, 0, 0) - d * 0.03, d * 0.18 + Vector3(0, 0.55 + (i % 3) * 0.12, 0), Vector3(0, 0, 0) + d * 0.03 + Vector3(-d.z, 0, d.x) * 0.04, col)
			if it == "herbs":
				for i in 4:
					var a2 := TAU * i / 4.0
					mb.blob(Vector3(cos(a2) * 0.1, 0.5, sin(a2) * 0.1), Vector3.ONE * 0.04, Color(0.85, 0.8, 0.3), 2, 4, null, 0.0)
			m = mb.commit(null, Mk.vc_mat(0.85))
		"mushroom":
			var mb2 := Mk.MB.new()
			mb2.cyl(Vector3(0, 0, 0), Vector3(0, 0.1, 0), 0.02, 0.018, 6, Color(0.9, 0.88, 0.8))
			mb2.cyl(Vector3(0, 0.09, 0), Vector3(0, 0.15, 0), 0.07, 0.0, 8, Color(0.6, 0.35, 0.18))
			m = mb2.commit(null, Mk.vc_mat(0.6))
		"solar_panel": m = Mk.solar_panel_mesh()
		"map":
			var mb3 := Mk.MB.new()
			mb3.box(Vector3(0, 0.004, 0), Vector3(0.42, 0.008, 0.3), Color(0.88, 0.82, 0.66))
			mb3.box(Vector3(0.05, 0.01, 0.02), Vector3(0.2, 0.004, 0.012), Color(0.7, 0.15, 0.1), Basis(Vector3.UP, 0.5))
			mb3.box(Vector3(-0.08, 0.01, -0.06), Vector3(0.12, 0.004, 0.1), Color(0.4, 0.55, 0.4))
			m = mb3.commit(null, Mk.vc_mat(0.9))
		"axe": m = Mk.axe()
		"flint": m = Mk.flint()
		"knife": m = Mk.knife()
		"rifle": m = Mk.rifle()
		"spear": m = Mk.spear()
		"bow": m = Mk.bow()
		"torch": m = Mk.torch()
		_:
			m = Mk.generic_item(Items.info(it).color)
	_mesh_cache[it] = m
	return m

func take() -> void:
	emit_signal("taken")
	queue_free()
