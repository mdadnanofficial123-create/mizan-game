extends SceneTree
## Loads every script, so that mistakes in those used only at run time are found at once.

func _initialize() -> void:
	await process_frame
	var bad := 0
	var todo := ["res://scripts", "res://autoload", "res://tests"]
	while todo.size() > 0:
		var d: String = todo.pop_back()
		for sub: String in DirAccess.get_directories_at(d):
			todo.append(d + "/" + sub)
		for f: String in DirAccess.get_files_at(d):
			if f.ends_with(".gd"):
				var s: GDScript = load(d + "/" + f)
				if s == null or not s.can_instantiate():
					bad += 1
					print("CANNOT LOAD ", d, "/", f)
	print("CHECK %d scripts cannot be loaded" % bad)
	quit(1 if bad else 0)
