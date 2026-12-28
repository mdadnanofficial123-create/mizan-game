extends SceneTree
## How much of the picture jumps when things change between their detailed and their light version. The eye stays where it is and only the distance
## of the change goes past the houses in steps of a quarter of a metre, once hard and once soft (soft_change.gdshaderinc). Saves pictures of both.
## godot --path godot_project --resolution 1280x720 --disable-vsync -s tests/approach.gd    Env: SHOT_DIR, HOUR (default 10)

const VIEWS := [[Vector3(4, 1.7, 40), Vector3(-6, 6, 0)], [Vector3(57, 1.7, 44), Vector3(48, 6, 0)], [Vector3(-42, 1.7, 8), Vector3(-60, 6, 42)]]
func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_approach.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(3.0).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	root.get_node("PrayerClock").hour = float(OS.get_environment("HOUR")) if OS.has_environment("HOUR") else 10.0
	for n: Node in g.crowd.strangers:
		n.busy = true
		n.global_position = Vector3(0, -30, 0)
	for c: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(c)
	for c: Node in g.get_children():
		if c is CanvasLayer:
			c.visible = false
	var cam := Camera3D.new()
	cam.fov = 60
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	g.add_child(cam)
	g.player.visible = false
	await create_timer(1.0).timeout
	g.get_node("DirectionalLight3D").get_meta("day").lens(true, false, false, true)
	var Kit: GDScript = load("res://scripts/world/kit.gd")
	var all := []
	for m: Variant in Kit._mats.values() + load("res://scripts/world/street_kit.gd")._coats.values():
		if m is ShaderMaterial and m.get_shader_parameter("reach") != null and m.get_shader_parameter("soft") != null:
			all.append([m, float(m.get_shader_parameter("reach"))])
	print("%d materials change with distance" % all.size())
	var bad := 0
	for w in VIEWS.size():
		g.player.global_position = VIEWS[w][0] + Vector3(0, -1.6, 0)
		cam.global_position = VIEWS[w][0]
		cam.look_at(VIEWS[w][1])
		cam.make_current()
		await create_timer(1.2).timeout
		paused = true
		# The strongest jump in each of 16 by 9 fields. The third time nothing changes: fields in which leaves or clouds move by themselves do not count.
		var worst := []
		for soft in 3:
			for q: Array in all:
				q[0].set_shader_parameter("soft", 0.01 if soft == 0 else Kit.SOFT)
			var last := PackedByteArray()
			var most := PackedFloat32Array()
			most.resize(144)
			for i in (124 if soft < 2 else 50):
				for q: Array in all:
					q[0].set_shader_parameter("reach", q[1] - 32.0 + (0 if soft == 2 else i) * 0.35)
				cam.make_current()
				await RenderingServer.frame_post_draw
				var im := root.get_texture().get_image()
				if i == 62 and OS.has_environment("SHOT_DIR"):
					im.save_png("%s/approach_%d_%s.png" % [OS.get_environment("SHOT_DIR"), w, ["hard", "soft"][soft]])
				im.resize(320, 180, Image.INTERPOLATE_BILINEAR)
				im.convert(Image.FORMAT_L8)
				var now := im.get_data()
				if i > 14:
					var sum := PackedFloat32Array()
					sum.resize(144)
					for y in range(0, 180, 2):
						for x in range(0, 320, 2):
							sum[y / 20 * 16 + x / 20] += absf(now[y * 320 + x] - last[y * 320 + x]) / 100.0
					for k in 144:
						most[k] = maxf(most[k], sum[k])
				last = now
			worst.append(most)
		paused = false
		var hard := 0.0
		var smooth := 0.0
		var fields := 0
		for k in 144:
			if worst[2][k] < 0.4:
				fields += 1
				hard = maxf(hard, worst[0][k])
				smooth = maxf(smooth, worst[1][k])
		print("view %d: strongest jump in %d still fields  hard %.2f  soft %.2f" % [w, fields, hard, smooth])
		if smooth > 8.0:
			bad += 1
	print("RESULT approach: %s" % ("PASS" if bad == 0 else "FAIL"))
	quit()
