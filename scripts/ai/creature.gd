class_name Creature
extends CharacterBody3D
## Animals and hostile temple creatures. Species-driven behaviour:
## deer/rabbit flee (deer may charge when surprised), wolves hunt in packs,
## bears defend their space, temple creatures guard their camp and roam at night.

const SPECIES := {
	"deer": {"hp": 50.0, "walk": 1.6, "run": 9.5, "dmg": 12.0, "loot": {"raw_meat": 3, "hide": 2, "bone": 2}, "sense": 26.0, "size": 1.0},
	"rabbit": {"hp": 10.0, "walk": 1.2, "run": 8.0, "dmg": 0.0, "loot": {"raw_meat": 1, "hide": 1}, "sense": 14.0, "size": 0.35},
	"wolf": {"hp": 60.0, "walk": 2.2, "run": 8.6, "dmg": 10.0, "loot": {"raw_meat": 2, "hide": 1, "bone": 2}, "sense": 40.0, "size": 0.9},
	"bear": {"hp": 230.0, "walk": 1.5, "run": 7.8, "dmg": 28.0, "loot": {"raw_meat": 6, "hide": 4, "bone": 4}, "sense": 16.0, "size": 1.6},
	"creature": {"hp": 90.0, "walk": 1.7, "run": 6.6, "dmg": 14.0, "loot": {"bone": 3, "hide": 1, "cloth": 1, "feather": 3}, "sense": 34.0, "size": 1.0},
}

var species := "deer"
var hp := 50.0
var state := "idle"   # idle, wander, flee, chase, attack, dead, return
var target_pos := Vector3.ZERO
var home := Vector3.ZERO
var home_radius := 60.0
var _t := 0.0
var _think := 0.0
var _attack_cd := 0.0
var _anim := 0.0
var legs: Array[Node3D] = []
var arms: Array[Node3D] = []
var visual: Node3D
var alerted := false
var looted := false
var dead_time := 0.0
var spec: Dictionary
var pack_id := -1
# multiplayer: the host simulates animals, clients show "puppets"
var net_id := 0
var puppet := false
var _net_pos := Vector3.ZERO
var _net_yaw := 0.0
var _hit_by_me := false
var _sound_cd := 0.0

func setup(sp: String, pos: Vector3, home_pos: Vector3 = Vector3.INF) -> void:
	species = sp
	spec = SPECIES[sp]
	hp = spec.hp
	position = pos
	home = pos if home_pos == Vector3.INF else home_pos

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var s: float = spec.size
	var cap := CapsuleShape3D.new()
	if species == "creature":
		cap.radius = 0.35; cap.height = 1.9; cs.position = Vector3(0, 0.95, 0)
	else:
		cap.radius = 0.35 * s; cap.height = 1.6 * s
		cs.rotation.x = PI * 0.5; cs.position = Vector3(0, 0.75 * s, 0)
	cs.shape = cap
	add_child(cs)
	set_meta("kind", "creature")
	visual = Node3D.new(); add_child(visual)
	_build_visual()
	target_pos = position

func _limb(parent: Node3D, from: Vector3, to: Vector3, r: float, col: Color) -> Node3D:
	var pivot := Node3D.new(); pivot.position = from
	var mb := Mk.MB.new()
	mb.cyl(Vector3.ZERO, to - from, r, r * 0.7, 8, col, col.darkened(0.2))
	var mi := MeshInstance3D.new(); mi.mesh = mb.commit(null, _skin_mat(), true)
	pivot.add_child(mi)
	parent.add_child(pivot)
	return pivot

func _skin_mat() -> Material:
	if species == "creature":
		return Mk.tex_mat("bark_pine", 1.5, 0.75, 0.0, true, 2.4)
	return Mk.tex_mat("fur", 3.0, 0.95, 0.0, true, 1.45)

func _build_visual() -> void:
	var mb := Mk.MB.new()
	var nz := FastNoiseLite.new(); nz.frequency = 1.5
	var s: float = spec.size
	match species:
		"deer":
			var c := Color(0.45, 0.32, 0.2)
			mb.blob(Vector3(0, 1.15, 0), Vector3(0.32, 0.36, 0.75), c, 8, 12, nz, 0.08)
			mb.cyl(Vector3(0, 1.3, -0.6), Vector3(0, 1.75, -0.85), 0.14, 0.1, 6, c, c)
			mb.blob(Vector3(0, 1.8, -0.98), Vector3(0.12, 0.13, 0.25), c.darkened(0.1), 4, 6, null, 0.0)
			mb.blob(Vector3(0, 1.15, 0.72), Vector3(0.1, 0.12, 0.08), Color(0.9, 0.88, 0.82), 3, 5, null, 0.0)
			for sd in [-1.0, 1.0]:
				mb.blob(Vector3(sd * 0.12, 1.95, -0.9), Vector3(0.04, 0.1, 0.03), c, 3, 4, null, 0.0)
				var ant := Color(0.75, 0.68, 0.55)
				mb.cyl(Vector3(sd * 0.07, 1.9, -0.92), Vector3(sd * 0.35, 2.4, -0.85), 0.025, 0.015, 4, ant)
				mb.cyl(Vector3(sd * 0.25, 2.2, -0.88), Vector3(sd * 0.2, 2.5, -1.05), 0.02, 0.01, 4, ant)
				mb.cyl(Vector3(sd * 0.35, 2.4, -0.85), Vector3(sd * 0.5, 2.6, -0.7), 0.02, 0.01, 4, ant)
			for p in [Vector3(-0.18, 1.0, -0.5), Vector3(0.18, 1.0, -0.5), Vector3(-0.18, 1.0, 0.5), Vector3(0.18, 1.0, 0.5)]:
				legs.append(_limb(visual, p, Vector3(p.x, 0.0, p.z), 0.06, c.darkened(0.1)))
		"rabbit":
			var c2 := Color(0.6, 0.55, 0.48)
			mb.blob(Vector3(0, 0.22, 0), Vector3(0.14, 0.15, 0.22), c2, 4, 6, nz, 0.05)
			mb.blob(Vector3(0, 0.33, -0.2), Vector3(0.09, 0.09, 0.1), c2, 4, 6, null, 0.0)
			mb.blob(Vector3(-0.04, 0.48, -0.18), Vector3(0.025, 0.1, 0.02), c2, 3, 4, null, 0.0)
			mb.blob(Vector3(0.04, 0.48, -0.18), Vector3(0.025, 0.1, 0.02), c2, 3, 4, null, 0.0)
			mb.blob(Vector3(0, 0.25, 0.22), Vector3(0.05, 0.05, 0.05), Color(0.95, 0.95, 0.95), 3, 4, null, 0.0)
		"wolf":
			var c3 := Color(0.42, 0.42, 0.4)
			mb.blob(Vector3(0, 0.75, 0), Vector3(0.25, 0.3, 0.65), c3, 8, 12, nz, 0.12)
			mb.blob(Vector3(0, 0.95, -0.72), Vector3(0.18, 0.18, 0.2), c3.lightened(0.05), 4, 6, null, 0.0)
			mb.cyl(Vector3(0, 0.9, -0.85), Vector3(0, 0.85, -1.12), 0.08, 0.05, 6, c3.darkened(0.1))
			for sd in [-1.0, 1.0]:
				mb.cyl(Vector3(sd * 0.08, 1.08, -0.75), Vector3(sd * 0.1, 1.25, -0.72), 0.05, 0.0, 4, c3)
			mb.cyl(Vector3(0, 0.8, 0.6), Vector3(0, 0.55, 1.05), 0.09, 0.04, 6, c3)
			for p2 in [Vector3(-0.14, 0.62, -0.42), Vector3(0.14, 0.62, -0.42), Vector3(-0.14, 0.62, 0.42), Vector3(0.14, 0.62, 0.42)]:
				legs.append(_limb(visual, p2, Vector3(p2.x, 0.0, p2.z), 0.05, c3.darkened(0.15)))
			var eye := Mk.MB.new()
			eye.blob(Vector3(-0.08, 1.0, -0.88), Vector3.ONE * 0.025, Color(1, 0.8, 0.3), 2, 4, null, 0.0)
			eye.blob(Vector3(0.08, 1.0, -0.88), Vector3.ONE * 0.025, Color(1, 0.8, 0.3), 2, 4, null, 0.0)
			var emi := MeshInstance3D.new(); emi.mesh = eye.commit(null, Mk.glow_mat(Color(1.0, 0.75, 0.3), 1.5)); visual.add_child(emi)
		"bear":
			var c4 := Color(0.28, 0.2, 0.14)
			mb.blob(Vector3(0, 1.1, 0), Vector3(0.6, 0.65, 1.0), c4, 9, 13, nz, 0.12)
			mb.blob(Vector3(0, 1.35, -0.4), Vector3(0.55, 0.55, 0.5), c4, 5, 8, nz, 0.1)
			mb.blob(Vector3(0, 1.35, -1.1), Vector3(0.32, 0.3, 0.35), c4.lightened(0.05), 5, 7, null, 0.0)
			mb.blob(Vector3(0, 1.25, -1.4), Vector3(0.15, 0.13, 0.15), c4.lightened(0.15), 4, 6, null, 0.0)
			for sd in [-1.0, 1.0]:
				mb.blob(Vector3(sd * 0.22, 1.62, -1.05), Vector3(0.08, 0.08, 0.05), c4, 3, 5, null, 0.0)
			for p3 in [Vector3(-0.32, 0.85, -0.6), Vector3(0.32, 0.85, -0.6), Vector3(-0.32, 0.85, 0.6), Vector3(0.32, 0.85, 0.6)]:
				legs.append(_limb(visual, p3, Vector3(p3.x, 0.0, p3.z), 0.17, c4.darkened(0.1)))
		"creature":
			var skin := Color(0.55, 0.57, 0.5)
			mb.blob(Vector3(0, 1.35, 0), Vector3(0.28, 0.42, 0.2), skin, 5, 7, nz, 0.15)
			mb.blob(Vector3(0, 1.05, 0), Vector3(0.22, 0.2, 0.16), skin.darkened(0.15), 4, 6, nz, 0.1)
			mb.blob(Vector3(0, 1.92, -0.08), Vector3(0.17, 0.21, 0.19), skin.lightened(0.05), 5, 7, nz, 0.12)
			mb.box(Vector3(0, 1.0, 0.0), Vector3(0.48, 0.18, 0.3), Color(0.35, 0.25, 0.16)) # loincloth
			for sd in [-1.0, 1.0]:
				mb.cyl(Vector3(sd * 0.1, 2.05, -0.05), Vector3(sd * 0.32, 2.35, 0.1), 0.03, 0.0, 4, Color(0.8, 0.78, 0.7)) # horns
			for sd2 in [-1.0, 1.0]:
				legs.append(_limb(visual, Vector3(sd2 * 0.12, 0.98, 0), Vector3(sd2 * 0.14, 0.0, 0.05), 0.07, skin.darkened(0.1)))
				arms.append(_limb(visual, Vector3(sd2 * 0.3, 1.68, 0), Vector3(sd2 * 0.36, 0.75, -0.05), 0.055, skin))
			var eye2 := Mk.MB.new()
			eye2.blob(Vector3(-0.07, 1.95, -0.25), Vector3.ONE * 0.035, Color.WHITE, 2, 4, null, 0.0)
			eye2.blob(Vector3(0.07, 1.95, -0.25), Vector3.ONE * 0.035, Color.WHITE, 2, 4, null, 0.0)
			var emi2 := MeshInstance3D.new(); emi2.mesh = eye2.commit(null, Mk.glow_mat(Color(0.3, 1.0, 0.85), 3.0)); visual.add_child(emi2)
	var mi := MeshInstance3D.new()
	mi.mesh = mb.commit(null, _skin_mat(), true)
	visual.add_child(mi)

func is_hostile() -> bool:
	return species in ["wolf", "bear", "creature"] and state != "dead"

func _physics_process(delta: float) -> void:
	if puppet:
		_puppet_step(delta)
		return
	if Game.in_menu or Game.paused: return
	_t += delta
	if state == "dead":
		dead_time += delta
		visual.rotation.z = move_toward(visual.rotation.z, PI * 0.5, delta * 3.0)
		if not is_on_floor(): velocity.y -= 18.0 * delta; move_and_slide()
		return
	_attack_cd -= delta
	_sound_cd -= delta
	_think -= delta
	var player = Net.nearest_target(global_position)
	if _think <= 0.0:
		_think = randf_range(0.25, 0.5)
		_decide(player)
	var spd: float = spec.walk
	if state in ["flee", "chase"]: spd = spec.run
	if state == "attack": spd = 0.0
	if state == "idle": spd = 0.0
	var to := target_pos - global_position
	to.y = 0.0
	var dir := Vector3.ZERO
	if to.length() > 0.6: dir = to.normalized()
	elif state == "wander": state = "idle"
	velocity.x = lerpf(velocity.x, dir.x * spd, delta * 5.0)
	velocity.z = lerpf(velocity.z, dir.z * spd, delta * 5.0)
	if is_on_floor(): velocity.y = -1.0
	else: velocity.y -= 18.0 * delta
	move_and_slide()
	if is_on_wall() and dir.length() > 0.1 and is_on_floor():
		velocity.y = 4.0
	var hv := Vector2(velocity.x, velocity.z)
	if hv.length() > 0.3:
		var yaw := atan2(-hv.x, -hv.y)
		rotation.y = lerp_angle(rotation.y, yaw, delta * 8.0)
	# terrain safety
	if Game.world and global_position.y < Game.world.ground_height(global_position) - 1.0:
		global_position.y = Game.world.ground_height(global_position) + 0.3
	_animate(delta, hv.length())
	if state == "attack" and player and _attack_cd <= 0.0:
		var d := global_position.distance_to(player.global_position)
		if d < 2.4 * maxf(spec.size, 1.0):
			_attack_cd = 1.4 if species != "bear" else 2.0
			player.damage(spec.dmg * randf_range(0.8, 1.2), species)
			_lunge()
		else:
			state = "chase"

func _lunge() -> void:
	var tw := create_tween()
	tw.tween_property(visual, "position:z", -0.4, 0.12)
	tw.tween_property(visual, "position:z", 0.0, 0.25)

func _animate(delta: float, spd: float) -> void:
	_anim += delta * spd * (2.4 if species != "bear" else 1.6)
	var amp := clampf(spd / 3.0, 0.0, 1.0) * 0.6
	for i in legs.size():
		var ph := _anim + (PI if i % 2 == 1 else 0.0) + (PI * 0.5 if i >= 2 else 0.0)
		if species == "creature": ph = _anim + PI * i
		legs[i].rotation.x = sin(ph) * amp
	for i in arms.size():
		arms[i].rotation.x = -sin(_anim + PI * i) * amp * 0.8 + (sin(_t * 12.0) * 0.6 if state == "attack" else 0.0)
	if species == "rabbit":
		visual.position.y = absf(sin(_anim * 1.5)) * 0.12 * clampf(spd, 0.0, 1.0)
	else:
		visual.position.y = absf(sin(_anim)) * 0.03 * clampf(spd / 3.0, 0.0, 1.0)

func _decide(player) -> void:
	if player == null or player.dead:
		_wander(); return
	var d := global_position.distance_to(player.global_position)
	var sense: float = spec.sense
	if player.crouching: sense *= 0.45
	if Game.is_night() and species != "creature": sense *= 0.8
	match species:
		"deer", "rabbit":
			if state == "attack" or state == "chase":
				if d > 6.0: state = "flee"
				else:
					target_pos = player.global_position
					state = "attack" if d < 2.2 else "chase"
				return
			if d < sense or alerted:
				if species == "deer" and d < 4.0 and not alerted and randf() < 0.5:
					state = "chase"; target_pos = player.global_position
					_call()
					return
				state = "flee"
				var away: Vector3 = (global_position - player.global_position); away.y = 0
				target_pos = global_position + away.normalized() * 30.0
				alerted = d < sense * 1.6
			else:
				_wander()
		"wolf":
			var aggressive = Game.is_night() or hp < spec.hp or pack_id >= 0
			if hp < spec.hp * 0.3:
				state = "flee"
				target_pos = global_position + (global_position - player.global_position).normalized() * 40.0
			elif aggressive and d < sense:
				target_pos = player.global_position + Vector3(sin(_t + pack_id), 0, cos(_t + pack_id)) * (1.2 if d < 6.0 else 4.0)
				state = "attack" if d < 2.2 else "chase"
				if state == "chase" and _sound_cd <= 0.0: _call()
			else:
				_wander()
		"bear":
			if (d < sense or (hp < spec.hp and d < 60.0)) and not player.swimming:
				target_pos = player.global_position
				state = "attack" if d < 2.8 else "chase"
				if _sound_cd <= 0.0: _call()
			else:
				_wander()
		"creature":
			var range_ := sense * (1.5 if Game.is_night() else 1.0)
			var from_home := global_position.distance_to(home)
			if d < range_ and (from_home < home_radius * 1.8 or alerted):
				target_pos = player.global_position
				state = "attack" if d < 2.0 else "chase"
				if _sound_cd <= 0.0: _call()
				alerted = true
			elif from_home > home_radius:
				state = "return"; target_pos = home
				alerted = false
			else:
				_wander()

func _call() -> void:
	_sound_cd = randf_range(4.0, 9.0)
	match species:
		"wolf": Sfx.play_at("growl", global_position, 2.0, 1.3)
		"bear": Sfx.play_at("bear", global_position, 4.0, randf_range(0.8, 0.95))
		"creature": Sfx.play_at("creature", global_position, 4.0)
		"deer": Sfx.play_at("growl", global_position, -2.0, 1.8)

func _wander() -> void:
	if state == "wander" or (state == "idle" and randf() < 0.7):
		return
	state = "wander"
	var a := randf() * TAU
	var r := randf_range(5.0, 25.0)
	target_pos = global_position + Vector3(cos(a) * r, 0, sin(a) * r)
	if global_position.distance_to(home) > home_radius:
		target_pos = home + Vector3(cos(a) * 10.0, 0, sin(a) * 10.0)

func _process(_d: float) -> void:
	if puppet: return
	if state == "idle" and randf() < 0.004: state = ""
	if state == "": _wander()

func hurt(dmg: float, from: Vector3) -> void:
	if state == "dead": return
	if puppet:
		# the host decides; play the hit feedback right away
		_hit_by_me = true
		Net.hurt_creature(net_id, dmg, from)
		Sfx.play_at("animal_hurt" if species != "creature" else "creature", global_position, 0.0, randf_range(0.9, 1.1) if species != "rabbit" else 1.6)
		var tw0 := create_tween()
		tw0.tween_property(visual, "scale", Vector3(1.08, 0.92, 1.08), 0.05)
		tw0.tween_property(visual, "scale", Vector3.ONE, 0.12)
		return
	hp -= dmg
	alerted = true
	Sfx.play_at("animal_hurt" if species != "creature" else "creature", global_position, 0.0, randf_range(0.9, 1.1) if species != "rabbit" else 1.6)
	var tw := create_tween()
	tw.tween_property(visual, "scale", Vector3(1.08, 0.92, 1.08), 0.05)
	tw.tween_property(visual, "scale", Vector3.ONE, 0.12)
	if hp <= 0.0:
		die()
		return
	if species in ["deer", "rabbit"] and state != "chase":
		state = "flee"
		target_pos = global_position + (global_position - from).normalized() * 40.0
	else:
		target_pos = from
		state = "chase"

func die() -> void:
	state = "dead"
	set_meta("kind", "corpse")
	collision_layer = 2
	Sfx.play_at("animal_die", global_position, -2.0, 0.8 if species in ["bear", "deer"] else 1.1)
	if puppet and not _hit_by_me: return
	if species in ["deer", "rabbit", "wolf", "bear"]:
		Game.flags["kills"] = int(Game.flags.get("kills", 0)) + 1
		Game.unlock("hunter")
	else:
		Game.flags["creature_kills"] = int(Game.flags.get("creature_kills", 0)) + 1

func loot() -> Dictionary:
	if looted: return {}
	looted = true
	Net.send("corpse", [net_id])
	var l: Dictionary = spec.loot.duplicate()
	var tw := create_tween()
	tw.tween_interval(1.0)
	tw.tween_property(visual, "scale", Vector3.ZERO, 0.6)
	tw.tween_callback(queue_free)
	return l

# ------------------------------------------------------------------ multiplayer puppet
func net_update(pos: Vector3, yaw: float, st: String, hp_v: float) -> void:
	_net_pos = pos
	_net_yaw = yaw
	hp = hp_v
	if st == "dead" and state != "dead":
		global_position = pos
		die()
	elif st != "dead" and st != "":
		state = st

func _puppet_step(delta: float) -> void:
	if state == "dead":
		dead_time += delta
		visual.rotation.z = move_toward(visual.rotation.z, PI * 0.5, delta * 3.0)
		return
	var before := global_position
	global_position = global_position.lerp(_net_pos, minf(delta * 10.0, 1.0))
	if global_position.distance_to(_net_pos) > 20.0: global_position = _net_pos
	rotation.y = lerp_angle(rotation.y, _net_yaw, minf(delta * 10.0, 1.0))
	var v := Vector2(global_position.x - before.x, global_position.z - before.z).length() / maxf(delta, 0.001)
	_animate(delta, v)
