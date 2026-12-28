extends SceneTree
## Four pictures round a place, with what stands there. AT=x,y,z OUT=<picture> FAR=<metres> HOUR=<hour>
func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_there_%d.json" % OS.get_process_id()
	gs.new_life({"gender": "man"})
	gs.start_exploring("man")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	var g := current_scene
	if OS.has_environment("HOUR"):
		root.get_node("PrayerClock").hour = float(OS.get_environment("HOUR"))
	var a := OS.get_environment("AT").split(",")
	var at := Vector3(float(a[0]), float(a[1]), float(a[2]))
	var far := float(OS.get_environment("FAR")) if OS.has_environment("FAR") else 4.0
	g.player.global_position = at + Vector3(-1.2, 0.1, 0)
	await create_timer(2.0).timeout
	print("PROMPT ", g.player.focus_prompt)
	var cam := Camera3D.new()
	g.add_child(cam)
	cam.current = true
	var out := Image.create(1280, 720, false, Image.FORMAT_RGB8)
	for i in 4:
		cam.global_position = at + Vector3(sin(i * TAU / 4 + 0.4), 0.42, cos(i * TAU / 4 + 0.4)) * far
		cam.look_at(at + Vector3(0, 0.8, 0))
		for k in 4:
			await process_frame
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.resize(640, 360)
		out.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i(i % 2 * 640, i / 2 * 360))
	out.save_png(OS.get_environment("OUT"))
	for n: Node in g.world.get_children():
		if n is Node3D and n.global_position.distance_to(at) < 2.5:
			print("THERE ", n.name, " ", n.get_class(), " ", n.global_position.snapped(Vector3.ONE * 0.01), " ", n.scene_file_path, n.get_children().slice(0, 4))
	quit()
