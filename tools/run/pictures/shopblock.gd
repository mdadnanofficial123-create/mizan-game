extends SceneTree
## What solid things stand in the way before and behind the shop fronts. Prints them.
func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://pic_block.json"
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	var g: Node3D = current_scene
	root.get_node("PrayerClock").running = false
	root.get_node("PrayerClock").hour = 12.0
	for id: String in g.world.shop_doors:
		var d: Node3D = g.world.shop_doors[id]
		g.player.global_position = d.to_global(Vector3(3, 0.1, 6))
		await create_timer(0.5).timeout
		for z: float in [2.4, 1.9, 1.4, 0.9, -0.9, -1.4, -1.9]:
			var q := PhysicsShapeQueryParameters3D.new()
			var c := CapsuleShape3D.new()
			c.radius = 0.28
			c.height = 1.5
			q.shape = c
			q.transform = Transform3D(Basis(), d.to_global(Vector3(0, 1.0, z)))
			for h: Dictionary in g.get_world_3d().direct_space_state.intersect_shape(q, 4):
				var n: Node3D = h["collider"]
				if n != g.player and not n.has_meta("door"):
					print("BLOCK %s z %.1f: %s %s at %s" % [id, z, n.get_path(), n.get_meta_list(), d.to_local(n.global_position).snapped(Vector3.ONE * 0.01)])
	quit()
