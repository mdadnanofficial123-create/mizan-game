extends SceneTree
## Drives into lamps, signs and fences and takes pictures before, during and after, and once more when they are mended.
## godot --path godot_project --resolution 1280x720 --fixed-fps 30 -s tests/breaks.gd    Env: SHOT_DIR, KINDS (optional, e.g. "lamp,wire")

func snap(id: String) -> void:
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png("%s/break_%s.png" % [OS.get_environment("SHOT_DIR"), id])

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_breaks_shots.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(3.0).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	root.get_node("PrayerClock").hour = 10.0
	g.rides._drive()
	var car: CharacterBody3D = g.rides.car
	var b: Node = g.city.breakage
	var eye := Camera3D.new()
	g.add_child(eye)
	# Kind, place near it, the way to drive, speed.
	for s: Array in [["lamp", Vector3(4, 0, 60), Vector3(0, 0, -1), 14.0], ["signal", Vector3(4, 0, 38), Vector3(0, 0, -1), 13.0], ["sign", Vector3(4.2, 0, -4.2), Vector3(0, 0, -1), 10.0],
		["wire", Vector3(200, 0, -60), Vector3(1, 0, 0), 13.0], ["rail", Vector3(26, 0, 99.7), Vector3(0, 0, 1), 12.0], ["wood", Vector3(-126, 0, 211), Vector3(0, 0, -1), 10.0],
		["board", Vector3(32.6, 0, 0), Vector3(-1, 0, 0), 8.0], ["lean", Vector3(4, 0, 80), Vector3(0, 0, -1), 7.4]]:
		var only := OS.get_environment("KINDS")
		if only != "" and not s[0] in only.split(","):
			continue
		var kind: String = "lamp" if s[0] == "lean" else s[0]
		var best := -1
		for i in g.world.frails.size():
			if g.world.frails[i]["kind"] == kind and not b.hurt.has(i) and (best < 0 or b._stands(g.world.frails[i]).origin.distance_to(s[1]) < b._stands(g.world.frails[best]).origin.distance_to(s[1])):
				best = i
		var at: Vector3 = b._stands(g.world.frails[best]).origin
		var way: Vector3 = s[2]
		if g.rides.mode != "drive":
			g.rides._drive()
		car.global_position = at - way * (2.6 + s[3] * 0.5) + Vector3(0, 0.02, 0)
		car.rotation.y = atan2(way.x, way.z)
		car.speed = 0.0
		car.slip = 0.0
		car.reset_physics_interpolation()
		var aside := way.cross(Vector3.UP)
		eye.global_position = at + aside * 8.0 - way * 4.5 + Vector3(0, 2.8, 0)
		eye.look_at(at + way * 1.5 + Vector3(0, 1.2, 0))
		eye.make_current()
		await create_timer(0.6).timeout
		await snap(s[0] + "_0")
		car.speed = s[3]
		for k in 40:
			await physics_frame
			if b.hurt.has(best):
				break
		await create_timer(0.16).timeout
		await snap(s[0] + "_1")
		await create_timer(0.35).timeout
		await snap(s[0] + "_2")
		car.speed = 0.0
		await create_timer(2.6).timeout
		await snap(s[0] + "_3")
		car.global_position -= way * 25.0
		car.reset_physics_interpolation()
		if b.hurt.has(best):
			b.mend(best)
		await create_timer(0.3).timeout
		await snap(s[0] + "_4")
	quit()
