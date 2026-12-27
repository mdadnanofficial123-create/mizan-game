extends SceneTree
func _initialize() -> void:
	await process_frame
	var Car: GDScript = load("res://scripts/world/car.gd")
	var w := Node3D.new(); root.add_child(w)
	var sun := DirectionalLight3D.new(); w.add_child(sun); sun.rotation = Vector3(-0.8, 0.6, 0)
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color("9db4c4"); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color.WHITE; e.environment.ambient_light_energy = 0.5; w.add_child(e)
	var c: Node3D = Car.build("tuktuk", Color("c98a2e"), true); w.add_child(c)
	for id: String in Car.parts("tuktuk"): print("PART ", id, " ", Car.parts("tuktuk")[id][1].origin, " ", Car.parts("tuktuk")[id][0].get_aabb())
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 40; cam.current = true
	var wreck: Node = load("res://scripts/systems/wreck.gd").new()
	var out := Image.create(1920, 1080, false, Image.FORMAT_RGB8); var n := 0
	for crash in 2:
		if crash == 1:
			for at: Vector3 in [Vector3(0.2, 0.7, 1.3), Vector3(0.65, 0.9, 0.1), Vector3(0, 0.6, 1.3)]: wreck._press(c, c, at, 0.3)
		for at: Vector3 in [Vector3(4.6, 1.5, 0.2), Vector3(3.2, 1.7, 3.6), Vector3(-3.4, 2.0, -3.0)]:
			cam.position = at; cam.look_at(Vector3(0, 0.95, 0))
			for i in 4: await process_frame
			var im := root.get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(640, 540); out.blit_rect(im, Rect2i(0, 0, 640, 540), Vector2i(n % 3 * 640, n / 3 * 540)); n += 1
	out.save_png("C:/Users/minis/AppData/Local/Temp/claude/s/037170259108/scratchpad/tuk.png"); quit()
