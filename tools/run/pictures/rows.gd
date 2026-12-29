extends SceneTree
## The congregation by itself: from in front and from the side, at some postures.
func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_rows_%d.json" % OS.get_process_id()
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	var g := current_scene
	var clock := root.get_node("PrayerClock")
	clock.running = false
	clock.hour = 12.4
	g.get_node("UI").visible = false
	var c: Node3D = g.crowd
	g.player.global_position = Vector3(3, 0.1, 5)
	await create_timer(1.0).timeout
	c.call_to_prayer()
	Engine.time_scale = 4.0
	var t := 0.0
	while c.prayer_step < 0 and t < 90.0:
		await create_timer(0.5).timeout
		t += 0.5
	Engine.time_scale = 1.0
	print("SAY ", c.jamaah.size(), " in the masjid, begins after ", t)
	var cam := Camera3D.new()
	cam.fov = 60
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	root.add_child(cam)
	cam.make_current()
	var all := Image.create(4 * 460, 2 * 300, false, Image.FORMAT_RGB8)
	for i in 4:
		await create_timer(2.6).timeout
		for v in 2:
			cam.global_position = c.carpet() + [Vector3(-2.6, 1.9, -4.0), Vector3(3.4, 2.3, 0.6)][v]
			cam.look_at(c.carpet() + Vector3(0, 0.6, -0.9))
			cam.make_current()
			await process_frame
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im = im.get_region(Rect2i(0, 0, mini(im.get_width(), im.get_height() * 460 / 300), im.get_height()))
			im.resize(460, 300, Image.INTERPOLATE_LANCZOS)
			all.blit_rect(im, Rect2i(0, 0, 460, 300), Vector2i(i * 460, v * 300))
	for n: Node3D in c.jamaah:
		print("SAY ", (n.global_position - c.carpet()).snappedf(0.01), " ", n.route.size(), " ", n.get_meta("female"))
	all.save_jpg(OS.get_environment("OUT"), 0.86)
	quit()
