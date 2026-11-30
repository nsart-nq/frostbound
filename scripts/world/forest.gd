class_name Forest
extends Node3D
## Trees, rocks, bushes, ground clutter, grass and pickups.
## Rendering uses MultiMesh per chunk; collision bodies are streamed near the player.

const CHUNK := 128.0
const NCH := 16
const T_SPRUCE := 0
const T_BIRCH := 1
const T_DEAD := 2
const T_ROCK := 3
const T_BUSH := 4
const T_BERRY := 5
const T_FERN := 6
const T_FLOWER := 7
const T_FALLEN := 8
const T_STUMP := 9

var terrain: Terrain
var trees: Array = []          # each: {p, t, s, r, v, alive, hp, chunk, idx}
var removed := {}              # tree id -> true (saved)
var harvested := {}            # bush id -> game day harvested
var pickups: Array = []        # {id, item, n, p}
var drops := {}                # drop id -> Pickup (dropped logs, sticks, stones)
var taken := {}                # pickup id -> true
var chunk_items := {}          # chunk key -> Array of tree ids
var mm_nodes := {}             # "chunk|type|lod" -> MultiMeshInstance3D
var meshes := {}               # "type|lod|variant" -> Mesh
var bodies := {}               # tree id -> StaticBody3D
var pickup_nodes := {}         # pickup id -> Node3D
var grass: MultiMeshInstance3D
var _stream_t := 0.0
var _rng := RandomNumberGenerator.new()

const VARIANTS := 3

func build(t: Terrain, seed_v: int) -> void:
	terrain = t
	_rng.seed = seed_v * 31 + 7
	for v in VARIANTS:
		meshes["%d|0|%d" % [T_SPRUCE, v]] = Mk.spruce(0, v)
		meshes["%d|1|%d" % [T_SPRUCE, v]] = Mk.spruce(1, v)
		meshes["%d|0|%d" % [T_BIRCH, v]] = Mk.birch(0, v)
		meshes["%d|1|%d" % [T_BIRCH, v]] = Mk.birch(1, v)
		meshes["%d|0|%d" % [T_DEAD, v]] = Mk.dead_tree(v)
		meshes["%d|1|%d" % [T_DEAD, v]] = meshes["%d|0|%d" % [T_DEAD, v]]
		meshes["%d|0|%d" % [T_ROCK, v]] = Mk.rock(v, 0)
		meshes["%d|1|%d" % [T_ROCK, v]] = Mk.rock(v, 1)
		meshes["%d|0|%d" % [T_BUSH, v]] = Mk.bush(v, false)
		meshes["%d|0|%d" % [T_BERRY, v]] = Mk.bush(v, true)
		meshes["%d|0|%d" % [T_FERN, v]] = Mk.fern()
		meshes["%d|0|%d" % [T_FLOWER, v]] = Mk.fireweed()
		meshes["%d|0|%d" % [T_FALLEN, v]] = Mk.fallen_log(v)
		meshes["%d|0|%d" % [T_STUMP, v]] = Mk.stump()
	_scatter()
	_build_multimeshes()
	_build_grass()

func _add(type: int, p: Vector3, s: float, variant: int) -> void:
	var ci := clampi(int((p.x + Terrain.HALF) / CHUNK), 0, NCH - 1)
	var cj := clampi(int((p.z + Terrain.HALF) / CHUNK), 0, NCH - 1)
	var key := ci * NCH + cj
	var hp := 100.0
	if type == T_BIRCH: hp = 70.0
	elif type == T_DEAD: hp = 45.0
	elif type == T_FALLEN: hp = 35.0
	var tr := {"p": p, "t": type, "s": s, "r": _rng.randf() * TAU, "v": variant, "hp": hp, "chunk": key, "c": _rng.randf()}
	trees.append(tr)
	if not chunk_items.has(key): chunk_items[key] = []
	chunk_items[key].append(trees.size() - 1)

func _scatter() -> void:
	var step := 6.5
	var n := int(Terrain.SIZE / step)
	for j in n:
		for i in n:
			var x := -Terrain.HALF + (i + _rng.randf()) * step
			var z := -Terrain.HALF + (j + _rng.randf()) * step
			var h := terrain.get_height(x, z)
			if h < 3.5: continue
			var nrm := terrain.get_normal(x, z)
			var dens := terrain.forest_density(x, z)
			var alt := clampf((h - 140.0) / (Terrain.SNOW_LINE + 30.0 - 140.0), 0.0, 1.0)
			var r := _rng.randf()
			if _near_landmark(x, z): continue
			if nrm.y > 0.82 and h < Terrain.SNOW_LINE + 30.0:
				var chance := dens * 0.62 * (1.0 - alt * 0.75) + 0.012
				if r < chance:
					var low := h < 70.0 and _rng.randf() < 0.22 + (1.0 - dens) * 0.4
					var type := T_BIRCH if low else T_SPRUCE
					if _rng.randf() < 0.025 + alt * 0.08: type = T_DEAD
					var sc := _rng.randf_range(0.75, 1.35) * (1.0 - alt * 0.45)
					_add(type, Vector3(x, h - 0.15, z), sc, _rng.randi() % VARIANTS)
					continue
			# undergrowth & rocks
			var meadow := 1.0 - dens
			if h < 160.0 and nrm.y > 0.85 and meadow > 0.55 and r > 0.93 and terrain.n_detail.get_noise_2d(x * 0.15, z * 0.15) > 0.15:
				for fi in 3:
					_add(T_FLOWER, Vector3(x + _rng.randf_range(-2, 2), 0, z + _rng.randf_range(-2, 2)), _rng.randf_range(0.8, 1.3), 0)
					var fp: Vector3 = trees[trees.size() - 1].p
					trees[trees.size() - 1].p = Vector3(fp.x, terrain.get_height(fp.x, fp.z), fp.z)
				continue
			if dens > 0.45 and nrm.y > 0.85 and h < Terrain.SNOW_LINE - 40.0 and r > 0.975:
				_add(T_FALLEN if _rng.randf() < 0.6 else T_STUMP, Vector3(x, h - 0.05, z), _rng.randf_range(0.9, 1.2), _rng.randi() % VARIANTS)
				continue
			if r < 0.025 + (1.0 - nrm.y) * 0.25:
				_add(T_ROCK, Vector3(x, h - 0.3, z), _rng.randf_range(0.5, 2.6) * (1.0 + (1.0 - nrm.y) * 2.0), _rng.randi() % VARIANTS)
			elif h < Terrain.SNOW_LINE - 60.0 and nrm.y > 0.8:
				var r2 := _rng.randf()
				if r2 < 0.05 * (0.4 + dens):
					_add(T_BERRY if _rng.randf() < 0.18 else T_BUSH, Vector3(x, h, z), _rng.randf_range(0.8, 1.4), _rng.randi() % VARIANTS)
				elif r2 < 0.15 * dens + 0.03:
					_add(T_FERN, Vector3(x, h, z), _rng.randf_range(0.7, 1.3), 0)
	# pickups: sticks, stones, fiber plants, mushrooms, herbs
	var pid := 0
	var pstep := 9.0
	var pn := int(Terrain.SIZE / pstep)
	for j in pn:
		for i in pn:
			var x := -Terrain.HALF + (i + _rng.randf()) * pstep
			var z := -Terrain.HALF + (j + _rng.randf()) * pstep
			var h := terrain.get_height(x, z)
			if h < 1.0 or terrain.is_lake(x, z): continue
			var dens := terrain.forest_density(x, z)
			var r := _rng.randf()
			var item := ""
			if h > Terrain.SNOW_LINE:
				if r < 0.05: item = "stone"
			elif r < 0.10 + dens * 0.12: item = "stick"
			elif r < 0.17 + dens * 0.12: item = "stone"
			elif r < 0.22 + dens * 0.12 and h > 3.0: item = "fiber"
			elif r < 0.24 + dens * 0.14 and h > 3.0: item = "mushroom" if dens > 0.4 else "herbs"
			if item != "":
				pickups.append({"id": pid, "item": item, "n": 1, "p": Vector3(x, h, z), "r": _rng.randf() * TAU})
				pid += 1

func _near_landmark(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	for fz in terrain.flat_zones:
		if p.distance_to(fz[0]) < fz[1] * 1.15: return true
	return false

func _inst_transform(tr: Dictionary, origin: Vector3) -> Transform3D:
	var b := Basis(Vector3.UP, tr.r).scaled(Vector3.ONE * tr.s)
	if tr.t == T_ROCK:
		b = Basis(Vector3(tr.c, 1.0, 0.3).normalized(), tr.r).scaled(Vector3(tr.s, tr.s * (0.6 + tr.c * 0.6), tr.s))
	return Transform3D(b, tr.p - origin)

func _build_multimeshes() -> void:
	var near_end := {T_SPRUCE: 170.0, T_BIRCH: 170.0, T_DEAD: 300.0, T_ROCK: 160.0, T_BUSH: 90.0, T_BERRY: 90.0, T_FERN: 60.0, T_FLOWER: 110.0, T_FALLEN: 120.0, T_STUMP: 90.0}
	var far_end := {T_SPRUCE: 1700.0, T_BIRCH: 900.0, T_DEAD: 300.0, T_ROCK: 900.0}
	for key in chunk_items.keys():
		var ci: int = key / NCH; var cj: int = key % NCH
		var origin := Vector3(-Terrain.HALF + (ci + 0.5) * CHUNK, 0, -Terrain.HALF + (cj + 0.5) * CHUNK)
		origin.y = terrain.get_height(origin.x, origin.z)
		var groups := {}
		for id in chunk_items[key]:
			var tr: Dictionary = trees[id]
			var g := "%d|%d" % [tr.t, tr.v]
			if not groups.has(g): groups[g] = []
			groups[g].append(id)
		for g in groups.keys():
			var parts: PackedStringArray = g.split("|")
			var type := int(parts[0]); var variant := int(parts[1])
			var lods := [0, 1] if far_end.has(type) and type != T_DEAD else [0]
			for lod in lods:
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.use_custom_data = true
				mm.use_colors = true
				mm.mesh = meshes["%d|%d|%d" % [type, lod, variant]]
				mm.instance_count = groups[g].size()
				for k in groups[g].size():
					var id: int = groups[g][k]
					var tr: Dictionary = trees[id]
					mm.set_instance_transform(k, _inst_transform(tr, origin))
					mm.set_instance_custom_data(k, Color(tr.c, 0, 0, 0))
					mm.set_instance_color(k, Color.WHITE)
					tr["idx"] = k
				var mmi := MultiMeshInstance3D.new()
				mmi.multimesh = mm
				mmi.position = origin
				if lod == 0:
					mmi.visibility_range_end = near_end.get(type, 200.0)
					mmi.visibility_range_end_margin = 10.0
				else:
					mmi.visibility_range_begin = near_end.get(type, 200.0)
					mmi.visibility_range_end = far_end.get(type, 1000.0)
					mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if type in [T_FERN, T_BUSH, T_BERRY, T_FLOWER]:
					mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(mmi)
				mm_nodes["%d|%s|%d" % [key, g, lod]] = mmi

func _build_grass() -> void:
	var count = [7000, 14000, 22000][clampi(Game.quality, 0, 2)]
	var patch := 90.0
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = Mk.grass_clump()
	mm.instance_count = count
	var rng := RandomNumberGenerator.new(); rng.seed = 99
	for k in count:
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(rng.randf_range(0.6, 1.0), rng.randf_range(0.35, 0.65), rng.randf_range(0.6, 1.0)))
		mm.set_instance_transform(k, Transform3D(b, Vector3(rng.randf_range(-patch * 0.5, patch * 0.5), 0, rng.randf_range(-patch * 0.5, patch * 0.5))))
		mm.set_instance_color(k, Color.WHITE)
	grass = MultiMeshInstance3D.new()
	grass.multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/grass.gdshader")
	mat.set_shader_parameter("height_tex", terrain.height_tex)
	mat.set_shader_parameter("mask_tex", terrain.mask_tex)
	mat.set_shader_parameter("patch_size", patch)
	mat.set_shader_parameter("albedo_tex", load("res://assets/textures/grass_albedo.png"))
	grass.material_override = mat
	grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grass.custom_aabb = AABB(Vector3(-2000, -100, -2000), Vector3(4000, 1000, 4000))
	add_child(grass)

# ------------------------------------------------------------------ streaming
func _process(delta: float) -> void:
	if Game.player == null: return
	_stream_t -= delta
	if _stream_t > 0.0: return
	_stream_t = 0.35
	var pp: Vector3 = Game.player.global_position
	_stream_bodies(pp)
	_stream_pickups(pp)

func _stream_bodies(pp: Vector3) -> void:
	var keep := {}
	var ci := int((pp.x + Terrain.HALF) / CHUNK); var cj := int((pp.z + Terrain.HALF) / CHUNK)
	for di in range(-1, 2):
		for dj in range(-1, 2):
			var key := (ci + di) * NCH + (cj + dj)
			if ci + di < 0 or cj + dj < 0 or ci + di >= NCH or cj + dj >= NCH: continue
			if not chunk_items.has(key): continue
			for id in chunk_items[key]:
				if removed.has(id): continue
				var tr: Dictionary = trees[id]
				if tr.t in [T_FERN, T_BUSH, T_FLOWER]: continue
				var d: float = Vector2(tr.p.x - pp.x, tr.p.z - pp.z).length()
				if d < 48.0:
					keep[id] = true
					if not bodies.has(id): _make_body(id, tr)
	for id in bodies.keys():
		if not keep.has(id):
			bodies[id].queue_free()
			bodies.erase(id)

func _make_body(id: int, tr: Dictionary) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	if tr.t == T_ROCK:
		var sp := SphereShape3D.new(); sp.radius = 0.85 * tr.s
		cs.shape = sp
		cs.position = Vector3(0, 0.1 * tr.s, 0)
		body.set_meta("kind", "rock")
	elif tr.t == T_FALLEN:
		var bx := BoxShape3D.new(); bx.size = Vector3(6.0, 0.55, 0.6) * tr.s
		cs.shape = bx; cs.position = Vector3(0, 0.25, 0); cs.rotation.y = tr.r
		body.set_meta("kind", "tree")
	elif tr.t == T_STUMP:
		var sc := CylinderShape3D.new(); sc.radius = 0.38; sc.height = 0.9
		cs.shape = sc; cs.position = Vector3(0, 0.2, 0)
		body.set_meta("kind", "rock")
	elif tr.t == T_BERRY:
		var bs := SphereShape3D.new(); bs.radius = 0.7 * tr.s
		cs.shape = bs; cs.position = Vector3(0, 0.5, 0)
		body.collision_layer = 2  # interact-only
		body.set_meta("kind", "berry_bush")
	else:
		var cy := CylinderShape3D.new()
		cy.radius = (0.32 if tr.t != T_BIRCH else 0.22) * tr.s
		cy.height = 6.0
		cs.shape = cy
		cs.position = Vector3(0, 3.0, 0)
		body.set_meta("kind", "tree")
	body.add_child(cs)
	body.position = tr.p
	body.set_meta("tree_id", id)
	add_child(body)
	bodies[id] = body

func _stream_pickups(pp: Vector3) -> void:
	# pickups are sparse; do a cheap distance scan using a coarse filter
	var keep := {}
	for pk in pickups:
		if taken.has(pk.id): continue
		var p: Vector3 = pk.p
		if absf(p.x - pp.x) > 60.0 or absf(p.z - pp.z) > 60.0: continue
		keep[pk.id] = true
		if not pickup_nodes.has(pk.id): _make_pickup(pk)
	for id in pickup_nodes.keys():
		if not keep.has(id):
			pickup_nodes[id].queue_free()
			pickup_nodes.erase(id)

func _make_pickup(pk: Dictionary) -> void:
	var node := Pickup.create(pk.item, pk.n, pk.p, pk.r)
	node.set_meta("pickup_id", pk.id)
	node.taken.connect(func(): taken[pk.id] = true; pickup_nodes.erase(pk.id))
	add_child(node)
	pickup_nodes[pk.id] = node

# ------------------------------------------------------------------ chopping
func damage_tree(id: int, dmg: float, from: Vector3) -> bool:
	if removed.has(id): return false
	var tr: Dictionary = trees[id]
	if tr.t == T_ROCK or tr.t == T_BERRY: return false
	tr.hp -= dmg
	if tr.hp > 0.0: return false
	remove_tree(id)
	if tr.t == T_FALLEN:
		for i in 2: spawn_drop("log", 1, tr.p + Vector3(randf_range(-1.5, 1.5), 0.3, randf_range(-0.5, 0.5)))
		return true
	var fall := FallingTree.new()
	fall.tree_id = id
	get_parent().add_child(fall)
	fall.setup(meshes["%d|0|%d" % [tr.t, tr.v]], tr, from, self)
	Game.flags["trees_cut"] = int(Game.flags.get("trees_cut", 0)) + 1
	if int(Game.flags["trees_cut"]) >= 25: Game.unlock("lumberjack")
	return true

func remove_tree(id: int) -> void:
	removed[id] = true
	var tr: Dictionary = trees[id]
	for lod in [0, 1]:
		var key := "%d|%d|%d|%d" % [tr.chunk, tr.t, tr.v, lod]
		if mm_nodes.has(key):
			mm_nodes[key].multimesh.set_instance_transform(tr.idx, Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0, -1000, 0)))
	if bodies.has(id):
		bodies[id].queue_free()
		bodies.erase(id)

## Dropped items get an id so other players can remove them when someone picks
## them up. The player who caused the drop announces it to everyone.
func spawn_drop(item: String, n: int, p: Vector3, did: String = "") -> void:
	if did == "":
		if Net.applying: return
		did = Net.new_drop_id()
		Net.send("drop", [item, n, p, did])
	if drops.has(did): return
	add_drop_node(Pickup.create(item, n, p, randf() * TAU), did)

func add_drop_node(node: Pickup, did: String) -> void:
	node.set_meta("drop_id", did)
	drops[did] = node
	node.taken.connect(func(): drops.erase(did))
	add_child(node)

func tree_type(id: int) -> int:
	return trees[id].t

func harvest_bush(id: int) -> bool:
	if harvested.has(id) and Game.day - int(harvested[id]) < 3: return false
	harvested[id] = Game.day
	return true

func serialize() -> Dictionary:
	return {"removed": removed.keys(), "taken": taken.keys(), "harvested": harvested}

func restore(d: Dictionary) -> void:
	for id in d.get("removed", []): remove_tree(int(id))
	for id in d.get("taken", []): taken[int(id)] = true
	var hv: Dictionary = d.get("harvested", {})
	for k in hv.keys(): harvested[int(k)] = hv[k]
