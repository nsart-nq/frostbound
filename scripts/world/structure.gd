class_name Structure
extends StaticBody3D
## A placed build-book item. Starts as a blueprint ghost that is filled with
## materials, then becomes functional (fire, bed, storage, planter...).

var bp := ""
var uid := 0
var remaining := {}
var built := false
var state := {}       # fuel, lit, items, growth, water, drying...
var visual: Node3D
var fire: FireFx
var lamp_light: OmniLight3D
var _ghost_mat: StandardMaterial3D
var _t := 0.0

func setup(id: String, xf: Transform3D, u: int) -> void:
	bp = id; uid = u
	transform = xf
	remaining = Items.BLUEPRINTS[id].cost.duplicate()
	set_meta("blueprint", true)
	set_meta("kind", "blueprint")

func _ready() -> void:
	_rebuild_visual()

func _rebuild_visual() -> void:
	if visual: visual.queue_free()
	for c in get_children():
		if c is CollisionShape3D: c.queue_free()
	visual = Structures.build_mesh(bp)
	add_child(visual)
	if not built:
		collision_layer = 2
		collision_mask = 0
		_ghost_mat = StandardMaterial3D.new()
		_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ghost_mat.albedo_color = Color(0.95, 0.95, 1.0, 0.22)
		_apply(visual, _ghost_mat)
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new(); b.size = Items.BLUEPRINTS[bp].size
		cs.shape = b; cs.position = Vector3(0, b.size.y * 0.5, 0)
		add_child(cs)
	else:
		collision_layer = 1
		Structures.add_collision(self, bp)
		set_meta("kind", bp)
		remove_meta("blueprint")
		_setup_function()

func _apply(n: Node, m: Material) -> void:
	if n is MeshInstance3D:
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children(): _apply(c, m)

func progress() -> float:
	var total := 0; var left := 0
	for k in Items.BLUEPRINTS[bp].cost.keys(): total += Items.BLUEPRINTS[bp].cost[k]
	for k in remaining.keys(): left += remaining[k]
	return 1.0 - float(left) / maxf(total, 1)

func add_material(p: Player) -> bool:
	for k in remaining.keys():
		if remaining[k] > 0 and p.has(k):
			p.remove_item(k)
			remaining[k] -= 1
			if remaining[k] <= 0: remaining.erase(k)
			Sfx.play_at("build", global_position, -4.0)
			if _ghost_mat: _ghost_mat.albedo_color = Color(0.95, 0.95, 1.0, 0.22 + progress() * 0.5)
			if remaining.is_empty(): complete()
			return true
	return false

func missing_text() -> String:
	var parts := []
	for k in remaining.keys(): parts.append("%d× %s" % [remaining[k], L.item(k)])
	return ", ".join(parts)

func complete() -> void:
	built = true
	remaining = {}
	Sfx.play_at("build", global_position, 2.0, 0.7)
	_rebuild_visual()
	match bp:
		"lean_to", "log_cabin": Game.unlock("first_shelter")

func _setup_function() -> void:
	match bp:
		"campfire", "big_fire":
			fire = FireFx.new()
			add_child(fire)
			fire.position = Vector3(0, 0.1, 0)
			fire.set_lit(state.get("lit", false), 1.0 if bp == "campfire" else 1.6)
		"solar_lamp":
			lamp_light = OmniLight3D.new()
			lamp_light.light_color = Color(1.0, 0.92, 0.75)
			lamp_light.omni_range = 16.0
			lamp_light.position = Vector3(0, 1.75, 0.25)
			add_child(lamp_light)
		"storage_box":
			if not state.has("items"): state["items"] = {}
		"rain_collector":
			if not state.has("water"): state["water"] = 0.0
		"planter":
			if not state.has("growth"): state["growth"] = 0.0

func is_lit() -> bool:
	return fire != null and fire.lit

func light_fire() -> bool:
	if fire == null or fire.lit: return false
	state["lit"] = true
	state["fuel"] = maxf(float(state.get("fuel", 0.0)), 240.0)
	fire.set_lit(true)
	Game.unlock("first_fire")
	return true

func add_fuel(amount: float) -> void:
	state["fuel"] = float(state.get("fuel", 0.0)) + amount

func _process(delta: float) -> void:
	if not built: return
	_t += delta
	if fire and fire.lit:
		var f := float(state.get("fuel", 0.0)) - delta * (2.0 if Game.raining and bp == "campfire" else 1.0)
		state["fuel"] = f
		if f <= 0.0:
			state["lit"] = false
			fire.set_lit(false)
	if lamp_light:
		lamp_light.visible = Game.daylight < 0.4
		lamp_light.light_energy = 1.8
	if _t > 1.0:
		var gd := _t * Game.time_scale_factor() / 60.0  # game hours elapsed
		_t = 0.0
		if bp == "rain_collector" and Game.raining:
			state["water"] = minf(float(state.get("water", 0.0)) + gd * 40.0, 100.0)
		elif bp == "planter":
			state["growth"] = minf(float(state.get("growth", 0.0)) + gd / 24.0, 1.0)
		elif bp == "drying_rack" and state.has("drying"):
			state["dry_t"] = float(state.get("dry_t", 0.0)) + gd

## state received from another player
func apply_net(rem: Dictionary, b: bool, st: Dictionary) -> void:
	state = st
	if b and not built:
		complete()
	elif not b:
		remaining = {}
		for k in rem.keys(): remaining[k] = int(rem[k])
		if _ghost_mat: _ghost_mat.albedo_color = Color(0.95, 0.95, 1.0, 0.22 + progress() * 0.5)
	if fire and bool(state.get("lit", false)) != fire.lit: fire.set_lit(bool(state.get("lit", false)))
	if bp == "storage_box" and not state.has("items"): state["items"] = {}

func serialize() -> Dictionary:
	var xf := global_transform
	return {"bp": bp, "uid": uid, "o": [xf.origin.x, xf.origin.y, xf.origin.z], "r": xf.basis.get_euler().y,
		"rem": remaining, "built": built, "state": state}
