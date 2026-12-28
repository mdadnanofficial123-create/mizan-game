extends SceneTree
## Shop fronts: open by day, a leaf swinging, the shutter half down and down, light on the pavement at night, dry and wet.
## Env: OUT folder with / at the end, ONLY
var g: Node3D
var cam: Camera3D
var out := OS.get_environment("OUT")

func snap(id: String) -> void:
	await process_frame
	await process_frame
	root.get_texture().get_image().save_jpg(out + id + ".jpg", 0.9)

func see(d: Node3D, from: Vector3, to := Vector3(0, 1.3, 0)) -> void:
	cam.global_position = d.to_global(from)
	cam.look_at(d.to_global(to))

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	var clock := root.get_node("PrayerClock")
	gs.save_path = "user://pic_shops.json"
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(5.0).timeout
	g = current_scene
	g.city.director.gap = 1e9
	clock.running = false
	cam = Camera3D.new()
	cam.fov = 60
	root.add_child(cam)
	cam.current = true
	var only := OS.get_environment("ONLY")
	for id: String in ["phones", "cafe", "library", "garage"]:
		if only != "" and not only in ["day", id]:
			continue
		var d: Node3D = g.world.shop_doors[id]
		clock.hour = 11.0
		g.player.global_position = d.to_global(Vector3(1.6, 0.1, 5.0))
		await create_timer(1.6).timeout
		see(d, Vector3(1.4, 1.6, 4.6))
		await snap(id + "_day")
		see(d, Vector3(-1.3, 1.5, 1.7), Vector3(0.2, 1.1, 0))
		await snap(id + "_near")
		g.player.global_position = d.to_global(Vector3(0, 0.1, 1.6))
		g.player.yaw = d.global_rotation.y
		Input.action_press("move_forward")
		for k in 4:
			await create_timer(0.28).timeout
			await snap("%s_walk%d" % [id, k])
		Input.action_release("move_forward")
		g.player.global_position = d.to_global(Vector3(1.6, 0.1, 5.0))
		await create_timer(3.0).timeout
		clock.hour = float(d.hours[1]) - 0.02
		await create_timer(0.8).timeout
		clock.hour = float(d.hours[1]) + 0.02
		await create_timer(1.6).timeout
		see(d, Vector3(1.4, 1.6, 4.6))
		await snap(id + "_going")
		await create_timer(3.0).timeout
		await snap(id + "_shut")
	if only in ["", "night"]:
		for id: String in ["phones", "cafe"]:
			var d: Node3D = g.world.shop_doors[id]
			g.player.global_position = d.to_global(Vector3(2.0, 0.1, 4.0))
			clock.hour = 20.4
			await create_timer(2.0).timeout
			see(d, Vector3(7.0, 2.2, 9.0), Vector3(-1, 1.0, 0))
			await snap(id + "_night")
			see(d, Vector3(1.6, 1.6, 5.0), Vector3(0, 0.8, 0))
			await snap(id + "_night_near")
	quit()
