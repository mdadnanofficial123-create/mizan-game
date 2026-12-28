extends SceneTree
## A lamp post from close by, as it is, without shadows on it, and with other settings of the shadow: which one makes the streaks.
func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_post_%d.json" % OS.get_process_id()
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.5).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	g.hud.visible = false
	g.player.visible = false
	root.get_node("PrayerClock").running = false
	root.get_node("PrayerClock").hour = 10.0
	var cam := Camera3D.new()
	g.add_child(cam)
	cam.fov = 40
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var sun: DirectionalLight3D = null
	for l: DirectionalLight3D in root.find_children("*", "DirectionalLight3D", true, false):
		if l.shadow_enabled and l.visible:
			sun = l
	print("SUN bias %.3f normal %.3f blur %.2f size %.2f far %.1f splits %.3f %.3f %.3f pancake %.1f" % [sun.shadow_bias, sun.shadow_normal_bias, sun.shadow_blur, sun.light_angular_distance, sun.directional_shadow_max_distance, sun.directional_shadow_split_1, sun.directional_shadow_split_2, sun.directional_shadow_split_3, sun.directional_shadow_pancake_size])
	var eye := Vector3(-88.4, 1.3, -194.0)
	g.player.global_position = eye + Vector3(0, 0.3, 0)
	await create_timer(2.5).timeout
	var near: Vector3 = Vector3.INF
	for l: Node3D in get_nodes_in_group("lantern"):
		if l.global_position.y > 3.0 and Vector2(l.global_position.x + 90, l.global_position.z + 196).length() < Vector2(near.x + 90, near.z + 196).length():
			near = l.global_position
	print("SUN lamp at ", near)
	var foot := Vector3(near.x, 0.7, near.z)
	for f: Dictionary in g.world.frails:
		if f.get("kind") == "lamp" and (f["node"] as Node3D).global_position.distance_to(near) < 6.5:
			foot = (f["node"] as Node3D).global_position + Vector3(0, 0.7, 0)
	cam.current = true
	cam.global_position = foot + Vector3(1.9, 0.6, 1.4)
	cam.look_at(foot)
	var out := Image.create(5 * 380, 760, false, Image.FORMAT_RGB8)
	var was := [sun.shadow_bias, sun.shadow_normal_bias]
	for k in 5:
		sun.shadow_enabled = k != 1
		sun.shadow_bias = was[0] if k != 3 else was[0] * 3.0
		sun.shadow_normal_bias = was[1] * [1.0, 1.0, 2.0, 1.0, 4.0][k]
		for i in 20:
			await process_frame
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im = im.get_region(Rect2i(im.get_width() / 2 - im.get_height() / 4, 0, im.get_height() / 2, im.get_height()))
		im.resize(380, 760, Image.INTERPOLATE_LANCZOS)
		out.blit_rect(im, Rect2i(0, 0, 380, 760), Vector2i(k * 380, 0))
	out.save_png(OS.get_environment("OUT"))
	quit()
