extends SceneTree
## What each picture option of the engine costs or saves in the running city. Alone on the computer:
## godot --path godot_project --resolution 1920x1080 --disable-vsync -s ../tools/run/pictures/options_cost.gd     Env: OUT (folder for pictures)
## Changes nothing in the game: every option is put back before the next one.

var g: Node
var view: Viewport
var env: Environment
var base := 0.0
var out := OS.get_environment("OUT")

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_options.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	g = current_scene
	view = root
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(view.get_viewport_rid(), true)
	env = root.find_world_3d().environment
	print("SIZE %s  HDR screen %s" % [root.size, DisplayServer.window_is_hdr_output_supported()])
	var clock := root.get_node("PrayerClock")
	for spot: Array in [["day", Vector3(-42, 0.3, 0), 10.0, 0.6], ["rain_night", Vector3(42, 0.3, -42), 20.5, 2.4]]:
		clock.hour = spot[2]
		if spot[0] == "rain_night":
			g.weather.set_to("storm")
		g.player.global_position = spot[1]
		g.player.yaw = spot[3]
		await create_timer(5.0).timeout
		base = 0.0
		print("== %s" % spot[0])
		await look(spot[0], "as it is", func() -> void: pass, func() -> void: pass)
		base = _last
		await scaled(spot[0], "FSR 2.2 at 100 %", Viewport.SCALING_3D_MODE_FSR2, 1.0)
		await scaled(spot[0], "FSR 2.2 at 77 %", Viewport.SCALING_3D_MODE_FSR2, 0.77)
		await scaled(spot[0], "FSR 2.2 at 67 %", Viewport.SCALING_3D_MODE_FSR2, 0.67)
		await scaled(spot[0], "FSR 1 at 77 %", Viewport.SCALING_3D_MODE_FSR, 0.77)
		await look(spot[0], "no MSAA, SMAA", func() -> void: view.msaa_3d = Viewport.MSAA_DISABLED; view.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA, func() -> void: view.msaa_3d = Viewport.MSAA_4X; view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED)
		await look(spot[0], "anisotropic 16x", func() -> void: view.anisotropic_filtering_level = Viewport.ANISOTROPY_16X, func() -> void: view.anisotropic_filtering_level = Viewport.ANISOTROPY_4X)
		await look(spot[0], "debanding", func() -> void: view.use_debanding = true, func() -> void: view.use_debanding = false)
		await switched(spot[0], "without SSR", "ssr_enabled")
		await switched(spot[0], "without SSIL", "ssil_enabled")
		await switched(spot[0], "without haze", "volumetric_fog_enabled")
		await switched(spot[0], "with SDFGI", "sdfgi_enabled")
		await things(spot[0], "one reflection probe, 60 m", func(at: Vector3) -> Array:
			var r := ReflectionProbe.new()
			r.size = Vector3(60, 30, 60)
			r.position = at + Vector3.UP * 4.0
			return [r])
		await things(spot[0], "60 decals", func(at: Vector3) -> Array:
			var all := []
			var im := Image.create(64, 64, false, Image.FORMAT_RGBA8)
			im.fill(Color(0.1, 0.08, 0.07, 0.5))
			var t := ImageTexture.create_from_image(im)
			for i in 60:
				var x := Decal.new()
				x.size = Vector3(1.5, 1.0, 1.5)
				x.texture_albedo = t
				x.position = at + Vector3(i % 10 * 2.5 - 12.0, 0.2, i / 10 * 3.0 - 9.0)
				all.append(x)
			return all)
		await things(spot[0], "12 area lights", func(at: Vector3) -> Array:
			var all := []
			for i in 12:
				var x := AreaLight3D.new()
				x.position = at + Vector3(i % 4 * 6.0 - 9.0, 2.5, i / 4 * 6.0 - 6.0)
				all.append(x)
			return all)
		await things(spot[0], "8 fog volumes", func(at: Vector3) -> Array:
			var all := []
			for i in 8:
				var x := FogVolume.new()
				x.size = Vector3(5, 2, 5)
				x.material = FogMaterial.new()
				x.material.density = 0.3
				x.position = at + Vector3(i % 4 * 6.0 - 9.0, 0.8, i / 4 * 8.0 - 4.0)
				all.append(x)
			return all)
		await look(spot[0], "as it is, again", func() -> void: pass, func() -> void: pass)
	quit()

var _last := 0.0

func look(spot: String, name_: String, on: Callable, off: Callable) -> void:
	on.call()
	for i in 45:
		await process_frame
	var gpu := []
	var whole := []
	var last := Time.get_ticks_usec()
	for i in 50:
		await process_frame
		var now := Time.get_ticks_usec()
		whole.append((now - last) / 1000.0)
		last = now
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(view.get_viewport_rid()))
	gpu.sort()
	whole.sort()
	_last = gpu[25]
	print("COST %-10s %-28s gpu %5.2f ms  (%+5.2f)   picture %5.2f ms   video %d MB" % [spot, name_, _last, _last - base if base > 0.0 else 0.0, whole[25], Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	if out != "":
		view.get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [out, spot, name_.replace(" ", "_").replace("%", "").replace(",", "")], 0.9)
	off.call()
	for i in 12:
		await process_frame

func scaled(spot: String, name_: String, mode: int, share: float) -> void:
	var was := view.msaa_3d
	await look(spot, name_, func() -> void:
		if mode == Viewport.SCALING_3D_MODE_FSR2:
			view.msaa_3d = Viewport.MSAA_DISABLED
		view.scaling_3d_mode = mode
		view.scaling_3d_scale = share,
	func() -> void:
		view.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		view.scaling_3d_scale = 1.0
		view.msaa_3d = was)

func switched(spot: String, name_: String, what: String) -> void:
	var was: bool = env.get(what)
	await look(spot, name_, func() -> void: env.set(what, not was), func() -> void: env.set(what, was))

func things(spot: String, name_: String, make: Callable) -> void:
	var all: Array = make.call(g.player.global_position)
	await look(spot, name_, func() -> void:
		for x in all:
			g.add_child(x),
	func() -> void:
		for x in all:
			x.queue_free())
