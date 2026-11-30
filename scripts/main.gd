extends Node
## Boot flow: loading -> main menu (world rendered behind) -> intro -> play.

var world: World
var player: Player
var hud: Hud
var menu: CanvasLayer
var menu_root: Control
var loading: CanvasLayer
var load_bar: ProgressBar
var load_lbl: Label
var menu_cam: Camera3D
var _menu_t := 0.0
var intro_running := false

func _ready() -> void:
	Net.main = self
	UiKit.init()
	Game.apply_quality()
	_show_loading()
	await get_tree().process_frame
	await _start_world(Game.world_seed)
	print("WORLD READY ms=", Time.get_ticks_msec(), " trees=", world.forest.trees.size())
	_build_menu()
	loading.queue_free()
	if "--smoke" in OS.get_cmdline_user_args():
		await _smoke_test()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="): await _shot_tour(a.trim_prefix("--shots=").split(","))
		if a.begins_with("--mp-test="): await _mp_test(a.trim_prefix("--mp-test="))

func _shot_tour(spots: PackedStringArray) -> void:
	menu.queue_free(); menu = null
	_world_dirty = true
	_begin_play()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--equip="):
			var it := a.trim_prefix("--equip=")
			player.inventory[it] = 5
			player.equip(it)
	await get_tree().create_timer(1.0).timeout
	var fake: RemoteAvatar = null
	if "--fake-avatar" in OS.get_cmdline_user_args():
		fake = RemoteAvatar.new()
		fake.setup(2, "Bruder", Net.COLORS[1])
		world.add_child(fake)
	for spot in spots:
		var parts := spot.split(":")
		var t := float(parts[2]) if parts.size() > 2 else 11.0
		await _tour(PackedStringArray([parts[0] + ":" + (parts[1] if parts.size() > 1 else "x") + ":" + str(t)]), 0.1)
		if parts.size() > 1 and parts[1] == "x": pass
		for a2 in OS.get_cmdline_user_args():
			if a2.begins_with("--ui="):
				var which := a2.trim_prefix("--ui=")
				for it in ["stick", "stone", "log", "rope", "cloth", "hide", "fiber", "berries", "raw_meat", "bandage", "note_ship", "map"]:
					player.inventory[it] = 5 if it != "note_ship" and it != "map" else 1
				match which:
					"inventory": hud.open_inventory()
					"book": hud.open_book()
					"map": hud.open_map()
		if fake:
			var fwd := -player.cam.global_transform.basis.z; fwd.y = 0.0; fwd = fwd.normalized()
			var fp := player.global_position + fwd * 4.0
			fp.y = world.ground_height(fp)
			fake.net_update(PackedFloat32Array([fp.x, fp.y, fp.z, player.yaw + PI + 0.5, 0, 0, 0, 0, 0]), "axe")
		for i in 40: await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png("/tmp/shots/%s%s.png" % ["v_" if RenderingServer.get_current_rendering_method() == "forward_plus" else "g_", spot.replace(":", "_")])
		print("SHOT ", spot)
	get_tree().quit()

func _show_loading() -> void:
	loading = CanvasLayer.new(); loading.layer = 20
	var bg := ColorRect.new(); bg.color = Color(0.03, 0.04, 0.05); bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	loading.add_child(bg)
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_CENTER)
	vb.offset_left = -300; vb.offset_right = 300; vb.offset_top = -80; vb.offset_bottom = 80
	vb.theme = UiKit.theme
	var t := UiKit.head("FROSTBOUND", 64, Color(0.9, 0.93, 0.96))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	load_lbl = UiKit.label(L.t("loading"), 16, UiKit.DIM)
	load_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(load_lbl)
	load_bar = ProgressBar.new(); load_bar.max_value = 1.0; load_bar.show_percentage = false
	load_bar.custom_minimum_size = Vector2(600, 6)
	var fill := StyleBoxFlat.new(); fill.bg_color = UiKit.ACCENT
	var back := StyleBoxFlat.new(); back.bg_color = Color(1, 1, 1, 0.1)
	load_bar.add_theme_stylebox_override("fill", fill); load_bar.add_theme_stylebox_override("background", back)
	vb.add_child(load_bar)
	bg.add_child(vb)
	add_child(loading)

func _progress(v: float, what: String) -> void:
	if load_bar:
		load_bar.value = v
		load_lbl.text = L.t("load_" + what)
	await get_tree().process_frame
	await get_tree().process_frame

func _start_world(seed_v: int) -> void:
	if world: world.queue_free(); await get_tree().process_frame
	if player: player.queue_free()
	if hud: hud.queue_free()
	Game.world_seed = seed_v
	world = World.new()
	add_child(world)
	await world.build(seed_v, _progress)
	player = Player.new()
	world.add_child(player)
	Game.player = player
	var b := world.terrain.ship_beach
	player.global_position = b + Vector3(0, 1.0, -4)
	hud = Hud.new()
	add_child(hud)
	Game.hud = hud
	hud.bind(player)
	player.died.connect(_on_died)
	menu_cam = Camera3D.new(); menu_cam.far = 4000.0; menu_cam.fov = 60.0
	world.add_child(menu_cam)
	menu_cam.current = true
	_menu_t = 0.0

func _process(delta: float) -> void:
	if Game.in_menu and menu_cam and is_instance_valid(menu_cam) and not intro_running:
		_menu_t += delta * 0.025
		var t := world.terrain
		var c := t.peak_world
		var a := _menu_t + 2.2
		var p := c + Vector3(cos(a) * 900.0, 0, sin(a) * 900.0)
		p.y = maxf(t.get_height(p.x, p.z), 0.0) + 90.0
		menu_cam.global_position = p
		menu_cam.look_at(c + Vector3(0, -120, 0))
		if world.sky: world.sky.cam = menu_cam
		Game.time_of_day = 16.6
	_debug_hash()

# --------------------------------------------------------------- menu
func _build_menu() -> void:
	if menu: menu.queue_free()
	Game.in_menu = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Music.play("menu", true, false)
	menu = CanvasLayer.new(); menu.layer = 10
	menu_root = Control.new(); menu_root.set_anchors_preset(Control.PRESET_FULL_RECT); menu_root.theme = UiKit.theme
	menu.add_child(menu_root)
	var grad := TextureRect.new()
	var g := Gradient.new(); g.set_color(0, Color(0.02, 0.03, 0.04, 0.85)); g.set_color(1, Color(0.02, 0.03, 0.04, 0.0))
	var gt := GradientTexture2D.new(); gt.gradient = g; gt.fill_from = Vector2(0, 0); gt.fill_to = Vector2(0.6, 0)
	grad.texture = gt; grad.set_anchors_preset(Control.PRESET_FULL_RECT); grad.stretch_mode = TextureRect.STRETCH_SCALE
	grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_root.add_child(grad)
	var vb := VBoxContainer.new()
	vb.position = Vector2(90, 140)
	vb.add_theme_constant_override("separation", 12)
	menu_root.add_child(vb)
	vb.add_child(UiKit.head("FROSTBOUND", 86, Color(0.94, 0.96, 0.98)))
	vb.add_child(UiKit.label(L.t("tagline"), 20, UiKit.ICE))
	var sp := Control.new(); sp.custom_minimum_size = Vector2(0, 30); vb.add_child(sp)
	var last := _last_slot()
	if last > 0:
		vb.add_child(UiKit.button(L.t("continue"), func(): _load_slot(last), 320))
	vb.add_child(UiKit.button(L.t("new_game"), func(): _slot_picker(true), 320))
	vb.add_child(UiKit.button(L.t("load_game"), func(): _slot_picker(false), 320))
	var mp := UiKit.button(L.t("multiplayer"), func(): _mp_info(), 320)
	vb.add_child(mp)
	vb.add_child(UiKit.button(L.t("settings"), func(): _menu_sub("settings"), 320))
	vb.add_child(UiKit.button(L.t("achievements"), func(): _menu_sub("ach"), 320))
	if not OS.has_feature("web"):
		vb.add_child(UiKit.button(L.t("quit"), func(): get_tree().quit(), 320))
	var ver := UiKit.label("v%s  ·  %s" % [ProjectSettings.get_setting("application/config/version", "0.2.0"), L.t("early_build")], 14, UiKit.DIM)
	ver.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); ver.offset_left = 90; ver.offset_top = -40
	menu_root.add_child(ver)
	add_child(menu)

func _last_slot() -> int:
	var best := 0; var best_t := ""
	for s in [1, 2, 3]:
		var inf := Game.save_info(s)
		if inf.is_empty(): continue
		if str(inf.get("saved", "")) > best_t: best_t = str(inf.get("saved", "")); best = s
	return best

func _clear_menu_panel() -> VBoxContainer:
	var old := menu_root.get_node_or_null("Sub")
	if old: old.queue_free()
	var pc := PanelContainer.new(); pc.name = "Sub"
	pc.position = Vector2(480, 150)
	pc.custom_minimum_size = Vector2(620, 0)
	menu_root.add_child(pc)
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 12)
	pc.add_child(vb)
	return vb

func _menu_sub(which: String) -> void:
	var vb := _clear_menu_panel()
	var close := func(): _build_menu()
	if which == "settings": SettingsUi.build(vb, close)
	else: AchievementsUi.build(vb, close)

# --------------------------------------------------------------- multiplayer menu
var _mp_status_lbl: Label = null

func _mp_info() -> void:
	var vb := _clear_menu_panel()
	vb.add_child(UiKit.head(L.t("multiplayer"), 32))
	if OS.has_feature("web"):
		var l := UiKit.label(L.t("mp_web_only"), 17, UiKit.TEXT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size = Vector2(580, 0)
		vb.add_child(l)
		vb.add_child(UiKit.button(L.t("back"), func(): _build_menu(), 300))
		return
	vb.add_child(UiKit.label(L.t("mp_name"), 16, UiKit.DIM))
	var name_edit := LineEdit.new()
	name_edit.text = Net.player_name; name_edit.max_length = 20
	name_edit.custom_minimum_size = Vector2(580, 42)
	name_edit.text_changed.connect(func(t: String): Net.player_name = t.strip_edges(); Net.save_cfg())
	vb.add_child(name_edit)
	vb.add_child(UiKit.button(L.t("mp_host_new"), func(): _slot_picker(true, true), 580))
	vb.add_child(UiKit.button(L.t("mp_host_load"), func(): _slot_picker(false, true), 580))
	vb.add_child(UiKit.label(L.t("mp_join_ip"), 16, UiKit.DIM))
	var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 10)
	var ip_edit := LineEdit.new()
	ip_edit.text = Net.last_ip; ip_edit.custom_minimum_size = Vector2(370, 42)
	ip_edit.text_submitted.connect(func(t: String): _mp_join(t))
	hb.add_child(ip_edit)
	hb.add_child(UiKit.button(L.t("mp_join"), func(): _mp_join(ip_edit.text), 200))
	vb.add_child(hb)
	_mp_status_lbl = UiKit.label("", 16, UiKit.ACCENT)
	vb.add_child(_mp_status_lbl)
	var help := UiKit.label(L.t("mp_help"), 14, UiKit.DIM)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; help.custom_minimum_size = Vector2(580, 0)
	vb.add_child(help)
	vb.add_child(UiKit.button(L.t("back"), func(): _build_menu(), 300))

func _mp_join(text: String) -> void:
	var t := text.strip_edges()
	if t == "": return
	var ip := t
	var port := Net.PORT
	if t.count(":") == 1:
		ip = t.get_slice(":", 0); port = int(t.get_slice(":", 1))
	if Net.join(ip, port) != OK:
		mp_status(L.t("mp_failed"))
		return
	mp_status(L.t("mp_connecting") % t)

func mp_status(text: String) -> void:
	if is_instance_valid(_mp_status_lbl): _mp_status_lbl.text = text
	else: Game.toast(text, "warn")

func mp_lost() -> void:
	if not Game.in_menu: back_to_menu()
	Game.toast(L.t("mp_lost"), "warn")

## a guest received the host's world
func join_world(snap: Dictionary, guest: Dictionary) -> void:
	if menu: menu.queue_free(); menu = null
	Game.slot = 0
	var seed_v := int(snap.get("seed", Game.world_seed))
	if _world_dirty or seed_v != Game.world_seed:
		_show_loading()
		await _start_world(seed_v)
		loading.queue_free()
	_world_dirty = true
	Game.bunker_code = str(snap.get("code", "0000"))
	Game.day = int(snap.get("day", 1))
	Game.time_of_day = float(snap.get("time", 8.0))
	Game.flags = (snap.get("flags", {}) as Dictionary).duplicate(true)
	Game.flags.erase("map_taken")    # everyone finds their own map on the beach
	var wd: Dictionary = (snap.get("world", {}) as Dictionary).duplicate(true)
	wd["underground"] = false
	world.restore(wd)
	if guest.is_empty():
		player.restore({"pos": [0, 0, 0], "inv": {"axe": 1, "knife": 1, "flint": 1}, "equipped": "axe"})
		var b := world.terrain.ship_beach
		player.global_position = b + Vector3(randf_range(-4.0, 4.0), 1.0, -6.0 + randf_range(-2.0, 2.0))
		player.yaw = PI * 0.9
	else:
		player.restore(guest)
		if guest.get("underground", false):
			world.underground = true; Game.player_indoors = true; world._set_underground(true)
	_begin_play()

func _slot_picker(new_game: bool, host := false) -> void:
	var vb := _clear_menu_panel()
	var title := L.t("new_game") if new_game else L.t("load_game")
	if host: title = L.t("mp_host_new") if new_game else L.t("mp_host_load")
	vb.add_child(UiKit.head(title, 32))
	for s in [1, 2, 3]:
		var inf := Game.save_info(s)
		var txt := "%s %d  —  " % [L.t("slot"), s]
		if inf.is_empty(): txt += L.t("empty_slot")
		else: txt += "%s %d · %s%s" % [L.t("day"), int(inf.get("day", 1)), str(inf.get("saved", "")).replace("T", " "), ("  ★" if inf.get("ended", false) else "")]
		var ss: int = s
		var b := UiKit.button(txt, func():
			if host and Net.host() != OK:
				Game.toast(L.t("mp_port_busy"), "warn")
				return
			if new_game: _new_game(ss)
			else: _load_slot(ss), 580)
		if not new_game and inf.is_empty(): b.disabled = true
		vb.add_child(b)
	if new_game:
		var w := UiKit.label(L.t("overwrite_warn"), 15, UiKit.DIM); vb.add_child(w)
	vb.add_child(UiKit.button(L.t("back"), func(): _build_menu(), 300))

func _new_game(slot: int) -> void:
	Game.slot = slot
	Net.guests = {}
	Game.delete_save(slot)
	Game.flags = {}
	Game.day = 1
	Game.time_of_day = 7.2
	var rng := RandomNumberGenerator.new(); rng.randomize()
	Game.bunker_code = "%04d" % rng.randi_range(1000, 9999)
	menu.queue_free(); menu = null
	await _restart_world_if_dirty()
	player.restore({"pos": [0, 0, 0], "inv": {"axe": 1, "knife": 1, "flint": 1}, "equipped": "axe"})
	var b := world.terrain.ship_beach
	player.global_position = b + Vector3(2, 1.0, -6)
	player.yaw = PI * 0.9
	world.sky.set_weather("cloudy")
	world.sky.cloud_cover = 0.7
	play_intro()

var _world_dirty := false
func _restart_world_if_dirty() -> void:
	if _world_dirty:
		_show_loading()
		await _start_world(Game.world_seed)
		loading.queue_free()
	_world_dirty = true

func _load_slot(slot: int) -> void:
	var data := Game.load_data(slot)
	if data.is_empty(): return
	Game.slot = slot
	if menu: menu.queue_free(); menu = null
	await _restart_world_if_dirty()
	Game.bunker_code = data.get("code", "0000")
	Game.day = int(data.get("day", 1))
	Game.time_of_day = float(data.get("time", 8.0))
	Game.flags = data.get("flags", {})
	Net.guests = data.get("guests", {})
	world.restore(data.get("world", {}))
	player.restore(data.get("player", {}))
	_begin_play()

func _begin_play() -> void:
	if Music.current == "menu": Music.stop(2.0)
	Game.in_menu = false
	intro_running = false
	if menu_cam: menu_cam.current = false
	player.cam.current = true
	world.sky.cam = player.cam
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.refresh_hotbar()
	if Net.is_host:
		var ips: Array = Net.local_ips()
		Game.toast(L.t("mp_hosting") % (", ".join(ips) if not ips.is_empty() else "?"), "story")

func back_to_menu() -> void:
	Net.leave()
	Game.in_menu = true
	Game.paused = false
	if world.flying and world.aircraft: world.aircraft.leave()
	_world_dirty = true
	menu_cam.current = true
	_build_menu()

# --------------------------------------------------------------- intro
func play_intro() -> void:
	intro_running = true
	Music.play("intro", false, false, 1.5)
	Game.in_menu = true
	var layer := CanvasLayer.new(); layer.layer = 15
	var bg := ColorRect.new(); bg.color = Color.BLACK; bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var lbl := UiKit.label("", 30, Color(0.9, 0.92, 0.95), UiKit.font_body)
	lbl.set_anchors_preset(Control.PRESET_CENTER)
	lbl.offset_left = -520; lbl.offset_right = 520; lbl.offset_top = -120; lbl.offset_bottom = 120
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bg.add_child(lbl)
	var skip := UiKit.label(L.t("skip_hint"), 15, UiKit.DIM)
	skip.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); skip.offset_left = -300; skip.offset_top = -50
	bg.add_child(skip)
	add_child(layer)
	var skipped := [false]
	var lines := [L.t("intro_1"), L.t("intro_2"), L.t("intro_3"), L.t("intro_4")]
	Sfx.play("thunder", -4.0)
	for i in lines.size():
		if skipped[0]: break
		lbl.text = lines[i]
		lbl.modulate.a = 0.0
		var tw := create_tween(); tw.tween_property(lbl, "modulate:a", 1.0, 0.8)
		var t := 0.0
		while t < 4.2 and not skipped[0]:
			await get_tree().process_frame
			t += get_process_delta_time()
			if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("pause"): skipped[0] = true
		if i == 1: Sfx.play("tree_land", 4.0, 0.5)
	# camera fly-in over the shipwreck, then wake up on the beach
	menu_cam.current = true
	var sp := world.terrain.ship_pos
	var start := sp + Vector3(-40, 25, 40)
	menu_cam.global_position = start
	menu_cam.look_at(sp + Vector3(0, 2, 0))
	world.sky.cam = menu_cam
	var tw2 := create_tween()
	tw2.tween_property(bg, "color:a", 0.0, 2.0)
	lbl.text = ""
	if not skipped[0]:
		var t2 := 0.0
		while t2 < 6.0 and not skipped[0]:
			await get_tree().process_frame
			var d := get_process_delta_time()
			t2 += d
			var k := t2 / 6.0
			menu_cam.global_position = start.lerp(player.global_position + Vector3(0, 1.6, 0), k * k * (3.0 - 2.0 * k))
			menu_cam.look_at(sp.lerp(player.global_position + Vector3(0, 1.5, -10).rotated(Vector3.UP, player.yaw), k) + Vector3(0, 2, 0))
			if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("pause"): skipped[0] = true
	layer.queue_free()
	_begin_play()
	Game.toast(L.t("intro_goal"), "story")
	await get_tree().create_timer(5.0).timeout
	Game.toast(L.t("intro_tip"), "info")

# --------------------------------------------------------------- ending
func play_ending() -> void:
	Game.in_menu = true
	Music.play("ending", false, false, 2.0)
	Game.flags["ended"] = true
	Game.unlock("escape")
	var hp := world.terrain.hangar_pos
	var plane := Aircraft.new()
	world.add_child(plane)
	world._set_underground(false)
	world.underground = false
	Game.player_indoors = false
	plane.global_position = Vector3(hp.x, world.terrain.get_height(hp.x, hp.z) + 0.2, hp.z - 6.0)
	plane._yaw = PI; plane.rotation.y = PI
	plane.auto_pilot = true
	plane.speed = 20.0
	var cam := Camera3D.new(); cam.far = 4000.0
	world.add_child(cam); cam.current = true
	world.sky.cam = cam
	cam.global_position = Vector3(hp.x + 30, world.terrain.get_height(hp.x, hp.z) + 25, hp.z + 80)
	var t := 0.0
	while t < 14.0:
		await get_tree().process_frame
		t += get_process_delta_time()
		cam.look_at(plane.global_position)
		if t > 7.0: cam.global_position = cam.global_position.lerp(plane.global_position + Vector3(20, 10, 40), get_process_delta_time() * 0.6)
	Game.save_game("ending")
	var layer := CanvasLayer.new(); layer.layer = 15
	var bg := ColorRect.new(); bg.color = Color(0, 0, 0, 0); bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg); add_child(layer)
	var tw := create_tween(); tw.tween_property(bg, "color:a", 1.0, 2.5)
	await tw.finished
	var vb := VBoxContainer.new(); vb.theme = UiKit.theme
	vb.set_anchors_preset(Control.PRESET_CENTER)
	vb.offset_left = -500; vb.offset_right = 500; vb.offset_top = -200; vb.offset_bottom = 200
	vb.add_theme_constant_override("separation", 18)
	bg.add_child(vb)
	var h := UiKit.head(L.t("ending_head"), 56, UiKit.ACCENT); h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; vb.add_child(h)
	var tx := UiKit.label(L.t("ending_text") % Game.day, 22, UiKit.TEXT)
	tx.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(tx)
	var cr := UiKit.label(L.t("credits"), 16, UiKit.DIM); cr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; vb.add_child(cr)
	var b := UiKit.button(L.t("main_menu"), func():
		layer.queue_free(); plane.queue_free(); cam.queue_free(); back_to_menu(), 300)
	var hb := HBoxContainer.new(); hb.alignment = BoxContainer.ALIGNMENT_CENTER; hb.add_child(b); vb.add_child(hb)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

# --------------------------------------------------------------- death
func _on_died() -> void:
	Music.stop(1.5)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var layer := CanvasLayer.new(); layer.layer = 15
	var bg := ColorRect.new(); bg.color = Color(0.1, 0.0, 0.0, 0.0); bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg); add_child(layer)
	var tw := create_tween(); tw.tween_property(bg, "color:a", 0.85, 1.5)
	var vb := VBoxContainer.new(); vb.theme = UiKit.theme
	vb.set_anchors_preset(Control.PRESET_CENTER)
	vb.offset_left = -260; vb.offset_right = 260; vb.offset_top = -120; vb.offset_bottom = 160
	vb.add_theme_constant_override("separation", 14)
	bg.add_child(vb)
	var h := UiKit.head(L.t("you_died"), 54, Color(0.95, 0.4, 0.35)); h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; vb.add_child(h)
	if Game.has_save(Game.slot) and not Net.active:
		vb.add_child(UiKit.button(L.t("load_last"), func(): layer.queue_free(); _load_slot(Game.slot), 520))
	vb.add_child(UiKit.button(L.t("wake_beach"), func():
		layer.queue_free()
		player.revive_at(world.terrain.ship_beach + Vector3(0, 1, 0))
		for k in player.inventory.keys():
			if not k in ["axe", "knife", "flint"]: player.inventory.erase(k)
		world.underground = false; Game.player_indoors = false; world._set_underground(false)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED, 520))
	vb.add_child(UiKit.button(L.t("main_menu"), func(): layer.queue_free(); player.revive_at(player.global_position); back_to_menu(), 520))

# --------------------------------------------------------------- debug camera via URL hash (screenshots)
var _dbg_done := false
func _debug_hash() -> void:
	if _dbg_done or not OS.has_feature("web") or world == null or world.terrain == null or menu == null: return
	var h: String = str(JavaScriptBridge.eval("window.location.hash", true))
	if h == "" or h == "null": _dbg_done = true; return
	_dbg_done = true
	var args := {}
	for part in h.trim_prefix("#").split("&"):
		var kv := part.split("=")
		if kv.size() == 2: args[kv[0]] = kv[1]
	if args.has("t"): Game.time_of_day = float(args.t)
	if args.has("w"): world.sky.set_weather(args.w); world.sky.cloud_cover = {"clear": 0.18, "cloudy": 0.6, "rain": 0.85, "storm": 0.97}.get(args.w, 0.3)
	if args.has("tour"):
		args["play"] = "beach"
	if args.has("play"):
		Game.slot = 3
		menu.queue_free(); menu = null
		_world_dirty = true
		var spot: String = args.play
		var t := world.terrain
		var pos := t.ship_beach + Vector3(2, 1, -6)
		match spot:
			"plane": pos = t.plane_pos + Vector3(10, 1, 12)
			"temple": pos = t.temple_pos + Vector3(0, 1, 40).rotated(Vector3.UP, atan2(-t.temple_pos.x, -t.temple_pos.z))
			"cave": pos = t.cave_pos + Vector3(0, 1, 10)
			"peak": pos = t.peak_world + Vector3(25, 2, 25)
			"camp": pos = t.camp_pos + Vector3(30, 1, 20)
			"lake": pos = Vector3(Terrain.LAKE_POS.x + 60, 0, Terrain.LAKE_POS.y + 130)
			"forest": pos = Vector3(200, 0, 100)
			"cabin": pos = t.cabin_pos + Vector3(4, 1, -10)
		pos.y = t.get_height(pos.x, pos.z) + 1.0
		player.global_position = pos
		if args.has("yaw"): player.yaw = float(args.yaw)
		if args.has("pitch"): player.pitch = float(args.pitch)
		if args.has("inv"):
			for it in Items.ITEMS.keys(): player.inventory[it] = Items.stack_of(it)
		_begin_play()
		Game.time_of_day = float(args.get("t", 10.0))
		if args.has("tour"): _tour(String(args.tour).split(","), float(args.get("dt", 8.0)))

func _tour(spots: PackedStringArray, dt: float) -> void:
	var t := world.terrain
	for spot in spots:
		var parts := spot.split(":")
		var name_ := parts[0]
		var pos := t.ship_beach + Vector3(2, 1, -6)
		var yaw := PI * 0.9
		match name_:
			"plane": pos = t.plane_pos + Vector3(14, 1, 14); yaw = PI * 0.25
			"temple": pos = t.temple_pos + Vector3(-30, 1, 30); yaw = -PI * 0.25
			"cave": pos = t.cave_pos + Vector3(0, 1, 14); yaw = 0.0
			"peak": pos = t.peak_world + Vector3(6, 2, 6); yaw = PI * 0.25
			"camp": pos = t.camp_pos + Vector3(25, 1, 25); yaw = PI * 0.25
			"lake": pos = Vector3(Terrain.LAKE_POS.x + 40, 0, Terrain.LAKE_POS.y + 120); yaw = 0.3
			"forest": pos = Vector3(200, 0, 100); yaw = 0.0
			"cabin": pos = t.cabin_pos + Vector3(4, 1, -12); yaw = PI
			"ship": pos = t.ship_pos + Vector3(-30, 1, -25); yaw = -PI * 0.75
			"hangar": pos = t.hangar_pos + Vector3(0, 1, 25); yaw = 0.0
			"meadow": pos = Vector3(330, 0, 330); yaw = 0.2
			"underground": pos = world.landmarks.cave_entry_point; yaw = 0.0
			"bunker": pos = world.landmarks.bunker_spawn + Vector3(0, 0, 4); yaw = 0.0
			"hangarin": pos = world.landmarks.bunker_plane.global_position + Vector3(6, 1.5, 16); yaw = 0.3
			"zoo":
				pos = Vector3(330, 0, 300); yaw = 0.0
				if not Game.flags.has("dbg_zoo"):
					Game.flags["dbg_zoo"] = true
					var specs := [["deer", Vector3(-4, 0, -9)], ["wolf", Vector3(1, 0, -7)], ["bear", Vector3(6, 0, -12)], ["creature", Vector3(-1, 0, -13)], ["rabbit", Vector3(2.5, 0, -4)]]
					for sp in specs:
						var cp: Vector3 = pos + sp[1]
						cp.y = t.get_height(cp.x, cp.z) + 0.2
						var c := Creature.new(); c.setup(sp[0], cp)
						world.add_child(c); c.rotation.y = 2.4
						c.set_physics_process(false); c.set_process(false)
			"base":
				pos = Vector3(330, 0, 300); yaw = 0.0
				if not Game.flags.has("dbg_base"):
					Game.flags["dbg_base"] = true
					var items := [["log_cabin", Vector3(0, 0, -14), 0.3], ["campfire", Vector3(-3, 0, -7), 0.0], ["lean_to", Vector3(5, 0, -8), -0.6],
						["bed", Vector3(-6, 0, -9), 0.5], ["drying_rack", Vector3(2, 0, -5), 0.2], ["storage_box", Vector3(-2, 0, -11), 0.0],
						["solar_lamp", Vector3(3.5, 0, -11), 0.0], ["log_wall", Vector3(-9, 0, -14), 1.2]]
					for it in items:
						var p3: Vector3 = pos + it[1]
						p3.y = t.get_height(p3.x, p3.z)
						var st := world.place_blueprint(it[0], Transform3D(Basis(Vector3.UP, it[2]), p3))
						st.complete()
					var fire: Structure = world.structures.values()[1]
					fire.light_fire()
		if parts.size() > 1 and parts[1] != "x": yaw = float(parts[1])
		if parts.size() > 2: Game.time_of_day = float(parts[2])
		var under := name_ in ["underground", "bunker", "hangarin"]
		world.underground = under; Game.player_indoors = under; world._set_underground(under)
		if under and name_ != "underground": world.open_bunker_door(false)
		if not under: pos.y = t.get_height(pos.x, pos.z) + 1.0
		player.global_position = pos
		player.velocity = Vector3.ZERO
		player.yaw = yaw
		player.pitch = -0.05
		print("TOUR ", name_)
		await get_tree().create_timer(dt).timeout


# --------------------------------------------------------------- automated smoke test (headless)
func _check(cond: bool, what: String) -> void:
	print(("PASS " if cond else "FAIL ") + what)

func _smoke_test() -> void:
	await _new_game(1)
	# skip intro
	await get_tree().create_timer(0.5).timeout
	_begin_play()
	var p := player
	_check(p.has("axe") and p.has("knife") and p.has("flint"), "starting tools")
	# gather and craft
	p.add_item("fiber", 6, true); p.add_item("stick", 20, true); p.add_item("stone", 10, true); p.add_item("log", 10, true)
	p.add_item("hide", 4, true); p.add_item("cloth", 2, true); p.add_item("raw_meat", 2, true)
	for r in Items.RECIPES:
		if r.id == "rope":
			for k in r.in.keys(): p.remove_item(k, r.in[k])
			for k in r.out.keys(): p.add_item(k, r.out[k], true)
	_check(p.has("rope"), "craft rope")
	# place + fill a campfire blueprint
	var xf := Transform3D(Basis(), p.global_position + Vector3(3, 0, 0))
	xf.origin.y = world.ground_height(xf.origin)
	var s := world.place_blueprint("campfire", xf)
	var guard := 0
	while not s.built and guard < 50:
		s.add_material(p); guard += 1
	_check(s.built, "campfire built from blueprint")
	await get_tree().process_frame
	_check(s.light_fire(), "light fire")
	world.interact(s, p)
	_check(p.has("cooked_meat"), "cook meat on fire")
	var c := world.climate_at(s.global_position + Vector3(1, 0, 0), p)
	_check(c.fire > 0.3, "fire warms nearby")
	# bed + save/load
	var bxf := Transform3D(Basis(), p.global_position + Vector3(-4, 0, 0))
	bxf.origin.y = world.ground_height(bxf.origin)
	var bed := world.place_blueprint("bed", bxf)
	while not bed.built and guard < 120:
		bed.add_material(p); guard += 1
	_check(bed.built, "bed built")
	_check(Game.save_game("test"), "save game")
	var data := Game.load_data(1)
	_check(data.get("world", {}).get("structures", []).size() == 2, "save contains structures")
	# chop a tree
	var tid := -1
	for i in world.forest.trees.size():
		if world.forest.trees[i].t == Forest.T_SPRUCE: tid = i; break
	var felled := false
	for i in 10: felled = world.forest.damage_tree(tid, 25.0, Vector3.ZERO) or felled
	_check(felled, "tree can be felled")
	# ship panel + plane loot + code
	_check(world.landmarks.containers.has("plane_cargo"), "plane cargo exists")
	var loot = world.landmarks.open_container(world.landmarks.containers["plane_cargo"])
	_check(loot.has("rifle") and loot.has("note_plane"), "plane has rifle and note")
	_check(not world.try_code("0000") or Game.bunker_code == "0000", "wrong code rejected")
	_check(world.try_code(Game.bunker_code), "correct code opens bunker")
	# cave teleport
	world.enter_cave(p)
	await get_tree().create_timer(1.0).timeout
	_check(world.underground and p.global_position.y < -800.0, "enter cave")
	world.exit_cave(p)
	await get_tree().create_timer(1.0).timeout
	_check(not world.underground, "exit cave")
	# summit achievement
	p.global_position = world.terrain.peak_world + Vector3(0, 2, 0)
	await get_tree().create_timer(0.5).timeout
	_check(Game.achievements_unlocked.has("summit"), "summit achievement")
	# stats tick
	var w0 := p.water
	await get_tree().create_timer(1.0).timeout
	_check(p.water < w0, "thirst decreases over time")
	_check(world.creatures.size() > 0, "wildlife spawned (%d)" % world.creatures.size())
	print("SMOKE DONE")
	get_tree().quit()

# --------------------------------------------------------------- automated multiplayer test (two processes)
func _wait_for(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while not cond.call() and t < timeout:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	return cond.call()

func _mp_test(role: String) -> void:
	var port := 24699
	if role == "host":
		Net.player_name = "Host"
		_check(Net.host(port) == OK, "mp host: server started")
		await _new_game(3)
		await get_tree().create_timer(0.5).timeout
		_begin_play()
		print("MP HOST READY")
		_check(await _wait_for(func(): return Net.names.size() >= 2, 120.0), "mp host: guest joined")
		var xf := Transform3D(Basis(), player.global_position + Vector3(4, 0, 0))
		xf.origin.y = world.ground_height(xf.origin)
		world.place_blueprint("campfire", xf)
		_check(await _wait_for(func(): return Net.avatars.size() >= 1 and Net.avatars.values()[0].has_data, 30.0), "mp host: guest figure visible")
		var av: RemoteAvatar = Net.avatars.values()[0]
		var deer := Creature.new()
		deer.setup("deer", av.global_position + Vector3(6, 0.5, 0))
		deer.net_id = Net.next_cid()
		world.add_child(deer); world.creatures.append(deer)
		_check(await _wait_for(func(): return deer.hp < Creature.SPECIES.deer.hp, 40.0), "mp host: guest hit the host's deer")
		_check(await _wait_for(func(): return world.forest.removed.size() > 0, 40.0), "mp host: tree felled by guest is gone")
		_check(await _wait_for(func(): return world.forest.taken.size() > 0, 40.0), "mp host: pickup taken by guest is gone")
		_check(await _wait_for(func():
			for u in world.structures.keys():
				if u >= 1000000: return true
			return false, 40.0), "mp host: guest's blueprint arrived")
		_check(await _wait_for(func(): return Net.names.size() < 2, 60.0), "mp host: guest left")
		_check(Net.guests.has("Gast"), "mp host: guest progress kept for the save")
		print("MP HOST DONE")
		get_tree().quit()
	else:
		Net.player_name = "Gast"
		var ok := false
		for attempt in 40:
			Net.join("127.0.0.1", port)
			if await _wait_for(func(): return Net.world_ready or not Net.active, 6.0) and Net.world_ready:
				ok = true
				break
			Net.leave()
			await get_tree().create_timer(1.0).timeout
		_check(ok, "mp guest: joined the host's world")
		if not ok: get_tree().quit(); return
		_check(await _wait_for(func():
			for st in world.structures.values():
				if st.bp == "campfire" and st.uid < 1000000: return true
			return false, 30.0), "mp guest: host's blueprint arrived")
		# the host puts a deer right next to us
		var near_deer := func() -> Creature:
			for c in Net._puppets.values():
				if is_instance_valid(c) and c.species == "deer" and c.global_position.distance_to(player.global_position) < 20.0: return c
			return null
		_check(await _wait_for(func(): return near_deer.call() != null, 30.0), "mp guest: animals from the host visible")
		var deer: Creature = near_deer.call()
		if deer: deer.hurt(15.0, player.global_position)
		# fell the nearest tree
		var tid := -1
		var bd := 1e9
		for i in world.forest.trees.size():
			var tr: Dictionary = world.forest.trees[i]
			if not tr.t in [Forest.T_SPRUCE, Forest.T_BIRCH]: continue
			var d2: float = (tr.p as Vector3).distance_to(player.global_position)
			if d2 < bd: bd = d2; tid = i
		var dummy := Node3D.new(); dummy.set_meta("kind", "tree"); dummy.set_meta("tree_id", tid)
		world.melee(dummy, world.forest.trees[tid].p, 9999.0, "axe", player)
		dummy.free()
		_check(world.forest.removed.has(tid), "mp guest: tree felled locally")
		# pick something up
		await get_tree().create_timer(0.5).timeout
		var picked := false
		for pid in world.forest.pickup_nodes.keys():
			var pk: Pickup = world.forest.pickup_nodes[pid]
			if is_instance_valid(pk):
				world.interact(pk, player); picked = true
				break
		_check(picked, "mp guest: picked something up")
		var xf2 := Transform3D(Basis(), player.global_position + Vector3(-3, 0, 0))
		xf2.origin.y = world.ground_height(xf2.origin)
		var s := world.place_blueprint("chair", xf2)
		_check(s.uid >= 1000000, "mp guest: own building id range")
		_check(Game.day == 1 and Game.weather_locked, "mp guest: clock and weather follow the host")
		await get_tree().create_timer(3.0).timeout
		Net.send_guest_save()
		await get_tree().create_timer(1.0).timeout
		print("MP GUEST DONE")
		Net.leave()
		await get_tree().create_timer(0.5).timeout
		get_tree().quit()
