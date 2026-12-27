extends SceneTree
## Haze, motion blur, grain and bloom, each off and on, at the hours where they show: one sheet, off on the left, on on the right.
## Then the cost of each: many short stretches in turn, so that the noise of the computer falls on all alike.
## <godot> --path godot_project --resolution 1920x1080 -s <this file>     Env: OUT (png)
const VIEWS := [  # name, hour, weather, eye, target, which one is switched, turning
	["haze at sunrise", 6.6, "clear", Vector3(58, 2.2, 22), Vector3(70, 2.0, 2), 0, false],
	["haze in fog", 9.0, "fog", Vector3(58, 2.2, 22), Vector3(70, 2.0, 2), 0, false],
	["bloom at night", 20.5, "clear", Vector3.ZERO, Vector3.ZERO, 3, false],  # At a street lamp.
	["bloom at noon", 12.5, "clear", Vector3(58, 2.2, 22), Vector3(70, 2.0, 2), 3, false],
	["blur, turning", 10.0, "clear", Vector3(58, 2.2, 22), Vector3(70, 2.0, 2), 1, true],
	["grain at night", 20.5, "clear", Vector3(58, 2.2, 22), Vector3(70, 2.0, 2), 2, false],
	["all, indoors", 10.0, "clear", Vector3(-14.5, 1.7, -10), Vector3(-18, 1.2, -13), 4, false]]
const NAMES := ["haze", "blur", "grain", "bloom", "all"]

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://lens.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(5.0).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	g.hud.visible = false
	g.player.visible = false
	var day: Node = get_first_node_in_group("sun").get_meta("day")
	var clock := root.get_node("PrayerClock")
	clock.running = false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var cam := Camera3D.new()
	g.add_child(cam)
	cam.fov = 65
	cam.current = true
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var out := Image.create(1280, 360 * VIEWS.size(), false, Image.FORMAT_RGB8)
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	for k in VIEWS.size():
		var v: Array = VIEWS[k]
		if v[3] == Vector3.ZERO:
			var lamps := get_nodes_in_group("lantern").filter(func(l: Node3D) -> bool: return l.is_visible_in_tree() and l.global_position.y > 3.0)
			lamps.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(Vector3(58, 3, 22)) < b.global_position.distance_to(Vector3(58, 3, 22)))
			var at: Vector3 = lamps[0].global_position
			v = [v[0], v[1], v[2], Vector3(at.x + (58 - at.x) * 0.35, 1.8, at.z + (22 - at.z) * 0.35), at, v[5], v[6]]
		clock.hour = v[1]
		g.weather.set_to(v[2], true)
		g.player.global_position = Vector3(v[3].x, 0.1, v[3].z)
		for on: int in 2:
			_choose(day, v[5] if on == 1 else -1)
			cam.global_position = v[3]
			cam.look_at(v[4])
			for f in 40:
				await process_frame
			if v[6]:
				for f in 8:
					cam.rotate_y(0.035)  # Taken in the very frame that turned; one later the picture stands still.
					await RenderingServer.frame_post_draw
			else:
				await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im.resize(640, 360)
			out.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i(on * 640, k * 360))
	out.save_png(OS.get_environment("OUT"))
	# What each costs on the graphics card, always beside "nothing", one after the other six times.
	clock.hour = 6.6
	g.weather.set_to("clear", true)
	cam.global_position = Vector3(58, 2.2, 22)
	cam.look_at(Vector3(70, 2.0, 2))
	var spent := {}
	for turn in 6:
		for which: int in [-1, 0, 1, 2, 3, 4]:
			_choose(day, which)
			for f in 12:
				await process_frame
			for f in 30:
				await process_frame
				spent.get_or_add(which, []).append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
	for which: int in spent:
		var l: Array = spent[which]
		l.sort()
		print("LENS %s: %.2f ms on the graphics card" % ["nothing" if which < 0 else NAMES[which], l[l.size() / 2]])
	quit()

func _choose(day: Node, which: int) -> void:
	day.lens(which in [0, 4], which in [1, 4], which in [2, 4], which in [3, 4])
