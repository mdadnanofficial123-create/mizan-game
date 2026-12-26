extends SceneTree
## Measures smoothness over a long trip through the open city, in a real window.
## godot --path godot_project --resolution 1920x1080 -s tests/soak.gd       Env: SOAK_SECONDS

var last := 0
var rows := []

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_soak.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(3.0).timeout
	var g: Node = current_scene
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var path := [Vector3(0, 0, 3), Vector3(-42, 0, 0), Vector3(-42, 0, 40), Vector3(40, 0, 40), Vector3(42, 0, -42), Vector3(126, 0, -84), Vector3(126, 0, 0), Vector3(84, 0, 84), Vector3(126, 0, 160), Vector3(60, 0, 180), Vector3(-90, 0, 180), Vector3(-126, 0, 84), Vector3(-126, 0, -84), Vector3(-44, 0, -110), Vector3(0, 0, 3)]
	var seconds := float(OS.get_environment("SOAK_SECONDS")) if OS.has_environment("SOAK_SECONDS") else 56.0
	var p: CharacterBody3D = g.player
	var clock := root.get_node("PrayerClock")
	var t := 0.0
	last = Time.get_ticks_usec()
	var frames := []
	var part := 0
	var legs: int = path.size() - 1
	while t < seconds:
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		t += ms / 1000.0
		frames.append(ms)
		var along := t / seconds * legs
		var k := mini(int(along), legs - 1)
		p.global_position = path[k].lerp(path[k + 1], along - k) + Vector3(0, 0.3, 0)
		p.yaw = t * 0.7
		if ms > 25.0:
			print("HITCH %.0f ms at %.1f s, %s, hour %.2f" % [ms, t, p.global_position.round(), clock.hour])
		if int(along) != part or t >= seconds:
			part = int(along)
			frames.sort()
			print("%5.1f s  %3.0f fps  slowest1%% %5.1f ms  script %4.1f physics %4.1f  nodes %d  draws %d  tris %dk  bodies %d  mem %d MB  video %d MB  %s" % [t, 1000.0 * frames.size() / frames.reduce(func(a: float, b: float) -> float: return a + b, 0.0), frames[int(frames.size() * 0.99)], Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0, Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, p.global_position.round()])
			frames = []
			if part == 4:
				g.weather.set_to("storm")
			if part == 8:
				clock.hour = 20.5
	quit()
