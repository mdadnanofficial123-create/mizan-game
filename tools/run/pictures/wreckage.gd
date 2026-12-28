extends SceneTree
## What broken things cost while they lie about: frame time and memory with 40 of them near, 40 of them far away, and all cleaned up.
## bash tools/run/pic.sh wreckage x.png     (no picture, only numbers)
var g: Node

func pace(n: int) -> String:
	for i in 40:
		await process_frame
	var all := []
	var was := Time.get_ticks_usec()
	for i in n:
		await process_frame
		var now := Time.get_ticks_usec()
		all.append((now - was) / 1000.0)
		was = now
	all.sort()
	return "%.2f ms, middle %.2f, slowest hundredth %.2f" % [all.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / n, all[n / 2], all[n * 99 / 100]]

func say(what: String) -> void:
	var ms: String = await pace(300)
	print("WRECK %-26s %s | memory %.1f MB, on the card %.1f MB, nodes %d, bodies awake %d" % [what, ms, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)])

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_wreckage_%d.json" % OS.get_process_id()
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(6.0).timeout
	g = current_scene
	g.city.director.gap = 1e9
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var b: Node = g.city.breakage
	var here := Vector3(58, 0.1, 22)
	g.player.global_position = here
	await create_timer(3.0).timeout
	await say("before, near")
	var order := range(g.world.frails.size())
	order = order.filter(func(i: int) -> bool: return is_instance_valid(g.world.frails[i]["node"]) and g.world.frails[i]["node"].is_visible_in_tree() and g.world.frails[i]["kind"] != "arm")
	order.sort_custom(func(i: int, k: int) -> bool: return b._stands(g.world.frails[i]).origin.distance_to(here) < b._stands(g.world.frails[k]).origin.distance_to(here))
	var kinds := {}
	for i: int in order.slice(0, 40):
		var f: Dictionary = g.world.frails[i]
		kinds[f["kind"]] = kinds.get(f["kind"], 0) + 1
		var s: Dictionary = b.hurt.get_or_add(i, {"at": b.time, "pieces": []})
		if not s.has("rest"):
			s["rest"] = f["node"].transform
		if not s.has("stand"):
			s["stand"] = null
		b._break(i, f, s, Vector3(0.8, 0, 0.6), 9.0, b._stands(f).origin + Vector3(0, 0.6, 0))
		await process_frame
	print("WRECK broken: ", kinds, ", farthest ", b._stands(g.world.frails[order[39]]).origin.distance_to(here), " m")
	await create_timer(14.0).timeout
	await say("40 broken, near")
	g.player.global_position = Vector3(-120, 0.1, -80)
	await create_timer(3.0).timeout
	await say("40 broken, far away")
	for i: int in b.hurt.keys():
		b.mend(i)
	await create_timer(1.5).timeout
	await say("cleaned up, far away")
	g.player.global_position = here
	await create_timer(3.0).timeout
	await say("cleaned up, near")
	quit()
