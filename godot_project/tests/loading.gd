extends SceneTree
## Starts the open city from the menu and watches the loading screen: how long each part takes and what is shown.
## godot --path godot_project --resolution 1280x720 -s tests/loading.gd   (SHOT_DIR for pictures)

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_loading.json"
	change_scene_to_file("res://scenes/main_menu.tscn")
	for i in 30:
		await process_frame
	var L: GDScript = load("res://scripts/ui/loading.gd")
	var t0 := Time.get_ticks_msec()
	L.trace = []
	L.keep = OS.get_environment("SHOT_DIR")
	current_scene.explore("boy")
	while L.now != null and is_instance_valid(L.now):
		await process_frame
	var longest := 0
	var was := t0
	for m: Array in L.trace:
		longest = maxi(longest, m[0] - was)
		print("%5d ms  +%4d  %3d%%  %s" % [m[0] - t0, m[0] - was, roundi(m[1] * 100), m[2]])
		was = m[0]
	print("total %d ms, longest wait without a change %d ms" % [Time.get_ticks_msec() - t0, longest])
	print("PASS" if current_scene.name == "Courtyard" and longest < 2500 and L.trace.size() > 12 else "FAIL", "  the bar moves all the way to the city")
	for i in 30:
		await process_frame
	if L.keep != "":
		root.get_texture().get_image().save_png(L.keep + "/loading_after.png")
	gs.clear_city()
	quit()
