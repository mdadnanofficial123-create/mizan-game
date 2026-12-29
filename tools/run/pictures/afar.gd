extends SceneTree
## People far away: a street by the eyes of the player, and drawn near by a long lens, picture after picture; then the moment when one comes closer and a real person takes over.
## OUT=<picture.png>   FOV=12  EVERY=0.4  AT=0,-60  TO=0,60  WALK=0 (metres a second the eye goes along)
func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState"); gs.save_path = "user://afar.json"; gs.new_life({"gender": "boy"}); gs.start_exploring("man")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(5.0).timeout
	var g := current_scene; g.city.director.gap = 1e9; g.hud.visible = false
	root.get_node("PrayerClock").hour = 10.0
	var env := func(k: String, other: String) -> String: return OS.get_environment(k) if OS.has_environment(k) else other
	var a: PackedStringArray = env.call("AT", "5,-70").split(",")
	var b: PackedStringArray = env.call("TO", "3,60").split(",")
	var at := Vector3(float(a[0]), 0.1, float(a[1])); var to := Vector3(float(b[0]), 1.0, float(b[1]))
	g.player.global_position = at
	var cam := Camera3D.new(); g.add_child(cam); cam.fov = float(env.call("FOV", "12")); cam.far = 2000
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	await create_timer(3.0).timeout
	var out := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
	var way := (to - at).normalized() * float(env.call("WALK", "0"))
	for k in 6:
		cam.global_position = g.player.global_position + Vector3(0, 1.8, 0); cam.look_at(to); cam.current = true
		if k == 0:
			var seen := 0
			for f: Dictionary in g.crowd.afar.folk:
				if f["on"] and not cam.is_position_behind(g.crowd.afar.place(f)) and cam.is_position_in_frustum(g.crowd.afar.place(f) + Vector3(0, 1, 0)): seen += 1
			print("SAY out ", g.crowd.afar.folk.filter(func(f: Dictionary) -> bool: return f["on"]).size(), " in the picture ", seen)
		await process_frame; await process_frame
		var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(960, 540, Image.INTERPOLATE_LANCZOS)
		out.blit_rect(im.get_region(Rect2i(160, 0, 640, 540)), Rect2i(0, 0, 640, 540), Vector2i(k % 3 * 640, k / 3 * 540))
		var t := 0.0
		while t < float(env.call("EVERY", "0.4")):
			await physics_frame
			t += 1.0 / 60.0
			g.player.global_position += way / 60.0
			cam.global_position = g.player.global_position + Vector3(0, 1.8, 0)
	out.save_png(OS.get_environment("OUT")); print("SAY done"); quit()
