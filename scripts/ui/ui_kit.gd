class_name UiKit
extends RefCounted
## Shared fonts, colors and widget helpers for all UI.

const BG := Color(0.05, 0.07, 0.09, 0.82)
const BG2 := Color(0.09, 0.12, 0.15, 0.9)
const LINE := Color(0.75, 0.85, 0.95, 0.18)
const TEXT := Color(0.92, 0.94, 0.96)
const DIM := Color(0.62, 0.68, 0.74)
const ACCENT := Color(0.98, 0.72, 0.32)
const ICE := Color(0.62, 0.84, 1.0)
const PAPER := Color(0.88, 0.83, 0.70)
const INK := Color(0.18, 0.14, 0.1)

static var font_head: FontFile
static var font_body: FontFile
static var font_bold: FontFile
static var font_hand: FontFile
static var theme: Theme

static func init() -> void:
	if theme: return
	font_head = load("res://assets/fonts/Oswald.ttf")
	font_body = load("res://assets/fonts/Barlow-Medium.ttf")
	font_bold = load("res://assets/fonts/Barlow-SemiBold.ttf")
	font_hand = load("res://assets/fonts/Caveat.ttf")
	theme = Theme.new()
	theme.default_font = font_body
	theme.default_font_size = 18
	theme.set_color("font_color", "Label", TEXT)
	var btn := StyleBoxFlat.new()
	btn.bg_color = Color(0.12, 0.16, 0.2, 0.85); btn.border_color = LINE
	btn.set_border_width_all(1); btn.set_corner_radius_all(4)
	btn.content_margin_left = 18; btn.content_margin_right = 18; btn.content_margin_top = 8; btn.content_margin_bottom = 8
	var hov := btn.duplicate(); hov.bg_color = Color(0.2, 0.26, 0.32, 0.95); hov.border_color = ACCENT
	var prs := btn.duplicate(); prs.bg_color = Color(0.3, 0.24, 0.12, 0.95); prs.border_color = ACCENT
	var dis := btn.duplicate(); dis.bg_color = Color(0.1, 0.11, 0.12, 0.6); dis.border_color = Color(1, 1, 1, 0.05)
	var foc := hov.duplicate()
	theme.set_stylebox("normal", "Button", btn)
	theme.set_stylebox("hover", "Button", hov)
	theme.set_stylebox("pressed", "Button", prs)
	theme.set_stylebox("disabled", "Button", dis)
	theme.set_stylebox("focus", "Button", foc)
	theme.set_color("font_color", "Button", TEXT)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.3))
	theme.set_font("font", "Button", font_bold)
	theme.set_font_size("font_size", "Button", 18)
	var panel := StyleBoxFlat.new()
	panel.bg_color = BG; panel.border_color = LINE; panel.set_border_width_all(1); panel.set_corner_radius_all(6)
	panel.content_margin_left = 20; panel.content_margin_right = 20; panel.content_margin_top = 16; panel.content_margin_bottom = 16
	theme.set_stylebox("panel", "PanelContainer", panel)
	var sl := StyleBoxFlat.new(); sl.bg_color = Color(1, 1, 1, 0.15); sl.content_margin_top = 3; sl.content_margin_bottom = 3
	theme.set_stylebox("slider", "HSlider", sl)
	var sa := StyleBoxFlat.new(); sa.bg_color = ACCENT; sa.content_margin_top = 3; sa.content_margin_bottom = 3
	theme.set_stylebox("grabber_area", "HSlider", sa)
	theme.set_stylebox("grabber_area_highlight", "HSlider", sa)
	var sc := StyleBoxFlat.new(); sc.bg_color = Color(1, 1, 1, 0.2); sc.set_corner_radius_all(3)
	theme.set_stylebox("scroll", "VScrollBar", StyleBoxEmpty.new())
	theme.set_stylebox("grabber", "VScrollBar", sc)
	theme.set_stylebox("grabber_highlight", "VScrollBar", sc)
	theme.set_stylebox("grabber_pressed", "VScrollBar", sc)

static func label(text: String, size: int = 18, col: Color = TEXT, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if font: l.add_theme_font_override("font", font)
	return l

static func head(text: String, size: int = 28, col: Color = TEXT) -> Label:
	var l := label(text, size, col, font_head)
	return l

static func button(text: String, cb: Callable, min_w: int = 260) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, 44)
	b.pressed.connect(func(): Sfx.play("ui"); cb.call())
	return b

static func panel_box(col: Color = BG, radius: int = 6, border: Color = LINE) -> StyleBoxFlat:
	var p := StyleBoxFlat.new()
	p.bg_color = col; p.border_color = border; p.set_border_width_all(1); p.set_corner_radius_all(radius)
	p.content_margin_left = 16; p.content_margin_right = 16; p.content_margin_top = 12; p.content_margin_bottom = 12
	return p

static func center_panel(parent: Control, w: int, h: int, style: StyleBox = null) -> PanelContainer:
	## Centred panel that stays centred at any window size (CenterContainer fills the parent).
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(cc)
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(w, h)
	if style: pc.add_theme_stylebox_override("panel", style)
	cc.add_child(pc)
	return pc
