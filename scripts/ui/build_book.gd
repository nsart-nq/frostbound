class_name BuildBook
extends Control
## The survival build book: leather notebook with paper pages, ribbon bookmarks
## per category, a rotating 3D preview of the selected blueprint and a stamp
## to place it.

const CAT_COLORS := {
	"fire": Color(0.72, 0.24, 0.14), "shelter": Color(0.32, 0.46, 0.28), "furniture": Color(0.55, 0.38, 0.22),
	"survival": Color(0.26, 0.42, 0.58), "tech": Color(0.45, 0.47, 0.52), "defense": Color(0.48, 0.18, 0.24),
}
const INK := Color(0.16, 0.12, 0.09)
const INK_SOFT := Color(0.33, 0.26, 0.19)
const INK_GREEN := Color(0.16, 0.42, 0.18)
const INK_RED := Color(0.62, 0.14, 0.1)

var player: Player
var on_close: Callable
var cat := "fire"
var selected := ""
var book: Control
var ribbons: VBoxContainer
var list_box: VBoxContainer
var cat_title: Label
var right_page: Control
var left_page: Control
var name_lbl: Label
var desc_lbl: Label
var cost_box: VBoxContainer
var stamp: Button
var vp: SubViewport
var pivot: Node3D
var cam: Camera3D

static var _paper: Texture2D
static var _leather: Texture2D

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _paper == null:
		_paper = load("res://assets/textures/paper_albedo.jpg")
		_leather = load("res://assets/textures/leather_albedo.jpg")
	var dim := ColorRect.new(); dim.color = Color(0.0, 0.01, 0.02, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var cc := CenterContainer.new(); cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(cc)
	book = Control.new()
	book.custom_minimum_size = Vector2(1300, 770)
	cc.add_child(book)
	_build_cover()
	_build_ribbons()
	_select_cat(cat, false)
	# opening animation
	book.pivot_offset = Vector2(650, 385)
	book.scale = Vector2(0.92, 0.92); book.modulate.a = 0.0
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(book, "scale", Vector2.ONE, 0.35)
	tw.tween_property(book, "modulate:a", 1.0, 0.2)
	Sfx.play("book_open", -4.0)

func _tex_box(tex: Texture2D, margin: float, tile: bool = false) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.content_margin_left = margin; sb.content_margin_right = margin
	sb.content_margin_top = margin; sb.content_margin_bottom = margin
	if tile:
		sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	return sb

func _build_cover() -> void:
	var cover := PanelContainer.new()
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.add_theme_stylebox_override("panel", _tex_box(_leather, 26, true))
	book.add_child(cover)
	# stitched border
	var stitch := StitchFrame.new()
	stitch.set_anchors_preset(Control.PRESET_FULL_RECT)
	stitch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	book.add_child(stitch)
	var pages := HBoxContainer.new()
	pages.add_theme_constant_override("separation", 0)
	cover.add_child(pages)
	left_page = PanelContainer.new()
	left_page.add_theme_stylebox_override("panel", _tex_box(_paper, 38))
	left_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pages.add_child(left_page)
	var spine := SpineShade.new()
	spine.custom_minimum_size = Vector2(34, 0)
	pages.add_child(spine)
	right_page = PanelContainer.new()
	right_page.add_theme_stylebox_override("panel", _tex_box(_paper, 34))
	right_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pages.add_child(right_page)
	# ---- left page: category title + list
	var lv := VBoxContainer.new(); lv.add_theme_constant_override("separation", 6)
	left_page.add_child(lv)
	var top := HBoxContainer.new()
	top.add_child(_ink(L.t("build_book"), 26, INK_SOFT))
	var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top.add_child(sp)
	top.add_child(_ink(L.t("book_close"), 22, INK_SOFT))
	lv.add_child(top)
	cat_title = _ink("", 64, INK)
	lv.add_child(cat_title)
	var squiggle := InkLine.new(); squiggle.custom_minimum_size = Vector2(0, 14)
	lv.add_child(squiggle)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_box = VBoxContainer.new(); list_box.add_theme_constant_override("separation", 2)
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list_box)
	lv.add_child(sc)
	lv.add_child(_ink(L.t("book_help"), 22, INK_SOFT))
	# ---- right page: photo of the model, details, stamp
	var rv := VBoxContainer.new(); rv.add_theme_constant_override("separation", 8)
	right_page.add_child(rv)
	var photo_holder := CenterContainer.new()
	rv.add_child(photo_holder)
	var photo := PanelContainer.new()
	var white := StyleBoxFlat.new(); white.bg_color = Color(0.96, 0.95, 0.9)
	white.set_content_margin_all(10); white.content_margin_bottom = 26
	white.shadow_color = Color(0, 0, 0, 0.35); white.shadow_size = 8; white.shadow_offset = Vector2(3, 4)
	photo.add_theme_stylebox_override("panel", white)
	photo.rotation_degrees = -1.6
	photo_holder.add_child(photo)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = false
	vp.size = Vector2i(500, 290)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var tr := TextureRect.new()
	tr.custom_minimum_size = Vector2(500, 290)
	tr.texture = vp.get_texture()
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	var opaque := ShaderMaterial.new()
	opaque.shader = load("res://shaders/opaque_canvas.gdshader")
	tr.material = opaque
	photo.add_child(tr)
	_setup_preview_world()
	var tape_layer := Control.new()   # PanelContainer stretches direct children; tapes live on their own layer
	tape_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	photo.add_child(tape_layer)
	for corner in [Vector2(-28, -18), Vector2(462, -20)]:
		var tape := ColorRect.new(); tape.color = Color(0.92, 0.88, 0.7, 0.8)
		tape.size = Vector2(76, 24); tape.position = corner; tape.rotation_degrees = -8 if corner.x < 0 else 9
		tape.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tape_layer.add_child(tape)
	name_lbl = _ink("", 52, INK)
	rv.add_child(name_lbl)
	desc_lbl = _ink("", 26, INK_SOFT)
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.custom_minimum_size = Vector2(520, 0)
	rv.add_child(desc_lbl)
	rv.add_child(_ink(L.t("book_needs"), 26, INK))
	cost_box = VBoxContainer.new(); cost_box.add_theme_constant_override("separation", -4)
	rv.add_child(cost_box)
	var bottom := HBoxContainer.new()
	var sp2 := Control.new(); sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL; bottom.add_child(sp2)
	stamp = Button.new()
	stamp.text = L.t("book_place")
	stamp.add_theme_font_override("font", UiKit.font_head)
	stamp.add_theme_font_size_override("font_size", 30)
	for st in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.7, 0.12, 0.08, 0.08 if st == "normal" else 0.18)
		sb.border_color = INK_RED; sb.set_border_width_all(4); sb.set_corner_radius_all(6)
		sb.content_margin_left = 26; sb.content_margin_right = 26; sb.content_margin_top = 6; sb.content_margin_bottom = 6
		stamp.add_theme_stylebox_override(st, sb)
	stamp.add_theme_color_override("font_color", INK_RED)
	stamp.add_theme_color_override("font_hover_color", INK_RED.darkened(0.2))
	stamp.rotation_degrees = -5
	stamp.pressed.connect(_place)
	bottom.add_child(stamp)
	rv.add_child(bottom)

func _setup_preview_world() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.5, 0.55, 0.58)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.78, 0.85)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.75   # slightly faded, like an old photo
	env.adjustment_contrast = 1.08
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 35, 0)
	sun.light_energy = 1.1; sun.light_color = Color(1.0, 0.93, 0.82)
	sun.shadow_enabled = true
	vp.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(16, 16)
	ground.mesh = pm
	ground.material_override = Mk.color_mat(Color(0.42, 0.38, 0.3), 1.0)
	vp.add_child(ground)
	pivot = Node3D.new(); vp.add_child(pivot)
	cam = Camera3D.new(); cam.fov = 40.0
	vp.add_child(cam)

func _ink(t: String, size: int, col: Color) -> Label:
	var l := Label.new(); l.text = t
	l.add_theme_font_override("font", UiKit.font_hand)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

func _build_ribbons() -> void:
	ribbons = VBoxContainer.new()
	ribbons.add_theme_constant_override("separation", 10)
	ribbons.position = Vector2(-128, 70)
	book.add_child(ribbons)

func _refresh_ribbons() -> void:
	for c in ribbons.get_children(): c.queue_free()
	for c in Items.BUILD_CATEGORIES:
		var cc: String = c
		var b := Button.new()
		b.text = L.t("cat_" + c)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(150 if c == cat else 136, 50)
		b.add_theme_font_override("font", UiKit.font_hand)
		b.add_theme_font_size_override("font_size", 30)
		var col: Color = CAT_COLORS[c]
		for st in ["normal", "hover", "pressed", "focus"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = col.lightened(0.12) if st == "hover" or c == cat else col
			sb.corner_radius_top_left = 6; sb.corner_radius_bottom_left = 6
			sb.content_margin_left = 16
			sb.shadow_color = Color(0, 0, 0, 0.35); sb.shadow_size = 4
			b.add_theme_stylebox_override(st, sb)
		b.add_theme_color_override("font_color", Color(0.98, 0.95, 0.88))
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		b.position.x = 0 if c == cat else 14
		b.pressed.connect(func(): if cc != cat: _select_cat(cc, true))
		ribbons.add_child(b)

func _select_cat(c: String, animate: bool) -> void:
	cat = c
	_refresh_ribbons()
	cat_title.text = L.t("cat_" + c)
	cat_title.add_theme_color_override("font_color", CAT_COLORS[c].darkened(0.35))
	for ch in list_box.get_children(): ch.queue_free()
	var first := ""
	for id in Items.BLUEPRINTS.keys():
		if Items.BLUEPRINTS[id].cat != c: continue
		if first == "": first = id
		list_box.add_child(_entry(id))
	if animate:
		Sfx.play("page", -2.0, randf_range(0.95, 1.08))
		for page in [left_page, right_page]:
			page.pivot_offset = Vector2(0 if page == right_page else page.size.x, page.size.y * 0.5)
			page.scale = Vector2(0.02, 1.0)
			var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tw.tween_property(page, "scale", Vector2.ONE, 0.28)
	_select(first)

func _affordable(id: String) -> bool:
	var cost: Dictionary = Items.BLUEPRINTS[id].cost
	for k in cost.keys():
		if not player.has(k, cost[k]): return false
	return true

func _entry(id: String) -> Button:
	var b := Button.new()
	b.flat = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.text = ("✓ " if _affordable(id) else "•  ") + L.bp(id)
	b.add_theme_font_override("font", UiKit.font_hand)
	b.add_theme_font_size_override("font_size", 38)
	b.add_theme_color_override("font_color", INK_GREEN.darkened(0.2) if _affordable(id) else INK)
	b.add_theme_color_override("font_hover_color", CAT_COLORS[cat].darkened(0.2))
	b.add_theme_color_override("font_focus_color", CAT_COLORS[cat].darkened(0.2))
	var hl := StyleBoxFlat.new(); hl.bg_color = Color(0.55, 0.42, 0.2, 0.12); hl.set_corner_radius_all(4)
	b.add_theme_stylebox_override("hover", hl)
	b.add_theme_stylebox_override("focus", hl)
	b.add_theme_stylebox_override("pressed", hl)
	b.mouse_entered.connect(func(): if selected != id: _select(id))
	b.pressed.connect(func(): _select(id))
	return b

func _select(id: String) -> void:
	if id == "": return
	selected = id
	name_lbl.text = L.bp(id)
	desc_lbl.text = L.t("bpd_" + id)
	for c in cost_box.get_children(): c.queue_free()
	var cost: Dictionary = Items.BLUEPRINTS[id].cost
	for k in cost.keys():
		var have: int = player.inventory.get(k, 0)
		var ok = have >= cost[k]
		var row := HBoxContainer.new()
		row.add_child(_ink(("✓  " if ok else "✗  ") + "%s" % L.item(k), 32, INK_GREEN if ok else INK_RED))
		var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(sp)
		row.add_child(_ink("%d / %d" % [mini(have, 999), cost[k]], 32, INK_GREEN if ok else INK_RED))
		cost_box.add_child(row)
	# 3D preview
	for c in pivot.get_children(): c.queue_free()
	var model := Structures.build_mesh(id)
	pivot.add_child(model)
	if id in ["campfire", "big_fire"]:
		var f := FireFx.new(); model.add_child(f); f.set_lit(true, 0.8 if id == "campfire" else 1.3)
	var aabb := _aabb(model)
	var ext := maxf(maxf(aabb.size.x, aabb.size.z), aabb.size.y * 1.4)
	var center := aabb.get_center()
	model.position = Vector3(-center.x, 0, -center.z)
	cam.position = Vector3(0, aabb.size.y * 0.6 + ext * 0.55, ext * 1.75 + 0.8)
	cam.look_at(Vector3(0, aabb.size.y * 0.4, 0))

func _aabb(n: Node) -> AABB:
	var out := AABB()
	var first := true
	var stack := [n]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		if c is MeshInstance3D and c.mesh:
			var a: AABB = (c as MeshInstance3D).transform * c.mesh.get_aabb()
			out = a if first else out.merge(a)
			first = false
		for ch in c.get_children(): stack.append(ch)
	if first: return AABB(Vector3(-1, 0, -1), Vector3(2, 1, 2))
	return out

func _process(delta: float) -> void:
	if pivot:
		pivot.rotate_y(delta * 0.5)

func _place() -> void:
	if selected == "": return
	Sfx.play("build", -2.0)
	var id := selected
	if on_close.is_valid(): on_close.call()
	player.builder.start(id)
