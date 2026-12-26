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
	for k: String in g.world.halls:
		var h: Dictionary = g.world.halls[k]
		var to: Vector3 = Vector3(sin(h["yaw"]), 0, cos(h["yaw"]))
		await shot(k, h["in"] + Vector3(0.8, 1.8, 0) - to * 0.3, h["in"] + to * 6.0 + Vector3(0, 1.0, 0))
	var row: Vector3 = Vector3(63, 0, -19.5)
	await shot("east", row + Vector3(-17, 3, 0), row + Vector3(4, 1, -4))
	quit()
