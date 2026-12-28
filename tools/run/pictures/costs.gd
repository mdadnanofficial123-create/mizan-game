extends SceneTree
## Where the time of a picture goes: for each place the milliseconds of graphics card, drawing on the processor, scripts and physics,
## then what is won there when one thing is left out. Alone on the computer.
## <godot> --path godot_project --resolution 1920x1080 --disable-vsync -s <this file>     Env: ONLY=stalls,street
const PLACES := {"stalls": [Vector3(58, 0.1, 22), Vector3(40, 3, -30), 10.0], "home": [Vector3(1, 0.1, 6), Vector3(-10, 2, -10), 10.0], "street": [Vector3(4, 0.1, 40), Vector3(-6, 6, 0), 10.0], "night": [Vector3(4, 0.1, 40), Vector3(-6, 6, 0), 20.5]}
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
	var all := g.find_children("*", "GeometryInstance3D", true, false)
	var kinds := {"goods": [], "people": [], "plants": [], "lamps": g.find_children("*", "OmniLight3D", true, false) + g.find_children("*", "SpotLight3D", true, false)}
	for n: GeometryInstance3D in all:
		var m: Material = n.material_override
		var mesh: Mesh = n.mesh if n is MeshInstance3D else (n.multimesh.mesh if n is MultiMeshInstance3D and n.multimesh else null)
		if m == null and mesh and mesh.get_surface_count() > 0:
			m = mesh.surface_get_material(0)
		var s: String = m.shader.resource_path.get_file() if m is ShaderMaterial and m.shader else ""
		if n.has_meta("stock"):
			kinds["goods"].append(n)
		elif s.begins_with("foliage") or s.begins_with("leaves") or s.begins_with("grass") or s.begins_with("blades"):
			kinds["plants"].append(n)
	for p: Node3D in g.crowd.strangers:
		kinds["people"].append(p.model)
	var env: Environment = day.env
	for where: String in PLACES:
		if OS.has_environment("ONLY") and not where in OS.get_environment("ONLY").split(","):
			continue
		var w: Array = PLACES[where]
		root.get_node("PrayerClock").hour = w[2]
		g.player.global_position = w[0]
		var d: Vector3 = w[1] - w[0]
		g.player.yaw = atan2(-d.x, -d.z)
		await create_timer(1.5).timeout
		var b: Array = await look(80)
		print("COST %s: %.1f ms (%d fps)  card %.1f  drawing %.1f  scripts %.1f  physics %.1f | %d draw calls, %.1f M triangles, %d objects, %d bodies awake" % [where, b[0], 1000.0 / b[0], b[1], b[2], b[3], b[4], Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)])
		var tries := {
			"goods": 0, "people": 0, "plants": 0, "lamps": 0,
			"shadows of the sun": [func() -> void: sun.shadow_enabled = false, func() -> void: sun.shadow_enabled = true],
			"half of the shadow map": [func() -> void: RenderingServer.directional_shadow_atlas_set_size(4096, true), func() -> void: RenderingServer.directional_shadow_atlas_set_size(8192, true)],
			"softest shadow edges": [func() -> void: RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW), func() -> void: RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)],
			"shadows beyond 90 m": [func() -> void: sun.directional_shadow_max_distance = 90.0, func() -> void: sun.directional_shadow_max_distance = 170.0],
			"ssao": [func() -> void: env.ssao_enabled = false, func() -> void: env.ssao_enabled = true],
			"ssil": [func() -> void: env.ssil_enabled = false, func() -> void: env.ssil_enabled = true],
			"ssr": [func() -> void: env.ssr_enabled = false, func() -> void: env.ssr_enabled = true],
			"half of the msaa": [func() -> void: root.msaa_3d = Viewport.MSAA_2X, func() -> void: root.msaa_3d = Viewport.MSAA_4X],
			"haze": [func() -> void: env.volumetric_fog_enabled = false, func() -> void: env.volumetric_fog_enabled = true],
			"picture at 77 %": [func() -> void: root.scaling_3d_scale *= 0.77, func() -> void: root.scaling_3d_scale /= 0.77],
			"all scripts and physics": [func() -> void: paused = true, func() -> void: paused = false]}
		for id: String in tries:
			var back := []
			if tries[id] is Array:
				tries[id][0].call()
			else:
				for n: Variant in kinds[id]:
					if is_instance_valid(n) and n.visible:
						n.visible = false
						back.append(n)
			var a: Array = await look(28)
			if tries[id] is Array:
				tries[id][1].call()
			for n: Variant in back:
				if is_instance_valid(n):
					n.visible = true
			print("   without %-24s %+.1f ms   card %+.1f  drawing %+.1f  physics %+.1f" % [id, a[0] - b[0], a[1] - b[1], a[2] - b[2], a[4] - b[4]])
	print("COST done; scale %.2f, msaa %d, taa %s, mode %d" % [root.scaling_3d_scale, root.msaa_3d, root.use_taa, root.scaling_3d_mode])
	quit()
