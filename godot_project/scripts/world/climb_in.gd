extends RefCounted
## The feet on the way into a vehicle and out again. The recordings "car_in" and "car_out" were made with a low car; this leads
## each foot over the sill and onto the floor of the vehicle that is really there, and onto the step of one with a high cab.
## All in metres in the space of the vehicle, for a door on the left. Used by rides.gd, for anybody.

const Wheel := preload("res://scripts/world/wheel.gd")

## A high cab: where the ankle is on the step, how far the body rises on it, and how far ahead it leans to get there.
const STEPS := {"truck": {"at": Vector3(1.0, 0.535, 2.62), "lift": 0.40, "ahead": 0.42}}
const HOLDS := {"tuktuk": Vector3(0.55, 1.42, 0.79)}  # What the left hand holds on to where there is no door.
const OPEN := ["tuktuk"]  # No doors at all: one steps in from the side.

## How high an ankle is on the floor of the vehicle.
static func floor_of(kind: String) -> float:
	return (Wheel.AT[kind][0] as Vector3).y - 0.11

## Parts of a clip with the pace of each: up onto a step takes longer than into a low car.
static func parts(kind: String, from: float, to: float, a: float, b: float, pace: float) -> Array:
	var out := []
	for p: Array in ([[from, a, pace], [a, b, pace * 0.5], [b, to, pace * 0.8]] if STEPS.has(kind) else [[from, to, pace]]):
		if p[1] > maxf(p[0], from) + 0.01:
			out.append([maxf(p[0], from), p[1], p[2]])
	return out

## Where an ankle has to be that the recording has at `at`. `planted` is the x of the foot outside. `on` is how much the left foot is on the step.
static func ankle(kind: String, wide: float, planted: float, side: String, at: Vector3, on: float) -> Vector3:
	var least := floor_of(kind)
	var begin := minf(wide + 0.10, planted - 0.07)
	var x := at.x
	var over := least + 0.07  # The sill.
	var need := lerpf(0.0, over, clampf((begin - x) / 0.14, 0.0, 1.0)) if x > begin - 0.14 else lerpf(over, least, clampf((begin - 0.24 - x) / 0.15, 0.0, 1.0))
	at.y = maxf(at.y, maxf(need, 0.07))
	if side == ".L" and on > 0.0 and STEPS.has(kind):
		at = at.lerp(STEPS[kind]["at"], on)
		at.y += sin(on * PI) * 0.10
	return at
