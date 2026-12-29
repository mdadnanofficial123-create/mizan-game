extends RefCounted
## Goods on the shelves of the corner shop, and the water station.

const Kit := preload("res://scripts/world/kit.gd")

const COLORS := [Color("c2453c"), Color("3d86b3"), Color("6f9a45"), Color("d9a441"), Color("8a5a80"), Color("e9e4d6"), Color("e08a2e"), Color("2f7d6b")]

const Interiors := preload("res://scripts/world/interiors.gd")
const ShopNames := preload("res://scripts/world/shop_names.gd")
const GOODS := ["milk", "eggs", "rice", "lentils", "flour", "oil", "sugar", "tea", "cheese", "water_bottle", "juice", "soap", "cat_food", "cereal", "pasta", "coffee", "butter", "yogurt", "jam", "pickles", "bean_tin", "tomato_tin", "tuna", "salt", "crisps", "chocolate", "soda", "cola", "detergent", "sponge", "tissues", "toothpaste"]

static func shop(w: Node3D, c: Vector3) -> void:
	Kit.shop = "shop"
	var m := Kit.mat(Color("ddd3c0"))
	var h := 3.4
	w._wall(c + Vector3(-5, 0, -4.5), c + Vector3(5, 0, -4.5), h, m, [Vector2(0.6, 2.6), Vector2(4.0, 2.0), Vector2(6.8, 2.6)], 0.25, 2.6)
	for x: float in [-3.1, 3.1]:
		Kit.box(w, Vector3(2.6, 0.7, 0.25), c + Vector3(x, 0.35, -4.5), m, true)
	w._wall(c + Vector3(-5, 0, 4.5), c + Vector3(5, 0, 4.5), h, m)
	w._wall(c + Vector3(-5, 0, -4.5), c + Vector3(-5, 0, 4.5), h, m)
	w._wall(c + Vector3(5, 0, -4.5), c + Vector3(5, 0, 4.5), h, m)
	w._flat(Vector2(10, 9), c, Color("cfd0cb"), 0.03)
	for i in 9:
		for k in 8:
			if (i + k) % 2 == 0:
				Kit.box(w, Vector3(1.1, 0.004, 1.1), c + Vector3(-4.4 + i * 1.1, 0.032, -3.9 + k * 1.1), Kit.mat(Color("b9c4c0"), 0.5))
	Kit.box(w, Vector3(10.4, 0.2, 9.4), c + Vector3(0, h + 0.1, 0), m, true)
	w._block(c + Vector3(0, h + 0.2, 0), Vector3(10.2, 6.2, 9.2), Color("cbb79c"), false)
	Kit.box(w, Vector3(9.6, 0.7, 0.2), c + Vector3(0, 3.0, -4.75), Kit.mat(Color("2f7d4f")))
	w.sign_board(c + Vector3(0, 3.0, -4.88), PI, ShopNames.of("shop", "Corner Shop"), Vector2(4.6, 0.6), Color("2f7d4f"))
	for i in 8:
		var strip := Kit.box(w, Vector3(1.2, 0.06, 1.3), c + Vector3(-4.2 + i * 1.2, 2.5, -5.3), Kit.mat(Color("f1eee6") if i % 2 == 0 else Color("2f7d4f")))
		strip.rotation.x = -0.25
	for x: float in [-2.2, 1.6]:
		Kit.box(w, Vector3(0.25, 0.06, 6.0), c + Vector3(x, h - 0.05, 0), Kit.night_mat("shop_tube", Color("f4f4ee"), Color("ffffff"), 1.2))
	for z: float in [1.4, 4.0]:
		_shelf(w, c + Vector3(-1.4, 0, z), 6.0, int(z * 10))
	_counter(w, c + Vector3(3.2, 0, -0.6))
	# Baskets of fruit and bread by the window.
	for i in 3:
		var b := c + Vector3(-4.1 + i * 0.95, 0, -3.7)
		Kit.box(w, Vector3(0.8, 0.6, 0.6), b + Vector3(0, 0.3, 0), Kit.mat(Color("8a6748")), true)
		Interiors.heap(w, ["orange", "bread", "apple"][i], Vector2(0.74, 0.54)).position = b + Vector3(0, 0.605, 0)
	w._room_light("light_shop", c + Vector3(0, 2.8, -1), 9.0)
	w.rooms.append(Rect2(c.x - 5, c.z - 4.5, 10, 9))
	w._place("shop", c + Vector3(1.8, 0, -0.6), 1.6, 1.9)
	w._place("cat_food", c + Vector3(-3.4, 0, 0.3), 1.6, 2.3)
	Kit.shop = ""

static func _shelf(w: Node3D, c: Vector3, wide: float, seed_no: int) -> void:
	var frame := Kit.mat(Color("8d9499"), 0.5)
	Kit.block(w, Vector3(wide, 1.9, 0.6), c + Vector3(0, 0.95, 0))
	Kit.box(w, Vector3(wide, 1.9, 0.04), c + Vector3(0, 0.95, 0), Kit.mat(Color("c3c8c9"), 0.6))
	for x: float in [-wide / 2.0, 0.0, wide / 2.0]:
		Kit.box(w, Vector3(0.04, 1.9, 0.6), c + Vector3(x, 0.95, 0), frame)
	for row in 4:
		var y := 0.12 + row * 0.46
		Kit.box(w, Vector3(wide, 0.03, 0.6), c + Vector3(0, y, 0), frame)
		for s: float in [-1.0, 1.0]:
			Kit.box(w, Vector3(wide, 0.05, 0.01), c + Vector3(0, y, s * 0.305), Kit.mat(Color("f4e2a0")))
			for q in 6:
				var r := Node3D.new()
				r.position = c + Vector3(-wide / 2.0 + wide * (q + 0.5) / 6.0, y + 0.016, s * 0.15)
				w.add_child(r)
				Interiors.row(r, GOODS[(seed_no + row * 7 + q + (11 if s > 0.0 else 0)) % GOODS.size()], Vector3.ZERO, wide / 6.0 - 0.1, 0.40, 0.27)

static func _counter(w: Node3D, c: Vector3) -> void:
	Kit.box(w, Vector3(0.8, 0.95, 3.2), c + Vector3(0, 0.48, 0), Kit.mat(Color("8a6748")), true)
	Kit.box(w, Vector3(0.9, 0.06, 3.3), c + Vector3(0, 0.98, 0), Kit.mat(Color("d9cfbd"), 0.4))
	for i in 5:
		Kit.box(w, Vector3(0.02, 0.7, 0.5), c + Vector3(-0.41, 0.48, -1.28 + i * 0.64), Kit.mat(Color("a17d58")))
	# Till, scale and a jar of sweets.
	Kit.box(w, Vector3(0.4, 0.14, 0.42), c + Vector3(0.1, 1.08, 0.3), Kit.mat(Color("3b4046"), 0.4))
	Kit.box(w, Vector3(0.04, 0.24, 0.34), c + Vector3(0.0, 1.27, 0.3), Kit.mat(Color("22252a"), 0.3))
	Kit.box(w, Vector3(0.32, 0.08, 0.3), c + Vector3(0, 1.05, -0.35), Kit.mat(Color("c9ced2"), 0.3))
	Kit.put(w, Kit.lathe([Vector2(0.0, 0), Vector2(0.17, 0.03), Vector2(0.18, 0.05), Vector2(0, 0.03)], 14), Kit.mat(Color("d9a441"), 0.3), c + Vector3(0, 1.1, -0.35))
	Interiors.row(w, "sweets", c + Vector3(-0.1, 1.01, 1.1), 0.2)
	# Shelves behind the shopkeeper.
	for y: float in [1.3, 1.75, 2.2]:
		Kit.box(w, Vector3(0.3, 0.04, 3.2), c + Vector3(1.6, y, 0), Kit.mat(Color("8a6748")))
		var r := Node3D.new()
		r.position = c + Vector3(1.6, y + 0.02, 0)
		r.rotation.y = -PI / 2.0
		w.add_child(r)
		for q in 4:
			Interiors.row(r, ["tea", "coffee", "honey", "spices", "jam", "candles", "soap", "chocolate", "sugar", "salt", "tape", "bulb"][q + int(y * 4.0) % 3 * 4], Vector3(-1.2 + q * 0.8, 0, 0), 0.72, 0.38, 0.28)

static func water_station(w: Node3D, c: Vector3) -> void:
	Kit.box(w, Vector3(2.4, 2.3, 1.1), c + Vector3(0, 1.15, 0.7), Kit.mat(Color("3d86b3")), true)
	w.sign_board(c + Vector3(0, 1.85, 0.12), PI, "Free clean water", Vector2(2.0, 0.44), Color("245f88"))
	Kit.box(w, Vector3(2.8, 0.12, 2.2), c + Vector3(0, 2.4, 0.2), Kit.mat(Color("c8c5bc")))
	var steel := Kit.mat(Color("c9ced2"), 0.25)
	Kit.box(w, Vector3(1.9, 0.75, 0.04), c + Vector3(0, 1.1, 0.13), steel)
	Kit.box(w, Vector3(1.9, 0.1, 0.42), c + Vector3(0, 0.62, -0.05), steel, true)
	for x: float in [-0.6, 0.0, 0.6]:
		Kit.limb(w, c + Vector3(x, 1.25, 0.12), c + Vector3(x, 1.25, -0.06), 0.026, 0.022, steel, 8)
		Kit.limb(w, c + Vector3(x, 1.25, -0.05), c + Vector3(x, 1.16, -0.06), 0.02, 0.018, steel, 8)
		Kit.box(w, Vector3(0.1, 0.02, 0.03), c + Vector3(x, 1.31, 0.04), Kit.mat(Color("2a62a8")))
	for i in 4:
		Kit.put(w, Kit.lathe([Vector2(0.13, 0), Vector2(0.13, 0.3), Vector2(0.04, 0.38), Vector2(0.04, 0.44), Vector2(0, 0.44)], 12), Kit.mat(Color("7fc4dd"), 0.15), c + Vector3(1.5, 0, 0.35 + i * 0.3))
	w._lamp(c + Vector3(0, 2.2, -0.4), 1.2, 6.0)
	w._place("water_station", c + Vector3(0, 0, -0.6), 1.9, 2.1)
