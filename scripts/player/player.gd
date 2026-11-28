class_name Player
extends CharacterBody3D
## First-person survivor: movement, survival stats, tools, interaction.

signal died

const WALK := 4.3
const SPRINT := 7.6
const CROUCH := 2.2
const SWIM := 2.8
const JUMP := 5.2
const GRAVITY := 18.0

var head: Node3D
var cam: Camera3D
var hands: Node3D
var held: MeshInstance3D
var arm_mi: MeshInstance3D
var torch_light: OmniLight3D
var ray: RayCast3D
var builder: Builder

# survival stats (0..100)
var health := 100.0
var food := 85.0
var water := 80.0
var warmth := 80.0
var wet := 0.0
var stamina := 100.0
var body_temp_c := 37.0
var ambient_c := 10.0
var near_fire := 0.0
var sheltered := false
var swimming := false
var dead := false
var crouching := false
var aiming := false

var inventory := {"axe": 1, "knife": 1, "flint": 1}
var equipped := "axe"
var wearing := {}
var torch_lit := false
var torch_fuel := 0.0

var yaw := 0.0
var pitch := 0.0
var _bob := 0.0
var _swing := 0.0
var _swing_cd := 0.0
var _step_t := 0.0
var _interact_hold := 0.0
var _hurt_t := 0.0
var _peak_checked := false
var _last_ground_y := 0.0
var _air_time := 0.0
var _fall_start := 0.0
var look_target: Object = null
var look_point := Vector3.ZERO
var prompt := ""
var input_locked := false
var recoil := 0.0
var zoom := 0.0

const TOOL_ORDER := ["axe", "knife", "flint", "spear", "bow", "torch", "rifle"]

func _ready() -> void:
	collision_layer = 8
	collision_mask = 1 | 4
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.5
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new(); cap.radius = 0.35; cap.height = 1.8
	cs.shape = cap; cs.position = Vector3(0, 0.9, 0)
	add_child(cs)
	head = Node3D.new(); head.position = Vector3(0, 1.65, 0); add_child(head)
	cam = Camera3D.new(); cam.fov = Game.fov; cam.near = 0.05; cam.far = 3000.0
	head.add_child(cam)
	hands = Node3D.new(); cam.add_child(hands)
	held = MeshInstance3D.new(); hands.add_child(held)
	held.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arm_mi = MeshInstance3D.new(); arm_mi.mesh = Mk.arm(); hands.add_child(arm_mi)
	arm_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	torch_light = OmniLight3D.new()
	torch_light.light_color = Color(1.0, 0.62, 0.3); torch_light.omni_range = 14.0; torch_light.light_energy = 0.0
	torch_light.shadow_enabled = false
	torch_light.position = Vector3(0.25, 0.1, -0.5)
	cam.add_child(torch_light)
	ray = RayCast3D.new()
	ray.target_position = Vector3(0, 0, -3.2)
	ray.collision_mask = 1 | 2 | 4
	ray.collide_with_areas = true
	cam.add_child(ray)
	builder = Builder.new()
	builder.player = self
	add_child(builder)
	equip(equipped)

func _unhandled_input(event: InputEvent) -> void:
	if dead or input_locked or Game.in_menu: return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens := Game.mouse_sensitivity * (0.35 if zoom > 0.5 else 1.0)
		yaw -= event.relative.x * sens
		pitch -= event.relative.y * sens * (-1.0 if Game.invert_y else 1.0)
		pitch = clampf(pitch, -1.5, 1.5)
	if event.is_action_pressed("next_tool"):
		if builder.active: builder.rotate_ghost(1)
		else: cycle_tool(1)
	elif event.is_action_pressed("prev_tool"):
		if builder.active: builder.rotate_ghost(-1)
		else: cycle_tool(-1)
	for i in 8:
		if event.is_action_pressed("slot_%d" % (i + 1)):
			var tools := owned_tools()
			if i < tools.size(): equip(tools[i])
	if event.is_action_pressed("torch_toggle"):
		if inventory.has("torch"): equip("torch")
	if event.is_action_pressed("eat"):
		quick_eat()

func owned_tools() -> Array:
	var out := []
	for t in TOOL_ORDER:
		if inventory.get(t, 0) > 0: out.append(t)
	return out

func cycle_tool(dir: int) -> void:
	var tools := owned_tools()
	if tools.is_empty(): return
	var i := tools.find(equipped)
	i = (i + dir + tools.size()) % tools.size()
	equip(tools[i])

func equip(t: String) -> void:
	if t != "" and inventory.get(t, 0) <= 0: t = ""
	equipped = t
	zoom = 0.0
	held.mesh = Pickup.mesh_for(t) if t != "" else null
	held.transform = _hold_transform(t)
	torch_lit = t == "torch"
	if torch_lit and torch_fuel <= 0.0: torch_fuel = 180.0
	if is_instance_valid(Game.hud): Game.hud.refresh_hotbar()

const GRIPS := {"axe": Vector3(0, 0.02, 0), "knife": Vector3(0, 0.05, 0), "flint": Vector3(0, 0, 0), "spear": Vector3(0, -0.25, 0),
	"bow": Vector3(0, 0, 0), "torch": Vector3(0, 0.02, 0), "rifle": Vector3(0, -0.06, 0.12), "": Vector3(0, 0, 0)}

func _hold_transform(t: String) -> Transform3D:
	match t:
		"axe": return Transform3D(Basis.from_euler(Vector3(-0.25, 0.55, -0.2)).scaled(Vector3.ONE * 0.8), Vector3(0.33, -0.43, -0.62))
		"knife": return Transform3D(Basis.from_euler(Vector3(-0.9, 0.6, 0.0)), Vector3(0.26, -0.28, -0.45))
		"flint": return Transform3D(Basis.from_euler(Vector3(0.3, 0.6, 0.2)).scaled(Vector3.ONE * 1.4), Vector3(0.26, -0.27, -0.45))
		"spear": return Transform3D(Basis.from_euler(Vector3(-1.45, 0.0, 0.05)), Vector3(0.3, -0.3, -0.3))
		"bow": return Transform3D(Basis.from_euler(Vector3(0.0, 0.0, 0.25)), Vector3(-0.15, -0.2, -0.5))
		"torch": return Transform3D(Basis.from_euler(Vector3(-0.25, 0.0, 0.15)), Vector3(0.3, -0.45, -0.55))
		"rifle": return Transform3D(Basis.from_euler(Vector3(0.0, 0.0, 0.0)), Vector3(0.2, -0.22, -0.35))
	return Transform3D()

# ------------------------------------------------------------------ inventory
func add_item(id: String, n: int = 1, quiet: bool = false) -> int:
	var cap := Items.stack_of(id)
	var have: int = inventory.get(id, 0)
	var add := mini(n, cap - have)
	if add <= 0:
		if not quiet: Game.toast(L.t("inv_full") % L.item(id), "warn")
		return 0
	inventory[id] = have + add
	if not quiet:
		Game.toast("+%d %s" % [add, L.item(id)], "item")
		Sfx.play("pickup_stone" if id == "stone" else ("rustle" if id in ["fiber", "herbs", "berries"] else "pickup"), -4.0)
	Game.emit_signal("inventory_changed")
	if Items.info(id).type in ["tool", "weapon"] and is_instance_valid(Game.hud): Game.hud.refresh_hotbar()
	if id == "solar_panel": Game.unlock("solar")
	return add

func has(id: String, n: int = 1) -> bool:
	return inventory.get(id, 0) >= n

func remove_item(id: String, n: int = 1) -> bool:
	if not has(id, n): return false
	inventory[id] -= n
	if inventory[id] <= 0:
		inventory.erase(id)
		if equipped == id: equip("")
	Game.emit_signal("inventory_changed")
	return true

func consume(id: String) -> void:
	var inf := Items.info(id)
	if not has(id): return
	match inf.type:
		"food":
			remove_item(id)
			food = minf(food + float(inf.get("food", 0)), 100.0)
			water = clampf(water + float(inf.get("water", 0)), 0.0, 100.0)
			if inf.get("raw", false):
				if randf() < 0.35:
					health -= 6.0; Game.toast(L.t("raw_sick"), "warn")
			Sfx.play("eat")
		"drink":
			remove_item(id)
			water = minf(water + float(inf.get("water", 0)), 100.0)
			Sfx.play("drink")
		"medical":
			remove_item(id)
			health = minf(health + float(inf.get("heal", 0)), 100.0)
			Sfx.play("pickup")
		"wearable":
			if wearing.has(id): wearing.erase(id)
			else: wearing[id] = true
			Game.toast(L.t("worn") if wearing.has(id) else L.t("unworn"), "info")
		"tool", "weapon":
			if id == "sleeping_bag": use_sleeping_bag()
			elif id == "waterskin": drink_waterskin()
			else: equip(id)
		"note":
			if is_instance_valid(Game.hud): Game.hud.show_note(id)
		"map":
			if is_instance_valid(Game.hud): Game.hud.open_map()
	Game.emit_signal("inventory_changed")

func quick_eat() -> void:
	for id in ["cooked_meat", "cooked_fish", "canned_food", "mre", "energy_bar", "dried_meat", "berries", "mushroom"]:
		if has(id):
			consume(id); return
	Game.toast(L.t("no_food"), "warn")

var waterskin_fill := 0.0
func drink_waterskin() -> void:
	if waterskin_fill <= 0.0:
		Game.toast(L.t("waterskin_empty"), "warn"); return
	var d := minf(waterskin_fill, 100.0 - water)
	water += d; waterskin_fill -= d
	Sfx.play("drink")

func use_sleeping_bag() -> void:
	if Game.world.enemies_near(global_position, 25.0):
		Game.toast(L.t("cant_sleep_enemies"), "warn"); return
	Game.world.sleep_until_morning(self, "sleeping_bag")

# ------------------------------------------------------------------ main loop
func _physics_process(delta: float) -> void:
	if Game.in_menu or Game.paused: return
	if dead: return
	_look_input(delta)
	_move(delta)
	_update_stats(delta)
	_update_interaction(delta)
	_update_hands(delta)
	RenderingServer.global_shader_parameter_set("g_player_pos", global_position)

func _look_input(delta: float) -> void:
	var lx := Input.get_axis("look_left", "look_right")
	var ly := Input.get_axis("look_up", "look_down")
	if absf(lx) > 0.1 or absf(ly) > 0.1:
		yaw -= lx * 2.6 * delta
		pitch -= ly * 2.0 * delta * (-1.0 if Game.invert_y else 1.0)
		pitch = clampf(pitch, -1.5, 1.5)
	rotation.y = yaw
	head.rotation.x = pitch + recoil
	recoil = move_toward(recoil, 0.0, delta * 0.6)
	var target_fov := Game.fov
	if equipped == "rifle" and Input.is_action_pressed("aim") and not input_locked: target_fov = 14.0
	elif Input.is_action_pressed("aim") and equipped == "bow": target_fov = Game.fov - 15.0
	cam.fov = lerpf(cam.fov, target_fov, delta * 10.0)
	zoom = 1.0 if cam.fov < 30.0 else 0.0
	hands.visible = zoom < 0.5

func _move(delta: float) -> void:
	var wl: float = Game.world.water_level(global_position)
	swimming = global_position.y < wl - 1.25
	var input := Vector2.ZERO
	if not input_locked:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := (transform.basis * Vector3(input.x, 0, input.y))
	if dir.length() > 1.0: dir = dir.normalized()
	crouching = Input.is_action_pressed("crouch") and not swimming and not input_locked
	var sprinting := Input.is_action_pressed("sprint") and input.y < -0.1 and stamina > 3.0 and not crouching and not input_locked
	var speed := WALK
	if sprinting: speed = SPRINT
	if crouching: speed = CROUCH
	if wet > 70.0: speed *= 0.95
	if warmth < 20.0: speed *= 0.85
	if health < 25.0: speed *= 0.85
	head.position.y = lerpf(head.position.y, 1.0 if crouching else 1.65, delta * 10.0)
	if swimming:
		speed = SWIM * (1.4 if sprinting else 1.0)
		var target_v := dir * speed
		velocity.x = lerpf(velocity.x, target_v.x, delta * 3.0)
		velocity.z = lerpf(velocity.z, target_v.z, delta * 3.0)
		var surface := wl - 1.45
		velocity.y = lerpf(velocity.y, (surface - global_position.y) * 2.0, delta * 4.0)
		if Input.is_action_pressed("jump"): velocity.y = 2.0
		wet = 100.0
		if sprinting: stamina -= delta * 8.0
	else:
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
			_air_time += delta
		else:
			if _air_time > 0.0:
				var fall := _fall_start - global_position.y
				if fall > 6.0:
					damage((fall - 6.0) * 7.0, "fall")
				_air_time = 0.0
			_fall_start = global_position.y
			if Input.is_action_just_pressed("jump") and not input_locked and stamina > 8.0:
				velocity.y = JUMP; stamina -= 8.0
		if is_on_floor(): _fall_start = global_position.y
		var accel := 12.0 if is_on_floor() else 2.5
		velocity.x = lerpf(velocity.x, dir.x * speed, delta * accel)
		velocity.z = lerpf(velocity.z, dir.z * speed, delta * accel)
		if sprinting and dir.length() > 0.1: stamina -= delta * 11.0
	move_and_slide()
	# terrain safety net
	var th: float = Game.world.ground_height(global_position)
	if global_position.y < th - 2.0 and not Game.player_indoors:
		global_position.y = th + 0.5; velocity.y = 0.0
	# footsteps
	var hv := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and hv > 0.5:
		_bob += delta * hv * 1.9
		_step_t -= delta * hv
		if _step_t <= 0.0:
			_step_t = 2.4
			var snow := global_position.y > Terrain.SNOW_LINE - 10.0
			var stone := Game.player_indoors or get_floor_normal().y < 0.8
			var nm := "step_snow" if snow else ("step_stone" if stone else "step")
			Sfx.play(nm, -16.0 if crouching else -9.0, randf_range(0.9, 1.1))
	if not _peak_checked and global_position.y > Game.world.terrain.peak_world.y - 12.0 and Game.world.terrain.peak_world.distance_to(global_position) < 60.0:
		_peak_checked = true
		Game.unlock("summit")
		Music.event("summit")

func _update_stats(delta: float) -> void:
	var sprint_mul := 1.6 if Input.is_action_pressed("sprint") else 1.0
	var cold_mul := 1.25 if warmth < 35.0 else 1.0
	water -= delta * 0.075 * sprint_mul
	food -= delta * 0.045 * sprint_mul * cold_mul
	var info: Dictionary = Game.world.climate_at(global_position, self)
	ambient_c = info.temp
	near_fire = info.fire
	sheltered = info.shelter
	# wetness
	if Game.raining and not sheltered and not Game.player_indoors: wet = minf(wet + delta * 2.2, 100.0)
	elif not swimming:
		wet = maxf(wet - delta * (0.45 + near_fire * 4.0 + (0.4 if Game.daylight > 0.5 else 0.0)), 0.0)
	# warmth: effective felt temperature
	var felt := ambient_c - wet * 0.12 + near_fire * 28.0 + (6.0 if sheltered else 0.0)
	if wearing.has("fur_coat"): felt += 12.0
	if torch_lit and equipped == "torch": felt += 3.0
	if Input.is_action_pressed("sprint") and velocity.length() > 3.0: felt += 4.0
	var target := clampf(50.0 + (felt - 8.0) * 4.0, 0.0, 100.0)
	var rate := 0.55 if target < warmth else 1.6
	warmth = move_toward(warmth, target, delta * rate)
	# stamina
	var stam_regen := 9.0 * (0.5 if food < 15.0 or water < 15.0 else 1.0) * (0.6 if warmth < 25.0 else 1.0)
	if not Input.is_action_pressed("sprint"): stamina = minf(stamina + delta * stam_regen, 100.0)
	stamina = maxf(stamina, 0.0)
	# health
	if food <= 0.0: food = 0.0; health -= delta * 0.35
	if water <= 0.0: water = 0.0; health -= delta * 0.5
	if warmth < 15.0: health -= delta * (15.0 - warmth) * 0.05
	if food > 40.0 and water > 40.0 and warmth > 35.0 and health < 100.0:
		health = minf(health + delta * 0.12, 100.0)
	if swimming and stamina <= 0.0: health -= delta * 4.0
	# torch
	if torch_lit and equipped == "torch":
		torch_fuel -= delta
		torch_light.light_energy = lerpf(torch_light.light_energy, 2.2 + sin(Time.get_ticks_msec() * 0.02) * 0.25 + randf() * 0.2, 0.3)
		if torch_fuel <= 0.0:
			remove_item("torch"); Game.toast(L.t("torch_out"), "warn")
	else:
		torch_light.light_energy = move_toward(torch_light.light_energy, 0.0, delta * 8.0)
	_hurt_t = maxf(_hurt_t - delta, 0.0)
	Music.set_heartbeat(health)
	if health <= 0.0: die()

func damage(amount: float, source: String = "") -> void:
	if dead: return
	health -= amount
	_hurt_t = 0.4
	Sfx.play("hurt", -4.0, randf_range(0.9, 1.1))
	if is_instance_valid(Game.hud): Game.hud.flash_damage()
	if health <= 0.0: die()

func die() -> void:
	if dead: return
	dead = true
	health = 0.0
	emit_signal("died")

func revive_at(pos: Vector3) -> void:
	dead = false
	global_position = pos
	health = 60.0; food = maxf(food, 40.0); water = maxf(water, 40.0); warmth = 70.0; wet = 0.0; stamina = 100.0
	velocity = Vector3.ZERO

# ------------------------------------------------------------------ interaction
func _update_interaction(delta: float) -> void:
	prompt = ""
	look_target = null
	if input_locked: return
	if builder.active:
		builder.update_ghost(self)
		prompt = builder.prompt()
		if Input.is_action_just_pressed("attack"): builder.place()
		if Input.is_action_just_pressed("cancel") or Input.is_action_just_pressed("aim"): builder.cancel()
		return
	ray.force_raycast_update()
	if ray.is_colliding():
		look_target = ray.get_collider()
		look_point = ray.get_collision_point()
		prompt = Game.world.prompt_for(look_target, self)
	else:
		# water surface check for drinking
		var o := cam.global_position
		var d := -cam.global_transform.basis.z
		var wl: float = Game.world.water_level(o)
		if d.y < -0.2:
			var t := (wl - o.y) / d.y
			if t > 0.0 and t < 3.5:
				var hp := o + d * t
				if Game.world.ground_height(hp) < wl - 0.05:
					look_point = hp
					prompt = L.t("drink") if Game.world.is_fresh_water(hp) else L.t("salt_water")
					if Input.is_action_just_pressed("interact") and Game.world.is_fresh_water(hp):
						water = minf(water + 25.0, 100.0)
						Sfx.play("drink")
						if inventory.has("waterskin"): waterskin_fill = 100.0
	if Input.is_action_just_pressed("interact") and look_target:
		Game.world.interact(look_target, self)
		_interact_hold = 0.0
	elif Input.is_action_pressed("interact") and look_target and look_target.has_meta("blueprint"):
		_interact_hold += delta
		if _interact_hold > 0.25:
			_interact_hold = 0.12
			Game.world.interact(look_target, self)
	_swing_cd -= delta
	if Input.is_action_pressed("attack") and _swing_cd <= 0.0 and not swimming:
		_attack()

func _attack() -> void:
	match equipped:
		"axe", "knife", "spear", "":
			var stam := 9.0 if equipped == "axe" else 5.0
			if stamina < stam * 0.5: return
			stamina -= stam
			_swing = 1.0
			_swing_cd = {"axe": 0.75, "knife": 0.45, "spear": 0.7, "": 0.6}[equipped]
			Sfx.play("swing", -10.0, randf_range(0.9, 1.2))
			get_tree().create_timer(0.18).timeout.connect(_melee_hit)
		"bow":
			if not has("arrow"): Game.toast(L.t("no_arrows"), "warn"); _swing_cd = 0.5; return
			remove_item("arrow")
			_swing_cd = 0.9
			Game.world.fire_projectile(cam.global_position, -cam.global_transform.basis.z, 55.0, 45.0, self, "arrow")
			Sfx.play("swing", -2.0, 1.6)
		"rifle":
			if not has("rifle_ammo"): Game.toast(L.t("no_ammo"), "warn"); _swing_cd = 0.5; Sfx.play("error"); return
			remove_item("rifle_ammo")
			_swing_cd = 1.3
			recoil = 0.08
			Sfx.play("gunshot", 0.0, randf_range(0.95, 1.05))
			Game.world.hitscan(cam.global_position, -cam.global_transform.basis.z, 600.0, 140.0, self)
			Game.world.alert_noise(global_position, 140.0)
		"flint":
			_swing = 0.6; _swing_cd = 0.6
			Sfx.play("ignite", -6.0)
			if look_target: Game.world.interact(look_target, self, "ignite")
		"torch":
			_swing = 0.8; _swing_cd = 0.6
			get_tree().create_timer(0.15).timeout.connect(_melee_hit)

func _melee_hit() -> void:
	var o := cam.global_position
	var d := -cam.global_transform.basis.z
	var reach := 2.9 if equipped != "spear" else 3.6
	var q := PhysicsRayQueryParameters3D.create(o, o + d * reach, 1 | 2 | 4)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty(): return
	var dmg := {"axe": 22.0, "knife": 14.0, "spear": 26.0, "torch": 9.0, "": 4.0}.get(equipped, 4.0)
	Game.world.melee(hit.collider, hit.position, dmg, equipped, self)

func _update_hands(delta: float) -> void:
	var hv := Vector2(velocity.x, velocity.z).length()
	var bob := Vector3(sin(_bob) * 0.012, -absf(cos(_bob)) * 0.016, 0) * clampf(hv / 4.0, 0.0, 1.5)
	cam.position = Vector3(0, -absf(cos(_bob)) * 0.03 * clampf(hv / 5.0, 0.0, 1.2), 0)
	_swing = move_toward(_swing, 0.0, delta * 2.6)
	var s := _swing
	var sw := Basis()
	var off := Vector3.ZERO
	if s > 0.0:
		var ph := 1.0 - s
		var k := sin(ph * PI)
		if equipped == "spear":
			off = Vector3(0, 0, -0.35 * k)
		else:
			sw = Basis(Vector3.RIGHT, -k * 1.2 + 0.25 * sin(ph * PI * 2.0)) * Basis(Vector3.FORWARD, k * 0.3)
			off = Vector3(-0.08 * k, 0.05 * k, -0.1 * k)
	var base := _hold_transform(equipped)
	held.transform = Transform3D(sw * base.basis, base.origin + bob + off)
	# arm from the grip towards the shoulder (bottom right of view)
	var grip: Vector3 = held.transform * GRIPS.get(equipped, Vector3.ZERO)
	if equipped == "": grip = Vector3(0.28, -0.3, -0.45) + bob + off
	var shoulder := Vector3(0.42, -0.75, 0.25) + bob * 0.5
	var dir := shoulder - grip
	arm_mi.transform = Transform3D(Basis.looking_at(dir, Vector3.UP) * Basis.from_scale(Vector3(1, 1, dir.length())), grip)
	arm_mi.visible = equipped != "rifle"
	if _hurt_t > 0.0:
		cam.rotation.z = sin(_hurt_t * 40.0) * 0.02 * _hurt_t
	else:
		cam.rotation.z = lerpf(cam.rotation.z, -Input.get_axis("move_left", "move_right") * 0.012, delta * 5.0)

# ------------------------------------------------------------------ save
func serialize() -> Dictionary:
	return {
		"pos": [global_position.x, global_position.y, global_position.z], "yaw": yaw,
		"health": health, "food": food, "water": water, "warmth": warmth, "wet": wet,
		"inv": inventory, "equipped": equipped, "wearing": wearing.keys(), "skin": waterskin_fill,
	}

func restore(d: Dictionary) -> void:
	var p: Array = d.get("pos", [0, 50, 0])
	global_position = Vector3(p[0], p[1], p[2])
	yaw = d.get("yaw", 0.0)
	health = d.get("health", 100.0); food = d.get("food", 80.0); water = d.get("water", 80.0)
	warmth = d.get("warmth", 80.0); wet = d.get("wet", 0.0)
	inventory = {}
	var inv: Dictionary = d.get("inv", {})
	for k in inv.keys(): inventory[k] = int(inv[k])
	wearing = {}
	for w in d.get("wearing", []): wearing[w] = true
	waterskin_fill = d.get("skin", 0.0)
	equip(d.get("equipped", "axe"))
