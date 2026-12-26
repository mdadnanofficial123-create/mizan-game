extends SceneTree
## The city is built again after the main menu, from pieces kept since the first time. Both must be the same.
## Runs headless, and never with LEAN_MESHES.

func city() -> Dictionary:
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(1.5).timeout
	var out := {"points": 0, "painted": 0, "empty": 0}
	for m: MeshInstance3D in current_scene.world.find_children("*", "MeshInstance3D", true, false):
		if m.mesh is ArrayMesh:
			var mesh: ArrayMesh = m.mesh
			if mesh.get_surface_count() == 0:
				out["empty"] += 1
			for s in mesh.get_surface_count():
				out["points"] += mesh.surface_get_array_len(s)
				if mesh.surface_get_format(s) & Mesh.ARRAY_FORMAT_COLOR:
					out["painted"] += mesh.surface_get_array_len(s)
	return out

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_twice.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	var first: Dictionary = await city()
	change_scene_to_file("res://scenes/main_menu.tscn")
	await create_timer(1.0).timeout
	var second: Dictionary = await city()
	print("TWICE first ", first, "  second ", second)
	var same: bool = first["empty"] == 0 and second["empty"] == 0 and absf(1.0 - float(second["points"]) / float(first["points"])) < 0.01 and absf(1.0 - float(second["painted"]) / float(first["painted"])) < 0.01
	print("PASS  the second city is like the first" if same else "FAIL  the second city differs from the first")
	print("MEMORY ", OS.get_static_memory_usage() / 1048576, " MB")
	quit(0 if same else 1)
