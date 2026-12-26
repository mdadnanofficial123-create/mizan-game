extends RefCounted
## A model of its own for every item in data/items.json, in real sizes, standing on the ground at the origin.
## Used in the hand, on shelves and for the pictures in the bag and the shops.

const Kit := preload("res://scripts/world/kit.gd")
const Arms := preload("res://scripts/systems/arms.gd")

static var fine := true  # Off for the many copies on the shelves.

static func has(id: String) -> bool:
	return id in ALL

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
	match id:
		"bread", "fresh_bread":
			if id == "bread":  # Flat loaves, one leaning on the other.
				for i in 3:
					var b := ball(n, Vector3(0.0, 0.012 + i * 0.02, i * 0.006), Vector3(0.10 - i * 0.004, 0.014, 0.10 - i * 0.004), ["d9ab6a", "cf9c58", "ddb274"][i], 0.95)
					b.rotation.z = 0.05 * i
				scatter(n, 4, 9, 0.07, 0.066, Vector3(0.007, 0.002, 0.006), ["9a6430", "b57a3c"])
			else:
				ball(n, Vector3(0, 0.05, 0), Vector3(0.14, 0.055, 0.075), "b9763a", 0.9)
				for i in 4:
					ball(n, Vector3(-0.075 + i * 0.05, 0.094, 0), Vector3(0.008, 0.012, 0.045), "ecc78c", 0.95).rotation.y = 0.5
		"milk":
			box(n, Vector3(0.075, 0.17, 0.075), Vector3(0, 0.085, 0), "f5f7f8", 0.5)
			box(n, Vector3(0.0765, 0.06, 0.0765), Vector3(0, 0.055, 0), "3f8fd6", 0.5)
			for s: float in [-1.0, 1.0]:
				box(n, Vector3(0.075, 0.052, 0.004), Vector3(0, 0.189, s * 0.019), "f5f7f8", 0.5).rotation.x = -s * 0.82
			box(n, Vector3(0.075, 0.022, 0.006), Vector3(0, 0.214, 0), "3f8fd6", 0.5)
			turn(n, [Vector2(0, 0), Vector2(0.013, 0), Vector2(0.013, 0.014), Vector2(0, 0.014)], "d8412f", 0.4, Vector3(0, 0.19, 0.024)).rotation.x = 0.8
		"eggs":
			box(n, Vector3(0.21, 0.035, 0.14), Vector3(0, 0.0175, 0), "a9a497", 0.95)
			for i in 6:
				ball(n, Vector3(-0.066 + (i % 3) * 0.066, 0.045, -0.032 + (i / 3) * 0.064), Vector3(0.023, 0.03, 0.023), ["f3e3cd", "e2b98f", "f0dcc0"][i % 3], 0.6)
		"rice": bag(n, "f4f1e6", "2f7d6b")
		"flour": bag(n, "efe4cc", "b5552e", 0.24, 0.15)
		"sugar": bag(n, "ffffff", "d8527a", 0.18, 0.12)
		"lentils":
			bag(n, "e9dcc0", "d9772b", 0.19, 0.13)
			scatter(n, 8, 26, 0.05, 0.004, Vector3(0.006, 0.003, 0.006), ["d9682b", "c9561f"])
			for c in n.get_children().slice(-26):
				c.position += Vector3(0.03, 0, 0.085)
		"onion":
			for q: Array in [[Vector3(-0.045, 0.036, 0), 1.0], [Vector3(0.04, 0.034, 0.02), 0.92], [Vector3(0.0, 0.032, -0.055), 0.86]]:
				var r: float = 0.04 * q[1]
				var o := turn(n, [Vector2(0, -r), Vector2(r * 0.7, -r * 0.75), Vector2(r, 0), Vector2(r * 0.75, r * 0.62), Vector2(r * 0.22, r * 1.05), Vector2(r * 0.08, r * 1.6), Vector2(0, r * 1.65)], "b5713a", 0.35, q[0])
				o.rotation = Vector3(0.2, 0, -0.25)
		"tomato":
			for at: Vector3 in [Vector3(-0.04, 0.034, 0.01), Vector3(0.042, 0.033, 0.02), Vector3(0.0, 0.033, -0.05)]:
				ball(n, at, Vector3(0.04, 0.034, 0.04), "d63a2b", 0.25)
				for i in 5:
					var l := ball(n, at + Vector3(cos(i * TAU / 5), 0, sin(i * TAU / 5)) * 0.011 + Vector3(0, 0.034, 0), Vector3(0.012, 0.002, 0.004), "4c8a3a", 0.8)
					l.rotation.y = -i * TAU / 5
				stick(n, at + Vector3(0, 0.033, 0), at + Vector3(0.003, 0.044, 0), 0.002, "4c8a3a")
		"apple":
			for q: Array in [[Vector3(-0.042, 0.036, 0.01), "c9342c"], [Vector3(0.042, 0.036, 0.015), "d8543a"], [Vector3(0, 0.036, -0.052), "7fae3c"]]:
				turn(n, [Vector2(0, -0.028), Vector2(0.014, -0.034), Vector2(0.032, -0.02), Vector2(0.039, 0.004), Vector2(0.034, 0.024), Vector2(0.018, 0.033), Vector2(0.006, 0.027), Vector2(0, 0.024)], q[1], 0.25, q[0])
				stick(n, q[0] + Vector3(0, 0.024, 0), q[0] + Vector3(0.006, 0.046, 0), 0.0018, "6b452b")
				ball(n, q[0] + Vector3(0.015, 0.042, 0), Vector3(0.012, 0.002, 0.006), "5d9440", 0.8).rotation.z = 0.4
		"orange":
			for at: Vector3 in [Vector3(-0.042, 0.038, 0.01), Vector3(0.042, 0.038, 0.012), Vector3(0, 0.038, -0.055), Vector3(0, 0.098, -0.01)]:
				ball(n, at, Vector3.ONE * 0.038, "ee8a22", 0.6)
				ball(n, at + Vector3(0.004, 0.037, 0.004), Vector3(0.004, 0.0025, 0.004), "5d7d34", 0.8)
		"dates":
			bowl(n, "4a2616", "c9a27a", 0.08)
			scatter(n, 3, 26, 0.06, 0.055, Vector3(0.018, 0.009, 0.009), ["5a2d17", "6e3a1e", "4a2412"], 0.026)
		"chicken":
			box(n, Vector3(0.24, 0.022, 0.18), Vector3(0, 0.011, 0), "f7f7f4", 0.4)
			ball(n, Vector3(0, 0.062, 0.0), Vector3(0.072, 0.05, 0.062), "efc9a4", 0.4)
			for s: float in [-1.0, 1.0]:
				ball(n, Vector3(0.055, 0.055, s * 0.045), Vector3(0.042, 0.027, 0.024), "ecc097", 0.4).rotation.y = -s * 0.4
				stick(n, Vector3(0.085, 0.055, s * 0.035), Vector3(0.118, 0.06, s * 0.022), 0.007, "f3e3d0")
				ball(n, Vector3(-0.02, 0.07, s * 0.062), Vector3(0.036, 0.014, 0.012), "ecc097", 0.4)
		"lamb":
			box(n, Vector3(0.26, 0.02, 0.18), Vector3(0, 0.01, 0), "f7f7f4", 0.4)
			for i in 3:
				var at := Vector3(-0.075 + i * 0.07, 0.034, 0.0)
				ball(n, at + Vector3(0, 0, 0.02), Vector3(0.032, 0.014, 0.04), "efe0cf", 0.5)
				ball(n, at + Vector3(0, 0.003, 0.02), Vector3(0.025, 0.013, 0.032), "a8322f", 0.45)
				stick(n, at + Vector3(0.0, 0.002, -0.005), at + Vector3(0.012, 0.004, -0.07), 0.006, "f0e6d2")
		"fish":
			var f := PackedVector2Array([Vector2(-0.15, 0.0), Vector2(-0.11, 0.028), Vector2(-0.03, 0.044), Vector2(0.05, 0.032), Vector2(0.10, 0.012), Vector2(0.15, 0.045), Vector2(0.138, 0.0), Vector2(0.15, -0.045), Vector2(0.10, -0.012), Vector2(0.05, -0.030), Vector2(-0.03, -0.040), Vector2(-0.11, -0.024)])
			box(n, Vector3(0.34, 0.012, 0.13), Vector3(0, 0.006, 0), "d9ecf2", 0.2)
			var b := Kit.put(n, Kit.extrude(f, 0.022), m("8fa9b8", 0.25), Vector3(0, 0.026, 0))
			b.rotation.x = -PI / 2
			ball(n, Vector3(-0.025, 0.028, 0), Vector3(0.095, 0.02, 0.034), "a9c0cb", 0.25)
			ball(n, Vector3(-0.115, 0.038, 0.008), Vector3(0.007, 0.004, 0.007), "1b1d21", 0.1)
			ball(n, Vector3(-0.05, 0.043, 0.004), Vector3(0.02, 0.004, 0.012), "6f8b9b", 0.3)
		"oil":
			turn(n, [Vector2(0, 0), Vector2(0.034, 0), Vector2(0.036, 0.01), Vector2(0.036, 0.15), Vector2(0.014, 0.2), Vector2(0.013, 0.235), Vector2(0, 0.235)], "8f9a2e", 0.08)
			turn(n, [Vector2(0.0365, 0.045), Vector2(0.0365, 0.115)], "f3ecd2", 0.9)
			turn(n, [Vector2(0, 0.232), Vector2(0.016, 0.232), Vector2(0.016, 0.255), Vector2(0, 0.255)], "2f4a2a", 0.5)
			ball(n, Vector3(0, 0.082, 0.037), Vector3(0.008, 0.012, 0.002), "5d6b1e", 0.7)
		"tea":
			box(n, Vector3(0.10, 0.12, 0.06), Vector3(0, 0.06, 0), "1f6a4c", 0.5)
			box(n, Vector3(0.101, 0.02, 0.061), Vector3(0, 0.105, 0), "e3ab4a", 0.35)
			ball(n, Vector3(0, 0.055, 0.031), Vector3(0.028, 0.028, 0.001), "f3ecd2", 0.8)
			ball(n, Vector3(0, 0.055, 0.032), Vector3(0.008, 0.018, 0.001), "4c8a3a", 0.8)
		"spices":
			for q: Array in [[-0.05, "c9412a"], [0.0, "e0a526"], [0.05, "7a5a2c"]]:
				jar(n, q[1], "2a2c30", 0.022, 0.085)
				for c in n.get_children().slice(-2):
					c.position.x += q[0]
		"cheese":
			var w := Kit.put(n, Kit.extrude(PackedVector2Array([Vector2(-0.08, -0.06), Vector2(0.085, 0.0), Vector2(-0.08, 0.06)]), 0.065), m("f2c84b", 0.5), Vector3(0, 0.033, 0))
			w.rotation.x = -PI / 2
			for at: Vector3 in [Vector3(-0.03, 0.04, 0.043), Vector3(0.015, 0.022, 0.027), Vector3(-0.055, 0.018, 0.052), Vector3(-0.04, 0.066, 0.0), Vector3(0.01, 0.066, 0.005)]:
				ball(n, at, Vector3(0.011, 0.004 if at.y > 0.06 else 0.010, 0.010 if at.y > 0.06 else 0.004), "d9a62f", 0.7)
		"honey":
			jar(n, "d98a16", "f3ecd2", 0.042, 0.115, "f6e7bd")
			stick(n, Vector3(0, 0.05, 0.043), Vector3(0, 0.05, 0.044), 0.012, "d98a16")
		"water_bottle":
			turn(n, [Vector2(0, 0), Vector2(0.03, 0), Vector2(0.032, 0.012), Vector2(0.029, 0.05), Vector2(0.032, 0.06), Vector2(0.032, 0.14), Vector2(0.013, 0.18), Vector2(0.013, 0.195), Vector2(0, 0.195)], "a9d6e8", 0.05)
			turn(n, [Vector2(0.0325, 0.07), Vector2(0.0325, 0.12)], "2f6fa0", 0.6)
			turn(n, [Vector2(0, 0.193), Vector2(0.016, 0.193), Vector2(0.016, 0.21), Vector2(0, 0.21)], "f5f7f8", 0.5)
		"juice":
			turn(n, [Vector2(0, 0), Vector2(0.03, 0), Vector2(0.038, 0.12), Vector2(0.034, 0.12), Vector2(0.027, 0.008), Vector2(0, 0.008)], "dfeef2", 0.05)
			turn(n, [Vector2(0.0265, 0.008), Vector2(0.0345, 0.1), Vector2(0, 0.1)], "f08a24", 0.2)
			stick(n, Vector3(-0.01, 0.02, 0), Vector3(0.022, 0.165, 0), 0.003, "e8453c")
			ball(n, Vector3(-0.036, 0.12, 0), Vector3(0.022, 0.022, 0.004), "f5a63c", 0.6)
		"coffee":
			turn(n, [Vector2(0, 0), Vector2(0.026, 0), Vector2(0.038, 0.105), Vector2(0, 0.105)], "f4efe4", 0.7)
			turn(n, [Vector2(0.0305, 0.032), Vector2(0.0362, 0.082)], "8a5a34", 0.95)
			turn(n, [Vector2(0, 0.103), Vector2(0.041, 0.103), Vector2(0.041, 0.112), Vector2(0.034, 0.12), Vector2(0, 0.12)], "2a2c30", 0.5)
		"mint_tea":
			cup(n, "b5651d", "dfeef2")
			ball(n, Vector3(0.008, 0.066, 0.004), Vector3(0.014, 0.003, 0.008), "4c9a4a", 0.7)
			turn(n, [Vector2(0, -0.004), Vector2(0.055, 0), Vector2(0.053, 0.003), Vector2(0, 0.001)], "e3ab4a", 0.3)
		"ice_cream":
			turn(n, [Vector2(0, 0), Vector2(0.027, 0.11), Vector2(0, 0.11)], "d9a65a", 0.9)
			for q: Array in [[Vector3(0, 0.125, 0), "f6d9e0"], [Vector3(0.004, 0.162, 0), "6b3f28"]]:
				ball(n, q[0], Vector3(0.031, 0.028, 0.031), q[1], 0.5)
			ball(n, Vector3(0.004, 0.193, 0), Vector3.ONE * 0.008, "d8412f", 0.2)
		"sandwich":
			for y: float in [0.0, 0.052]:
				var s := Kit.put(n, Kit.extrude(PackedVector2Array([Vector2(-0.07, -0.05), Vector2(0.07, -0.05), Vector2(-0.07, 0.07)]), 0.018), m("e6c08a", 0.95), Vector3(0, y + 0.01, 0))
				s.rotation.x = -PI / 2
			for q: Array in [[0.022, "6fae45", 1.04], [0.032, "d63a2b", 0.98], [0.042, "f2c84b", 1.02]]:
				var s := Kit.put(n, Kit.extrude(PackedVector2Array([Vector2(-0.07, -0.05), Vector2(0.07, -0.05), Vector2(-0.07, 0.07)]), 0.009), m(q[1], 0.6), Vector3(0, q[0], 0))
				s.rotation.x = -PI / 2
				s.scale = Vector3(q[2], q[2], 1)
		"kebab":
			plate(n)
			for i in 2:
				var z := -0.028 + i * 0.05
				stick(n, Vector3(-0.115, 0.03, z), Vector3(0.115, 0.03, z), 0.002, "b9c0c6", 0.3)
				for k in 6:
					var pick := k % 3
					ball(n, Vector3(-0.07 + k * 0.028, 0.03, z), Vector3(0.015, 0.016, 0.016), ["7a3f22", "8a4a28", "3f8a3c" if k < 3 else "d63a2b"][pick], 0.7)
		"pastry":  # A crescent roll.
			for i in 7:
				var a := lerpf(-1.15, 1.15, i / 6.0)
				var fat := 0.03 - absf(a) * 0.013
				var b := ball(n, Vector3(sin(a) * 0.062, fat, cos(a) * 0.062 - 0.05), Vector3(0.018, fat, fat), "c98238" if i % 2 == 0 else "dc9c4c", 0.45)
				b.rotation.y = a
		"lentil_soup":
			bowl(n, "e08a2e")
			stick(n, Vector3(0.03, 0.058, 0.0), Vector3(0.12, 0.085, 0.02), 0.004, "b9c0c6", 0.3)
			scatter(n, 5, 7, 0.045, 0.052, Vector3(0.005, 0.002, 0.004), ["4c9a4a"])
		"omelette":
			plate(n)
			ball(n, Vector3(0, 0.018, 0), Vector3(0.08, 0.018, 0.048), "f0c64a", 0.6)
			scatter(n, 6, 12, 0.045, 0.034, Vector3(0.006, 0.002, 0.005), ["4c9a4a", "d63a2b"])
		"shakshuka":
			turn(n, [Vector2(0, 0), Vector2(0.1, 0), Vector2(0.115, 0.04), Vector2(0.108, 0.04), Vector2(0.095, 0.008), Vector2(0, 0.008)], "2a2c30", 0.5)
			stick(n, Vector3(0.11, 0.032, 0), Vector3(0.21, 0.042, 0), 0.008, "2a2c30")
			turn(n, [Vector2(0, 0.028), Vector2(0.104, 0.028)], "c93d22", 0.5)
			for i in 3:
				var at := Vector3(cos(i * TAU / 3), 0, sin(i * TAU / 3)) * 0.05 + Vector3(0, 0.03, 0)
				ball(n, at, Vector3(0.032, 0.005, 0.028), "fbf7ee", 0.4)
				ball(n, at + Vector3(0, 0.005, 0), Vector3(0.013, 0.008, 0.013), "f4ab1f", 0.3)
			scatter(n, 7, 10, 0.08, 0.033, Vector3(0.006, 0.002, 0.004), ["4c9a4a"])
		"chicken_rice", "fish_rice":
			plate(n)
			ball(n, Vector3(0, 0.012, 0), Vector3(0.085, 0.035, 0.075), "f2e7c4" if id == "chicken_rice" else "f0c860", 0.95)
			scatter(n, 9, 40, 0.07, 0.03, Vector3(0.006, 0.002, 0.002), ["fbf4dc", "e9d49a"], 0.018)
			if id == "chicken_rice":
				ball(n, Vector3(-0.01, 0.056, 0), Vector3(0.04, 0.022, 0.026), "b5692c", 0.4)
				stick(n, Vector3(0.022, 0.056, 0), Vector3(0.066, 0.052, 0.008), 0.006, "f3e3d0")
				ball(n, Vector3(0.068, 0.052, 0.008), Vector3.ONE * 0.009, "f3e3d0")
			else:
				ball(n, Vector3(0, 0.052, 0), Vector3(0.062, 0.013, 0.022), "c9925a", 0.5)
				for i in 3:
					ball(n, Vector3(-0.03 + i * 0.03, 0.064, 0), Vector3(0.003, 0.003, 0.016), "8a5a2c", 0.6)
				ball(n, Vector3(0.055, 0.045, 0.045), Vector3(0.018, 0.018, 0.006), "f2dc3c", 0.5).rotation.x = -0.6
		"lamb_stew":
			bowl(n, "8a3f1e", "8a4a35", 0.09)
			scatter(n, 11, 6, 0.055, 0.056, Vector3(0.019, 0.012, 0.016), ["6e3018", "7d3a1e"])
			scatter(n, 12, 6, 0.06, 0.056, Vector3(0.012, 0.009, 0.012), ["e8892c", "efd58a"])
			scatter(n, 13, 6, 0.06, 0.068, Vector3(0.006, 0.002, 0.004), ["4c9a4a"])
		"salad":
			bowl(n, "6fae45", "c98a4a", 0.095)
			scatter(n, 14, 22, 0.075, 0.056, Vector3(0.026, 0.005, 0.018), ["6fae45", "8cc458", "4c8a3a"], 0.02)
			scatter(n, 15, 7, 0.06, 0.07, Vector3(0.012, 0.011, 0.012), ["d63a2b", "e8564a"], 0.012)
			scatter(n, 16, 5, 0.06, 0.07, Vector3(0.014, 0.003, 0.014), ["d9ecc2"], 0.014)
		"date_cake":
			plate(n)
			box(n, Vector3(0.11, 0.045, 0.075), Vector3(0, 0.03, 0), "7a4526", 0.95)
			box(n, Vector3(0.112, 0.01, 0.077), Vector3(0, 0.055, 0), "5a2d17", 0.3)
			for i in 3:
				ball(n, Vector3(-0.034 + i * 0.034, 0.066, 0), Vector3(0.012, 0.006, 0.007), "f3e3cd", 0.6)
		"toolbox":
			box(n, Vector3(0.38, 0.13, 0.17), Vector3(0, 0.065, 0), "c9342c", 0.4)
			box(n, Vector3(0.384, 0.05, 0.174), Vector3(0, 0.155, 0), "a82a24", 0.4)
			stick(n, Vector3(-0.09, 0.18, 0), Vector3(-0.08, 0.225, 0), 0.008, "2a2c30")
			stick(n, Vector3(0.09, 0.18, 0), Vector3(0.08, 0.225, 0), 0.008, "2a2c30")
			stick(n, Vector3(-0.08, 0.225, 0), Vector3(0.08, 0.225, 0), 0.011, "2a2c30")
			for x: float in [-0.1, 0.1]:
				box(n, Vector3(0.03, 0.045, 0.01), Vector3(x, 0.13, 0.09), "c9ccd0", 0.3)
		"tape":
			var t := hoop(n, Vector3(0, 0.055, 0), 0.042, 0.013, "8d9499", 0.35)
			t.rotation.x = PI / 2
			t.scale = Vector3(1, 1.7, 1)
		"screws":
			box(n, Vector3(0.12, 0.05, 0.08), Vector3(0, 0.025, 0), "d9b98a", 0.95)
			for i in 9:
				var at := Vector3(-0.04 + (i % 5) * 0.02, 0.055, -0.018 + (i / 5) * 0.034)
				stick(n, at, at + Vector3(0.006, 0.026, (i % 3 - 1) * 0.008), 0.003, "9aa1a7", 0.25)
				ball(n, at + Vector3(0.006, 0.028, (i % 3 - 1) * 0.008), Vector3(0.007, 0.003, 0.007), "b9c0c6", 0.25)
		"bulb":
			ball(n, Vector3(0, 0.082, 0), Vector3(0.032, 0.034, 0.032), "fff2c4", 0.08)
			turn(n, [Vector2(0.026, 0.066), Vector2(0.014, 0.036), Vector2(0, 0.036)], "fff2c4", 0.08)
			for i in 4:
				turn(n, [Vector2(0, 0.008 + i * 0.007), Vector2(0.014, 0.008 + i * 0.007), Vector2(0.0125, 0.0148 + i * 0.007), Vector2(0, 0.0148 + i * 0.007)], "b9c0c6", 0.25)
			ball(n, Vector3(0, 0.006, 0), Vector3(0.007, 0.005, 0.007), "2a2c30")
		"paint":
			turn(n, [Vector2(0, 0), Vector2(0.07, 0), Vector2(0.07, 0.15), Vector2(0.066, 0.155), Vector2(0, 0.15)], "c9ccd0", 0.3)
			turn(n, [Vector2(0.0705, 0.03), Vector2(0.0705, 0.12)], "3f8fd6", 0.7)
			turn(n, [Vector2(0, 0.152), Vector2(0.06, 0.152)], "4fa0e0", 0.15)
			ball(n, Vector3(0.05, 0.12, 0.05), Vector3(0.008, 0.032, 0.004), "4fa0e0", 0.15)
			hoop(n, Vector3(0, 0.15, 0), 0.07, 0.003, "8d9499", 0.3).rotation.x = 0.9
		"tyre_kit":
			box(n, Vector3(0.2, 0.05, 0.13), Vector3(0, 0.025, 0), "2f4a5f", 0.6)
			hoop(n, Vector3(-0.045, 0.062, 0), 0.036, 0.011, "1e2023", 0.9)
			stick(n, Vector3(0.03, 0.062, -0.045), Vector3(0.05, 0.062, 0.05), 0.007, "c9ccd0", 0.3)
			box(n, Vector3(0.034, 0.008, 0.024), Vector3(0.074, 0.055, 0.02), "d8412f", 0.8)
		"first_aid":
			box(n, Vector3(0.22, 0.15, 0.08), Vector3(0, 0.075, 0), "f5f7f8", 0.4)
			box(n, Vector3(0.024, 0.08, 0.004), Vector3(0, 0.075, 0.041), "2f9e5a", 0.6)
			box(n, Vector3(0.08, 0.024, 0.004), Vector3(0, 0.075, 0.041), "2f9e5a", 0.6)
			box(n, Vector3(0.08, 0.014, 0.02), Vector3(0, 0.162, 0), "8d9499", 0.5)
		"jerrycan":
			box(n, Vector3(0.24, 0.27, 0.12), Vector3(0, 0.135, 0), "c9342c", 0.45)
			for s: float in [-1.0, 1.0]:
				box(n, Vector3(0.012, 0.25, 0.006), Vector3(0, 0.135, 0.061), "a82a24").rotation.z = s * 0.72
			stick(n, Vector3(-0.09, 0.27, 0), Vector3(-0.07, 0.31, 0), 0.01, "a82a24")
			stick(n, Vector3(-0.07, 0.31, 0), Vector3(0.03, 0.31, 0), 0.012, "a82a24")
			stick(n, Vector3(0.03, 0.31, 0), Vector3(0.04, 0.27, 0), 0.01, "a82a24")
			stick(n, Vector3(0.085, 0.265, 0), Vector3(0.125, 0.33, 0), 0.02, "2a2c30")
		"bait":
			turn(n, [Vector2(0, 0), Vector2(0.045, 0), Vector2(0.048, 0.05), Vector2(0.043, 0.05), Vector2(0.041, 0.034), Vector2(0, 0.034)], "8d9499", 0.4)
			turn(n, [Vector2(0, 0.036), Vector2(0.042, 0.036)], "4a3222", 1.0)
			for i in 4:
				for k in 5:
					ball(n, Vector3(-0.022 + i * 0.013 + k * 0.004, 0.041 + sin(k * 1.4 + i) * 0.004, -0.015 + k * 0.008), Vector3.ONE * 0.0042, "d98a86", 0.35)
		"tent":
			var o := stick(n, Vector3(-0.27, 0.085, 0), Vector3(0.27, 0.085, 0), 0.085, "2f7d6b", 0.9)
			o.name = "Roll"
			for x: float in [-0.15, 0.15]:
				turn(n, [Vector2(0.088, -0.014), Vector2(0.088, 0.014)], "e0a52e", 0.8, Vector3(x, 0.085, 0)).rotation.z = PI / 2
			stick(n, Vector3(-0.15, 0.178, 0), Vector3(0.15, 0.178, 0), 0.008, "e0a52e", 0.8)
		"kite":
			var k := Kit.put(n, Kit.extrude(PackedVector2Array([Vector2(0, 0.0), Vector2(0.15, 0.24), Vector2(0, 0.4), Vector2(-0.15, 0.24)]), 0.004), m("d8412f", 0.7), Vector3(0, 0.12, 0))
			k.name = "Sail"
			Kit.put(n, Kit.extrude(PackedVector2Array([Vector2(0, 0.0), Vector2(0.15, 0.24), Vector2(0, 0.24)]), 0.005), m("f2c84b", 0.7), Vector3(0, 0.12, 0))
			Kit.put(n, Kit.extrude(PackedVector2Array([Vector2(0, 0.24), Vector2(0, 0.4), Vector2(-0.15, 0.24)]), 0.005), m("2f8fa0", 0.7), Vector3(0, 0.12, 0))
			for i in 4:
				box(n, Vector3(0.034, 0.016, 0.004), Vector3(sin(i * 1.7) * 0.015, 0.1 - i * 0.028, 0), ["f2c84b", "2f8fa0"][i % 2]).rotation.z = i * 0.7
		"seeds":
			box(n, Vector3(0.1, 0.14, 0.008), Vector3(0, 0.07, 0), "f3ecd2", 0.8)
			box(n, Vector3(0.101, 0.03, 0.009), Vector3(0, 0.125, 0), "4c9a4a", 0.8)
			stick(n, Vector3(0, 0.03, 0.006), Vector3(0, 0.075, 0.006), 0.003, "4c8a3a")
			for s: float in [-1.0, 1.0]:
				ball(n, Vector3(s * 0.014, 0.078, 0.006), Vector3(0.015, 0.008, 0.002), "5d9e44", 0.7).rotation.z = s * 0.5
			scatter(n, 21, 8, 0.03, 0.003, Vector3(0.005, 0.003, 0.004), ["8a6238", "6b452b"])
			for c in n.get_children().slice(-8):
				c.position += Vector3(0.02, 0, 0.05)
		"soap":
			ball(n, Vector3(0, 0.018, 0), Vector3(0.05, 0.018, 0.033), "c9dfae", 0.35)
			box(n, Vector3(0.05, 0.003, 0.02), Vector3(0, 0.0355, 0), "b2cc92", 0.4)
			for q: Array in [[0.045, 0.03, 0.02, 0.012], [0.058, 0.014, 0.028, 0.008], [0.03, 0.045, 0.018, 0.007]]:
				ball(n, Vector3(q[0], q[1], q[2]), Vector3.ONE * float(q[3]), "eef8fb", 0.02)
		"rope":
			for i in 5:
				hoop(n, Vector3(sin(i * 2.0) * 0.005, 0.014 + i * 0.019, cos(i * 2.0) * 0.005), 0.085, 0.012, "c9a86a" if i % 2 == 0 else "b8955a", 0.95)
			stick(n, Vector3(0.085, 0.09, 0), Vector3(0.12, 0.012, 0.05), 0.011, "c9a86a", 0.95)
		"flowers":
			turn(n, [Vector2(0.012, 0), Vector2(0.06, 0.18), Vector2(0.056, 0.18), Vector2(0.01, 0.004)], "efe3d0", 0.9)
			for i in 9:
				var a := i * 2.4
				var r := 0.014 + 0.006 * i
				var at := Vector3(cos(a) * r, 0.225 - r * 0.5, sin(a) * r)
				stick(n, Vector3(0, 0.05, 0), at, 0.002, "4c8a3a")
				var tone: String = ["e8527a", "f6d14a", "f7f3ea", "b06ad0"][i % 4]
				for k in 5:
					ball(n, at + Vector3(cos(k * TAU / 5), 0, sin(k * TAU / 5)) * 0.012, Vector3(0.010, 0.005, 0.010), tone, 0.7)
				ball(n, at + Vector3(0, 0.003, 0), Vector3(0.006, 0.005, 0.006), "e0a52e" if tone != "f6d14a" else "8a5a2c", 0.8)
			box(n, Vector3(0.05, 0.012, 0.05), Vector3(0, 0.08, 0), "d8527a", 0.5)
		"perfume":
			box(n, Vector3(0.05, 0.055, 0.024), Vector3(0, 0.028, 0), "c98a3c", 0.05)
			box(n, Vector3(0.026, 0.02, 0.025), Vector3(0, 0.03, 0.001), "f6e7bd", 0.6)
			turn(n, [Vector2(0, 0.055), Vector2(0.009, 0.055), Vector2(0.009, 0.066), Vector2(0, 0.066)], "e3ab4a", 0.2)
			ball(n, Vector3(0, 0.08, 0), Vector3(0.015, 0.016, 0.015), "e3ab4a", 0.15)
		"book":
			var b := Node3D.new()
			b.rotation.y = 0.25
			n.add_child(b)
			box(b, Vector3(0.15, 0.03, 0.21), Vector3(0, 0.02, 0), "f3ecd8", 0.95)
			for y: float in [0.003, 0.037]:
				box(b, Vector3(0.16, 0.005, 0.22), Vector3(0.003, y, 0), "6a2f3a", 0.6)
			box(b, Vector3(0.006, 0.039, 0.22), Vector3(-0.078, 0.02, 0), "6a2f3a", 0.6)
			box(b, Vector3(0.09, 0.001, 0.02), Vector3(0.005, 0.0405, -0.05), "e3ab4a", 0.3)
			box(b, Vector3(0.05, 0.001, 0.05), Vector3(0.005, 0.0405, 0.02), "e3ab4a", 0.3).rotation.y = PI / 4
			box(b, Vector3(0.008, 0.001, 0.06), Vector3(0.03, 0.02, 0.13), "2f8fa0", 0.8)
		"toy_car":
			box(n, Vector3(0.13, 0.03, 0.058), Vector3(0, 0.028, 0), "3f8fd6", 0.3)
			box(n, Vector3(0.066, 0.026, 0.05), Vector3(-0.006, 0.055, 0), "3f8fd6", 0.3)
			box(n, Vector3(0.056, 0.018, 0.052), Vector3(-0.006, 0.056, 0), "cfe8f3", 0.1)
			for x: float in [-0.04, 0.04]:
				for z: float in [-0.03, 0.03]:
					turn(n, [Vector2(0, -0.007), Vector2(0.015, -0.007), Vector2(0.015, 0.007), Vector2(0, 0.007)], "1e2023", 0.8, Vector3(x, 0.015, z)).rotation.x = PI / 2
			for z: float in [-0.018, 0.018]:
				ball(n, Vector3(0.065, 0.03, z), Vector3.ONE * 0.006, "ffe9a0", 0.2)
		"scarf":
			for i in 4:
				box(n, Vector3(0.2 - i * 0.006, 0.018, 0.13), Vector3(0, 0.01 + i * 0.019, 0), ["8a3a4a", "a04a58", "8a3a4a", "a04a58"][i], 1.0)
			for x: float in [-0.06, 0.0, 0.06]:
				box(n, Vector3(0.012, 0.08, 0.133), Vector3(x, 0.039, 0), "e9c9a0", 1.0)
			for i in 9:
				stick(n, Vector3(-0.088 + i * 0.022, 0.008, 0.065), Vector3(-0.088 + i * 0.022, 0.002, 0.092), 0.003, "a04a58", 1.0)
		"cat_food":
			turn(n, [Vector2(0, 0), Vector2(0.042, 0), Vector2(0.042, 0.045), Vector2(0.039, 0.048), Vector2(0, 0.046)], "c9ccd0", 0.25)
			turn(n, [Vector2(0.0425, 0.005), Vector2(0.0425, 0.04)], "e0772b", 0.6)
			ball(n, Vector3(0, 0.02, 0.042), Vector3(0.013, 0.011, 0.002), "fdf6e8", 0.7)
			for s: float in [-1.0, 1.0]:
				ball(n, Vector3(s * 0.009, 0.031, 0.042), Vector3(0.004, 0.006, 0.002), "fdf6e8", 0.7)
			hoop(n, Vector3(0, 0.05, 0.012), 0.011, 0.002, "9aa1a7", 0.25)
		"cloth":
			stick(n, Vector3(-0.3, 0.06, 0), Vector3(0.3, 0.06, 0), 0.058, "2f8fa0", 0.95)
			stick(n, Vector3(-0.33, 0.06, 0), Vector3(0.33, 0.06, 0), 0.02, "b98d5c", 0.9)
			box(n, Vector3(0.58, 0.004, 0.12), Vector3(0, 0.004, 0.09), "2f8fa0", 0.95)
			for i in 3:
				box(n, Vector3(0.03, 0.0045, 0.121), Vector3(-0.2 + i * 0.2, 0.0045, 0.09), "f2c84b", 0.95)
		"leather":
			for i in 3:
				var h := ball(n, Vector3(0.01 * i, 0.01 + i * 0.013, 0), Vector3(0.2 - i * 0.015, 0.009, 0.14 - i * 0.01), ["7a4a2a", "8f5a34", "6b3f22"][i], 0.6)
				h.rotation.y = i * 0.35
			stick(n, Vector3(0, 0.046, -0.13), Vector3(0, 0.046, 0.13), 0.006, "d9b98a", 0.9)
		"spice_sack":
			ball(n, Vector3(0, 0.15, 0), Vector3(0.16, 0.16, 0.14), "b99a68", 1.0)
			box(n, Vector3(0.24, 0.02, 0.2), Vector3(0, 0.01, 0), "b99a68", 1.0)
			hoop(n, Vector3(0, 0.275, 0), 0.105, 0.026, "c9aa78", 1.0)
			ball(n, Vector3(0, 0.275, 0), Vector3(0.1, 0.045, 0.1), "d9822b", 1.0)
		"date_box":
			box(n, Vector3(0.24, 0.05, 0.16), Vector3(0, 0.025, 0), "7a4526", 0.7)
			box(n, Vector3(0.22, 0.01, 0.14), Vector3(0, 0.05, 0), "f3ecd2", 0.9)
			for i in 15:
				ball(n, Vector3(-0.086 + (i % 5) * 0.043, 0.06, -0.044 + (i / 5) * 0.044), Vector3(0.019, 0.010, 0.012), ["5a2d17", "6e3a1e", "4a2412"][(i * 7) % 3], 0.25)
			box(n, Vector3(0.24, 0.16, 0.008), Vector3(0, 0.12, -0.1), "7a4526", 0.7).rotation.x = -0.25
			ball(n, Vector3(0, 0.12, -0.093), Vector3(0.036, 0.036, 0.002), "e3ab4a", 0.3).rotation.x = -0.25
		"pots":
			for q: Array in [[1.0, Vector3(-0.05, 0, 0)], [0.66, Vector3(0.12, 0, 0.05)]]:
				var k: float = q[0]
				turn(n, [Vector2(0, 0), Vector2(0.06 * k, 0), Vector2(0.095 * k, 0.05 * k), Vector2(0.09 * k, 0.11 * k), Vector2(0.06 * k, 0.15 * k), Vector2(0.075 * k, 0.175 * k), Vector2(0.066 * k, 0.175 * k), Vector2(0.05 * k, 0.15 * k), Vector2(0, 0.15 * k)], "c8743c", 0.22, q[1])
				hoop(n, q[1] + Vector3(0, 0.08 * k, 0), 0.094 * k, 0.004 * k, "e3a05c", 0.2)
		"carpet":
			stick(n, Vector3(-0.32, 0.075, 0), Vector3(0.32, 0.075, 0), 0.07, "8a2f34", 1.0)
			box(n, Vector3(0.66, 0.012, 0.2), Vector3(0, 0.006, 0.12), "8a2f34", 1.0)
			for q: Array in [[0.6, 0.012, "e3c48a"], [0.54, 0.0126, "33506e"], [0.1, 0.0132, "e3c48a"]]:
				box(n, Vector3(q[0], q[1] + 0.001, 0.16 if q[0] > 0.5 else 0.08), Vector3(0, 0.0065, 0.12), q[2], 1.0)
			for i in 17:
				stick(n, Vector3(-0.31 + i * 0.039, 0.004, 0.22), Vector3(-0.31 + i * 0.039, 0.002, 0.245), 0.003, "f0e4c8", 1.0)
		"honey_crate":
			crate(n, "b98d5c")
			for i in 6:
				var j := Node3D.new()
				j.position = Vector3(-0.115 + (i % 3) * 0.115, 0.014, -0.055 + (i / 3) * 0.11)
				n.add_child(j)
				jar(j, "d98a16", "f3ecd2", 0.044, 0.13, "f6e7bd")
		"radio":
			box(n, Vector3(0.26, 0.15, 0.075), Vector3(0, 0.075, 0), "7a4a2a", 0.4)
			box(n, Vector3(0.24, 0.13, 0.004), Vector3(0, 0.075, 0.038), "e9dcc0", 0.7)
			for i in 6:
				box(n, Vector3(0.1, 0.005, 0.004), Vector3(-0.055, 0.03 + i * 0.017, 0.041), "6b452b", 0.7)
			box(n, Vector3(0.09, 0.03, 0.004), Vector3(0.06, 0.112, 0.041), "f2c84b", 0.2)
			box(n, Vector3(0.002, 0.028, 0.005), Vector3(0.05, 0.112, 0.042), "d8412f")
			for x: float in [0.036, 0.086]:
				turn(n, [Vector2(0, 0), Vector2(0.015, 0), Vector2(0.013, 0.014), Vector2(0, 0.014)], "2a2c30", 0.4, Vector3(x, 0.055, 0.04)).rotation.x = PI / 2
			stick(n, Vector3(0.11, 0.15, 0), Vector3(0.19, 0.31, 0), 0.0025, "c9ccd0", 0.2)
		"stolen_watch":
			var w := Node3D.new()
			w.position.y = 0.062
			w.rotation.x = -0.35
			n.add_child(w)
			for s: float in [-1.0, 1.0]:
				box(w, Vector3(0.018, 0.05, 0.004), Vector3(0, s * 0.036, -0.003), "5a3a28", 0.7).rotation.x = s * 0.35
			var face := func(r: float, z: float, tone: String, rough: float) -> void: turn(w, [Vector2(0, 0), Vector2(r, 0), Vector2(r, 0.005), Vector2(0, 0.005)], tone, rough, Vector3(0, 0, z)).rotation.x = PI / 2
			face.call(0.021, 0.0, "e3ab4a", 0.15)
			face.call(0.0175, 0.002, "fbf7ee", 0.5)
			for i in 12:
				var d := Vector3(sin(i * TAU / 12), cos(i * TAU / 12), 0)
				ball(w, d * 0.0145 + Vector3(0, 0, 0.0072), Vector3.ONE * 0.0009, "2a2c30")
			stick(w, Vector3(0, 0, 0.008), Vector3(0.005, 0.007, 0.008), 0.0008, "2a2c30")
			stick(w, Vector3(0, 0, 0.008), Vector3(-0.008, 0.009, 0.008), 0.0006, "2a2c30")
		"ring":
			hoop(n, Vector3(0, 0.013, 0), 0.010, 0.0016, "e3ab4a", 0.12).rotation.x = PI / 2
			ball(n, Vector3(0, 0.026, 0), Vector3(0.005, 0.004, 0.005), "2f8f7a", 0.05)
			hoop(n, Vector3(0, 0.0245, 0), 0.005, 0.0009, "e3ab4a", 0.12)
		"sapling":
			turn(n, [Vector2(0, 0), Vector2(0.05, 0), Vector2(0.065, 0.1), Vector2(0.07, 0.1), Vector2(0.07, 0.115), Vector2(0.058, 0.115), Vector2(0.056, 0.1), Vector2(0, 0.1)], "b5653a", 0.95)
			turn(n, [Vector2(0, 0.102), Vector2(0.057, 0.102)], "4a3222", 1.0)
			stick(n, Vector3(0, 0.1, 0), Vector3(0.008, 0.34, 0), 0.005, "7a5636", 0.9)
			for i in 14:
				var a := i * 2.4
				var y := 0.2 + i * 0.013
				var l := ball(n, Vector3(cos(a) * 0.045, y, sin(a) * 0.045), Vector3(0.034, 0.004, 0.015), ["5d9e44", "4c8a3a", "74b552"][i % 3], 0.75)
				l.rotation = Vector3(0, -a, 0.45)
		"shoes", "slippers":
			for x: float in [-0.055, 0.055]:
				if id == "shoes":
					box(n, Vector3(0.075, 0.018, 0.25), Vector3(x, 0.009, 0), "efe9dc", 0.8)
					ball(n, Vector3(x, 0.04, 0.055), Vector3(0.037, 0.035, 0.07), "7a4a2c", 0.5)
					ball(n, Vector3(x, 0.052, -0.06), Vector3(0.036, 0.048, 0.062), "7a4a2c", 0.5)
					ball(n, Vector3(x, 0.092, -0.066), Vector3(0.026, 0.01, 0.045), "2a1c14", 0.9)
					for i in 3:
						box(n, Vector3(0.036, 0.004, 0.006), Vector3(x, 0.082 - i * 0.008, 0.0 + i * 0.022), "f1ece0")
				else:
					box(n, Vector3(0.08, 0.014, 0.24), Vector3(x, 0.007, 0), "c98a2e", 0.8)
					ball(n, Vector3(x, 0.022, 0.05), Vector3(0.042, 0.03, 0.075), "a3263b", 0.7)
					ball(n, Vector3(x, 0.034, 0.125), Vector3(0.012, 0.02, 0.018), "e3ab4a", 0.5)
		"sunglasses":
			for x: float in [-0.034, 0.034]:
				ball(n, Vector3(x, 0.024, 0.0), Vector3(0.029, 0.023, 0.004), "1c2026", 0.08)
				stick(n, Vector3(x * 1.85, 0.034, 0), Vector3(x * 1.75, 0.03, -0.13), 0.0024, "3a2a1c", 0.4)
			stick(n, Vector3(-0.012, 0.032, 0), Vector3(0.012, 0.032, 0), 0.0025, "3a2a1c", 0.4)
		"headphones":
			for i in 9:
				var a := PI * i / 9.0
				var b := PI * (i + 1) / 9.0
				stick(n, Vector3(cos(a) * 0.08, 0.06 + sin(a) * 0.1, 0), Vector3(cos(b) * 0.08, 0.06 + sin(b) * 0.1, 0), 0.007, "2a2d33", 0.4)
			for x: float in [-0.076, 0.076]:
				ball(n, Vector3(x, 0.05, 0), Vector3(0.022, 0.042, 0.038), "c23b2e", 0.4)
				ball(n, Vector3(x * 0.8, 0.05, 0), Vector3(0.014, 0.036, 0.033), "1f2226", 0.95)
		"football":
			ball(n, Vector3(0, 0.11, 0), Vector3.ONE * 0.11, "f4f2ec", 0.5)
			for i in 12:  # The dark patches sit where the corners of an icosahedron would.
				var y := [1.0, 0.447, -0.447, -1.0][0 if i == 0 else (3 if i == 11 else (1 if i < 6 else 2))] as float
				var a := (i * 2 + (1 if i > 5 else 0)) * PI / 5.0
				var r := sqrt(maxf(0.0, 1.0 - y * y))
				var d := Vector3(cos(a) * r, y, sin(a) * r)
				ball(n, Vector3(0, 0.11, 0) + d * 0.084, Vector3.ONE * 0.034, "23262b", 0.5)
		"teddy":
			var fur := "b07d4c"
			ball(n, Vector3(0, 0.085, 0), Vector3(0.062, 0.075, 0.052), fur, 1.0)
			ball(n, Vector3(0, 0.082, 0.02), Vector3(0.042, 0.05, 0.038), "e0c194", 1.0)
			ball(n, Vector3(0, 0.195, 0.005), Vector3(0.054, 0.05, 0.05), fur, 1.0)
			ball(n, Vector3(0, 0.182, 0.045), Vector3(0.024, 0.019, 0.02), "e0c194", 1.0)
			ball(n, Vector3(0, 0.19, 0.065), Vector3(0.008, 0.006, 0.005), "2a1c14", 0.3)
			for x: float in [-1.0, 1.0]:
				ball(n, Vector3(x * 0.042, 0.24, 0), Vector3(0.02, 0.02, 0.012), fur, 1.0)
				ball(n, Vector3(x * 0.02, 0.205, 0.049), Vector3.ONE * 0.006, "1a1412", 0.2)
				ball(n, Vector3(x * 0.07, 0.11, 0.025), Vector3(0.022, 0.045, 0.024), fur, 1.0).rotation.z = x * 0.5
				ball(n, Vector3(x * 0.045, 0.03, 0.06), Vector3(0.026, 0.028, 0.05), fur, 1.0)
		"plates":
			for i in 3:
				turn(n, [Vector2(0, 0), Vector2(0.06, 0), Vector2(0.12, 0.016), Vector2(0.118, 0.02), Vector2(0.06, 0.007), Vector2(0, 0.007)], ["1f7a78", "f1ece0", "33608c"][i], 0.25, Vector3(0, i * 0.013, 0))
			var up := Node3D.new()
			up.position = Vector3(0, 0.15, -0.06)
			up.rotation.x = PI / 2 - 0.25
			n.add_child(up)
			turn(up, [Vector2(0, 0), Vector2(0.07, 0), Vector2(0.13, 0.014), Vector2(0.128, 0.019), Vector2(0.07, 0.007), Vector2(0, 0.007)], "f1ece0", 0.25)
			turn(up, [Vector2(0.098, 0.0135), Vector2(0.122, 0.0195)], "1f7a78", 0.25)
			for i in 8:
				ball(up, Vector3(cos(i * PI / 4) * 0.05, 0.008, sin(i * PI / 4) * 0.05), Vector3(0.012, 0.002, 0.012), ["33608c", "c23b2e"][i % 2], 0.3)
		"basket":
			for i in 7:
				hoop(n, Vector3(0, 0.012 + i * 0.022, 0), 0.10 + i * 0.006, 0.011, ["c49a5e", "a87c44"][i % 2], 0.95)
			turn(n, [Vector2(0, 0.0), Vector2(0.1, 0.0), Vector2(0.1, 0.008), Vector2(0, 0.008)], "a87c44", 0.95)
			for i in 8:
				var a := PI * i / 8.0
				var b := PI * (i + 1) / 8.0
				stick(n, Vector3(cos(a) * 0.136, 0.15 + sin(a) * 0.12, 0), Vector3(cos(b) * 0.136, 0.15 + sin(b) * 0.12, 0), 0.008, "8f6636", 0.95)
		_:
			var a: Node3D = Arms.thing(id)
			if a.get_child_count() > 0:  # Long things lean, so that they fit a picture.
				n.add_child(a)
				a.position.y = 0.1
			else:
				a.free()
				ball(n, Vector3(0, 0.05, 0), Vector3.ONE * 0.05, "c08a4e")
	return n
