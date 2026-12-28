extends SceneTree
## A prebuilt scene as a film strip, seen through its own camera.   SCENE=pray (at home), pray_masjid, wudu, wudu_home, quran, library, sink, basin, fountain, pool   GENDER=girl  EVERY=1.2  COLS=8  AFTER=8 (seconds before the first picture)  MANY=12
var WIDE := int(OS.get_environment("WIDE")) if OS.has_environment("WIDE") else 240
var strip: Array[Image] = []

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	var clock := root.get_node("PrayerClock")
	gs.save_path = "user://pic_scenes.json"
	gs.start_exploring(OS.get_environment("GENDER") if OS.has_environment("GENDER") else "boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await process_frame
	await process_frame
	var g := current_scene
	while not g.ready_to_play if "ready_to_play" in g else false:
		await process_frame
	await create_timer(3.0).timeout
	var what := OS.get_environment("SCENE")
	clock.hour = 12.6
	clock.running = false
	for k: String in ["wudu_seen", "salah_seen_x", "quran_seen"]:
		gs.steps[k] = not OS.has_environment("FIRST")
	gs.steps["short_salah"] = true
	gs.wudu = true
	gs.wudu_learned = true
	match what:
		"pray", "pray_masjid":
			g._guard(g._pray.bind("home_mat" if what == "pray" else "carpet", clock.due()))
		"wudu", "wudu_home":
			gs.wudu = false
			g.player.global_position = Vector3(-8.9, 0.1, -18.2) if what == "wudu_home" else g.world.places["wudu_area"]["pos"]
			await create_timer(1.0).timeout
			g._guard(g._wudu)
		"sink", "basin", "fountain", "pool":  # No scene: seen from beside the player.
			var spots := {"sink": Vector3(-15.8, 0.1, -18.3), "basin": Vector3(-8.9, 0.1, -18.4), "fountain": Vector3(22.0, 0.1, 8.0)}
			if what == "pool":
				var q: Array = g.world.pools[0]
				g.player.global_position = q[0] + Vector3(q[1] + 0.6, 0.1, 0)
			else:
				g.player.global_position = spots[what]
			await create_timer(1.5).timeout
			g._guard(g.city.taps.use.bind(what))
			await create_timer(0.6).timeout
			g.scene.begin(g.player.model)
			g.scene.shot(g.scene.both([Vector3(1.25, 1.35, 0.75), Vector3(1.15, 1.30, 0.8), Vector3(0, 0.95, 0.30), 50.0] if what in ["sink", "pool"] else [Vector3(0.62, 1.95, -0.35), Vector3(0.60, 1.90, -0.30), Vector3(0, 1.0, 0.45), 58.0]), 20.0)
			create_timer(9.0).timeout.connect(g.scene.end)
		_:
			g.city.quran.test(what)
	while not g.scene.on and not OS.has_environment("FIRST"):
		await process_frame
	if OS.has_environment("PRESS"):  # Presses E every so many seconds: through a lesson, or to skip a scene halfway.
		var press := Timer.new()
		press.wait_time = float(OS.get_environment("PRESS"))
		press.timeout.connect(func() -> void:
			for down: bool in [true, false]:
				var e := InputEventKey.new()
				e.physical_keycode = KEY_E
				e.keycode = KEY_E
				e.pressed = down
				Input.parse_input_event(e)
				await create_timer(0.1).timeout)
		root.add_child(press)
		press.start()
	var every := float(OS.get_environment("EVERY")) if OS.has_environment("EVERY") else 1.2
	var cols := int(OS.get_environment("COLS")) if OS.has_environment("COLS") else 8
	if OS.has_environment("AFTER"):
		await create_timer(float(OS.get_environment("AFTER"))).timeout
	var many := int(OS.get_environment("MANY")) if OS.has_environment("MANY") else cols * 8
	while (g.scene.on or OS.has_environment("FIRST")) and strip.size() < many:
		await create_timer(every).timeout
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.resize(WIDE, WIDE * im.get_height() / im.get_width(), Image.INTERPOLATE_LANCZOS)
		strip.append(im)
	var h := strip[0].get_height()
	var out := Image.create(WIDE * cols, h * ceili(strip.size() / float(cols)), false, Image.FORMAT_RGB8)
	for i in strip.size():
		out.blit_rect(strip[i], Rect2i(0, 0, WIDE, h), Vector2i(i % cols * WIDE, i / cols * h))
	out.save_png(OS.get_environment("OUT"))
	print("PIC %s %d pictures" % [what, strip.size()])
	quit()
