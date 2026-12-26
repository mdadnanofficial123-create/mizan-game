extends SceneTree
## A picture of every item, and a check that each has a model of its own.
## godot --path godot_project --resolution 1280x960 -s tests/goods.gd    Env: SHOT_DIR

func _initialize() -> void:
	await process_frame
	var items: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json"))
	var goods: GDScript = load("res://scripts/world/goods.gd")
	var missing := items.keys().filter(func(k: String) -> bool: return not goods.has(k))
	print("PASS" if missing.is_empty() else "FAIL", "  every item has its own model ", missing)
	var big := 0
	for k: String in items:
		var n: Node3D = goods.make(k)
		var parts := n.find_children("*", "MeshInstance3D", true, false).size()
		big = maxi(big, parts)
		if parts == 0:
			print("FAIL  nothing is drawn for ", k)
		n.free()
	print("FACT  at most ", big, " pieces in one thing")
	var snaps: Node = load("res://scripts/ui/snapshots.gd").new()
	root.add_child(snaps)
	var back := ColorRect.new()
	back.color = Color("3a2a30")
	back.size = Vector2(1280, 960)
	root.add_child(back)
	var i := 0
	for k: String in items:
		var t := TextureRect.new()
		t.texture = snaps.of(k)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.size = Vector2(100, 100)
		t.position = Vector2(6 + (i % 12) * 106, 4 + (i / 12) * 124)
		root.add_child(t)
		var l := Label.new()
		l.text = k
		l.add_theme_font_size_override("font_size", 11)
		l.position = t.position + Vector2(0, 100)
		root.add_child(l)
		i += 1
	for f in 1200:
		await process_frame
		if snaps.waiting.is_empty() and not snaps.working:
			break
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(OS.get_environment("SHOT_DIR") + "/goods.png")
	quit()
