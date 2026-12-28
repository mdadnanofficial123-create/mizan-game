extends SceneTree
## Somebody who comes into sight: six steps from nearly nothing to all there, near and at 20 m. Then the paint of a crossing in two pictures 2 cm apart.
func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_fading_%d.json" % OS.get_process_id()
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.5).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	g.hud.visible = false
	g.player.visible = false
	root.get_node("PrayerClock").running = false
	root.get_node("PrayerClock").hour = 10.0
	var crowd: Node = g.get_node("Crowd") if g.has_node("Crowd") else g.crowd
	var cam := Camera3D.new()
	g.add_child(cam)
	cam.fov = 50
	cam.current = true
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var who: Array = crowd.strangers.filter(func(n: Node3D) -> bool: return n.visible and n.is_inside_tree())
	var out := Image.create(6 * 320, 2 * 480, false, Image.FORMAT_RGB8)
	for far: int in 2:
		var n: Node3D = who[far * 3]
		n.process_mode = Node.PROCESS_MODE_DISABLED
		g.player.global_position = n.global_position + Vector3(0, 0.1, 9)
		for k in 6:
			crowd._clear(n, [0.9, 0.7, 0.5, 0.3, 0.1, 0.0][k])
			cam.global_position = n.global_position + n.global_basis.z * (2.2 if far == 0 else 7.0) + Vector3(0, 1.5, 0)
			cam.look_at(n.global_position + Vector3(0, 1.2 if far == 0 else 0.9, 0))
			for i in 12:
				await process_frame
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			var w := im.get_height() * 320 / 480
			im = im.get_region(Rect2i((im.get_width() - w) / 2, 0, w, im.get_height()))
			im.resize(320, 480, Image.INTERPOLATE_LANCZOS)
			out.blit_rect(im, Rect2i(0, 0, 320, 480), Vector2i(k * 320, far * 480))
	out.save_png(OS.get_environment("OUT"))
	print("PIC done")
	quit()
