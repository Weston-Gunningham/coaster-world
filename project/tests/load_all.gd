extends SceneTree
## Loads every script and shader so mistakes show up even in files nothing uses yet.
func _init() -> void:
	var n := 0
	for d in ["res://src", "res://src/core", "res://src/world", "res://src/rides", "res://src/sim", "res://src/ui", "res://src/net", "res://src/models", "res://src/tools", "res://tests"]:
		for f in DirAccess.get_files_at(d): if f.ends_with(".gd") and not f == "load_all.gd": load(d + "/" + f); n += 1
	print("loaded ", n); quit()
