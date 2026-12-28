extends SceneTree
## What the parts of the traffic cost in one step of the physics, in microseconds. Run like clock.gd.
func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://clock2.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("man")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	var g := current_scene
	g.player.global_position = Vector3(58, 0.2, 22)
	await create_timer(3.0).timeout
	var t: Node = g.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n.get_script() and n.get_script().resource_path.ends_with("traffic.gd"))[0]
	var sum := {}
	var measure := func(k: String, f: Callable) -> Variant:
		var a := Time.get_ticks_usec()
		var r: Variant = f.call()
		sum[k] = sum.get(k, 0) + Time.get_ticks_usec() - a
		return r
	for n in 60:
		await physics_frame
		measure.call("stay_near", t._stay_near.bind(1.0 / 60.0))
		measure.call("sort_cars", t._sort_cars)
		measure.call("junctions", func() -> void:
			for j: Vector2i in t.junctions:
				if t.junctions[j]["lit"] and not t.junctions[j]["asleep"]:
					t._run_junction(j, 0.0))
		var people: Array = measure.call("watch_out", t.watch_out)
		measure.call("hulks", t.hulks)
		measure.call("sort_people", t._sort_people.bind(people))
		var here: Vector3 = g.player.global_position
		for c: Dictionary in t.cars:
			var far: float = c["node"].position.distance_to(here)
			var k := "drive close" if far < t.CLOSE else ("drive middle" if far < 110.0 else "drive far")
			sum["n " + k] = sum.get("n " + k, 0) + 1
			var near: Array = measure.call("people_near " + k, t._people_near.bind(c))
			measure.call(k, t._drive.bind(c, 0.0, near))
			var length := 50.0
			measure.call("part free_ahead " + k, t._free_ahead.bind(c, length))
			measure.call("part put " + k, t._put.bind(c))
	for k: String in sum:
		print("TRAFFIC %-34s %7.1f" % [k, sum[k] / 60.0])
	quit()
