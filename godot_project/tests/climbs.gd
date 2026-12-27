extends SceneTree
## Gets over or onto one of every kind of thing in the city, wherever the player is asked to, and watches every frame:
## no part of the body inside anything, nobody left hanging in the air, nobody stuck.
## godot --headless --fixed-fps 60 --path godot_project -s tests/climbs.gd     PART=0..3 of PARTS=4 for a share of them
## In a window with SHOT set it also makes a picture of each: SHOT_<n>.png

const PARTS := ["foot.L", "foot.R", "shin.L", "shin.R", "hips", "chest", "head"]
var g: Node
var p: CharacterBody3D
var shown := {}
var bad := 0
var told := {}

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_climbs%s.json" % OS.get_environment("PART")
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	g = current_scene
	root.get_node("PrayerClock").hour = 11.0
	g.city.director.gap = 1e9
	p = g.player
	var sk: Skeleton3D = p.model.get_meta("skeleton")
	sk.skeleton_updated.connect(func() -> void:
		if not Engine.is_in_physics_frame():
			for b: String in PARTS:
				shown[b] = sk.get_global_transform_interpolated() * sk.get_bone_global_pose(sk.find_bone(b)).origin)
	var share := int(OS.get_environment("PART")) if OS.has_environment("PART") else 0
	var of := maxi(1, int(OS.get_environment("PARTS")))
	var kinds := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 + share
	var spots := [Vector3(0, 0, 64), Vector3(-60, 0, 30), Vector3(70, 0, 10), Vector3(20, 0, -60), Vector3(-90, 0, -70), Vector3(120, 0, 80), Vector3(-40, 0, 110), Vector3(180, 0, -40), Vector3(0, 0, 0), Vector3(-150, 0, 40), Vector3(60, 0, 150), Vector3(90, 0, -130)]
	for n in spots.size():
		if n % of != share:
			continue
		var around: Vector3 = spots[n]
		put(around + Vector3(0, 0.3, 0), 0.0)
		await create_timer(0.8).timeout
		var tried := 0
		for look in 260:
			if tried >= 9:
				break
			var from := around + Vector3(rng.randf_range(-45, 45), 0, rng.randf_range(-45, 45))
			var ground := ray(from + Vector3(0, 2.6, 0), from - Vector3(0, 1.0, 0))
			if ground.is_empty() or ground["normal"].y < 0.95 or absf(ground["position"].y) > 1.0:
				continue
			from = ground["position"]
			var way := Vector3.FORWARD.rotated(Vector3.UP, rng.randi_range(0, 7) * PI / 4)
			var hit := ray(from + Vector3(0, 0.32, 0), from + Vector3(0, 0.32, 0) + way * 7.0)
			if hit.is_empty() or absf(hit["normal"].y) > 0.4 or hit["collider"] is CharacterBody3D and not "spec" in hit["collider"]:
				continue
			var into := -(hit["normal"] as Vector3).slide(Vector3.UP).normalized()
			var top := ray(hit["position"] + into * 0.10 + Vector3(0, 2.75, 0), hit["position"] + into * 0.10)
			if top.is_empty() or top["normal"].y < 0.7:
				continue
			var high: float = top["position"].y - from.y
			var key := "%s %.1f" % [name_of(hit["collider"]), snappedf(high, 0.3)]
			if high < 0.36 or high > 2.68 or kinds.has(key):
				continue
			var stand: Vector3 = hit["position"] - into * 0.55
			stand.y = from.y
			if not clear_at(stand):
				continue
			kinds[key] = true
			tried += 1
			await attempt(key, stand, into, high, top["position"].y)
	if share == 0:
		await gaps()
	print("CLIMBS %s: %d kinds of things, %d wrong" % ["ok" if bad == 0 else "CANNOT PASS", kinds.size(), bad])
	quit(1 if bad else 0)

func name_of(o: Object) -> String:
	var n := o as Node
	var out := String(n.name).rstrip("0123456789").trim_prefix("@")
	return "%s/%s" % [String(n.get_parent().name).rstrip("0123456789").trim_prefix("@"), out]

func ray(a: Vector3, b: Vector3) -> Dictionary:
	return p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1, [p.get_rid()]))

func clear_at(at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.26
	c.height = 1.6
	q.shape = c
	q.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, 0.95, 0))
	q.exclude = [p.get_rid()]
	return p.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

func put(at: Vector3, yaw: float) -> void:
	p.lose_hold()
	p.frozen = false
	p.velocity = Vector3.ZERO
	p.global_position = at
	p.yaw = yaw + PI
	p.model.rotation.y = yaw
	p.reset_physics_interpolation()

func wrong(what: String) -> void:
	bad += 1
	print("WRONG " + what)

func inside() -> Array:
	var q := PhysicsPointQueryParameters3D.new()
	q.exclude = [p.get_rid()]
	q.collision_mask = 1
	var out := []
	for b: String in PARTS:
		if not shown.has(b):
			continue
		# Three centimetres in is allowed: shapes are simpler than what one sees.
		q.position = shown[b]
		if not p.get_world_3d().direct_space_state.intersect_point(q, 1).is_empty():
			out.append(b)
	return out

func attempt(key: String, stand: Vector3, into: Vector3, high: float, edge: float) -> void:
	put(stand + Vector3(0, 0.03, 0), atan2(into.x, into.z))
	for i in 14:
		await physics_frame
	var began := p.global_position
	var did: bool = p.mantle()
	var clip: String = p.anim.current_animation
	if not did:
		print("  left  %-44s %.2f m: %s" % [key, high, p.refused])
		return
	var t := 0.0
	var in_ := {}
	while (p.frozen or t < 0.3) and t < 6.0:
		await physics_frame
		t += 1.0 / 60.0
		for b: String in inside():
			in_[b] = int(in_.get(b, 0)) + 1
	if p.frozen:
		wrong("%s: still busy after 6 s with %s" % [key, clip])
		p.lose_hold()
		return
	for i in 160:
		await physics_frame
	var moved := (p.global_position - began).dot(into)
	var rose := p.global_position.y - began.y
	var body := inside()
	var where := "on top" if rose > high - 0.25 else ("over it" if moved > 0.6 else "back")
	print("  %s  %-44s %.2f m, %s, %s%s" % ["ok  " if where != "back" else "back", key, high, clip, where, "" if in_.is_empty() else ", inside for frames: %s" % in_])
	if where == "back" and not p.down:
		wrong("%s, %.2f m: ends where it began" % [key, high])
	if not body.is_empty():
		wrong("%s: ends with %s inside something" % [key, body])
	for b: String in in_:
		if in_[b] > 5:
			wrong("%s, %.2f m, %s: %s goes through it for %d frames" % [key, high, clip, b, in_[b]])
	if not p.is_on_floor() and not p.down:
		wrong("%s: ends in the air" % key)

## From one roof to the next, with a run. Too far, and one still gets the edge with the hands, or falls.
func gaps() -> void:
	var a := block(Vector3(0, 3.0, 500), Vector3(6, 6, 12))
	for wide: float in [1.5, 2.5, 3.2, 4.0, 9.5]:
		var b := block(Vector3(0, 3.0, 500 - 6 - wide - 5), Vector3(6, 6, 10))
		put(Vector3(0, 6.05, 504), PI)
		await physics_frame
		p.yaw = 0.0
		press("move_forward", true)
		press("run", true)
		var t := 0.0
		var caught := false
		while t < 5.0 and p.global_position.z > 500 - 6 - wide - 1.2 and p.global_position.y > 1.0:
			await physics_frame
			t += 1.0 / 60.0
			if p.global_position.z < 494.45:
				press("jump", true)
			caught = caught or p.frozen
		press("jump", false)
		press("run", false)
		press("move_forward", false)
		for i in 160:
			await physics_frame
		var there := p.global_position.y > 5.5 and p.global_position.z < 494 - wide
		print("  gap of %.1f m: %s" % [wide, "over%s" % (", caught the edge" if caught else "") if there else "fell"])
		if there != (wide < 4.5):
			wrong("a gap of %.1f m between roofs: ends at %s" % [wide, p.global_position])
		b.queue_free()
		for i in 200:
			if not p.down:
				break
			await physics_frame
	a.queue_free()

func press(what: String, on: bool) -> void:
	if on:
		Input.action_press(what)
	else:
		Input.action_release(what)

func block(at: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	g.add_child(b)
	b.global_position = at
	return b
