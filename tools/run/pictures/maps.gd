extends SceneTree
## Pictures of the large map at several sizes, with and without the legend, and of the small one. OUT is the folder.
func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_maps_%d.json" % OS.get_process_id()
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	var out := OS.get_environment("OUT")
	for id: String in g.world.venues:  # Everything found, so that every badge is seen.
		if not gs.city.has("known"):
			gs.city["known"] = {}
		gs.city["known"][id] = true
	await create_timer(1.0).timeout
	root.get_texture().get_image().save_png(out + "/map_small.png")
	root.get_node("PrayerClock").running = false
	root.get_node("PrayerClock").hour = 10.0
	var seen := 0
	for s: Dictionary in g.world.signs:
		if not str(s["text"]) in ["Two Shelves Books", "Oud & Amber Perfume", "Three Hammers Coppersmith", "Warm Stone Bakery", "Black Seed Herbs & Honey", "Saffron Table Restaurant", "Curled Toe Slippers", "Round & Sound Tyres"]:
			continue
		var out_ := Basis(Vector3.UP, s["yaw"]) * Vector3(0, 0, 1)
		g.player.global_position = (s["pos"] as Vector3) * Vector3(1, 0, 1) + out_ * 2.2 + out_.cross(Vector3.UP) * 1.5 + Vector3(0, 0.1, 0)
		var c := Camera3D.new()
		g.add_child(c)
		c.global_position = s["pos"] + out_ * 3.6 - out_.cross(Vector3.UP) * 2.2 + Vector3(0, -1.0, 0)
		c.look_at(s["pos"] + Vector3(0, -0.6, 0))
		c.fov = 75
		c.current = true
		await create_timer(1.6).timeout
		root.get_texture().get_image().save_png("%s/sign_%d.png" % [out, seen])
		seen += 1
		c.queue_free()
	print("SIGNS seen ", seen)
	root.get_texture().get_image().save_png(out + "/map_small.png")
	var m: Control = g.hud.city
	m.visible = true
	await create_timer(1.0).timeout
	for one: Array in [["island", m.least(), Vector2.ZERO], ["town", 0.8, Vector2(0, 0)], ["street", 2.6, Vector2(20, -20)], ["heights", 1.4, Vector2(20, -480)]]:
		m.zoom = one[1]
		m.centre = one[2]
		m.over.queue_redraw()
		await create_timer(0.6).timeout
		root.get_texture().get_image().save_png("%s/map_%s.png" % [out, one[0]])
	quit()
