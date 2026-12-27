extends RefCounted
## The feet on the way into a vehicle and out again. The recordings "car_in" and "car_out" were made with a low car; this leads
## each foot over the sill and onto the floor of the vehicle that is really there, and onto the step of one with a high cab.
## All in metres in the space of the vehicle, for a door on the left. Used by rides.gd, for anybody.

const Wheel := preload("res://scripts/world/wheel.gd")
const Strides := preload("res://scripts/world/strides.gd")
const Look := preload("res://scripts/world/character_look.gd")

## A high cab: where the ankle is on the step, how far the body rises on it, and how far ahead it leans to get there.
const STEPS := {"truck": {"at": Vector3(1.0, 0.535, 2.62), "lift": 0.40, "ahead": 0.42}}
## When each foot is on its way in the clips, and where to: "step", "seat" (the pedals) or "ground" (where the recording has it).
const WAYS := {"in": {".L": [[1.72, 2.10, "step"], [2.72, 3.33, "seat"]], ".R": [[2.14, 2.80, "seat"]]},
	"out": {".L": [[1.02, 1.62, "step"], [2.42, 2.88, "ground"]], ".R": [[1.72, 2.46, "ground"]]}}
const HOLDS := {"tuktuk": Vector3(0.55, 1.42, 0.79)}  # What the left hand holds on to where there is no door.
const OPEN := ["tuktuk"]  # No doors at all: one steps in from the side.

## How high an ankle is on the floor of the vehicle.
static func floor_of(kind: String) -> float:
	return Wheel.ankle_on(kind)

## Parts of a clip with the pace of each: up onto a step takes longer than into a low car.
static func parts(kind: String, from: float, to: float, a: float, b: float, pace: float) -> Array:
	var out := []
	for p: Array in ([[from, a, pace], [a, b, pace * 0.5], [b, to, pace * 0.8]] if STEPS.has(kind) else [[from, to, pace]]):
		if p[1] > maxf(p[0], from) + 0.01:
			out.append([maxf(p[0], from), p[1], p[2]])
	return out

## Where an ankle has to be that the recording has at `at`. `planted` is the x of the foot outside.
static func ankle(kind: String, wide: float, planted: float, side: String, at: Vector3) -> Vector3:
	var least := floor_of(kind)
	var begin := minf(wide + 0.10, planted - 0.07)
	var x := at.x
	var over := least + 0.07  # The sill.
	var need := lerpf(0.0, over, clampf((begin - x) / 0.14, 0.0, 1.0)) if x > begin - 0.14 else lerpf(over, least, clampf((begin - 0.24 - x) / 0.15, 0.0, 1.0))
	at.y = maxf(at.y, maxf(need, 0.07))
	return at

## The feet of somebody who climbs into a high cab or out of it, or null for a low vehicle.
static func climb(kind: String, way: String, model: Node3D, ground: float) -> Climb:
	return Climb.new(kind, way, model, ground) if STEPS.has(kind) else null

## Up by the step the floor is nearly a metre above the ground. Led by where the recording has the foot it would shoot up at the
## sill, so here every foot goes its own way from one place to the next in the time it has.
class Climb extends RefCounted:
	var ways: Dictionary
	var places := {}
	var from := {}
	var least := 0.0
	var inside := false

	func _init(kind: String, way: String, model: Node3D, ground: float) -> void:
		ways = WAYS[way]
		inside = way == "out"
		least = ground + 0.075
		var p := Wheel.pose(model, kind)
		var scale := Look.height(model) * model.scale
		for side: String in [".L", ".R"]:
			places["step" + side] = STEPS[kind]["at"]
			places["seat" + side] = Wheel.root(model, kind) + (p["leg_l" if side == ".L" else "leg_r"]["to"] as Vector3) * scale

	## Where the ankle is at `now` of the clip, when the recording has it at `seen`.
	func at(side: String, now: float, seen: Vector3) -> Vector3:
		seen.y = maxf(seen.y, least)
		var out: Vector3 = places["seat" + side] if inside else seen
		for w: Array in ways[side]:
			if now < w[0]:
				break
			var key := "%s %s" % [side, w[2]]
			if not from.has(key):
				from[key] = out
			var to: Vector3 = seen if w[2] == "ground" else places[w[2] + side]
			out = Strides.swung(from[key], to, clampf((now - w[0]) / (w[1] - w[0]), 0.0, 1.0))
		return out
