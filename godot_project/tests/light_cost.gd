extends SceneTree
## What each part of the picture costs, in milliseconds of the graphics card, at two busy crossings.
## godot --path godot_project --resolution 1920x1080 -s tests/light_cost.gd

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_cost.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(3.0).timeout
	var g := current_scene
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	root.get_node("PrayerClock").hour = 10.0
	root.get_node("PrayerClock").running = false
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var day: Node = g.get_node("DirectionalLight3D").get_meta("day")
	var sun: DirectionalLight3D = day.sun
	var env: Environment = day.env
	var bays := g.find_children("*", "MultiMeshInstance3D", true, false).filter(func(n: Node) -> bool: return n.has_meta("bays"))
	var things := {"as it is": func(_on: bool) -> void: pass,
		"no shadows": func(on: bool) -> void: sun.shadow_enabled = on,
		"shadows to 120 m": func(on: bool) -> void: sun.directional_shadow_max_distance = 170.0 if on else 120.0,
		"soft medium": func(on: bool) -> void: RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH if on else RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM),
		"no blending of splits": func(on: bool) -> void: sun.directional_shadow_blend_splits = on,
		"no ssil": func(on: bool) -> void: env.ssil_enabled = on,
		"no ssr": func(on: bool) -> void: env.ssr_enabled = on,
		"no ssao": func(on: bool) -> void: env.ssao_enabled = on,
		"no sky change": func(on: bool) -> void: env.background_mode = Environment.BG_SKY if on else Environment.BG_COLOR,
		"no near sections": func(on: bool) -> void: for n: Node3D in bays: if n.get_meta("bays") == "near": n.visible = on,
		"no far sections": func(on: bool) -> void: for n: Node3D in bays: if n.get_meta("bays") == "far": n.visible = on,
		"no section shadows": func(on: bool) -> void: for n: Node3D in bays: if n.get_meta("bays") == "shadow": n.visible = on,
		"again": func(_on: bool) -> void: pass}
	for spot: Array in [[Vector3(42, 0.1, -42), 2.4], [Vector3(40, 0.1, 40), 0.8]]:
		g.player.global_position = spot[0]
		g.player.yaw = spot[1]
		await create_timer(1.5).timeout
		for what: String in things:
			things[what].call(false)
			for i in 12:
				await process_frame
			var gpu := []
			var cpu := []
			var began := Time.get_ticks_usec()
			for i in 90:
				await process_frame
				gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
				cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()))
			var ms := (Time.get_ticks_usec() - began) / 90000.0
			gpu.sort()
			cpu.sort()
			print("%s  %-24s frame %5.2f ms  gpu %5.2f  cpu %5.2f  draws %d  tris %dk" % [spot[0], what, ms, gpu[45], cpu[45], Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0])
			things[what].call(true)
	quit()
