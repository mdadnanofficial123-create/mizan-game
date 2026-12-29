extends SceneTree
## What every script costs in each frame and in each step of the physics, in microseconds: each is called by hand and timed.
## <godot> --headless --path godot_project -s <this file>     Env: TRIP=600 (names slow single calls on the way)  AT=58,22  HOUR=10  MOST=22
func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://clock.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("man")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	var at := (OS.get_environment("AT") if OS.has_environment("AT") else "58,22").split(",")
	g.player.global_position = Vector3(float(at[0]), 0.1, float(at[1]))
	root.get_node("PrayerClock").hour = float(OS.get_environment("HOUR")) if OS.has_environment("HOUR") else 10.0
	await create_timer(3.0).timeout
	if OS.get_environment("BREAK") != "":  # So many stalls broken, seconds before the timing begins: BREAK=3,0.3
		var how := OS.get_environment("BREAK").split(",")
		var left := int(how[0])
		for i in g.world.frails.size():
			var f: Dictionary = g.world.frails[i]
			if left > 0 and f.get("kind", "") == "stall" and f["node"].global_position.distance_to(g.player.global_position) < 25.0:
				left -= 1
				g.city.breakage._break(i, f, g.city.breakage.hurt.get_or_add(i, {"broken": false, "taken": 0.0, "at": g.city.breakage.time, "pieces": [], "stand": null}), f["node"].global_basis.x, 14.0, f["node"].global_transform * Vector3(-1.6, 0.6, 0))
				g.city.stock.jolt(f["node"].global_transform * Vector3(0, 0.9, 0), 2.0, f["node"].global_basis.x * 6.0, 200)
		await create_timer(float(how[1])).timeout
		print("CLOCK after breaking: tumbling ", g.city.tumble.flying.size(), " pieces ", g.city.breakage.pieces.size(), " awake ", g.city.footing.awake, " cloths ", g.city.breakage.cloths.size())
	var sums := {}
	var trip := int(OS.get_environment("TRIP")) if OS.has_environment("TRIP") else 0  # So many steps on the way of soak.gd: every single call over 2 ms is named.
	var path := [Vector3(0, 0, 3), Vector3(-42, 0, 0), Vector3(-42, 0, 40), Vector3(40, 0, 40), Vector3(42, 0, -42), Vector3(126, 0, -84), Vector3(126, 0, 0)]
	for turn in maxi(40, trip):
		await physics_frame
		if trip:
			var along := float(turn) / trip * (path.size() - 1)
			g.player.global_position = path[int(along)].lerp(path[int(along) + 1], fmod(along, 1.0)) + Vector3(0, 0.3, 0)
			g.player.yaw = turn * 0.012
		for n: Node in root.find_children("*", "", true, false):
			var s: Script = n.get_script()
			if s == null:
				continue
			for kind: String in ["_physics_process", "_process"]:
				if (n.is_physics_processing() if kind == "_physics_process" else n.is_processing()) and n.can_process() and n.has_method(kind):
					var t := Time.get_ticks_usec()
					n.call(kind, 1.0 / 60.0)
					t = Time.get_ticks_usec() - t
					if trip and t > 2000:
						print("SPIKE %5.1f ms  %-18s %-16s step %d at %s" % [t / 1000.0, s.resource_path.get_file(), kind, turn, g.player.global_position.round()])
					var q: Array = sums.get_or_add([kind, s.resource_path.get_file()], [0, 0, 0])
					q[0] += t
					q[1] += 1
					q[2] = maxi(q[2], t)
	for kind: String in ["_physics_process", "_process"]:
		var keys: Array = sums.keys().filter(func(k: Array) -> bool: return k[0] == kind)
		keys.sort_custom(func(a: Array, b: Array) -> bool: return sums[a][0] > sums[b][0])
		var total := 0
		for k: Array in keys:
			total += sums[k][0]
		print("CLOCK %s: %d microseconds" % [kind, total / 40])
		for k: Array in keys.slice(0, int(OS.get_environment("MOST")) if OS.has_environment("MOST") else 16):
			print("   %-24s %6d   nodes %4d   longest %6d" % [k[1], sums[k][0] / 40, sums[k][1] / 40, sums[k][2]])
	quit()
