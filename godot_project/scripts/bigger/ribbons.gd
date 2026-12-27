extends RefCounted
## Curved roads with kerbs and pavements, and junctions where any number of them meet at any angle.
## Reads data/world/streets.json. All places on the ground are Vector2(x, z). Each piece belongs to one tile of the world.
## All is as flat as in the old city: the road lies at the height of the pavement, with a low kerb between them.

const Kit := preload("res://scripts/world/kit.gd")
const Roads := preload("res://scripts/world/roads.gd")
const Lines := preload("res://scripts/world/street_line.gd")
const Graph := preload("res://scripts/world/road_graph.gd")
const Streets := preload("res://scripts/world/streets.gd")
const DEEP := 0.012
const CITY_END := 5.8  # Here the corners of the old city end, see street_ground.gd.
const OLD_HALF := 3.5  # Roads that leave the old city begin as narrow as the streets there.
const STEP := 4.0

var kinds: Dictionary
var nodes: Array
var edges: Array
var tile := 128.0
var arms := {}  # node: [{edge, end, way, half, walk}] in the order of the compass
var curves: Array[PackedVector2Array] = []
var marks: Array[PackedFloat32Array] = []  # Metres from the start at each point of a curve.
var trims := []  # For each road, how much of it belongs to the junction at each end.
var runs := {}  # tile: [[road, from metre, to metre]]
var spots := {}  # tile: [node]
var old := {}  # Junctions of the old city. The city draws them, and its own roads.

static func right(d: Vector2) -> Vector2:
	return Vector2(-d.y, d.x)

func _init(layout: Dictionary, streets: Dictionary) -> void:
	kinds = layout["road_kinds"]
	tile = layout["tile"]
	nodes = streets["nodes"]
	edges = streets["edges"]
	for e: Dictionary in edges:
		if e.has("old"):
			old[int(e["a"])] = true
			old[int(e["b"])] = true
	for i in edges.size():
		var e: Dictionary = edges[i]
		_curve(e["line"])
		trims.append([0.0, 0.0])
		for end in 2:
			var way := (point(i, 7.0) - point(i, 0.0)) if end == 0 else (point(i, long(i) - 7.0) - point(i, long(i)))
			(arms.get_or_add(int(e["a"] if end == 0 else e["b"]), []) as Array).append({"edge": i, "end": end, "way": way.normalized(), "half": float(kinds[e["kind"]]["half"]), "walk": float(kinds[e["kind"]]["walk"])})
	for n: int in arms:
		_trim(n)
		if not old.has(n):
			(spots.get_or_add(key(Vector2(nodes[n][0], nodes[n][1])), []) as Array).append(n)
	for i in edges.size():
		if not edges[i].has("old"):
			_cut(i)

func key(p: Vector2) -> Vector2i:
	return Vector2i((p / tile).floor())

func _curve(line: Array) -> void:
	curves.append(Graph.curve(line))
	marks.append(Graph.measure(curves[-1]))

func long(i: int) -> float:
	return marks[i][-1]

func point(i: int, s: float) -> Vector2:
	var m := marks[i]
	var k := clampi(m.bsearch(clampf(s, 0.0, m[-1])) - 1, 0, m.size() - 2)
	return curves[i][k].lerp(curves[i][k + 1], clampf((s - m[k]) / maxf(m[k + 1] - m[k], 0.001), 0.0, 1.0))

func heading(i: int, s: float) -> Vector2:
	return (point(i, s + 1.0) - point(i, s - 1.0)).normalized()

## Half the width of a road at metre s.
func half_at(i: int, s: float) -> float:
	var half: float = kinds[edges[i]["kind"]]["half"]
	if old.has(int(edges[i]["a"])):
		half = lerpf(OLD_HALF, half, smoothstep(Graph.FLARE.x, Graph.FLARE.y, s))
	if old.has(int(edges[i]["b"])):
		half = lerpf(OLD_HALF, half, smoothstep(Graph.FLARE.x, Graph.FLARE.y, long(i) - s))
	return half

func _trim(n: int) -> void:
	for a: Dictionary in arms[n]:
		a["long"] = long(a["edge"])
	Graph.trim(arms[n])
	for a: Dictionary in arms[n]:
		trims[a["edge"]][a["end"]] = 3.4 if old.has(n) else a["trim"]

## Shares a road between the tiles it runs through.
func _cut(i: int) -> void:
	var s: float = trims[i][0]
	var end: float = long(i) - trims[i][1]
	var from := s
	var here := key(point(i, s + 1.0))
	while s < end:
		s = minf(s + STEP, end)
		var next := key(point(i, minf(s + STEP * 0.5, end)))
		if next != here or s >= end:
			(runs.get_or_add(here, []) as Array).append([i, from, s])
			from = s
			here = next

# --- Shapes ------------------------------------------------------------------

## Triangles of one tile, by surface.
class Pile:
	var v := {}
	var n := {}
	func face(id: String, a: Vector3, b: Vector3, c: Vector3, up: Vector3) -> void:
		if not v.has(id):
			v[id] = PackedVector3Array()
			n[id] = PackedVector3Array()
		if (c - a).cross(b - a).dot(up) < 0.0:
			var t := b
			b = c
			c = t
		v[id].append(a)
		v[id].append(b)
		v[id].append(c)
		for i in 3:
			n[id].append(up)
	func quad(id: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, up: Vector3) -> void:
		face(id, a, b, c, up)
		face(id, a, c, d, up)

static func up3(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)

## The pavement along a line of points, and its outer edge. The kerb stones come from street_line.gd. `out` looks away from the road, `wide` is the pavement at each point.
static func _side(p: Pile, line: PackedVector2Array, out: PackedVector2Array, wide: PackedFloat32Array) -> void:
	for i in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		var oa := out[i]
		var ob := out[i + 1]
		if a.distance_to(b) < 0.01 or maxf(wide[i], wide[i + 1]) < 0.3:
			continue
		var back := -up3((oa + ob).normalized(), 0.0)
		p.quad("paving", up3(a, 0.0), up3(b, 0.0), up3(b + ob * wide[i + 1], 0.0), up3(a + oa * wide[i], 0.0), Vector3.UP)
		p.quad("kerb", up3(a + oa * wide[i], -0.3), up3(b + ob * wide[i + 1], -0.3), up3(b + ob * wide[i + 1], 0.0), up3(a + oa * wide[i], 0.0), -back)

func build_run(p: Pile, run: Array) -> void:
	var i: int = run[0]
	var kind: Dictionary = kinds[edges[i]["kind"]]
	var half: float = kind["half"]
	var alley: bool = edges[i]["kind"] in ["alley", "track"]
	var many := maxi(1, ceili((run[2] - run[1]) / STEP))
	var mid := PackedVector2Array()
	var side := PackedVector2Array()
	for k in many + 1:
		var s := lerpf(run[1], run[2], float(k) / many)
		mid.append(point(i, s))
		side.append(right(heading(i, s)))
	var y := 0.0 if alley else DEEP
	var broad := PackedFloat32Array()
	for k in many + 1:
		broad.append(half_at(i, lerpf(run[1], run[2], float(k) / many)))
	for k in many:
		p.quad("alley" if alley else "tar", up3(mid[k] - side[k] * broad[k], y), up3(mid[k + 1] - side[k + 1] * broad[k + 1], y), up3(mid[k + 1] + side[k + 1] * broad[k + 1], y), up3(mid[k] + side[k] * broad[k], y), Vector3.UP)
	if alley:
		return
	for s: float in [-1.0, 1.0]:
		var line := PackedVector2Array()
		var out := PackedVector2Array()
		var wide := PackedFloat32Array()
		for k in many + 1:
			line.append(mid[k] + side[k] * s * broad[k])
			out.append(side[k] * s)
			wide.append(kind["walk"])
		_side(p, line, out, wide)

## The ground of a junction with round corners, and the pavement along them.
func build_node(p: Pile, n: int, w: Node3D) -> void:
	var mid := Vector2(nodes[n][0], nodes[n][1])
	var list: Array = arms[n]
	var rim := PackedVector2Array()
	var ends := []
	for a: Dictionary in list:
		var i: int = a["edge"]
		var s: float = a["trim"] if a["end"] == 0 else long(i) - float(a["trim"])
		ends.append([point(i, s), heading(i, s) * (1.0 if a["end"] == 0 else -1.0), a["half"], a["walk"]])
	var soft := list.all(func(a: Dictionary) -> bool: return edges[a["edge"]]["kind"] in ["alley", "track"])
	for i in ends.size():
		var a: Array = ends[i]
		var b: Array = ends[(i + 1) % ends.size()]
		var from: Vector2 = a[0] + right(a[1]) * a[2]
		var to: Vector2 = b[0] - right(b[1]) * b[2]
		var pull := (from + to) / 2.0
		var hit: Variant = Geometry2D.line_intersects_line(from, a[1], to, b[1])
		if hit != null and (hit as Vector2).distance_to(mid) < 30.0 and absf((a[1] as Vector2).cross(b[1])) > 0.1:
			pull = hit
		var line := PackedVector2Array()
		var bend := Lines.bend(from, pull, to)
		if (a[1] as Vector2).dot(b[1]) > 0.2:  # A sharp corner is round all the way, or cars would cut it.
			bend.clear()
			for k in 13:
				bend.append(from.lerp(pull, k / 12.0).lerp(pull.lerp(to, k / 12.0), k / 12.0))
		for q in bend:
			if line.is_empty() or line[-1].distance_to(q) > 0.02:
				line.append(q)
		if line.size() < 2:
			line = PackedVector2Array([from, to])
		var out := PackedVector2Array()
		var wide := PackedFloat32Array()
		var many := line.size() - 1
		for k in many + 1:
			wide.append(lerpf(a[3], b[3], float(k) / many))
			out.append(-right((line[mini(k + 1, many)] - line[maxi(k - 1, 0)]).normalized()))
		if ends.size() > 1:
			out[0] = right(a[1])
			out[many] = -right(b[1])
		rim.append_array(line)
		if not soft:
			_side(p, line, out, wide)
			if maxf(a[3], b[3]) >= 0.3 and from.distance_to(to) > 0.4:
				var cross := lit(n)
				Lines.edge(w, line, out[0], Lines.corner_drops(line, cross and a[3] >= 0.3, cross and b[3] >= 0.3 and ends.size() > 1))
	var y := 0.0 if soft else DEEP
	var centre := Vector2.ZERO
	for q in rim:
		centre += q / rim.size()
	for k in rim.size():
		p.face("alley" if soft else "tar", up3(centre, y), up3(rim[k], y), up3(rim[(k + 1) % rim.size()], y), Vector3.UP)
	if lit(n):
		for a: Array in ends:
			if a[3] >= 0.3:
				Lines.crossing(w, a[0], a[1], a[2])

## A junction with traffic lights, which means crossings for people as well. In the game traffic.gd decides, as in the city.
func lit(n: int) -> bool:
	var net := Roads.net()
	var id := Vector2i(n, Graph.ISLAND)
	return net.free[id].size() >= 3 if net.free.has(id) else nodes[n][2] == "lights"

## Everything that stands and lies along a road, from the pieces of the city: kerbs, paint, wear, lamps, signs, poles, bollards.
func dress(w: Node3D, run: Array) -> void:
	var i: int = run[0]
	var kind: Dictionary = kinds[edges[i]["kind"]]
	var ends := []
	var reach := []
	for end in 2:
		var n := int(edges[i]["a"] if end == 0 else edges[i]["b"])
		if old.has(n):  # The city has made the corners. Its crossings lie 4.8 m from the middle.
			reach.append(CITY_END)
			ends.append({"lights": true, "may": "slr"})
			var s := CITY_END + 0.2 if end == 0 else long(i) - CITY_END - 0.2
			if s >= run[1] and s <= run[2]:
				Lines.crossing(w, point(i, s), heading(i, s) * (1.0 if end == 0 else -1.0), OLD_HALF)
			continue
		reach.append(trims[i][end])
		var list: Array = arms[n]
		var at := 0
		var ways := []
		var most := 0.0
		for a: Dictionary in list:
			if a["edge"] == i and a["end"] == end:
				at = ways.size()
			if int(kinds[edges[a["edge"]]["kind"]]["lanes"]) >= 2:
				ways.append(a["way"])
				most = maxf(most, a["half"])
		ends.append({"lights": lit(n), "yields": ways.size() >= 3 and most > float(kind["half"]), "last": list.size() < 2,
			"soft": list.all(func(a: Dictionary) -> bool: return edges[a["edge"]]["kind"] in ["alley", "track"]), "may": Lines.turns(ways, at) if int(kind["lanes"]) >= 2 else ""})
	Lines.dress(w, {"id": i, "kind": edges[i]["kind"], "line": curves[i], "from": run[1], "to": run[2], "start": reach[0], "end": long(i) - float(reach[1]),
		"half": func(s: float) -> float: return half_at(i, s), "walk": float(kind["walk"]), "lanes": int(kind["lanes"]), "ends": ends})

static func material(id: String) -> Material:
	match id:
		"tar": return Kit.ground_mat(Streets.ASPHALT)
		"paving": return Kit.ground_mat(Streets.PAVING, 0.6)
		"alley": return Kit.ground_mat(Color("b59c7c"), 0.35)
	return Kit.mat(Color("c8c5bc"))
