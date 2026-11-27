extends SceneTree
## godot --headless -s res://tools/check_scripts.gd : compiles every script and reports errors
func _init():
	var bad := 0
	for p in _scan("res://scripts"):
		var s = load(p)
		if s == null or not s.can_instantiate():
			print("BROKEN ", p); bad += 1
	print("CHECKED, broken=", bad)
	quit()

func _scan(dir: String) -> Array:
	var out := []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"): out.append(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_scan(dir + "/" + d))
	return out
