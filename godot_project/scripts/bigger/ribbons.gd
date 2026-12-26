extends RefCounted
## Curved roads with kerbs and pavements, and junctions where any number of them meet at any angle.
## Reads data/world/streets.json. All places on the ground are Vector2(x, z). Each piece belongs to one tile of the world.
## The road lies 12 cm below the pavement, so that houses and people stay at the height they have in the present city.

const Kit := preload("res://scripts/world/kit.gd")
const Streets := preload("res://scripts/world/streets.gd")
const DEEP := -0.12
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

static func right(d: Vector2) -> Vector2:
	return Vector2(-d.y, d.x)

func _init(layout: Dictionary, streets: Dictionary) -> void:
	kinds = layout["road_kinds"]
	tile = layout["tile"]
	nodes = streets["nodes"]
	edges = streets["edges"]
	for i in edges.size():
		var e: Dictionary = edges[i]
		_curve(e["line"])
		trims.append([0.0, 0.0])
		for end in 2:
			var way := (point(i, 7.0) - point(i, 0.0)) if end == 0 else (point(i, long(i) - 7.0) - point(i, long(i)))
			(arms.get_or_add(int(e["a"] if end == 0 else e["b"]), []) as Array).append({"edge": i, "end": end, "way": way.normalized(), "half": float(kinds[e["kind"]]["half"]), "walk": float(kinds[e["kind"]]["walk"])})
	for n: int in arms:
		_trim(n)
		(spots.get_or_add(key(Vector2(nodes[n][0], nodes[n][1])), []) as Array).append(n)
	for i in edges.size():
		_cut(i)

func key(p: Vector2) -> Vector2i:
	return Vector2i((p / tile).floor())

func _curve(line: Array) -> void:
	var p := PackedVector2Array()
	for q: Array in line:
		p.append(Vector2(q[0], q[1]))
	var out := PackedVector2Array()
	for i in p.size() - 1:
		var a := p[maxi(i - 1, 0)]
		var d := p[mini(i + 2, p.size() - 1)]
		var many := maxi(1, roundi(p[i].distance_to(p[i + 1]) / STEP))
		for k in many:
			out.append(p[i].cubic_interpolate_in_time(p[i + 1], a, d, float(k) / many, p[i].distance_to(p[i + 1]), -a.distance_to(p[i]) if i > 0 else -1.0, p[i].distance_to(p[i + 1]) + (p[i + 1].distance_to(d) if i + 2 < p.size() else 1.0)))
	out.append(p[-1])
	var m := PackedFloat32Array([0.0])
	for i in out.size() - 1:
		m.append(m[i] + out[i].distance_to(out[i + 1]))
	curves.append(out)
	marks.append(m)

func long(i: int) -> float:
	return marks[i][-1]

func point(i: int, s: float) -> Vector2:
	var m := marks[i]
	var k := clampi(m.bsearch(clampf(s, 0.0, m[-1])) - 1, 0, m.size() - 2)
	return curves[i][k].lerp(curves[i][k + 1], clampf((s - m[k]) / maxf(m[k + 1] - m[k], 0.001), 0.0, 1.0))

func heading(i: int, s: float) -> Vector2:
	return (point(i, s + 1.0) - point(i, s - 1.0)).normalized()

## How far the junction reaches into each road: past the place where the edges of two neighbours meet, and round the corner.
func _trim(n: int) -> void:
	var list: Array = arms[n]
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["way"] as Vector2).angle() < (b["way"] as Vector2).angle())
	for a: Dictionary in list:
		a["trim"] = 1.5 if list.size() < 3 else 4.0
	if list.size() > 1:
		for i in list.size():
			var a: Dictionary = list[i]
			var b: Dictionary = list[(i + 1) % list.size()]
			var turn := fposmod((a["way"] as Vector2).angle_to(b["way"]), TAU)
			if turn > 2.9 or turn < 0.1:
				continue
			var hit: Variant = Geometry2D.line_intersects_line(right(a["way"]) * a["half"], a["way"], -right(b["way"]) * b["half"], b["way"])
			if hit != null:
				var round_ := maxf(a["walk"], b["walk"]) + 1.6
				a["trim"] = maxf(a["trim"], (hit as Vector2).dot(a["way"]) + round_)
				b["trim"] = maxf(b["trim"], (hit as Vector2).dot(b["way"]) + round_)
	for a: Dictionary in list:
		a["trim"] = minf(a["trim"], long(a["edge"]) * 0.46)
		trims[a["edge"]][a["end"]] = a["trim"]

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
		p.quad("kerb", up3(a, DEEP), up3(b, DEEP), up3(b, 0.0), up3(a, 0.0), back)
		p.quad("kerb", up3(a, 0.0), up3(b, 0.0), up3(b + ob * KERB, 0.0), up3(a + oa * KERB, 0.0), Vector3.UP)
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
	for k in many:
		p.quad("alley" if alley else "tar", up3(mid[k] - side[k] * half, y), up3(mid[k + 1] - side[k + 1] * half, y), up3(mid[k + 1] + side[k + 1] * half, y), up3(mid[k] + side[k] * half, y), Vector3.UP)
	if alley:
		return
	for s: float in [-1.0, 1.0]:
		var line := PackedVector2Array()
		var out := PackedVector2Array()
		var wide := PackedFloat32Array()
		for k in many + 1:
			line.append(mid[k] + side[k] * s * half)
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
	return Kit.mat(Streets.KERB)
