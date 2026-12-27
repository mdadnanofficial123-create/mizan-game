extends RefCounted
## The city around the home blocks: housing, clinic, fuel station, school plot, east side, market,
## library, the big park with its football pitch, and the riverside.

const Bridges := preload("res://scripts/world/bridges.gd")
const Kit := preload("res://scripts/world/kit.gd")
const Canvas := preload("res://scripts/world/canvas.gd")
const Things := preload("res://scripts/world/things.gd")
const Interiors := preload("res://scripts/world/interiors.gd")
const Loose := preload("res://scripts/world/loose.gd")
const Skyline := preload("res://scripts/world/skyline.gd")
const Streets := preload("res://scripts/world/streets.gd")
const Rooms := preload("res://scripts/world/rooms.gd")
const House := preload("res://scripts/world/house.gd")

static func build(w: Node3D) -> void:
	var done := 0
	for part: Callable in [_garden_street, _apartments, _clinic, _fuel, _school_plot, _east_side, _small_houses, _market, _big_park, _library, _river_flats, _riverside]:
		var before := w.get_child_count()
		part.call(w)
		w.merge_since(before)
		done += 1
		w.Loading.step(0.17 + 0.0025 * done, "Building the districts")

static func _shopfront(w: Node3D, c: Vector3, yaw: float, width: float, text: String, awning: Color, open := true) -> void:
	var n := Node3D.new()
	n.position = c
	n.rotation.y = yaw
	w.add_child(n)
	if open:
		Kit.box(n, Vector3(width - 0.4, 2.2, 0.06), Vector3(0, 1.25, 0.06), Kit.night_mat("shopfront", Color("5b7480"), Color("ffd79a"), 0.9))
		Kit.box(n, Vector3(1.1, 2.2, 0.08), Vector3(width * 0.25, 1.12, 0.08), Kit.mat(Color("e9e6de")))
	else:
		for i in 9:
			Kit.box(n, Vector3(width - 0.4, 0.22, 0.05 + 0.03 * (i % 2)), Vector3(0, 0.25 + i * 0.25, 0.06), Kit.mat(Color("9aa0a3"), 0.5))
	_awning(n, width, awning)
	w.sign_board(c + n.basis * Vector3(0, 3.2, 0.12), yaw, text, Vector2(width - 0.3, 0.55), awning.darkened(0.25))

## Striped cloth over a shop window (tools/blender/market.py), `n` stands on the ground at the wall. It carries whoever lands on it.
static func _awning(n: Node3D, width: float, tone: Color) -> void:
	var size := Vector3(width / 8.0, 1, 1)
	for of: String in ["steel", "cloth"]:
		var mi := Things.whole("awning", tone, 1.0, [of])
		mi.scale = size
		n.add_child(mi)
		Kit.fade_far(mi, 170.0, 20.0)
	var body := StaticBody3D.new()
	n.add_child(body)
	Canvas.spread(body, "awning", ["cloth"], size)

## Shops side by side under one roof line, the first in the middle of `c`, going east.
static func _row(w: Node3D, c: Vector3, wide: float, deep: float, side: int, high: float, color: String, list: Array) -> void:
	for i in list.size():
		var info: Dictionary = list[i]
		info.merge({"color": color, "high": high})
		Rooms.build(w, c + Vector3(i * wide, 0, 0), wide - 0.25, deep, side, info)

static func _door(w: Node3D, pos: Vector3, yaw: float, color := Color("6f4d34")) -> void:
	w.fronts.append({"at": pos, "yaw": yaw})
	w.hung.append([w.fronts[-1], color])  # Set into the wall by Facade.hang(), when all the walls are known.

## A plain door on a wall that is not made of sections.
static func flat_door(w: Node3D, pos: Vector3, yaw: float, color: Color) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = yaw
	w.add_child(n)
	Kit.box(n, Vector3(1.2, 2.2, 0.08), Vector3(0, 1.1, 0.05), Kit.mat(color))
	Kit.box(n, Vector3(1.5, 0.1, 0.8), Vector3(0, 2.4, 0.4), Kit.mat(Color("cfc9bd")))
	Kit.box(n, Vector3(1.6, 0.14, 0.6), Vector3(0, 0.07, 0.35), Kit.mat(Color("bdb7ab")))

## North-west: older flats round a shared yard, reached by alleys.
static func _garden_street(w: Node3D) -> void:
	w._flat(Vector2(16, 14), Vector3(-63.5, 0, -63.5), Color("6f9150"), 0.02)
	for b: Array in [[Vector3(-75, 0, -75), Vector3(14, 11, 13), "cfae91"], [Vector3(-55, 0, -76), Vector3(17, 14, 11), "d8cbb2"], [Vector3(-77, 0, -55), Vector3(10, 13, 18), "c3b5a5"], [Vector3(-51, 0, -56), Vector3(10, 10, 19), "bfc4bd"], [Vector3(-64, 0, -50), Vector3(12, 12, 8), "d9b9a0"]]:
		Skyline.building(w, b[0], b[1], Color(b[2]), "front" if b[0].z == -50.0 else "")
	for p: Vector3 in [Vector3(-68, 0, -66), Vector3(-59, 0, -61), Vector3(-66, 0, -60)]:
		w._tree(p, 3.4)
	w._bench(Vector3(-63, 0, -66), 0)
	w._place("garden", Vector3(-64, 0, -45.0), 1.9, 2.4)
	# Washing hung between two posts.
	for x: float in [-66.0, -60.0]:
		Kit.limb(w, Vector3(x, 0, -69), Vector3(x, 2.1, -69), 0.04, 0.04, Kit.mat(Color("6f4d34")), 6)
	Kit.box(w, Vector3(6, 0.02, 0.02), Vector3(-63, 2.05, -69), Kit.mat(Color("d9d5ca")))
	for i in 6:
		Kit.box(w, Vector3(0.6, 0.75, 0.02), Vector3(-65.4 + i * 0.95, 1.65, -69), Kit.leaf([Color("f1eee6"), Color("5b8fb0"), Color("c2706a")][i % 3], 2.05))
	for d: Array in [[Vector3(-75, 0, -68.4), 0.0], [Vector3(-55, 0, -70.4), 0.0], [Vector3(-51, 0, -46.4), 0.0], [Vector3(-64, 0, -45.9), 0.0], [Vector3(-71.9, 0, -55), PI / 2]]:
		_door(w, d[0], d[1])
	for f in 3:
		Skyline.balcony(w, Vector3(-64, 4.2 + f * 3.1, -45.5), 0.0, f % 2 == 0)

static func _apartments(w: Node3D) -> void:
	for b: Array in [[Vector3(-28, 0, -75), Vector3(11, 17, 13), "bcc3c6"], [Vector3(-11.6, 0, -75), Vector3(11, 15, 13), "d3c7b4"]]:
		Skyline.building(w, b[0], b[1], Color(b[2]))
	if w.wide:
		_row(w, Vector3(-28.35, 0, -52), 8.65, 11.0, 0, 11.0, "cbb39a", [
			{"id": "bakery", "name": "Noor Bakery", "kind": "cafe", "sign": "b5552e", "keeper": "trader", "who": "baker", "hours": [5, 18], "sells": ["bread", "pastry", "fresh_bread", "date_cake", "sandwich"]},
			{"id": "home_barber", "name": "Corner Barber", "kind": "barber", "sign": "3f6f8c", "keeper": "man", "who": "barber", "hours": [8, 21]},
			{"id": "tailor", "name": "Needle and Thread", "kind": "tailor", "sign": "6b7f4a", "keeper": "elder", "who": "tailor", "hours": [8, 20], "sells": ["cloth", "scarf"]}])
	else:
		Skyline.building(w, Vector3(-19.7, 0, -52), Vector3(26, 11, 11), Color("cbb39a"))
	for i in 0 if w.wide else 3:
		_shopfront(w, Vector3(-28 + i * 8.3, 0, -46.45), 0.0, 7.4, ["Bakery", "Barber", "Tailor"][i], [Color("b5552e"), Color("3f6f8c"), Color("6b7f4a")][i])
	w._flat(Vector2(24, 5), Vector3(-19.7, 0, -63), Color("6f9150"), 0.02)
	for x: float in [-29.0, -22.0, -16.0, -10.0]:
		w._tree(Vector3(x, 0, -63), 3.0)
	w._bench(Vector3(-19, 0, -61), 0)

static func _clinic(w: Node3D) -> void:
	var c := Vector3(19.7, 0, -70)
	if w.wide:
		Rooms.build(w, c, 26, 14, 0, {"id": "clinic", "name": "Rahma Clinic", "kind": "ward", "color": "e6e9e8", "sign": "2f8f86", "high": 9.4, "plain": true, "beds": 4, "floor": "c9d3d0", "keeper": "sister", "who": "nurse", "hours": [6, 23]})
	else:
		Skyline.building(w, c, Vector3(26, 9.4, 14), Color("e6e9e8"))
	Kit.box(w, Vector3(26.2, 0.5, 14.2), c + Vector3(0, 3.95 if w.wide else 3.4, 0), Kit.mat(Color("2f8f86")))
	Kit.box(w, Vector3(5.0, 0.2, 3.0), c + Vector3(0, 3.0, 8.4), Kit.mat(Color("cfd8d6")))
	for x: float in [-2.3, 2.3]:
		Kit.limb(w, c + Vector3(x, 0, 9.6), c + Vector3(x, 3.0, 9.6), 0.08, 0.08, Kit.mat(Color("9aa0a3")), 8)
	if not w.wide:
		Kit.box(w, Vector3(3.2, 2.4, 0.08), c + Vector3(0, 1.2, 7.05), Kit.night_mat("clinic_door", Color("6f8f98"), Color("e6f4ff"), 0.8))
	w.sign_board(c + Vector3(0, 4.6, 7.12), 0.0, "Rahma Clinic", Vector2(5.0, 0.9), Color("2f8f86"))
	Kit.crescent(w, c + Vector3(-4.6, 4.6, 7.2), 0.42, Kit.mat(Color("c23b2e")))
	w._flat(Vector2(27, 14), Vector3(19.7, 0, -53), Color("6a6d71"), 0.02, Kit.ground_mat(Color("6a6d71")))
	for i in 9:
		w._flat(Vector2(0.12, 4.6), Vector3(8.2 + i * 2.9, 0, -48.6), Streets.PAINT, 0.03)
	for p: Array in [["car", 9.7, "c9ccd0"], ["car", 15.5, "7a2f34"], ["van", 21.3, "f1f1ee"], ["car", 27.1, "6f7a5c"]]:
		Streets.parked(w, p[0], Vector3(p[1], 0, -48.6), PI, Color(p[2]))
	w._bench(Vector3(26, 0, -60), 0)
	w._place("clinic", c + Vector3(0, 0, 8.6), 2.0, 2.4)

static func _fuel(w: Node3D) -> void:
	var c := Vector3(63, 0, -55)
	w._flat(Vector2(34, 18), c + Vector3(0, 0, 2), Color("6a6d71"), 0.02, Kit.ground_mat(Color("6a6d71")))
	Kit.box(w, Vector3(15, 0.7, 8), c + Vector3(-4, 4.9, 2), Kit.mat(Color("e8e6df")))
	Kit.box(w, Vector3(15.1, 0.3, 8.1), c + Vector3(-4, 4.8, 2), Kit.mat(Color("d9772f")))
	Kit.box(w, Vector3(13, 0.06, 0.4), c + Vector3(-4, 4.52, 2), Kit.night_mat("fuel_light", Color("eeeeea"), Color("ffffff"), 2.0))
	w._lamp(c + Vector3(-4, 4.2, 2), 2.0, 12.0)
	for x: float in [-9.0, 1.0]:
		Kit.box(w, Vector3(0.5, 4.8, 0.5), c + Vector3(x, 2.4, 2), Kit.mat(Color("d0d2d0")), true)
		Kit.box(w, Vector3(1.2, 0.2, 3.2), c + Vector3(x, 0.1, 2), Kit.mat(Color("c8c5bc")))
		for z: float in [0.9, 3.1]:
			Kit.box(w, Vector3(0.7, 1.6, 0.5), c + Vector3(x, 0.95, z), Kit.mat(Color("d9772f"), 0.4), true)
			Kit.box(w, Vector3(0.72, 0.35, 0.3), c + Vector3(x, 1.4, z), Kit.mat(Color("1f262c"), 0.3))
	if w.wide:
		_row(w, Vector3(55.5, 0, -75), 14.9, 12.0, 0, 7.0, "d5cbb9", [
			{"id": "station", "name": "Station Shop", "kind": "shop", "sign": "d9772f", "keeper": "student", "who": "attendant", "hours": [5, 23], "sells": ["sandwich", "water_bottle", "juice", "coffee", "jerrycan", "tyre_kit", "torch", "first_aid", "umbrella"]},
			{"id": "tyres", "name": "Tyres and Repairs", "kind": "garage", "sign": "3f6f8c", "keeper": "worker", "who": "tyre fitter", "hours": [7, 21]}])
	else:
		Skyline.building(w, Vector3(63, 0, -75), Vector3(30, 7, 12), Color("d5cbb9"))
		_shopfront(w, Vector3(55, 0, -68.95), 0.0, 9.0, "Station shop", Color("d9772f"))
		_shopfront(w, Vector3(66, 0, -68.95), 0.0, 9.0, "Tyres and repairs", Color("3f6f8c"))
	Streets.parked(w, "car", Vector3(73, 0, -64), 0.3, Color("b98a3c"))
	w._place("fuel", c + Vector3(-7.4, 0, 2), 2.2, 2.2)

## West: the school opens in phase 4. Until then it is a fenced plot with a court.
static func _school_plot(w: Node3D) -> void:
	w._flat(Vector2(36, 27), Vector3(-63.7, 0, -19.7), Color("8f9a62"), 0.02)
	w._flat(Vector2(15, 11), Vector3(-72, 0, -19), Color("b5653f"), 0.03)
	for s: float in [-1.0, 1.0]:
		w._flat(Vector2(15, 0.1), Vector3(-72, 0, -19 + s * 5.4), Streets.PAINT, 0.036)
		w._flat(Vector2(0.1, 11), Vector3(-72 + s * 7.4, 0, -19), Streets.PAINT, 0.036)
		var hoop := Vector3(-72 + s * 7.0, 0, -19)
		w.frail("post", Transform3D(Basis.IDENTITY, hoop), Vector3(0.2, 3, 0.2), Vector3(0, 1.5, 0), func(n: Node3D) -> void:
			Kit.limb(n, Vector3.ZERO, Vector3(0, 2.9, 0), 0.07, 0.07, Kit.mat(Color("3b4046")), 7)
			Kit.box(n, Vector3(0.06, 0.8, 1.2), Vector3(-s * 0.1, 3.0, 0), Kit.mat(Color("f1eee6")))
			for i in 10:
				var a := TAU * i / 10.0
				Kit.box(n, Vector3(0.12, 0.03, 0.04), Vector3(-s * 0.42 + cos(a) * 0.24, 2.75, sin(a) * 0.24), Kit.mat(Color("d9772f"))).rotation.y = -a + PI / 2)
	if w.wide:
		Rooms.build(w, Vector3(-55, 0, -26), 17, 11, 0, {"id": "school", "name": "Noor Street School", "kind": "class", "color": "d9c9a5", "sign": "7c2f3d", "high": 7.2, "plain": true, "keeper": "woman", "who": "teacher", "hours": [7, 17]})
	else:
		Skyline.building(w, Vector3(-55, 0, -26), Vector3(17, 7.2, 11), Color("d9c9a5"))
	Kit.box(w, Vector3(17.2, 0.5, 11.2), Vector3(-55, 3.95 if w.wide else 3.4, -26), Kit.mat(Color("7c2f3d")))
	if not w.wide:
		_door(w, Vector3(-55, 0, -20.45), 0.0, Color("3f6f8c"))
	w.sign_board(Vector3(-55, 4.4, -20.4), 0.0, "Noor Street School", Vector2(6.4, 0.8), Color("7c2f3d"))
	var words := "Visitors welcome" if w.wide else "Opens next term"
	w.frail("sign", Transform3D(Basis.IDENTITY, Vector3(-49.5, 0, -8.65)), Vector3(0.12, 1.4, 0.12), Vector3(0, 0.7, 0), func(n: Node3D) -> void:
		w.board(n, Vector3(0, 1.4, 0.05), 0.0, words, Vector2(2.6, 0.6), Color("3f6f8c"))
		Kit.limb(n, Vector3.ZERO, Vector3(0, 1.4, 0), 0.05, 0.05, Kit.mat(Color("3b4046")), 6))
	w.signs.append({"pos": Vector3(-49.5, 1.4, -8.6), "yaw": 0.0, "size": Vector2(2.6, 0.6), "text": words, "both": false})
	for x: float in [-60.0, -50.0]:
		w._tree(Vector3(x, 0, -13), 3.3, "palm")

## East: the shopping street, opened in a later phase. Shutters are down for now.
static func _east_side(w: Node3D) -> void:
	if w.wide:
		_row(w, Vector3(49.3, 0, -28.5), 7.2, 9.0, 0, 8.5, "cfc3b0", [
			{"id": "cafe", "name": "Cafe Yasmin", "kind": "cafe", "sign": "8c5a3c", "keeper": "woman", "who": "owner of Cafe Yasmin", "hours": [7, 23], "sells": ["coffee", "sandwich", "pastry", "juice"]},
			{"id": "phones", "name": "Phones", "kind": "shop", "sign": "3f6f8c", "keeper": "student", "who": "phone seller", "hours": [9, 21], "sells": ["headphones", "radio", "torch", "bulb"]},
			{"id": "clothes", "name": "Clothes", "kind": "tailor", "sign": "7c2f3d", "keeper": "woman", "who": "dressmaker", "hours": [9, 21], "sells": ["scarf", "cloth", "umbrella", "sunglasses"]},
			{"id": "shoes", "name": "Shoes", "kind": "shoes", "sign": "5d6b4c", "keeper": "man", "who": "shoe seller", "hours": [9, 21], "sells": ["shoes", "slippers"]},
			{"id": "gifts", "name": "Toys and Gifts", "kind": "shop", "sign": "c98a2e", "keeper": "sister", "who": "toy seller", "hours": [9, 21], "sells": ["teddy", "toy_car", "football", "kite", "book"]}])
		_row(w, Vector3(49.3, 0, -11), 7.2, 8.0, 2, 7.0, "bcc3c4", [
			{"id": "east_books", "name": "Books", "kind": "books", "sign": "3f5d4c", "keeper": "elder", "who": "bookseller", "hours": [9, 21]},
			{"id": "east_sweets", "name": "Sweets", "kind": "shop", "sign": "b5552e", "keeper": "trader", "who": "sweet seller", "hours": [9, 22], "sells": ["pastry", "date_cake", "honey", "dates", "ice_cream"]},
			{"id": "glasses", "name": "Glasses", "kind": "shop", "sign": "4b5a78", "keeper": "thobe", "who": "optician", "hours": [9, 20], "sells": ["sunglasses"]},
			{"id": "perfume", "name": "Perfume", "kind": "shop", "sign": "8a5a80", "keeper": "man", "who": "perfumer", "hours": [9, 21], "sells": ["perfume", "soap"]},
			{"id": "flowers", "name": "Flowers", "kind": "flowers", "sign": "6b8f4a", "keeper": "sister", "who": "florist", "hours": [8, 20], "sells": ["flowers", "sapling", "seeds"]}])
	else:
		for b: Array in [[Vector3(63.7, 0, -28.5), Vector3(36, 8.5, 9), "cfc3b0"], [Vector3(63.7, 0, -11), Vector3(36, 7, 8), "bcc3c4"]]:
			Skyline.building(w, b[0], b[1], Color(b[2]))
	w._flat(Vector2(36, 8), Vector3(63.7, 0, -19.5), Color("c9a184"), 0.02, Kit.ground_mat(Color("c9a184"), 0.4))
	for x: float in [46.0, 81.4]:  # No cars in the shopping street.
		Streets.StreetGround.bollards(w, Vector3(x, 0, -22.7), Vector3(x, 0, -16.3), 5)
	for i in 0 if w.wide else 5:
		var x := 49.2 + i * 7.2
		_shopfront(w, Vector3(x, 0, -23.95), 0.0, 6.4, ["Cafe Yasmin", "Phones", "Clothes", "Shoes", "Toys"][i], [Color("8c5a3c"), Color("3f6f8c"), Color("7c2f3d"), Color("5d6b4c"), Color("c98a2e")][i], false)
		_shopfront(w, Vector3(x, 0, -15.05), PI, 6.4, ["Books", "Sweets", "Glasses", "Perfume", "Flowers"][i], [Color("3f5d4c"), Color("b5552e"), Color("4b5a78"), Color("8a5a80"), Color("6b8f4a")][i], false)
	for x: float in [50.0, 63.0, 76.0]:
		w._tree(Vector3(x, 0, -19.5), 2.8)
		w._bench(Vector3(x + 3.0, 0, -19.5), 0)

static func _small_houses(w: Node3D) -> void:
	var tones := ["e3d3b8", "d9b9a0", "cfd3c4", "e6dccb", "c9b5a0", "d8c4b0"]
	for i in 6:
		var x := -77.3 + (i % 3) * 12.4
		var north := i < 3
		var c := Vector3(x, 0, 12.0 if north else 27.5)
		var front := -1.0 if north else 1.0
		if w.wide:
			w.Outskirts._home(w, "small_%d" % i, c, 9.5, 8.0, 2 if north else 0, {"color": tones[i], "floors": 1.0})
		else:
			Skyline.building(w, c, Vector3(9.5, 6.4, 8.0), Color(tones[i]))
			_door(w, c + Vector3(1.5, 0, front * 4.05), PI if north else 0.0, [Color("1f7a78"), Color("7c2f3d"), Color("3f6f8c")][i % 3])
		w._flat(Vector2(3.0, 5.0), c + Vector3(6.3, 0, 0), Color("6f9150"), 0.02)
		w._tree(c + Vector3(6.3, 0, 0.6), 2.6)
	w._flat(Vector2(34, 2.0), Vector3(-63.7, 0, 19.7), Color("c9bda2"), 0.03)
	for x: float in [-72.0, -58.0]:
		w._bench(Vector3(x, 0, 21.2), PI)

static func _stall(w: Node3D, c: Vector3, yaw: float, cloth: Color, goods: Array) -> void:
	var f: Dictionary = w.frail("stall", Transform3D(Basis(Vector3.UP, yaw), c), Vector3(3.2, 1.0, 1.2), Vector3(0, 0.5, 0), _build_stall.bind(cloth, goods, false))
	f["apart"] = _build_stall.bind(cloth, goods, true)
	Canvas.spread(f["body"], "stall", ["roof"])

## Modelled in Blender (tools/blender/market.py). `apart` gives every board and cloth by itself, for breaking.
static func _build_stall(n: Node3D, cloth: Color, goods: Array, apart: bool) -> void:
	if apart:
		n.add_child(Things.build("stall", cloth))
	else:
		n.add_child(Things.whole("stall", cloth, 1.0, [], ["cloth"]))
		n.add_child(Things.whole("stall", cloth, 1.0, [], [], ["skirt"]))
		n.add_child(Things.whole("stall", cloth, 1.0, [], [], ["roof"]))  # Too high for Fitted: canvas.gd makes it solid.
	for i in goods.size():
		var kind := "tray%d" % goods.size()
		var id: String = goods[i]
		var tone: Color = Things.kinds(id)[0]
		var tray: Node3D = Things.build(kind, tone) if apart else Things.whole(kind, tone, 1.0, [], ["fruit"])
		tray.position = Vector3(-1.5 + 3.0 * (i + 0.5) / goods.size(), 0.945, 0)
		n.add_child(tray)
		if apart:
			tray.get_node("heap").set_meta("goods", id)
			continue
		Kit.shop = "market"
		Interiors.heap(n, id, Vector2(3.0 / goods.size() - 0.13, 0.90), 45.0).position = tray.position + Vector3(0, 0.018, 0)
		Kit.shop = ""
	for m: Node in n.get_children():
		if m is GeometryInstance3D and not m.has_meta("stock"):
			Kit.fade_far(m, 170.0, 20.0)

static func _market(w: Node3D) -> void:
	w._flat(Vector2(36, 27), Vector3(63.7, 0, 19.7), Color("c2a27e"), 0.02, Kit.ground_mat(Color("c2a27e"), 0.5))
	if w.wide:
		Rooms.build(w, Vector3(75.5, 0, 28.5), 12, 9, 2, {"id": "household", "name": "Household Goods", "kind": "shop", "color": "d2bb9c", "sign": "3f6f8c", "high": 9.0, "keeper": "shopkeeper", "who": "shopkeeper", "hours": [8, 20], "sells": ["pan", "toolbox", "screws", "tape", "bulb", "paint", "rope", "torch", "soap", "pots", "plates", "basket"]})
		Rooms.build(w, Vector3(52, 0, 28.5), 12, 9, 2, {"id": "butcher", "name": "Hamza the Butcher", "kind": "butcher", "color": "c6b8a6", "sign": "9c3a30", "high": 8.0, "keeper": "trader", "who": "butcher", "hours": [8, 20], "sells": ["chicken", "lamb", "fish"]})
	else:
		Skyline.building(w, Vector3(75.5, 0, 28.5), Vector3(12, 9, 9), Color("d2bb9c"))
		Skyline.building(w, Vector3(52, 0, 28.5), Vector3(12, 8, 9), Color("c6b8a6"))
		_shopfront(w, Vector3(52, 0, 23.95), PI, 9.0, "Spices and tea", Color("b5552e"))
		_shopfront(w, Vector3(75.5, 0, 23.95), PI, 9.0, "Household goods", Color("3f6f8c"))
	for s: Array in [[Vector3(52, 0, 12), 0.0, Color("2f7d4f"), ["tomato", "cucumber", "orange"]], [Vector3(58.5, 0, 12), 0.0, Color("b5552e"), ["dates", "spices", "garlic"]],
		[Vector3(65, 0, 12), 0.0, Color("3f6f8c"), ["lemon", "mango"]], [Vector3(71.5, 0, 12), 0.0, Color("8a5a80"), ["banana", "pomegranate", "pear", "onion"]],
		[Vector3(60, 0, 19), PI, Color("c98a2e"), ["bread", "sesame_rings"]], [Vector3(67, 0, 19), PI, Color("1f7a78"), ["aubergine", "apple", "cabbage"]]]:
		_stall(w, s[0], s[1], s[2], s[3])
	for i in 7:
		var x := 48.0 + i * 5.2
		Kit.limb(w, Vector3(x, 3.6, 8.5), Vector3(x + 5.2, 3.6, 8.5), 0.01, 0.01, Kit.mat(Color("3b4046")), 4)
		Kit.blob(w, Vector3(x + 2.6, 3.45, 8.5), Vector3(0.12, 0.15, 0.12), Kit.night_mat("market_lamp", Color("f0dca8"), Color("ffc56a"), 2.4), 8)
	for x: float in [48.0, 84.4 - 5.2]:
		Kit.limb(w, Vector3(x, 0, 8.5), Vector3(x, 3.6, 8.5), 0.05, 0.05, Kit.mat(Color("6f4d34")), 6)
	w._lamp(Vector3(63.5, 3.2, 15.5), 1.8, 14.0)
	w.sign_board(Vector3(63.7, 3.9, 8.45), PI, "Market", Vector2(3.4, 0.7), Color("2f7d4f"), true)

static func _big_park(w: Node3D) -> void:
	w._flat(Vector2(77, 37), Vector3(-43.7, 0, 63.7), Color("6f9150"), 0.02)
	w._flat(Vector2(77, 2.6), Vector3(-43.7, 0, 48.6), Color("c9bda2"), 0.028)
	w._flat(Vector2(2.6, 37), Vector3(-39.5, 0, 63.7), Color("c9bda2"), 0.032)
	# Football pitch.
	var p := Vector3(-62.5, 0, 66)
	w._flat(Vector2(34, 22), p, Color("5f8f45"), 0.034)
	for s: float in [-1.0, 1.0]:
		w._flat(Vector2(34, 0.12), p + Vector3(0, 0, s * 11), Streets.PAINT, 0.04)
		w._flat(Vector2(0.12, 22), p + Vector3(s * 17, 0, 0), Streets.PAINT, 0.04)
		w._flat(Vector2(0.12, 9), p + Vector3(s * 13.5, 0, 0), Streets.PAINT, 0.04)
		var goal := p + Vector3(s * 17.0, 0, 0)
		var white := Kit.mat(Color("f4f3ee"), 0.5)
		for z: float in [-2.2, 2.2]:
			Kit.limb(w, goal + Vector3(0, 0, z), goal + Vector3(0, 2.1, z), 0.06, 0.06, white, 7)
			Kit.block(w, Vector3(0.15, 2.2, 0.15), goal + Vector3(0, 1.1, z))
			Kit.limb(w, goal + Vector3(0, 2.1, z), goal + Vector3(s * 1.4, 0, z), 0.03, 0.03, white, 5)
		Kit.limb(w, goal + Vector3(0, 2.1, -2.2), goal + Vector3(0, 2.1, 2.2), 0.06, 0.06, white, 7)
		for i in 9:
			Kit.limb(w, goal + Vector3(0, 2.1, -2.2 + i * 0.55), goal + Vector3(s * 1.4, 0, -2.2 + i * 0.55), 0.008, 0.008, white, 3)
	w._flat(Vector2(0.12, 22), p, Streets.PAINT, 0.04)
	# Pond.
	var c := Vector3(-20, 0, 66)
	Kit.put(w, Kit.lathe([Vector2(9.4, 0.0), Vector2(9.2, 0.16), Vector2(8.4, 0.16), Vector2(8.3, 0.05)], 32), Kit.mat(Color("bdb5a3")), c, true)
	Kit.put(w, Kit.lathe([Vector2(8.4, 0.03), Vector2(0, 0.03)], 32), Kit.mat(Color("3c5a4c")), c)
	var rings := []
	for i in 13:
		rings.append(Vector2(8.4 * (1.0 - i / 12.0), 0.12))
	Kit.put(w, Kit.lathe(rings, 32), Kit.water_mat(Vector2(0.15, 0.1), 0.012), c).set_meta("keep", true)
	w.waters.append({"id": "pond", "rect": Rect2(-26, 60, 12, 12), "level": 0.14, "bed": 0.0})
	Loose.ball(w, c + Vector3(3, 0.2, 2), 0.2, Color("c2453c"))
	w._map(c, Vector2(14, 14), Color("5f9fb5"))
	for i in 5:
		var d := c + Vector3(-3.0 + i * 1.5, 0.16, -1.0 + sin(i * 2.0) * 3.0)
		Kit.blob(w, d, Vector3(0.24, 0.13, 0.15), Kit.mat(Color("f1eee6") if i % 2 == 0 else Color("7a6248")), 8)
		Kit.blob(w, d + Vector3(0.2, 0.2, 0), Vector3(0.09, 0.08, 0.07), Kit.mat(Color("f1eee6") if i % 2 == 0 else Color("3f6b4a")), 7)
		Kit.box(w, Vector3(0.09, 0.03, 0.05), d + Vector3(0.31, 0.19, 0), Kit.mat(Color("e08a2e")))
	for t: Vector3 in [Vector3(-78, 0, 50.5), Vector3(-66, 0, 50.8), Vector3(-54, 0, 50.5), Vector3(-43, 0, 54), Vector3(-43, 0, 66), Vector3(-43, 0, 78), Vector3(-34, 0, 53), Vector3(-34, 0, 79), Vector3(-26, 0, 80), Vector3(-12, 0, 79), Vector3(-9, 0, 53), Vector3(-24, 0, 52), Vector3(-80, 0, 80), Vector3(-9, 0, 66)]:
		w._tree(t, w.rng.randf_range(3.0, 4.2))
	for b: Array in [[Vector3(-31, 0, 66), PI / 2], [Vector3(-20, 0, 55.2), 0.0], [Vector3(-60, 0, 53), 0.0], [Vector3(-68, 0, 53), 0.0], [Vector3(-20, 0, 77), PI]]:
		w._bench(b[0], b[1])
	# Ice cream kiosk.
	var k := Vector3(-35.2, 0, 60)
	Kit.box(w, Vector3(2.2, 2.4, 2.2), k + Vector3(0, 1.2, 0), Kit.mat(Color("f1e3c8")), true)
	Kit.box(w, Vector3(0.06, 1.0, 1.7), k + Vector3(-1.1, 1.5, 0), Kit.mat(Color("4b5157")))
	Kit.put(w, Kit.lathe([Vector2(1.9, 0), Vector2(0, 0.9)], 8), Kit.mat(Color("c2706a")), k + Vector3(0, 2.4, 0))
	w.sign_board(k + Vector3(-1.16, 2.2, 0), -PI / 2, "Ice cream", Vector2(1.6, 0.35), Color("c2706a"))

static func _library(w: Node3D) -> void:
	var c := Vector3(20, 0, 66)
	if w.wide:
		Rooms.build(w, c, 24, 16, 2, {"id": "library", "name": "City Library", "kind": "books", "color": "d8cdb8", "sign": "5a3a28", "high": 8.6, "plain": true, "keeper": "woman", "who": "librarian", "hours": [8, 20]})
	else:
		Skyline.building(w, c, Vector3(24, 8.6, 16), Color("d8cdb8"))
	for i in 7:
		Kit.limb(w, c + Vector3(-9 + i * 3, 0, -9.4), c + Vector3(-9 + i * 3, 4.6, -9.4), 0.24, 0.2, Kit.mat(Color("efe8da")), 10)
		Kit.block(w, Vector3(0.45, 4, 0.45), c + Vector3(-9 + i * 3, 2, -9.4))
	Kit.box(w, Vector3(22, 0.5, 3.0), c + Vector3(0, 4.8, -8.9), Kit.mat(Color("efe8da")))
	Kit.box(w, Vector3(22, 0.16, 3.4), c + Vector3(0, 0.05, -9.2), Kit.mat(Color("cfc5b2")))
	if not w.wide:
		_door(w, c + Vector3(0, 0, -8.05), PI, Color("5a3a28"))
	w.sign_board(c + Vector3(0, 5.6, -8.12), PI, "City Library", Vector2(5.4, 0.9), Color("5a3a28"))
	w._flat(Vector2(26, 6), Vector3(20, 0, 49.5), Color("6f9150"), 0.02)
	for x: float in [9.0, 15.0, 25.0, 31.0]:
		w._tree(Vector3(x, 0, 49.5), 3.4, "palm")
	w._bench(Vector3(20, 0, 51), 0)
	w._place("library", c + Vector3(0, 0, -10.6), 2.0, 2.4)

static func _river_flats(w: Node3D) -> void:
	for b: Array in [[Vector3(52, 0, 74), Vector3(13, 20, 14), "c4ccd0"], [Vector3(75, 0, 74), Vector3(13, 16, 14), "d6c6b0"], [Vector3(74, 0, 51), Vector3(15, 11, 10), "bfb3a6"]]:
		Skyline.building(w, b[0], b[1], Color(b[2]), "front" if b[0].z == 74.0 else "")
	w._flat(Vector2(17, 13), Vector3(54, 0, 53), Color("6a6d71"), 0.02, Kit.ground_mat(Color("6a6d71")))
	for i in 5:
		w._flat(Vector2(0.12, 4.6), Vector3(48.5 + i * 2.9, 0, 56.4), Streets.PAINT, 0.03)
	Streets.parked(w, "car", Vector3(50.0, 0, 56.4), PI, Color("e9e6de"))
	Streets.parked(w, "van", Vector3(55.8, 0, 56.4), PI, Color("33506e"))
	_door(w, Vector3(52, 0, 81.05), 0.0)
	_door(w, Vector3(75, 0, 81.05), 0.0)
	for f in 4:
		Skyline.balcony(w, Vector3(49, 4.2 + f * 3.1, 81.5), 0.0, f % 2 == 1)
		Skyline.balcony(w, Vector3(78, 4.2 + f * 3.1, 81.5), 0.0, f % 2 == 0)

static func _riverside(w: Node3D) -> void:
	w.river()
	w._flat(Vector2(420 if w.wide else 190, 6), Vector3(0, 0, 97), Color("c9a184"), 0.024, Kit.ground_mat(Color("c9a184"), 0.5))
	var rail := Kit.mat(Color("3b4046"), 0.5)
	# The rail is open where a ramp goes down to the jetty.
	for part: Vector2 in ([Vector2(-210, -94.6), Vector2(-81.4, -41.5), Vector2(-37.5, -14), Vector2(-6, 81.4), Vector2(94.6, 210)] if w.wide else [Vector2(-98, -41.5), Vector2(-37.5, -14), Vector2(-6, 98)]):
		var mid := Vector3((part.x + part.y) / 2.0, 0, 99.75)
		var long := part.y - part.x
		Kit.box(w, Vector3(long, 0.3, 0.5), mid + Vector3(0, 0.15, 0), Kit.mat(Color("bdb5a3")))
		Kit.block(w, Vector3(long, 0.3, 0.3), mid + Vector3(0, 0.15, 0))
		# Panels of 4 metres, each with the post at its western end.
		for i in ceili(long / 4.0):
			var wide_ := minf(4.0, long - i * 4.0)
			var ends := [-1.0, 1.0] if (i + 1) * 4.0 >= long else [-1.0]
			w.frail("rail", Transform3D(Basis.IDENTITY, Vector3(part.x + i * 4.0 + wide_ / 2.0, 0, 99.75)), Vector3(wide_, 0.83, 0.12), Vector3(0, 0.665, 0), func(n: Node3D) -> void:
				for y: float in [0.65, 1.05]:
					Kit.box(n, Vector3(wide_, 0.06, 0.06), Vector3(0, y, 0), rail)
				for s: float in ends:
					Kit.box(n, Vector3(0.07, 0.8, 0.07), Vector3(s * wide_ / 2.0, 0.65, 0), rail))
	var plank := Kit.mat(Color("8a6748"))
	var ramp := Kit.box(w, Vector3(8, 0.12, 2.1), Vector3(-10, -0.2, 101.0), plank, true)
	ramp.rotation.x = 0.145
	for i in 14:
		Kit.box(w, Vector3(8, 0.1, 0.46), Vector3(-10, -0.35, 102.2 + i * 0.5), plank)
	Kit.block(w, Vector3(8, 0.1, 7.0), Vector3(-10, -0.35, 105.5))
	for x: float in [-13.8, -6.2]:
		for z: float in [102.4, 105.5, 108.8]:
			Kit.limb(w, Vector3(x, -3, z), Vector3(x, 0.35, z), 0.13, 0.12, Kit.mat(Color("6f4d34")), 8)
	w._place("jetty", Vector3(-10, -0.3, 108.2), 1.6, 1.6)
	for i in 9:
		var x := -80.0 + i * 20.0
		w._bench(Vector3(x if i != 2 else x - 6.0, 0, 98.6), PI)  # One makes room for the footbridge.
		w._tree(Vector3(x + 9.0, 0, 95.5), 3.4, "palm")
	Bridges.footbridge(w)
