class_name World
extends Node3D
## Builds and runs the island. Owns terrain, sky, forest, water, landmarks,
## structures and wildlife, and implements every interaction.

var terrain: Terrain
var sky: SkyEnv
var forest: Forest
var landmarks: Landmarks
var ocean: MeshInstance3D
var lake: MeshInstance3D
var structures := {}     # uid -> Structure
var next_uid := 1
var creatures: Array[Creature] = []
var underground := false
var _spawn_t := 0.0
var _disc_t := 0.0
var _amb := {}
var aircraft: Aircraft
const EXP_RES := 128
var explored := PackedByteArray()
var _exp_img: Image
var _exp_tex: ImageTexture
var _exp_dirty := true
var flying := false
var _pack := 0

func build(seed_v: int, progress: Callable = Callable()) -> void:
	Game.world = self
	terrain = Terrain.new()
	add_child(terrain)
	if progress.is_valid(): await progress.call(0.1, "terrain")
	terrain.generate(seed_v)
	if progress.is_valid(): await progress.call(0.35, "mesh")
	terrain.build_visuals(terrain)
	if progress.is_valid(): await progress.call(0.5, "water")
	_build_water()
	sky = SkyEnv.new()
	add_child(sky)
	if progress.is_valid(): await progress.call(0.6, "forest")
	forest = Forest.new()
	add_child(forest)
	forest.build(terrain, seed_v)
	if progress.is_valid(): await progress.call(0.85, "places")
	landmarks = Landmarks.new()
	add_child(landmarks)
	landmarks.build(terrain)
	var scenery = Scenery.new()
	add_child(scenery)
	scenery.build(terrain)
	for a in ["wind", "rain", "forest", "ocean"]:
		_amb[a] = Sfx.ambience_player(a)
		_amb[a].play()
	if progress.is_valid(): await progress.call(1.0, "done")

func _build_water() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/water.gdshader")
	mat.set_shader_parameter("height_tex", terrain.height_tex)
	mat.set_shader_parameter("noise_tex", Mk.noise_tex)
	mat.set_shader_parameter("normal_tex", Mk.normal_tex)
	ocean = MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(2600, 2600); pm.subdivide_width = 260; pm.subdivide_depth = 260
	ocean.mesh = pm
	ocean.material_override = mat
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ocean)
	# far ocean ring beyond the map
	var far := MeshInstance3D.new()
	var fm := PlaneMesh.new(); fm.size = Vector2(12000, 12000)
	far.mesh = fm
	var fmat := mat.duplicate()
	fmat.set_shader_parameter("wave_amp", 0.0)
	fmat.set_shader_parameter("ssr", false)
	far.material_override = fmat
	far.position.y = -0.15
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(far)
	lake = MeshInstance3D.new()
	var lm := PlaneMesh.new(); lm.size = Vector2(Terrain.LAKE_R * 3.0, Terrain.LAKE_R * 3.0); lm.subdivide_width = 60; lm.subdivide_depth = 60
	lake.mesh = lm
	var lmat := mat.duplicate()
	lmat.set_shader_parameter("water_y", terrain.lake_y)
	lmat.set_shader_parameter("wave_amp", 0.05)
	lmat.set_shader_parameter("deep_color", Vector3(0.01, 0.04, 0.04))
	lmat.set_shader_parameter("shallow_color", Vector3(0.06, 0.14, 0.11))
	lmat.set_shader_parameter("clarity", 4.0)
	lmat.set_shader_parameter("foam_amount", 0.25)
	lake.material_override = lmat
	lake.position = Vector3(Terrain.LAKE_POS.x, terrain.lake_y, Terrain.LAKE_POS.y)
	lake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lake)

# ------------------------------------------------------------------ queries
func ground_height(p: Vector3) -> float:
	if underground: return p.y - 100.0
	return terrain.get_height(p.x, p.z)

func water_level(p: Vector3) -> float:
	if underground: return -10000.0
	return terrain.water_level_at(p.x, p.z)

func is_fresh_water(p: Vector3) -> bool:
	return Vector2(p.x, p.z).distance_to(Terrain.LAKE_POS) < Terrain.LAKE_R * 1.5

func climate_at(p: Vector3, _pl: Node) -> Dictionary:
	var tod := Game.time_of_day
	var day_curve := sin((tod - 9.0) / 24.0 * TAU) # peak mid afternoon
	var t := 4.0 + day_curve * 7.0
	if underground:
		t = 9.0
	else:
		t -= maxf(p.y - 20.0, 0.0) * 0.045
		t -= sky.cloud_cover * 2.0 + sky.rain_amount * 3.0
		t -= sky.wind * maxf(p.y - 150.0, 0.0) * 0.01
	var fire := 0.0
	var shelter := underground
	for s in structures.values():
		var d: float = s.global_position.distance_to(p)
		if d > 14.0: continue
		if s.built:
			if s.is_lit():
				var r := 5.5 if s.bp == "campfire" else 8.0
				fire = maxf(fire, clampf(1.0 - d / r, 0.0, 1.0))
			if s.bp == "solar_heater" and d < 6.0: fire = maxf(fire, 0.6 * (1.0 - d / 6.0))
			if s.bp in ["lean_to", "log_cabin"] and d < (3.0 if s.bp == "lean_to" else 3.6): shelter = true
	if p.distance_to(landmarks.camp_fire_pos) < 5.0: fire = maxf(fire, 0.6)
	if not underground and p.distance_to(terrain.cabin_pos) < 3.5: shelter = true
	return {"temp": t, "fire": fire, "shelter": shelter}

func enemies_near(p: Vector3, r: float) -> bool:
	for c in creatures:
		if is_instance_valid(c) and c.is_hostile() and c.global_position.distance_to(p) < r and c.state in ["chase", "attack"]:
			return true
	return false

# ------------------------------------------------------------------ prompts & interaction
func _kind(o: Object) -> String:
	if o == null: return ""
	if o.has_meta("kind"): return o.get_meta("kind")
	var n := o as Node
	if n and n.get_parent() and n.get_parent().has_meta("kind"): return n.get_parent().get_meta("kind")
	return ""

func prompt_for(o: Object, p: Player) -> String:
	var k := _kind(o)
	match k:
		"pickup": return L.t("take") % L.item((o as Pickup).item)
		"tree": return L.t("chop_hint") if p.equipped == "axe" else L.t("need_axe")
		"rock": return ""
		"berry_bush": return L.t("pick_berries")
		"container": return L.t("search")
		"container_empty": return L.t("empty")
		"blueprint":
			var s := o as Structure
			return L.t("add_material") % [L.bp(s.bp), s.missing_text()]
		"campfire", "big_fire":
			var s2 := o as Structure
			if not s2.is_lit(): return L.t("light_fire") if p.has("flint") else L.t("need_flint")
			if p.has("raw_meat") or p.has("fish"): return L.t("cook")
			return L.t("add_fuel")
		"bed", "leaf_bed", "bunker_bed": return L.t("sleep_save")
		"storage_box": return L.t("store")
		"rain_collector":
			return L.t("drink_collector") % int((o as Structure).state.get("water", 0.0))
		"planter":
			var g := float((o as Structure).state.get("growth", 0.0))
			return L.t("harvest") if g >= 1.0 else L.t("growing") % int(g * 100.0)
		"drying_rack":
			var st: Dictionary = (o as Structure).state
			if st.has("drying"): return L.t("dry_take") if float(st.get("dry_t", 0.0)) >= 6.0 else L.t("drying")
			return L.t("dry_hang") if p.has("raw_meat") else L.t("dry_rack")
		"fish_trap": return L.t("fish_trap")
		"solar_lamp", "solar_heater", "chair", "log_wall", "log_floor", "log_cabin", "lean_to", "spike_wall", "alarm", "log_stairs": return L.t("dismantle_hint")
		"ship_panel": return L.t("take_panel") if (p.has("knife") or p.has("axe")) else L.t("need_knife")
		"ladder": return L.t("climb")
		"corpse": return L.t("skin") if p.has("knife") else L.t("need_knife")
		"cave_enter": return L.t("enter_cave")
		"cave_exit": return L.t("leave_cave")
		"keypad": return L.t("keypad") if not Game.flags.get("bunker_open", false) else L.t("door_open")
		"note": return L.t("read")
		"hangar_panel": return L.t("hangar_panel")
		"hangar_plane": return L.t("board_plane")
		"aircraft": return L.t("board_plane")
		"creature": return ""
	return ""

func interact(o: Object, p: Player, mode: String = "") -> void:
	var k := _kind(o)
	match k:
		"pickup":
			var pk := o as Pickup
			if p.add_item(pk.item, pk.count) > 0:
				if pk.item != "map":
					Net.send("take", [int(pk.get_meta("pickup_id", -1)), str(pk.get_meta("drop_id", "")), pk.item, pk.global_position])
				pk.take()
		"berry_bush":
			var id: int = (o as Node).get_meta("tree_id")
			if forest.harvest_bush(id):
				Net.send("bush", [id])
				p.add_item("berries", randi_range(2, 4))
				if randf() < 0.3: p.add_item("seeds", 1)
			else: Game.toast(L.t("bush_empty"), "warn")
		"container":
			var loot := landmarks.open_container(o as Interactable)
			Net.send("container", [(o as Interactable).data.id])
			Sfx.play("door", -10.0, 2.0)
			for it in loot.keys(): p.add_item(it, loot[it])
			if loot.has("note_plane"): Game.toast(L.t("found_note"), "story")
		"container_empty": Game.toast(L.t("empty"), "info")
		"blueprint":
			if not (o as Structure).add_material(p):
				Game.toast(L.t("missing") % (o as Structure).missing_text(), "warn")
		"campfire", "big_fire":
			var s := o as Structure
			if not s.is_lit():
				if p.has("flint"):
					Sfx.play_at("ignite", s.global_position)
					if Game.raining and not _covered(s.global_position) and randf() < 0.5:
						Game.toast(L.t("fire_rain"), "warn")
					elif s.light_fire(): Game.toast(L.t("fire_lit"), "info")
				else: Game.toast(L.t("need_flint"), "warn")
			elif p.has("raw_meat"):
				p.remove_item("raw_meat"); p.add_item("cooked_meat")
				Sfx.play_at("ignite", s.global_position, -6.0)
			elif p.has("fish"):
				p.remove_item("fish"); p.add_item("cooked_fish")
			elif p.has("stick"):
				p.remove_item("stick"); s.add_fuel(60.0); Game.toast(L.t("fuel_added"), "info")
			elif p.has("log"):
				p.remove_item("log"); s.add_fuel(300.0); Game.toast(L.t("fuel_added"), "info")
		"bed", "leaf_bed", "bunker_bed":
			if enemies_near(p.global_position, 25.0):
				Game.toast(L.t("cant_sleep_enemies"), "warn")
			else:
				sleep_until_morning(p, "bed")
		"storage_box":
			if is_instance_valid(Game.hud): Game.hud.open_storage(o as Structure)
		"rain_collector":
			var st := o as Structure
			var w := float(st.state.get("water", 0.0))
			if w < 1.0: Game.toast(L.t("collector_empty"), "warn"); return
			var d := minf(w, 100.0 - p.water)
			p.water += d; st.state["water"] = w - d
			if p.has("waterskin"): p.waterskin_fill = minf(p.waterskin_fill + (w - d), 100.0); st.state["water"] = 0.0
			Sfx.play("drink")
		"planter":
			var pl := o as Structure
			if float(pl.state.get("growth", 0.0)) >= 1.0:
				pl.state["growth"] = 0.0
				p.add_item("berries", 5); p.add_item("herbs", 2)
		"drying_rack":
			var dr := o as Structure
			if dr.state.has("drying"):
				if float(dr.state.get("dry_t", 0.0)) >= 6.0:
					p.add_item("dried_meat", int(dr.state.drying)); dr.state.erase("drying"); dr.state.erase("dry_t")
			elif p.has("raw_meat"):
				var n := mini(p.inventory.get("raw_meat", 0), 4)
				p.remove_item("raw_meat", n); dr.state["drying"] = n; dr.state["dry_t"] = 0.0
		"fish_trap":
			var ft := o as Structure
			var last := float(ft.state.get("last", -999.0))
			var now := Game.day * 24.0 + Game.time_of_day
			if now - last > 8.0 and water_level(ft.global_position) > ground_height(ft.global_position) - 0.5 + 0.0:
				ft.state["last"] = now; p.add_item("fish", randi_range(1, 2))
			else: Game.toast(L.t("trap_empty"), "info")
		"ship_panel":
			if p.has("knife") or p.has("axe"):
				var pn := o as Interactable
				landmarks.panels_taken[pn.data.id] = true
				Net.send("panel", [pn.data.id])
				p.add_item("solar_panel", 1)
				if pn.data.id == "panel_0": p.add_item("wire", 2)
				pn.queue_free()
			else: Game.toast(L.t("need_knife"), "warn")
		"ladder":
			var ld := o as Interactable
			p.global_position = (ld.get_parent() as Node3D).to_global(ld.data.to)
		"corpse":
			if p.has("knife"):
				var c := o as Creature
				var l := c.loot()
				for it in l.keys(): p.add_item(it, l[it])
			else: Game.toast(L.t("need_knife"), "warn")
		"cave_enter": enter_cave(p)
		"cave_exit": exit_cave(p)
		"keypad":
			if not Game.flags.get("bunker_open", false) and is_instance_valid(Game.hud): Game.hud.open_keypad()
		"note":
			if is_instance_valid(Game.hud): Game.hud.show_note((o as Interactable).data.note)
		"hangar_panel": open_hangar()
		"hangar_plane", "aircraft":
			if is_instance_valid(Game.hud): Game.hud.open_ending_choice()
		"solar_lamp", "solar_heater", "chair", "log_wall", "log_floor", "log_cabin", "lean_to", "spike_wall", "alarm", "log_stairs":
			pass
	# buildings changed by this interaction (fire, materials, water, drying...) -> everyone
	if o is Structure: Net.sync_structure(o as Structure)
	var _m = mode

func _covered(pos: Vector3) -> bool:
	for s in structures.values():
		if s.built and s.bp in ["lean_to", "log_cabin"] and s.global_position.distance_to(pos) < 4.0: return true
	return underground

# ------------------------------------------------------------------ combat
func melee(o: Object, pos: Vector3, dmg: float, tool: String, p: Player) -> void:
	var k := _kind(o)
	if k == "tree":
		var id: int = (o as Node).get_meta("tree_id")
		Sfx.play_at("chop", pos, 0.0)
		_chips(pos, Color(0.7, 0.55, 0.35))
		if tool == "axe":
			Net.send("tree", [id, dmg, p.global_position])
			forest.damage_tree(id, dmg, p.global_position)
		elif tool == "knife" and randf() < 0.3:
			forest.spawn_drop("stick", 1, pos + (p.global_position - pos).normalized() * 0.6 - Vector3(0, pos.y - ground_height(pos), 0))
	elif k == "rock":
		Sfx.play_at("hit_rock", pos, -2.0)
		if randf() < 0.25: forest.spawn_drop("stone", 1, Vector3(pos.x, ground_height(pos) + 0.05, pos.z) + (p.global_position - pos).normalized() * 0.8)
	elif k == "berry_bush" and tool == "knife":
		p.add_item("fiber", 1)
	elif o is Creature:
		(o as Creature).hurt(dmg, p.global_position)
		_chips(pos, Color(0.5, 0.05, 0.05))
	elif o is Structure and (o as Structure).built and tool == "axe":
		var s := o as Structure
		s.state["hp"] = float(s.state.get("hp", 100.0)) - dmg
		Sfx.play_at("chop", pos)
		if float(s.state.hp) <= 0.0: dismantle(s, p)
		else: Net.sync_structure(s)

func dismantle(s: Structure, p: Player) -> void:
	var cost: Dictionary = Items.BLUEPRINTS[s.bp].cost
	for k in cost.keys():
		var n := int(ceil(cost[k] * 0.5))
		if n > 0: forest.spawn_drop(k, n, s.global_position + Vector3(randf_range(-1, 1), 0.3, randf_range(-1, 1)))
	structures.erase(s.uid)
	Net.send("struct_del", [s.uid])
	s.queue_free()
	var _p = p

func hitscan(o: Vector3, d: Vector3, dist: float, dmg: float, p: Player) -> void:
	var q := PhysicsRayQueryParameters3D.create(o, o + d * dist, 1 | 4)
	q.exclude = [p.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty(): return
	_chips(hit.position, Color(0.5, 0.45, 0.4))
	if hit.collider is Creature:
		(hit.collider as Creature).hurt(dmg, p.global_position)

func fire_projectile(o: Vector3, d: Vector3, speed: float, dmg: float, p: Player, kind: String) -> void:
	var arrow := Projectile.new()
	arrow.setup(o + d * 0.5, d * speed, dmg, p, kind)
	add_child(arrow)

func alert_noise(pos: Vector3, r: float) -> void:
	for c in creatures:
		if is_instance_valid(c) and c.global_position.distance_to(pos) < r:
			c.alerted = true

func _chips(pos: Vector3, col: Color) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true; p.amount = 10; p.lifetime = 0.6; p.explosiveness = 1.0
	p.direction = Vector3(0, 1, 0); p.spread = 60.0
	p.initial_velocity_min = 2.0; p.initial_velocity_max = 4.0
	p.gravity = Vector3(0, -9.8, 0)
	var bm := BoxMesh.new(); bm.size = Vector3(0.04, 0.04, 0.04)
	var m := StandardMaterial3D.new(); m.albedo_color = col
	bm.material = m
	p.mesh = bm
	add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)

# ------------------------------------------------------------------ building
func place_blueprint(id: String, xf: Transform3D) -> Structure:
	var s := Structure.new()
	var u := next_uid
	if Net.is_client(): u = Net.new_uid()   # guests use their own id range
	else: next_uid += 1
	s.setup(id, xf, u)
	add_child(s)
	structures[u] = s
	Net.send("struct_new", [s.serialize()])
	return s

func snap_structure(id: String, pos: Vector3, yaw: float) -> Array:
	if not id in ["log_wall", "log_floor", "spike_wall", "log_stairs"]: return []
	var best := 1e9
	var out := []
	for s in structures.values():
		if not s.bp in ["log_wall", "log_floor", "spike_wall", "log_stairs"]: continue
		var b: Basis = s.global_transform.basis
		var so: Vector3 = s.global_position
		var cand := []
		var r = s.global_transform.basis.get_euler().y
		if s.bp == "log_floor" and id == "log_floor":
			for d in [Vector3(4, 0, 0), Vector3(-4, 0, 0), Vector3(0, 0, 4), Vector3(0, 0, -4)]: cand.append([so + b * d, r])
		elif s.bp == "log_floor" and id == "log_wall":
			for d in [Vector3(0, 0.5, 2), Vector3(0, 0.5, -2)]: cand.append([so + b * d, r])
			for d in [Vector3(2, 0.5, 0), Vector3(-2, 0.5, 0)]: cand.append([so + b * d, r + PI * 0.5])
		elif s.bp in ["log_wall", "spike_wall"] and id in ["log_wall", "spike_wall"]:
			cand.append([so + b * Vector3(4, 0, 0), r]); cand.append([so + b * Vector3(-4, 0, 0), r])
			cand.append([so + b * Vector3(0, 2.6, 0), r])
			cand.append([so + b * Vector3(2, 0, 2), r + PI * 0.5]); cand.append([so + b * Vector3(-2, 0, 2), r + PI * 0.5])
		elif s.bp == "log_wall" and id == "log_floor":
			cand.append([so + b * Vector3(0, 2.6, 2), r]); cand.append([so + b * Vector3(0, 2.6, -2), r])
		for c in cand:
			var dd: float = (c[0] as Vector3).distance_to(pos)
			if dd < 2.2 and dd < best:
				best = dd; out = c
	var _y = yaw
	return out

func blocked_for_build(pos: Vector3, id: String) -> bool:
	if water_level(pos) > pos.y + 0.3 and id != "fish_trap": return true
	if id == "fish_trap": return water_level(pos) < pos.y - 0.2
	return false

# ------------------------------------------------------------------ sleep / time
func sleep_until_morning(p: Player, where: String) -> void:
	if is_instance_valid(Game.hud): Game.hud.fade_sleep()
	await get_tree().create_timer(1.0).timeout
	var hours := 0.0
	if Game.time_of_day > 19.0 or Game.time_of_day < 6.0:
		var target := 7.0
		hours = fmod(target - Game.time_of_day + 24.0, 24.0)
	else:
		hours = 3.0
	if Net.is_client(): Net.request_sleep(hours)
	skip_hours(hours)
	p.food = maxf(p.food - hours * 1.5, 5.0)
	p.water = maxf(p.water - hours * 2.0, 5.0)
	p.health = minf(p.health + hours * 4.0, 100.0)
	p.stamina = 100.0
	if where == "sleeping_bag": p.warmth = maxf(p.warmth, 55.0)
	Game.save_game(where)

func skip_hours(hours: float) -> void:
	Game.advance_time(hours * 60.0 / Game.time_scale_factor())

# ------------------------------------------------------------------ cave & bunker
func enter_cave(p: Player) -> void:
	if is_instance_valid(Game.hud): Game.hud.fade(0.6)
	await get_tree().create_timer(0.6).timeout
	underground = true
	Game.player_indoors = true
	p.global_position = landmarks.cave_entry_point
	p.velocity = Vector3.ZERO
	p.yaw = 0.0
	Game.unlock("cave")
	_set_underground(true)
	Music.event("night")

func exit_cave(p: Player) -> void:
	if is_instance_valid(Game.hud): Game.hud.fade(0.6)
	await get_tree().create_timer(0.6).timeout
	underground = false
	Game.player_indoors = false
	p.global_position = landmarks.cave_exit_point
	p.velocity = Vector3.ZERO
	p.yaw = 0.0
	_set_underground(false)

func _set_underground(v: bool) -> void:
	terrain.visible = not v
	forest.visible = not v
	ocean.visible = not v
	lake.visible = not v

func try_code(code: String) -> bool:
	if code == Game.bunker_code:
		Game.flags["bunker_open"] = true
		Net.send("bunker")
		open_bunker_door(true)
		Game.unlock("bunker")
		Sfx.play("unlock")
		Music.event("bunker")
		return true
	return false

func open_bunker_door(animated: bool) -> void:
	var d := landmarks.bunker_door
	var target := d.position + Vector3(-4.2, 0, 0.6)
	if animated:
		Sfx.play_at("door", d.global_position, 4.0, 0.6)
		var tw := create_tween()
		tw.tween_property(d, "position", d.position + Vector3(0, 0, 0.6), 1.0)
		tw.tween_property(d, "position", target, 3.0)
	else:
		d.position = target

func open_hangar() -> void:
	if Game.flags.get("hangar_open", false): return
	Game.flags["hangar_open"] = true
	Net.send("hangar")
	Sfx.play_at("door", landmarks.hangar_door.global_position, 8.0, 0.4)
	var tw := create_tween()
	tw.tween_property(landmarks.hangar_door, "position:y", landmarks.hangar_door.position.y + 14.0, 6.0)
	var tw2 := create_tween()
	tw2.tween_property(landmarks.outside_hangar_door, "position:y", landmarks.outside_hangar_door.position.y + 12.0, 6.0)
	Game.toast(L.t("hangar_opening"), "story")

## Player chose to keep the plane on the island
func spawn_free_plane(p: Player) -> void:
	if aircraft == null:
		aircraft = Aircraft.new()
		add_child(aircraft)
		aircraft.exited.connect(_on_plane_exit)
	underground = false
	Game.player_indoors = false
	_set_underground(false)
	var hp := terrain.hangar_pos
	aircraft.global_position = Vector3(hp.x, terrain.get_height(hp.x, hp.z + 2.0), hp.z + 2.0)
	aircraft.rotation = Vector3(0, PI, 0)
	aircraft._yaw = PI
	board_plane(p)

func board_plane(p: Player) -> void:
	flying = true
	p.visible = false
	p.input_locked = true
	p.process_mode = Node.PROCESS_MODE_DISABLED
	aircraft.enter(p)

func _on_plane_exit() -> void:
	flying = false
	var p: Player = Game.player
	p.process_mode = Node.PROCESS_MODE_INHERIT
	p.visible = true
	p.input_locked = false
	p.global_position = aircraft.global_position + aircraft.global_transform.basis.x * 3.0 + Vector3(0, 1, 0)
	p.cam.current = true

# ------------------------------------------------------------------ wildlife
func _process(delta: float) -> void:
	if Game.in_menu or Game.paused or Game.player == null: return
	if Game.sleeping: return
	Game.advance_time(delta)
	sky.cam = get_viewport().get_camera_3d()
	_spawn_t -= delta
	if _spawn_t <= 0.0:
		_spawn_t = 2.0
		_manage_wildlife()
	_disc_t -= delta
	if _disc_t <= 0.0:
		_disc_t = 1.0
		_discoveries()
		if not underground: reveal(Game.player.global_position, 110.0 + clampf((Game.player.global_position.y - 40.0) * 0.6, 0.0, 260.0))
		Music.set_combat(_threatened())
	_bird_t -= delta
	if _bird_t <= 0.0:
		_bird_t = randf_range(7.0, 22.0)
		var pp: Vector3 = Game.player.global_position
		if not underground and Game.daylight > 0.4 and pp.y < 180.0 and forest.terrain.forest_density(pp.x, pp.z) > 0.25:
			var off := Vector3(randf_range(-25, 25), randf_range(6, 14), randf_range(-25, 25))
			Sfx.play_at("bird", pp + off, -6.0, randf_range(0.9, 1.15))
	_ambience(delta)

func _ambience(delta: float) -> void:
	var pp: Vector3 = Game.player.global_position
	var high := smoothstep(120.0, 350.0, pp.y)
	var shore := 1.0 - smoothstep(30.0, 140.0, absf(terrain.get_height(pp.x, pp.z)) + maxf(pp.distance_to(terrain.ship_pos) - 200.0, 0.0) * 0.0 + (0.0 if pp.y < 12.0 else 60.0))
	var targets := {
		"wind": lerpf(-26.0, -6.0, maxf(high, sky.wind * 0.4)) if not underground else -60.0,
		"rain": (-12.0 if sky.rain_amount > 0.1 else -80.0) if not underground else -80.0,
		"forest": (-20.0 if Game.daylight > 0.4 and pp.y < 150.0 else -60.0) if not underground else -80.0,
		"ocean": lerpf(-60.0, -10.0, shore) if not underground else -80.0,
	}
	for k in targets.keys():
		var pl: AudioStreamPlayer = _amb[k]
		pl.volume_db = move_toward(pl.volume_db, targets[k], delta * 20.0)

var _bird_t := 5.0

func _threatened() -> bool:
	var pp: Vector3 = Game.player.global_position
	for c in creatures:
		if is_instance_valid(c) and c.is_hostile() and c.state in ["chase", "attack"] and c.global_position.distance_to(pp) < 40.0:
			return true
	return false

func _exp_init() -> void:
	if explored.size() != EXP_RES * EXP_RES:
		explored.resize(EXP_RES * EXP_RES)
		explored.fill(0)

## Mark the area around a point as explored (radius grows with altitude: you see further from up high)
func reveal(p: Vector3, radius: float) -> void:
	_exp_init()
	var cell := Terrain.SIZE / EXP_RES
	var ci := int((p.x + Terrain.HALF) / cell); var cj := int((p.z + Terrain.HALF) / cell)
	var r := int(ceil(radius / cell))
	for j in range(maxi(cj - r, 0), mini(cj + r + 1, EXP_RES)):
		for i in range(maxi(ci - r, 0), mini(ci + r + 1, EXP_RES)):
			var d := Vector2(i - ci, j - cj).length() * cell
			if d <= radius:
				var v := int(clampf((1.0 - d / radius) * 2.0, 0.0, 1.0) * 255.0)
				var k := j * EXP_RES + i
				if v > explored[k]:
					explored[k] = v
					_exp_dirty = true

func is_explored(p: Vector3) -> bool:
	_exp_init()
	var cell := Terrain.SIZE / EXP_RES
	var i := clampi(int((p.x + Terrain.HALF) / cell), 0, EXP_RES - 1); var j := clampi(int((p.z + Terrain.HALF) / cell), 0, EXP_RES - 1)
	return explored[j * EXP_RES + i] > 60

func explored_texture() -> ImageTexture:
	_exp_init()
	if _exp_dirty or _exp_tex == null:
		_exp_img = Image.create_from_data(EXP_RES, EXP_RES, false, Image.FORMAT_L8, explored)
		if _exp_tex == null: _exp_tex = ImageTexture.create_from_image(_exp_img)
		else: _exp_tex.update(_exp_img)
		_exp_dirty = false
	return _exp_tex

func _discoveries() -> void:
	var pp: Vector3 = Game.player.global_position
	if not Game.flags.get("found_plane", false) and pp.distance_to(terrain.plane_pos) < 28.0:
		Game.flags["found_plane"] = true; Game.unlock("plane"); Game.toast(L.t("disc_plane"), "story"); Music.event("discovery")
	if not Game.flags.get("found_temple", false) and pp.distance_to(terrain.temple_pos) < 32.0:
		Game.flags["found_temple"] = true; Game.unlock("temple"); Game.toast(L.t("disc_temple"), "story"); Music.event("mystery")
	if not Game.flags.get("found_camp", false) and pp.distance_to(terrain.camp_pos) < 40.0:
		Game.flags["found_camp"] = true; Game.toast(L.t("disc_camp"), "story"); Music.event("night")
	if not Game.flags.get("found_cabin", false) and pp.distance_to(terrain.cabin_pos) < 20.0:
		Game.flags["found_cabin"] = true; Game.toast(L.t("disc_cabin"), "story")
	if not Game.flags.get("found_cave", false) and pp.distance_to(terrain.cave_pos) < 25.0:
		Game.flags["found_cave"] = true; Game.toast(L.t("disc_cave"), "story")

func _manage_wildlife() -> void:
	if Net.is_client():
		for c in creatures.duplicate():
			if not is_instance_valid(c): creatures.erase(c)
		return
	var everyone: Array = Net.player_positions()
	if everyone.is_empty(): everyone = [Game.player.global_position]
	var pp: Vector3 = everyone[randi() % everyone.size()]
	# cull (only when far from every player)
	for c in creatures.duplicate():
		if not is_instance_valid(c):
			creatures.erase(c); continue
		var nearest := 1e9
		for q in everyone: nearest = minf(nearest, c.global_position.distance_to(q))
		var far = nearest > 280.0 and c.species != "creature"
		if far or (c.state == "dead" and c.dead_time > 300.0):
			creatures.erase(c); c.queue_free()
	if underground: return
	var counts := {}
	for c in creatures: counts[c.species] = int(counts.get(c.species, 0)) + 1
	var want := {"deer": 6, "rabbit": 6, "wolf": 3 if Game.is_night() else 1, "bear": 1}
	for sp in want.keys():
		if int(counts.get(sp, 0)) < want[sp]:
			var n := 3 if sp == "wolf" else 1
			var pos := _spawn_point(pp, sp)
			if pos == Vector3.INF: continue
			_pack += 1
			for i in n:
				var c := Creature.new()
				c.setup(sp, pos + Vector3(randf_range(-3, 3), 0.5, randf_range(-3, 3)))
				if sp == "wolf": c.pack_id = _pack
				c.net_id = Net.next_cid()
				add_child(c); creatures.append(c)
	# temple creatures stay in their camp
	var camp_n := int(counts.get("creature", 0))
	var max_camp := 5 + mini(Game.day / 2, 4)
	if camp_n < max_camp and pp.distance_to(terrain.camp_pos) > 70.0:
		var sp2: Vector3 = landmarks.camp_spawns[randi() % landmarks.camp_spawns.size()]
		var cr := Creature.new()
		cr.setup("creature", sp2 + Vector3(0, 0.5, 0), terrain.camp_pos)
		cr.home_radius = 45.0 if not Game.is_night() else 180.0
		cr.net_id = Net.next_cid()
		add_child(cr); creatures.append(cr)
	# at night some creatures roam out towards the player
	if Game.is_night() and Game.day >= 2:
		for c in creatures:
			if c.species == "creature": c.home_radius = 220.0

func _spawn_point(pp: Vector3, sp: String) -> Vector3:
	for attempt in 8:
		var a := randf() * TAU
		var r := randf_range(90.0, 180.0)
		var x := pp.x + cos(a) * r; var z := pp.z + sin(a) * r
		if absf(x) > 1000 or absf(z) > 1000: continue
		var h := terrain.get_height(x, z)
		if h < 3.0 or terrain.is_lake(x, z): continue
		if sp == "rabbit" or sp == "deer":
			if h > Terrain.SNOW_LINE: continue
		if sp == "bear" and h > Terrain.SNOW_LINE + 40.0: continue
		return Vector3(x, h + 0.5, z)
	return Vector3.INF

# ------------------------------------------------------------------ save
func serialize() -> Dictionary:
	var st := []
	for s in structures.values(): st.append(s.serialize())
	return {"forest": forest.serialize(), "landmarks": landmarks.serialize(), "structures": st,
		"next_uid": next_uid, "weather": sky.weather, "underground": underground,
		"explored": Marshalls.raw_to_base64(explored)}

func restore(d: Dictionary) -> void:
	forest.restore(d.get("forest", {}))
	landmarks.restore(d.get("landmarks", {}))
	for sd in d.get("structures", []):
		_make_structure(sd)
	next_uid = int(d.get("next_uid", next_uid))
	if d.has("explored"):
		explored = Marshalls.base64_to_raw(d.explored)
		_exp_dirty = true
	sky.set_weather(d.get("weather", "clear"))
	if Game.flags.get("bunker_open", false): open_bunker_door(false)
	if Game.flags.get("hangar_open", false):
		landmarks.hangar_door.position.y += 14.0
		landmarks.outside_hangar_door.position.y += 12.0
	if d.get("underground", false):
		underground = true; Game.player_indoors = true; _set_underground(true)

# ------------------------------------------------------------------ multiplayer helpers
func _make_structure(sd: Dictionary) -> Structure:
	var s := Structure.new()
	var o: Array = sd.o
	s.bp = sd.bp; s.uid = int(sd.uid)
	s.remaining = {}
	for k in sd.rem.keys(): s.remaining[k] = int(sd.rem[k])
	s.built = sd.built
	s.state = sd.state
	add_child(s)
	s.global_transform = Transform3D(Basis(Vector3.UP, sd.r), Vector3(o[0], o[1], o[2]))
	s.set_meta("kind", "blueprint" if not s.built else s.bp)
	if not s.built: s.set_meta("blueprint", true)
	structures[s.uid] = s
	return s

func net_new_structure(sd: Dictionary) -> void:
	if structures.has(int(sd.uid)): return
	_make_structure(sd)

func net_sync_structure(uid: int, rem: Dictionary, built: bool, st: Dictionary) -> void:
	var s: Structure = structures.get(uid)
	if s == null or not is_instance_valid(s): return
	s.apply_net(rem, built, st)

func net_delete_structure(uid: int) -> void:
	var s: Structure = structures.get(uid)
	structures.erase(uid)
	if s and is_instance_valid(s): s.queue_free()

## another player took a pickup: remove our copy of it
func net_take(pickup_id: int, drop_id: String, item: String, pos: Vector3) -> void:
	if pickup_id >= 0:
		forest.taken[pickup_id] = true
		if forest.pickup_nodes.has(pickup_id):
			forest.pickup_nodes[pickup_id].queue_free()
			forest.pickup_nodes.erase(pickup_id)
		return
	if drop_id != "" and forest.drops.has(drop_id):
		var dn: Pickup = forest.drops[drop_id]
		forest.drops.erase(drop_id)
		if is_instance_valid(dn): dn.take()
		return
	# landmark items without an id: the same item lying at the same spot
	for n in get_tree().get_nodes_in_group("pickups"):
		var pk := n as Pickup
		if pk and pk.item == item and pk.global_position.distance_to(pos) < 1.0:
			pk.take()
			return
