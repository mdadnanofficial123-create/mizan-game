extends RefCounted
## Roads as a net of lines, straight or curved, that meet at any angle. roads.gd answers from one of these, so nobody else needs
## to know it. A node is a Vector2i: the old city keeps its column and row, places of the bigger world get (number, ISLAND).
## data/world/streets.json is read by from_files(). Places on the ground are Vector2(x, z) in here.

const ISLAND := 1000  # The y of every node that is not in the old city.
const HALFWAY := 1001  # The same for the middle of a road that is the second one between its two junctions.
const STEP := 4.0  # Metres between two points of a curve.
const REACH := 24.0  # No junction goes farther than this into a road.
const CELL := 128.0

## An avenue that leaves the old city widens between these metres, from the width of a street there to its own.
const FLARE := Vector2(6.5, 24.0)
const OLD_LANE := 1.75

## One road, seen by somebody who goes from a to b.
class Way:
	var a: Vector2i
	var b: Vector2i
	var from: Vector3
	var dir: Vector3  # From end to end. For a straight road this is its heading everywhere.
	var line: PackedVector2Array  # Only the two ends for a straight road.
	var marks: PackedFloat32Array  # Metres from a at each point of the line.
	var straight := true
	var long := 0.0
	var trim_a := 6.0  # So much at each end belongs to the junction.
	var trim_b := 6.0
	var half := 3.5
	var walk := 1.5
	var lanes := 2
	var kind := "street"
	var called := ""
	var open := true  # Traffic may use it.
	var bridge := false
	var flare_a := false  # It leaves the old city at a, as narrow as the streets there, see FLARE.
	var flare_b := false
	var box: Rect2

	func length() -> float:
		return long - trim_a - trim_b

	## The middle of the road, `m` metres after a.
	func point(m: float) -> Vector2:
		var k := clampi(marks.bsearch(clampf(m, 0.0, long)) - 1, 0, marks.size() - 2)
		return line[k].lerp(line[k + 1], (m - marks[k]) / maxf(marks[k + 1] - marks[k], 0.001))

	## Which way the road goes there.
	func heading(m: float) -> Vector3:
		if straight:
			return dir
		var d := (point(minf(m + 1.0, long)) - point(maxf(m - 1.0, 0.0))).normalized()
		return Vector3(d.x, 0, d.y)

	## The middle of the outer lane on the right, `s` metres after the junction at a.
	func lane(s: float) -> Vector3:
		var side := half * (1.0 - 1.0 / maxf(lanes, 1.0))
		if flare_a:
			side = lerpf(OLD_LANE, side, smoothstep(FLARE.x, FLARE.y, trim_a + s))
		if flare_b:
			side = lerpf(OLD_LANE, side, smoothstep(FLARE.x, FLARE.y, long - trim_a - s))
		if straight:
			return from + dir * (trim_a + s) + Vector3(-dir.z, 0, dir.x) * side
		var m := clampf(trim_a + s, 0.0, long)
		var p := point(m)
		var d := heading(m)
		return Vector3(p.x, 0, p.y) + Vector3(-d.z, 0, d.x) * side

	## The nearest point of the middle line: [distance, point, metres after a].
	func closest(p: Vector2) -> Array:
		var best := [INF, p, 0.0]
		for i in line.size() - 1:
			var q := Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
			var far := q.distance_to(p)
			if far < best[0]:
				best = [far, q, marks[i] + line[i].distance_to(q)]
		return best

	## The points of the line between two places on it, without the places themselves. Empty for a straight road.
	func between(from_m: float, to_m: float) -> PackedVector2Array:
		var out := PackedVector2Array()
		for i in range(1, line.size() - 1):
			if marks[i] > minf(from_m, to_m) + 0.5 and marks[i] < maxf(from_m, to_m) - 0.5:
				out.append(line[i])
		if from_m > to_m:
			out.reverse()
		return out

var nodes: Array[Vector2i] = []
var places := {}  # node: Vector3
var edges := []  # Every road once, as [node, node].
var links := {}  # node: {node: Way}
var free := {}  # node: the nodes that traffic can go to from there.
var cells := {}  # Tile: the roads that touch it, so that a search does not look at the whole island.

static func right(d: Vector2) -> Vector2:
	return Vector2(-d.y, d.x)

## A soft curve through the points of a road in streets.json.
static func curve(points: Array) -> PackedVector2Array:
	var p := PackedVector2Array()
	for q: Array in points:
		p.append(Vector2(q[0], q[1]))
	var out := PackedVector2Array()
	for i in p.size() - 1:
		var a := p[maxi(i - 1, 0)]
		var d := p[mini(i + 2, p.size() - 1)]
		var long := p[i].distance_to(p[i + 1])
		var many := maxi(1, roundi(long / STEP))
		for k in many:
			out.append(p[i].cubic_interpolate_in_time(p[i + 1], a, d, float(k) / many, long, -a.distance_to(p[i]) if i > 0 else -1.0, long + (p[i + 1].distance_to(d) if i + 2 < p.size() else 1.0)))
	out.append(p[-1])
	return out

static func measure(line: PackedVector2Array) -> PackedFloat32Array:
	var m := PackedFloat32Array([0.0])
	for i in line.size() - 1:
		m.append(m[i] + line[i].distance_to(line[i + 1]))
	return m

## How far a junction reaches into each of its roads: past the place where the edges of two neighbours meet, and round the corner.
## `arms` are {way, half, walk, long}; they are put in the order of the compass and get a "trim".
static func trim(arms: Array) -> void:
	arms.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["way"] as Vector2).angle() < (b["way"] as Vector2).angle())
	for a: Dictionary in arms:
		a["trim"] = 1.5 if arms.size() < 3 else 4.0
	if arms.size() > 1:
		for i in arms.size():
			var a: Dictionary = arms[i]
			var b: Dictionary = arms[(i + 1) % arms.size()]
			var turn := fposmod((a["way"] as Vector2).angle_to(b["way"]), TAU)
			if turn > 2.9 or turn < 0.1:
				continue
			var hit: Variant = Geometry2D.line_intersects_line(right(a["way"]) * a["half"], a["way"], -right(b["way"]) * b["half"], b["way"])
			if hit != null:
				var round_ := maxf(a["walk"], b["walk"]) + 1.6
				a["trim"] = maxf(a["trim"], (hit as Vector2).dot(a["way"]) + round_)
				b["trim"] = maxf(b["trim"], (hit as Vector2).dot(b["way"]) + round_)
	for a: Dictionary in arms:
		a["trim"] = minf(minf(a["trim"], REACH), a["long"] * 0.46)  # Roads that part at a sharp angle lie beside each other for a long way.

func add_node(n: Vector2i, at: Vector3) -> void:
	nodes.append(n)
	places[n] = at
	links[n] = {}

## A road between two nodes. Without a line it is straight.
func join(a: Vector2i, b: Vector2i, line := PackedVector2Array(), more := {}) -> Way:
	edges.append([a, b])
	var out: Way
	for back: bool in [true, false]:
		var w := Way.new()
		w.a = b if back else a
		w.b = a if back else b
		w.from = places[w.a]
		w.dir = (places[w.b] - places[w.a]).normalized()
		w.straight = line.is_empty()
		w.line = PackedVector2Array([Vector2(w.from.x, w.from.z), Vector2(places[w.b].x, places[w.b].z)]) if line.is_empty() else line.duplicate()
		if back and not line.is_empty():
			w.line.reverse()
		w.marks = measure(w.line)
		w.long = places[w.a].distance_to(places[w.b]) if w.straight else w.marks[-1]
		w.box = Rect2(w.line[0], Vector2.ZERO)
		for p in w.line:
			w.box = w.box.expand(p)
		for k: String in more:
			w.set(k, more[k])
		links[w.a][w.b] = w
		out = w
	for x in range(floori(out.box.position.x / CELL), floori(out.box.end.x / CELL) + 1):
		for z in range(floori(out.box.position.y / CELL), floori(out.box.end.y / CELL) + 1):
			(cells.get_or_add(Vector2i(x, z), []) as Array).append(out)
	return out

## Call this when all roads are joined.
func finish() -> void:
	for n in nodes:
		var to: Array[Vector2i] = []
		for m: Vector2i in links[n]:
			if links[n][m].open:
				to.append(m)
		free[n] = to

## The open roads that come within `reach` of a point, each once, as [node, node].
func near(p: Vector2, reach: float) -> Array:
	var out := {}
	var low := Vector2i(((p - Vector2.ONE * reach) / CELL).floor())
	var high := Vector2i(((p + Vector2.ONE * reach) / CELL).floor())
	for x in range(low.x, high.x + 1):
		for z in range(low.y, high.y + 1):
			for w: Way in cells.get(Vector2i(x, z), []):
				if w.open and p.distance_to(p.clamp(w.box.position, w.box.end)) < reach:
					out[w] = [w.a, w.b]
	return out.values()

func way(a: Vector2i, b: Vector2i) -> Way:
	return links[a].get(b) if links.has(a) else null

## The road closest to a point: [distance, point, Way, metres after Way.a]. Far away from all roads it still finds the nearest.
## The distance is that to the middle of the road, or to its edge (less than 0 on the road) when `edge` is asked for.
func closest(p: Vector2, only_open := true, edge := false) -> Array:
	var best := [INF, p, null, 0.0]
	var mid := Vector2i((p / CELL).floor())
	var seen := {}
	for ring in 60:
		if best[0] < (ring - 1) * CELL - 20.0:
			break
		for x in range(-ring, ring + 1):
			for z: int in (range(-ring, ring + 1) if absi(x) == ring else ([-ring, ring] if ring > 0 else [0])):
				for w: Way in cells.get(mid + Vector2i(x, z), []):
					if seen.has(w) or (only_open and not w.open) or p.distance_to(p.clamp(w.box.position, w.box.end)) - (w.half if edge else 0.0) > best[0]:
						continue
					seen[w] = true
					var hit := w.closest(p)
					if edge:
						hit[0] -= w.half
					if hit[0] < best[0]:
						best = [hit[0], hit[1], w, hit[2]]
	return best

## The roads of the old city from `old`, and those of the island from data/world: all of them, or only what lies in `area`.
static func from_files(old: RefCounted, area := Rect2()) -> RefCounted:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/layout.json"))
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/streets.json"))
	var g: RefCounted = old
	var kinds: Dictionary = layout["road_kinds"]
	var name_of := {}  # Number in the file: node.
	for e: Dictionary in data["edges"]:
		if e.has("old"):  # "column,row>column,row"
			var ends: PackedStringArray = str(e["old"]).split(">")
			for i in 2:
				var c := ends[i].split(",")
				# The file may have turned the road round, so the place decides which end is which.
				var n := Vector2i(int(c[0]), int(c[1]))
				var at: Vector3 = g.places[n]
				var a: Array = data["nodes"][int(e["a"])]
				name_of[int(e["a"] if Vector2(a[0], a[1]).distance_to(Vector2(at.x, at.z)) < 1.0 else e["b"])] = n
	for i in data["nodes"].size():
		if not name_of.has(i) and (not area.has_area() or area.has_point(Vector2(data["nodes"][i][0], data["nodes"][i][1]))):
			name_of[i] = Vector2i(i, ISLAND)
			g.add_node(name_of[i], Vector3(data["nodes"][i][0], 0, data["nodes"][i][1]))
	var arms := {}
	for number in data["edges"].size():
		var e: Dictionary = data["edges"][number]
		if e.has("old") or not name_of.has(int(e["a"])) or not name_of.has(int(e["b"])):
			continue
		if area.has_area() and not e["line"].all(func(q: Array) -> bool: return area.grow(20.0).has_point(Vector2(q[0], q[1]))):
			continue
		var a: Vector2i = name_of[int(e["a"])]
		var b: Vector2i = name_of[int(e["b"])]
		var k: Dictionary = kinds[e["kind"]]
		var more := {"half": float(k["half"]), "walk": float(k["walk"]), "lanes": int(k["lanes"]), "kind": e["kind"], "called": e["name"], "bridge": e.has("bridge"), "open": int(k["lanes"]) >= 2}
		var line := curve(e["line"])
		var parts := [[a, b, line]]
		if g.links[a].has(b):  # Two ways round the same block. A road is known by its two ends, so this one gets a node halfway.
			var mid := Vector2i(number, HALFWAY)
			var m := line.size() / 2
			if line.size() < 3:
				line = PackedVector2Array([line[0], (line[0] + line[-1]) / 2.0, line[-1]])
				m = 1
			g.add_node(mid, Vector3(line[m].x, 0, line[m].y))
			parts = [[a, mid, line.slice(0, m + 1)], [mid, b, line.slice(m)]]
		for part: Array in parts:
			g.join(part[0], part[1], part[2], more)
			for w: Way in [g.links[part[0]][part[1]], g.links[part[1]][part[0]]]:
				var d: Vector2 = (w.point(7.0) - w.point(0.0)).normalized()
				(arms.get_or_add(w.a, []) as Array).append({"way": d, "half": w.half, "walk": w.walk, "long": w.long, "to": w.b})
	for n: Vector2i in arms:
		var all: Array = arms[n].duplicate()
		if n.y < ISLAND:  # Roads of the old city that meet here. They keep their own junctions.
			for m: Vector2i in g.links[n]:
				if m.y < ISLAND:
					var w: Way = g.links[n][m]
					all.append({"way": Vector2(w.dir.x, w.dir.z), "half": w.half, "walk": w.walk, "long": w.long, "to": m})
		trim(all)
		for a: Dictionary in all:
			if n.y >= ISLAND or a["to"].y >= ISLAND:
				g.links[n][a["to"]].flare_a = n.y < ISLAND
				g.links[a["to"]][n].flare_b = n.y < ISLAND
				g.links[n][a["to"]].trim_a = a["trim"]
				g.links[a["to"]][n].trim_b = a["trim"]
	g.finish()
	return g
