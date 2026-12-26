extends SceneTree
## Takes pictures of the whole screen in the busiest moments and measures that nothing covers anything else.
## godot --path godot_project --resolution 1280x720 -s tests/hud.gd    Env: SHOT_DIR

var g: Node

func shot(id: String) -> void:
	for i in 12:
		await physics_frame
	for i in 3:
		await process_frame
	var parts := {}
	var h: Control = g.hud
	for k: String in ["stats", "corner", "tasks", "bottom"]:
		var c: Control = h.get(k)
		if c.is_visible_in_tree() and c.size.y > 4.0:
			parts[k] = c.get_global_rect()
	if g.popup.visible:
		parts["talk"] = (g.popup.talk as Control).get_global_rect()
	if g.fight.foe and not g.busy:
		parts["fight"] = Rect2(g.fight.panel.size.x / 2.0 - 260, 12, 520, 76)
	if g.sheet.visible:
		parts["sheet"] = (g.sheet.box.get_parent() as Control).get_global_rect()
	var ok := true
	var ids := parts.keys()
	for i in ids.size():
		for k in range(i + 1, ids.size()):
			if (parts[ids[i]] as Rect2).intersects(parts[ids[k]]):
				ok = false
				print("FAIL  %s: %s covers %s  %s %s" % [id, ids[i], ids[k], parts[ids[i]], parts[ids[k]]])
	if ok:
		print("PASS  %s: %s" % [id, ids])
	if DisplayServer.get_name() != "headless" and OS.has_environment("SHOT_DIR"):
		root.get_texture().get_image().save_png("%s/hud_%s.png" % [OS.get_environment("SHOT_DIR"), id])

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_hud.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	g = current_scene
	g.city.director.gap = 1e9
	var p: Node = g.player
	p.global_position = Vector3(6, 0.1, 6)
	gs.city["food"] = 14.0
	gs.city["water"] = 22.0
	gs.city["energy"] = 12.0
	g.city.body.hurt(35.0, "a blow")
	await shot("walk")
	var near: Array = g.crowd.free_walkers(0.0, 60.0).filter(func(n: Node) -> bool: return not g.actions.is_child(n))
	for i in 3:
		near[i].busy = true
		near[i].global_position = p.global_position + Vector3(-1.6 + i * 1.6, 0, -2.2)
		g.city.harm.hurt(near[i], 20.0 + 20 * i, "cheek_l", 0.4, false)
	p.yaw = 0.0
	g.hud.show_toast("Raised voices nearby. Somebody is being pushed about, and nobody wants to be the first to say anything about it.", 20.0)
	g.hud.show_lines("\u0627\u0644\u0644\u0647 \u0623\u0643\u0628\u0631", "Allahu akbar", "Allah is greater")
	await shot("hurt")
	g.hud.hide_lines()
	g.fight._engage(near[1], true, 3)
	await shot("fight")
	g.fight.drop()
	g.popup.ask("Two police officers", "They stand where you wanted to go. \"You know why we are here, and so does the whole street. We can do this quietly, or we can do it in front of your neighbours.\"", ["Hold out your hands and go with them", "Run", "Ask them what this is about", "Say that you have a witness who will speak for you"])
	await shot("talk")
	g.popup.choose(0)
	await create_timer(0.3).timeout
	g.sheet.open("Your bag", "3.2 of 14 kg", [{"text": "Bread", "note": "+18 food", "right": "0.4 kg"}, {"text": "Milk", "note": "+14 water", "right": "1 kg"}])
	await shot("list")
	g.sheet.choose(-1)
	await create_timer(0.3).timeout
	g.rides.car.global_position = Vector3(1.75, 0.02, 30)
	g.rides._drive()
	await shot("drive")
	quit()
