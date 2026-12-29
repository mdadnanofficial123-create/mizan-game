extends SceneTree
## The net of roads: the old city as a grid, then the whole island with its curves. Traffic and the guide are let loose on both.
## godot --headless --path godot_project -s tests/roads.gd

const Roads := preload("res://scripts/world/roads.gd")
const Graph := preload("res://scripts/world/road_graph.gd")
const Traffic := preload("res://scripts/world/traffic.gd")
const Ribbons := preload("res://scripts/bigger/ribbons.gd")

## Stands in for the world: it only has to put up the poles of the lights.
class Town extends Node3D:
	var street := []
	func frail(_kind: String, t: Transform3D, _size: Vector3, _mid: Vector3, make: Callable, up: Node) -> Dictionary:
		var n := Node3D.new()
		n.transform = t
		up.add_child(n)
		make.call(n)
		return {"node": n}

class Man extends Node3D:
	var model := Node3D.new()
	func _init() -> void:
		add_child(model)

class Ride extends Node3D:
	var mode := "drive"
	var car := Node3D.new()

class Game extends Node3D:
	var player := Man.new()
	var rides := Ride.new()

var fails := 0
var ribbons: Ribbons  # The surface of the island, as it is built.

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
	print(("PASS  " if ok else "FAIL  ") + what)

func _init() -> void:
	_go.call_deferred()

func _go() -> void:
	Roads.wide = true
	Roads.use(Roads.city())
	_grid()
	await _net("city", 20.0, Vector3(0, 0, 0))
	var t := Time.get_ticks_msec()
	var island: Graph = Graph.from_files(Roads.grid(true))
	print("the island is read in %d ms: %d nodes, %d roads" % [Time.get_ticks_msec() - t, island.nodes.size(), island.edges.size()])
	var named := {}
	for e: Array in island.edges:
		for n: Vector2i in e:
			named[n] = true
	check(island.edges.size() == JSON.parse_string(FileAccess.get_file_as_string("res://data/world/streets.json"))["edges"].size() + island.nodes.filter(func(n: Vector2i) -> bool: return n.y == Graph.HALFWAY).size() and named.size() == island.nodes.size(), "no road of the plan is lost")
	Roads.use(island)
	var read := func(name_: String) -> Dictionary: return JSON.parse_string(FileAccess.get_file_as_string("res://data/world/%s.json" % name_))
	ribbons = Ribbons.new(read.call("layout"), read.call("streets"))
	await _net("Crescent Heights", 25.0, Vector3(20, 0, -560))
	await _net("Glass Bay and motorway", 25.0, Vector3(640, 0, -430))
	_guide()
	Roads.use(null)
	var known := Roads.nodes().size()
	check(known > 79 and known < 300 and Roads.city().nodes.size() == 79, "the game knows the city and Crescent Heights (%d junctions)" % known)
	print("ROADS %d failed" % fails)
	quit(mini(fails, 1))

func _grid() -> void:
	var ok := true
	for e: Array in Roads.edges():
		for w: Array in [e, [e[1], e[0]]]:
			var d := (Roads.at(w[1]) - Roads.at(w[0])).normalized()
			ok = ok and Roads.lane(w[0], w[1], 9.0).is_equal_approx(Roads.at(w[0]) + d * 15.0 + Vector3(-d.z, 0, d.x) * 1.75)
			ok = ok and is_equal_approx(Roads.length(w[0], w[1]), Roads.at(w[0]).distance_to(Roads.at(w[1])) - 12.0)
	check(ok, "the lanes of the old city lie where they always were")
	check(Roads.nodes().size() == 79 and not Roads.has_road(Vector2i(1, 3), Vector2i(1, 4)) and Roads.has_road(Vector2i(2, 2), Vector2i(3, 2)) and not Roads.open(Vector2i(2, 2), Vector2i(3, 2)), "park, road works and squares are as before (%d nodes)" % Roads.nodes().size())

## True when a point in the junction n is on tarmac: on one of its roads or on the ground between them.
func _on_tar(n: Vector2i, p: Vector3) -> bool:
	if _outside(p) < 0.0:
		return true
	if ribbons == null or n.y != Graph.ISLAND:
		return false
	var pile := Ribbons.Pile.new()
	var town := Town.new()
	ribbons.build_node(pile, n.x, town)
	town.free()
	var v: PackedVector3Array = pile.v.get("tar", PackedVector3Array())
	for i in range(0, v.size(), 3):
		if Geometry2D.point_is_inside_triangle(Vector2(p.x, p.z), Vector2(v[i].x, v[i].z), Vector2(v[i + 1].x, v[i + 1].z), Vector2(v[i + 2].x, v[i + 2].z)):
			return true
	return false

## Metres outside the edge of the road or junction that a point lies in. Less than 0 is on it.
func _outside(p: Vector3) -> float:
	return Roads.edge_far(p)

func _net(called: String, seconds: float, here: Vector3) -> void:
	# Every way through every junction in reach.
	var gap := 0.0
	var off_tar := []
	var turns := 0
	var town := Town.new()
	root.add_child(town)
	var man := Man.new()
	man.position = here
	town.add_child(man)
	var traffic: Node3D = Traffic.new()
	town.add_child(traffic)
	traffic.set_physics_process(false)
	for n in Roads.nodes():
		if Roads.at(n).distance_to(here) > 420.0:
			continue
		for a in Roads.neighbours(n):
			for c in Roads.neighbours(n):
				if a == c or Roads.heading(a, n, Roads.length(a, n)).dot(Roads.heading(n, c)) < -0.85:  # Traffic takes no hairpins.
					continue
				var curve: Curve3D = traffic._turn(a, n, c)
				turns += 1
				gap = maxf(gap, curve.sample_baked(0.0).distance_to(Roads.lane(a, n, Roads.length(a, n))))
				gap = maxf(gap, curve.sample_baked(curve.get_baked_length()).distance_to(Roads.lane(n, c, 0.0)))
				for i in 5:
					var p := curve.sample_baked(curve.get_baked_length() * i / 4.0)
					if not _on_tar(n, p):
						off_tar.append("%s>%s>%s at %d,%d, %.1f m from a road" % [a, n, c, p.x, p.z, _outside(p)])
						break
	check(gap < 0.05, "%s: %d turns begin and end on their lanes (gap %.3f m)" % [called, turns, gap])
	check(off_tar.is_empty(), "%s: turns stay on the tarmac (%d do not%s)" % [called, off_tar.size(), ": " + str(off_tar.slice(0, 6)) if off_tar else ""])
	traffic.player = man
	var t := Time.get_ticks_msec()
	traffic.setup()
	var ready := Time.get_ticks_msec() - t
	for i in 40:  # All cars that may move come to the player.
		traffic.sorting = 0.0
		traffic._stay_near(1.0)
	var was := {}
	var fast := {}
	var jump := -INF
	var worst := ""
	var off := -INF
	var hit := 0
	var way := 0.0
	var near := 0
	var spent := 0
	var steps := int(seconds * 60.0)
	for i in steps:
		var tick := Time.get_ticks_usec()
		traffic._physics_process(1.0 / 60.0)
		spent += Time.get_ticks_usec() - tick
		for c: Dictionary in traffic.cars:
			var p: Vector3 = c["node"].position
			var id: int = c["node"].get_instance_id()
			if was.has(id):
				var step: float = p.distance_to(was[id])
				if step < 10.0:  # More is a car that was sent somewhere else.
					way += step
					step -= maxf(c["v"], fast[id]) / 20.0  # Far away a car moves in every third step. What is more than its own speed is a jump.
					if step > jump:
						jump = step
						worst = "%s>%s>%s at %d,%d, %s" % [c["a"], c["b"], c["next"], p.x, p.z, "turning" if c["curve"] else "%.1f of %.1f m" % [c["s"], Roads.length(c["a"], c["b"])]]
			was[id] = p
			fast[id] = c["v"]
		if i % 30 == 0:
			for c: Dictionary in traffic.cars:
				var p: Vector3 = c["node"].position
				if p.distance_to(here) > 110.0:
					continue
				near += 1
				if c["curve"] == null:
					off = maxf(off, _outside(p))
				for o: Dictionary in traffic.cars:
					if not is_same(o, c) and o["node"].position.distance_to(p) < 1.6:
						hit += 1
						print("  close: %s %s>%s %.1f %s and %s %s>%s %.1f %s" % [c["kind"], c["a"], c["b"], c["s"], c["curve"] != null, o["kind"], o["a"], o["b"], o["s"], o["curve"] != null])
		if i % 300 == 299:
			await process_frame
	check(jump < 0.15, "%s: cars move without a jump (at most %.2f m more than their speed, %s)" % [called, jump, worst])
	check(off < 0.0, "%s: cars on their lanes stay on the road (%.2f m from its edge)" % [called, -off])
	check(hit == 0, "%s: no car stands in another (%d)" % [called, hit])
	check(way / traffic.cars.size() / seconds > 1.0, "%s: traffic flows (%.1f m/s on average, %.0f cars near)" % [called, way / traffic.cars.size() / seconds, near / (seconds * 2.0)])
	print("      %s: lights ready in %d ms, %.2f ms for each step" % [called, ready, spent / 1000.0 / steps])
	town.free()

func _guide() -> void:
	var game := Game.new()
	root.add_child(game)
	game.add_child(game.player)
	game.add_child(game.rides.car)
	var g: Node = load("res://scripts/systems/guide.gd").new()  # It needs GameState, which is not there yet when this file is read.
	g.game = game
	g.links = Roads.edges()
	var home := Vector3(-18, 0, -10)
	for to: Array in [["Rose Hill", Vector3(-150, 0, -1000)], ["Glass Bay", Vector3(830, 0, -470)], ["Ain Zaytun", Vector3(-1500, 0, -1650)], ["Qasr Rimal", Vector3(-2050, 0, 1250)], ["Marsa", Vector3(-1250, 0, 1620)], ["Deepwater Port", Vector3(1500, 0, 700)]]:
		game.player.position = home
		g.goal = to[1]
		var t := Time.get_ticks_usec()
		g.find()
		var ms := (Time.get_ticks_usec() - t) / 1000.0
		var off := -INF
		for i in range(1, g.path.size() - 1):
			off = maxf(off, _outside(Vector3(g.path[i].x, 0, g.path[i].y)))
		var straight := home.distance_to(to[1])
		check(g.path.size() > 6 and off < 0.0 and g.left < straight * 2.6, "the guide leads to %s: %d m, %d m as the bird flies, %.1f ms" % [to[0], g.left, straight, ms])
	g.free()
	game.free()
