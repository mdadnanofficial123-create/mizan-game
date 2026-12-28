extends SceneTree
## The worst moments: stalls hit at speed, a shop knocked over, cars that crash, a crowd in the rain at night. How long do pictures and steps take?
## godot --path godot_project --resolution 1920x1080 --disable-vsync -s tests/lag.gd     Env: ONLY (e.g. "stalls,shop"), SHOT_DIR (pictures), LIMIT (ms, default 55)
## Ends with PASS or FAIL. Runs in real time: nothing else may run beside it (mizan_run.sh alone).

var g: Node
var TRACE := OS.has_environment("TRACE")  # A line for every picture.
var probed := {}  # Node: microseconds since the last report.
var each := 0  # The same for all loose things together.
var bad := []
var limit := 55.0
var step_at := 0
var steps_ := 0
var probe_ := 0

func _probe(delta: float) -> void:
	for n: Node in probed:
		if is_instance_valid(n):
			var t := Time.get_ticks_usec()
			n._physics_process(delta)
			probed[n] += Time.get_ticks_usec() - t
	var t := Time.get_ticks_usec()
	for b: Variant in g.world.loose:  # These have a step of their own each.
		if is_instance_valid(b) and b.is_inside_tree():
			b.set_physics_process(false)
			b._physics_process(delta)
	each += Time.get_ticks_usec() - t
	var exp := OS.get_environment("EXP")
	if "nocloth" in exp:
		for c: Variant in g.city.breakage.cloths:
			if is_instance_valid(c):
				c.queue_free()
		g.city.breakage.cloths.clear()
	for b: Variant in g.world.loose + g.city.breakage.pieces:
		if is_instance_valid(b) and exp != "":
			if "nomon" in exp: b.contact_monitor = false
			if "noccd" in exp: b.continuous_cd = false
			if "alone" in exp and b.has_meta("good"): b.collision_mask = 1
			if "hide" in exp: b.visible = false
			if "still" in exp: b.freeze = true

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_lag.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	g = current_scene
	load("res://scripts/options.gd").flags["mortal"] = false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	if OS.has_environment("LIMIT"):
		limit = float(OS.get_environment("LIMIT"))
	g.city.director.gap = 1e9
	root.get_node("PrayerClock").hour = 10.0
	for n: Node in [g.city.stock, g.city.breakage, g.city.footing, g.city.wreck, g.city.heft, g.city.lift]:
		if n.has_method("_physics_process"):
			probed[n] = 0
			n.set_physics_process(false)
	physics_frame.connect(func() -> void:
		step_at = Time.get_ticks_usec()
		steps_ += 1
		_probe(1.0 / Engine.physics_ticks_per_second)
		probe_ += Time.get_ticks_usec() - step_at)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var only := OS.get_environment("ONLY").split(",", false)
	for what: String in ["stalls", "shop", "cars", "crowd"]:
		if only.is_empty() or what in only:
			await call(what)
	print("RESULT lag: %s" % ("PASS" if bad.is_empty() else "FAIL " + ", ".join(bad)))
	quit(0 if bad.is_empty() else 1)

## Pictures for `seconds`, one line. The slowest twentieth has to stay under the limit when `judged`.
func watch(name: String, seconds: float, judged := true) -> void:
	for n: Node in probed:
		probed[n] = 0
	each = 0
	var frames := []
	var physics := 0.0
	var script := 0.0
	var steps := Engine.get_physics_frames()
	var t := 0.0
	var last := Time.get_ticks_usec()
	var awake := 0
	while t < seconds:
		steps_ = 0
		probe_ = 0
		var first_step := [0]
		var once := func() -> void:
			if first_step[0] == 0: first_step[0] = Time.get_ticks_usec()
		if TRACE: physics_frame.connect(once)
		await process_frame
		var now := Time.get_ticks_usec()
		if TRACE:  # Milliseconds: the whole picture, all steps, scripts in them, drawing on the processor and on the card.
			physics_frame.disconnect(once)
			print("   T %5.1f | steps %d %5.1f scripts %4.1f | draw cpu %4.1f setup %4.1f gpu %4.1f | moving %d pieces %d draws %d" % [(now - last) / 1000.0, steps_, (now - first_step[0]) / 1000.0 if steps_ else 0.0, probe_ / 1000.0, RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()), RenderingServer.get_frame_setup_time_cpu(), RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()), g.city.footing.awake, g.city.breakage.pieces.size(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
		frames.append((now - last) / 1000.0)
		t += (now - last) / 1e6
		last = now
		physics += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		script += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		awake = maxi(awake, int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)))
	steps = maxi(Engine.get_physics_frames() - steps, 1)
	var many := frames.size()
	frames.sort()
	var slow: float = frames[int(many * 0.95)]
	var parts := []
	for n: Node in probed:
		parts.append("%s %.1f" % [String(n.get_script().resource_path).get_file().get_basename(), probed[n] / 1000.0 / steps])
	parts.append("loose %.1f" % (each / 1000.0 / steps))
	print("%-16s %4.0f fps  mean %5.1f  slow5%% %5.1f  worst %5.1f ms | physics %5.1f process %5.1f steps %d | ms a step: %s | awake %d pieces %d loose %d cloths %d pairs %d draws %d" % [name, many / t, t * 1000.0 / many, slow, frames[-1], physics / many, script / many, steps, ", ".join(parts), awake,
		g.city.breakage.pieces.size(), g.world.loose.size(), g.city.breakage.cloths.size(), Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	if judged and slow > limit:
		bad.append("%s %.0f ms" % [name, slow])

func shot(id: String) -> void:
	if OS.has_environment("SHOT_DIR"):
		await process_frame
		root.get_texture().get_image().save_png("%s/lag_%s.png" % [OS.get_environment("SHOT_DIR"), id])

## Three stalls that stand close together, one after the other at 14 metres a second.
func stalls() -> void:
	var b: Node = g.city.breakage
	var all := []
	for i in g.world.frails.size():
		if not g.world.frails[i].is_empty() and g.world.frails[i]["kind"] == "stall":
			all.append(i)
	var where := func(i: int) -> Vector3: return b._stands(g.world.frails[i]).origin
	var best := []
	var least := INF
	for i: int in all:
		var near := all.duplicate()
		near.sort_custom(func(x: int, y: int) -> bool: return where.call(x).distance_to(where.call(i)) < where.call(y).distance_to(where.call(i)))
		if near.size() >= 3 and where.call(near[2]).distance_to(where.call(i)) < least:
			least = where.call(near[2]).distance_to(where.call(i))
			best = near.slice(0, 3)
	print("stalls %d, three within %.0f m at %s" % [all.size(), least, where.call(best[0]).round()])
	var car: CharacterBody3D = g.rides.car
	g.player.global_position = where.call(best[0]) + Vector3(0, 0.1, 7)
	await create_timer(3.0).timeout
	g.rides._drive()
	var n := 0
	for i: int in best:
		n += 1
		var at: Vector3 = where.call(i)
		var way: Vector3 = b._stands(g.world.frails[i]).basis.z.normalized()
		car.global_position = at - way * 7.0 + Vector3(0, 0.05, 0)
		car.rotation.y = atan2(way.x, way.z)
		car.slip = 0.0
		car.speed = 0.0
		car.reset_physics_interpolation()
		if n == 1:
			await watch("before", 2.0)
		await create_timer(0.3).timeout
		car.speed = 14.0
		await watch("stall %d hit" % n, 1.5)
		if not b.hurt.get(i, {}).get("broken", false):
			print("   not broken")
		await shot("stall_%d" % n)
		car.speed = 0.0
		await watch("stall %d after" % n, 3.0)
	await shot("stalls")
	await watch("lying there", 4.0)
	car.speed = 12.0
	await watch("driving through", 2.0)
	for i: int in best:
		if b.hurt.has(i):
			b.mend(i)
	g.rides._leave() if g.rides.has_method("_leave") else null

## Every shelf of the fullest shop comes down.
func shop() -> void:
	var st: Node = g.city.stock
	var full := {}
	for n: Node3D in get_nodes_in_group("stock"):
		var id: String = n.get_meta("stock")["shop"]
		if id != "" and id != "market" and n.is_inside_tree():
			(full.get_or_add(id, []) as Array).append(n)
	var ids := full.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return full[a].size() > full[b].size())
	var rows: Array = full[ids[0]]
	if g.rides.mode == "drive" and g.rides.has_method("_get_out"):
		g.rides._get_out()
	g.player.global_position = g.world.venues[ids[0]]["door"] + Vector3(0, 0.1, 0) if g.world.venues.has(ids[0]) else rows[0].global_position
	await create_timer(2.5).timeout
	await watch("shop before", 1.5)
	var many := 0
	for turn in 6:
		for n: Node3D in rows:
			if is_instance_valid(n):
				many += st.jolt(n.global_transform * (n.get_meta("stock")["box"] as AABB).get_center(), 0.7, Vector3(randf_range(-2, 2), 0.5, randf_range(-2, 2)), 6)
		await physics_frame
	print("   %s: %d of %d rows, %d goods down" % [ids[0], st.rows.size(), rows.size(), many])
	await watch("shop comes down", 2.0)
	await shot("shop")
	await watch("shop lies there", 3.0)

## A crash that throws off panels, glass and a wheel, four times in a row.
func cars() -> void:
	g.player.global_position = Vector3(4, 0.1, 40)
	await create_timer(1.5).timeout
	if g.rides.mode != "drive":
		g.rides._drive()
	var car: CharacterBody3D = g.rides.car
	car.global_position = Vector3(1.75, 0.05, 30)
	car.reset_physics_interpolation()
	await create_timer(1.0).timeout
	await watch("cars before", 1.5)
	for k in 4:
		car.hit_at = car.to_global(Vector3([0.6, -0.6, 0.8, -0.8][k], 0.6, [2.0, 2.0, -2.0, 0.0][k]))
		car.take(14.0, Vector3([0.6, -0.6, 0.8, -0.8][k], 0.6, [2.0, 2.0, -2.0, 0.0][k]))
		car.crashed.emit(14.0)
		await watch("crash %d" % (k + 1), 1.0)
	await shot("cars")
	await watch("wreck lies there", 2.0)

## Everybody close by, at night, in a storm.
func crowd() -> void:
	root.get_node("PrayerClock").hour = 21.0
	g.weather.set_to("storm", true)
	var k := 0
	for n: Node3D in g.crowd.strangers:
		n.global_position = g.player.global_position + Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * (3.0 + k * 0.35)
		k += 1
	await create_timer(3.0).timeout
	await watch("crowd %d in rain" % k, 5.0)
	await shot("crowd")
