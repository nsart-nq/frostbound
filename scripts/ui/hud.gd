class_name Hud
extends CanvasLayer
## In-game HUD and all in-game screens.

var root: Control
var stats: StatPanel
var compass: Compass
var prompt_lbl: Label
var crosshair: Control
var clock_lbl: Label
var temp_lbl: Label
var toast_box: VBoxContainer
var hotbar: HBoxContainer
var vignette: ColorRect
var vig_mat: ShaderMaterial
var fade_rect: ColorRect
var click_hint: Label
var screen: Control = null     # currently open modal screen
var screen_name := ""
var scope: Control
var _dmg := 0.0
var player: Player

func _ready() -> void:
	UiKit.init()
	layer = 5
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiKit.theme
	add_child(root)
	# full screen vignette (damage / cold / wet)
	vignette = ColorRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vig_mat = ShaderMaterial.new()
	vig_mat.shader = load("res://shaders/vignette.gdshader")
	vignette.material = vig_mat
	root.add_child(vignette)
	scope = ScopeOverlay.new()
	scope.set_anchors_preset(Control.PRESET_FULL_RECT)
	scope.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scope.visible = false
	root.add_child(scope)
	stats = StatPanel.new()
	stats.position = Vector2(28, 0)
	stats.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	stats.offset_top = -200; stats.offset_left = 28; stats.offset_bottom = -24; stats.offset_right = 330
	root.add_child(stats)
	compass = Compass.new()
	compass.set_anchors_preset(Control.PRESET_CENTER_TOP)
	compass.offset_left = -300; compass.offset_right = 300; compass.offset_top = 18; compass.offset_bottom = 58
	root.add_child(compass)
	clock_lbl = UiKit.label("", 20, UiKit.TEXT, UiKit.font_head)
	clock_lbl.position = Vector2(28, 20)
	root.add_child(clock_lbl)
	temp_lbl = UiKit.label("", 16, UiKit.DIM)
	temp_lbl.position = Vector2(28, 50)
	root.add_child(temp_lbl)
	crosshair = Crosshair.new()
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(crosshair)
	prompt_lbl = UiKit.label("", 20, UiKit.TEXT, UiKit.font_bold)
	prompt_lbl.set_anchors_preset(Control.PRESET_CENTER)
	prompt_lbl.offset_left = -400; prompt_lbl.offset_right = 400; prompt_lbl.offset_top = 34; prompt_lbl.offset_bottom = 70
	prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_lbl.add_theme_constant_override("outline_size", 6)
	prompt_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	root.add_child(prompt_lbl)
	toast_box = VBoxContainer.new()
	toast_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	toast_box.offset_left = -430; toast_box.offset_right = -24; toast_box.offset_top = 20; toast_box.offset_bottom = 500
	toast_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	toast_box.add_theme_constant_override("separation", 6)
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast_box)
	hotbar = HBoxContainer.new()
	hotbar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hotbar.offset_left = -300; hotbar.offset_right = 300; hotbar.offset_top = -86; hotbar.offset_bottom = -28
	hotbar.alignment = BoxContainer.ALIGNMENT_CENTER
	hotbar.add_theme_constant_override("separation", 8)
	hotbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hotbar)
	click_hint = UiKit.label(L.t("click_to_play"), 22, UiKit.TEXT, UiKit.font_head)
	click_hint.set_anchors_preset(Control.PRESET_CENTER)
	click_hint.offset_left = -300; click_hint.offset_right = 300; click_hint.offset_top = -120; click_hint.offset_bottom = -80
	click_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	click_hint.visible = false
	root.add_child(click_hint)
	fade_rect = ColorRect.new()
	fade_rect.color = Color(0, 0, 0, 0)
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade_rect)
	Game.notify.connect(_on_notify)
	Game.achievement.connect(_on_achievement)
	Game.inventory_changed.connect(func(): if screen_name == "inventory": _fill_inventory())

func bind(p: Player) -> void:
	player = p
	stats.player = p
	compass.player = p
	refresh_hotbar()

func _process(delta: float) -> void:
	if player == null: return
	var playing := screen == null and not Game.in_menu
	stats.visible = playing; compass.visible = playing; hotbar.visible = playing
	crosshair.visible = playing and player.zoom < 0.5
	scope.visible = playing and player.zoom > 0.5
	prompt_lbl.text = player.prompt if playing else ""
	var h := int(Game.time_of_day); var m := int((Game.time_of_day - h) * 60.0)
	clock_lbl.text = "%s %d   %02d:%02d" % [L.t("day"), Game.day, h, m]
	clock_lbl.visible = playing
	temp_lbl.text = "%d °C  ·  %s" % [roundi(player.ambient_c), L.t("w_" + Game.world.sky.weather)] if not Game.world.underground else "%d °C" % roundi(player.ambient_c)
	temp_lbl.visible = playing
	_dmg = maxf(_dmg - delta * 1.5, 0.0)
	vig_mat.set_shader_parameter("damage", _dmg + clampf((30.0 - player.health) / 30.0, 0.0, 1.0) * 0.45)
	vig_mat.set_shader_parameter("cold", clampf((40.0 - player.warmth) / 40.0, 0.0, 1.0))
	vig_mat.set_shader_parameter("wet", player.wet / 100.0 * 0.5)
	click_hint.visible = playing and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not player.dead and not Game.world.flying
	if playing and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and Input.is_action_just_pressed("attack"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if Game.in_menu or player == null or player.dead: return
	if event is InputEventMouseButton and event.pressed and screen == null and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("inventory"):
		if screen_name == "inventory": close_screen()
		elif screen == null: open_inventory()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("build_book"):
		if screen_name == "book": close_screen()
		elif screen == null: open_book()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause"):
		if screen != null:
			close_screen()
		elif player.builder.active:
			player.builder.cancel()
		else:
			open_pause()
		get_viewport().set_input_as_handled()

func flash_damage() -> void:
	_dmg = 0.8

# ------------------------------------------------------------------ toasts
func _on_notify(text: String, kind: String) -> void:
	var pc := PanelContainer.new()
	var col := {"warn": Color(0.95, 0.45, 0.3), "item": UiKit.ICE, "story": UiKit.ACCENT, "save": Color(0.5, 0.9, 0.6)}.get(kind, UiKit.DIM)
	pc.add_theme_stylebox_override("panel", UiKit.panel_box(Color(0.04, 0.06, 0.08, 0.78), 4, Color(col.r, col.g, col.b, 0.5)))
	var l := UiKit.label(text, 17 if kind != "story" else 19, UiKit.TEXT if kind != "story" else UiKit.ACCENT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(360, 0)
	pc.add_child(l)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_box.add_child(pc)
	if toast_box.get_child_count() > 6: toast_box.get_child(0).queue_free()
	pc.modulate.a = 0.0
	var tw := pc.create_tween()
	tw.tween_property(pc, "modulate:a", 1.0, 0.2)
	tw.tween_interval(4.0 if kind != "story" else 7.0)
	tw.tween_property(pc, "modulate:a", 0.0, 0.6)
	tw.tween_callback(pc.queue_free)

func _on_achievement(id: String) -> void:
	Sfx.play("achievement")
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UiKit.panel_box(Color(0.06, 0.08, 0.1, 0.92), 8, UiKit.ACCENT))
	var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 16)
	var badge := AchBadge.new(); badge.custom_minimum_size = Vector2(56, 56); badge.id = id
	hb.add_child(badge)
	var vb := VBoxContainer.new()
	vb.add_child(UiKit.label(L.t("achievement_unlocked").to_upper(), 14, UiKit.ACCENT, UiKit.font_head))
	vb.add_child(UiKit.label(L.t("ach_" + id), 24, UiKit.TEXT, UiKit.font_head))
	var d := UiKit.label(L.t("ach_" + id + "_d"), 16, UiKit.DIM)
	vb.add_child(d)
	hb.add_child(vb)
	pc.add_child(hb)
	pc.set_anchors_preset(Control.PRESET_CENTER_TOP)
	pc.offset_top = 80; pc.offset_left = -260; pc.offset_right = 260
	root.add_child(pc)
	pc.modulate.a = 0.0
	var tw := pc.create_tween()
	tw.tween_property(pc, "modulate:a", 1.0, 0.35)
	tw.tween_interval(5.0)
	tw.tween_property(pc, "modulate:a", 0.0, 0.8)
	tw.tween_callback(pc.queue_free)

# ------------------------------------------------------------------ hotbar
func refresh_hotbar() -> void:
	if hotbar == null or player == null: return
	for c in hotbar.get_children(): c.queue_free()
	var tools := player.owned_tools()
	for i in tools.size():
		var t: String = tools[i]
		var pc := PanelContainer.new()
		var sel := t == player.equipped
		pc.add_theme_stylebox_override("panel", UiKit.panel_box(Color(0.05, 0.07, 0.09, 0.75 if sel else 0.45), 4, UiKit.ACCENT if sel else UiKit.LINE))
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 0)
		vb.add_child(UiKit.label(str(i + 1), 12, UiKit.ACCENT if sel else UiKit.DIM, UiKit.font_head))
		var cnt := ""
		if t == "bow": cnt = " (%d)" % player.inventory.get("arrow", 0)
		if t == "rifle": cnt = " (%d)" % player.inventory.get("rifle_ammo", 0)
		if t == "torch": cnt = " ×%d" % player.inventory.get("torch", 0)
		vb.add_child(UiKit.label(L.item(t) + cnt, 15, UiKit.TEXT if sel else UiKit.DIM, UiKit.font_bold))
		pc.add_child(vb)
		pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hotbar.add_child(pc)

# ------------------------------------------------------------------ screens
func _open(name_: String, node: Control) -> void:
	close_screen()
	screen = node; screen_name = name_
	root.add_child(node)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.input_locked = true

func close_screen() -> void:
	if screen: screen.queue_free()
	screen = null; screen_name = ""
	if player and not player.dead:
		player.input_locked = false
		if not Game.in_menu and not Game.world.flying: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_tree().paused = false
	Game.paused = false

func _dim_bg() -> Control:
	var c := ColorRect.new()
	c.color = Color(0.0, 0.01, 0.02, 0.55)
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	return c

# ---- inventory & crafting
var inv_grid: GridContainer
var craft_list: VBoxContainer
var inv_info: Label
func open_inventory() -> void:
	var bg := _dim_bg()
	var pc := UiKit.center_panel(bg, 1180, 680)
	var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 28)
	pc.add_child(hb)
	var left := VBoxContainer.new(); left.custom_minimum_size = Vector2(700, 0)
	left.add_child(UiKit.head(L.t("backpack"), 30))
	left.add_child(UiKit.label(L.t("inv_help"), 15, UiKit.DIM))
	var sc := ScrollContainer.new(); sc.custom_minimum_size = Vector2(700, 520); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inv_grid = GridContainer.new(); inv_grid.columns = 5
	inv_grid.add_theme_constant_override("h_separation", 10); inv_grid.add_theme_constant_override("v_separation", 10)
	sc.add_child(inv_grid)
	left.add_child(sc)
	inv_info = UiKit.label("", 15, UiKit.DIM)
	left.add_child(inv_info)
	hb.add_child(left)
	var right := VBoxContainer.new(); right.custom_minimum_size = Vector2(400, 0)
	right.add_child(UiKit.head(L.t("crafting"), 30))
	right.add_child(UiKit.label(L.t("craft_help"), 15, UiKit.DIM))
	var sc2 := ScrollContainer.new(); sc2.custom_minimum_size = Vector2(400, 540); sc2.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	craft_list = VBoxContainer.new(); craft_list.add_theme_constant_override("separation", 8)
	sc2.add_child(craft_list)
	right.add_child(sc2)
	hb.add_child(right)
	_open("inventory", bg)
	_fill_inventory()

func _fill_inventory() -> void:
	if inv_grid == null or not is_instance_valid(inv_grid): return
	for c in inv_grid.get_children(): c.queue_free()
	var keys := player.inventory.keys()
	keys.sort_custom(func(a, b): return Items.info(a).type < Items.info(b).type)
	for id in keys:
		var b := Button.new()
		b.custom_minimum_size = Vector2(128, 96)
		b.clip_text = true
		var col: Color = Items.info(id).color
		var st := UiKit.panel_box(Color(col.r * 0.25, col.g * 0.25, col.b * 0.25, 0.85), 6, Color(col.r, col.g, col.b, 0.6))
		b.add_theme_stylebox_override("normal", st)
		var st2 := st.duplicate(); st2.border_color = UiKit.ACCENT; st2.set_border_width_all(2)
		b.add_theme_stylebox_override("hover", st2)
		var worn := " ✓" if player.wearing.has(id) else ""
		b.text = "%s%s\n×%d" % [L.item(id), worn, player.inventory[id]]
		b.add_theme_font_size_override("font_size", 15)
		var iid: String = id
		b.pressed.connect(func(): player.consume(iid); _fill_inventory())
		b.mouse_entered.connect(func(): inv_info.text = L.item_desc(iid))
		var sw := ColorRect.new(); sw.color = col; sw.custom_minimum_size = Vector2(10, 10)
		sw.position = Vector2(8, 8); sw.size = Vector2(10, 10); sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(sw)
		inv_grid.add_child(b)
	for c in craft_list.get_children(): c.queue_free()
	for r in Items.RECIPES:
		var can := true
		for k in r.in.keys():
			if not player.has(k, r.in[k]): can = false
		if r.has("tool") and not player.has(r.tool): can = false
		var parts := []
		for k in r.in.keys(): parts.append("%d %s" % [r.in[k], L.item(k)])
		var out_id: String = r.out.keys()[0]
		var b2 := Button.new()
		b2.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b2.custom_minimum_size = Vector2(380, 58)
		b2.text = "%s ×%d\n%s%s" % [L.item(out_id), r.out[out_id], " + ".join(parts), (" · " + L.item(r.tool)) if r.has("tool") else ""]
		b2.add_theme_font_size_override("font_size", 15)
		b2.disabled = not can
		var rr: Dictionary = r
		b2.pressed.connect(func(): _craft(rr))
		craft_list.add_child(b2)

func _craft(r: Dictionary) -> void:
	for k in r.in.keys(): player.remove_item(k, r.in[k])
	for k in r.out.keys(): player.add_item(k, r.out[k])
	Sfx.play("build", -6.0, 1.4)
	_fill_inventory()

# ---- build book
var book_cat := "fire"
var book_pages: HBoxContainer
func open_book() -> void:
	var bg := _dim_bg()
	var paper := UiKit.panel_box(UiKit.PAPER, 10, Color(0.4, 0.3, 0.2, 0.8))
	paper.set_border_width_all(3)
	var pc := UiKit.center_panel(bg, 1120, 660, paper)
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 10)
	pc.add_child(vb)
	var top := HBoxContainer.new()
	top.add_child(UiKit.label(L.t("build_book"), 44, UiKit.INK, UiKit.font_hand))
	var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top.add_child(sp)
	top.add_child(UiKit.label(L.t("book_help"), 22, Color(0.35, 0.28, 0.2), UiKit.font_hand))
	vb.add_child(top)
	var tabs := HBoxContainer.new(); tabs.add_theme_constant_override("separation", 6)
	for c in Items.BUILD_CATEGORIES:
		var cc: String = c
		var tb := Button.new(); tb.text = L.t("cat_" + c)
		tb.add_theme_font_override("font", UiKit.font_hand); tb.add_theme_font_size_override("font_size", 26)
		var s := UiKit.panel_box(Color(0.8, 0.74, 0.6) if c != book_cat else Color(0.62, 0.5, 0.34), 4, Color(0.4, 0.3, 0.2, 0.6))
		tb.add_theme_stylebox_override("normal", s); tb.add_theme_stylebox_override("hover", s)
		tb.add_theme_color_override("font_color", UiKit.INK); tb.add_theme_color_override("font_hover_color", UiKit.INK)
		tb.pressed.connect(func(): book_cat = cc; Sfx.play("ui"); open_book())
		tabs.add_child(tb)
	vb.add_child(tabs)
	var grid := GridContainer.new(); grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14); grid.add_theme_constant_override("v_separation", 14)
	for id in Items.BLUEPRINTS.keys():
		if Items.BLUEPRINTS[id].cat != book_cat: continue
		grid.add_child(_bp_card(id))
	var sc := ScrollContainer.new(); sc.custom_minimum_size = Vector2(1080, 500)
	sc.add_child(grid)
	vb.add_child(sc)
	_open("book", bg)

func _bp_card(id: String) -> Control:
	var b := Button.new()
	b.custom_minimum_size = Vector2(345, 150)
	var s := UiKit.panel_box(Color(0.93, 0.89, 0.78), 6, Color(0.45, 0.35, 0.22, 0.5))
	var sh := s.duplicate(); sh.border_color = Color(0.7, 0.35, 0.1); sh.set_border_width_all(2)
	b.add_theme_stylebox_override("normal", s); b.add_theme_stylebox_override("hover", sh); b.add_theme_stylebox_override("pressed", sh)
	var vb := VBoxContainer.new(); vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.set_anchors_preset(Control.PRESET_FULL_RECT); vb.offset_left = 14; vb.offset_top = 8; vb.offset_right = -14
	vb.add_child(UiKit.label(L.bp(id), 30, UiKit.INK, UiKit.font_hand))
	var d := UiKit.label(L.t("bpd_" + id), 16, Color(0.3, 0.24, 0.18))
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; d.custom_minimum_size = Vector2(310, 0)
	vb.add_child(d)
	var parts := []
	var cost: Dictionary = Items.BLUEPRINTS[id].cost
	for k in cost.keys():
		var have: int = player.inventory.get(k, 0)
		parts.append("%s %d/%d" % [L.item(k), have, cost[k]])
	var cl := UiKit.label("  ·  ".join(parts), 15, Color(0.45, 0.2, 0.1), UiKit.font_bold)
	cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; cl.custom_minimum_size = Vector2(310, 0)
	vb.add_child(cl)
	for c in vb.get_children(): c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(vb)
	b.pressed.connect(func(): Sfx.play("ui"); close_screen(); player.builder.start(id))
	return b

# ---- storage box
var _store: Structure
var _store_a: VBoxContainer
var _store_b: VBoxContainer
func open_storage(s: Structure) -> void:
	_store = s
	var bg := _dim_bg()
	var pc := UiKit.center_panel(bg, 900, 560)
	var vb := VBoxContainer.new(); pc.add_child(vb)
	vb.add_child(UiKit.head(L.bp("storage_box"), 30))
	vb.add_child(UiKit.label(L.t("storage_help"), 15, UiKit.DIM))
	var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 20)
	_store_a = VBoxContainer.new(); _store_a.custom_minimum_size = Vector2(420, 420)
	_store_b = VBoxContainer.new(); _store_b.custom_minimum_size = Vector2(420, 420)
	hb.add_child(_store_a); hb.add_child(_store_b); vb.add_child(hb)
	_open("storage", bg)
	_fill_storage()

func _fill_storage() -> void:
	for c in _store_a.get_children(): c.queue_free()
	for c in _store_b.get_children(): c.queue_free()
	_store_a.add_child(UiKit.label(L.t("backpack"), 18, UiKit.ACCENT, UiKit.font_head))
	_store_b.add_child(UiKit.label(L.t("box"), 18, UiKit.ACCENT, UiKit.font_head))
	for id in player.inventory.keys():
		if id in ["axe", "knife", "flint"]: continue
		_store_a.add_child(UiKit.button("%s ×%d  →" % [L.item(id), player.inventory[id]], _store_put.bind(id), 400))
	for id in _store.state.items.keys():
		_store_b.add_child(UiKit.button("←  %s ×%d" % [L.item(id), _store.state.items[id]], _store_take.bind(id), 400))

func _store_put(id: String) -> void:
	var n: int = player.inventory.get(id, 0)
	player.remove_item(id, n)
	_store.state.items[id] = int(_store.state.items.get(id, 0)) + n
	_fill_storage()

func _store_take(id: String) -> void:
	var n: int = int(_store.state.items[id])
	var got := player.add_item(id, n, true)
	_store.state.items[id] = n - got
	if _store.state.items[id] <= 0: _store.state.items.erase(id)
	_fill_storage()

# ---- notes
func show_note(id: String) -> void:
	var bg := _dim_bg()
	var paper := UiKit.panel_box(UiKit.PAPER, 4, Color(0.4, 0.3, 0.2, 0.6))
	paper.content_margin_left = 40; paper.content_margin_right = 40; paper.content_margin_top = 30
	var pc := UiKit.center_panel(bg, 640, 560, paper)
	var vb := VBoxContainer.new(); pc.add_child(vb)
	var txt := L.note(id)
	var l := UiKit.label(txt, 27, UiKit.INK, UiKit.font_hand)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(560, 440)
	vb.add_child(l)
	vb.add_child(UiKit.label(L.t("close_hint"), 16, Color(0.4, 0.3, 0.2)))
	bg.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: close_screen())
	_open("note", bg)
	if id == "note_plane":
		Game.flags["knows_code"] = true

# ---- keypad
func open_keypad() -> void:
	var bg := _dim_bg()
	var pc := UiKit.center_panel(bg, 360, 520, UiKit.panel_box(Color(0.12, 0.13, 0.14, 0.97), 8, Color(0.5, 0.5, 0.5, 0.4)))
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 10); pc.add_child(vb)
	vb.add_child(UiKit.head(L.t("keypad_title"), 22, UiKit.DIM))
	var disp := UiKit.label("____", 44, Color(0.3, 1.0, 0.5), UiKit.font_head)
	disp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(disp)
	var code := [""]
	var grid := GridContainer.new(); grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8); grid.add_theme_constant_override("v_separation", 8)
	for k in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "C", "0", "OK"]:
		var kk: String = k
		var b := UiKit.button(k, func():
			Sfx.play("beep")
			if kk == "C": code[0] = ""
			elif kk == "OK":
				if Game.world.try_code(code[0]):
					disp.text = "OPEN"; disp.add_theme_color_override("font_color", Color(0.3, 1.0, 0.5))
					get_tree().create_timer(0.8).timeout.connect(close_screen)
					return
				else:
					Sfx.play("error"); code[0] = ""; disp.text = "ERROR"
					disp.add_theme_color_override("font_color", Color(1, 0.3, 0.2))
					return
			elif code[0].length() < 4: code[0] += kk
			disp.add_theme_color_override("font_color", Color(0.3, 1.0, 0.5))
			disp.text = code[0] + "_".repeat(4 - code[0].length()), 96)
		b.custom_minimum_size = Vector2(96, 70)
		grid.add_child(b)
	vb.add_child(grid)
	if Game.flags.get("knows_code", false):
		vb.add_child(UiKit.label(L.t("code_hint") % Game.bunker_code, 15, UiKit.DIM))
	_open("keypad", bg)

# ---- ending choice
func open_ending_choice() -> void:
	if not Game.flags.get("hangar_open", false):
		Game.toast(L.t("hangar_closed"), "warn"); return
	var bg := _dim_bg()
	var pc := UiKit.center_panel(bg, 700, 380)
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 14); pc.add_child(vb)
	vb.add_child(UiKit.head(L.t("end_title"), 34, UiKit.ACCENT))
	var d := UiKit.label(L.t("end_text"), 18, UiKit.TEXT)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; d.custom_minimum_size = Vector2(640, 0)
	vb.add_child(d)
	vb.add_child(UiKit.button(L.t("end_escape"), func(): close_screen(); get_parent().play_ending(), 640))
	vb.add_child(UiKit.button(L.t("end_stay"), func(): close_screen(); Game.world.spawn_free_plane(player), 640))
	vb.add_child(UiKit.button(L.t("cancel"), close_screen, 640))
	_open("ending", bg)

# ---- pause
func open_pause() -> void:
	var bg := _dim_bg()
	var pc := UiKit.center_panel(bg, 420, 470)
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 12); pc.add_child(vb)
	vb.add_child(UiKit.head(L.t("paused"), 36))
	vb.add_child(UiKit.button(L.t("resume"), close_screen, 380))
	vb.add_child(UiKit.button(L.t("settings"), func(): open_settings(), 380))
	vb.add_child(UiKit.button(L.t("achievements"), func(): open_achievements(), 380))
	vb.add_child(UiKit.button(L.t("controls"), func(): open_controls(), 380))
	var hint := UiKit.label(L.t("save_hint"), 15, UiKit.DIM)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; hint.custom_minimum_size = Vector2(380, 0)
	vb.add_child(hint)
	vb.add_child(UiKit.button(L.t("main_menu"), func(): close_screen(); get_parent().back_to_menu(), 380))
	_open("pause", bg)
	Game.paused = true

func open_settings(back: Callable = Callable()) -> void:
	var bg := _dim_bg()
	var pc := UiKit.center_panel(bg, 560, 560)
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 14); pc.add_child(vb)
	SettingsUi.build(vb, func():
		if back.is_valid(): close_screen(); back.call()
		else: open_pause())
	_open("settings", bg)
	Game.paused = true

func open_achievements() -> void:
	var bg := _dim_bg()
	var pc := UiKit.center_panel(bg, 720, 620)
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 8); pc.add_child(vb)
	AchievementsUi.build(vb, func(): open_pause())
	_open("ach", bg)

func open_controls() -> void:
	var bg := _dim_bg()
	var pc := UiKit.center_panel(bg, 760, 620)
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 6); pc.add_child(vb)
	vb.add_child(UiKit.head(L.t("controls"), 30))
	var l := UiKit.label(L.t("controls_text"), 17, UiKit.TEXT)
	vb.add_child(l)
	vb.add_child(UiKit.button(L.t("back"), func(): open_pause(), 300))
	_open("controls", bg)

# ------------------------------------------------------------------ fades
func fade(t: float) -> void:
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", 1.0, t)
	tw.tween_interval(0.3)
	tw.tween_property(fade_rect, "color:a", 0.0, t)

func fade_sleep() -> void:
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", 1.0, 0.8)
	tw.tween_interval(1.2)
	tw.tween_property(fade_rect, "color:a", 0.0, 1.2)

func fade_to(a: float, t: float) -> Tween:
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", a, t)
	return tw
