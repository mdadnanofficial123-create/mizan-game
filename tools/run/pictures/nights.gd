extends SceneTree
## A street at night, clear and in the rain, in several lights side by side. Env: OUT folder with / at the end, ONLY=now: only as it is.
var g: Node3D
var cam: Camera3D
var out := OS.get_environment("OUT")

func snap(id: String) -> void:
	await process_frame
	await process_frame
	root.get_texture().get_image().save_jpg(out + id + ".jpg", 0.92)

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://pic_nights.json"
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(5.0).timeout
	g = current_scene
	g.city.director.gap = 1e9
	g.get_node("UI").visible = false
	root.get_node("PrayerClock").running = false
	root.get_node("PrayerClock").hour = 20.7
	cam = Camera3D.new()
	cam.fov = 62
	cam.far = 900
	root.add_child(cam)
	cam.current = true
	var env: Environment = g.light_node.env
	var sun: DirectionalLight3D = g.light_node.sun
	for spot: Array in [["road", Vector3(38.6, 0.2, -34), 0.0], ["shops", g.world.shop_doors["phones"].to_global(Vector3(0.6, 0.1, 5.4)), g.world.shop_doors["phones"].global_rotation.y + 1.1]]:
		for sky: String in ["clear", "rain"]:
			g.light_node.set_process(true)
			g.weather.set_to(sky, true)
			g.player.global_position = spot[1]
			g.player.model.rotation.y = spot[2] + 0.4
			await create_timer(3.0).timeout
			var ahead := Vector3(sin(spot[2]), 0, cos(spot[2]))
			cam.global_position = g.player.global_position + ahead * 3.4 + Vector3(0, 1.75, 0) + ahead.cross(Vector3.UP) * 0.9
			cam.look_at(g.player.global_position + Vector3(0, 1.25, 0) - ahead * 3.0)
			await snap("%s_%s_now" % [spot[0], sky])
			if OS.get_environment("ONLY") == "now":
				continue
			g.light_node.set_process(false)
			var was := [env.ambient_light_color, env.ambient_light_energy, sun.light_energy]
			env.ambient_light_color = Color("7d7f92") if sky == "clear" else Color("8c8478")
			env.ambient_light_energy = 0.62 if sky == "clear" else 0.75
			sun.light_energy = 0.42 if sky == "clear" else 0.12
			await snap("%s_%s_glow" % [spot[0], sky])
			env.sdfgi_enabled = true
			await create_timer(2.0).timeout
			await snap("%s_%s_glowgi" % [spot[0], sky])
			env.ambient_light_color = was[0]
			env.ambient_light_energy = was[1]
			sun.light_energy = was[2]
			await create_timer(1.0).timeout
			await snap("%s_%s_gi" % [spot[0], sky])
			env.sdfgi_enabled = false
	quit()
