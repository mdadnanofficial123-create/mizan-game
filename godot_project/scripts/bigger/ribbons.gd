extends RefCounted
## Curved roads with kerbs and pavements, and junctions where any number of them meet at any angle.
## Reads data/world/streets.json. All places on the ground are Vector2(x, z). Each piece belongs to one tile of the world.
## All is as flat as in the old city: the road lies at the height of the pavement, with a low kerb between them.

const Kit := preload("res://scripts/world/kit.gd")
const Graph := preload("res://scripts/world/road_graph.gd")
const Streets := preload("res://scripts/world/streets.gd")
const DEEP := 0.012
const LIP := 0.08  # The kerb.
const OLD_HALF := 3.5  # Roads that leave the old city begin as narrow as the streets there.
const KERB := 0.18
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
		half = lerpf(OLD_HALF, half, smoothstep(3.5, 8.5, s))
	if old.has(int(edges[i]["b"])):
		half = lerpf(OLD_HALF, half, smoothstep(3.5, 8.5, long(i) - s))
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

## Kerb and pavement along a line of points. `out` looks away from the road, `wide` is the pavement at each point.
static func _side(p: Pile, line: PackedVector2Array, out: PackedVector2Array, wide: PackedFloat32Array) -> void:
	for i in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		var oa := out[i]
		var ob := out[i + 1]
		if a.distance_to(b) < 0.01 or maxf(wide[i], wide[i + 1]) < 0.3:
			continue
		var back := -up3((oa + ob).normalized(), 0.0)
		p.quad("kerb", up3(a, 0.0), up3(b, 0.0), up3(b, LIP), up3(a, LIP), back)
		p.quad("kerb", up3(a, LIP), up3(b, LIP), up3(b + ob * KERB, LIP), up3(a + oa * KERB, LIP), Vector3.UP)
		p.quad("kerb", up3(a + oa * KERB, 0.0), up3(b + ob * KERB, 0.0), up3(b + ob * KERB, LIP), up3(a + oa * KERB, LIP), -back)
		p.quad("paving", up3(a + oa * KERB, 0.0), up3(b + ob * KERB, 0.0), up3(b + ob * wide[i + 1], 0.0), up3(a + oa * wide[i], 0.0), Vector3.UP)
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
	# Lane marks. Four lanes and more have a double line in the middle.
	var lanes: int = kind["lanes"]
	var dash := func(s: float, across: float, size: float, thick: float) -> void:
		var a := point(i, s)
		var b := point(i, minf(s + size, run[2]))
		var r := right(heading(i, s + size / 2.0))
		p.quad("paint", up3(a + r * (across - thick), DEEP + 0.012), up3(b + r * (across - thick), DEEP + 0.012), up3(b + r * (across + thick), DEEP + 0.012), up3(a + r * (across + thick), DEEP + 0.012), Vector3.UP)
	var s: float = run[1] + 1.0
	while s < run[2] - 1.0:
		if lanes == 2:
			dash.call(s, 0.0, 1.5, 0.07)
		else:
			for x: float in [-0.14, 0.14]:
				dash.call(s, x, 3.0, 0.05)
			for x in range(1, lanes / 2):
				for t: float in [-1.0, 1.0]:
					dash.call(s, t * x * half * 2.0 / lanes, 1.5, 0.06)
		s += 3.0

## The ground of a junction with round corners, and the pavement along them.
func build_node(p: Pile, n: int) -> void:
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
		var out := PackedVector2Array()
		var wide := PackedFloat32Array()
		var many := 8 if ends.size() > 1 else 2
		for k in many + 1:
			var t := float(k) / many
			line.append(from.lerp(pull, t).lerp(pull.lerp(to, t), t))
			wide.append(lerpf(a[3], b[3], t))
		for k in many + 1:
			var way := (line[mini(k + 1, many)] - line[maxi(k - 1, 0)]).normalized()
			out.append(-right(way))
		if ends.size() > 1:
			out[0] = right(a[1])
			out[many] = -right(b[1])
		rim.append_array(line)
		if not soft:
			_side(p, line, out, wide)
	var y := 0.0 if soft else DEEP
	var centre := Vector2.ZERO
	for q in rim:
		centre += q / rim.size()
	for k in rim.size():
		p.face("alley" if soft else "tar", up3(centre, y), up3(rim[k], y), up3(rim[(k + 1) % rim.size()], y), Vector3.UP)
	if nodes[n][2] == "lights":
		for a: Array in ends:
			if a[3] < 0.3:
				continue
			for k in int(a[2] * 2.0 / 1.1):  # A crossing for people on each arm.
				var c: Vector2 = a[0] - (a[1] as Vector2) * 1.2 + right(a[1]) * (-a[2] + 0.75 + k * 1.1)
				var u: Vector2 = a[1] * 1.0
				var r := right(a[1]) * 0.27
				p.quad("paint", up3(c - u - r, DEEP + 0.012), up3(c + u - r, DEEP + 0.012), up3(c + u + r, DEEP + 0.012), up3(c - u + r, DEEP + 0.012), Vector3.UP)

static func material(id: String) -> Material:
	match id:
		"tar": return Kit.ground_mat(Streets.ASPHALT)
		"paving": return Kit.ground_mat(Streets.PAVING, 0.6)
		"alley": return Kit.ground_mat(Color("b59c7c"), 0.35)
		"paint": return Kit.mat(Streets.PAINT, 0.9)
	return Kit.mat(Color("c8c5bc"))
