extends Node3D
## Proof for the bigger world: real streets and plots of the plan, built with the present kit and loaded while you move.
## Open scenes/proofs/bigger_world.tscn and press F6. W A S D move, Shift is faster, the mouse looks, Q and E go down and up.
## Measure: godot --path godot_project --resolution 1280x720 res://scenes/proofs/bigger_world.tscn -- measure [pictures]    Env for pictures: SHOT_DIR, HOUR, ONLY

const Streamer := preload("res://scripts/bigger/streamer.gd")
const Kit := preload("res://scripts/world/kit.gd")
const Shape := preload("res://scripts/bigger/ribbons.gd")

var streamer: Streamer
var cam: Camera3D
var yaw := 0.0
var pitch := -0.05
var measuring := false

func _ready() -> void:
	measuring = "measure" in OS.get_cmdline_user_args()
	PrayerClock.hour = float(OS.get_environment("HOUR")) if OS.has_environment("HOUR") else 10.0
	PrayerClock.set_process(false)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	add_child(env)
	var day := preload("res://scripts/world/day_light.gd").new()
	add_child(day)
	day.setup(sun, env)
	cam = Camera3D.new()
	cam.far = 6000.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	streamer = Streamer.new()
	add_child(streamer)
	streamer.setup()
	_island()
	cam.position = Vector3(-60, 1.7, -840)
	yaw = PI
	if measuring:
		_measure()
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

## The land and the sea that goes on to the horizon, both plain for now.
func _island() -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/layout.json"))
	var coast := PackedVector2Array()
	for p: Array in layout["coast"]:
		coast.append(Vector2(p[0], p[1]))
	var v := PackedVector3Array()
	for i: int in Geometry2D.triangulate_polygon(coast):
		v.append(Vector3(coast[i].x, -0.45, coast[i].y))
	for i in range(0, v.size(), 3):
		if (v[i + 2] - v[i]).cross(v[i + 1] - v[i]).y < 0.0:
			var t := v[i + 1]
			v[i + 1] = v[i + 2]
			v[i + 2] = t
	Kit.put(self, Kit.faceted(v), Kit.lawn_mat(Color("7d9a52")))
	var sea := PlaneMesh.new()
	sea.size = Vector2(16000, 16000)
	Kit.put(self, sea, Kit.mat(Color("4f8296"), 0.12), Vector3(0, -2.5, 0))

func _input(e: InputEvent) -> void:
	if measuring:
		return
	if e is InputEventMouseMotion:
		yaw -= e.relative.x * 0.003
		pitch = clampf(pitch - e.relative.y * 0.003, -1.5, 1.5)
	elif e.is_action_pressed("ui_cancel"):
		get_tree().quit()

func _process(delta: float) -> void:
	if not measuring:
		var way := Vector3(Input.get_axis("move_left", "move_right"), 0, Input.get_axis("move_forward", "move_back"))
		way = way.rotated(Vector3.UP, yaw)
		way.y = float(Input.is_key_pressed(KEY_E)) - float(Input.is_key_pressed(KEY_Q))
		var speed := 60.0 if Input.is_action_pressed("run") else 14.0
		streamer.ahead = way * speed
		cam.position += way * speed * delta
		cam.rotation = Vector3(pitch, yaw, 0)
	streamer.at = cam.position

# --- Measuring ---------------------------------------------------------------

func _shot(name_: String, from: Vector3, to: Vector3) -> void:
	if not OS.has_environment("SHOT_DIR"):
		return
	var was := cam.transform
	cam.position = from
	cam.look_at(to)
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("SHOT_DIR"), name_])
	cam.transform = was

func _settle() -> void:
	await get_tree().process_frame
	while not streamer.ready_here():
		await get_tree().process_frame

## Along one road of streets.json after another, by name.
func _path(names: Array, from: Vector2, to: Vector2) -> PackedVector2Array:
	var r: Shape = streamer.ribbons
	var cost := {}
	var came := {}
	var start := -1
	var goal := -1
	for n: int in r.arms:
		var p := Vector2(r.nodes[n][0], r.nodes[n][1])
		if not r.arms[n].any(func(a: Dictionary) -> bool: return r.edges[a["edge"]]["name"] in names):
			continue
		if start < 0 or p.distance_to(from) < Vector2(r.nodes[start][0], r.nodes[start][1]).distance_to(from):
			start = n
		if goal < 0 or p.distance_to(to) < Vector2(r.nodes[goal][0], r.nodes[goal][1]).distance_to(to):
			goal = n
	cost[start] = 0.0
	var todo := [start]
	while todo.size() > 0:
		todo.sort_custom(func(a: int, b: int) -> bool: return cost[a] < cost[b])
		var n: int = todo.pop_front()
		for a: Dictionary in r.arms[n]:
			var e: Dictionary = r.edges[a["edge"]]
			var m := int(e["b"] if a["end"] == 0 else e["a"])
			var c: float = cost[n] + r.long(a["edge"])
			if e["name"] in names and c < float(cost.get(m, INF)):
				cost[m] = c
				came[m] = [n, a["edge"], a["end"]]
				if not m in todo:
					todo.append(m)
	var out := PackedVector2Array()
	var walk := goal
	while walk != start:
		var c: Array = came[walk]
		var line := r.curves[c[1]].duplicate()
		if c[2] == 0:
			line.reverse()
		out.append_array(line)
		walk = c[0]
	out.reverse()
	return out

func _measure() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if "pictures" in OS.get_cmdline_user_args():
		await _pictures()
		get_tree().quit()
		return
	var report := {"start_ms": streamer.start_ms, "memory_empty_mb": _mb()}
	var path := _path(["Rose Avenue", "Crescent Avenue"], Vector2(10, -1160), Vector2(1040, -778))
	cam.position = Vector3(path[0].x, 1.7, path[0].y)
	streamer.at = cam.position
	var t := Time.get_ticks_msec()
	await _settle()
	report["first_tiles_ms"] = Time.get_ticks_msec() - t
	print("first tiles after ", report["first_tiles_ms"], " ms; start ", streamer.start_ms)
	report["first_tiles"] = streamer.here.size()
	report["memory_start_mb"] = _mb()
	report["standing"] = await _frames(func(_d: float) -> bool: return true, 2.0)
	for speed: float in [30.0, 15.0]:
		var state := {"s": 0.0, "i": 0, "late": 0, "far": INF, "peak": 0.0, "tiles": 0}
		var line := path.duplicate()
		if speed == 15.0:
			line.reverse()
		var total := 0.0
		for i in line.size() - 1:
			total += line[i].distance_to(line[i + 1])
		cam.position = Vector3(line[0].x, 1.6, line[0].y)
		streamer.ahead = Vector3.ZERO
		await _settle()  # The start of a drive is not part of what is measured.
		var first := streamer.log_.size()
		var go := func(delta: float) -> bool:
			var left := speed * delta
			while left > 0.0 and state["i"] < line.size() - 1:
				var part: float = line[state["i"]].distance_to(line[state["i"] + 1])
				if state["s"] + left < part:
					state["s"] += left
					left = 0.0
				else:
					left -= part - state["s"]
					state["s"] = 0.0
					state["i"] += 1
			if state["i"] >= line.size() - 1:
				return false
			var a: Vector2 = line[state["i"]]
			var b: Vector2 = line[state["i"] + 1]
			var p := a.lerp(b, state["s"] / maxf(a.distance_to(b), 0.01))
			var way := (line[mini(state["i"] + 4, line.size() - 1)] - p).normalized()
			cam.position = Vector3(p.x, 1.6, p.y)
			yaw = lerp_angle(yaw, atan2(-way.x, -way.y), minf(1.0, delta * 3.0))
			cam.rotation = Vector3(-0.02, yaw, 0)
			streamer.at = cam.position
			streamer.ahead = Vector3(way.x, 0, way.y) * speed
			# How close did a tile come that was not there yet?
			for k: Vector2i in streamer.plots:
				if not streamer.here.has(k):
					state["far"] = minf(state["far"], streamer.gap(k, cam.position))
			state["peak"] = maxf(state["peak"], _mb())
			state["tiles"] = maxi(state["tiles"], streamer.here.size())
			return true
		var f: Dictionary = await _frames(go, 22.0)
		f.merge({"tiles_built": streamer.log_.size() - first, "closest_missing_tile_m": roundi(state["far"]), "peak_memory_mb": state["peak"], "most_tiles_at_once": state["tiles"]})
		f["metres"] = roundi(minf(total, speed * 22.0))
		report["drive_%d_m_s" % int(speed)] = f
		print("drive ", speed, " ", f)
	await _settle()
	report["memory_end_mb"] = _mb()
	report["tiles"] = _tiles()
	report["saved_tiles"] = await _saved(false)
	report["saved_tiles_without_materials"] = await _saved(true)
	print(JSON.stringify(report, "  "))
	get_tree().quit()

## The same tiles, saved once as files and read again on a second thread: is that faster than building them?
## `bare` leaves the materials out, since each file would otherwise hold its own copy of the shared textures.
func _saved(bare: bool) -> Dictionary:
	var kb := 0.0
	var ms := []
	var add := []
	var problems := 0
	for k: Vector2i in streamer.here.keys().slice(0, 5):
		var root: Node3D = streamer.here[k].duplicate(0)
		for n in root.find_children("*", "", true, false):
			n.owner = root
			if bare and n is GeometryInstance3D:
				n.material_override = null
			for m in n.get_meta_list():
				n.remove_meta(m)
		var packed := PackedScene.new()
		var path := "user://bigger_tile_%d_%d_%s.scn" % [k.x, k.y, bare]
		if packed.pack(root) != OK or ResourceSaver.save(packed, path, ResourceSaver.FLAG_COMPRESS) != OK:
			problems += 1
			root.free()
			continue
		root.free()
		kb += FileAccess.get_file_as_bytes(path).size() / 1024.0
		var got := []
		var task := WorkerThreadPool.add_task(func() -> void:
			var t := Time.get_ticks_usec()
			var scene := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REUSE) as PackedScene
			if scene == null:
				return
			got.append(scene.instantiate())
			got.append((Time.get_ticks_usec() - t) / 1000.0))
		while not WorkerThreadPool.is_task_completed(task):
			await get_tree().process_frame
		WorkerThreadPool.wait_for_task_completion(task)
		if got.is_empty():
			problems += 1
			continue
		ms.append(got[1])
		var t := Time.get_ticks_usec()
		add_child(got[0])
		add.append((Time.get_ticks_usec() - t) / 1000.0)
		got[0].free()
		DirAccess.remove_absolute(path)
	return {"ms_each": ms, "main_thread_ms_if_added_at_once": add, "kb_average": roundi(kb / maxi(1, ms.size())), "problems": problems}

func _mb() -> float:
	return snappedf(OS.get_static_memory_usage() / 1048576.0, 0.1)

func _tiles() -> Dictionary:
	var ms: Array = streamer.log_.map(func(l: Dictionary) -> float: return l["ms"])
	ms.sort()
	var parts := {}
	var houses := 0
	for l: Dictionary in streamer.log_:
		houses += l["houses"]
		for k: String in l["spent"]:
			parts[k] = float(parts.get(k, 0.0)) + float(l["spent"][k]) / streamer.log_.size()
	var sum: float = ms.reduce(func(a: float, b: float) -> float: return a + b, 0.0)
	return {"built": ms.size(), "middle_ms": roundi(ms[ms.size() / 2]), "slowest_ms": roundi(ms[-1]), "ms_per_house": roundi(sum / houses), "average_parts_ms": parts, "video_mb": roundi(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)}

## Runs `each` in every frame for a while and gives the times of the frames.
func _frames(each: Callable, most: float) -> Dictionary:
	var times: Array[float] = []
	var last := Time.get_ticks_usec()
	var begin := last
	while true:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var d := (now - last) / 1000000.0
		last = now
		times.append(d * 1000.0)
		if (now - begin) / 1000000.0 > most or not each.call(d):
			break
	times.remove_at(0)
	times.sort()
	var sum: float = times.reduce(func(a: float, b: float) -> float: return a + b, 0.0)
	return {"frames": times.size(), "fps": roundi(1000.0 * times.size() / sum), "slowest_1_percent_ms": snappedf(times[int(times.size() * 0.99)], 0.1), "slowest_frame_ms": snappedf(times[-1], 0.1), "frames_over_33_ms": times.filter(func(t: float) -> bool: return t > 33.0).size()}

const VIEWS := {"suburb": [Vector3(-52, 1.7, -720), Vector3(-44, 2.5, -800)], "junction": [Vector3(-85, 14, -625), Vector3(-50, 0, -680)], "avenue": [Vector3(120, 1.7, -684), Vector3(300, 6, -702)], "street": [Vector3(20, 1.7, -565), Vector3(75, 3, -540)], "above": [Vector3(-160, 70, -520), Vector3(120, 0, -680)], "bay": [Vector3(300, 60, -600), Vector3(830, 40, -430)], "island": [Vector3(-900, 420, 900), Vector3(500, 0, -500)]}

func _pictures() -> void:
	streamer.ahead = Vector3.ZERO
	for id: String in VIEWS:
		if OS.has_environment("ONLY") and not id in OS.get_environment("ONLY").split(" "):
			continue
		cam.position = VIEWS[id][0]
		cam.look_at(VIEWS[id][1])
		await _settle()
		await _shot("big_" + id, VIEWS[id][0], VIEWS[id][1])
