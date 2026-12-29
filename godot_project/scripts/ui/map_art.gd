extends RefCounted
## What the big map and the small map are drawn from: painted land (tools/world/draw_map.py), and roads, railways, houses and the old
## city as meshes. All of it is made once, on a second thread, and then only moved. One unit is one metre, x to the east and y to the south.

const Roads := preload("res://scripts/world/roads.gd")
const ShopNames := preload("res://scripts/world/shop_names.gd")
const HOME := "res://assets/ready/map/"
const INK := Color("4a2430")
const PAPER := Color("f2f2ee")
const SEA := Color("9fcfe8")
const LAND := Color("e9efda")
const HALO := Color("ffffff")  # Round the writing.
const CITY := Rect2(-352, -228, 580, 576)  # Today's city, with its airfield and hills.
## Edge and filling of each kind of road, how wide its edge is, and in which row it is drawn.
const WAYS := {"track": ["cbb78f", "cbb78f", 0.0, 0], "alley": ["d3d6db", "fafafa", 0.6, 1], "street": ["c3c8d0", "ffffff", 0.8, 1], "avenue": ["d9bd6a", "fff0b8", 1.0, 2], "highway": ["dba23f", "ffd978", 1.3, 2], "motorway": ["d5803a", "ffb765", 1.6, 3]}
const ROOF := {"downtown": "c9d0dc", "neon": "dcc6d8", "midrise": "d6d3cf", "suburb": "dfd2c6", "old": "dcc9a8", "estate": "d8cfc8", "industry": "c6c9ce", "port": "c8ced4", "resort": "e6d5b9", "town": "ddcdb2", "village": "e0d1ba"}
const ENTER := Color("ffb45e")  # A building one can go into: warm, with its walls round it, so that it also stands out without colour.
const WALL := Color("c77a2c")
const EDGE := 0.7  # Metres of darker line round a closed building.
const CLOSED := Color("d9dbdf")  # All others stay quiet.
## Kinds of rooms in the city, and the sign for them. All others are shops.
const SIGN_OF := {"masjid": "masjid", "madrasa": "school", "class": "school", "ward": "clinic", "pharmacy": "pharmacy", "barber": "barber", "books": "bookshop", "cafe": "cafe", "food": "restaurant", "gym": "gym", "field": "sport", "garage": "garage",
	"station": "police", "rail": "train", "camp": "camp", "view": "view", "water": "water", "office": "bank", "hall": "bank", "tailor": "clothes", "shoes": "clothes", "yard": "craft", "store": "market"}
const VITAL := ["masjid", "clinic", "pharmacy", "police", "fuel", "train", "market"]  # These are shown at speed as well.

static var _it: RefCounted

var data: Dictionary
var layout: Dictionary
var land: Texture2D
var land_near: Texture2D
var signs: Texture2D
var ways: ArrayMesh
var houses: ArrayMesh
var veil: ArrayMesh
var city: ArrayMesh
var places := {}  # tile of 128 m: [[place, sign, name, open]]
var names := []  # Roads with a name: [name, points, metres, kind]
var ready := false
var task := -1
var shapes := -1
var shut := []

class Pile:
	var v := PackedVector2Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()

	func quad(p: Vector2, q: Vector2, r: Vector2, s: Vector2, tone: Color) -> void:
		var n := v.size()
		v.append_array([p, q, r, s])
		c.append_array([tone, tone, tone, tone])
		i.append_array([n, n + 1, n + 2, n, n + 2, n + 3])

	func shape(o: PackedVector2Array, tone: Color) -> void:
		var n := v.size()
		v.append_array(o)
		for k in o.size():
			c.append(tone)
		for k in Geometry2D.triangulate_polygon(o):
			i.append(n + k)

	## A block from above with its corners cut a little, so that it looks soft at every size.
	func block(t: Transform2D, w: float, d: float, tone: Color) -> void:
		var r := minf(1.4, minf(w, d) * 0.25)
		var n := v.size()
		for p: Vector2 in [Vector2(-w + r, -d), Vector2(w - r, -d), Vector2(w, -d + r), Vector2(w, d - r), Vector2(w - r, d), Vector2(-w + r, d), Vector2(-w, d - r), Vector2(-w, -d + r)]:
			v.append(t * p)
			c.append(tone)
		for k in range(2, 8):
			i.append_array([n, n + k - 1, n + k])

	func strip(line: PackedVector2Array, half: float, tone: Color, dashed := false) -> void:
		var n := v.size()
		var last := line.size() - 1
		for k in line.size():
			var d := (line[mini(k + 1, last)] - line[maxi(k - 1, 0)]).normalized().orthogonal() * half
			v.append(line[k] - d)
			v.append(line[k] + d)
			c.append(tone)
			c.append(tone)
			if k < last and not (dashed and k % 3 == 2):
				var a := n + k * 2
				i.append_array([a, a + 1, a + 3, a, a + 3, a + 2])

	func disc(at: Vector2, r: float, tone: Color) -> void:
		var n := v.size()
		for k in 12:
			v.append(at + Vector2.from_angle(TAU * k / 12.0) * r)
			c.append(tone)
			if k > 1:
				i.append_array([n, n + k - 1, n + k])

	func mesh() -> ArrayMesh:
		var m := ArrayMesh.new()
		if i.is_empty():
			return m
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_INDEX] = i
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return m

## The art of this world. The story without the open city needs only its own shapes.
static func of(world: Node3D) -> RefCounted:
	if _it == null:
		_it = new()
	if world.wide and _it.task < 0 and not _it.ready:
		_it.task = WorkerThreadPool.add_task(_it._make, false, "map")
	if _it.task >= 0 and WorkerThreadPool.is_task_completed(_it.task):
		WorkerThreadPool.wait_for_task_completion(_it.task)
		_it.task = -1
		_it.ready = true
	if _it.shapes != world.map_shapes.size():
		_it.shapes = world.map_shapes.size()
		_it._city(world)
	return _it

static func _read(id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/world/%s.json" % id))

static func _line(list: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Array in list:
		out.append(Vector2(p[0], p[1]))
	return out

func _make() -> void:
	data = _read("map")
	layout = _read("layout")
	land = load(HOME + "land.webp")
	land_near = load(HOME + "land_near.webp")
	signs = load(HOME + "signs.webp")
	_ways()
	_houses()
	var pile := Pile.new()
	for l: Array in shut:  # Roads of the plan that run through today's city, where nothing of them is built.
		var part := PackedVector2Array()
		for p: Vector2 in l[0]:
			if CITY.has_point(p):
				part.append(p)
		if part.size() > 1:
			pile.strip(part, l[1], Color(0.93, 0.94, 0.9, 0.8))
	# Where one cannot go yet lies under a pale veil: strips above, beside and below the open part, cut along the shores.
	var tone := Color(0.96, 0.97, 0.98, 0.5)
	var o := Roads.OPEN
	var far := 4000.0
	for r: Rect2 in [Rect2(-far, -far, far * 2, far + o.position.y), Rect2(-far, o.position.y, far + o.position.x, CITY.position.y - o.position.y), Rect2(o.end.x, o.position.y, far, CITY.position.y - o.position.y),
			Rect2(-far, CITY.position.y, far + CITY.position.x, CITY.size.y), Rect2(CITY.end.x, CITY.position.y, far, CITY.size.y), Rect2(-far, CITY.end.y, far * 2, far)]:
		var box := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		for shore: Array in data["shores"]:
			for part in Geometry2D.intersect_polygons(_line(shore), box):
				pile.shape(part, tone)
	veil = pile.mesh()

func _ways() -> void:
	var streets := _read("streets")
	var kinds: Dictionary = layout["road_kinds"]
	var pile := Pile.new()
	var rows := [[], [], [], []]
	for e: Dictionary in streets["edges"]:
		if e.has("old"):
			continue
		var line := Roads.Graph.curve(e["line"])
		rows[WAYS[e["kind"]][3]].append([line, e["kind"]])
		if not e["line"].all(func(q: Array) -> bool: return Roads.OPEN.grow(20.0).has_point(Vector2(q[0], q[1]))):
			shut.append([line, float(kinds[e["kind"]]["drawn"]) + 1.8])
		names.append([e["name"], line, float(e["long"]), e["kind"]])
	for row: Array in rows:
		for filling in 2:
			for r: Array in row:
				var w: Array = WAYS[r[1]]
				if r[1] == "track":
					if filling:
						pile.strip(r[0], 1.6, Color(w[1]), true)
					continue
				var half := float(kinds[r[1]]["drawn"]) + (0.0 if filling else float(w[2]))
				var tone := Color(w[1] if filling else w[0])
				pile.strip(r[0], half, tone)
				for at: Vector2 in [r[0][0], r[0][-1]]:
					pile.disc(at, half, tone)
				if filling and r[1] == "motorway":
					pile.strip(r[0], 0.6, Color(w[0]))
	for r: Array in data["rails"]:
		_rail(pile, _line(r), Color("4c4a50"))
	var Railway: GDScript = load("res://scripts/world/railway.gd")
	var ring := PackedVector2Array()
	var many := int(Railway.total() / 8.0)
	for k in many + 1:
		var p: Vector3 = Railway.at(fposmod(Railway.total() * k / many, Railway.total()))[0]
		ring.append(Vector2(p.x, p.z))
	_rail(pile, ring, Color("2f6f7a"))
	for f: Array in data["ferries"]:
		for p in _line(f):
			pile.disc(p, 3.2, Color("e9f2f0"))
	ways = pile.mesh()

static func _rail(pile: Pile, line: PackedVector2Array, tone: Color) -> void:
	pile.strip(line, 3.4, Color("ffffff"))
	pile.strip(line, 1.0, tone)
	var run := 0.0
	for k in line.size() - 1:
		var d := line[k + 1] - line[k]
		run += d.length()
		if run > 13.0:
			run = 0.0
			var n := d.normalized()
			pile.strip(PackedVector2Array([line[k] - n.orthogonal() * 3.0, line[k] + n.orthogonal() * 3.0]), 0.7, tone)

func _houses() -> void:
	var all := _read("plots")
	var of := {"farm": "village"}
	for d: Dictionary in layout["districts"]:
		of[d["id"]] = d["kind"]
	var pile := Pile.new()
	for layer in 3:  # Shadow, edge, roof.
		for p: Array in all["plots"]:
			var t := Transform2D(-deg_to_rad(p[5]), Vector2(p[0], p[1]))
			var w: float = p[2] / 2.0
			var d: float = p[3] / 2.0
			if layer == 0:
				t.origin += Vector2.ONE * minf(float(p[4]) * 0.12, 6.0)
			var tone := Color(ROOF.get(of[all["districts"][int(p[7])]], "bd9f88"))
			tone = tone.lerp(CLOSED, 0.35).lightened(float((int(p[0]) * 7 + int(p[1]) * 3) % 5) * 0.02)  # Quiet: nobody can go into them yet.
			if layer == 2:
				pile.block(t, w - EDGE, d - EDGE, tone)
			else:
				pile.block(t, w, d, tone.darkened(0.18) if layer else Color(0.25, 0.3, 0.4, 0.16))
			if layer == 2 and data["signs"].has(p[6]):
				_put(Vector2(p[0], p[1]), p[6], ShopNames.at(p[6], str(data["signs"][p[6]][3]).get_slice(",", 0), Vector2(p[0], p[1])), is_open(Vector2(p[0], p[1])))
	houses = pile.mesh()

func _put(at: Vector2, sign_: String, name_: String, open: bool) -> void:
	(places.get_or_add(Vector2i((at / 128.0).floor()), []) as Array).append([at, sign_, name_, open])

static func is_open(p: Vector2) -> bool:
	return Roads.OPEN.has_point(p) or CITY.has_point(p)

## The old city from its own list of shapes, in the colours of the map.
func _city(world: Node3D) -> void:
	var pile := Pile.new()
	for s: Dictionary in world.map_shapes:
		var h: Vector2 = s["size"] / 2.0
		var a: Vector2 = s["at"]
		if s["size"].x > 300.0 and world.wide:  # The bare ground: the painted land shows it.
			continue
		if s["wall"]:
			continue
		var tone := tint(s["color"])
		if tone == CLOSED and minf(h.x, h.y) > 2.0:
			pile.block(Transform2D(0.0, a + Vector2.ONE * 1.2), h.x, h.y, Color(0.25, 0.3, 0.4, 0.16))
			pile.block(Transform2D(0.0, a), h.x, h.y, tone.darkened(0.18))
			pile.block(Transform2D(0.0, a), h.x - EDGE, h.y - EDGE, tone)
		else:
			pile.quad(a - h, a + Vector2(h.x, -h.y), a + h, a + Vector2(-h.x, h.y), tone)
	for r: Rect2 in world.rooms:
		var b := r.grow(0.9)
		pile.quad(b.position, Vector2(b.end.x, b.position.y), b.end, Vector2(b.position.x, b.end.y), WALL)
		pile.quad(r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), ENTER)
	for s: Dictionary in world.map_shapes:
		if s["wall"]:
			var h: Vector2 = s["size"] / 2.0
			var a: Vector2 = s["at"]
			pile.quad(a - h, a + Vector2(h.x, -h.y), a + h, a + Vector2(-h.x, h.y), WALL)
	city = pile.mesh()

static func tint(c: Color) -> Color:
	if c == Color("8d8a84"):  # A closed block (city_world.gd _block, _mass).
		return CLOSED
	if c.b > c.r * 1.2:
		return SEA
	if c.g > c.r * 1.05 and c.g > c.b * 1.08:
		return Color("c2e2ae").lerp(Color(c, 1.0), 0.1)
	if c.s < 0.16:
		return Color("ffffff") if c.v < 0.45 else Color("e9eaea")
	return Color(c, 1.0).lerp(PAPER, 0.6)

## Everything that lies still. `on` is moved and scaled by whoever shows it.
func draw_on(on: CanvasItem, with_veil: bool) -> void:
	on.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if ready:
		on.draw_rect(Rect2(-9000, -9000, 18000, 18000), SEA)
		on.draw_texture_rect(land, _box(data["land"]), false)
		on.draw_texture_rect(land_near, _box(data["near"]), false)
	on.draw_mesh(city, null)
	if ready:
		on.draw_mesh(ways, null)
		on.draw_mesh(houses, null)
		if with_veil:
			on.draw_mesh(veil, null)

static func _box(v: Array) -> Rect2:
	return Rect2(v[0], v[1], v[2] - v[0], v[3] - v[1])

## A round sign, `r` is half its size.
func sign_at(on: CanvasItem, id: String, at: Vector2, r: float, fade := 1.0) -> void:
	var s: Array = data["signs"].get(id, data["signs"]["grocer"])
	var n: float = data["sign_size"]
	on.draw_texture_rect_region(signs, Rect2(at - Vector2(r, r) * 1.3, Vector2(r, r) * 2.6), Rect2(float(s[0]) * n, float(s[1]) * n, n, n), Color(1, 1, 1, fade))

## Shops and services within reach: [[place, sign, name, open]].
func near(p: Vector2, reach: float) -> Array:
	var out := []
	var from := Vector2i(((p - Vector2.ONE * reach) / 128.0).floor())
	var to := Vector2i(((p + Vector2.ONE * reach) / 128.0).floor())
	for x in range(from.x, to.x + 1):
		for y in range(from.y, to.y + 1):
			for one: Array in places.get(Vector2i(x, y), []):
				if one[0].distance_to(p) < reach:
					out.append(one)
	return out
