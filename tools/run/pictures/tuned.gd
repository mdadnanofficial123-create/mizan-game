extends SceneTree
## Haze, bloom, blur and grain side by side: as they were first, as they are now, and off. One row for each hour and place.
## <godot> --path godot_project --resolution 1920x1080 --disable-vsync -s <this file>     Env: OUT (png)
const VIEWS := [["sunrise", 6.6, Vector3(58, 2.2, 22), Vector3(40, 3.0, -30), 0.0], ["noon", 12.0, Vector3(4, 1.8, 40), Vector3(-6, 6, 0), 0.0], ["night", 20.5, Vector3(4, 1.8, 40), Vector3(-6, 4, 0), 0.0], ["driving", 10.0, Vector3(1.75, 1.7, 60), Vector3(1.75, 2.2, -20), 18.0]]

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://lens.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	g.hud.visible = false
	g.player.visible = false
	for n: Node in g.crowd.strangers:
		n.global_position.y = -30.0
	var day: Node = get_first_node_in_group("sun").get_meta("day")
	var L: GDScript = load("res://scripts/world/lens.gd")
	var clock := root.get_node("PrayerClock")
	clock.running = false
	var cam := Camera3D.new()
	g.add_child(cam)
	cam.fov = 65
	cam.current = true
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var out := Image.create(800 * 3, 450 * VIEWS.size(), false, Image.FORMAT_RGB8)
	var mine := [day.haze_share, day.bloom_share, L.blur_share, L.grain_share]
	for k in VIEWS.size():
		var v: Array = VIEWS[k]
		clock.hour = v[1]
		g.player.global_position = Vector3(v[2].x, 0.1, v[2].z)
		for c in 3:
			var use: Array = [1.0, 1.0, 0.45, 0.055] if c == 0 else mine
			day.haze_share = use[0]
			day.bloom_share = use[1]
			L.blur_share = use[2]
			L.grain_share = use[3]
			day.lens(c < 2, c < 2, c < 2, c < 2)
			cam.global_position = v[2]
			cam.look_at(v[3])
			var way := -cam.global_basis.z
			for f in 60:
				if v[4] > 0.0:
					cam.global_position = v[2] + way * v[4] * (f - 60) / 60.0
				if c == 0:
					L.pace = 1.0
				await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im.resize(800, 450, Image.INTERPOLATE_LANCZOS)
			out.blit_rect(im, Rect2i(0, 0, 800, 450), Vector2i(c * 800, k * 450))
	out.save_png(OS.get_environment("OUT"))
	print("PICTURES")
	quit()
