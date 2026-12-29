extends SceneTree
## How vehicles come to lie after they went over, all kinds and many throws, without a picture. Env: KINDS, ROUNDS.
## HALF: neither on the wheels (under 37 degrees) nor on a side or the roof (over 63), and what it leans on.
func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_settles_%d.json" % OS.get_process_id()
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	root.get_node("PrayerClock").running = false
	for o: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(o)
	seed(7)
	g.city.rollover.rng.seed = 7
	g.player.global_position = Vector3(5, 0.2, 100)
	var own: Node = g.rides.fleet[0]
	var sum := {}
	for kind: String in OS.get_environment("KINDS").split(","):
		sum[kind] = [0, 0, 0]
		for r in int(OS.get_environment("ROUNDS")):
			var all := []
			for i in 5:
				var c: CharacterBody3D = g.rides.new_car(g.city.garage.new_state(kind, "4f7a8c", true))
				c.global_position = Vector3([1.75, -1.75, 4.0][randi() % 3], 0.02, 40.0 + i * 24.0)
				c.rotation.y = randf() * TAU
				all.append(c)
			await create_timer(0.4).timeout
			var told := []
			for c: CharacterBody3D in all:
				var side := signf(randf() - 0.5)
				var tip := randf_range(0.0, 0.9)
				var v := Vector3(randf_range(-7, 7), 0, randf_range(-7, 7))
				var w: Vector3 = c.basis.z * side * randf_range(0.2, 3.5)
				c.hull.transform = Transform3D(Basis(Vector3.BACK, side * tip), c.tipped(side * tip))
				told.append([side * tip, v, w])
				g.city.rollover.let_go(c, c.spec["model"], {}, v, w)
			var long := 0.0
			while all.any(func(c: Node) -> bool: return is_instance_valid(c.tumbling)) and long < 14.0:
				await physics_frame
				long += 1.0 / 60.0
			await create_timer(0.1).timeout
			for i in all.size():
				var c: CharacterBody3D = all[i]
				var up := rad_to_deg(c.hull.global_basis.y.angle_to(Vector3.UP))
				var k := 0 if up < 37.0 else 2 if up > 63.0 else 1
				sum[kind][k] += 1
				if k == 1:
					var q := PhysicsShapeQueryParameters3D.new()
					var on := {}
					for hull: Shape3D in load("res://scripts/world/car.gd").hulls(c.spec["model"]):
						q.shape = hull
						q.transform = c.hull.global_transform.orthonormalized()
						q.margin = 0.06
						q.exclude = [c.get_rid()]
						for h: Dictionary in root.world_3d.direct_space_state.intersect_shape(q, 8):
							on[h["collider"].name] = 1
					print("HALF %s %.0f deg after %.1f s on %s at %s" % [kind, up, long, on.keys(), c.global_position.snapped(Vector3.ONE * 0.1)])
				g.rides.fleet.erase(c)
				g.rides.car = own
				c.queue_free()
			await physics_frame
		print("SUM %s wheels %d half %d down %d" % [kind, sum[kind][0], sum[kind][1], sum[kind][2]])
	quit()
