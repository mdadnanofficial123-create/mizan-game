extends SceneTree
## The same kind of street in the city and on the island, side by side, and the way between them.
## godot --path godot_project --resolution 1280x720 -s tests/island_views.gd    Env: SHOT_DIR, HOUR

const VIEWS := {"city_street": [Vector3(60, 1.8, -86.5), Vector3(20, 2, -88)], "way_out": [Vector3(86, 2.2, -196), Vector3(90, 2, -260)], "crossing": [Vector3(97, 4.5, -207), Vector3(88, 0.5, -224)], "avenue": [Vector3(97, 2.0, -285), Vector3(108, 3, -360)],
	"junction": [Vector3(108, 7, -300), Vector3(102, 0, -326)], "stop": [Vector3(178, 2.0, -492), Vector3(192, 1.5, -505)], "street": [Vector3(60, 1.8, -379), Vector3(100, 2, -376)], "above": [Vector3(60, 60, -260), Vector3(80, 0, -440)], "from_city": [Vector3(60, 45, -120), Vector3(80, 10, -400)], "back": [Vector3(110, 30, -400), Vector3(60, 5, -150)]}

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_island_views.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	g.hud.visible = false
	root.get_node("PrayerClock").hour = float(OS.get_environment("HOUR")) if OS.has_environment("HOUR") else 10.0
	var cam := Camera3D.new()
	g.add_child(cam)
	cam.far = 1500
	g.player.model.visible = false
	for id: String in VIEWS:
		if OS.has_environment("ONLY") and not id in OS.get_environment("ONLY").split(" "):
			continue
		g.player.global_position = Vector3(VIEWS[id][0].x, 0.1, VIEWS[id][0].z)
		cam.make_current()
		cam.global_position = VIEWS[id][0]
		cam.look_at(VIEWS[id][1])
		await create_timer(0.7).timeout
		var t := Time.get_ticks_msec()
		while not g.world.island.ready_here() and Time.get_ticks_msec() - t < 15000:
			await create_timer(0.1).timeout
		await create_timer(0.3).timeout
		cam.make_current()
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png("%s/island_%s.png" % [OS.get_environment("SHOT_DIR"), id])
	quit()
