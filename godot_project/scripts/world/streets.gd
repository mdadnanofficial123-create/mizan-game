extends RefCounted
## Roads, pavements, kerbs, crossings, street lamps, signs, bus stops and parked cars.

const Fitted := preload("res://scripts/world/fitted.gd")
const Kit := preload("res://scripts/world/kit.gd")
const Car := preload("res://scripts/world/car.gd")
const Roads := preload("res://scripts/world/roads.gd")
const StreetKit := preload("res://scripts/world/street_kit.gd")
const StreetGround := preload("res://scripts/world/street_ground.gd")

const ASPHALT := Color("55585d")
const PAVING := Color("b3aea3")
const KERB := Color("c8c5bc")
const PAINT := Color("e4e2da")
const METAL := Color("3b4046")

## Each stop lies on the lane from a to b, `s` metres along it.
const NEAR_STOPS := [
	{"id": "stop_home", "name": "Home", "a": Vector2i(2, 2), "b": Vector2i(1, 2), "s": 21.0},
	{"id": "stop_school", "name": "School Road", "a": Vector2i(0, 2), "b": Vector2i(0, 1), "s": 14.0},
	{"id": "stop_clinic", "name": "Clinic", "a": Vector2i(2, 0), "b": Vector2i(3, 0), "s": 14.0},
	{"id": "stop_shops", "name": "East Side", "a": Vector2i(4, 1), "b": Vector2i(4, 2), "s": 14.0},
	{"id": "stop_market", "name": "Market", "a": Vector2i(4, 2), "b": Vector2i(4, 3), "s": 14.0},
	{"id": "stop_river", "name": "Riverside", "a": Vector2i(3, 4), "b": Vector2i(2, 4), "s": 14.0},
	{"id": "stop_park", "name": "Library", "a": Vector2i(2, 4), "b": Vector2i(2, 3), "s": 18.0},
]
## Line 5 runs round the whole city.
const FAR_STOPS := [
	{"id": "stop_old", "name": "Old Quarter", "a": Vector2i(0, 0), "b": Vector2i(0, -1), "s": 24.0, "line": 5},
	{"id": "stop_bazaar", "name": "Grand Bazaar", "a": Vector2i(2, -2), "b": Vector2i(2, -1), "s": 30.0, "line": 5},
	{"id": "stop_college", "name": "College", "a": Vector2i(2, -1), "b": Vector2i(3, -1), "s": 14.0, "line": 5},
	{"id": "stop_down", "name": "Downtown", "a": Vector2i(4, -1), "b": Vector2i(5, -1), "s": 22.0, "line": 5},
	{"id": "stop_hall", "name": "City Hall", "a": Vector2i(5, 0), "b": Vector2i(5, 1), "s": 14.0, "line": 5},
	{"id": "stop_works", "name": "Works", "a": Vector2i(5, 2), "b": Vector2i(5, 3), "s": 14.0, "line": 5},
	{"id": "stop_docks", "name": "Docks", "a": Vector2i(4, 5), "b": Vector2i(4, 6), "s": 22.0, "line": 5},
	{"id": "stop_farm", "name": "Hill Farm", "a": Vector2i(2, 6), "b": Vector2i(1, 6), "s": 10.0, "line": 5},
	{"id": "stop_west", "name": "West Gardens", "a": Vector2i(-1, 4), "b": Vector2i(-1, 3), "s": 14.0, "line": 5},
	{"id": "stop_quiet", "name": "Quiet Streets", "a": Vector2i(-1, 1), "b": Vector2i(-1, 0), "s": 14.0, "line": 5},
]
## Kind, the road from one junction to the next, and how far along it.
const SIGNS := [["school", Vector2i(0, 2), Vector2i(0, 1), 9.0], ["school", Vector2i(1, 1), Vector2i(0, 1), 30.0], ["hospital", Vector2i(1, 0), Vector2i(2, 0), 27.0], ["noentry", Vector2i(2, 2), Vector2i(3, 2), 9.5], ["noentry", Vector2i(3, 2), Vector2i(2, 2), 9.5],
	["park", Vector2i(3, 0), Vector2i(2, 0), 9.5], ["park", Vector2i(4, 2), Vector2i(3, 2), 30.0], ["park", Vector2i(3, 5), Vector2i(4, 5), 30.0], ["stop", Vector2i(-1, 2), Vector2i(-2, 2), 50.0], ["school", Vector2i(3, -1), Vector2i(2, -1), 28.0]]
## Line 7 goes round Crescent Heights: out on College Avenue, back on Rose Avenue. The junctions are found by their places, because
## their numbers change when the island is laid out anew.
const HEIGHTS := [Vector2(88, -208), Vector2(102, -319), Vector2(127, -372), Vector2(152, -426), Vector2(204, -573), Vector2(92, -593), Vector2(25, -614), Vector2(-53, -625), Vector2(-68, -628),
	Vector2(-94, -547), Vector2(-113, -479), Vector2(-92, -298), Vector2(-89, -242), Vector2(-88, -208), Vector2(-39.5, -208), Vector2(0, -208), Vector2(39.5, -208)]
## The number of the junction in HEIGHTS where the road to the stop begins.
const HEIGHTS_STOPS := [["stop_crossing", "North Crossing", 0, 62.0], ["stop_heights", "Crescent Heights", 3, 80.0], ["stop_rose", "Rose Avenue", 9, 36.0], ["stop_falcon", "Falcon Crescent", 10, 120.0]]
static var STOPS: Array = NEAR_STOPS

static func line_seven() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for p: Vector2 in HEIGHTS:
		var best := Vector2i.ZERO
		for n in Roads.nodes():
			if Vector2(Roads.at(n).x, Roads.at(n).z).distance_to(p) < Vector2(Roads.at(best).x, Roads.at(best).z).distance_to(p):
				best = n
		out.append(best)
	return out

static func build(w: Node3D) -> void:
	STOPS = NEAR_STOPS + FAR_STOPS if Roads.wide else NEAR_STOPS
	if Roads.wide:
		var way := line_seven()
		for s: Array in HEIGHTS_STOPS:
			STOPS.append({"id": s[0], "name": s[1], "a": way[s[2]], "b": way[(s[2] + 1) % way.size()], "s": s[3], "line": 7, "isle": true})
	if Roads.wide:
		w._flat(Vector2(700, 324.6), Vector3(0, 0, -62.3), PAVING, 0.0, Kit.ground_mat(PAVING, 0.6))  # Up to the ring line. Beyond it the tiles have their own ground.
	else:
		w._flat(Vector2(420, 310), Vector3(0, 0, -55), PAVING, 0.0, Kit.ground_mat(PAVING, 0.6))
		w._flat(Vector2(420, 66), Vector3(0, 0, 177), PAVING, 0.0, Kit.ground_mat(PAVING, 0.6))
	var tar := Kit.ground_mat(ASPHALT)
	for e: Array in Roads.city().edges:
		var a := Roads.at(e[0])
		var b := Roads.at(e[1])
		var across := a.z == b.z
		w._flat(Vector2(a.distance_to(b), 7) if across else Vector2(7, a.distance_to(b)), (a + b) / 2.0, ASPHALT, 0.012 if across else 0.016, tar)
	for n: Vector2i in Roads.city().nodes:
		w._flat(Vector2(7, 7), Roads.at(n), ASPHALT, 0.014, tar)
	for e: Array in Roads.city().edges:
		_road(w, e[0], e[1])
	for n: Vector2i in Roads.city().nodes:
		StreetGround.corner(w, n)
	for p: Array in [["van", Vector3(24.5, 0, -2.4), -PI / 2, "e9e6de"], ["car", Vector3(12.0, 0, 2.4), PI / 2, "33506e"]]:
		parked(w, p[0], p[1], p[2], Color(p[3]))
	for s: Dictionary in STOPS:
		if s.has("isle"):
			w._place(s["id"], stop_place(s), 1.9, 2.6)  # The shelter comes with its tile.
		else:
			_bus_stop(w, s)
		StreetKit.lay(w, "mark_bus", StreetGround.facing(Roads.lane(s["a"], s["b"], s["s"]), Roads.heading(s["a"], s["b"])))
	# Signs with a post of their own: beside the road and turned to those who come.
	for s: Array in SIGNS:
		if Roads.exists(s[1]) and Roads.exists(s[2]):
			var way := Roads.heading(s[1], s[2])
			StreetKit.stand(w, "sign", [["sign_" + s[0], Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.z)), Vector3.ZERO)]], Transform3D(Basis.IDENTITY, Roads.at(s[1]) + way * s[3] + Roads.right_of(way) * 4.0), Vector3(0.1, 2.7, 0.1), Vector3(0, 1.35, 0))
	if Roads.wide:
		w.set_meta("stops", STOPS.map(func(s: Dictionary) -> Vector3: return stop_place(s)))
		StreetGround.lines(w)
	# Street names, on the corner by the masjid.
	_street_names(w, Vector3(4.2, 0, -4.2), "Noor Street", "School Road")
	_street_names(w, Vector3(43.7, 0, 43.7), "Market Street", "River Road")
	_street_names(w, Vector3(-43.7, 0, -43.7), "Garden Street", "Clinic Road")
	if Roads.wide:
		for s: Array in [[Vector2i(0, 0), "North Road", "Old Gate Road"], [Vector2i(4, -1), "Justice Street", "River Road"], [Vector2i(5, 1), "City Hall Road", "Bank Street"], [Vector2i(4, 5), "Dock Road", "River Road"], [Vector2i(0, 5), "Mill Road", "South Bridge"], [Vector2i(-1, 2), "Noor Street", "West Road"]]:
			_street_names(w, Roads.at(s[0]) + Vector3(4.2, 0, 4.2), s[1], s[2])

static func parked(w: Node3D, kind: String, pos: Vector3, yaw: float, color: Color) -> void:
	var car := Car.build(kind, color)
	car.position = pos
	car.rotation.y = yaw
	w.add_child(car)
	if Roads.wide:  # It can be taken, so it stays a thing of its own.
		car.set_meta("moves", true)
		w.parked_cars.append({"node": car, "kind": kind, "color": color})
	var body := StaticBody3D.new()
	Car.solid(kind, body)
	car.add_child(body)

## Lane marks, kerbs, crossings and lamps of one road.
static func _road(w: Node3D, a: Vector2i, b: Vector2i) -> void:
	var from := Roads.at(a)
	var d := Roads.heading(a, b)
	var side := Roads.right_of(d)
	var length := from.distance_to(Roads.at(b))
	if Roads.bridge(a, b):
		_bridge(w, from.x)
	StreetGround.paint(w, a, b)
	StreetGround.wear(w, a, b)
	for s: float in [-1.0, 1.0]:
		var line := from + side * s * StreetGround.KERB
		StreetGround.run(w, line + d * StreetGround.END, line + d * (length - StreetGround.END), -side * s, not Roads.bridge(a, b))
	var count := int(length / 17.0)
	for i in count:
		var s := 1.0 if i % 2 == 0 else -1.0
		var at := from + d * (length * (i + 0.8) / (count + 0.6))
		if absf(at.x) < 34.0 and absf(at.z) < 1.0 and s > 0.0 and at.x > 0.0:
			continue
		_lamp(w, at + side * s * 4.0, -side * s * 1.2, -d * s, i, count)

## A flat road bridge over the river.
static func _bridge(w: Node3D, x: float) -> void:
	var stone := Kit.mat(Color("bdb5a3"))
	Kit.box(w, Vector3(13.2, 0.5, 44.6), Vector3(x, -0.25, 122), stone, true)
	for s: float in [-1.0, 1.0]:
		load("res://scripts/world/bridges.gd").stone_side(w, x + s * 6.45, s)
		for z: float in [110.85, 121.95, 133.1]:
			Kit.limb(w, Vector3(x + s * 4.5, -3, z), Vector3(x + s * 4.5, -0.4, z), 0.9, 0.7, stone, 9)

## The old quarter and the bazaar keep their iron lanterns.
static func _old(p: Vector3) -> bool:
	return Roads.wide and p.x < 6.0 and p.z < -82.0 and p.z > -224.0

## `towards` is where the drivers on this side come from. Here and there the mast carries a sign for them.
static func _lamp(w: Node3D, pos: Vector3, over: Vector3, towards := Vector3.ZERO, i := 9, count := 0) -> void:
	var turn := Transform3D(Basis(Vector3.UP, atan2(over.x, over.z)), Vector3.ZERO)
	var pieces := [["lamp_old" if _old(pos) else "lamp", turn]]
	var luck := absi(hash(Vector2i(pos.round().x, pos.round().z)))
	if i < 2 and count > 2 and luck % 3 != 0:
		pieces.append(["plate_" + (["limit", "nopark", "limit", "stopno", "warn"][luck / 3 % 5] as String), Transform3D(Basis(Vector3.UP, atan2(towards.x, towards.z)), Vector3(0, 2.62, 0))])
	StreetKit.stand(w, "lamp", pieces, Transform3D(Basis.IDENTITY, pos), Vector3(0.25, 3, 0.25), Vector3(0, 1.5, 0))["light"] = w._lamp(pos + over + Vector3(0, 4.7, 0), 2.4, 12.0)

## `yaw` turns +X into the street of that name.
static func _street_names(w: Node3D, c: Vector3, one: String, two: String, yaw_one := 0.0, yaw_two := PI / 2) -> void:
	var names := [[one, 2.85, yaw_one], [two, 2.55, yaw_two]]
	var place := func(n: Array) -> Vector3: return Vector3(0, n[1], 0) + Vector3(0.6, 0, 0).rotated(Vector3.UP, n[2])
	var f: Dictionary = w.frail("sign", Transform3D(Basis.IDENTITY, c), Vector3(0.15, 3, 0.15), Vector3(0, 1.5, 0), func(q: Node3D) -> void:
		StreetKit.piece(q, "names", Transform3D.IDENTITY, ["post"])
		for n: Array in names:
			StreetKit.piece(q, "names", Transform3D(Basis(Vector3.UP, n[2]), Vector3(0, n[1], 0)), ["blade"])
			StreetKit.write(q, n[0], Vector2(1.3, 0.24), place.call(n), n[2], 0.017, true))
	StreetKit.share(w, f)
	for n: Array in names:
		w.signs.append({"pos": c + place.call(n), "yaw": n[2], "size": Vector2(1.4, 0.26), "text": n[0], "both": true})

static func stop_place(s: Dictionary) -> Vector3:
	return Roads.lane(s["a"], s["b"], s["s"]) + Roads.right_of(Roads.heading(s["a"], s["b"])) * 3.4

static func _bus_stop(w: Node3D, s: Dictionary) -> void:
	var d := Roads.heading(s["a"], s["b"])
	var n := Node3D.new()
	n.position = Roads.lane(s["a"], s["b"], s["s"]) + Roads.right_of(d) * 4.7
	n.rotation.y = atan2(-Roads.right_of(d).x, -Roads.right_of(d).z)  # Opens towards the road.
	w.add_child(n)
	var metal := Kit.mat(METAL, 0.5)
	for x: float in [-1.6, 1.6]:
		Kit.limb(n, Vector3(x, 0, -0.5), Vector3(x, 2.4, -0.5), 0.05, 0.05, metal, 6)
		w.pane(Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(x, 1.2, -0.15)), Vector3(0.7, 1.7, 0.05), "", n)
	w.pane(Transform3D(Basis.IDENTITY, Vector3(0, 1.2, -0.5)), Vector3(3.2, 1.7, 0.05), "", n)
	Kit.box(n, Vector3(3.6, 0.1, 1.5), Vector3(0, 2.45, 0.05), metal)
	w.frail("wood", Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.25)), Vector3(2.4, 0.08, 0.35), Vector3(0, 0.48, 0), func(q: Node3D) -> void:
		Kit.box(q, Vector3(2.4, 0.08, 0.35), Vector3(0, 0.48, 0), Kit.mat(Color("8a6748")))
		for x: float in [-0.9, 0.9]:
			Kit.box(q, Vector3(0.08, 0.45, 0.25), Vector3(x, 0.23, 0), metal), n)
	StreetKit.stand(w, "sign", [["bus_flag", Transform3D.IDENTITY]], n.transform * Transform3D(Basis.IDENTITY, Vector3(2.4, 0, 0.6)), Vector3(0.12, 2.8, 0.12), Vector3(0, 1.4, 0),
		func(q: Node3D) -> void: StreetKit.write(q, s["name"], Vector2(1.04, 0.36), Vector3(0, 2.6, 0.0), 0.0, 0.056))
	w.signs.append({"pos": n.position + n.basis * Vector3(2.4, 2.6, 0.62), "yaw": n.rotation.y, "size": Vector2(1.1, 0.42), "text": s["name"], "both": false})
	w._place(s["id"], stop_place(s), 1.9, 2.6)
