extends SceneTree
## Finds what a frame is spent on: switches each part of the game off in turn and measures the difference.
## godot --path godot_project --resolution 1920x1080 -s tests/cost.gd      Env: COST_AT "x,z"

func measure(n: int) -> float:
	for i in 12:
		await process_frame
	var from := Time.get_ticks_usec()
	for i in n:
		await process_frame
	return (Time.get_ticks_usec() - from) / 1000.0 / n

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_cost.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(3.0).timeout
	var g: Node = current_scene
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	root.get_node("PrayerClock").hour = 10.0
	var at := OS.get_environment("COST_AT").split(",") if OS.has_environment("COST_AT") else PackedStringArray(["-42", "3"])
	g.player.global_position = Vector3(float(at[0]), 0.1, float(at[1]))
	await create_timer(1.0).timeout
	var groups := {}
	for n: Node in g.get_children():
		if n.is_processing() or n.is_physics_processing() or n.get_child_count() > 0 or n is CanvasLayer:
			var s: String = n.get_script().resource_path.get_file() if n.get_script() else n.get_class()
			if not groups.has(s):
				groups[s] = []
			groups[s].append(n)
	for n: Node in g.hud.get_children():
		if n.get_script():
			groups["hud/" + n.get_script().resource_path.get_file()] = [n]
	var base := await measure(300)
	var out := []
	for s: String in groups:
		var list: Array = groups[s]
		var before := await measure(70)
		for n: Node in list:
			n.process_mode = Node.PROCESS_MODE_DISABLED
		var still := await measure(70)
		for n: Node in list:
			n.process_mode = Node.PROCESS_MODE_INHERIT
			if "visible" in n:
				n.set_meta("v", n.visible)
				n.visible = false
		var hidden := await measure(70)
		for n: Node in list:
			if n.has_meta("v"):
				n.visible = n.get_meta("v")
		var after := await measure(70)
		out.append([(before + after) / 2.0 - still, (before + after) / 2.0 - hidden, s, list.size()])
	out.sort_custom(func(a: Array, b: Array) -> bool: return maxf(a[0], a[1]) > maxf(b[0], b[1]))
	print("COST base %.2f ms" % base)
	for o: Array in out.slice(0, 22):
		print("COST scripts %6.2f ms   drawing %6.2f ms   %s x%d" % o)
	paused = true
	print("COST all scripts paused: %.2f ms" % await measure(120))
	g.world.visible = false
	print("COST and world hidden: %.2f ms" % await measure(120))
	quit()
