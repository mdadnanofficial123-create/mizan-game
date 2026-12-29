extends RefCounted
## On foot into a bus or a carriage and onto a seat, and out again: which foot goes where, in metres in the space of the vehicle.
## For anybody with a model. It goes on while the vehicle rolls, because everything is told in its space. The places are those of
## GATE and of the seats in tools/blender/vehicles.py (bus) and of train() in tools/blender/crafts.py.

const Wheel := preload("res://scripts/world/wheel.gd")
const Strides := preload("res://scripts/world/strides.gd")
const Aisle := preload("res://scripts/world/aisle.gd")
const Look := preload("res://scripts/world/character_look.gd")
const Postures := preload("res://scripts/world/postures.gd")

## `before`: where one stands outside. `way`: where one looks then. `floor`, `high`: of the floor, and of the seat above it.
## `seat`: the one that is kept free for the player. `feet`: how far the feet are ahead of its middle.
const PLACES := {
	"bus": {"before": Vector3(-1.64, 0, 3.89), "way": PI / 2.0, "floor": 0.645, "high": 0.43, "seat": Vector3(-0.50, 0, 2.50), "feet": 0.42},
	"train": {"before": Vector3(1.80, 0, 2.66), "way": -PI / 2.0, "floor": 0.49, "high": 0.46, "seat": Vector3(-0.59, 0, 0.90), "feet": 0.42}}
const HALF := 0.095
const G := -1.0  # Stands for the height of the ground in the lists below.

## [side, x, height, z, which way the body looks in half turns, seconds]
const IN := {
	"bus": [[".R", -1.01, 0.37, 3.985, 0.5, 0.62], [".L", -0.61, 0.645, 3.795, 0.5, 0.66], [".R", -0.24, 0.645, 3.66, 0.80, 0.52], [".L", -0.32, 0.645, 3.28, 1.15, 0.50],
		[".R", -0.595, 0.645, 2.95, 1.60, 0.60], [".L", -0.405, 0.645, 2.92, 2.0, 0.48]],
	"train": [[".R", 1.15, 0.49, 2.56, -0.5, 0.56], [".L", 0.62, 0.49, 2.58, -0.62, 0.52], [".R", 0.18, 0.49, 2.22, -0.78, 0.50], [".L", -0.14, 0.49, 1.92, -0.90, 0.48],
		[".R", -0.12, 0.49, 1.54, -0.82, 0.46], [".L", -0.44, 0.49, 1.42, -0.45, 0.46], [".R", -0.685, 0.49, 1.34, -0.15, 0.46], [".L", -0.495, 0.49, 1.32, 0.0, 0.42]]}
const OUT := {
	"bus": [[".L", -0.36, 0.645, 3.36, -0.10, 0.50], [".R", -0.50, 0.645, 3.70, -0.36, 0.48], [".L", -0.68, 0.645, 3.97, -0.5, 0.48], [".R", -0.95, 0.37, 3.795, -0.5, 0.55],
		[".L", -1.47, G, 3.985, -0.5, 0.62], [".R", -1.76, G, 3.795, -0.5, 0.50], [".L", -1.76, G, 3.985, -0.5, 0.40]],
	"train": [[".L", -0.32, 0.49, 1.66, 0.12, 0.50], [".R", -0.22, 0.49, 2.06, 0.24, 0.48], [".L", 0.22, 0.49, 2.20, 0.40, 0.48], [".R", 0.62, 0.49, 2.60, 0.5, 0.50],
		[".L", 1.12, 0.49, 2.46, 0.5, 0.52], [".R", 1.74, G, 2.66, 0.5, 0.56], [".L", 2.05, G, 2.47, 0.5, 0.48], [".R", 2.05, G, 2.66, 0.5, 0.40]]}

static func can(model: Node3D, kind: String) -> bool:
	return PLACES.has(kind) and Strides.can(model)

static func _falls(list: Array, ground: float) -> Array:
	return list.map(func(f: Array) -> Array: return [f[0], Vector3(f[1], ground if f[2] == G else f[2], f[3]), float(f[4]) * PI, f[5]])

static func seconds(list: Array) -> float:
	return list.reduce(func(sum: float, f: Array) -> float: return sum + float(f[5]), 0.0)

## Where the model stands when it sits on this seat, and the pose for it.
static func seated(model: Node3D, kind: String, seat: Vector3) -> Array:
	var p: Dictionary = PLACES[kind]
	var way := Postures.seated("bench", p["high"], Look.height(model) * model.scale.y)
	return [Vector3(seat.x, float(p["floor"]) + float(way[1]), seat.z), way[0]]

static func _stood(kind: String) -> Dictionary:
	var p: Dictionary = PLACES[kind]
	var s: Vector3 = p["seat"]
	return {".L": Vector3(s.x + HALF, p["floor"], s.z + p["feet"]), ".R": Vector3(s.x - HALF, p["floor"], s.z + p["feet"])}

## From before the door onto the free seat. `ground`: how high it is there. `also` is told at every moment, see aisle.gd.
static func enter(model: Node3D, on: Node3D, kind: String, ground: float, also := Callable()) -> void:
	var p: Dictionary = PLACES[kind]
	var b: Vector3 = p["before"]
	var out := signf(b.x)  # Looking at the door, the left foot is towards the back in a bus and towards the front in a train.
	var feet := {".L": Vector3(b.x, ground, b.z + HALF * out), ".R": Vector3(b.x, ground, b.z - HALF * out)}
	Aisle._from_here(model, on, Strides.over(feet), p["way"], also)
	await Strides.go(model, on, feet, p["way"], _falls(IN[kind], ground), also).finished
	if is_instance_valid(on):
		var at := seated(model, kind, p["seat"])
		await Aisle._shift(model, on, feet, _stood(kind), at[0], at[1], "sit_down", [".L", ".R"], also)

## And from the seat to the ground outside. Ends standing there with the back to the vehicle.
static func leave(model: Node3D, on: Node3D, kind: String, ground: float, also := Callable()) -> void:
	var feet := _stood(kind)
	Strides.lead(model, on, feet)
	await Aisle._shift(model, on, feet, _stood(kind), Strides.over(feet), Postures.pose("stand"), "stand_up", [".R", ".L"], also)
	if is_instance_valid(on):
		Aisle._from_here(model, on, Strides.over(feet), 0.0, also)
		await Strides.go(model, on, feet, 0.0, _falls(OUT[kind], ground), also).finished
	Strides.let_go(model)

## Puts somebody on a seat at once, where nobody sees how they got there.
static func sit(model: Node3D, kind: String, seat: Vector3) -> void:
	var at := seated(model, kind, seat)
	model.position = at[0]
	model.rotation = Vector3.ZERO
	Postures.take(model, at[1], 0.0)

## Each step while the vehicle rolls.
static func hold(model: Node3D, on: Node3D, kind: String) -> void:
	Wheel.stand(model, on.global_transform, seated(model, kind, PLACES[kind]["seat"])[0])

## The seats for others: one to a bench, so that nobody sits against a stranger. Not beside the player.
static func seats(kind: String) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if kind == "bus":
		for i in 9:
			var z := 2.5 - i * 0.78
			out.append(Vector3(0.89 if i % 2 else 0.50, 0, z))
			if i > 0 and absf(z + 0.35) >= 0.75:
				out.append(Vector3(-0.89 if i % 2 else -0.50, 0, z))
	else:
		for z: float in [-4.6, -1.3, -0.2, 0.9, 4.2]:
			out.append(Vector3(1.01 if z < 0.0 else 0.59, 0, z))
			if z != 0.9:
				out.append(Vector3(-1.01 if z > -1.0 else -0.59, 0, z))
	return out
