extends SceneTree
## A clip and the way it runs into standing, as a strip: each row one clip, ten pictures, the last three in the second after it.   CLIPS="get_up get_up_front"  TURN=0.6
func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_rise_%d.json" % OS.get_process_id()
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	g.hud.visible = false
	root.get_node("PrayerClock").running = false
	root.get_node("PrayerClock").hour = 10.5
	var clips := (OS.get_environment("CLIPS") if OS.has_environment("CLIPS") else "get_up get_up_front").split(" ")
	var turn := float(OS.get_environment("TURN")) if OS.has_environment("TURN") else 0.6
	var cam := Camera3D.new()
	g.add_child(cam)
	cam.fov = 40
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var out := Image.create(10 * 190, clips.size() * 330, false, Image.FORMAT_RGB8)
	var p: Node3D = g.player
	p.global_position = Vector3(58, 0.1, 22)
	await create_timer(1.0).timeout
	cam.current = true
	var at := p.global_position + Vector3(0, 0.85, 0)
	cam.global_position = at + p.model.global_basis.orthonormalized() * Vector3(sin(turn), 0.12, cos(turn)) * 3.3
	cam.look_at(at)
	p.set_physics_process(false)
	for r in clips.size():
		var long: float = p.anim.get_animation(clips[r]).length
		print("PIC %s %.2f s" % [clips[r], long])
		p.anim.speed_scale = 1.0
		p.anim.play(clips[r], 0.0)
		var was := 0.0
		for k in 10:
			var when: float = long * (0.10 + 0.88 * k / 6.0) if k < 7 else long + [0.12, 0.35, 0.9][k - 7]
			if k == 7:
				p.anim.play("idle", 0.25)
			await create_timer(maxf(when - was, 0.01)).timeout
			was = when
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			var w := im.get_height() * 190 / 330
			im = im.get_region(Rect2i((im.get_width() - w) / 2, 0, w, im.get_height()))
			im.resize(190, 330, Image.INTERPOLATE_BILINEAR)
			out.blit_rect(im, Rect2i(0, 0, 190, 330), Vector2i(k * 190, r * 330))
	out.save_png(OS.get_environment("OUT"))
	quit()
