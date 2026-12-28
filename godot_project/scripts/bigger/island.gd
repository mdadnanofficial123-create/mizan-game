extends "res://scripts/bigger/streamer.gd"
## The island in the game: the streamer, joined to the city. What stands in a tile becomes part of the city while the tile is there
## (things that break, parked cars, traffic lights, lamps after dark) and is taken out again when the tile goes. Nothing
## of a tile is remembered: broken lamps stand again when one comes back, as those of the city do after three minutes.

const Roads := preload("res://scripts/world/roads.gd")
const Graph := preload("res://scripts/world/road_graph.gd")
const FROM := -226.0  # The city is south of this.

var game: Node3D  # Comes later than the world, see courtyard.gd.
var world: Node3D
var guests := {}  # tile: {"frails": [their numbers], "cars": [...], "lights": [junctions]}
var spare: Array[int] = []  # Numbers in world.frails that are free again.

func setup() -> void:
	world = get_parent()
	super()
	_land()

func wanted(p: Array) -> bool:
	return p[1] < FROM

## The first row of tiles reaches into the city. Only what lies beyond the ring line counts.
func gap(k: Vector2i, p: Vector3) -> float:
	var box := Rect2(Vector2(k) * ribbons.tile, Vector2.ONE * ribbons.tile)
	var q := Vector2(p.x, p.z)
	return q.distance_to(q.clamp(box.position, Vector2(box.end.x, minf(box.end.y, FROM))))

func _mine(k: Vector2i) -> bool:
	return (k.y + 0.5) * ribbons.tile < FROM + 40.0

## The coast north of the city, and the sea.
func _land() -> void:
	var coast := PackedVector2Array()
	for q: Array in JSON.parse_string(FileAccess.get_file_as_string("res://data/world/layout.json"))["coast"]:
		coast.append(Vector2(q[0], q[1]))
	var north := PackedVector2Array([Vector2(-4000, -4000), Vector2(4000, -4000), Vector2(4000, FROM), Vector2(-4000, FROM)])
	var v := PackedVector3Array()
	for part: PackedVector2Array in Geometry2D.intersect_polygons(coast, north):
		for i in Geometry2D.triangulate_polygon(part):
			v.append(Vector3(part[i].x, -0.6, part[i].y))
	for i in range(0, v.size(), 3):  # All of them face up.
		if (v[i + 2] - v[i]).cross(v[i + 1] - v[i]).y < 0.0:
			var t := v[i + 1]
			v[i + 1] = v[i + 2]
			v[i + 2] = t
	Kit.put(self, Kit.faceted(v), Kit.lawn_mat(Color("7d9a52")))
	var sea := PlaneMesh.new()
	sea.size = Vector2(16000, 8000)
	Kit.put(self, sea, Kit.mat(Color("4f8296"), 0.12), Vector3(0, -2.5, FROM - 4000.0))

func _process(delta: float) -> void:
	if game:
		var car: Variant = game.rides.car if game.rides and game.rides.mode == "drive" else null
		var now: Vector3 = car.global_position if car else game.player.global_position
		ahead = ahead.lerp(((now - at) / maxf(delta, 0.001)).limit_length(60.0), minf(1.0, delta * 3.0))
		at = now
		hurry = gap(ribbons.key(Vector2(at.x, at.z)), at) < 1.0 and not here.has(ribbons.key(Vector2(at.x, at.z))) and at.z < FROM
		hurry = hurry or (game.hud.fade.modulate.a > 0.97 and not near_ready())
	super(delta)

func _came(k: Vector2i, tile: Node3D) -> void:
	var mine := {"frails": [], "cars": tile.parked_cars.duplicate(), "lights": tile.lights.keys(), "laid": tile.laid}
	for f: Dictionary in tile.frails:
		var i: int = spare.pop_back() if spare.size() > 0 else world.frails.size()
		if i == world.frails.size():
			world.frails.append(f)
		else:
			world.frails[i] = f
		f["body"].collision_layer |= 1 << 19  # breakage.gd looks for these.
		f["body"].set_meta("frail_id", i)
		mine["frails"].append(i)
		if f.has("light"):
			f["light"].light_energy = Kit.night * float(f["light"].get_meta("power", 1.6))
	world.parked_cars.append_array(tile.parked_cars)
	for n: Vector2i in tile.lights:
		if world.traffic.junctions.has(n):
			world.traffic.junctions[n]["lamps"] = tile.lights[n]
			world.traffic.junctions[n].erase("seen")  # New lamps.
			world.traffic._show_lights(world.traffic.junctions[n])
	guests[k] = mine

func _left(k: Vector2i) -> void:
	var mine: Dictionary = guests.get(k, {})
	if mine.is_empty():
		return
	guests.erase(k)
	for n: Vector2i in mine["lights"]:
		if world.traffic.junctions.has(n):
			world.traffic.junctions[n]["lamps"] = []
	var breakage: Node = game.city.breakage if game and game.city else null
	for i: int in mine["frails"]:
		if breakage and breakage.hurt.has(i):
			breakage.forget(i)
		world.frails[i] = {}
		spare.append(i)
	for w: Dictionary in mine["cars"]:
		world.parked_cars.erase(w)
