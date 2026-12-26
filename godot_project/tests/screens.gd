extends SceneTree
## Opens the phone, the bag and the journal and takes a picture of each page, with real contents.
## godot --path godot_project --resolution 1280x720 -s tests/screens.gd    Env: SHOT_DIR, ONLY (phone, map, bag, book, settings)

var g: Node

func shot(id: String) -> void:
	await create_timer(0.55).timeout
	var out := OS.get_environment("SHOT_DIR")
	var box: Rect2 = g.sheet.frame()
	print("PASS" if g.sheet.visible and Rect2(Vector2.ZERO, root.get_visible_rect().size).encloses(box) else "FAIL", "  ", id, " fits the screen ", box)
	if out != "":
		root.get_texture().get_image().save_png("%s/screen_%s.png" % [out, id])

func choose(text: String) -> void:
	for i in g.sheet.texts.size():
		if g.sheet.texts[i].begins_with(text):
			g.sheet.choose(i)
			await create_timer(0.3).timeout
			return
	print("FAIL  no row called ", text, " in ", g.sheet.texts)

func close() -> void:
	for i in 6:
		if g.sheet.visible:
			g.sheet.choose(-1)
		await create_timer(0.15).timeout

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_screens.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	g = current_scene
	g.city.director.gap = 1e9
	root.get_node("PrayerClock").hour = 17.2
	var only := OS.get_environment("ONLY")
	if only in ["", "phone"]:
		var ph: Node = g.city.phone
		ph.message("Bilal", "Peace be upon you. Are you coming to the match after Asr?")
		gs.city["messages"][0]["said"] = "In sha' Allah, keep me a place"
		ph.message("Mother", "Could you bring bread and tomatoes before Maghrib? We have guests in mind.", {"id": "groceries", "items": ["bread", "tomato"], "answers": ["In sha' Allah, I will bring them", "I cannot today, I am sorry"]})
		ph.message("Bilal", "We lost four to one. It was not my fault, and I will say so until I am old.")
		g.city.law.offence("speeding", true)
		g._guard(ph.open)
		await shot("phone_home")
		await choose("Messages")
		await shot("phone_messages")
		await choose("Bilal")
		await shot("phone_chat")
		await choose("Close")
		await choose("Mother")
		await shot("phone_reply")
		await choose("In sha'")
		g.sheet.choose(-1)
		await create_timer(0.2).timeout
		await choose("Weather")
		await shot("phone_weather")
		await choose("Close")
		await choose("Prayer")
		await shot("phone_prayer")
		g.sheet.choose(-1)
		await create_timer(0.2).timeout
		await choose("Taxi")
		await shot("phone_taxi")
		await close()
	if only in ["", "map"]:
		g.rides.car.global_position = Vector3(1.75, 0.02, 60)
		g.rides.car.rotation.y = 0.9
		g.rides._drive()
		g.city.atlas.set_mark(Vector2(140, -180))
		await create_timer(1.2).timeout
		root.get_texture().get_image().save_png(OS.get_environment("SHOT_DIR") + "/screen_map_small.png")
		g.hud.city.visible = true
		await create_timer(0.4).timeout
		root.get_texture().get_image().save_png(OS.get_environment("SHOT_DIR") + "/screen_map_big.png")
		g.hud.city.visible = false
		g.rides._stop_driving()
		g.city.atlas.set_mark(null)
	if only in ["", "bag"]:
		for q: Array in [["bread", 2], ["dates", 1], ["orange", 4], ["water_bottle", 1], ["umbrella", 1], ["book", 1], ["fish", 1], ["honey", 1], ["ring", 1], ["toolbox", 1]]:
			g.city.bag.add(q[0], q[1])
		g.city.bag.list().append(["milk", 1, gs.day - 9])
		g._guard(g.city.bag.open)
		await shot("bag_all")
		await choose("Honey")
		await shot("bag_one")
		await close()
	if only in ["", "book"]:
		g.city.promises.make("mother", "Mother", "Bring bread and tomatoes", "bring", {"items": ["bread"]})
		g.city.lead("white_van", "A white van", "It stands behind the warehouse every evening and nobody knows whose it is.")
		gs.deed("people", "gift", "Gave dates to Bilal", 3.0)
		gs.deed("people", "promise", "Broke a promise to Aunt Salma", -3.0)
		gs.practise("fitness", 60.0)
		gs.practise("cooking", 30.0)
		g._guard(g.city.phone.notes)
		await shot("book_1")
		await choose("What you did")
		await shot("book_2")
		await choose("How you are")
		await shot("book_3")
		await close()
	if only in ["", "settings"]:
		for page: String in g.settings.PAGES:
			g.settings.open(g, page)
			await create_timer(0.3).timeout
			root.get_texture().get_image().save_png(OS.get_environment("SHOT_DIR") + "/screen_settings_%s.png" % page)
			g.settings.close()
			await process_frame
	gs.clear_city()
	quit()
