extends SceneTree
## After every change in Blender: does the solid shape of each thing still lie exactly on what is seen, and does it still hang on the
## right point? godot --headless --path godot_project -s tests/fit.gd        Needs no world and takes seconds.
## 1. The solid of the game (loose.gd) against the mesh: size, middle, and how much air it holds. 2. Origin: held things have the hand
## in it, the others their middle or foot. 3. The balance lies inside. 4. The table of weights belongs to this model. 5. The solids of
## furniture (solids.json) were worked out after the last change of a model.
const Things := preload("res://scripts/world/things.gd")
const Loose := preload("res://scripts/world/loose.gd")
const Fitted := preload("res://scripts/world/fitted.gd")
const HELD := ["umbrella_open", "stick", "bat", "umbrella", "pan", "pipe", "bottle", "spade", "plank", "torch", "rod"]
const HUNG := ["awning"]  # Hangs on a wall: its back is at the wall, its height is over the foot of the wall.
var bad := 0

class Ground2:
	extends Node3D
	var loose := []
	func water_at(_p: Vector3) -> Dictionary:
		return {}

func _say(id: String, what: String) -> void:
	bad += 1
	print("FAIL  %s: %s" % [id, what])

func _initialize() -> void:
	await process_frame
	var w := Ground2.new()
	root.add_child(w)
	var made := {"cone": Loose.cone(w, Vector3.ZERO), "crate": Loose.crate(w, Vector3.ZERO, 1.0), "ball": Loose.ball(w, Vector3.ZERO, 1.0, Color.WHITE), "tyre": Loose.tyre(w, Vector3.ZERO), "barrel": Loose.barrel(w, Vector3.ZERO)}
	var all: Array = Things.table().keys()
	for id: String in all:
		var parts: Dictionary = Things.parts(id)
		var seen := AABB()
		for p: String in parts:
			var b: AABB = (parts[p] as Mesh).get_aabb()
			seen = b if seen.size == Vector3.ZERO else seen.merge(b)
			var row: Dictionary = Things.table()[id]["parts"].get(p, {})
			if row.is_empty():
				_say(id, "part %s has no weight, the .json is older than the model" % p)
				continue
			var from := Vector3(row["at"][0], row["at"][1], row["at"][2])
			var to := Vector3(row["to"][0], row["to"][1], row["to"][2])
			if from.distance_to(b.position) > 0.004 or to.distance_to(b.end) > 0.004:
				_say(id, "part %s lies elsewhere than the .json says (%s, %s)" % [p, b.position - from, b.end - to])
		if parts.size() != Things.table()[id]["parts"].size():
			_say(id, "%d parts in the model, %d in the table" % [parts.size(), Things.table()[id]["parts"].size()])
		var shape: Shape3D = Things.hull(id)
		if made.has(id):
			shape = ((made[id] as RigidBody3D).get_child(0) as CollisionShape3D).shape
		var solid: AABB = shape.get_debug_mesh().get_aabb()
		var room := maxf(0.006, seen.size.length() * 0.012)  # Six millimetres, or a little over one in a hundred.
		if (solid.size - seen.size).abs()[(solid.size - seen.size).abs().max_axis_index()] > room * 1.5:
			_say(id, "solid %s, seen %s" % [solid.size.snappedf(0.001), seen.size.snappedf(0.001)])
		if solid.get_center().distance_to(seen.get_center()) > room:
			_say(id, "the solid lies %.3f m beside what is seen" % solid.get_center().distance_to(seen.get_center()))
		if not seen.grow(0.002).has_point(Things.balance(id)):
			_say(id, "the balance lies outside")
		if id in HELD:
			if not seen.grow(0.03).has_point(Vector3.ZERO) or seen.end.y < seen.size.y * 0.5:
				_say(id, "the hand is not at the handle (%s)" % seen)
		elif id in HUNG:
			if absf(seen.position.z) > 0.01 or absf(seen.get_center().x) > 0.02 or seen.position.y < 0.0:
				_say(id, "the back does not lie at the wall (%s)" % seen)
		elif absf(seen.get_center().x) > 0.02 + seen.size.x * 0.12 or absf(seen.get_center().z) > 0.02 + seen.size.z * 0.12 or (absf(seen.position.y) > 0.012 and absf(seen.get_center().y) > 0.02 + seen.size.y * 0.06):
			_say(id, "the origin is neither in the middle nor under the foot (%s)" % seen)
	var now := Fitted.models()
	if Fitted.made_from() != now:
		_say("furniture", "a model changed after the solids were worked out: run tests/solids.gd with AGAIN=1")
	print("FIT %d things, %d faults" % [all.size(), bad])
	quit(1 if bad > 0 else 0)
