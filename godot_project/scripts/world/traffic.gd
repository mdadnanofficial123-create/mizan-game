extends Node3D
## Vehicles on the road grid. They keep to the right, keep their distance, obey the lights and stop
## for people. Junctions let one road go at a time, then hold every car while people cross.

const CLOSE := 30.0  # Metres from the player within which every driver decides in every step.
const Car := preload("res://scripts/world/car.gd")
const Kit := preload("res://scripts/world/kit.gd")
const Roads := preload("res://scripts/world/roads.gd")
const Streets := preload("res://scripts/world/streets.gd")
const StreetKit := preload("res://scripts/world/street_kit.gd")

const SPEED := 11.0  # 40 km/h, as the signs say.
const TURN_SPEED := 5.5
const LONG := 3.0  # Half a length. A bus or a truck needs the whole width of a corner.
const COUNT := 24
const BUS_ROUTE: Array[Vector2i] = [Vector2i(2, 2), Vector2i(1, 2), Vector2i(0, 2), Vector2i(0, 1), Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0),
	Vector2i(4, 0), Vector2i(4, 1), Vector2i(4, 2), Vector2i(4, 3), Vector2i(4, 4), Vector2i(3, 4), Vector2i(2, 4), Vector2i(2, 3)]

const RING: Array[Vector2i] = [Vector2i(0, 0), Vector2i(0, -1), Vector2i(0, -2), Vector2i(1, -2), Vector2i(2, -2), Vector2i(2, -1), Vector2i(3, -1), Vector2i(4, -1), Vector2i(5, -1), Vector2i(5, 0), Vector2i(5, 1), Vector2i(5, 2), Vector2i(5, 3), Vector2i(5, 4), Vector2i(4, 4), Vector2i(4, 5),
	Vector2i(4, 6), Vector2i(3, 6), Vector2i(2, 6), Vector2i(1, 6), Vector2i(0, 6), Vector2i(0, 5), Vector2i(0, 4), Vector2i(-1, 4), Vector2i(-1, 3), Vector2i(-1, 2), Vector2i(-1, 1), Vector2i(-1, 0)]

const LENSES := ["red", "amber", "green", "dont", "walk"]  # Parts of the traffic light, in the order of StreetKit.lens().

var seven: Array[Vector2i] = []  # The way of line 7, see streets.gd.

signal hooted(at: Vector3)

var cars: Array[Dictionary] = []
var junctions := {}
## Positions the cars must stop for: [position, radius]. Filled each tick by whoever runs the scene.
var in_way: Array = []
var hulks := Callable()  # Wrecks and vehicles left on the road, as [node, half length, half width]. They are solid.
var watch_out := Callable()
var rng := RandomNumberGenerator.new()
var engine: AudioStream
var player: Node3D  # In the open city, cars and lights far from the player rest.
var sorting := 0.0
var went := 0.0  # Metres a second the player covers, on whatever.
var was_here := Vector3.ZERO
var on_lane := {}  # [from, to] -> cars on that lane. Filled once per physics step.
var on_curve := {}  # junction -> cars turning in it.
var tick := 0
var careful := 1.0  # Slower on wet roads and in fog.

func setup(engine_sound: AudioStream = null) -> void:
	rng.seed = 11
	engine = engine_sound
	for n in Roads.nodes():
		var ways := Roads.neighbours(n)
		junctions[n] = {"ways": ways, "lit": ways.size() >= 3, "turn": rng.randi() % maxi(1, ways.size()), "state": "go", "time": 0.0, "walkers": 0, "waiting": 0, "lamps": [], "asleep": false}
		if ways.size() >= 3 and n.y < Roads.Graph.ISLAND:  # The lights of the island come with its tiles.
			for from in ways:
				_signal(n, from)
	var paints := [Color("c9ccd0"), Color("33506e"), Color("e9e6de"), Color("7a2f34"), Color("23272c"), Color("6f7a5c"), Color("b98a3c"), Color("4f7a8c")]
	for i in 3:
		var leg := i * 5
		add_car("bus", Color("2f7d6b"), BUS_ROUTE[leg], BUS_ROUTE[leg + 1], 4.0)
	if Roads.wide:
		for i in 3:
			add_car("bus", Color("b5552e"), RING[i * 9], RING[i * 9 + 1], 4.0, 5)
		seven = Streets.line_seven()
		if range(seven.size()).all(func(i: int) -> bool: return Roads.has_road(seven[i], seven[(i + 1) % seven.size()])):  # Not on a net without the island.
			for i: int in [2, 9]:
				add_car("bus", Color("4a5f94"), seven[i], seven[i + 1], 4.0, 7)
	var lanes := []
	for e: Array in Roads.city().edges:
		if Roads.open(e[0], e[1]):
			lanes.append_array([e, [e[1], e[0]]])
	var tries := 0
	while cars.size() < (32 if Roads.wide else COUNT) and tries < 400:
		tries += 1
		var way: Array = lanes[rng.randi() % lanes.size()]
		var s := rng.randf_range(4.0, Roads.length(way[0], way[1]) - 8.0)
		if room_at(way[0], way[1], s, 12.0):
			add_car((["car", "tuktuk", "car", "van", "car", "truck", "car", "pickup", "car", "sport", "van"][cars.size() % 11] if Roads.wide else ("van" if cars.size() % 5 == 4 else "car")), paints[cars.size() % paints.size()], way[0], way[1], s)

func add_car(kind: String, color: Color, a: Vector2i, b: Vector2i, s: float, line := 2) -> Dictionary:
	var node := Car.build(kind, color, true)
	add_child(node)
	var size: Vector3 = Car.SIZE[kind]
	var half := size.z / 2.0
	var wide := size.x / 2.0
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	Car.solid(kind, body)  # As it is seen: whoever climbs on the bonnet stands on the bonnet.
	node.add_child(body)
	var c := {"node": node, "kind": kind, "half": half, "wide": wide, "a": a, "b": b, "s": s, "v": 0.0, "next": b, "curve": null, "bus": kind == "bus", "route": [], "goal": -1.0,
		"dwell": 0.0, "served": "", "arrived": false, "blocked": 0.0, "rider": false, "way": {5: RING, 7: seven}.get(line, BUS_ROUTE), "line": line, "color": color.to_html(false),
		"aside": 0.0, "side_goal": 0.0, "drift": 0.0, "passing": {}, "think": rng.randf() * 0.4, "rub": 0.0, "blinks": 0, "brakes": 0.0, "habit": _habit(kind)}
	c["next"] = _choose(c)
	cars.append(c)
	_put(c)
	if engine and cars.size() % 2 == 0:
		var p := AudioStreamPlayer3D.new()
		p.stream = engine
		p.add_to_group("hum")
		p.unit_size = 5.0
		p.max_distance = 45.0
		p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP  # Lower once it has passed.
		p.volume_db = -10.0
		p.autoplay = true
		node.add_child(p)
	return c

## No two drivers are alike: how fast, how close behind others, how straight in the lane, how quick at the lights.
func _habit(kind: String) -> Dictionary:
	if kind == "bus":
		return {"pace": 1.0, "gap": 0.0, "sway": 0.0, "wave": 0.0, "push": 1.0, "late": 0.0, "bold": 0.0}
	var careless := rng.randf() < 0.2
	return {"pace": rng.randf_range(0.84, 1.14) + (0.12 if careless else 0.0), "gap": rng.randf_range(0.0, 1.6) if not careless else 0.0, "sway": rng.randf_range(0.03, 0.12) if not careless else rng.randf_range(0.18, 0.34),
		"wave": rng.randf() * 60.0, "push": rng.randf_range(0.75, 1.25), "late": rng.randf_range(0.1, 0.7) if not careless else rng.randf_range(0.6, 1.8), "bold": rng.randf() + (0.3 if careless else 0.0)}

func remove_car(c: Dictionary) -> void:
	cars.erase(c)
	c["node"].queue_free()

## Another vehicle somewhere far from this place, for one that is gone.
func refill(from: Vector3) -> void:
	var paints := ["c9ccd0", "33506e", "e9e6de", "7a2f34", "23272c", "6f7a5c", "b98a3c", "4f7a8c"]
	for e: Array in Roads.edges():
		if cars.size() < 32 and Roads.open(e[0], e[1]) and Roads.lane(e[0], e[1], 10.0).distance_to(from) > 90.0 and room_at(e[0], e[1], 10.0, 14.0) and rng.randf() < 0.3:
			add_car(["car", "car", "van", "pickup", "truck"][rng.randi() % 5], Color(paints[rng.randi() % paints.size()]), e[0], e[1], 10.0)
			return

## True when the road is long enough and no vehicle is within `gap` metres of this spot on its lane.
func room_at(a: Vector2i, b: Vector2i, s: float, gap: float) -> bool:
	if s > Roads.length(a, b) - 4.0:
		return false
	var p := Roads.lane(a, b, s)
	return cars.all(func(c: Dictionary) -> bool: return c["node"].position.distance_to(p) > gap)

## Moves other vehicles away so that a bus or a lift can appear here.
func clear_spot(a: Vector2i, b: Vector2i, s: float, keep: Dictionary = {}) -> void:
	var p := Roads.lane(a, b, s)
	for c in cars.duplicate():
		if c != keep and not c["rider"] and not c.has("chase") and c["node"].position.distance_to(p) < 15.0:
			for e: Array in Roads.edges():
				if Roads.open(e[0], e[1]) and Roads.lane(e[0], e[1], 12.0).distance_to(p) > 40.0 and room_at(e[0], e[1], 12.0, 14.0) and not c["bus"]:
					place_car(c, e[0], e[1], 12.0)
					break
			if c["bus"]:
				var way: Array[Vector2i] = c["way"]
				var i := (way.find(c["a"]) + 5) % way.size()
				place_car(c, way[i], way[(i + 1) % way.size()], 4.0)

func place_car(c: Dictionary, a: Vector2i, b: Vector2i, s: float) -> void:
	c.merge({"a": a, "b": b, "s": s, "v": 0.0, "curve": null, "served": "", "dwell": 0.0}, true)
	c["next"] = _choose(c)
	_put(c)

func _choose(c: Dictionary) -> Vector2i:
	if c["bus"]:
		return c["way"][(c["way"].find(c["b"]) + 1) % c["way"].size()]
	if c["route"].size() > 0:
		return c["route"].pop_front()
	var ways := Roads.neighbours(c["b"]).filter(func(n: Vector2i) -> bool: return n != c["a"])
	var d := Roads.heading(c["a"], c["b"], Roads.length(c["a"], c["b"]))
	ways = ways.filter(func(m: Vector2i) -> bool: return d.dot(Roads.heading(c["b"], m)) > -0.85)  # Nobody takes a hairpin.
	return ways[rng.randi() % ways.size()] if ways.size() > 0 else c["a"]  # Back again at a dead end.

# --- Lights ------------------------------------------------------------------

func _signal(n: Vector2i, from: Vector2i) -> void:
	junctions[n]["lamps"].append(signal_at(get_parent(), self, n, from))

## A traffic light for those who come from `from`. `w` is the city or a tile of the island, `up` the node that holds the light.
static func signal_at(w: Node3D, up: Node3D, n: Vector2i, from: Vector2i) -> Dictionary:
	var long := Roads.length(from, n)
	var d := Roads.heading(from, n, long)
	var pole := Roads.lane(from, n, long) - d * 0.7 + Roads.right_of(d) * (Roads.lane(n, from, 0.0).distance_to(Roads.lane(from, n, long)) / 2.0 + 0.6)
	var turn := Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.z)), Vector3.ZERO)
	var f: Dictionary = w.frail("signal", Transform3D(Basis.IDENTITY, pole), Vector3(0.15, 3, 0.15), Vector3(0, 1.5, 0), func(q: Node3D) -> void:
		for part in StreetKit.piece(q, "signal", turn):
			if String(part.name) in LENSES:
				part.material_override = StreetKit.lens(LENSES.find(String(part.name)), false), up)
	f["node"].set_meta("moves", true)  # Its lights change colour, so they are never joined with others.
	StreetKit.share(w, f, LENSES)
	var lamps: Array = LENSES.map(func(id: String) -> Node: return f["node"].get_node(id))
	for i in lamps.size():
		lamps[i].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if Roads.wide:
			Kit.fade_far(lamps[i], 170.0 if i < 3 else 60.0, 30.0 if i < 3 else 10.0)
	return {"from": from, "lamps": lamps, "shown": ""}

func _light(j: Dictionary, from: Vector2i) -> String:
	if j["asleep"]:
		return "green"
	if j["state"] == "go" and j["ways"][j["turn"]] == from:
		return "green"
	if j["state"] == "clear" and j["ways"][j["turn"]] == from:
		return "amber"
	return "red"

func _show_lights(j: Dictionary) -> void:
	var now_shown := [j["state"], j["turn"], j["asleep"], j["lamps"].size()]
	if j.get("seen", []) == now_shown:
		return
	j["seen"] = now_shown
	for l: Dictionary in j["lamps"]:
		var now := _light(j, l["from"])
		var foot := "walk" if j["state"] == "walk" and not j["asleep"] else "dont"
		if now + foot != l["shown"]:
			l["shown"] = now + foot
			for i in LENSES.size():
				l["lamps"][i].material_override = StreetKit.lens(i, LENSES[i] in [now, foot])

func inside(n: Vector2i) -> int:
	return cars.filter(func(c: Dictionary) -> bool: return c["curve"] != null and c["b"] == n).size() if on_lane.is_empty() else on_curve.get(n, []).size()

func _wanted(n: Vector2i, from: Vector2i) -> bool:
	return on_lane.get([from, n], []).any(func(c: Dictionary) -> bool: return c["s"] > Roads.length(from, n) - 26.0)

func _run_junction(n: Vector2i, delta: float) -> void:
	var j: Dictionary = junctions[n]
	j["time"] += delta
	match j["state"]:
		"go":
			var from: Vector2i = j["ways"][j["turn"]]
			if j["time"] > 7.0 or (j["time"] > 1.6 and not _wanted(n, from)):
				j["state"] = "clear"
				j["time"] = 0.0
		"clear":
			if j["time"] > 1.0 and inside(n) == 0:
				j["time"] = 0.0
				j["turn"] = (j["turn"] + 1) % j["ways"].size()
				# People get their turn once in every round.
				j["state"] = "walk" if j["turn"] == 0 and j["waiting"] > 0 else "go"
		"walk":
			if j["time"] > 3.0 and j["walkers"] == 0:
				j["state"] = "go"
				j["time"] = 0.0
	_show_lights(j)

## True while people may step onto the crossings of this junction. One that sleeps, far from the player, never changes its lights: nobody waits for it.
func may_walk(n: Vector2i) -> bool:
	var j: Dictionary = junctions[n]
	return not j["lit"] or j["asleep"] or (j["state"] == "walk" and j["time"] < 2.4)

# --- Driving -----------------------------------------------------------------

## Keeps the traffic where the player is, and lets far junctions sleep.
func _stay_near(delta: float) -> void:
	sorting -= delta
	if sorting > 0.0 or player == null:
		return
	sorting = 0.5
	var here := player.global_position
	# How fast one goes decides how far ahead a car may be set down: nobody meets one that was not there a moment ago.
	went = lerpf(went, minf(here.distance_to(was_here) / 0.5, 70.0), 0.6)
	was_here = here
	var on := went * 4.0
	for n: Vector2i in junctions:
		junctions[n]["asleep"] = Roads.at(n).distance_to(here) > 135.0
	var camera := get_viewport().get_camera_3d()
	var edges := []
	for c in cars:
		if c["bus"] or c["rider"] or c["goal"] >= 0.0 or c.has("chase") or c["node"].position.distance_to(here) < 165.0 + on:
			continue
		if edges.is_empty():
			edges = Roads.net().near(Vector2(here.x, here.z), 140.0 + on)
			if edges.is_empty():
				return
		for i in 10:
			var e: Array = edges[rng.randi() % edges.size()]
			var way := e if rng.randf() < 0.5 else [e[1], e[0]]
			var p := Roads.lane(way[0], way[1], 10.0)
			var far := p.distance_to(here)
			if Roads.open(e[0], e[1]) and far > 60.0 + on * 0.5 and far < 140.0 + on and room_at(way[0], way[1], 10.0, 12.0) and (camera == null or far > 110.0 + on or not camera.is_position_in_frustum(p + Vector3(0, 1, 0))):
				place_car(c, way[0], way[1], 10.0)
				break

func _sort_cars() -> void:
	on_lane.clear()
	on_curve.clear()
	for c in cars:
		if c.has("chase"):  # Has left its lane in anger, see nerve.gd.
			continue
		if c["curve"] == null:
			on_lane.get_or_add([c["a"], c["b"]], []).append(c)
		else:
			on_curve.get_or_add(c["b"], []).append(c)

func _physics_process(delta: float) -> void:
	tick += 1
	if Roads.wide:
		_stay_near(delta)
	_sort_cars()
	# Lights change every few seconds: each junction thinks 15 times a second, in turns.
	var turn := tick
	for n: Vector2i in junctions:
		turn += 1
		if turn % 4 == 0 and junctions[n]["lit"] and not junctions[n]["asleep"]:
			_run_junction(n, delta * 4.0)
	if tick % 2 == 0 or on_foot.is_empty():
		on_foot = watch_out.call() if watch_out.is_valid() else []
	var people := on_foot
	var here := player.global_position if player and Roads.wide else Vector3.ZERO
	for c in cars:
		if c.has("chase"):
			people = people + [[c["node"].position, 1.6, true]]
	in_way = hulks.call() if hulks.is_valid() else []
	for h: Array in in_way:  # Two rings, one for each end.
		var way: Vector3 = h[0].global_basis.z * Vector3(1, 0, 1)
		for k: float in [-0.5, 0.5]:
			people = people + [[h[0].global_position + way * float(h[1]) * k, float(h[2]) + 0.15, true, h[0]]]
	_sort_people(people)
	for i in cars.size():
		var c := cars[i]
		if c.has("chase"):
			if c["blinks"] != 0 or c["brakes"] > 0.0:
				c["blinks"] = 0
				c["brakes"] = 0.0
				_show_lamps(c)
			continue
		var far: float = c["node"].position.distance_squared_to(here) if Roads.wide else 0.0
		if c["rider"] or far < CLOSE * CLOSE:
			_drive(c, delta, _people_near(c))
		elif far < 12100.0:  # A driver farther off makes up their mind 30 times a second and rolls on in between.
			if (tick + i) % 2 == 0 or not _roll(c, delta):
				_drive(c, delta * 2.0, _people_near(c), delta)
		elif (tick + i) % 3 == 0:
			_drive(c, delta * 3.0, _people_near(c))  # Too far away to see the difference.

## Whoever is in the way of cars, by squares of the map, so that a driver looks at those near by and not at the whole city.
const SQUARE := 45.0  # Farther than any driver looks for people.
var squares := {}
var on_foot := []  # Asked for 30 times a second: nobody on foot gets 10 cm far in between.
var around_square := {}

func _sort_people(people: Array) -> void:
	squares.clear()
	around_square.clear()
	for o: Array in people:
		var at := Vector2i(floori(o[0].x / SQUARE), floori(o[0].z / SQUARE))
		if squares.has(at):
			squares[at].append(o)
		else:
			squares[at] = [o]

func _people_near(c: Dictionary) -> Array:
	var p: Vector3 = c["node"].position
	var at := Vector2i(floori(p.x / SQUARE), floori(p.z / SQUARE))
	if around_square.has(at):
		return around_square[at]
	var out := []
	for x in [-1, 0, 1]:
		for z in [-1, 0, 1]:
			var there := at + Vector2i(x, z)
			if squares.has(there):
				out.append_array(squares[there])
	around_square[at] = out
	return out

## Straight on as before, without looking. False at the end of a road, where there is something to decide.
func _roll(c: Dictionary, delta: float) -> bool:
	var length: float = Roads.length(c["a"], c["b"]) if c["curve"] == null else c["curve"].get_baked_length()
	var on: float = c["s"] + c["v"] * delta * float(c.get("stretch", 1.0))
	if on >= length or c["goal"] >= 0.0:
		return false
	c["s"] = on
	c["aside"] += c["drift"] * delta
	_put(c)
	return true

## `delta` is the time since the last decision, `roll` the time in which it moves now.
func _drive(c: Dictionary, delta: float, people: Array, roll := -1.0) -> void:
	if roll < 0.0:
		roll = delta
	var length: float = Roads.length(c["a"], c["b"]) if c["curve"] == null else c["curve"].get_baked_length()
	var free := _free_ahead(c, length)
	var node: Node3D = c["node"]
	var ahead: Vector3 = node.basis.z
	var someone := false
	var own: Dictionary = c["habit"]
	free -= float(own["gap"]) * clampf(c["v"] / 4.0, 0.0, 1.0)
	_think(c, delta, length, people)
	var wary: float = 2.5 if c.get("mood", "") == "wary" else 0.0
	for o: Array in people:
		if o.size() > 3 and (o[3] == node or (not (c["passing"] as Dictionary).is_empty() and c["passing"].get("hulk") == o[3])):
			continue
		var to: Vector3 = o[0] - node.position
		var f := to.dot(ahead)
		if f > 0.0 and f < 22.0 and absf(to.dot(node.basis.x)) < c["wide"] + 0.35 + o[1]:
			if not (c["passing"] as Dictionary).is_empty() and c["passing"].get("player", false) and o[1] > 2.0:
				continue
			var gap: float = f - c["half"] - o[1] - 1.4 - (wary + 2.4 if o[1] > 2.0 or o.size() > 3 else 0.0)  # Room to pull out round a vehicle that stands there.
			if gap < free:
				free = gap
				someone = o.size() < 3  # Nobody hoots at a barrier.
	if someone and c["v"] < 0.3:
		c["blocked"] += delta
		if c["blocked"] > 4.0:
			c["blocked"] = -6.0
			hooted.emit(node.position)
	else:
		c["blocked"] = minf(c["blocked"], 0.0) if someone else 0.0
	var top: float = SPEED if c["curve"] == null else TURN_SPEED
	if c["curve"] == null and length - c["s"] < 16.0:
		top = lerpf(TURN_SPEED, SPEED, clampf((length - c["s"]) / 16.0, 0.0, 1.0))
	if c["dwell"] > 0.0:
		c["dwell"] -= delta
		top = 0.0
	top *= careful * (float(own["pace"]) if c["curve"] == null else 1.0) * (0.55 if c.has("ruined") else 1.0) * float(c.get("yield", 1.0))
	if not (c["passing"] as Dictionary).is_empty():
		top = minf(top * 1.25, 3.4 if absf(c["aside"]) < 1.9 and c["passing"]["slow"] else 99.0)
	# Some are slow to notice that the light has changed.
	if c["v"] < 0.05 and free > 1.0 and top > 0.0 and float(own["late"]) > 0.0:
		c["asleep"] = float(c.get("asleep", 0.0)) + delta
		if float(c["asleep"]) < float(own["late"]):
			top = 0.0
	elif c["v"] > 1.0:
		c["asleep"] = 0.0
	var safe := sqrt(2.0 * 5.0 * maxf(free, 0.0))
	var was: float = c["v"]
	c["v"] = minf(move_toward(c["v"], top, delta * (3.0 * float(own["push"]) if c["v"] < top else 7.0)), safe)
	c["rub"] = clampf(((was - c["v"]) / delta - 6.4) / 5.0, 0.0, 1.0) if was > 3.0 and top > 0.0 else 0.0  # Hard on the brakes: the tyres rub.
	_lamps(c, delta, length, was)
	_steer_aside(c, delta, length, roll)
	c["stretch"] = _stretch(c)
	c["s"] += c["v"] * roll * float(c["stretch"])
	if c["bus"] and c["curve"] == null:
		_serve_stop(c)
	if c["goal"] >= 0.0 and c["curve"] == null and c["route"].is_empty() and c["next"] == Vector2i(-1, -1) and c["s"] >= c["goal"] - 0.6:
		c["arrived"] = true
		c["v"] = 0.0
	if c["s"] >= length:
		c["s"] -= length
		if c["curve"] == null:
			c["curve"] = _turn(c["a"], c["b"], c["next"])
			on_curve.get_or_add(c["b"], []).append(c)  # The others in this step must see it.
		else:
			c["curve"] = null
			c["a"] = c["b"]
			c["b"] = c["next"]
			c["served"] = ""
			c["next"] = Vector2i(-1, -1) if c["goal"] >= 0.0 and c["route"].is_empty() else _choose(c)
	_put(c)

## Along a bend the lane is longer or shorter than the middle line on which `s` is counted. So many metres of that line go to one metre
## of the lane; else everybody on the outer side would go faster in a bend.
func _stretch(c: Dictionary) -> float:
	if c["curve"] != null or Roads.net().way(c["a"], c["b"]).straight:
		return 1.0
	var s: float = clampf(c["s"], 1.0, Roads.length(c["a"], c["b"]) - 1.0)
	return clampf(2.0 / maxf(0.1, Roads.lane(c["a"], c["b"], s - 1.0).distance_to(Roads.lane(c["a"], c["b"], s + 1.0))), 0.6, 1.6)

## Metres this vehicle can still roll before a red light, a full road or the vehicle in front.
func _free_ahead(c: Dictionary, length: float) -> float:
	var free := 60.0
	var front: float = c["s"] + c["half"]
	if c["goal"] >= 0.0 and c["next"] == Vector2i(-1, -1) and c["curve"] == null:
		free = maxf(c["goal"] - c["s"], 0.0)
	var turning: Array = on_curve.get(c["b"], [])
	if c["curve"] == null:
		for o: Dictionary in on_lane.get([c["a"], c["b"]], []):
			if o["curve"] == null and o["s"] > c["s"] and absf(o["aside"] - c["aside"]) < 1.9 and not is_same(o, c["passing"].get("of")):
				free = minf(free, o["s"] - o["half"] - front - 1.8)
		for o: Dictionary in on_lane.get([c["b"], c["a"]], []):  # Somebody who overtakes comes the other way.
			var gap: float = length - o["s"] - o["half"] - front - 2.5
			if gap > -4.0 and absf(o["aside"] + c["aside"] + _between(c)) < 1.7:
				free = minf(free, maxf(gap, 0.0) * 0.5)
		for o: Dictionary in turning:
			if o["curve"] != null and o["a"] == c["a"]:
				free = minf(free, length - front + maxf(o["s"] - o["half"], 0.0) - 1.8)
	else:
		for o: Dictionary in turning:
			if o["a"] == c["a"] and o["s"] > c["s"]:
				free = minf(free, o["s"] - o["half"] - front - 1.8)
		for o: Dictionary in on_lane.get([c["b"], c["next"]], []):
			free = minf(free, length - front + o["s"] - o["half"] - 1.8)
	# On a road shorter than the vehicle its front is over the next line at once: then it looks as soon as it arrives.
	if c["curve"] == null and c["next"] != Vector2i(-1, -1) and (front < length + 0.4 or c["s"] < 0.6):
		var j: Dictionary = junctions[c["b"]]
		var stop: bool = j["lit"] and _light(j, c["a"]) != "green"
		# Never enter a junction that cannot be left again.
		if not stop:
			for o: Dictionary in on_lane.get([c["b"], c["next"]], []):
				stop = stop or o["s"] - o["half"] < c["half"] * 2.0 + 2.5
			for o: Dictionary in turning:
				stop = stop or (not is_same(o, c) and o["a"] != c["a"] and (j["lit"] or o["next"] == c["next"] or maxf(o["half"], c["half"]) > LONG))  # Who comes from another road leaves the junction first.
			for m: Vector2i in j["ways"]:  # And who has crossed the line there, but does not turn yet.
				if m != c["a"] and not stop:
					var end := Roads.length(m, c["b"]) + 0.4
					for o: Dictionary in on_lane.get([m, c["b"]], []):
						stop = stop or (o["s"] + o["half"] >= end and (j["lit"] or o["next"] == c["next"] or maxf(o["half"], c["half"]) > LONG))
		if stop:
			free = minf(free, length - front - 0.5)
	return free

## The indicators before a junction and through it, and the brake lamps. The model hears of it only when something changes.
func _lamps(c: Dictionary, delta: float, length: float, was: float) -> void:
	var blinks: int = c["blinks"]
	if c["curve"] == null:
		var near: bool = length - c["s"] < 24.0 and c["next"] != Vector2i(-1, -1)
		if not near:
			blinks = 0
		elif blinks == 0 and c.get("asked") != [c["b"], c["next"]]:  # Worked out once for each junction.
			c["asked"] = [c["b"], c["next"]]
			blinks = _side_of(c["a"], c["b"], c["next"])
	var brakes := 0.0
	if was - c["v"] > delta * 0.8 or c["v"] < 0.05:
		brakes = 0.4
	else:  # A moment longer, so that they do not flicker behind somebody slow.
		brakes = maxf(c["brakes"] - delta, 0.0)
	var other: bool = blinks != c["blinks"] or (brakes > 0.0) != (c["brakes"] > 0.0)
	c["blinks"] = blinks
	c["brakes"] = brakes
	if other:
		_show_lamps(c)

## 1 when the way from `a` over `b` to `c` goes left, -1 when it goes right, 0 straight on.
func _side_of(a: Vector2i, b: Vector2i, c: Vector2i) -> int:
	if a == c:
		return 1
	var aside := Roads.right_of(Roads.heading(a, b, Roads.length(a, b))).dot(Roads.heading(b, c))
	return 0 if absf(aside) < 0.4 else (-1 if aside > 0.0 else 1)

func _show_lamps(c: Dictionary) -> void:
	var beat := 2.0 + fmod(float(c["habit"]["wave"]) * 0.37 + float(c["half"]), 1.0)  # Each car blinks in a time of its own.
	Car.lamps(c["node"], Vector4(-1.0, beat if c["blinks"] > 0 else 0.0, beat if c["blinks"] < 0 else 0.0, 1.0 if c["brakes"] > 0.0 else 0.0))

func _turn(a: Vector2i, b: Vector2i, c: Vector2i) -> Curve3D:
	var d := Roads.heading(a, b, Roads.length(a, b))
	var e := Roads.heading(b, c)
	var from := Roads.lane(a, b, Roads.length(a, b))
	var to := Roads.lane(b, c, 0.0)
	var pull := from.distance_to(to) * (0.3333 if d.dot(e) > 0.5 else (0.5657 if Roads.right_of(d).dot(e) > 0.0 else 0.4197))
	if a == c:  # Turning round.
		pull = 6.0
	var curve := Curve3D.new()
	curve.add_point(from, Vector3.ZERO, d * pull)
	curve.add_point(to, -e * pull, Vector3.ZERO)
	return curve

func _put(c: Dictionary) -> void:
	if c.has("chase"):
		return
	var node: Node3D = c["node"]
	if c["curve"] == null:
		var d := Roads.heading(c["a"], c["b"], c["s"])
		node.position = Roads.lane(c["a"], c["b"], c["s"])
		node.rotation.y = atan2(d.x, d.z)
	else:
		var curve: Curve3D = c["curve"]
		var length := curve.get_baked_length()
		node.position = curve.sample_baked(c["s"])
		var to := curve.sample_baked(minf(c["s"] + 0.6, length)) - curve.sample_baked(maxf(c["s"] - 0.6, 0.0))
		node.rotation.y = atan2(to.x, to.z)
	if absf(c["aside"]) > 0.001:
		node.position += Roads.right_of(node.basis.z) * c["aside"]
		node.rotation.y -= atan2(c["drift"], maxf(c["v"], 2.0))
	node.position.y = 0.02
	if c.has("knock"):  # Pushed out of its lane by a blow.
		node.position += c["knock"][0]
		node.rotation.y += c["knock"][1]

## Metres from this lane to the one that comes the other way.
func _between(c: Dictionary) -> float:
	if not c.has("between") or c["between"][0] != c["a"] or c["between"][1] != c["b"]:
		var middle := Roads.length(c["a"], c["b"]) / 2.0
		c["between"] = [c["a"], c["b"], Roads.lane(c["a"], c["b"], middle).distance_to(Roads.lane(c["b"], c["a"], Roads.length(c["b"], c["a"]) - middle))]
	return c["between"][2]

## A few times a second: is somebody fast behind me, and can I get round who is in front?
func _think(c: Dictionary, delta: float, length: float, people: Array) -> void:
	c["think"] -= delta
	if c["think"] > 0.0:
		return
	c["think"] = rng.randf_range(0.25, 0.4)
	c["side_goal"] = 0.0
	c["yield"] = 1.0
	if c["bus"] or c["rider"] or c["goal"] >= 0.0 or c["curve"] != null:
		c["passing"] = {}
		return
	var left: float = length - c["s"] - c["half"]
	var node: Node3D = c["node"]
	var pass_of: Dictionary = c["passing"]
	if not pass_of.is_empty():
		var beside: float = pass_of["at"].call()
		if beside < -c["half"] - 3.4 or beside > 40.0 or (beside > c["half"] + 5.0 and left < 12.0):
			c["passing"] = {}  # Past it, or given up in time: back into the lane.
		else:
			c["side_goal"] = -_between(c)
		return
	if left < 10.0:
		return
	# The player comes up fast from behind: over to the kerb, and slower, until they are past.
	var other := player.get_parent().get("rides") as Node if player else null
	var fast: CharacterBody3D = other.under_way() if other else null
	if fast:
		var to := fast.global_position - node.global_position
		var back := -to.dot(node.basis.z)
		if back > -c["half"] - 3.0 and back < 24.0 and absf(to.dot(node.basis.x)) < 5.0 and fast.basis.z.dot(node.basis.z) > 0.7 and fast.speed > maxf(c["v"], 2.0) + 0.5 and c["habit"]["bold"] < 1.05:
			c["side_goal"] = clampf(Roads.half(c["a"], c["b"]) - _between(c) / 2.0 - c["wide"] - 0.3, 0.0, 1.1)
			c["yield"] = 0.7
			return
	# Who is in front, and how fast?
	var ahead := INF
	var pace := 0.0
	var half := 2.2
	var at := Callable()
	var of: Dictionary = {}
	for o: Dictionary in on_lane.get([c["a"], c["b"]], []):
		if o["s"] > c["s"] and o["s"] - c["s"] < ahead and absf(o["aside"]) < 1.5:
			ahead = o["s"] - c["s"]
			of = o
	if not of.is_empty():
		pace = of["v"]
		half = of["half"]
		var a: Vector2i = c["a"]
		var b: Vector2i = c["b"]
		at = func() -> float: return of["s"] - c["s"] if of["a"] == a and of["b"] == b and of["curve"] == null else -99.0
	if fast and absf(fast.speed) < 6.0:
		var to := fast.global_position - node.global_position
		var f := to.dot(node.basis.z)
		if f > 0.0 and f < ahead and absf(to.dot(node.basis.x)) < 1.6:
			ahead = f
			pace = maxf(fast.speed, 0.0)
			of = {}
			half = float(fast.spec["half"])
			at = func() -> float: return (fast.global_position - node.global_position).dot(node.basis.z) if is_instance_valid(fast) else -99.0
	var hulk: Node3D = null
	for h: Array in in_way:
		var o: Node3D = h[0]
		var to := o.global_position - node.global_position
		var f := to.dot(node.basis.z)
		if o != node and f > 0.0 and f < ahead and absf(to.dot(node.basis.x)) < c["wide"] + float(h[2]) + 0.5:
			ahead = f
			pace = 0.0
			of = {}
			half = float(h[1])
			hulk = o
			at = func() -> float: return (o.global_position - node.global_position).dot(node.basis.z) if is_instance_valid(o) else -99.0
	if ahead > 16.0 + half or pace > SPEED * 0.72:
		return
	var stands := pace < 0.5
	if stands and not of.is_empty() and float(of["dwell"]) < 1.5 and not of.has("ruined"):
		return  # Only waits for a light.
	c["patience"] = float(c.get("patience", 0.0)) + 0.33
	if float(c["patience"]) < (1.5 if stands else 5.0 - 3.0 * float(c["habit"]["bold"])):
		return
	var speed := SPEED * 1.1
	# Metres and seconds until it is back in its lane, and how much of the other side must be free for that long.
	var road: float = (ahead + half + c["half"] + 4.0) * speed / maxf(speed - pace, 1.0)
	if left < road + 2.0:
		return
	var need := road / speed + (1.6 if stands else 0.5)
	var clear: float = need * (speed + SPEED) + 8.0
	for o: Dictionary in on_lane.get([c["b"], c["a"]], []):
		var gap: float = length - o["s"] - c["s"]
		if gap > -10.0 and gap < clear:
			return
	for o: Dictionary in on_curve.get(c["b"], []):
		if o["next"] == c["a"] and left < clear:
			return
	var way := node.basis.z
	var over := -Roads.right_of(way) * _between(c)
	for o: Array in people:  # Nobody on foot, no other wreck and no angry driver on that side.
		if o.size() > 3 and (o[3] == hulk or o[3] == node):
			var out: float = (o[0] - node.position - over).dot(node.basis.x)
			if o[3] == hulk and absf(out) < c["wide"] + o[1] + 0.1:
				return  # It lies across both lanes.
			continue
		var to: Vector3 = o[0] - node.position
		if to.dot(way) > -4.0 and to.dot(way) < clear * 0.7 and absf((to - over).dot(node.basis.x)) < c["wide"] + 1.2 + o[1] * 0.5:
			return
	c["patience"] = 0.0
	c["passing"] = {"at": at, "of": of if not of.is_empty() else null, "player": of.is_empty() and hulk == null, "hulk": hulk, "slow": stands}
	c["side_goal"] = -_between(c)

## Moves over inside the lane or out of it, never sideways on the spot.
func _steer_aside(c: Dictionary, delta: float, length: float, roll: float) -> void:
	var goal: float = c["side_goal"]
	if c["curve"] == null and absf(goal) < 0.01 and float(c["habit"]["sway"]) > 0.0:  # Nobody drives along a ruler.
		var on: float = c["s"] * 0.09 + float(c["habit"]["wave"])
		goal = float(c["habit"]["sway"]) * (sin(on) + 0.5 * sin(on * 2.3)) * clampf((length - c["s"] - 4.0) / 10.0, 0.0, 1.0)
	elif c["curve"] != null:
		goal = 0.0
	var side := clampf((goal - c["aside"]) * 1.6, -1.0, 1.0) * minf(2.6, c["v"] * 0.5)
	c["drift"] = move_toward(c["drift"], side, delta * 6.0)
	if absf(c["drift"]) > c["v"] * 0.55:
		c["drift"] = clampf(c["drift"], -c["v"] * 0.55, c["v"] * 0.55)
	c["aside"] += c["drift"] * roll

func _serve_stop(c: Dictionary) -> void:
	for s: Dictionary in Streets.STOPS:
		if c["a"] == s["a"] and c["b"] == s["b"] and c["served"] != s["id"] and absf(c["s"] - s["s"]) < 0.4:
			c["served"] = s["id"]
			c["dwell"] = 6.0
			c["v"] = 0.0
