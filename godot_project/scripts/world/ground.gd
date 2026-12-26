extends RefCounted
## What lies under a wheel or a foot. The table data/materials.json holds every surface and every material: vehicles, breakage
## and loose things all read it here. Where which surface lies is drawn once, one dot for each metre, from the shapes of the map.

const Roads := preload("res://scripts/world/roads.gd")

static var _table := {}
static var names: Array = []

var dots: Image
var corner := Vector2.ZERO
var hills_from := INF
var island := false
var known := {}  # What lies on the island, by half metre, as far as somebody asked.

static func table() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string("res://data/materials.json"))
		names = _table["surfaces"].keys()
	return _table

static func surface(id: String) -> Dictionary:
	return table()["surfaces"][id]

static func material(id: String) -> Dictionary:
	return table()["materials"][id]

static func physics(id: String) -> PhysicsMaterial:
	var m := PhysicsMaterial.new()
	m.friction = material(id)["friction"]
	m.bounce = material(id)["bounce"]
	return m

func draw(world: Node3D) -> void:
	var by_color := {}
	for id: String in table()["surfaces"]:
		for c: String in surface(id)["colors"]:
			by_color[Color(c).to_html(false)] = names.find(id)
	var area := Rect2(world.outer[0], world.outer[2], world.outer[1] - world.outer[0], world.outer[3] - world.outer[2]).grow(130.0)
	corner = area.position.floor()
	dots = Image.create(int(area.size.x) + 1, int(area.size.y) + 1, false, Image.FORMAT_R8)
	var paving := names.find("paving")
	dots.fill(Color8(paving, 0, 0))
	for s: Dictionary in world.map_shapes:
		if s["wall"]:
			continue
		var r := Rect2(s["at"] - s["size"] / 2.0 - corner, s["size"])
		dots.fill_rect(Rect2i(Vector2i(r.position.round()), Vector2i(r.end.round()) - Vector2i(r.position.round())), Color8(by_color.get((s["color"] as Color).to_html(false), paving), 0, 0))
	hills_from = 230.0 if world.wide else INF
	island = world.wide

## The surface here: its name, for `surface()`.
func at(p: Vector3) -> String:
	if p.z > hills_from and p.y > 0.12:
		return "grass"
	if island and p.z < Roads.OPEN.end.y:
		return _on_island(Vector2(p.x, p.z))
	var d := Vector2i(floori(p.x - corner.x), floori(p.z - corner.y))
	if dots == null or d.x < 0 or d.y < 0 or d.x >= dots.get_width() or d.y >= dots.get_height():
		return "grass"
	return names[dots.get_pixelv(d).r8]

## How well tyres hold here. `wet` runs from 0 to 1.
static func grip(id: String, wet: float) -> float:
	var s := surface(id)
	return lerpf(s["grip"], s["wet"], clampf(wet, 0.0, 1.0))

## The roads of the island are no shapes of the map, so the net is asked.
func _on_island(p: Vector2) -> String:
	var key := Vector2i((p * 2.0).floor())
	if not known.has(key):
		if known.size() > 6000:
			known.clear()
		var hit: Array = Roads.net().closest(p, false, true)
		var way: Roads.Graph.Way = hit[2]
		known[key] = ("paving" if way.kind == "alley" else ("gravel" if way.kind == "track" else "asphalt")) if hit[0] < 0.0 else ("paving" if hit[0] < way.walk else "grass")
	return known[key]
