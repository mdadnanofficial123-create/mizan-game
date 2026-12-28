extends SceneTree
## The four kinds of road cracks as a walker sees them, dry, wet and from the seat of a car. BEFORE=<png of before>: that one on the left.
const W := 640
const H := 400

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_cracks_%d.json" % OS.get_process_id()
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.5).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	g.hud.visible = false
	g.player.visible = false
	root.get_node("PrayerClock").running = false
	root.get_node("PrayerClock").hour = 9.5
	var cam := Camera3D.new()
	g.add_child(cam)
	cam.fov = 60
	cam.current = true
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var Kit: GDScript = load("res://scripts/world/street_kit.gd")
	var now := ImageTexture.create_from_image(_mips(ProjectSettings.globalize_path("res://assets/textures/cracks.png") if not OS.has_environment("NEW") else OS.get_environment("NEW")))
	var before := ImageTexture.create_from_image(_mips(OS.get_environment("BEFORE"))) if OS.has_environment("BEFORE") else now
	var all := []  # [which crack, where]
	for m: MultiMeshInstance3D in g.world.find_children("*", "MultiMeshInstance3D", true, false):
		if m.material_override == Kit.coat("split", 1):
			var strip := int(m.multimesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV][0].y * 4.0 + 0.01)
			for i in m.multimesh.instance_count:
				all.append([["crack_a", "crack_b", "crack_c", "crack_d"][strip], m.global_transform * m.multimesh.get_instance_transform(i)])
	print("PIC cracks in the city: ", all.size())
	var out := Image.create(W * 2, H * 6, false, Image.FORMAT_RGB8)
	var row := 0
	for v: Array in [["crack_a", 1.7, 2.0, "clear"], ["crack_b", 1.7, 1.9, "clear"], ["crack_c", 1.7, 2.0, "clear"], ["crack_d", 1.7, 2.0, "clear"], ["crack_b", 1.2, 5.0, "clear"], ["crack_a", 1.7, 2.0, "rain"]]:
		var best: Variant = null
		for s: Array in all:
			if s[0] == v[0] and (best == null or (s[1] as Transform3D).origin.distance_to(Vector3(58, 0, 22)) < best.origin.distance_to(Vector3(58, 0, 22))):
				best = s[1]
		var at: Transform3D = best
		g.weather.set_to(v[3], true)
		g.player.global_position = at.origin + Vector3(0, 0.1, 0)
		cam.global_position = at * Vector3(0.3, 0, -v[2]) + Vector3(0, v[1], 0)
		cam.look_at(at * Vector3(0, 0, 0.2))
		await create_timer(2.5 if v[3] == "rain" else 0.4).timeout
		for k in 2:
			for lod in 3:
				Kit.coat("split", lod).set_shader_parameter("cracks", before if k == 0 else now)
			for i in 12:
				await process_frame
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im = im.get_region(Rect2i((im.get_width() - im.get_height() * W / H) / 2, 0, im.get_height() * W / H, im.get_height()))
			im.resize(W, H, Image.INTERPOLATE_LANCZOS)
			out.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(k * W, row * H))
		row += 1
	out.save_png(OS.get_environment("OUT"))
	print("PIC done")
	quit()

func _mips(path: String) -> Image:
	var im := Image.load_from_file(path)
	im.generate_mipmaps()
	return im
