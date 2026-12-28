extends SceneTree
## What is won when things behind buildings are not drawn (massing.gd _hides), and whether anything is missing in the picture.
## Alone on the computer. SHOT_DIR: pictures where the two differ.
## <godot> --path godot_project --resolution 1920x1080 --disable-vsync -s <this file>     Env: ONLY=stalls,street
const PLACES := {"alley": [Vector3(-14, 0.1, -40), Vector3(10, 2, -46), 10.0], "crossing": [Vector3(30, 0.1, 6), Vector3(120, 4, 6), 10.0], "stalls": [Vector3(58, 0.1, 22), Vector3(40, 3, -30), 10.0], "home": [Vector3(1, 0.1, 6), Vector3(-10, 2, -10), 10.0], "street": [Vector3(4, 0.1, 40), Vector3(-6, 6, 0), 10.0], "night": [Vector3(4, 0.1, 40), Vector3(-6, 6, 0), 20.5]}
var g: Node
var vp: RID

func look(frames := 70) -> Array:
	for i in 12:
		await process_frame
	var sums := [0.0, 0.0, 0.0, 0.0]
	var t := Time.get_ticks_usec()
	for i in frames:
		await process_frame
		sums[0] += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		sums[1] += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
		sums[2] += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		sums[3] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	return [(Time.get_ticks_usec() - t) / 1000.0 / frames] + sums.map(func(s: float) -> float: return s / frames)

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://costs.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("man")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(5.0).timeout
	g = current_scene
	g.city.director.gap = 1e9
	var day: Node = get_first_node_in_group("sun").get_meta("day")
	var sun := get_first_node_in_group("sun") as DirectionalLight3D
	root.get_node("PrayerClock").running = false
	Engine.max_fps = 0
	vp = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	print("HIDE bodies ", g.find_children("*", "OccluderInstance3D", true, false).size())
	for where: String in PLACES:
		var w: Array = PLACES[where]
		root.get_node("PrayerClock").hour = w[2]
		g.player.global_position = w[0]
		var d: Vector3 = w[1] - w[0]
		g.player.yaw = atan2(-d.x, -d.z)
		await create_timer(1.2).timeout
		var got := [[], []]
		var calls := [0, 0]
		for turn in 4:
			root.use_occlusion_culling = turn % 2 == 1
			got[turn % 2].append(await look(50))
			calls[turn % 2] = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		var mean := func(k: int, i: int) -> float: return (got[k][0][i] + got[k][1][i]) / 2.0
		paused = true
		var pics := []
		for yes: bool in [false, false, true]:
			root.use_occlusion_culling = yes
			for i in 5:
				await process_frame
			var im := root.get_texture().get_image()
			im.resize(480, 270, Image.INTERPOLATE_BILINEAR)
			pics.append(im)
		paused = false
		var off := func(a: Image, b: Image) -> int:
			var many := 0
			for y in 270:
				for x in 480:
					var p := a.get_pixel(x, y)
					var q := b.get_pixel(x, y)
					if absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b) > 0.15:
						many += 1
			return many
		print("HIDE %-9s all %.1f ms, hidden left out %.1f ms | card %.1f to %.1f  drawing %.1f to %.1f  draw calls %d to %d | pixels that differ: by themselves %d, by hiding %d" % [where, mean.call(0, 0), mean.call(1, 0), mean.call(0, 1), mean.call(1, 1), mean.call(0, 2), mean.call(1, 2), calls[0], calls[1], off.call(pics[0], pics[1]), off.call(pics[1], pics[2])])
		if OS.has_environment("SHOT_DIR"):
			pics[1].save_png(OS.get_environment("SHOT_DIR") + "/hide_%s_all.png" % where)
			pics[2].save_png(OS.get_environment("SHOT_DIR") + "/hide_%s_left_out.png" % where)
	quit()
