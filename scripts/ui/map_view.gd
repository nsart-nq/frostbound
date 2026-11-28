class_name MapView
extends Control
## Hand-drawn expedition map of the island. Only explored areas are inked in;
## the player, discovered places and your base are marked on it.

const MAP_PX := 720.0
var player: Player
var map_rect: TextureRect
var overlay: MapOverlay

static var _map_tex: ImageTexture

static func build_texture(t: Terrain) -> ImageTexture:
	if _map_tex: return _map_tex
	var n := Terrain.RES + 1
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var h := t.heights
	var paper := Color(0.86, 0.80, 0.64)
	for j in n:
		for i in n:
			var y := h[j * n + i]
			var hl := h[j * n + maxi(i - 1, 0)]; var hr := h[j * n + mini(i + 1, n - 1)]
			var hd := h[maxi(j - 1, 0) * n + i]; var hu := h[mini(j + 1, n - 1) * n + i]
			var nx := (hl - hr) / (2.0 * Terrain.STEP); var nz := (hd - hu) / (2.0 * Terrain.STEP)
			var slope := sqrt(nx * nx + nz * nz)
			var x := -Terrain.HALF + i * Terrain.STEP; var z := -Terrain.HALF + j * Terrain.STEP
			var c: Color
			if y < 0.0:
				c = Color(0.45, 0.6, 0.66).lerp(Color(0.3, 0.44, 0.55), clampf(-y / 25.0, 0.0, 1.0))
			elif t.is_lake(x, z):
				c = Color(0.42, 0.58, 0.64)
			elif y < 3.0:
				c = Color(0.85, 0.78, 0.6)
			elif y > Terrain.SNOW_LINE + 10.0 and slope < 1.1:
				c = Color(0.95, 0.94, 0.9)
			elif slope > 0.75:
				c = Color(0.6, 0.57, 0.52)
			else:
				var f := t.forest_density(x, z) if (i % 2 == 0 and j % 2 == 0) else -1.0
				if f < 0.0: f = t.mask_img.get_pixel(clampi(i / 2, 0, 255), clampi(j / 2, 0, 255)).r
				c = Color(0.68, 0.72, 0.5).lerp(Color(0.38, 0.5, 0.34), clampf(f * 1.3, 0.0, 1.0))
				c = c.lerp(Color(0.66, 0.6, 0.5), smoothstep(Terrain.SNOW_LINE - 120.0, Terrain.SNOW_LINE, y))
			# hill shading from the north-west
			var shade := clampf(1.0 + (nx * -0.7 + nz * -0.7) * 0.9, 0.55, 1.35)
			c = Color(c.r * shade, c.g * shade, c.b * shade)
			# contour lines every 25 m
			if y > 0.0:
				var band := floorf(y / 25.0)
				if floorf(hr / 25.0) != band or floorf(hu / 25.0) != band:
					c = c.darkened(0.28 if int(band) % 4 != 0 else 0.45)
			elif y > -0.8:
				c = c.darkened(0.35)  # coastline
			img.set_pixel(i, j, paper.lerp(c, 0.82))
	_map_tex = ImageTexture.create_from_image(img)
	return _map_tex

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new(); dim.color = Color(0.0, 0.01, 0.02, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var cc := CenterContainer.new(); cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(cc)
	var sheet := PanelContainer.new()
	var sb := StyleBoxTexture.new(); sb.texture = load("res://assets/textures/paper_albedo.jpg")
	sb.content_margin_left = 34; sb.content_margin_right = 34; sb.content_margin_top = 24; sb.content_margin_bottom = 24
	sheet.add_theme_stylebox_override("panel", sb)
	sheet.rotation_degrees = 0.6
	cc.add_child(sheet)
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 6)
	sheet.add_child(vb)
	var title := Label.new(); title.text = L.t("map_title")
	title.add_theme_font_override("font", UiKit.font_hand); title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", Color(0.18, 0.13, 0.09))
	vb.add_child(title)
	var holder := Control.new(); holder.custom_minimum_size = Vector2(MAP_PX, MAP_PX)
	vb.add_child(holder)
	map_rect = TextureRect.new()
	map_rect.texture = build_texture(Game.world.terrain)
	map_rect.size = Vector2(MAP_PX, MAP_PX)
	map_rect.stretch_mode = TextureRect.STRETCH_SCALE
	map_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/map_reveal.gdshader")
	# the expedition map shows the whole island; places get marked once discovered
	Game.world.reveal(Vector3.ZERO, 4000.0)
	mat.set_shader_parameter("explored", Game.world.explored_texture())
	map_rect.material = mat
	holder.add_child(map_rect)
	overlay = MapOverlay.new()
	overlay.size = Vector2(MAP_PX, MAP_PX)
	overlay.player = player
	holder.add_child(overlay)
	var hint := Label.new(); hint.text = L.t("map_hint2")
	hint.add_theme_font_override("font", UiKit.font_hand); hint.add_theme_font_size_override("font_size", 24)
	hint.add_theme_color_override("font_color", Color(0.35, 0.27, 0.2))
	vb.add_child(hint)
	Sfx.play("page", -4.0)
