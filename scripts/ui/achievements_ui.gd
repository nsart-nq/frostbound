class_name AchievementsUi
extends RefCounted

static func build(vb: VBoxContainer, back: Callable) -> void:
	vb.add_child(UiKit.head(L.t("achievements"), 32))
	vb.add_child(UiKit.label(L.t("ach_count") % [Game.achievements_unlocked.size(), Game.ACHIEVEMENTS.size()], 16, UiKit.DIM))
	var sc := ScrollContainer.new(); sc.custom_minimum_size = Vector2(660, 440)
	var list := VBoxContainer.new(); list.add_theme_constant_override("separation", 8)
	for id in Game.ACHIEVEMENTS.keys():
		var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 14)
		var b := AchBadge.new(); b.id = id; b.unlocked = Game.achievements_unlocked.has(id)
		b.custom_minimum_size = Vector2(48, 48)
		hb.add_child(b)
		var v := VBoxContainer.new()
		var got: bool = Game.achievements_unlocked.has(id)
		v.add_child(UiKit.label(L.t("ach_" + id), 20, UiKit.TEXT if got else UiKit.DIM, UiKit.font_head))
		v.add_child(UiKit.label(L.t("ach_" + id + "_d") if got else L.t("ach_locked"), 15, UiKit.DIM))
		hb.add_child(v)
		list.add_child(hb)
	sc.add_child(list)
	vb.add_child(sc)
	vb.add_child(UiKit.button(L.t("back"), back, 300))
