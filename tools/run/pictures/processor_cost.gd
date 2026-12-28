extends SceneTree
## Where the processor time of one picture goes, in the running city. Alone on the computer:
## godot --path godot_project --resolution 1920x1080 --disable-vsync -s ../tools/run/pictures/processor_cost.gd     (add --render-thread separate to compare)

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_options.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(3.0).timeout
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	root.get_node("PrayerClock").hour = 10.0
	var g: Node = current_scene
	g.player.global_position = Vector3(-42, 0.3, 0)
	g.player.yaw = 0.6
	await create_timer(4.0).timeout
	await look("as it is")
	if OS.has_environment("SCALE"):
		root.msaa_3d = Viewport.MSAA_DISABLED
		root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
		for share: String in OS.get_environment("SCALE").split(","):
			root.scaling_3d_scale = share.to_float()
			await look("FSR 2.2 at " + share)
		quit()
		return
	paused = true
	await look("scripts stand still")
	PhysicsServer3D.set_active(false)
	await look("and no physics")
	g.visible = false
	await look("and nothing drawn")
	quit()

func look(name_: String) -> void:
	for i in 40:
		await process_frame
	var rows := {"picture": [], "scripts": [], "physics": [], "draw cpu": [], "setup cpu": [], "gpu": []}
	var last := Time.get_ticks_usec()
	for i in 200:
		await process_frame
		var now := Time.get_ticks_usec()
		rows["picture"].append((now - last) / 1000.0)
		last = now
		rows["scripts"].append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		rows["physics"].append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		rows["draw cpu"].append(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()))
		rows["setup cpu"].append(RenderingServer.get_frame_setup_time_cpu())
		rows["gpu"].append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	var text := ""
	for k: String in rows:
		rows[k].sort()
		text += "  %s %.2f" % [k, rows[k][100]]
	print("CPU %-20s%s  slowest5%% %.1f  draws %d objects %d nodes %d bodies %d pairs %d" % [name_, text, rows["picture"][190], Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS), Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS)])
