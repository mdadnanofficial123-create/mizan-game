extends SceneTree
## A stall is broken: film strip of its cloth, and how it moves in numbers.   OUT=<picture.png> SPEED=14
func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState"); gs.save_path = "user://cloth.json"; gs.new_life({"gender": "boy"}); gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	var g := current_scene; g.city.director.gap = 1e9; g.hud.visible = false
	root.get_node("PrayerClock").hour = 10.0
	var b: Node = g.city.breakage
	var i := -1
	for k in g.world.frails.size():
		if g.world.frails[k].get("kind", "") == "stall" and i < 0: i = k
	var f: Dictionary = g.world.frails[i]
	var at: Vector3 = f["node"].global_position
	g.player.global_position = at + Vector3(-1.0, 0.1, 6.5)
	var cam := Camera3D.new(); g.add_child(cam); cam.fov = 55; cam.physics_interpolation_mode = 2
	var out := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
	b._break(i, f, b.hurt.get_or_add(i, {"broken": false, "taken": 0.0, "at": b.time, "pieces": [], "stand": null}), Vector3(1, 0, 0), float(OS.get_environment("SPEED")) if OS.has_environment("SPEED") else 14.0, at + Vector3(-1.6, 0.6, 0))
	var frame := 0
	var shots := [2, 10, 20, 35, 60, 120, 300, 420, 540]
	var was := {}
	for k in shots.size():
		while frame < shots[k]:
			await physics_frame
			frame += 1
			if frame % 60 == 0:
				var say := ""
				for c: Variant in b.cloths:
					if not is_instance_valid(c): continue
					var low := 1e9; var most := 0.0; var now: PackedVector3Array = c.points()
					for p in now.size():
						low = minf(low, now[p].y)
						if was.has(c): most = maxf(most, now[p].distance_to(was[c][p]))
					was[c] = now
					say += (" LIES" if c.lies() else " soft") + " [low %.3f moved %.3f]" % [low, most]
				print(frame, say, " cloths ", b.cloths.size())
		cam.current = true; cam.global_position = at + Vector3(-2.2, 2.6, 5.2); cam.look_at(at + Vector3(1.0, 0.4, 0))
		await process_frame; await process_frame
		var im := root.get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(640, 360)
		out.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i(k % 3 * 640, k / 3 * 360))
	out.save_png(OS.get_environment("OUT")); print("DONE"); quit()
