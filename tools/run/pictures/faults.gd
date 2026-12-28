extends SceneTree
## Small faults of the audit: somebody walks at a parked car (E4), the sign of the braking car (C6), the fight keys (G6).
## Env: OUT folder with / at the end, ONLY
var g: Node3D
var out := OS.get_environment("OUT")

func snap(id: String) -> void:
	await process_frame
	root.get_texture().get_image().save_jpg(out + id + ".jpg", 0.9)

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://pic_faults.json"
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(5.0).timeout
	g = current_scene
	g.city.director.gap = 1e9
	root.get_node("PrayerClock").hour = 11.0
	var only := OS.get_environment("ONLY")
	if only in ["", "walk"]:
		await walk()
	if only in ["", "child"]:
		await child()
	if only in ["", "fight"]:
		await fight()
	quit()

func walk() -> void:
	var n: Node3D = g.crowd.strangers.filter(func(o: Node3D) -> bool: return not o.has_meta("post") and str(o.model.get_meta("kind")) == "adult")[0]
	var box := StaticBody3D.new()
	var at := Vector3(-14, 0.0, 30)
	var car: Node3D = g.rides.car
	car.global_position = at
	car.rotation.y = PI / 2.0
	g.player.global_position = at + Vector3(3, 0.1, 6)
	await create_timer(1.0).timeout
	var worst := 9.0
	n.visible = true
	n.busy = false
	n.global_position = at + Vector3(0.2, 0, -5)
	n.go([[at + Vector3(0.2, 0, 5), null]])
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.global_position = at + Vector3(6, 5, 0.5)
	cam.look_at(at)
	cam.current = true
	var inside := 0
	for i in 40:
		await create_timer(0.25).timeout
		var l: Vector3 = car.global_transform.affine_inverse() * n.global_position
		if absf(l.x) < float(car.spec["wide"]) and absf(l.z) < float(car.spec["half"]):
			inside += 1
		if i % 5 == 0:
			await snap("walk_%02d" % i)
		if n.route.is_empty():
			break
	print("WALK inside the car in %d of the looks, end %s" % [inside, n.global_position - at])
	cam.queue_free()

func child() -> void:
	g.hud.minds("Child ahead", 1.0)
	g.hud.meter("24 km/h    Fuel 30 l", 0.7)
	await process_frame
	await snap("child")

func fight() -> void:
	var n: Node3D = g.crowd.strangers.filter(func(o: Node3D) -> bool: return str(o.model.get_meta("kind")) == "adult" and not o.has_meta("post"))[1]
	n.global_position = g.player.global_position + Vector3(0, 0, 1.4)
	g.fight.foe = n
	await create_timer(0.3).timeout
	await snap("fight")
