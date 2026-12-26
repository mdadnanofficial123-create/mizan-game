extends SceneTree
## Wide views of the city, to judge surfaces, light and distance.
## godot --path godot_project --resolution 1280x720 -s tests/views.gd    Env: SHOT_DIR, HOUR

const VIEWS := {"home": [Vector3(-15, 1.7, -9.5), Vector3(-18, 1.2, -14)], "kitchen": [Vector3(-13, 1.7, -12), Vector3(-10, 1.0, -18)], "masjid": [Vector3(19, 1.7, -10), Vector3(19, 1.6, -22)], "masjid_out": [Vector3(4, 2.5, -4), Vector3(19, 4, -17)],
	"street": [Vector3(3, 1.8, 14), Vector3(-2, 2, -20)], "park": [Vector3(-12, 2, 30), Vector3(-24, 1, 14)], "gardens": [Vector3(-130, 2.2, 20), Vector3(-160, 1.5, 34)], "old": [Vector3(-100, 2, -148), Vector3(-160, 3, -150)],
	"river": [Vector3(20, 3, 98), Vector3(-40, 0, 130)], "high": [Vector3(60, 45, 80), Vector3(-40, 0, -60)], "bazaar": [Vector3(-44, 2, -104), Vector3(-44, 2, -150)], "country": [Vector3(0, 4, 152), Vector3(-60, 2, 230)]}

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_views.json"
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
		g.player.global_position = Vector3(VIEWS[id][0].x, 0.1, VIEWS[id][0].z)
		cam.make_current()
		cam.global_position = VIEWS[id][0]
		cam.look_at(VIEWS[id][1])
		await create_timer(0.7).timeout
		cam.make_current()
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png("%s/place_v_%s.png" % [OS.get_environment("SHOT_DIR"), id])
	quit()
