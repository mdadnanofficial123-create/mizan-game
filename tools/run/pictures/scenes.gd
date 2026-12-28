extends SceneTree
## A prebuilt scene as a film strip, seen through its own camera.   SCENE=pray (at home), pray_masjid, wudu, wudu_home, quran, library   GENDER=girl  EVERY=1.2  COLS=8  AFTER=8 (seconds before the first picture)  MANY=12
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
		gs.steps[k] = true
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
		_:
			g.city.quran.test(what)
	while not g.scene.on:
		await process_frame
	var every := float(OS.get_environment("EVERY")) if OS.has_environment("EVERY") else 1.2
	var cols := int(OS.get_environment("COLS")) if OS.has_environment("COLS") else 8
	if OS.has_environment("AFTER"):
		await create_timer(float(OS.get_environment("AFTER"))).timeout
	var many := int(OS.get_environment("MANY")) if OS.has_environment("MANY") else cols * 8
	while g.scene.on and strip.size() < many:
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
