extends SceneTree
func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState"); gs.save_path = "user://drop.json"; gs.new_life({"gender": "boy"}); gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	var g := current_scene; g.city.director.gap = 1e9; g.hud.visible = false
	root.get_node("PrayerClock").hour = 10.0
	var two := []
	for n: Node3D in g.crowd.strangers:
		if not g.actions.is_child(n) and not n.has_meta("post") and two.size() < 2 and ((n.model.get_meta("kind") == "elder" and g.actions.Look.skeleton_of(n.model).has_node("Stick")) if two.is_empty() else n.model.get_meta("kind") != "elder" and n.get_index() % 5 in [2, 3]): two.append(n)
	var L := Vector3(-60, 0.02, 57)
	g.player.global_position = L + Vector3(6, 0.1, 6)
	for i in 2:
		var n: Node3D = two[i]; n.visible = true; n.set_meta("scene", true); n.route = []; n.global_position = L + Vector3(-0.8 + 1.6 * i, 0, 0); n.rotation.y = 0.4; n.settle_down("")
	await create_timer(0.5).timeout
	g.weather.set_to("rain", true)
	var cam := Camera3D.new(); g.add_child(cam); cam.fov = 50; cam.physics_interpolation_mode = 2
	var out := Image.create(1920, 720, false, Image.FORMAT_RGB8)
	for k in 6:
		if k == 2:
			g.actions.knock_down(two[1], 60.0, Vector3(0.6, 1.0, -3.0), "chest", Vector3(0, 0, -2.0)); g.city.impact.struck(two[0], Vector3(0, 0, -1), 5.0, 1.0, null)
		for i in ([60, 4, 14, 16, 40, 110][k]): await physics_frame
		cam.current = true; cam.global_position = L + (Vector3(1.0, 1.9, 4.2) if k != 1 else Vector3(0.9, 1.6, 1.9)); cam.look_at(L + Vector3(0.1 if k != 1 else 0.8, 1.0 if k < 2 else 0.5, 0.0 if k < 2 else -0.8))
		await process_frame; await process_frame
		var im := root.get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(640, 360)
		out.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i(k % 3 * 640, k / 3 * 360))
	out.save_png("C:/Users/minis/AppData/Local/Temp/claude/s/037170259108/scratchpad/drop.png"); print("DONE"); quit()
