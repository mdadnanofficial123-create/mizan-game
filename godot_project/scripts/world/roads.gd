extends RefCounted
## The road grid of the city. A node is Vector2i(column, row), and a road joins two neighbouring nodes.
## Streets, traffic and people on foot all read the city from here. Nodes 0 to 4 are the neighbourhood
## of the story. The open city adds two more on every side, with a bridge to the south bank.

const COLUMNS: Array[float] = [-208.0, -148.0, -88.0, -39.5, 0.0, 39.5, 88.0, 148.0, 208.0]
const ROWS: Array[float] = [-208.0, -148.0, -88.0, -39.5, 0.0, 39.5, 88.0, 160.0, 220.0]
const EXTRA := 2
const HALF := 3.5  # Half the width of a road.
const WALK := 5.0  # People walk this far from the middle of the road.
const MISSING := [[Vector2i(1, 3), Vector2i(1, 4)]]  # The big park lies here.
const CLOSED := [[Vector2i(2, 2), Vector2i(3, 2)]]  # Road works: no traffic.
## Squares without roads inside, and the river, which only two bridges cross.
const NO_ROAD := [[Vector2i(-1, -1), Vector2i(-2, -1)], [Vector2i(-1, -1), Vector2i(0, -1)], [Vector2i(-1, -1), Vector2i(-1, -2)], [Vector2i(-1, -1), Vector2i(-1, 0)],
	[Vector2i(1, -1), Vector2i(0, -1)], [Vector2i(1, -1), Vector2i(2, -1)], [Vector2i(1, -1), Vector2i(1, -2)], [Vector2i(1, -1), Vector2i(1, 0)],
	[Vector2i(-2, 4), Vector2i(-2, 5)], [Vector2i(-1, 4), Vector2i(-1, 5)], [Vector2i(1, 4), Vector2i(1, 5)], [Vector2i(2, 4), Vector2i(2, 5)], [Vector2i(3, 4), Vector2i(3, 5)], [Vector2i(5, 4), Vector2i(5, 5)], [Vector2i(6, 4), Vector2i(6, 5)],
	[Vector2i(-1, 5), Vector2i(-1, 6)], [Vector2i(1, 5), Vector2i(1, 6)], [Vector2i(3, 5), Vector2i(3, 6)], [Vector2i(5, 5), Vector2i(5, 6)]]
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

static var wide := false  # The whole city, or only the neighbourhood.

static func at(n: Vector2i) -> Vector3:
	return Vector3(COLUMNS[n.x + EXTRA], 0, ROWS[n.y + EXTRA])

static func exists(n: Vector2i) -> bool:
	var low := -EXTRA if wide else 0
	var high := 4 + EXTRA if wide else 4
	return n.x >= low and n.y >= low and n.x <= high and n.y <= high

static func _listed(list: Array, a: Vector2i, b: Vector2i) -> bool:
	return list.any(func(e: Array) -> bool: return (e[0] == a and e[1] == b) or (e[0] == b and e[1] == a))

static func has_road(a: Vector2i, b: Vector2i) -> bool:
	return exists(a) and exists(b) and not _listed(MISSING, a, b) and not (wide and _listed(NO_ROAD, a, b))

static func bridge(a: Vector2i, b: Vector2i) -> bool:
	return mini(a.y, b.y) == 4 and maxi(a.y, b.y) == 5

static func open(a: Vector2i, b: Vector2i) -> bool:
	return has_road(a, b) and not _listed(CLOSED, a, b)

static func nodes() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x in range(-EXTRA, 5 + EXTRA):
		for z in range(-EXTRA, 5 + EXTRA):
			var n := Vector2i(x, z)
			if DIRS.any(func(d: Vector2i) -> bool: return has_road(n, n + d)):
				out.append(n)
	return out

## Every road once, as [node, node] running east or south.
static func edges() -> Array:
	var out := []
	for n in nodes():
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			if has_road(n, n + d):
				out.append([n, n + d])
	return out

static func neighbours(n: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d in DIRS:
		if open(n, n + d):
			out.append(n + d)
	return out

static func heading(a: Vector2i, b: Vector2i) -> Vector3:
	return (at(b) - at(a)).normalized()

static func right_of(d: Vector3) -> Vector3:
	return Vector3(-d.z, 0, d.x)

static func length(a: Vector2i, b: Vector2i) -> float:
	return at(a).distance_to(at(b)) - 12.0

## A point on the right-hand lane from a to b. `s` runs from 0 to length(a, b).
static func lane(a: Vector2i, b: Vector2i, s: float) -> Vector3:
	var d := heading(a, b)
	return at(a) + d * (6.0 + s) + right_of(d) * 1.75

## The lane that passes closest to a point, as [a, b, s].
static func nearest_lane(p: Vector3) -> Array:
	var best := []
	var best_far := INF
	for e: Array in edges():
		if not open(e[0], e[1]):
			continue
		for way: Array in [e, [e[1], e[0]]]:
			var d := heading(way[0], way[1])
			var s := clampf((p - at(way[0])).dot(d) - 6.0, 4.0, length(way[0], way[1]) - 6.0)
			var far := lane(way[0], way[1], s).distance_to(Vector3(p.x, 0, p.z))
			if far < best_far:
				best_far = far
				best = [way[0], way[1], s]
	return best

## Nodes to drive through after leaving a towards b, ending with the road c to d. No U-turns.
static func route(a: Vector2i, b: Vector2i, c: Vector2i, d: Vector2i) -> Array[Vector2i]:
	var queue := [[a, b]]
	var came := {[a, b]: null}
	while queue.size() > 0:
		var e: Array = queue.pop_front()
		if e[0] == c and e[1] == d and came[e] != null:
			var out: Array[Vector2i] = []
			var walk: Variant = e
			while walk != null:
				out.push_front(walk[1])
				walk = came[walk]
			return out
		for n in neighbours(e[1]):
			var next := [e[1], n]
			if n != e[0] and not came.has(next):
				came[next] = e
				queue.append(next)
	return []
