extends Node
## Shows the way, like a navigation app: a line along the roads to your mark, the next turn and how far it is.
## The mark is set on the big map (M), or picked from a list with the app Navigate on the phone.

const Roads := preload("res://scripts/world/roads.gd")
const NEAR := 40.0  # On foot and this close, the way is straight.

var game: Node3D
var goal := Vector3.INF
var name_text := ""
var path := PackedVector2Array()  # From the player to the goal, in metres on the ground.
var left := 0.0
var turn := "straight"  # straight, left, right, back, or there
var turn_in := 0.0
var links: Array = []  # Every open road once, as [from, to]. Empty until the game starts.
var wait := 0.0
var on: bool:
	get: return goal != Vector3.INF

func start() -> void:
	links = Roads.edges().filter(func(e: Array) -> bool: return Roads.open(e[0], e[1]))
	game.hud.show_guide(self)
	game.city.phone.apps["Navigate"] = [func() -> String: return "To %s, %d m" % [name_text, int(left)] if on else "Show me the way", choose]

func lead(at: Vector3, called: String) -> void:
	goal = Vector3(at.x, 0, at.z)
	name_text = called if called != "" else "your mark"
	find()

func stop() -> void:
	goal = Vector3.INF
	path = PackedVector2Array()

## Where the player, or what carries the player, points. The body alone is wrong inside a vehicle.
func facing() -> float:
	var r: Node3D = game.rides
	match r.mode:
		"drive": return r.car.global_rotation.y
		"bus", "lift":
			if not r.seat.is_empty():
				return r.seat["node"].global_rotation.y
		"fly":
			return game.city.flights.heading()
		"pilot":
			return game.city.pilot.heading()
	return game.player.model.global_rotation.y

func _physics_process(delta: float) -> void:
	if not on:
		return
	wait -= delta
	if wait <= 0.0:
		wait = 0.35
		find()

static func flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

## The closest point on any road: [distance, point, road, metres after its beginning].
func _on_road(p: Vector2) -> Array:
	return Roads.net().closest(p)

func road_far(at: Vector3) -> float:
	if links.is_empty():
		links = Roads.edges()
	return float(_on_road(flat(at))[0])

func find() -> void:
	var here := flat(game.player.global_position)
	var end := flat(goal)
	var wheels: bool = game.rides.mode in ["drive", "bike"]
	path = PackedVector2Array([here, end])
	if game.rides.mode in ["fly", "pilot", "boat"] or here.distance_to(end) < (14.0 if wheels else NEAR) or links.is_empty():
		_measure()
		return
	var a := _on_road(here)
	var b := _on_road(end)
	# A way over the roads makes no sense when both ends lie far out in the fields.
	if float(a[0]) + float(b[0]) > here.distance_to(end):
		_measure()
		return
	var middle: Array[Vector2] = []
	if a[2] != b[2]:
		middle = _over(a, b, wheels)
	else:
		middle.assign(a[2].between(a[3], b[3]))
	var out: Array[Vector2] = [here, a[1]]
	out.append_array(middle)
	out.append(b[1])
	out.append(end)
	path.clear()
	for q in out:
		if path.is_empty() or path[path.size() - 1].distance_to(q) > 0.6:
			path.append(q)
	_measure()

## The shortest way from one place on a road to another, both from _on_road(). Turning round costs something extra for a car.
func _over(start_at: Array, end_at: Array, wheels: bool) -> Array[Vector2]:
	var road_a: Roads.Graph.Way = start_at[2]
	var road_b: Roads.Graph.Way = end_at[2]
	var ahead := Vector2(sin(facing()), cos(facing()))
	var cost := {}
	var came := {}
	var open_list: Array = []
	for n: Vector2i in [road_a.a, road_a.b]:
		var at := flat(Roads.at(n))
		var to_it: Vector2 = at - start_at[1]
		if not road_a.straight and to_it != Vector2.ZERO:  # On a bend the road sets off another way than its end lies.
			to_it = flat(road_a.heading(start_at[3])) * (-1.0 if n == road_a.a else 1.0)
		cost[n] = (start_at[3] if n == road_a.a else road_a.long - start_at[3]) + (45.0 if wheels and to_it.normalized().dot(ahead) < -0.3 else 0.0)
		open_list.append(n)
	while not open_list.is_empty():
		var best := 0
		for i in open_list.size():
			if cost[open_list[i]] < cost[open_list[best]]:
				best = i
		var n: Vector2i = open_list[best]
		open_list.remove_at(best)
		for m in Roads.neighbours(n):
			var c: float = cost[n] + Roads.net().way(n, m).long
			if came.has(n) and Roads.heading(came[n], n, Roads.length(came[n], n)).dot(Roads.heading(n, m)) < 0.8:
				c += 9.0  # Fewer bends are easier to follow.
			if c < float(cost.get(m, INF)) - 0.01:
				cost[m] = c
				came[m] = n
				if not open_list.has(m):
					open_list.append(m)
	var last: Vector2i = road_b.a
	var best_cost := INF
	for n: Vector2i in [road_b.a, road_b.b]:
		var c: float = float(cost.get(n, INF)) + (end_at[3] if n == road_b.a else road_b.long - end_at[3])
		if c < best_cost:
			best_cost = c
			last = n
	var out: Array[Vector2] = []
	if best_cost == INF:
		return out
	var stops: Array[Vector2i] = [last]
	while came.has(stops[0]):
		stops.push_front(came[stops[0]])
	# The nodes, and between them the bends of the roads.
	out.append_array(road_a.between(start_at[3], 0.0 if stops[0] == road_a.a else road_a.long))
	for i in stops.size():
		out.append(flat(Roads.at(stops[i])))
		if i + 1 < stops.size():
			var w := Roads.net().way(stops[i], stops[i + 1])
			out.append_array(w.between(0.0, w.long))
	out.append_array(road_b.between(0.0 if last == road_b.a else road_b.long, end_at[3]))
	return out

## How far it still is, and what comes next.
func _measure() -> void:
	left = 0.0
	turn = "straight"
	turn_in = 0.0
	var found := false
	for i in path.size() - 1:
		left += path[i].distance_to(path[i + 1])
		if found or i + 2 >= path.size() or (i == 0 and path.size() > 2 and path[0].distance_to(path[1]) < 6.0):
			continue
		var bend := (path[i + 1] - path[i]).angle_to(path[i + 2] - path[i + 1])
		if absf(bend) > 0.6:
			found = true
			turn = "right" if bend > 0.0 else "left"
			turn_in = left
	if left < 6.0:
		turn = "there"
	elif path.size() > 1:
		var first := path[1] if path[0].distance_to(path[1]) > 6.0 or path.size() < 3 else path[2]
		var f := facing()
		if (first - path[0]).normalized().dot(Vector2(sin(f), cos(f))) < -0.55:
			turn = "back"
			turn_in = 0.0

func words() -> String:
	return {"straight": "Straight on", "left": "Turn left", "right": "Turn right", "back": "Turn round", "there": "You are there"}[turn]

## The list on the phone: what is on your mind now, home, and every place you know, the nearest first.
func choose() -> bool:
	var here: Vector3 = game.player.global_position
	var rows := []
	var to := []
	if on:
		rows.append({"text": "Stop showing the way", "note": "To " + name_text})
		to.append(null)
	for id: String in game.goals():
		if id != "own_mark" and game.world.places.has(id):
			var at: Vector3 = game.world.places[id]["pos"]
			if not to.any(func(t: Variant) -> bool: return t != null and t[0].distance_to(at) < 3.0):
				rows.append({"text": "What you have to do now", "note": id.capitalize(), "right": "%d m" % int(here.distance_to(at))})
				to.append([at, id.capitalize()])
	var known: Array = game.city.atlas.known.keys().filter(func(id: String) -> bool: return id == "home" or game.world.venues.has(id))
	known.sort_custom(func(a: String, b: String) -> bool: return here.distance_to(game.city.atlas.place_of(a)) < here.distance_to(game.city.atlas.place_of(b)))
	for id: String in known:
		var at: Vector3 = game.city.atlas.place_of(id)
		var called: String = "Home" if id == "home" else str(game.world.venues[id]["name"])
		rows.append({"text": called, "right": "%d m" % int(here.distance_to(at))})
		to.append([at, called])
	for s: Dictionary in GameState.city.get("vehicles", []):
		if s["at"].size() == 4:
			var at := Vector3(s["at"][0], 0, s["at"][2])
			rows.append({"text": "Your " + str(game.city.garage.kinds[s["kind"]]["name"]).to_lower(), "right": "%d m" % int(here.distance_to(at))})
			to.append([at, "your vehicle"])
	var i: int = await game.sheet.open("Navigate", "Where to? The way is drawn on the small map.", rows)
	if i < 0:
		return false
	if to[i] == null:
		game.city.atlas.set_mark(null)
	else:
		game.city.atlas.set_mark(flat(to[i][0]), to[i][1])
	return true
