extends SceneTree
## How far is what stops you from what you see? Every kind of thing that comes from Blender is set up alone, once as it is seen
## and once as it is solid. Rays from all sides find points on the outside of one, and the nearest point of the other is looked for.
## OUT: the model stands out of its solid shape. AIR: the solid shape stands off the model. In centimetres, the largest that was found,
## and how many of the points are more than 3 cm off.
## godot --headless --path godot_project -s tests/shapes.gd        Env: ONLY=street,goods,vehicles,crafts,plants; MOST=3 (cm)
## MAKE=1 cuts the loose things whose one hull is further off than that into convex pieces: assets/ready/gear/pieces.json.
## Run it again after a model of a loose thing changed.

const Fitted := preload("res://scripts/world/fitted.gd")
const Kit := preload("res://scripts/world/kit.gd")
const Things := preload("res://scripts/world/things.gd")
const Car := preload("res://scripts/world/car.gd")
const Flora := preload("res://scripts/world/flora.gd")
const RAYS := 400
const SOLID := 1 << 28
const SEEN := 1 << 29
const STEPS: Array[float] = [0.005, 0.01, 0.02, 0.03, 0.05, 0.08, 0.12, 0.2, 0.3, 0.5, 1.0]

var space: PhysicsDirectSpaceState3D
var stage: Node3D
var far := []  # [largest, words]
var many := 0
var making := OS.get_environment("MAKE") == "1"
var made := {}  # The convex pieces of what is hollow or crooked.

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_shapes.json"
	gs.new_life({"gender": "boy"})
	gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await create_timer(4.0).timeout
	seed(5)
	var only := OS.get_environment("ONLY").split(",", false)
	var world: Node3D = current_scene.world
	stage = Node3D.new()
	stage.position = Vector3(0, 900, 0)
	world.add_child(stage)
	space = world.get_world_3d().direct_space_state
	if making:
		await _goods()
		var f := FileAccess.open(Things.PIECES, FileAccess.WRITE)
		f.store_string(JSON.stringify(made))
		f.close()
		print("PIECES for %d things" % made.size())
		quit()
		return
	for set_: String in ["street", "goods", "vehicles", "crafts", "plants"]:
		if only.is_empty() or set_ in only:
			await call("_" + set_)
	far.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for f: Array in far:
		print(f[1])
	print("SHAPES %d kinds, %d of them more than %s cm off" % [many, far.size(), _most() * 100.0])
	quit(1 if far.size() > 0 else 0)

func _most() -> float:
	return float(OS.get_environment("MOST")) / 100.0 if OS.has_environment("MOST") else 0.03

## Things by the road that a vehicle can break: one of each.
func _street() -> void:
	var done := {}
	for f: Dictionary in current_scene.world.frails:
		if f.is_empty() or f["kind"] in ["pane", "arm"]:
			continue
		var n := Node3D.new()
		f["make"].call(n)
		var meshes := Fitted.seen(n, 0, 1.9 if f["kind"] == "stall" else 99.0)
		var key := hash(_soup(meshes))
		if not done.has(key):
			done[key] = true
			await _compare("street  %s %s" % [f["kind"], f["size"].snappedf(0.1)], meshes, _of_body(f["body"]))
		n.free()

## Everything loose: what one holds, buys or kicks.
func _goods() -> void:
	for id: String in Things.table():
		if id in Things.OWN:
			continue
		var sets := Things.groups(id)
		for g: Dictionary in sets if not sets.is_empty() else [{}]:
			var meshes := Things.meshes_of(id, g).map(func(m: Mesh) -> Array: return [m, Transform3D.IDENTITY])
			var name_ := Things.piece_name(id, g)
			if making:
				var before := far.size()
				await _compare(name_, meshes, [[Things.hull(id) if g.is_empty() else Things.hull_of(g), Transform3D.IDENTITY]])
				if far.size() > before:
					made[name_] = {"of": Things.mark_of(id, g), "hulls": Things.cut_up(id, g)}
				continue
			await _compare("thing   " + name_, meshes, Things.solid(id, g).map(func(s: Shape3D) -> Array: return [s, Transform3D.IDENTITY]))

func _vehicles() -> void:
	for kind: String in Car.SIZE:
		var all := Car.parts(kind)
		var meshes := []
		for id: String in all:
			if id != "driver":
				meshes.append([all[id][0], all[id][1]])
		await _compare("vehicle " + kind, meshes, Car.hulls(kind).map(func(s: Shape3D) -> Array: return [s, Transform3D.IDENTITY]))

func _crafts() -> void:
	var city: Node = current_scene.city
	for c: Dictionary in city.pilot.crafts:
		await _compare("craft   " + str(c["kind"]), Fitted.seen(c["node"]), _of_body(c["body"]))
	for c: Node3D in city.trains.trains[0]["cars"]:
		var leaves := [c.get_node("Door0"), c.get_node("Door1")]
		await _compare("craft   leaf of a train door", Fitted.seen(leaves[0]), _of_body(leaves[0].find_children("*", "AnimatableBody3D", true, false)[0]))
		for leaf: Node3D in leaves:
			leaf.visible = false
		await _compare("craft   " + str(c.get_meta("craft")), Fitted.seen(c), _of_body(c.find_children("*", "AnimatableBody3D", false, false)[0]))
		for leaf: Node3D in leaves:
			leaf.visible = true

## Wood and stone of all plants that stop somebody.
func _plants() -> void:
	for kind: String in Flora.KINDS:
		for form in int(Flora.KINDS[kind]) if not kind in Flora.LOW else 0:
			var wood := Fitted.wood(Flora.meshes(kind)[form][0])
			if wood.is_empty():
				continue
			var n := Node3D.new()
			stage.add_child(n)
			var plant := Flora.stand(n, Vector3.ZERO, kind, form, Basis.from_scale(Vector3(1.2, 1.0, 1.2)))
			var body := Fitted.trunk(plant)
			await _compare("plant   %s %d (%d triangles)" % [kind, form, wood.size() / 3], [], _of_body(body), (plant.get_child(0) as Node3D).transform * wood)
			n.free()

func _of_body(b: Node) -> Array:
	return b.find_children("*", "CollisionShape3D", false, false).map(func(cs: CollisionShape3D) -> Array: return [cs.shape, cs.transform])

func _soup(meshes: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for m: Array in meshes:
		out.append_array((m[1] as Transform3D) * Fitted.firm(m[0]))
	return out

func _body(shapes: Array, layer: int) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	for s: Array in shapes:
		var cs := CollisionShape3D.new()
		cs.shape = s[0]
		cs.transform = s[1]
		b.add_child(cs)
	stage.add_child(b)
	return b

func _compare(what: String, meshes: Array, shapes: Array, soup := PackedVector3Array()) -> void:
	many += 1
	if soup.is_empty():
		soup = _soup(meshes)
	if soup.is_empty() or shapes.is_empty():
		far.append([9.0, "%-44s has no %s" % [what, "model" if soup.is_empty() else "solid shape"]])
		return
	var box := AABB(soup[0], Vector3.ZERO)
	for p in soup:
		box = box.expand(p)
	var a := _body(shapes, SOLID)
	var b := _body([[Fitted.surface(soup), Transform3D.IDENTITY]], SEEN)
	await physics_frame
	await physics_frame
	var out := _far(box, SEEN, SOLID)
	var air := _far(box, SOLID, SEEN)
	a.free()
	b.free()
	var worst := maxf(out[0], air[0])
	if worst > _most():
		far.append([worst, "%-44s %s  OUT %5.1f cm (%2d%%)   AIR %5.1f cm (%2d%%)   %d pieces" % [what, box.size.snappedf(0.01), out[0] * 100.0, out[1] * 100.0, air[0] * 100.0, air[1] * 100.0, shapes.size()]])

## The largest way from the outside of one to the nearest point of the other, and the share of points more than 3 cm off.
func _far(box: AABB, from: int, to: int) -> Array:
	var mid := stage.position + box.get_center()
	var wide := box.size.length()
	var worst := 0.0
	var off := 0
	var hits := 0
	var ball := SphereShape3D.new()
	var near := PhysicsShapeQueryParameters3D.new()
	near.shape = ball
	near.collision_mask = to
	for i in RAYS:
		var way := Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)).normalized()
		var at := stage.position + box.position + box.size * Vector3(randf(), randf(), randf())
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + way * wide, at - way * wide, from))
		if hit.is_empty():
			continue
		hits += 1
		near.transform.origin = hit["position"]
		var here := 2.0
		for r in STEPS:
			ball.radius = r
			if not space.intersect_shape(near, 1).is_empty():
				here = r
				break
		worst = maxf(worst, here)
		off += int(here > 0.03)
	return [worst, off / maxf(1.0, hits)]
