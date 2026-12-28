extends SceneTree
## Somebody lands on the roof of a stall and on the awning of a shop: does the cloth carry, and does it sag?   OUT=<picture.png>
func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState"); gs.save_path = "user://canvas.json"; gs.new_life({"gender": "boy"}); gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	var g := current_scene; g.city.director.gap = 1e9; g.hud.visible = false
	root.get_node("PrayerClock").hour = 10.0
	var spots := []
	for f: Dictionary in g.world.frails:
		if f.get("kind", "") == "stall" and spots.is_empty(): spots.append([f["node"].global_transform, Vector3(0.25, 3.6, 0.1), 2.5])
	for a: Node in g.world.find_children("*", "Area3D", true, false):
		if a.get_script() and a.get_script().resource_path.ends_with("canvas.gd") and not a.get_parent().get_parent().has_meta("frail") and spots.size() < 2 and a.global_position.x > 40.0:
			spots.append([a.global_transform, Vector3(0.9, 3.7, 0.65), 2.8])
	print(spots.size(), " places")
	var cam := Camera3D.new(); g.add_child(cam); cam.fov = 50; cam.physics_interpolation_mode = 2
	var out := Image.create(1920, 720, false, Image.FORMAT_RGB8)
	for k in spots.size():
		var at: Transform3D = spots[k][0]
		g.player.global_position = at * (spots[k][1] as Vector3) if k == 0 else at * (spots[k][1] as Vector3)
		g.player.velocity = Vector3.ZERO
		for n in 3:
			if n == 0: g.player.global_position = at * Vector3(0, 0.1, 9)
			if n == 1: g.player.global_position = at * (spots[k][1] as Vector3)
			for i in 70: await physics_frame
			var foot: Vector3 = at.affine_inverse() * g.player.global_position
			print("%d.%d feet at %s, on floor %s" % [k, n, foot.snappedf(0.01), g.player.is_on_floor()])
			cam.current = true; cam.global_position = at * (Vector3(-2.6, 3.4, 4.6) if n < 2 else Vector3(-1.2, 3.1, 2.6)); cam.look_at(at * Vector3(0.2, spots[k][2], 0.2))
			await process_frame; await process_frame
			var im := root.get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(640, 360)
			out.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i(n * 640, k * 360))
	out.save_png(OS.get_environment("OUT")); print("DONE"); quit()
