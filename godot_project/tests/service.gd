extends SceneTree
## Pictures of buying and eating. Needs a window. SHOT_DIR says where they go, FOOD="apple,juice" what is eaten.

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_service.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(5.0).timeout
	var g := current_scene
	var dir := OS.get_environment("SHOT_DIR")
	g.city.director.gap = 1e9
	root.get_node("PrayerClock").running = false
	root.get_node("PrayerClock").hour = 10.0
	var cam := Camera3D.new()
	cam.fov = 45
	root.add_child(cam)
	var p: CharacterBody3D = g.player
	p.global_position = g.world.venues["household"]["at"] + Vector3(0, 0.05, 0)
	await create_timer(1.0).timeout
	var n: Node3D = g.city.service.keeper()
	print("S keeper ", n.get_meta("who") if n else "none")
	if n == null:
		quit(1)
		return
	var to := n.global_position - p.global_position
	print("S gap ", to.length())
	cam.global_position = (n.global_position + p.global_position) * 0.5 + to.cross(Vector3.UP).normalized() * 2.6 + Vector3(0, 1.6, 0)
	cam.look_at((n.global_position + p.global_position) * 0.5 + Vector3(0, 1.1, 0))
	cam.make_current()
	p.set_frozen(true)
	for item: String in ["pan", "torch"]:
		g.city.service.hand_over(item)
		for i in 5:
			await create_timer(0.45).timeout
			root.get_texture().get_image().save_png("%s/sv_%s_%d.png" % [dir, item, i])
		while g.city.service.going:
			await process_frame
	print("S free again ", not n.busy, " ", n.anim.current_animation)
	p.set_frozen(false)
	p.global_position = Vector3(0, 0.05, 3)
	await create_timer(0.8).timeout
	for id: String in OS.get_environment("FOOD").split(",", false):
		var ahead: Vector3 = p.model.global_basis.z.normalized()
		cam.global_position = p.global_position + ahead * 1.0 + ahead.cross(Vector3.UP) * -0.55 + Vector3(0, 1.6, 0)
		cam.look_at(p.global_position + Vector3(0, 1.35, 0))
		g.city.meals.have(id, g.city.bag.items[id])
		await create_timer(0.55).timeout
		root.get_texture().get_image().save_png("%s/sw_%s_a.png" % [dir, id])
		await create_timer(0.5).timeout
		root.get_texture().get_image().save_png("%s/sw_%s_b.png" % [dir, id])
		g.city.meals.skip = true
		while g.city.meals.going:
			await process_frame
	quit()
