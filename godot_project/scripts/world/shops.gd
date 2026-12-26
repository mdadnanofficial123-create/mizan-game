extends RefCounted
## Goods on the shelves of the corner shop, and the water station.

const Kit := preload("res://scripts/world/kit.gd")

const COLORS := [Color("c2453c"), Color("3d86b3"), Color("6f9a45"), Color("d9a441"), Color("8a5a80"), Color("e9e4d6"), Color("e08a2e"), Color("2f7d6b")]

static func shop(w: Node3D, c: Vector3) -> void:
	var m := Kit.mat(Color("ddd3c0"))
	var h := 3.4
	w._wall(c + Vector3(-5, 0, -4.5), c + Vector3(5, 0, -4.5), h, m, [Vector2(0.6, 2.6), Vector2(4.0, 2.0), Vector2(6.8, 2.6)], 0.25, 2.6)
	for x: float in [-3.1, 3.1]:
		Kit.box(w, Vector3(2.6, 0.7, 0.25), c + Vector3(x, 0.35, -4.5), m, true)
		Kit.block(w, Vector3(2.6, 2.6, 0.1), c + Vector3(x, 1.3, -4.5))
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
	w.sign_board(c + Vector3(0, 3.0, -4.88), PI, "Corner Shop", Vector2(3.4, 0.6), Color("2f7d4f"))
	for i in 8:
		var strip := Kit.box(w, Vector3(1.2, 0.06, 1.3), c + Vector3(-4.2 + i * 1.2, 2.72, -5.3), Kit.mat(Color("f1eee6") if i % 2 == 0 else Color("2f7d4f")))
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
		for k in 14:
			if i == 1:
				Kit.blob(w, b + Vector3(-0.28 + (k % 4) * 0.18, 0.66 + 0.05 * (k / 8), -0.18 + (k / 4) * 0.12), Vector3(0.12, 0.05, 0.06), Kit.mat(Color("d39a55")), 8)
			else:
				Kit.blob(w, b + Vector3(-0.3 + (k % 5) * 0.15, 0.66 + 0.04 * (k % 2), -0.18 + (k / 5) * 0.17), Vector3.ONE * 0.075, Kit.mat(Color("e08a2e") if i == 0 else Color("7fa045")), 8)
	w._room_light("light_shop", c + Vector3(0, 2.8, -1), 9.0)
	w.rooms.append(Rect2(c.x - 5, c.z - 4.5, 10, 9))
	w._place("shop", c + Vector3(1.8, 0, -0.6), 1.6, 1.9)
	w._place("cat_food", c + Vector3(-3.4, 0, 0.3), 1.6, 2.3)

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
			var x := -wide / 2.0 + 0.16
			var k := seed_no + row * 5 + int(s) * 3
			while x < wide / 2.0 - 0.12:
				k += 1
				var kind := (k / 5) % 4
				var color: Color = COLORS[(k / 5 + row * 3) % COLORS.size()]
				var at := c + Vector3(x, y + 0.015, s * 0.17)
				match kind:
					0:
						Kit.box(w, Vector3(0.15, 0.26, 0.09), at + Vector3(0, 0.13, 0), Kit.mat(color))
						Kit.box(w, Vector3(0.1, 0.09, 0.094), at + Vector3(0, 0.15, 0), Kit.mat(Color("f7f3ea")))
						x += 0.18
					1:
						Kit.put(w, Kit.lathe([Vector2(0.05, 0), Vector2(0.05, 0.14), Vector2(0, 0.14)], 9), Kit.mat(color, 0.35), at)
						Kit.put(w, Kit.lathe([Vector2(0.05, 0), Vector2(0.05, 0.14), Vector2(0, 0.14)], 9), Kit.mat(color, 0.35), at + Vector3(0, 0.145, 0))
						x += 0.13
					2:
						Kit.put(w, Kit.lathe([Vector2(0.045, 0), Vector2(0.045, 0.2), Vector2(0.022, 0.25), Vector2(0.022, 0.3), Vector2(0, 0.3)], 8), Kit.mat(color, 0.25), at)
						x += 0.12
					3:
						Kit.blob(w, at + Vector3(0, 0.11, 0), Vector3(0.1, 0.12, 0.07), Kit.mat(color.lerp(Color("cdb084"), 0.5)), 8, 0.05)
						x += 0.22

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
	Kit.put(w, Kit.lathe([Vector2(0.1, 0), Vector2(0.11, 0.2), Vector2(0.07, 0.24), Vector2(0, 0.24)], 12), Kit.mat(Color("d6e6ea"), 0.1), c + Vector3(-0.1, 1.01, 1.1))
	for i in 12:
		Kit.blob(w, c + Vector3(-0.1 + 0.075 * cos(i * 2.4), 1.05 + 0.014 * i, 1.1 + 0.075 * sin(i * 2.4)), Vector3.ONE * 0.036, Kit.mat(COLORS[i % 5], 0.4), 6)
	# Shelves behind the shopkeeper.
	for y: float in [1.3, 1.75, 2.2]:
		Kit.box(w, Vector3(0.3, 0.04, 3.2), c + Vector3(1.6, y, 0), Kit.mat(Color("8a6748")))
		for i in 13:
			Kit.box(w, Vector3(0.16, 0.24 + 0.05 * (i % 3), 0.18), c + Vector3(1.6, y + 0.14 + 0.025 * (i % 3), -1.45 + i * 0.24), Kit.mat(COLORS[(i / 3 + int(y * 4)) % COLORS.size()]))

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
