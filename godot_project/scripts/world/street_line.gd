extends RefCounted
## The street pieces along roads of any shape, for the roads of the bigger island. street_ground.gd does the same for the straight
## roads of the old city. All places on the ground are Vector2(x, z). Right of somebody who goes along (x, z) is (-z, x).
## A road can be built in stretches, one for each tile of the world: every piece is counted from the start of the whole road, so it
## is there once and at the same place, however the road is cut. Nothing here touches the scene tree outside of `w`.

const StreetKit := preload("res://scripts/world/street_kit.gd")
const Ground := preload("res://scripts/world/street_ground.gd")

const STONE := 0.05  # From the edge of the road to the middle of the kerb.
const DROP := 1.0  # Half the width of a dropped kerb.
const WHOLE := {"kerb_1": 1.0, "kerb_2": 2.0, "kerb": 4.0, "mark_line": 4.0, "guard": 4.0, "channel": 3.0}  # Metres, along x or along z.
const POLES := 34.0  # From one pole of the overhead line to the next.
const LAMPS := 13.0

## A line of points, measured in metres.
class Line:
	var points: PackedVector2Array
	var marks := PackedFloat32Array([0.0])
	var long := 0.0

	func _init(line: PackedVector2Array) -> void:
		points = line
		for i in line.size() - 1:
			marks.append(marks[i] + line[i].distance_to(line[i + 1]))
		long = marks[-1]

	func at(s: float) -> Vector2:
		var k := clampi(marks.bsearch(clampf(s, 0.0, long)) - 1, 0, marks.size() - 2)
		return points[k].lerp(points[k + 1], clampf((s - marks[k]) / maxf(marks[k + 1] - marks[k], 0.001), 0.0, 1.0))

	func ahead(s: float, reach := 1.0) -> Vector2:
		return (at(s + reach) - at(s - reach)).normalized()

static func right(d: Vector2) -> Vector2:
	return Vector2(-d.y, d.x)

static func up3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)

## Which of the kerb stones, by length, goes round this bend without its corners showing.
static func _step(turn: float) -> float:
	return 4.0 if turn < 0.02 else (2.0 if turn < 0.08 else (1.0 if turn < 0.35 else 0.5))

## Places for pieces from one metre to another, leaving out `gaps` ([from, to]): [[from, to]].
static func _shares(line: Line, from: float, to: float, gaps: Array) -> Array:
	var out := []
	var stops := gaps.duplicate()
	stops.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	stops.append([to, to])
	var s := from
	for gap: Array in stops:
		while gap[0] - s > 0.05:
			var left: float = gap[0] - s
			var next := _step(absf(line.ahead(s, 0.5).angle_to(line.ahead(minf(s + 4.0, gap[0]), 0.5))))
			next = left / maxf(1.0, roundf(left / next)) if left < next * 2.0 else next
			out.append([s, s + next])
			s += next
		s = maxf(s, gap[1])
	return out

# --- Kerbs -------------------------------------------------------------------

## Kerb stones and their gutter along one side of a line. `side` is 1 on the right and -1 on the left, `off` tells how far the
## edge of the road is from the line at metre s. `drops` are the middles of dropped kerbs, `span` the part that is built.
static func _stones(w: Node3D, line: Line, side: float, off: Callable, from: float, to: float, drops: Array, drains: bool, span: Vector2) -> void:
	var edge := func(s: float) -> Vector2: return line.at(s) + right(line.ahead(s)) * side * (float(off.call(s)) + STONE)
	var gaps := drops.map(func(s: float) -> Array: return [s - DROP, s + DROP])
	var lay := func(id: String, a: float, b: float, whole: float) -> void:
		var p: Vector2 = edge.call(a)
		var q: Vector2 = edge.call(b)
		var road := right((q - p).normalized()) * -side
		StreetKit.lay(w, id, Ground.facing(up3((p + q) / 2.0), up3(road), p.distance_to(q) / whole))
	for gap: Array in gaps:
		if gap[0] + DROP >= span.x and gap[0] + DROP < span.y:
			lay.call("kerb_drop", gap[0], gap[1], 2.0)
	for one: Array in _shares(line, from, to, gaps):
		var mid: float = (one[0] + one[1]) / 2.0
		if mid < span.x or mid >= span.y:
			continue
		var long: float = one[1] - one[0]
		var id := "kerb" if long > 3.0 else ("kerb_2" if long > 1.5 else "kerb_1")
		lay.call(id, one[0], one[1], WHOLE[id])
	if drains:
		var s := from + 10.0
		while s < to - 1.0:
			if s >= span.x and s < span.y and not drops.any(func(d: float) -> bool: return absf(d - s) < DROP + 0.4):
				var p: Vector2 = edge.call(s)
				StreetKit.lay(w, "gully", Ground.facing(up3(p), up3(right(line.ahead(s)) * -side)))
			s += 20.0

## Kerb and gutter along any line of points, such as the corner of a junction or an island in the road. `away` points from the
## road to the pavement at the first point. `drops` are metres along the line.
static func edge(w: Node3D, points: PackedVector2Array, away: Vector2, drops: Array = []) -> void:
	var line := Line.new(points)
	if line.long < 0.3:
		return
	var side := 1.0 if right(line.ahead(0.0)).dot(away) > 0.0 else -1.0
	_stones(w, line, side, func(_s: float) -> float: return 0.0, 0.0, line.long, drops, false, Vector2(-INF, INF))

## The corner of a pavement between two arms of a junction: straight along each arm, so that a crossing has room, then round.
## `pull` is where the two edges would meet.
static func bend(from: Vector2, pull: Vector2, to: Vector2) -> PackedVector2Array:
	var legs := [from.distance_to(pull), to.distance_to(pull)]
	var soft := minf(minf(legs[0], legs[1]), maxf(0.7, minf(legs[0], legs[1]) - 2.3))
	var a := pull + (from - pull).normalized() * soft
	var b := pull + (to - pull).normalized() * soft
	var out := PackedVector2Array()
	if from.distance_to(a) > 0.05:
		out.append(from)
	for k in 9:
		var t := k / 8.0
		out.append(a.lerp(pull, t).lerp(pull.lerp(b, t), t))
	if to.distance_to(b) > 0.05:
		out.append(to)
	return out

## The dropped kerbs of a corner made by `bend`, for `edge`. A corner that is too short has none.
static func corner_drops(points: PackedVector2Array, first: bool, last: bool) -> Array:
	var long := Line.new(points).long
	var out := []
	if first and long > 2.4:
		out.append(1.2)
	if last and long > (4.6 if first else 2.4):
		out.append(long - 1.2)
	return out

## A crossing for people over one arm of a junction. `at` is the middle of the road where the arm begins, `way` leads away from
## the junction. With `stops` there is a line for those who drive towards it.
static func crossing(w: Node3D, at: Vector2, way: Vector2, half: float, stops := true) -> void:
	var side := right(way)
	var many := int(half * 2.0 / 1.1)
	for i in many:
		StreetKit.lay(w, "mark_zebra", Ground.facing(up3(at - way * 1.2 + side * (i - (many - 1) / 2.0) * 1.1), up3(way)))
	if stops:
		stop_line(w, at, way, half)

static func stop_line(w: Node3D, at: Vector2, way: Vector2, half: float) -> void:
	StreetKit.lay(w, "mark_stop", Ground.facing(up3(at + way * 0.2 - right(way) * half / 2.0), up3(-way), (half - 0.3) / 3.2))

## Where one may go from arm `k`: "slr", "sl", "sr", "lr" or less. `ways` lead away from the junction.
static func turns(ways: Array, k: int) -> String:
	var may := {}
	for i in ways.size():
		if i != k:
			var a := (-(ways[k] as Vector2)).angle_to(ways[i])  # To the right is more than 0.
			may["s" if absf(a) < 0.6 else ("r" if a > 0.0 else "l")] = true
	return "".join(["s", "l", "r"].filter(func(c: String) -> bool: return may.has(c)))

# --- A whole road ------------------------------------------------------------

## Everything that belongs to a road by its kind. `road` holds
##   id: a number, always the same for the same road      kind: motorway, highway, avenue, street, alley or track
##   line: the points of the whole road                   from, to: the metres of it that are built now
##   start, end: where it leaves the junctions, in metres  half: Callable(s), half its width
##   walk: the width of the pavement, 0 for none          lanes: of both directions together
##   ends: for start and end {lights, yields, soft, last, may}: traffic lights there, one gives way to a bigger road, only alleys
##       meet, nothing follows, and what `turns` says
static func dress(w: Node3D, road: Dictionary) -> void:
	var line := Line.new(road["line"])
	var span := Vector2(road["from"], road["to"])
	if road["walk"] > 0.3:
		for side: float in [-1.0, 1.0]:
			_stones(w, line, side, road["half"], road["start"], road["end"], [], true, span)
	_paint(w, road, line, span)
	if road["kind"] != "alley" and road["kind"] != "track":
		_wear(w, road, line, span)
	_lamps(w, road, line, span)
	_signs(w, road, line, span)
	match road["kind"]:
		"alley": _alley(w, road, line, span)
		"highway", "track": _poles(w, road, line, span)
		"motorway": _barrier(w, road, line, span)

static func _in(s: float, span: Vector2) -> bool:
	return s >= span.x and s < span.y

## A painted line along the road, `across` metres to the right of its middle. As a Callable `across` may change on the way.
static func _stripe(w: Node3D, line: Line, across: Callable, from: float, to: float, span: Vector2) -> void:
	var put := func(s: float) -> Vector2: return line.at(s) + right(line.ahead(s)) * float(across.call(s))
	for one: Array in _shares(line, from, to, []):
		if _in((one[0] + one[1]) / 2.0, span):
			var p: Vector2 = put.call(one[0])
			var q: Vector2 = put.call(one[1])
			var d := up3((q - p).normalized())
			StreetKit.lay(w, "mark_line", Transform3D(Basis(Vector3.UP.cross(d), Vector3.UP, d * p.distance_to(q) / 4.0), up3((p + q) / 2.0)))

static func _paint(w: Node3D, road: Dictionary, line: Line, span: Vector2) -> void:
	var kind: String = road["kind"]
	if kind in ["alley", "track"]:
		return
	var lanes: int = road["lanes"]
	var half: Callable = road["half"]
	var from: float = road["start"]
	var to: float = road["end"]
	var dashed := [0.0] if lanes == 2 else []
	for i in range(1, lanes / 2):
		dashed.append_array([i * 2.0 / lanes, -i * 2.0 / lanes])
	var s := from + 2.5
	while s < to - 1.5:
		if _in(s, span):
			for x: float in dashed:
				StreetKit.lay(w, "mark_dash", Ground.facing(up3(line.at(s) + right(line.ahead(s)) * x * float(half.call(s))), up3(line.ahead(s))))
		s += 3.0
	if lanes > 2:
		var gap := 0.75 if kind == "motorway" else 0.14
		for x: float in [-gap, gap]:
			_stripe(w, line, func(_s: float) -> float: return x, from + 1.0, to - 1.0, span)
	if road["walk"] < 0.3:  # Without a kerb a line shows where the road ends.
		for x: float in [-1.0, 1.0]:
			_stripe(w, line, func(m: float) -> float: return x * (float(half.call(m)) - 0.4), from, to, span)
	for i in 2:
		var end: Dictionary = road["ends"][i]
		var way := 1.0 if i == 0 else -1.0  # Away from the junction, along the line.
		var place := func(m: float, out: String, lane: float) -> void:
			var at := (from if i == 0 else to) + way * m
			if _in(at, span):
				var d := line.ahead(at) * way
				StreetKit.lay(w, out, Ground.facing(up3(line.at(at) - right(d) * lane * float(half.call(at)) * (1.0 - 1.0 / lanes)), up3(-d * lane)))
		if end.get("yields", false) and not end.get("lights", false) and _in((from + 0.05) if i == 0 else (to - 0.05), span):
			var at := from if i == 0 else to
			stop_line(w, line.at(at), line.ahead(at) * way, half.call(at))
		if (end.get("lights", false) or lanes > 2) and to - from > 24.0 and end.get("may", "") in ["slr", "sl", "sr", "lr"]:
			place.call(6.5, "mark_arrow_" + end["may"], 1.0)
		if kind == "street" and to - from > 43.0 and absi(hash([road["id"], i, "40"])) % 3 == 0:
			place.call(17.0, "mark_40", -1.0)

## Covers, tar patches and cracks, and covers in the pavement.
static func _wear(w: Node3D, road: Dictionary, line: Line, span: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([road["id"], "wear"])
	var s: float = road["start"] + rng.randf_range(3.0, 9.0)
	var k := rng.randi() % 6
	var wide: bool = road["kind"] in ["motorway", "highway"]  # Better kept, and without covers.
	while s < road["end"] - 3.0:
		var what: String = ["crack_a", "manhole", "patch_a", "crack_c", "patch_b", "crack_b", "patch_c", "manhole", "crack_a"][k % 9]
		var turn := rng.randf_range(-0.12, 0.12) + (PI / 2.0 if what in ["patch_c", "crack_a", "crack_c"] and k % 2 == 0 else 0.0)
		if what == "manhole":
			turn = rng.randf() * TAU
		var off := rng.randf_range(-1.0, 1.0)
		if _in(s, span) and not (wide and what == "manhole"):
			var room: float = {"manhole": 1.3, "patch_b": 1.3, "patch_a": 1.8, "crack_b": 2.3}.get(what, 2.2 if absf(turn) > 1.0 else 3.5)
			var at := line.at(s) + right(line.ahead(s)) * off * maxf(0.0, float(road["half"].call(s)) - room)
			StreetKit.lay(w, what, Ground.facing(up3(at), up3(line.ahead(s)).rotated(Vector3.UP, turn)))
		k += 1
		s += rng.randf_range(6.0, 13.0) * (2.5 if wide else 1.0)
	if road["walk"] > 2.2:
		s = road["start"] + 7.0 + absi(hash([road["id"], "cover"])) % 20
		var side := 1.0
		while s < road["end"] - 2.0:
			if _in(s, span):
				var out := right(line.ahead(s)) * side
				StreetKit.lay(w, "cover", Ground.facing(up3(line.at(s) + out * (float(road["half"].call(s)) + road["walk"] * 0.68)), up3(out)))
			side = -side
			s += 47.0

# --- What stands beside the road ---------------------------------------------

## A lamp or two on one mast. `over` leads from the mast to the road, `size` is 1 for a lamp of the city.
static func lamp(w: Node3D, at: Vector2, over: Vector2, size := 1.0, id := "lamp", both := false, plate := "", towards := Vector2.ZERO) -> Dictionary:
	var turn := Basis(Vector3.UP, atan2(over.x, over.y))
	var pieces := [[id, Transform3D(turn.scaled(Vector3.ONE * size), Vector3.ZERO)]]
	if both:
		pieces.append([id, Transform3D(turn.rotated(Vector3.UP, PI).scaled(Vector3.ONE * size), Vector3.ZERO)])
	if plate != "":
		pieces.append([plate, Transform3D(Basis(Vector3.UP, atan2(towards.x, towards.y)), Vector3(0, 2.62, 0))])
	var f := StreetKit.stand(w, "lamp", pieces, Transform3D(Basis.IDENTITY, up3(at)), Vector3(0.25 * size, 3, 0.25 * size), Vector3(0, 1.5, 0))
	f["light"] = w._lamp(up3(at + (Vector2.ZERO if both else over.normalized() * 1.2 * size), 4.7 * size), 2.4 * size, 12.0 * size * (1.2 if both else 1.0))
	return f

## The masts stand at every metre that can be divided by LAMPS, on the side `side_at` says. Those that `has_lamp` leaves out are free
## for trees.
static func side_at(k: int) -> float:
	return 1.0 if k % 2 == 0 else -1.0

static func has_lamp(k: int) -> bool:
	return k % 4 < 2

static func _lamps(w: Node3D, road: Dictionary, line: Line, span: Vector2) -> void:
	var kind: String = road["kind"]
	var gap: float = {"motorway": 36.0, "alley": 26.0}.get(kind, LAMPS)
	if kind == "track":
		return
	for k in range(ceili(span.x / gap), ceili(span.y / gap)):
		var s := k * gap
		if s < road["start"] + 2.0 or s > road["end"] - 2.0:
			continue
		var side := side_at(k)
		var out := right(line.ahead(s)) * side
		var half: float = road["half"].call(s)
		match kind:
			"motorway":
				lamp(w, line.at(s), out, 1.65, "lamp", true)
			"highway":  # Only near the junctions.
				if has_lamp(k) and minf(s - road["start"], road["end"] - s) < 40.0:
					lamp(w, line.at(s) + out * (half + 0.9), -out, 1.25)
			"alley":
				lamp(w, line.at(s) + out * (half - 0.2), -out, 0.8, "lamp_old")
			_:
				if has_lamp(k):
					var luck := absi(hash([road["id"], k]))
					var plate: String = "plate_" + (["limit", "nopark", "limit", "stopno", "warn"][luck / 3 % 5] as String) if k / 4 % 4 < 2 and luck % 3 != 0 else ""
					lamp(w, line.at(s) + out * (half + 0.62), -out, 1.25 if kind == "avenue" else 1.0, "lamp", false, plate, line.ahead(s) * -side)

## Stop signs where one gives way.
static func _signs(w: Node3D, road: Dictionary, line: Line, span: Vector2) -> void:
	for i in 2:
		var end: Dictionary = road["ends"][i]
		if not end.get("yields", false) or end.get("lights", false) or road["kind"] in ["alley", "track", "motorway"] or road["end"] - road["start"] < 8.0:
			continue
		var s: float = road["start"] + 1.4 if i == 0 else road["end"] - 1.4
		if _in(s, span):
			var to := line.ahead(s) * (-1.0 if i == 0 else 1.0)  # The way of those who come to the junction.
			StreetKit.stand(w, "sign", [["sign_stop", Transform3D(Basis(Vector3.UP, atan2(-to.x, -to.y)), Vector3.ZERO)]], Transform3D(Basis.IDENTITY, up3(line.at(s) + right(to) * (float(road["half"].call(s)) + 0.55))), Vector3(0.1, 2.7, 0.1), Vector3(0, 1.35, 0))

## The stone gutter in the middle, and bollards where an alley meets a road.
static func _alley(w: Node3D, road: Dictionary, line: Line, span: Vector2) -> void:
	var k := 0
	for one: Array in _shares(line, road["start"], road["end"], []):
		k += 1
		if _in((one[0] + one[1]) / 2.0, span):
			var p := line.at(one[0])
			var q := line.at(one[1])
			var d := up3((q - p).normalized())
			StreetKit.lay(w, "channel_drain" if k % 5 == 2 else "channel", Transform3D(Basis(Vector3.UP.cross(d), Vector3.UP, d * p.distance_to(q) / 3.0), up3((p + q) / 2.0, 0.01)))
	for i in 2:
		var end: Dictionary = road["ends"][i]
		var s: float = road["start"] + 1.0 if i == 0 else road["end"] - 1.0
		if end.get("soft", false) or end.get("last", false) or not _in(s, span) or road["end"] - road["start"] < 4.0:
			continue
		for x: float in [-0.78, 0.78]:
			StreetKit.stand(w, "sign", [["bollard_old", Transform3D.IDENTITY]], Transform3D(Basis.IDENTITY, up3(line.at(s) + right(line.ahead(s)) * x)), Vector3(0.2, 0.95, 0.2), Vector3(0, 0.475, 0))

## Wooden poles with cables on the right side. The cable to the next pole hangs even when that pole belongs to another tile.
static func _poles(w: Node3D, road: Dictionary, line: Line, span: Vector2) -> void:
	var from: float = road["start"] + 6.0
	var many := int((road["end"] - 6.0 - from) / POLES)
	if many < 1:
		return
	var gap: float = (road["end"] - 6.0 - from) / many
	var place := func(k: int) -> Vector3:
		var s := from + k * gap
		return up3(line.at(s) + right(line.ahead(s)) * (float(road["half"].call(s)) + 1.7))
	var up := {}
	for k in many + 1:
		var s := from + k * gap
		if _in(s, span):
			var d := line.ahead(s)
			up[k] = StreetKit.stand(w, "post", [["pole_box" if k % 5 == 1 else "pole", Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)), Vector3.ZERO)]], Transform3D(Basis.IDENTITY, place.call(k)), Vector3(0.25, 3, 0.25), Vector3(0, 1.5, 0))
	for k: int in up:
		if k < many:
			var a: Vector3 = place.call(k)
			var b: Vector3 = place.call(k + 1)
			Ground._cables(w, up[k], a, up.get(k + 1, {}), b, (b - a).normalized())

## A steel barrier in the middle, with room for the masts of the lamps.
static func _barrier(w: Node3D, road: Dictionary, line: Line, span: Vector2) -> void:
	for one: Array in _shares(line, road["start"] + 3.0, road["end"] - 3.0, []):
		var mid: float = (one[0] + one[1]) / 2.0
		if not _in(mid, span):
			continue
		var p := line.at(one[0])
		var q := line.at(one[1])
		var long := p.distance_to(q)
		var x := up3((q - p).normalized())
		StreetKit.stand(w, "rail", [["guard", Transform3D(Basis.from_scale(Vector3(long / 4.0, 1, 1)), Vector3.ZERO)]], Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), up3((p + q) / 2.0)), Vector3(long, 0.76, 0.34), Vector3(0, 0.38, 0))
