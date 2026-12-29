extends SceneTree
## Hands at doors: wardrobe, fridge and a knock at a home, eight pictures a row. OUT=<file.jpg>, WHO man/woman/boy.
func _initialize() -> void:
	await process_frame
	var who := OS.get_environment("WHO") if OS.has_environment("WHO") else "man"
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_hands_%d.json" % OS.get_process_id()
	gs.new_life({"gender": who})
	gs.start_exploring(who)
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	g.get_node("UI").visible = false
	root.get_node("PrayerClock").running = false
	root.get_node("PrayerClock").hour = 10.0
	var cam := Camera3D.new()
	g.add_child(cam)
	cam.fov = 58
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var out := Image.create(8 * 300, 5 * 360, false, Image.FORMAT_RGB8)
	var p: Node3D = g.player
	var homes: Array = g.world.homes.keys()
	for row in 5:
		var at: Vector3
		var eye: Vector3
		if row < 4:
			var prop: Node3D = g.world.props["wardrobe" if row < 2 else "fridge"]
			at = Vector3(-18.5, 0.02, -19.52) if row < 2 else Vector3(-11.72, 0.02, -19.42)
			eye = at + Vector3(-1.1 if row < 2 else -1.5, 1.75, 2.2 if row < 2 else 1.9)
			if row % 2 == 0:
				p.global_position = at + Vector3(0.1, 0.05, 1.3)
				p.face(at)
				await create_timer(0.6).timeout
			g.props._swing(prop, row % 2 == 0)
		else:
			var door: Node3D = g.world.doors[homes[0]]
			var z: Vector3 = door.global_basis.z
			at = door.global_position
			p.global_position = at + z * 1.4 + Vector3(0, 0.1, 0)
			await create_timer(0.6).timeout
			eye = at + z * 1.2 + door.global_basis.x * 2.0 + Vector3(0, 1.7, 0)
			p.knock(at, z, func() -> void: print("knock"))
		cam.global_position = eye
		cam.look_at(at + Vector3(0, 1.0, 0.35 if row < 4 else 0.0))
		cam.make_current()
		for k in 8:
			await create_timer(0.2 if row < 4 else 0.14).timeout
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			var h := im.get_height()
			im = im.get_region(Rect2i(im.get_width() / 2 - h * 5 / 12, 0, h * 5 / 6, h))
			im.resize(300, 360, Image.INTERPOLATE_LANCZOS)
			out.blit_rect(im, Rect2i(0, 0, 300, 360), Vector2i(k * 300, row * 360))
		await create_timer(1.6).timeout
	out.save_jpg(OS.get_environment("OUT"), 0.9)
	print("DONE")
	quit()
