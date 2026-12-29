extends SceneTree
## Measures smoothness over a long trip through the open city, in a real window.
## godot --path godot_project --resolution 1920x1080 -s tests/soak.gd       Env: SOAK_SECONDS  WHY=1 (names the system behind each stutter)

var last := 0
var rows := []

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_soak.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(3.0).timeout
	var g: Node = current_scene
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	physics_frame.connect(_mark.bind("steps_of_physics"))
	for n: Node in (root.find_children("*", "", true, false) if OS.has_environment("WHY") else []):  # The systems, each with a mark right behind it.
		if n.get_script() and n.has_method("_physics_process") and (n.get_parent() in [g, g.city, g.world]):
			var m := Node.new()
			m.set_script(_marker())
			m.set("call", _slow.bind(n.get_script().resource_path.get_file()))
			n.add_sibling(m)
			var b := Node.new()
			b.set_script(_marker())
			b.set("call", _slow.bind("before " + n.get_script().resource_path.get_file() + " " + String(n.name)))
			n.get_parent().add_child(b)
			n.get_parent().move_child(b, n.get_index())
	last_mark = Node.new()
	last_mark.set_script(_marker())
	last_mark.set("call", _mark.bind("engine_step"))
	last_mark.process_physics_priority = 100000
	root.add_child(last_mark)
	process_frame.connect(_mark.bind("scripts"))
	RenderingServer.frame_pre_draw.connect(_mark.bind("drawing"))
	RenderingServer.frame_post_draw.connect(_mark.bind("rest"))
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var path := [Vector3(0, 0, 3), Vector3(-42, 0, 0), Vector3(-42, 0, 40), Vector3(40, 0, 40), Vector3(42, 0, -42), Vector3(126, 0, -84), Vector3(126, 0, 0), Vector3(84, 0, 84), Vector3(126, 0, 160), Vector3(60, 0, 180), Vector3(-90, 0, 180), Vector3(-126, 0, 84), Vector3(-126, 0, -84), Vector3(-44, 0, -110), Vector3(0, 0, 3)]
	var seconds := float(OS.get_environment("SOAK_SECONDS")) if OS.has_environment("SOAK_SECONDS") else 56.0
	var p: CharacterBody3D = g.player
	var clock := root.get_node("PrayerClock")
	var t := 0.0
	last = Time.get_ticks_usec()
	var frames := []
	var part := 0
	var legs: int = path.size() - 1
	while t < seconds:
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		t += ms / 1000.0
		frames.append(ms)
		var along := t / seconds * legs
		var k := mini(int(along), legs - 1)
		p.global_position = path[k].lerp(path[k + 1], along - k) + Vector3(0, 0.3, 0)
		p.yaw = t * 0.7
		_parts = _sums
		_sums = {}
		if ms > 25.0:
			print("HITCH %.0f ms at %.1f s, %s, hour %.2f%s" % [ms, t, p.global_position.round(), clock.hour, _why(g)])
		if int(along) != part or t >= seconds:
			part = int(along)
			frames.sort()
			print("%5.1f s  %3.0f fps  slowest1%% %5.1f ms  script %4.1f physics %4.1f  nodes %d  draws %d  tris %dk  bodies %d  mem %d MB  video %d MB  %s" % [t, 1000.0 * frames.size() / frames.reduce(func(a: float, b: float) -> float: return a + b, 0.0), frames[int(frames.size() * 0.99)], Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0, Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, p.global_position.round()])
			frames = []
			if part == 4:
				g.weather.set_to("storm")
			if part == 8:
				clock.hour = 20.5
	for l: Dictionary in g.world.island.log_ if g.world.get("island") else []:
		print("TILE %s houses %d, %.0f ms %s pieces %d" % [l["key"], l["houses"], l["ms"], l["spent"], l["pieces"]])
	quit()

var _before := 0
var _last_who := ""

func _slow(who: String) -> void:
	var now := Time.get_ticks_usec()
	if now - maxi(_before, _since) > 4000:
		(_sums.get_or_add("slow", []) as Array).append("%s (after %s) %.1f" % [who, _last_who, (now - maxi(_before, _since)) / 1000.0])
	_before = now
	_last_who = who

var last_mark: Node

func _marker() -> GDScript:
	var s := GDScript.new()
	s.source_code = "extends Node\nvar call: Callable\nfunc _physics_process(_d: float) -> void:\n\tcall.call()\n"
	s.reload()
	return s

var _was := {}
var _sums := {}
var _parts := {}
var _part := "rest"
var _since := 0

## Splits each picture into physics, scripts, drawing and the rest (which holds the first step of the physics).
func _mark(part: String) -> void:
	var now := Time.get_ticks_usec()
	if _part == "steps_of_physics":
		(_sums.get_or_add("each", []) as Array).append(snappedf((now - _since) / 1000.0, 0.1))
	_sums[_part] = float(_sums.get(_part, 0.0)) + (now - _since) / 1000.0
	_since = now
	_part = part

## What went on in this picture: milliseconds of scripts, physics, drawing on the processor and on the card, how many steps of the
## physics, new pipelines, and what the island was doing.
func _why(g: Node) -> String:
	var out := " %s | script %.0f physics %.0f" % [_parts, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0]
	var view := root.get_viewport_rid()
	out += " draw %.0f setup %.0f card %.0f" % [RenderingServer.viewport_get_measured_render_time_cpu(view), RenderingServer.get_frame_setup_time_cpu(), RenderingServer.viewport_get_measured_render_time_gpu(view)]
	var now := {"steps": Engine.get_physics_frames(), "frame": Engine.get_process_frames(), "nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))}
	now["pipelines"] = 0
	for m: int in [Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]:
		now["pipelines"] += int(Performance.get_monitor(m))
	for k: String in now:
		out += " %s +%d" % [k, now[k] - int(_was.get(k, now[k]))]
	_was = now
	var i: Node = g.world.get("island")
	if i:
		out += " | building %s after %s coming %d turning %d going %d" % [i.work >= 0, i.Tile.done, i.coming.get_child_count() if i.coming else -1, i.turning.size(), i.going.size()]
	return out
