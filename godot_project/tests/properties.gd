extends SceneTree
## Every loose thing of the world: its weight, its material and whether its solid shape is as big as what is seen.
## godot --headless --path godot_project -s tests/properties.gd
const Kit := preload("res://scripts/world/kit.gd")
const Ground := preload("res://scripts/world/ground.gd")

func _box(b: Node3D, shapes: bool) -> AABB:
	var out := AABB()
	var first := true
	for n: Node in b.find_children("*", "CollisionShape3D" if shapes else "MeshInstance3D", true, false):
		var t := Transform3D.IDENTITY
		var up: Node = n
		while up != b:
			t = (up as Node3D).transform * t
			up = up.get_parent()
		var one: AABB = t * ((n.shape as Shape3D).get_debug_mesh().get_aabb() if shapes else (n.mesh as Mesh).get_aabb())
		out = one if first else out.merge(one)
		first = false
	return out

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_properties.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	var seen := {}
	var bad := 0
	for b: RigidBody3D in current_scene.world.find_children("*", "RigidBody3D", true, false):
		var solid := _box(b, true)
		var visible_ := _box(b, false)
		var key := "%s %s %.2f kg %s" % [b.get_meta("item", b.name if not str(b.name).begins_with("@") else "-"), b.get("of"), b.mass, visible_.size.snappedf(0.05)]
		if seen.has(key):
			seen[key][0] += 1
			continue
		var off := (solid.size - visible_.size).abs()
		var worst := maxf(off.x, maxf(off.y, off.z))
		var dense := b.mass / maxf(0.0001, visible_.size.x * visible_.size.y * visible_.size.z)
		var most: float = float(Ground.material(str(b.get("of")))["density"]) if b.get("of") else 3000.0
		var wrong := ""
		if worst > 0.06:
			wrong += " SHAPE off by %.2f m" % worst
		# Many are hollow, and boxes and cloth are heavier by what is in them.
		if dense > most * (4.0 if str(b.get("of")) in ["cloth", "card"] else 1.0) or dense < most * 0.003:
			wrong += " WEIGHT %.0f kg/m3 for %s" % [dense, b.get("of")]
		bad += 1 if wrong != "" else 0
		seen[key] = [1, wrong]
	for key: String in seen:
		print("%s x%d%s" % [key, seen[key][0], seen[key][1]])
	print("PROPERTIES %d kinds of loose things, %d with a fault" % [seen.size(), bad])
	quit(1 if bad else 0)
