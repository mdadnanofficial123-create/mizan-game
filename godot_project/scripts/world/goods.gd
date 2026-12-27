extends RefCounted
## A model of its own for every item in data/items.json, in real sizes, standing on the ground at the origin.
## Used in the hand, on shelves and for the pictures in the bag and the shops.

const Kit := preload("res://scripts/world/kit.gd")
const Arms := preload("res://scripts/systems/arms.gd")
const Things := preload("res://scripts/world/things.gd")

static var fine := true  # Off for the many copies on the shelves.

static func has(id: String) -> bool:
	return id in ALL or Things.has(id)

const ALL := ["bread", "milk", "eggs", "rice", "lentils", "onion", "tomato", "chicken", "lamb", "fish", "flour", "oil", "sugar", "tea", "spices", "dates", "apple", "orange", "cheese", "honey", "water_bottle", "juice", "coffee", "ice_cream", "sandwich", "kebab", "pastry",
	"lentil_soup", "omelette", "shakshuka", "chicken_rice", "lamb_stew", "fish_rice", "fresh_bread", "salad", "mint_tea", "date_cake", "toolbox", "tape", "screws", "plank", "bulb", "paint", "tyre_kit", "first_aid", "umbrella", "torch", "jerrycan", "rod", "bait", "tent",
	"kite", "seeds", "soap", "rope", "spade", "flowers", "perfume", "book", "toy_car", "scarf", "cat_food", "cloth", "spice_sack", "date_box", "pots", "carpet", "honey_crate", "leather", "radio", "stolen_watch", "ring", "sapling", "stick", "bat", "pan", "pipe", "bottle", "shoes", "slippers", "sunglasses", "headphones", "football", "teddy", "plates", "basket"]

static func m(color: String, rough := 0.7) -> StandardMaterial3D:
	return Kit.mat(Color(color), rough)

## A smooth ball, stretched to these half sizes.
static func ball(n: Node3D, at: Vector3, half: Vector3, color: String, rough := 0.55) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radial_segments = 20 if fine else 10
	s.rings = 10 if fine else 5
	s.radius = 1.0
	s.height = 2.0
	var mi := Kit.put(n, s, m(color, rough), at)
	mi.scale = half
	return mi

static func turn(n: Node3D, line: Array, color: String, rough := 0.6, at := Vector3.ZERO) -> MeshInstance3D:
	return Kit.put(n, Kit.lathe(line, 22), m(color, rough), at)

static func box(n: Node3D, size: Vector3, at: Vector3, color: String, rough := 0.7) -> MeshInstance3D:
	return Kit.box(n, size, at, m(color, rough))

static func stick(n: Node3D, a: Vector3, b: Vector3, r: float, color: String, rough := 0.6) -> MeshInstance3D:
	return Kit.limb(n, a, b, r, r, m(color, rough), 8)

static func hoop(n: Node3D, at: Vector3, r: float, thick: float, color: String, rough := 0.6) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = r - thick
	t.outer_radius = r + thick
	t.rings = 24
	t.ring_segments = 10
	return Kit.put(n, t, m(color, rough), at)

## A soft bag of flour, rice and the like, with a band of colour and a folded top.
static func bag(n: Node3D, color: String, band: String, high := 0.22, wide := 0.13) -> void:
	ball(n, Vector3(0, high * 0.42, 0), Vector3(wide * 0.52, high * 0.45, wide * 0.29), color, 0.9)
	box(n, Vector3(wide * 0.94, high * 0.62, wide * 0.52), Vector3(0, high * 0.42, 0), color, 0.9)
	box(n, Vector3(wide * 1.06, high * 0.26, wide * 0.6), Vector3(0, high * 0.42, 0), band, 0.8)
	box(n, Vector3(wide * 0.8, high * 0.16, wide * 0.16), Vector3(0, high * 0.88, 0), color, 0.9)
	box(n, Vector3(wide * 0.82, high * 0.05, wide * 0.2), Vector3(0, high * 0.95, 0), band, 0.8)

static func bowl(n: Node3D, inside: String, color := "f1ece0", r := 0.085) -> void:
	turn(n, [Vector2(0, 0), Vector2(r * 0.5, 0), Vector2(r * 0.55, 0.008), Vector2(r * 0.92, 0.04), Vector2(r, 0.06), Vector2(r * 0.94, 0.06), Vector2(r * 0.86, 0.042), Vector2(0, 0.02)], color, 0.3)
	turn(n, [Vector2(0, 0.05), Vector2(r * 0.93, 0.05)], inside, 0.5)

static func plate(n: Node3D, color := "f1ece0") -> void:
	turn(n, [Vector2(0, 0), Vector2(0.07, 0), Vector2(0.12, 0.014), Vector2(0.118, 0.018), Vector2(0.07, 0.007), Vector2(0, 0.007)], color, 0.3)

static func scatter(n: Node3D, seed_of: int, many: int, r: float, y: float, half: Vector3, colors: Array, heap := 0.0) -> void:
	var g := RandomNumberGenerator.new()
	g.seed = seed_of
	for i in many:
		var d := sqrt(g.randf()) * r
		var a := g.randf() * TAU
		var b := ball(n, Vector3(cos(a) * d, y + heap * (1.0 - d / r), sin(a) * d), half, colors[g.randi() % colors.size()], 0.7)
		b.rotation = Vector3(g.randf(), g.randf() * TAU, g.randf()) if half.x != half.z else Vector3.ZERO

static func jar(n: Node3D, inside: String, lid: String, r := 0.04, high := 0.11, label := "") -> void:
	turn(n, [Vector2(0, 0), Vector2(r * 0.9, 0), Vector2(r, 0.008), Vector2(r, high * 0.78), Vector2(r * 0.8, high * 0.88), Vector2(0, high * 0.88)], inside, 0.12)
	turn(n, [Vector2(0, high * 0.86), Vector2(r * 0.88, high * 0.86), Vector2(r * 0.88, high), Vector2(0, high)], lid, 0.5)
	if label != "":
		turn(n, [Vector2(r * 1.01, high * 0.2), Vector2(r * 1.01, high * 0.6)], label, 0.9)

static func cup(n: Node3D, inside: String, color := "f4efe4") -> void:
	turn(n, [Vector2(0, 0), Vector2(0.028, 0), Vector2(0.038, 0.075), Vector2(0.034, 0.075), Vector2(0.026, 0.006), Vector2(0, 0.006)], color, 0.3)
	turn(n, [Vector2(0, 0.062), Vector2(0.034, 0.062)], inside, 0.2)

static func crate(n: Node3D, color: String) -> void:
	for s: float in [-1.0, 1.0]:
		for y: float in [0.035, 0.095]:
			box(n, Vector3(0.36, 0.045, 0.014), Vector3(0, y, s * 0.12), color, 0.9)
			box(n, Vector3(0.014, 0.045, 0.24), Vector3(s * 0.175, y, 0), color, 0.9)
	box(n, Vector3(0.35, 0.012, 0.24), Vector3(0, 0.008, 0), color, 0.9)

static func make(id: String) -> Node3D:
	var n := Node3D.new()
	if Things.has(id) and Things.table()[id].has("kinds"):
		n.add_child(Things.whole(id))
		return n
	match id:
		"football":
			n.add_child(Things.whole("ball", Color("23262b"), 0.11))
			n.get_child(0).position.y = 0.11
	return n
