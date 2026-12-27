extends SceneTree
## Measures flicker: the city stands still while the camera glides, or only the sun moves. A smooth picture changes evenly from one
## frame to the next; what jumps back and forth is flicker. Writes raw frames, tests/flicker.py works out the numbers and a picture.
## godot --path godot_project --resolution 1280x720 --fixed-fps 60 --disable-vsync -s tests/flicker.gd    Env: SHOT_DIR, TAG, VIEWS (0,1,..), HOUR, WALK=1 (sudden jumps on the way),
## SETS (names from _change, instead of the three usual rounds)

const VIEWS := [[Vector3(-42, 1.7, 30), Vector3(-42, 3, -60)], [Vector3(42, 1.7, 0), Vector3(66, 9, 24)], [Vector3(0, 32, 40), Vector3(60, 4, 90)], [Vector3(84, 1.7, 160), Vector3(60, 14, -60)], [Vector3(-84, 1.7, -78), Vector3(-104, 4, -100)]]

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_flicker.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(3.0).timeout
	var g := current_scene
	g.hud.visible = false
	g.player.model.visible = false
	var clock := root.get_node("PrayerClock")
	clock.hour = float(OS.get_environment("HOUR")) if OS.has_environment("HOUR") else 9.5
	var cam := Camera3D.new()
	g.add_child(cam)
	cam.far = 1500
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var dir := OS.get_environment("SHOT_DIR")
	for text: String in (OS.get_environment("VIEWS") if OS.has_environment("VIEWS") else "0,1,2,3,4").split(","):
		var view: Array = VIEWS[int(text)]
		paused = false
		g.player.global_position = Vector3(view[0].x, 0.1, view[0].z)
		cam.global_position = view[0]
		cam.look_at(view[1])
		cam.make_current()
		await create_timer(1.0).timeout
		cam.make_current()
		paused = true
		var day: Node = g.get_node("DirectionalLight3D").get_meta("day")
		for part: String in ["still", "sun", "glide"] if not OS.has_environment("SETS") else Array(OS.get_environment("SETS").split(",")):
			var what := part
			if OS.has_environment("SETS"):  # The glide again and again, each time with one thing changed.
				what = "glide"
				cam.global_position = view[0]
				_change(part, day)
				for i in 6:
					await process_frame
			var out := FileAccess.open("%s/fl_%s_%s_%s.raw" % [dir, OS.get_environment("TAG"), text, part.replace("=", "")], FileAccess.WRITE)
			var way := -cam.global_basis.z * 0.007 + cam.global_basis.x * 0.005
			for i in 24 if what != "still" else 8:
				if what == "sun":
					clock.hour += 1.0 / 60.0 / clock.seconds_per_hour * 3.0  # Three times as fast, to see enough of it.
					day._process(1.0 / 60.0)
				elif what == "glide":
					cam.global_position += way
				await process_frame
				await RenderingServer.frame_post_draw
				var im := root.get_texture().get_image()
				im.convert(Image.FORMAT_L8)
				out.store_buffer(im.get_data())
				if i == 5 and what == "glide":
					root.get_texture().get_image().save_png("%s/fl_%s_%s.png" % [dir, OS.get_environment("TAG"), text])
			out.close()
	paused = false
	if OS.has_environment("WALK"):
		paused = true
		await _walk(g, cam, dir)
		paused = false
	quit()

## Walks or drives down a street and looks round. Keeps small grey pictures, so that sudden jumps can be found.
func _walk(g: Node, cam: Camera3D, dir: String) -> void:
	var out := FileAccess.open("%s/fl_%s_walk.raw" % [dir, OS.get_environment("TAG")], FileAccess.WRITE)
	var path := [Vector3(-42, 1.8, 60), Vector3(-42, 1.8, -60), Vector3(40, 1.8, -42)]
	var n := 0
	var sun: DirectionalLight3D = g.get_node("DirectionalLight3D")
	if OS.has_environment("OLD"):
		sun.light_angular_distance = 0.6
		sun.directional_shadow_max_distance = 60.0
	# Whoever drives or walks past would count as a jump.
	for k: Node in g.world.traffic.get_children() + g.crowd.get_children():
		if k is Node3D:
			k.visible = false
	for leg in 2:
		var a: Vector3 = path[leg] if leg == 0 else Vector3(-60, 1.8, -42)
		var b: Vector3 = path[leg + 1]
		for i in 300:
			cam.global_position = a.lerp(b, i / 300.0)
			cam.look_at(cam.global_position + (b - a).normalized() * 10.0 + Vector3(sin(i * 0.01) * 4.0, 1.2, cos(i * 0.01) * 2.0))
			g.player.global_position = Vector3(cam.global_position.x, 0.1, cam.global_position.z)
			await process_frame
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_L8)
			im.resize(640, 360, Image.INTERPOLATE_BILINEAR)
			out.store_buffer(im.get_data())
			n += 1
	out.close()

func _change(what: String, day: Node) -> void:
	var sun: DirectionalLight3D = day.sun
	var env: Environment = day.env
	match what:
		"plain": day.lens(false, false, false, false)
		"haze": day.lens(true, false, false, false)
		"blur": day.lens(false, true, false, false)
		"bloom": day.lens(false, false, false, true)
		"allbutgrain": day.lens(true, true, false, true)
		"noshadow": sun.shadow_enabled = false
		"shadow": sun.shadow_enabled = true
		"nopcss": sun.light_angular_distance = 0.0
		"soft": RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_ULTRA)
		"big": RenderingServer.directional_shadow_atlas_set_size(8192, false)
		"far": sun.directional_shadow_max_distance = 200.0
		"nossil": env.ssil_enabled = false
		"nossao": env.ssao_enabled = false
		"nossr": env.ssr_enabled = false
		"taa": root.use_taa = true
		"msaa8": root.msaa_3d = Viewport.MSAA_8X
		"fxaa": root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
