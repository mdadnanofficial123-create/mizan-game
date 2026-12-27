extends Node
## Where the open part of the island ends for now. Every road that goes on is closed for the eye with rails, signs and cones, vehicles
## slow down before it by themselves, and nobody runs into a wall that cannot be seen. When a district opens, Roads.OPEN grows and
## all of this moves along.

const Roads := preload("res://scripts/world/roads.gd")
const StreetKit := preload("res://scripts/world/street_kit.gd")
const Loose := preload("res://scripts/world/loose.gd")
const CITY := 226.0  # Half the width of the way back into the city.
const BEFORE := 5.0  # The rails stand this far before the end.

var said := 0.0
var places: Array[Vector3] = []  # Where a road is closed, for the tests.

func setup(w: Node3D, ribbons: RefCounted) -> void:
	var near := Roads.OPEN.grow(30.0)
	for i in ribbons.edges.size():
		var kind: String = ribbons.edges[i]["kind"]
		var long: float = ribbons.long(i)
		var s := 0.0
		var was: Vector2 = ribbons.point(i, 0.0)
		while s < long:
			var step := minf(4.0, long - s + 0.01)
			var p: Vector2 = ribbons.point(i, minf(s + step, long))
			if near.has_point(p) and _in(p) != _in(was) and not (absf(p.x) < CITY and p.y > Roads.OPEN.end.y - 8.0):
				var out := 1.0 if _in(was) else -1.0  # Along the road or against it.
				var at := clampf(s - out * BEFORE, 1.0, long - 1.0)
				_close(w, ribbons.point(i, at), ribbons.heading(i, at) * out, float(ribbons.kinds[kind]["half"]))
			was = p
			s += step
	StreetKit.draw(w)

func _in(p: Vector2) -> bool:
	return Roads.OPEN.has_point(p)

func _close(w: Node3D, at: Vector2, out: Vector2, half: float) -> void:
	var o := Vector3(out.x, 0, out.y)
	var x := Vector3.UP.cross(o)
	var c := Vector3(at.x, 0, at.y)
	places.append(c)
	var count := maxi(1, ceili(half * 2.0 / 4.0))
	var wide := half * 2.0 / count
	for k in count:
		StreetKit.stand(w, "rail", [["guard", Transform3D(Basis.from_scale(Vector3(wide / 4.0, 1, 1)), Vector3.ZERO)]], Transform3D(Basis(x, Vector3.UP, o), c + x * (-half + (k + 0.5) * wide)), Vector3(wide, 0.76, 0.3), Vector3(0, 0.38, 0))
	for side: float in [-1.0, 1.0]:  # The signs look at those who come.
		StreetKit.stand(w, "sign", [["sign_noentry", Transform3D(Basis(-x, Vector3.UP, -o), Vector3.ZERO)]], Transform3D(Basis.IDENTITY, c - o * 0.9 + x * side * (half - 0.5)), Vector3(0.1, 2.7, 0.1), Vector3(0, 1.35, 0))
	for k in 4:
		Loose.cone(w, c - o * 2.2 + x * (-half + (k + 0.5) * half / 2.0))

## Metres from `p` along `way` to where the open part ends.
static func room(p: Vector3, way: Vector3) -> float:
	var open := Roads.OPEN
	if p.z > open.end.y or not Roads.wide:
		return INF
	var best := INF
	if absf(way.x) > 0.01:
		best = maxf(0.0, ((open.end.x if way.x > 0.0 else open.position.x) - p.x) / way.x)
	if way.z < -0.01:
		best = minf(best, maxf(0.0, (open.position.y - p.z) / way.z))
	elif way.z > 0.01:
		var far := maxf(0.0, (open.end.y - p.z) / way.z)
		if absf(p.x + way.x * far) > CITY:
			best = minf(best, far)
	return best

## Called in each step for whoever moves. Says why it does not go on.
func mind(game: Node3D, p: Vector3, way: Vector3, reach: float) -> float:
	var r := room(p, way)
	if r < reach and Time.get_ticks_msec() / 1000.0 - said > 12.0:
		said = Time.get_ticks_msec() / 1000.0
		game.hud.show_toast("The road is closed here. The next part of the island is not open yet.", 4.0)
	return r
