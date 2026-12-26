extends SceneTree
## Dev tool that renders set views. Env: SHOT_DIR, GROUP (menu, world, salah), GENDER.
## godot --path godot_project -s tests/shots.gd
var dir := OS.get_environment("SHOT_DIR")
var cam: Camera3D
func snap(n: String) -> void:
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(dir + "/" + n + ".png")
func wait(s: float) -> void:
	await create_timer(s).timeout
func ChapterManagerRef() -> Node:
	return root.get_node("ChapterManager")
func look(from: Vector3, to: Vector3) -> void:
	cam.position = from
	cam.look_at(to)
func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	var clock := root.get_node("PrayerClock")
	var gender := OS.get_environment("GENDER") if OS.has_environment("GENDER") else "boy"
	var group := OS.get_environment("GROUP")
	gs.save_path = "user://test_shots_%s%s.json" % [group, gender]
	gs.new_life({"gender": gender})
	if group == "menu":
		change_scene_to_file("res://scenes/main_menu.tscn")
		await wait(1.0)
		await snap("menu")
		current_scene._show("form")
		current_scene._pick_gender("girl")
		await wait(0.4)
		await snap("form")
		change_scene_to_file("res://scenes/birth.tscn")
		await wait(8.0)
		await snap("birth")
		quit()
		return
	change_scene_to_file("res://scenes/courtyard.tscn")
	await wait(4.5)
	var g := current_scene
	clock.running = false
	clock.hour = 10.0
	g.hud.hide_lines()
	cam = Camera3D.new()
	g.add_child(cam)
	cam.current = true
	if group == "play":
		cam.current = false
		g.player.get_node("SpringArm3D/Camera3D").current = true
		g.player.global_position = Vector3(2, 0.1, 2)
		g.player.yaw = -0.5
		g.hud.toast_box.hide()
		await wait(0.5)
		await snap("p_walk")
		g.missions.run(ChapterManagerRef().find_task("m1_honest_lost_item"))
		await wait(0.4)
		await snap("p_choice")
		g.popup.choose(0)
		await wait(0.3)
		gs.wudu = true
		clock.hour = 12.4
		g._guard(g._pray.bind("carpet", clock.due()))
		await wait(2.4)
		for i in 5:
			await wait(0.9)
			if i in [2, 4]:
				await snap("p_salah%d" % i)
			g.salah.advanced.emit()
		for i in 5:
			await wait(0.1)
			g.salah.advanced.emit()
		await wait(1.5)
		gs.record("Prayed Fajr", 5.0)
		gs.record("The broken flower pot: Say the goat did it", -15.0, -5.0)
		g._review()
		await wait(0.4)
		await snap("p_review")
		quit()
		return
	if group == "salah":
		g.hud.visible = false
		var rows: Array = g._line_up("carpet")
		g.player.set_frozen(true)
		look(Vector3(14.6, 1.7, -11.2), Vector3(9.8, 0.7, -15.2))
		if gender == "girl":
			look(Vector3(13.5, 1.6, -9.0), Vector3(9.8, 0.7, -12.6))
		for p: String in ["takbir", "qiyam", "ruku", "sujud", "sit", "salam_right"]:
			for b: Node3D in rows:
				g.Postures.apply(b.model, p, 0.1)
			await wait(0.35)
			await snap("%s_%s" % [gender, p])
		quit()
		return
	var views := {"house": [Vector3(-7, 2.6, 0), Vector3(-12, 1.6, -12)], "pen": [Vector3(-6.5, 2.4, 6.2), Vector3(-14, 0.4, 12)],
		"camel": [Vector3(9, 1.8, 7.5), Vector3(15, 1.2, 13)], "stall": [Vector3(11.5, 1.9, -1.2), Vector3(17, 1.2, -3.2)],
		"family": [Vector3(-3.5, 1.4, 4.2), Vector3(-2.2, 1.1, 7)], "mother": [Vector3(-13.2, 1.5, -6.2), Vector3(-15.6, 1.1, -8.4)]}
	g.hud.visible = false
	for k: String in views:
		look(views[k][0], views[k][1])
		await wait(0.3)
		await snap(k)
	clock.hour = 20.5
	look(Vector3(1, 3.2, 6), Vector3(5, 3.6, -14))
	await wait(0.5)
	await snap("night")
	quit()
