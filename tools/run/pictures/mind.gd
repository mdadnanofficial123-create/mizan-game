extends SceneTree
var thrown: Node3D
func follow(g: Node, c: Dictionary, seconds: float) -> void:
	while thrown == null:
		await physics_frame
		for n: Node3D in g.crowd.strangers:
			if n.has_meta("down"): thrown = n
	var was := thrown.global_position; var t := 0.0; var next := 0.0; var seen := true
	while t < seconds:
		await physics_frame
		t += 1.0 / 60.0
		if thrown.global_position.distance_to(was) > 0.35: print("SAY t ", snappedf(t, 0.1), " JUMP ", was, " to ", thrown.global_position, " busy ", thrown.busy, " ", thrown.anim.current_animation)
		if thrown.visible != seen: print("SAY t ", snappedf(t, 0.1), " visible ", thrown.visible, " far ", snappedf(thrown.global_position.distance_to(g.player.global_position), 0.1), " watched ", g.crowd.watched(thrown.global_position))
		seen = thrown.visible; was = thrown.global_position
		if t > next:
			next += 2.0
			print("SAY t ", snappedf(t, 0.1), " at ", thrown.global_position.snapped(Vector3(0.1, 0.1, 0.1)), " far ", snappedf(thrown.global_position.distance_to(g.player.global_position), 0.1), " ", thrown.anim.current_animation, " busy ", thrown.busy, " down ", thrown.has_meta("down"), " does ", g.city.mind.doing(thrown), " vis ", thrown.visible, " model ", snappedf((thrown.alive.sk.global_position as Vector3).distance_to(thrown.global_position), 0.01))
## How people take what they see. SCENE=crash (the other driver gets out, looks, has a word, gets in), "door" (pulled out, and after the car),
## or "seen" (a blow in the street, and what those around do: DOES=call|scold|help|look, or left to them).
## OUT=<picture.png>  EVERY=1.0 (seconds)  FROM=0  DOES=  DIST=6
func _initialize() -> void:
	await process_frame
	var env := func(k: String, other: String) -> String: return OS.get_environment(k) if OS.has_environment(k) else other
	var gs := root.get_node("GameState"); gs.save_path = "user://mind.json"; gs.new_life({"gender": "boy"}); gs.start_exploring("man")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(5.0).timeout
	var g := current_scene; g.city.director.gap = 1e9; g.hud.visible = false
	root.get_node("PrayerClock").hour = 11.0
	var p: CharacterBody3D = g.player; var m: Node = g.city.mind; var t: Node3D = g.world.traffic
	var scene: String = env.call("SCENE", "crash")
	var cam := Camera3D.new(); g.add_child(cam); cam.fov = 45; cam.far = 600
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var Roads: GDScript = load("res://scripts/world/roads.gd")
	var e := []; var long := 0.0
	for k: Array in Roads.edges():
		if Roads.open(k[0], k[1]) and not Roads.bridge(k[0], k[1]) and Roads.length(k[0], k[1]) > long and Roads.at(k[0]).length() < 260.0:
			long = Roads.length(k[0], k[1]); e = k
	var look := Vector3.ZERO; var eye := Vector3.ZERO
	var dist := float(env.call("DIST", "6"))
	m.always = env.call("DOES", "")
	if scene in ["crash", "door"]:
		for c: Dictionary in t.cars.duplicate():
			if c["a"] == e[0] and c["b"] == e[1]: t.remove_car(c)
		var d: Vector3 = Roads.heading(e[0], e[1], long * 0.4)
		var car: CharacterBody3D = g.rides.car
		var c: Dictionary = t.add_car(env.call("KIND", "car"), Color("7a2f34"), e[0], e[1], long * 0.4 + 7.5)
		c["dwell"] = 9.0; c["v"] = 0.0
		var n: Node3D = c["node"]
		if scene == "crash":
			m.always = "look"
			if car.state.is_empty(): car.state = g.city.garage.new_state("hatch", "33506e", true)
			car.global_position = Roads.lane(e[0], e[1], long * 0.4) + Vector3(0, 0.02, 0); car.rotation.y = atan2(d.x, d.z); car.reset_physics_interpolation()
			p.global_position = car.global_position; g.rides._drive()
			await create_timer(1.5).timeout
			car.hit_at = n.to_global(Vector3(0.2, 0.6, -2.1))
			g.city.wreck.dent(n, c, Vector3(0.2, 0.6, -2.1), 6.0, c["kind"])
			look = n.to_global(Vector3(0.6, 0.8, -1.5)); eye = n.to_global(Vector3(dist, 1.9, -3.0))
			m.crashed(c, 5.0)
		else:
			var th: Node = g.city.theft
			p.global_position = th.door({"node": n, "kind": c["kind"]}) + n.global_basis.x * 0.5
			await create_timer(1.0).timeout
			c["dwell"] = 30.0; c["v"] = 0.0
			m.driver_does = "out"; g.city.nerve.always = env.call("HOW", "fight")
			th.near = {"car": c, "node": n, "kind": c["kind"]}
			look = n.to_global(Vector3(1.0, 0.8, 0)); eye = n.to_global(Vector3(dist, 1.9, 3.5))
			g._guard(th.take_vehicle)
			if env.call("LEAVE", "") != "":  # The player drives off, and one looks where the driver goes.
				follow(g, c, float(env.call("LEAVE", "40")))
	else:
		p.global_position = Vector3(-60, 0.1, 57)
		var folk: Array = g.crowd.strangers.filter(func(o: Node3D) -> bool: return not o.has_meta("post") and not o.busy and not g.actions.is_child(o) and str(o.model.get_meta("kind")) != "elder").slice(0, 7)
		for i in folk.size():
			var o: Node3D = folk[i]
			o.visible = true; o.crossing = null; o.waiting = null; o.route = []
			o.global_position = Vector3(-60, 0.02, 58.2) if i == 0 else Vector3(-60, 0.02, 57) + Vector3(5.0 + i % 3, 0, 0).rotated(Vector3.UP, -0.2 - i * 0.55)
			o.settle_down(); o.rotation.y = atan2(-60 - o.global_position.x, 57 - o.global_position.z)
		look = Vector3(-60, 0.9, 59); eye = Vector3(-60, 3.0, 57 - dist)
		await create_timer(0.6).timeout
		g.city.nerve.always = "run"
		g.fight._landed(folk[0], "strike")
	var out := Image.create(1920, 1440, false, Image.FORMAT_RGB8)
	await create_timer(float(env.call("FROM", "0")) + 0.01).timeout
	var was := Vector3.INF
	for k in 12:
		if scene == "door" and k > 5 and g.rides.mode == "drive": look = g.rides.car.global_position + Vector3(0, 0.8, 0)
		var who: Variant = m.scene.get("n") if not m.scene.is_empty() else null
		if env.call("DRIVE", "") == "": cam.global_position = eye; cam.look_at(look); cam.current = true
		await process_frame; await process_frame
		var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(640, 360, Image.INTERPOLATE_LANCZOS)
		out.blit_rect(im.get_region(Rect2i(80, 0, 480, 360)), Rect2i(0, 0, 480, 360), Vector2i(k % 4 * 480, k / 4 * 360))
		print("SAY ", k, " ", who.anim.current_animation if who else "-", " popup ", g.popup.visible, " acts ", m.acts.map(func(a: Dictionary) -> String: return a["do"] + "/" + a["stage"]))
		var s := 0.0
		while s < float(env.call("EVERY", "1.0")):
			await physics_frame
			s += 1.0 / 60.0
			if g.rides.mode == "drive": g.rides.car.speed = float(env.call("DRIVE", "0")) if g.rides.car.global_position.distance_to(thrown.global_position if thrown else Vector3.ZERO) < 70.0 or thrown == null else 0.0
			if env.call("DRIVE", "") != "" and thrown:  # Looking back out of the car.
				cam.fov = 30 if thrown.global_position.distance_to(cam.global_position) < 20.0 else 12
				cam.global_position = g.rides.car.global_position + Vector3(0, 2.6, 0); cam.look_at(thrown.global_position + Vector3(0, 0.9, 0)); cam.current = true
			if g.popup.visible and s > 0.4: g.popup.choose(1)
			var w: Variant = m.scene.get("n") if not m.scene.is_empty() else null
			if w and is_instance_valid(w):
				var at: Vector3 = w.alive.sk.global_transform * w.alive.sk.get_bone_global_pose(w.alive.sk.find_bone("hips")).origin
				if was != Vector3.INF and at.distance_to(was) > 0.1: print("SAY hop ", snappedf(at.distance_to(was), 0.01), " in ", w.anim.current_animation, " ", snappedf(w.anim.current_animation_position, 0.01), " y ", snappedf(at.y - was.y, 0.01))
				was = at
	out.save_png(OS.get_environment("OUT")); print("SAY done"); quit()
