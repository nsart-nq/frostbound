class_name SettingsUi
extends RefCounted

static func build(vb: VBoxContainer, back: Callable) -> void:
	vb.add_child(UiKit.head(L.t("settings"), 32))
	var lang := HBoxContainer.new(); lang.add_theme_constant_override("separation", 10)
	lang.add_child(_lbl(L.t("language")))
	for code in ["de", "en"]:
		var c: String = code
		var b := UiKit.button("Deutsch" if c == "de" else "English", func():
			L.lang = c; Game.save_settings(); Game.emit_signal("language_changed")
			for ch in vb.get_children(): ch.queue_free()
			build(vb, back), 140)
		b.disabled = L.lang == c
		lang.add_child(b)
	vb.add_child(lang)
	vb.add_child(_slider(L.t("sensitivity"), 0.0005, 0.006, Game.mouse_sensitivity, func(v): Game.mouse_sensitivity = v))
	vb.add_child(_slider(L.t("fov"), 60.0, 100.0, Game.fov, func(v):
		Game.fov = v
		if Game.player: Game.player.cam.fov = v))
	vb.add_child(_slider(L.t("volume"), 0.0, 1.0, Game.master_volume, func(v):
		Game.master_volume = v; AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.001)))))
	var q := HBoxContainer.new(); q.add_theme_constant_override("separation", 8)
	q.add_child(_lbl(L.t("quality")))
	for i in 3:
		var qi: int = i
		var b2 := UiKit.button(L.t("q_%d" % i), func():
			Game.quality = qi; Game.save_settings(); Game.apply_quality()
			for ch in vb.get_children(): ch.queue_free()
			build(vb, back), 100)
		b2.disabled = Game.quality == i
		q.add_child(b2)
	vb.add_child(q)
	var inv := CheckBox.new(); inv.text = L.t("invert_y"); inv.button_pressed = Game.invert_y
	inv.toggled.connect(func(v): Game.invert_y = v)
	vb.add_child(inv)
	vb.add_child(UiKit.button(L.t("back"), func(): Game.save_settings(); back.call(), 300))

static func _lbl(t: String) -> Label:
	var l := UiKit.label(t, 17, UiKit.DIM)
	l.custom_minimum_size = Vector2(170, 0)
	return l

static func _slider(t: String, mn: float, mx: float, v: float, cb: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_child(_lbl(t))
	var s := HSlider.new()
	s.min_value = mn; s.max_value = mx; s.step = (mx - mn) / 100.0; s.value = v
	s.custom_minimum_size = Vector2(300, 24)
	s.value_changed.connect(cb)
	h.add_child(s)
	return h
