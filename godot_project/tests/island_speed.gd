extends SceneTree
## Frame times at home, in Crescent Heights, and on a drive from the city into it. Run it alone on the computer.
## godot --path godot_project --resolution 1920x1080 -s tests/island_speed.gd

func line(called: String, all: PackedFloat32Array) -> void:
	all.sort()
	var sum := 0.0
	for t in all:
		sum += t
	print("SPEED %s: mean %.1f ms, 99 of 100 under %.1f ms, longest %.1f ms, %d frames; graphics memory %d MB" % [called, sum / all.size(), all[int(all.size() * 0.99)], all[-1], all.size(), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])

func watch(seconds: float, each := Callable()) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var from := Time.get_ticks_usec()
	var last := from
	while Time.get_ticks_usec() - from < seconds * 1000000.0:
		if each.is_valid():
			each.call((Time.get_ticks_usec() - from) / 1000000.0)
		await process_frame
		var now := Time.get_ticks_usec()
		out.append((now - last) / 1000.0)
		last = now
	return out

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_island_speed.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(6.0).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	root.get_node("PrayerClock").hour = 10.0
	var p: CharacterBody3D = g.player
	p.global_position = Vector3(1, 0.1, 6)
	await create_timer(2.0).timeout
	line("home", await watch(6.0))
	# As fast as a car, along College Avenue.
	var Roads: GDScript = load("res://scripts/world/roads.gd")
	var way: Array = g.world.traffic.seven
	var track := PackedVector3Array()
	for i in 4:
		for s in range(0, int(Roads.length(way[i], way[i + 1])), 2):
			track.append(Roads.lane(way[i], way[i + 1], s))
	p.global_position = track[0]
	await create_timer(1.0).timeout
	line("driving in at 14 m/s", await watch(track.size() * 2.0 / 14.0 - 1.0, func(t: float) -> void:
		var k := minf(t * 14.0 / 2.0, track.size() - 2.0)
		p.global_position = track[int(k)].lerp(track[int(k) + 1], fposmod(k, 1.0)) + Vector3(0, 0.1, 0)))
	await create_timer(4.0).timeout
	line("Crescent Heights", await watch(6.0))
	g.hud.city.show()
	await create_timer(0.5).timeout
	line("big map open", await watch(3.0))
	quit()
