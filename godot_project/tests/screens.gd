extends SceneTree
## Opens the phone, the bag and the journal and takes a picture of each page, with real contents.
## godot --path godot_project --resolution 1280x720 -s tests/screens.gd    Env: SHOT_DIR, ONLY (phone, bag, book)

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
	gs.clear_city()
	quit()
