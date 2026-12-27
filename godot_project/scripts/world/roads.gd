extends RefCounted
## The roads of the city. A node is Vector2i(column, row), and a road joins two nodes. Behind these functions stands a net of
## lines, see road_graph.gd: the old city is a grid in it, and roads of the bigger world may bend and meet at any angle.
## Streets, traffic and people on foot all read the city from here. Nodes 0 to 4 are the neighbourhood
## of the story. The open city adds two more on every side, with a bridge to the south bank.

const Graph := preload("res://scripts/world/road_graph.gd")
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

## The part of the island that one can walk into: Crescent Heights, north of the ring line. x, z and size.
const OPEN := Rect2(-404, -684, 806, 460)

static var _nets := {}  # The neighbourhood (false) and the whole city (true).
static var _other: Graph  # Another net in place of the city, such as the island.

static func net() -> Graph:
	if _other:
		return _other
	if not _nets.has(wide):
		_nets[wide] = Graph.from_files(grid(true), OPEN) if wide else grid(false)
	return _nets[wide]

## Only the old city, without the roads of the island.
static func city() -> Graph:
	if not wide:
		return net()
	if not _nets.has("city"):
		_nets["city"] = grid(true)
	return _nets["city"]

## Lets everybody drive and walk on another net. Null brings the city back.
static func use(g: Graph) -> void:
	_other = g

## The old city as a net. Its roads are straight, and its junctions reach 6 m into each road.
static func grid(whole: bool) -> Graph:
	var g := Graph.new()
	var low := -EXTRA if whole else 0
	var high := 4 + EXTRA if whole else 4
	var road := func(a: Vector2i, b: Vector2i) -> bool:
		return mini(b.x, b.y) >= low and maxi(b.x, b.y) <= high and not _listed(MISSING, a, b) and not (whole and _listed(NO_ROAD, a, b))
	for x in range(low, high + 1):
		for z in range(low, high + 1):
			var n := Vector2i(x, z)
			if DIRS.any(func(d: Vector2i) -> bool: return road.call(n, n + d)):
				g.add_node(n, Vector3(COLUMNS[x + EXTRA], 0, ROWS[z + EXTRA]))
	for n: Vector2i in g.nodes:
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			if road.call(n, n + d):
				g.join(n, n + d, PackedVector2Array(), {"open": not _listed(CLOSED, n, n + d), "bridge": mini(n.y, (n + d).y) == 4 and maxi(n.y, (n + d).y) == 5})
	for n: Vector2i in g.nodes:  # North, east, south, west: the order in which lights take turns.
		var sorted := {}
		for d in DIRS:
			if g.links[n].has(n + d):
				sorted[n + d] = g.links[n][n + d]
		g.links[n] = sorted
	g.finish()
	return g

static func _listed(list: Array, a: Vector2i, b: Vector2i) -> bool:
	return list.any(func(e: Array) -> bool: return (e[0] == a and e[1] == b) or (e[0] == b and e[1] == a))

static func at(n: Vector2i) -> Vector3:
	return net().places[n] if net().places.has(n) else Vector3(COLUMNS[n.x + EXTRA], 0, ROWS[n.y + EXTRA])

static func exists(n: Vector2i) -> bool:
	return n in nodes()

static func has_road(a: Vector2i, b: Vector2i) -> bool:
	return net().way(a, b) != null

static func bridge(a: Vector2i, b: Vector2i) -> bool:
	return has_road(a, b) and net().way(a, b).bridge

static func open(a: Vector2i, b: Vector2i) -> bool:
	return has_road(a, b) and net().way(a, b).open

static func nodes() -> Array[Vector2i]:
	return net().nodes

## Every road once, as [node, node]. In the old city they run east or south.
static func edges() -> Array:
	return net().edges

static func neighbours(n: Vector2i) -> Array[Vector2i]:
	return net().free[n]

## Which way the road from a to b goes, `s` metres after the junction at a.
static func heading(a: Vector2i, b: Vector2i, s := 0.0) -> Vector3:
	var w := net().way(a, b)
	return w.heading(w.trim_a + s)

static func right_of(d: Vector3) -> Vector3:
	return Vector3(-d.z, 0, d.x)

## Without the parts that belong to the junctions.
static func length(a: Vector2i, b: Vector2i) -> float:
	return net().way(a, b).length()

## Half the width of a road.
static func half(a: Vector2i, b: Vector2i) -> float:
	return net().way(a, b).half

## A point on the right-hand lane from a to b. `s` runs from 0 to length(a, b).
static func lane(a: Vector2i, b: Vector2i, s: float) -> Vector3:
	return net().way(a, b).lane(s)

## The lane that passes closest to a point, as [a, b, s].
static func nearest_lane(p: Vector3) -> Array:
	var best := []
	var best_far := INF
	var flat := Vector2(p.x, p.z)
	for e: Array in edges():
		var w := net().way(e[0], e[1])
		if not w.open or flat.distance_to(flat.clamp(w.box.position, w.box.end)) - w.half > best_far:
			continue
		for way: Graph.Way in [w, net().way(e[1], e[0])]:
			var s := clampf((float((p - way.from).dot(way.dir)) if way.straight else float(way.closest(flat)[2])) - way.trim_a, 4.0, maxf(way.length() - 6.0, 4.0))
			var far := way.lane(s).distance_to(Vector3(p.x, 0, p.z))
			if far < best_far:
				best_far = far
				best = [way.a, way.b, s]
	return best

## Metres from a point to the edge of the nearest road, less than 0 on the road itself. Closed roads count too.
static func edge_far(p: Vector3) -> float:
	return net().closest(Vector2(p.x, p.z), false, true)[0]

## All roads as short straight pieces, [from, to]. A straight road is one piece.
static func pieces() -> Array:
	var out := []
	for e: Array in edges():
		var line := net().way(e[0], e[1]).line
		for i in line.size() - 1:
			out.append([Vector3(line[i].x, 0, line[i].y), Vector3(line[i + 1].x, 0, line[i + 1].y)])
	return out

## The junction that a point lies in, or null.
static func junction_at(p: Vector3) -> Variant:
	for n in nodes():
		var to := p - at(n)
		if maxf(absf(to.x), absf(to.z)) < 5.0:
			return n
	return null

## The node behind somebody who goes in direction `d` through the junction n, or null when no road fits.
static func came_from(n: Vector2i, d: Vector3) -> Variant:
	for m in neighbours(n):
		if heading(m, n, length(m, n)).dot(d) > 0.866:
			return m
	return null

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
