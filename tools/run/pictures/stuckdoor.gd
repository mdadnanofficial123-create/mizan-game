extends SceneTree
## One shop: runs in and walks out, prints where the player and the leaf are. Env: ID
func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://pic_stuck.json"
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	var g: Node3D = current_scene
	g.city.director.gap = 1e9
	var c := root.get_node("PrayerClock")
	c.running = false
	c.hour = 12.0
	var d: Node3D = g.world.shop_doors[OS.get_environment("ID")]
	var p: CharacterBody3D = g.player
	p.global_position = d.to_global(Vector3(0, 0.1, 1.9))
	await create_timer(0.4).timeout
	p.yaw = d.global_rotation.y
	Input.action_press("move_forward")
	if OS.get_environment("RUN") != "":
		Input.action_press("run")
	for i in 40:
		await create_timer(0.1).timeout
		var l := d.to_local(p.global_position)
		if l.z < -0.8 and i < 25:
			p.yaw = d.global_rotation.y + PI
		if i >= 6 and absf(angle_difference(p.yaw, d.global_rotation.y)) > 1.0:
			var to := d.to_global(Vector3(0, 0, l.z + 0.6)) - p.global_position
			p.yaw = atan2(-to.x, -to.z)
		var hit := []
		for k in p.get_slide_collision_count():
			var o: Node3D = p.get_slide_collision(k).get_collider()
			hit.append([d.to_local(o.global_position).snapped(Vector3.ONE * 0.01), o.has_meta("door"), p.get_slide_collision(k).get_normal().snapped(Vector3.ONE * 0.1)])
		print("AT %s leaf %.2f goal %.2f side %.0f %s" % [l.snapped(Vector3.ONE * 0.01), d.leaves[0].rotation.y, d.leaves[0].goal, d.side, hit])
	quit()
