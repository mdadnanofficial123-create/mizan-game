extends SceneTree
## Do the fields end in front of the camera? The wheat, maize and sunflowers from the edge, from 60 m and from 120 m, and a walk towards them.   OUT=<picture.png>
func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState"); gs.save_path = "user://fields.json"; gs.new_life({"gender": "boy"}); gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	var g := current_scene; g.city.director.gap = 1e9; g.hud.visible = false
	root.get_node("PrayerClock").hour = 10.0
	var cam := Camera3D.new(); g.add_child(cam); cam.fov = 60; cam.physics_interpolation_mode = 2
	var out := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
	var k := 0
	for v: Array in [[Vector3(-178, 1.7, 214), Vector3(-178, 0.5, 170)], [Vector3(-60, 1.7, 214), Vector3(-60, 0.5, 170)], [Vector3(24, 1.7, 214), Vector3(24, 0.5, 170)],
		[Vector3(-178, 4, 272), Vector3(-178, 0, 190)], [Vector3(-60, 6, 292), Vector3(-60, 0, 190)], [Vector3(-60, 30, 330), Vector3(-60, 0, 190)],
		[Vector3(-19.5, 1.7, 38), Vector3(-19.5, 0.8, 0)], [Vector3(-60, 1.7, 80), Vector3(-60, 0.6, 30)], [Vector3(-60, 0.9, 62), Vector3(-60, 0.0, 50)]]:
		g.player.global_position = v[0] + Vector3(0, 0.2, 0)
		for i in 40: await physics_frame
		cam.current = true; cam.global_position = v[0]; cam.look_at(v[1])
		for i in 6: await process_frame
		var im := root.get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(640, 360)
		out.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i(k % 3 * 640, k / 3 * 360)); k += 1
	out.save_png(OS.get_environment("OUT")); print("DONE"); quit()
