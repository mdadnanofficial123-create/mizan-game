extends SceneTree
## Pictures of the aircraft, the parachute, the train's cab and what stands about, as the player sees them.
## SHOT_DIR=... godot --path godot_project --resolution 1280x720 --fixed-fps 30 -s tests/aircraft.gd

func frames(n: int) -> void:
	for i in n:
		await process_frame

func shot(name: String) -> void:
	await frames(2)
	root.get_texture().get_image().save_png(OS.get_environment("SHOT_DIR") + "/air_%s.png" % name)

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_air.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await frames(60)
	var g := current_scene
	var p: CharacterBody3D = g.player
	g.city.director.gap = 1e9
	root.get_node("PrayerClock").running = false
	root.get_node("PrayerClock").hour = 10.0
	var a: Node = g.city.pilot
	var small: Dictionary = a.crafts[0]
	var heli: Dictionary = a.crafts[1]
	var jet: Dictionary = a.crafts[3]
	p.global_position = Vector3(-296, 0.1, 200)
	p.yaw = -PI / 2.0 - 0.5
	await frames(40)
	await shot("apron")
	a.take_off(small)
	small["node"].position = Vector3(-120, 60, 160)
	small["node"].rotation.y = 2.4
	small.merge({"aloft": true, "speed": 36.0}, true)
	Input.action_press("move_left")
	await frames(45)
	Input.action_release("move_left")
	await shot("small")
	a.jump()
	await frames(50)
	await shot("chute")
	a.let_go()
	small["aloft"] = false
	p.set_frozen(false)
	a.take_off(heli)
	heli["node"].position = Vector3(20, 45, 20)
	heli.merge({"aloft": true, "spin": 1.0}, true)
	Input.action_press("move_forward")
	await frames(40)
	Input.action_release("move_forward")
	await shot("heli")
	a.mine = {}
	a.take_off(jet)
	jet["node"].position = Vector3(-200, 90, 300)
	jet["node"].rotation.y = 2.6
	jet.merge({"aloft": true, "speed": 78.0}, true)
	await frames(40)
	await shot("jet")
	a.leave()
	jet["aloft"] = false
	var t: Node = g.city.trains
	t._bring(g.world.rail[1])
	t._take_cab(t.here(g.world.rail[1]))
	await frames(60)
	await shot("train")
	t.cab = false
	t.riding = {}
	g.rides.mode = ""
	for w: Dictionary in g.world.parked_cars:
		if w["kind"] in ["bus", "quad", "motorbike", "scooter", "truck"]:
			p.global_position = w["node"].global_transform * Vector3(4.0 if w["kind"] == "bus" else 2.0, 0.1, 3.0)
			p.model.visible = true
			p.yaw = w["node"].global_rotation.y + 0.8
			await frames(30)
			await shot("about_" + w["kind"])
	gs.clear_save()
	gs.clear_city()
	quit()
