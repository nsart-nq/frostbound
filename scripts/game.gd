extends Node
## Global game state: time, settings, input map, achievements, save/load.

signal notify(text: String, kind: String)
signal achievement(id: String)
signal thunder
signal language_changed
signal inventory_changed

const SAVE_DIR := "user://saves"
const SETTINGS_PATH := "user://settings.cfg"
const DAY_MINUTES := 24.0  # real minutes per in-game day

var time_of_day := 7.5       # hours
var day := 1
var daylight := 1.0
var raining := false
var wind := 0.5
var player_indoors := false
var weather_locked := false
var sleeping := false
var paused := false
var in_menu := true
var world_seed := 4711
var bunker_code := "0000"
var slot := 1
var mouse_sensitivity := 0.0022
var invert_y := false
var quality := 1            # 0 low, 1 medium, 2 high
var fov := 75.0
var master_volume := 0.8

var achievements_unlocked := {}
var flags := {}              # story flags: ship_looted, plane_found, bunker_open, ...
var world: Node = null       # set by main (World node)
var player: Node = null
var hud: Node = null

const ACHIEVEMENTS := {
	"summit": {"icon": "▲"},
	"first_fire": {"icon": "🔥"},
	"first_shelter": {"icon": "⌂"},
	"lumberjack": {"icon": "🪓"},
	"hunter": {"icon": "➶"},
	"plane": {"icon": "✈"},
	"temple": {"icon": "☗"},
	"bunker": {"icon": "▣"},
	"cave": {"icon": "◖"},
	"solar": {"icon": "☀"},
	"escape": {"icon": "★"},
	"survivor_7": {"icon": "☾"},
}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	RenderingServer.global_shader_parameter_add("g_snow_line", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 235.0)
	RenderingServer.global_shader_parameter_add("g_wind", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.5)
	RenderingServer.global_shader_parameter_add("g_wet", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	RenderingServer.global_shader_parameter_add("g_snow_cover", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	RenderingServer.global_shader_parameter_add("g_player_pos", RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3.ZERO)
	RenderingServer.global_shader_parameter_add("g_sun_dir", RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3(0.3, 0.6, 0.2))
	RenderingServer.global_shader_parameter_add("g_sun_color", RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3(1.0, 0.9, 0.7))
	RenderingServer.global_shader_parameter_add("g_rays", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 1.0)
	load_settings()
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)

func time_scale_factor() -> float:
	return 24.0 * 60.0 / (DAY_MINUTES * 60.0)  # game-minutes per real second

func advance_time(delta: float) -> void:
	var hours := delta * time_scale_factor() / 60.0
	time_of_day += hours
	if time_of_day >= 24.0:
		time_of_day -= 24.0
		day += 1
		if day >= 8: unlock("survivor_7")

func is_night() -> bool:
	return time_of_day < 5.0 or time_of_day > 21.0

# ------------------------------------------------------------------ input
func _add_key(action: String, keys: Array, joy_buttons: Array = [], joy_axes: Array = []) -> void:
	if not InputMap.has_action(action): InputMap.add_action(action, 0.2)
	for k in keys:
		if k is int and k < 10:
			var mb := InputEventMouseButton.new(); mb.button_index = k
			InputMap.action_add_event(action, mb)
		else:
			var ev := InputEventKey.new(); ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	for b in joy_buttons:
		var jb := InputEventJoypadButton.new(); jb.button_index = b
		InputMap.action_add_event(action, jb)
	for a in joy_axes:
		var ja := InputEventJoypadMotion.new(); ja.axis = a[0]; ja.axis_value = a[1]
		InputMap.action_add_event(action, ja)

func _setup_input() -> void:
	_add_key("move_forward", [KEY_W, KEY_UP], [], [[JOY_AXIS_LEFT_Y, -1.0]])
	_add_key("move_back", [KEY_S, KEY_DOWN], [], [[JOY_AXIS_LEFT_Y, 1.0]])
	_add_key("move_left", [KEY_A, KEY_LEFT], [], [[JOY_AXIS_LEFT_X, -1.0]])
	_add_key("move_right", [KEY_D, KEY_RIGHT], [], [[JOY_AXIS_LEFT_X, 1.0]])
	_add_key("look_up", [], [], [[JOY_AXIS_RIGHT_Y, -1.0]])
	_add_key("look_down", [], [], [[JOY_AXIS_RIGHT_Y, 1.0]])
	_add_key("look_left", [], [], [[JOY_AXIS_RIGHT_X, -1.0]])
	_add_key("look_right", [], [], [[JOY_AXIS_RIGHT_X, 1.0]])
	_add_key("jump", [KEY_SPACE], [JOY_BUTTON_A])
	_add_key("sprint", [KEY_SHIFT], [JOY_BUTTON_LEFT_STICK])
	_add_key("crouch", [KEY_CTRL, KEY_C], [JOY_BUTTON_RIGHT_STICK])
	_add_key("interact", [KEY_E], [JOY_BUTTON_X])
	_add_key("attack", [MOUSE_BUTTON_LEFT], [], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]])
	_add_key("aim", [MOUSE_BUTTON_RIGHT], [], [[JOY_AXIS_TRIGGER_LEFT, 1.0]])
	_add_key("inventory", [KEY_TAB, KEY_I], [JOY_BUTTON_Y])
	_add_key("build_book", [KEY_B], [JOY_BUTTON_BACK])
	_add_key("pause", [KEY_ESCAPE, KEY_P], [JOY_BUTTON_START])
	_add_key("next_tool", [MOUSE_BUTTON_WHEEL_DOWN], [JOY_BUTTON_RIGHT_SHOULDER])
	_add_key("prev_tool", [MOUSE_BUTTON_WHEEL_UP], [JOY_BUTTON_LEFT_SHOULDER])
	_add_key("rotate_left", [KEY_Q], [JOY_BUTTON_DPAD_LEFT])
	_add_key("rotate_right", [KEY_R], [JOY_BUTTON_DPAD_RIGHT])
	_add_key("cancel", [KEY_X], [JOY_BUTTON_B])
	_add_key("eat", [KEY_F], [JOY_BUTTON_DPAD_UP])
	_add_key("map_toggle", [KEY_M], [JOY_BUTTON_DPAD_DOWN])
	_add_key("torch_toggle", [KEY_T], [])
	for i in 8:
		_add_key("slot_%d" % (i + 1), [KEY_1 + i])

# ------------------------------------------------------------------ notifications / achievements
func toast(text: String, kind: String = "info") -> void:
	emit_signal("notify", text, kind)

func unlock(id: String) -> void:
	if achievements_unlocked.has(id): return
	achievements_unlocked[id] = Time.get_unix_time_from_system()
	emit_signal("achievement", id)
	save_settings()

# ------------------------------------------------------------------ settings
func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("game", "language", L.lang)
	cf.set_value("game", "sensitivity", mouse_sensitivity)
	cf.set_value("game", "invert_y", invert_y)
	cf.set_value("game", "quality", quality)
	cf.set_value("game", "fov", fov)
	cf.set_value("game", "volume", master_volume)
	cf.set_value("game", "achievements", achievements_unlocked)
	cf.save(SETTINGS_PATH)

func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) != OK:
		var loc := OS.get_locale_language()
		L.lang = "de" if loc == "de" else "en"
		return
	L.lang = cf.get_value("game", "language", "de")
	mouse_sensitivity = cf.get_value("game", "sensitivity", 0.0022)
	invert_y = cf.get_value("game", "invert_y", false)
	quality = cf.get_value("game", "quality", 1)
	fov = cf.get_value("game", "fov", 75.0)
	master_volume = cf.get_value("game", "volume", 0.8)
	achievements_unlocked = cf.get_value("game", "achievements", {})
	AudioServer.set_bus_volume_db(0, linear_to_db(master_volume))

# ------------------------------------------------------------------ save game
func save_path(s: int) -> String:
	return "%s/slot_%d.json" % [SAVE_DIR, s]

func has_save(s: int) -> bool:
	return FileAccess.file_exists(save_path(s))

func save_info(s: int) -> Dictionary:
	if not has_save(s): return {}
	var f := FileAccess.open(save_path(s), FileAccess.READ)
	var data = JSON.parse_string(f.get_as_text())
	if data is Dictionary: return data.get("meta", {})
	return {}

## everything needed to save the game or to send the world to a joining player
func snapshot(where: String) -> Dictionary:
	return {
		"version": 1,
		"meta": {"day": day, "time": time_of_day, "where": where, "saved": Time.get_datetime_string_from_system(false, true), "ended": flags.get("ended", false)},
		"seed": world_seed,
		"code": bunker_code,
		"day": day, "time": time_of_day,
		"flags": flags,
		"player": player.serialize(),
		"world": world.serialize(),
		"guests": Net.guests,
	}

func save_game(where: String) -> bool:
	if world == null or player == null: return false
	if Net.is_client():
		# guests are saved by the host together with the world
		Net.send_guest_save()
		toast(L.t("mp_saved_host"), "save")
		return true
	var data := snapshot(where)
	var f := FileAccess.open(save_path(slot), FileAccess.WRITE)
	if f == null: return false
	f.store_string(JSON.stringify(data))
	f.close()
	toast(L.t("game_saved"), "save")
	return true

func load_data(s: int) -> Dictionary:
	if not has_save(s): return {}
	var f := FileAccess.open(save_path(s), FileAccess.READ)
	var data = JSON.parse_string(f.get_as_text())
	if data is Dictionary: return data
	return {}

func delete_save(s: int) -> void:
	if has_save(s): DirAccess.remove_absolute(save_path(s))

func apply_quality() -> void:
	var vp := get_viewport()
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		# MSAA would hide the depth texture used by water reflections; use FXAA instead
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		vp.scaling_3d_scale = 0.8 if quality == 0 else 1.0
		RenderingServer.directional_shadow_atlas_set_size(2048 if quality == 0 else 4096, true)
		return
	match quality:
		0:
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.scaling_3d_scale = 0.75
			RenderingServer.directional_shadow_atlas_set_size(2048, true)
		1:
			vp.msaa_3d = Viewport.MSAA_2X
			vp.scaling_3d_scale = 1.0
			RenderingServer.directional_shadow_atlas_set_size(4096, true)
		2:
			vp.msaa_3d = Viewport.MSAA_4X
			vp.scaling_3d_scale = 1.0
			RenderingServer.directional_shadow_atlas_set_size(4096, true)
