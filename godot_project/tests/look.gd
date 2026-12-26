extends SceneTree
## Close looks at things: the trees of every kind at three distances, and the grass.
## godot --path godot_project --resolution 1280x720 -s tests/look.gd    Env: SHOT_DIR

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_look.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	var g := current_scene
	g.city.director.gap = 1e9
	g.hud.visible = false
	root.get_node("PrayerClock").hour = 10.0
	var cam := Camera3D.new()
	g.add_child(cam)
	cam.far = 1500
	g.player.model.visible = false
	var views := {"tree": [Vector3(-12, 1.7, 30), Vector3(-15, 2.6, 24)]}
	var pick := {}
	for n: Node in g.world.get_children():
		if n is Node3D and n.get_child_count() == 3 and n.get_child(0) is MeshInstance3D and n.get_child(0).has_meta("keep"):
			for k: String in ["broad", "olive", "tall", "palm", "fir", "bush"]:
				for f in 4:
					var got: Array = g.world.Flora._grown.get("%s%d" % [k, f], [])
					if got.size() > 0 and n.get_child(0).mesh == got[0] and not pick.has(k) and n.position.x > -300:
						pick[k] = n.position
	print(pick)
	for k: String in pick:
		var p: Vector3 = pick[k]
		views[k] = [p + Vector3(5.5, 1.8, 6.0) if k != "bush" else p + Vector3(1.6, 1.3, 1.8), p + Vector3(0, 3.2 if k != "bush" else 0.4, 0)]
		if k in ["broad", "palm"]:
			views[k + "_far"] = [p + Vector3(0, 2, 45), p + Vector3(0, 3, 0)]
	views["grass"] = [Vector3(-16, 0.7, 30), Vector3(-20, 0.1, 26)]
	for id: String in views:
		g.player.global_position = Vector3(views[id][0].x, 0.1, views[id][0].z)
		cam.make_current()
		cam.global_position = views[id][0]
		cam.look_at(views[id][1])
		await create_timer(0.8).timeout
		cam.make_current()
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png("%s/place_l_%s.png" % [OS.get_environment("SHOT_DIR"), id])
	quit()
