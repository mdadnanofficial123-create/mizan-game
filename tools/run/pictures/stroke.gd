extends SceneTree
## A cat is stroked: from the side, over the whole time. Env: OUT, WHO (child, adult).
func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_stroke_%d.json" % OS.get_process_id()
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	root.get_node("PrayerClock").running = false
	root.get_node("PrayerClock").hour = 10.0
	g.get_node("UI").visible = false
	var p: CharacterBody3D = g.player
	var cat: Area3D = get_nodes_in_group("animals")[int(OS.get_environment("CAT")) if OS.has_environment("CAT") else 3]
	if OS.has_environment("WHO"):
		p.dress(OS.get_environment("WHO"), (p.model.get_meta("look", {}) as Dictionary).duplicate())
	p.global_position = cat.global_position + Vector3(0.7, 0.1, 0)
	await create_timer(1.5).timeout
	var cam := Camera3D.new()
	cam.fov = 30
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	root.add_child(cam)
	var cells := []
	cat.set_meta("fed", 1e9)
	var side: Vector3 = cat.global_basis.x * (1.0 if cat.to_local(p.global_position).x > 0 else -1.0)
	var front := cat.global_basis.z
	cat.used.emit(cat)
	for i in 24:
		var at := cat.global_position + Vector3(0, 0.55, 0)
		cam.global_position = at + front * 2.9 + Vector3(0, 0.6, 0) - side * 1.1
		cam.look_at(at)
		cam.make_current()
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im = im.get_region(Rect2i((im.get_width() - im.get_height()) / 2, 0, im.get_height(), im.get_height()))
		im.resize(300, 300, Image.INTERPOLATE_LANCZOS)
		cells.append(im)
		var hand: Vector3 = p.alive.sk.global_transform * p.alive.sk.get_bone_global_pose(p.alive.ix["hand.R"]).origin
		print("SAY %d hand to back %.2f" % [i, hand.distance_to(cat.back(clampf(0.5, 0, 1)))], " ", p.anim.current_animation, " frozen ", p.frozen)
		await create_timer(0.21).timeout
	var all := Image.create(300 * 6, 300 * 4, false, Image.FORMAT_RGB8)
	for i in 24:
		all.blit_rect(cells[i], Rect2i(0, 0, 300, 300), Vector2i(i % 6 * 300, i / 6 * 300))
	all.save_jpg(OS.get_environment("OUT"), 0.86)
	quit()
