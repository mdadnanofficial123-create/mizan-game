extends SceneTree
func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState"); gs.save_path = "user://ram.json"; gs.new_life({"gender": "boy"}); gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(3.0).timeout
	var g := current_scene; g.city.director.gap = 1e9
	for o: Dictionary in g.world.traffic.cars.duplicate(): g.world.traffic.remove_car(o)
	var Car: GDScript = load("res://scripts/world/car.gd")
	var room := Vector3(150, 0.02, 226)
	for other: String in ["car", "scooter"]:
		var node: Node3D = Car.build(other, Color("c98a2e")); node.set_meta("moves", true); g.world.add_child(node)
		node.global_position = room + Vector3(0.3, 0, 8.0); node.rotation.y = 0.6
		load("res://scripts/world/fitted.gd").around(node, "vehicle " + other)
		g.world.parked_cars.append({"node": node, "kind": other, "color": Color.RED})
		var c: CharacterBody3D = g.rides.car
		c.global_position = room; c.rotation.y = 0.0; c.reset_physics_interpolation()
		if g.rides.mode != "drive": g.rides._drive()
		await physics_frame
		c.speed = 20.0; c.last_speed = 20.0; c.state["dents"] = 0.0
		for i in 70:
			await physics_frame
			if i % 5 == 0: print(other, " ", i, " z %.2f v %.1f dents %.1f hit %s loose %s node %s" % [c.global_position.z - room.z, c.speed, c.state["dents"], c.hit_on, g.city.rollover.is_loose(node), node.global_position - room])
	quit()
