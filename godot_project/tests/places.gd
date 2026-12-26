extends SceneTree
## Pictures of the rooms, the shared insides and the new front doors.
## godot --path godot_project --resolution 1280x720 -s tests/places.gd    Env: SHOT_DIR, ONLY (names, comma separated)

var g: Node
var cam := Camera3D.new()

func shot(id: String, eye: Vector3, at: Vector3) -> void:
	var only := OS.get_environment("ONLY")
	if only != "" and not id in only.split(","):
		return
	g.player.global_position = Vector3(eye.x, maxf(eye.y - 1.6, 0.1), eye.z)
	g.player.model.visible = false
	cam.make_current()
	cam.global_position = eye
	cam.look_at(at)
	await create_timer(0.8).timeout
	cam.make_current()
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png("%s/place_%s.png" % [OS.get_environment("SHOT_DIR"), id])

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_places.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	var from := Time.get_ticks_msec()
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	g = current_scene
	print("LOADED in ", Time.get_ticks_msec() - from, " ms, people ", g.crowd.strangers.size(), ", fronts ", g.world.fronts.size())
	g.city.director.gap = 1e9
	g.hud.visible = false
	g.add_child(cam)
	cam.fov = 78
	cam.far = 900
	root.get_node("PrayerClock").hour = 11.0
	for id: String in ["hospital", "clinic", "police", "school", "college", "madrasa", "iron_gym", "library", "butcher", "home_barber", "tailor", "shoes", "flowers", "household", "bakery", "phones", "outdoor"]:
		var v: Dictionary = g.world.venues[id]
		var way: Vector3 = (v["at"] - v["door"]).normalized()
		await shot(id, v["door"] + way * 2.6 + Vector3(0, 1.9, 0) + way.rotated(Vector3.UP, PI / 2) * 1.2, v["at"] + Vector3(0, 1.0, 0) + way * 1.5)
		await shot(id + "_front", v["door"] - way * 7.0 + Vector3(0, 2.4, 0) + way.rotated(Vector3.UP, PI / 2) * 3.0, v["door"] + Vector3(0, 2, 0))
	await shot("sign_hall", Vector3(160, 1.8, -128), Vector3(166, 4.0, -113))
	await shot("sign_bank", Vector3(103, 1.8, -42), Vector3(107, 2.6, -50))
	await shot("sign_corner", Vector3(9, 1.8, 0.5), Vector3(13, 2.4, 7))
	await shot("own_living", Vector3(-12.2, 1.75, -9.8), Vector3(-19, 0.7, -13.4))
	await shot("own_corner", Vector3(-15.5, 1.75, -13.6), Vector3(-22.5, 0.9, -10.0))
	await shot("own_kitchen", Vector3(-12.2, 1.75, -15.1), Vector3(-15.8, 0.8, -19.0))
	await shot("own_bed", Vector3(-18.4, 1.8, -15.2), Vector3(-23.6, 0.6, -18.6))
	await shot("own_bath", Vector3(-10.4, 1.8, -16.3), Vector3(-7.8, 0.7, -18.8))
	var many := 0
	for id: String in g.world.homes:
		var o: Dictionary = g.world.homes[id]
		many += 1
		if many > 3:
			break
		var inward: Vector3 = (o["in"] - o["door"]).normalized()
		var mid: Vector2 = o["rect"].get_center()
		await shot("house%d" % many, o["in"] + Vector3(0, 1.75, 0) - inward * 0.6, o["host"] + Vector3(0, 0.7, 0) + inward * 0.5)
		await shot("house%d_bed" % many, o["chest"] - inward * 2.6 + Vector3(0, 1.9, 0) + (Vector3(mid.x, 0, mid.y) - o["chest"]).slide(inward) * 0.25, o["chest"] + inward * 1.0 + Vector3(0, 0.4, 0) + (Vector3(mid.x, 0, mid.y) - o["chest"]).slide(inward) * 0.4)
		await shot("house%d_kitchen" % many, o["chest"] - inward * 2.0 + Vector3(0, 1.8, 0) + (Vector3(mid.x, 0, mid.y) - o["chest"]).slide(inward) * 1.3, o["chest"] + inward * 1.0 + Vector3(0, 0.7, 0) + (Vector3(mid.x, 0, mid.y) - o["chest"]).slide(inward) * 1.9)
	for k: String in g.world.halls:
		var h: Dictionary = g.world.halls[k]
		var to: Vector3 = Vector3(sin(h["yaw"]), 0, cos(h["yaw"]))
		await shot(k, h["in"] + Vector3(0.8, 1.8, 0) - to * 0.3, h["in"] + to * 6.0 + Vector3(0, 1.0, 0))
	var row: Vector3 = Vector3(63, 0, -19.5)
	await shot("east", row + Vector3(-17, 3, 0), row + Vector3(4, 1, -4))
	quit()
