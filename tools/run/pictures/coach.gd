extends SceneTree
## A ride on the bus or the train as the player sees it. RIDE: bus or train. EVERY: seconds between two pictures. MANY, COLS.
## PART: "on" begins when one gets in, "off" when one gets out.
func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_coach_%d.json" % OS.get_process_id()
	gs.new_life({"gender": "boy"})
	var who := OS.get_environment("WHO") if OS.has_environment("WHO") else "boy"
	gs.start_exploring(who)
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	var g := current_scene
	var clock := root.get_node("PrayerClock")
	clock.running = false
	clock.hour = 10.0
	gs.coins = 50
	g.missions.process_mode = Node.PROCESS_MODE_DISABLED
	var ride := OS.get_environment("RIDE") if OS.has_environment("RIDE") else "bus"
	var off := OS.get_environment("PART") == "off"
	var p: CharacterBody3D = g.player
	var coach: Node = g.rides.coach
	var t: Node = g.city.trains
	if ride == "bus":
		p.global_position = g.world.Streets.stop_place(g.rides.at_stop("stop_home")) + Vector3(0, 0.1, 0)
	else:
		p.global_position = g.world.rail[1]["out"]
		t._bring(g.world.rail[1])
	await create_timer(2.5).timeout
	if ride == "bus":
		g._guard(coach.take.bind("stop_home"))
	else:
		g._guard(t.travel.bind(g.world.rail[1]))
	await create_timer(0.5).timeout
	if g.sheet.visible:
		g.sheet.choose(0)
	var on := func() -> bool: return (coach.phase in ["ride"] if off else coach.phase != "") if ride == "bus" else ((t.moving == "" and not t.riding.is_empty()) if off else t.moving != "")
	var time := 0.0
	while not on.call() and time < 60.0:
		await create_timer(0.05).timeout
		time += 0.05
	print("SAY begins after ", snappedf(time, 0.1))
	if ride == "bus" and not off:
		while coach.phase == "wait":
			await create_timer(0.05).timeout
	if off:
		await create_timer(1.5).timeout
		if ride == "bus": coach.skip = true
		else: t.skip = true
		while (coach.phase == "ride" if ride == "bus" else t.moving == ""):
			await create_timer(0.02).timeout
	var every := float(OS.get_environment("EVERY")) if OS.has_environment("EVERY") else 0.6
	var many := int(OS.get_environment("MANY")) if OS.has_environment("MANY") else 16
	var cols := int(OS.get_environment("COLS")) if OS.has_environment("COLS") else 4
	var all := Image.create(cols * 480, ceili(many / float(cols)) * 270, false, Image.FORMAT_RGB8)
	for i in many:
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.resize(480, 270, Image.INTERPOLATE_LANCZOS)
		all.blit_rect(im, Rect2i(0, 0, 480, 270), Vector2i(i % cols * 480, i / cols * 270))
		await create_timer(every).timeout
	print("SAY mode ", g.rides.mode, " phase ", coach.phase, " frozen ", p.frozen, " busy ", g.busy)
	all.save_jpg(OS.get_environment("OUT"), 0.88)
	quit()
