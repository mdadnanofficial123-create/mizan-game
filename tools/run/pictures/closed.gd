extends SceneTree
## Shops by day and after closing, looked into through the door, and their lamps. OUT=<picture>, SHOPS=phones,gym,...
func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://pic_closed_%d.json" % OS.get_process_id()
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	g.get_node("UI").visible = false
	var clock := root.get_node("PrayerClock")
	clock.running = false
	var cam := Camera3D.new()
	cam.fov = 62
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	root.add_child(cam)
	cam.current = true
	print("SAY ", g.world.shop_doors.keys())
	var all: Array = Array(OS.get_environment("SHOPS").split(",")).filter(func(k: String) -> bool: return g.world.shop_doors.has(k))
	var out := Image.create(4 * 400, all.size() * 300, false, Image.FORMAT_RGB8)
	for r in all.size():
		var d: Node3D = g.world.shop_doors[all[r]]
		for c in 4:
			clock.hour = 11.0 if c < 2 else 23.5
			g.player.global_position = d.to_global(Vector3(3.0, 0.1, 9.0))
			cam.global_position = d.to_global(Vector3(0.3, 1.7, -0.9) if c % 2 else Vector3(1.2, 1.7, 5.5))
			cam.look_at(d.to_global(Vector3(-0.3, 2.3, -4.5) if c % 2 else Vector3(0, 1.6, 0)))
			await create_timer(2.5).timeout
			print("SAY %s hour %.1f state %d lit %s" % [all[r], clock.hour, d.state, d.lit])
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im.resize(400, 300, Image.INTERPOLATE_LANCZOS)
			out.blit_rect(im, Rect2i(0, 0, 400, 300), Vector2i(c * 400, r * 300))
	out.save_png(OS.get_environment("OUT"))
	quit()
