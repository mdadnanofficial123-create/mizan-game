extends Node
## Doors of vehicles that somebody left open. They stay as they were left until something acts on them: whoever walks against one pushes it
## round its hinge, it falls shut when the vehicle drives off, and traffic that runs into it tears it off.
## Any door with a hinge at its front edge can be given to leave().

const Panels := preload("res://scripts/world/panels.gd")
const WIDE := 1.12  # How far a door turns, in radians, when it is open all the way. As in panels.gd.
const REACH := 0.42  # From the middle of a person to the door they push.

var game: Node3D
var doors: Array[Dictionary] = []  # {car, made, id}

## `open` from 0 to 1. Below a crack it counts as shut.
func leave(c: CharacterBody3D, made: Node3D, id: String, open: float) -> void:
	var leaf := Panels.part(made, id)
	if leaf == null:
		return
	if open < 0.12:
		Panels.swing(made, id, 0.0, 0.0)
		forget(made, id)
		Panels.join(made)
		return
	leaf.set_meta("open", open)
	leaf.transform = Panels.pose(made, id, open)
	Panels.solid(made, id, true)
	if not doors.any(func(d: Dictionary) -> bool: return is_same(d["made"], made) and d["id"] == id):
		doors.append({"car": c, "made": made, "id": id})

func forget(made: Node3D, id: String) -> void:
	doors = doors.filter(func(d: Dictionary) -> bool: return is_instance_valid(d["made"]) and not (is_same(d["made"], made) and d["id"] == id))

func open_of(made: Node3D, id: String) -> float:
	return float(Panels.part(made, id).get_meta("open", 0.0)) if doors.any(func(d: Dictionary) -> bool: return is_same(d["made"], made) and d["id"] == id) and Panels.part(made, id) else 0.0

func _physics_process(_delta: float) -> void:
	for d: Dictionary in doors.duplicate():
		var c: Variant = d["car"]
		if not is_instance_valid(c) or not is_instance_valid(d["made"]) or Panels.part(d["made"], d["id"]) == null or c.state.get("lost", {}).has(d["id"]):
			doors.erase(d)
			continue
		if game.rides.stepping and game.rides.car == c:
			continue
		if c.driving and absf(c.speed) > 1.5:
			_slam(d, 0.22)
			continue
		_pushed(d)
		_struck(d)

func _slam(d: Dictionary, seconds: float) -> void:
	doors.erase(d)
	var made: Node3D = d["made"]
	await Panels.swing(made, d["id"], 0.0, seconds).finished
	if is_instance_valid(made):
		game.sound.play("car_door_close", made.global_position)
		if not game.rides.stepping and not doors.any(func(o: Dictionary) -> bool: return is_same(o["made"], made)):
			Panels.join(made)

## Whoever walks against it takes it along, from outside towards shut, from inside towards open.
func _pushed(d: Dictionary) -> void:
	var p: CharacterBody3D = game.player
	if game.rides.mode != "" or Vector2(p.velocity.x, p.velocity.z).length() < 0.3 and Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() < 0.3:
		return
	var made: Node3D = d["made"]
	var leaf := Panels.part(made, d["id"])
	var hinge: Vector3 = (leaf.get_meta("rest") as Transform3D).origin
	var at := made.to_local(p.global_position)
	var side := signf(hinge.x)
	var off := Vector2((at.x - hinge.x) * side, -(at.z - hinge.z))  # Outwards, and along the shut door.
	var far := off.length()
	var long: float = leaf.mesh.get_aabb().size.z
	if far > long + 0.25 or far < 0.25 or absf(at.y - hinge.y) > 1.6:
		return
	var stands := atan2(off.x, off.y)
	var room := asin(clampf(REACH / far, 0.0, 1.0))
	var open := float(leaf.get_meta("open", 0.0)) * WIDE
	var to := open
	if stands > open and stands - room < open:
		to = stands - room
	elif stands <= open and stands + room > open:
		to = stands + room
	to = clampf(to, 0.0, WIDE)
	if absf(to - open) < 0.002:
		return
	# Straight against its edge it does not turn: only the part of the step across the door counts.
	var across := p.velocity.dot(made.global_basis * Vector3(cos(open) * side, 0, sin(open)))
	if absf(across) < 0.12 and absf(to - open) < 0.05:
		return
	to = move_toward(open, to, 0.09)
	if to < 0.14:  # The lock catches it.
		_slam(d, 0.08)
		return
	leaf.set_meta("open", to / WIDE)
	leaf.transform = Panels.pose(made, d["id"], to / WIDE)

## A passing vehicle does not stop for a door.
func _struck(d: Dictionary) -> void:
	var leaf := Panels.part(d["made"], d["id"])
	var tip := leaf.to_global(Vector3(0, 0.5, -leaf.mesh.get_aabb().size.z * 0.8))
	for t: Dictionary in game.world.traffic.cars:
		var n: Node3D = t["node"]
		if absf(float(t["v"])) < 2.5 or n.global_position.distance_squared_to(tip) > 50.0:
			continue
		var at := n.to_local(tip)
		if absf(at.x) < float(t["wide"]) + 0.05 and absf(at.z) < float(t["half"]) + 0.15:
			doors.erase(d)
			game.city.wreck.tear_off(d["car"], d["id"], n.global_basis.z * float(t["v"]))
			return
