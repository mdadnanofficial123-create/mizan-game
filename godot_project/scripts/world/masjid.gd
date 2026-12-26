extends RefCounted
## Masjid An-Noor: prayer hall with mihrab and minbar, a screened women's area, and the wudu area.

const Kit := preload("res://scripts/world/kit.gd")

const TILE := Color("1f7a78")
const GOLD := Color("d9a441")
const CREAM := Color("f0ece3")

static func build(w: Node3D, c: Vector3) -> void:
	var m := Kit.mat(CREAM)
	var h := 4.6
	var hx := 7.5
	var hz := 5.5
	w._wall(c + Vector3(-hx, 0, -hz), c + Vector3(hx, 0, -hz), h, m, [Vector2(hx - 0.95, 1.9)], 0.25, 2.95)
	w._wall(c + Vector3(-hx, 0, -hz), c + Vector3(-hx, 0, hz), h, m)
	w._wall(c + Vector3(hx, 0, -hz), c + Vector3(hx, 0, hz), h, m)
	w._wall(c + Vector3(-hx, 0, hz), c + Vector3(hx, 0, hz), h, m, [Vector2(1.4, 2.6), Vector2(6.0, 3.0), Vector2(11.0, 2.6)], 0.3, 3.2)
	Kit.box(w, Vector3(hx * 2 + 0.8, 0.3, hz * 2 + 0.8), c + Vector3(0, h + 0.15, 0), m, true)
	w._flat(Vector2(hx * 2, hz * 2), c, Color("7c2f3d"), 0.04)
	_carpet(w, c, hx)
	_mihrab(w, c + Vector3(0, 0, -hz))
	_minbar(w, c + Vector3(2.4, 0, -hz + 0.2))
	_walls(w, c, hx, hz)
	_womens_area(w, c)
	_chandelier(w, c + Vector3(0, 3.55, -0.6))
	_outside(w, c, h, hx, hz)
	w._room_light("light_masjid", c + Vector3(-3.6, 3.4, 0), 9.0, 0.7)
	w._room_light("light_masjid", c + Vector3(3.6, 3.4, 0), 9.0, 0.7)
	w.rooms.append(Rect2(c.x - hx, c.z - hz, hx * 2, hz * 2))
	var b := Vector3(12.0, 0, c.z + hz + 1.4)
	Kit.box(w, Vector3(0.5, 1.0, 0.4), b + Vector3(0, 0.5, 0), Kit.mat(Color("3f6f8c")), true)
	Kit.box(w, Vector3(0.24, 0.03, 0.05), b + Vector3(0, 1.0, 0.02), Kit.mat(Color("22252a")))
	w.sign_board(b + Vector3(0, 0.62, 0.21), 0.0, "Sadaqah", Vector2(0.42, 0.16), Color("2f7d4f"))
	w._place("sadaqah", b, 1.5, 1.7)
	w._place("carpet", c + Vector3(0, 0.05, 0.6), 4.2, 2.3)

## Gold lines between the rows and a small arch at every place.
static func _carpet(w: Node3D, c: Vector3, hx: float) -> void:
	var gold := Kit.mat(GOLD, 0.95)
	var deep := Kit.mat(Color("6a2432"), 0.95)
	for i in 7:
		Kit.box(w, Vector3(hx * 2 - 0.6, 0.004, 0.07), c + Vector3(0, 0.043, -4.15 + i * 1.35), gold)
	for row in 6:
		for i in 13:
			var at := c + Vector3((i - 6) * 1.05, 0.042, -3.5 + row * 1.35)
			Kit.box(w, Vector3(0.62, 0.003, 0.9), at, deep)
			for s: float in [-1.0, 1.0]:
				Kit.box(w, Vector3(0.36, 0.004, 0.03), at + Vector3(s * 0.155, 0.001, -0.36), gold).rotation.y = -s * 0.62

static func _mihrab(w: Node3D, c: Vector3) -> void:
	var tile := Kit.mat(TILE, 0.4)
	var deep := Kit.mat(Color("16595a"), 0.4)
	for i in 9:
		var a := PI * (i + 0.5) / 9.0
		var p := c + Vector3(cos(a) * 0.98, 1.5, -sin(a) * 0.98 - 0.05)
		var strip := Kit.box(w, Vector3(0.38, 3.0, 0.08), p, tile if i % 2 == 0 else deep)
		strip.rotation.y = a - PI / 2.0
		Kit.box(w, Vector3(0.38, 0.1, 0.1), p + Vector3(0, -0.3, 0), Kit.mat(GOLD, 0.35)).rotation.y = a - PI / 2.0
	Kit.block(w, Vector3(2.2, 3.0, 0.2), c + Vector3(0, 1.5, -1.05))
	Kit.box(w, Vector3(2.2, 0.1, 1.2), c + Vector3(0, 3.0, -0.6), deep)
	Kit.box(w, Vector3(1.9, 0.04, 1.0), c + Vector3(0, 0.03, -0.5), Kit.mat(Color("6a2432"), 0.95))
	# The arch in front of the niche.
	Kit.put(w, Kit.arch_wall(2.9, 3.75, 0.14, [Vector3(0, 1.7, 2.85)]), Kit.mat(Color("e4d9bf"), 0.7), c + Vector3(0, 0, 0.2))
	Kit.put(w, Kit.arch_wall(2.1, 3.2, 0.06, [Vector3(0, 1.72, 2.87)]), tile, c + Vector3(0, 0, 0.29))
	for s: float in [-1.0, 1.0]:
		Kit.put(w, Kit.lathe([Vector2(0.13, 0), Vector2(0.13, 0.12), Vector2(0.085, 0.18), Vector2(0.08, 1.85), Vector2(0.14, 2.0), Vector2(0.14, 2.08), Vector2(0, 2.08)], 14), Kit.mat(Color("f7f3e8"), 0.35), c + Vector3(s * 1.16, 0, 0.4))
	Kit.box(w, Vector3(3.1, 0.12, 0.24), c + Vector3(0, 3.78, 0.22), Kit.mat(GOLD, 0.35))

## Five steps up to the speaker's seat.
static func _minbar(w: Node3D, c: Vector3) -> void:
	var wood := Kit.mat(Color("6b452b"), 0.6)
	var light := Kit.mat(Color("8f6440"), 0.6)
	for i in 5:
		Kit.box(w, Vector3(0.9, 0.24 * (i + 1), 0.34), c + Vector3(0, 0.12 * (i + 1), 2.0 - i * 0.34), light)
	Kit.block(w, Vector3(1.1, 1.4, 2.2), c + Vector3(0, 0.7, 1.15))
	Kit.box(w, Vector3(0.9, 1.2, 0.6), c + Vector3(0, 0.6, 0.3), light)
	for s: float in [-1.0, 1.0]:
		for i in 5:
			Kit.box(w, Vector3(0.06, 0.24 * (i + 1) + 0.5, 0.36), c + Vector3(s * 0.48, 0.12 * (i + 1) + 0.25, 2.0 - i * 0.34), wood)
			Kit.box(w, Vector3(0.07, 0.05, 0.36), c + Vector3(s * 0.48, 0.24 * (i + 1) + 0.5, 2.0 - i * 0.34), Kit.mat(GOLD, 0.35))
		for z: float in [0.02, 0.58]:
			Kit.box(w, Vector3(0.07, 1.9, 0.07), c + Vector3(s * 0.46, 2.1, z), wood)
	Kit.box(w, Vector3(1.1, 0.12, 0.76), c + Vector3(0, 3.05, 0.3), wood)
	Kit.put(w, Kit.lathe([Vector2(0.42, 0), Vector2(0.36, 0.2), Vector2(0, 0.55)], 8), Kit.mat(TILE, 0.4), c + Vector3(0, 3.1, 0.3))

static func _walls(w: Node3D, c: Vector3, hx: float, hz: float) -> void:
	var tile := Kit.mat(TILE, 0.45)
	var pale := Kit.mat(Color("cfe3df"), 0.45)
	# A tiled border along the lower wall.
	for s: float in [-1.0, 1.0]:
		Kit.box(w, Vector3(0.03, 1.15, hz * 2 - 0.3), c + Vector3(s * (hx - 0.14), 0.6, 0), pale)
		Kit.box(w, Vector3(0.05, 0.08, hz * 2 - 0.3), c + Vector3(s * (hx - 0.14), 1.2, 0), tile)
		Kit.box(w, Vector3(5.9, 1.15, 0.03), c + Vector3(s * 4.45, 0.6, -hz + 0.14), pale)
		Kit.box(w, Vector3(5.9, 0.08, 0.05), c + Vector3(s * 4.45, 1.2, -hz + 0.14), tile)
		for i in 3:
			var z := -3.4 + i * 3.4
			for side: Array in [[-0.16, w.day_glass()], [0.16, Kit.night_mat("masjid_glass", Color("4f8a92"), Color("ffd79a"), 1.0)]]:
				var at := c + Vector3(s * (hx + side[0]), 1.55, z)
				var n := Node3D.new()
				n.position = at
				n.rotation.y = -PI / 2.0 * s * signf(-side[0])
				w.add_child(n)
				Kit.box(n, Vector3(1.0, 1.75, 0.02), Vector3(0, 0.85, 0), side[1])
				Kit.put(n, Kit.arch_wall(1.5, 2.1, 0.06, [Vector3(0, 1.0, 1.8)]), Kit.mat(Color("e4d9bf"), 0.7), Vector3(0, -0.05, 0.02))
				for k in 3:
					Kit.box(n, Vector3(0.03, 1.6, 0.04), Vector3(-0.25 + k * 0.25, 0.8, 0.01), Kit.mat(Color("8f6440")))
	# Calligraphy, and the prayer times.
	_writing(w, c + Vector3(-3.6, 3.75, -hz + 0.17), "إِنَّ الصَّلَاةَ كَانَتْ عَلَى الْمُؤْمِنِينَ", Vector2(3.9, 0.66))
	_writing(w, c + Vector3(4.5, 3.75, -hz + 0.17), "كِتَابًا مَّوْقُوتًا", Vector2(3.0, 0.66))
	_writing(w, c + Vector3(-5.0, 2.3, -hz + 0.17), "الله", Vector2(1.1, 1.1))
	var board := c + Vector3(-2.6, 2.35, -hz + 0.17)
	Kit.box(w, Vector3(1.3, 1.5, 0.05), board, Kit.mat(Color("23302f"), 0.4))
	var names := ""
	for p: Dictionary in PrayerClock.PRAYERS:
		names += "%s  %s\n" % [p["name"], PrayerClock.clock_text(p["start"])]
	var l := Label3D.new()
	l.text = names.strip_edges()
	l.font_size = 48
	l.outline_size = 0
	l.pixel_size = 0.0032
	l.modulate = Color("ffdf9a")
	l.position = board + Vector3(0, 0, 0.03)
	w.add_child(l)
	# Book stands.
	for i in 2:
		var r := c + Vector3(6.4, 0, 0.4 + i * 0.9)
		for s: float in [-1.0, 1.0]:
			var leaf := Kit.box(w, Vector3(0.36, 0.42, 0.03), r + Vector3(0, 0.2, s * 0.07), Kit.mat(Color("8f6440")))
			leaf.rotation.x = s * 0.6
			Kit.box(w, Vector3(0.24, 0.02, 0.17), r + Vector3(0, 0.36, s * 0.09), Kit.mat(Color("f7f3e8"))).rotation.x = -s * 0.5

static func _writing(w: Node3D, pos: Vector3, text: String, size: Vector2) -> void:
	Kit.box(w, Vector3(size.x + 0.1, size.y + 0.1, 0.03), pos, Kit.mat(GOLD, 0.35))
	Kit.box(w, Vector3(size.x, size.y, 0.04), pos + Vector3(0, 0, 0.003), Kit.mat(Color("16595a"), 0.5))
	var l := Label3D.new()
	l.text = text
	l.font_size = 96
	l.outline_size = 0
	l.modulate = Color("f4e2b4")
	l.pixel_size = size.y / 210.0
	l.position = pos + Vector3(0, 0, 0.03)
	w.add_child(l)

## A low carved screen with an open way through the middle.
static func _womens_area(w: Node3D, c: Vector3) -> void:
	var wood := Kit.mat(Color("8f6440"), 0.7)
	for s: float in [-1.0, 1.0]:
		var at := c + Vector3(s * 4.4, 0, 1.62)
		Kit.block(w, Vector3(5.8, 1.3, 0.1), at + Vector3(0, 0.65, 0))
		for y: float in [0.08, 1.25]:
			Kit.box(w, Vector3(5.8, 0.08, 0.08), at + Vector3(0, y, 0), wood)
		for i in 8:
			Kit.box(w, Vector3(0.07, 1.25, 0.07), at + Vector3(-2.87 + i * 0.82, 0.65, 0), wood)
		for i in 28:
			for turn: float in [-1.0, 1.0]:
				Kit.box(w, Vector3(0.022, 0.62, 0.022), at + Vector3(-2.7 + i * 0.2, 0.38 if i % 2 == 0 else 0.94, 0), wood).rotation.z = turn * PI / 5.0

static func _chandelier(w: Node3D, c: Vector3) -> void:
	var gold := Kit.mat(GOLD, 0.3)
	Kit.limb(w, c, c + Vector3(0, 1.1, 0), 0.015, 0.015, gold, 6)
	for ring: Vector2 in [Vector2(1.0, 0.0), Vector2(0.6, 0.3)]:
		var t := TorusMesh.new()
		t.inner_radius = ring.x - 0.025
		t.outer_radius = ring.x + 0.025
		t.rings = 28
		t.ring_segments = 6
		Kit.put(w, t, gold, c + Vector3(0, ring.y, 0))
		var n := int(ring.x * 12.0)
		for i in n:
			var a := TAU * i / n
			var p := c + Vector3(cos(a) * ring.x, ring.y, sin(a) * ring.x)
			Kit.blob(w, p + Vector3(0, 0.08, 0), Vector3(0.045, 0.07, 0.045), Kit.mat(Color("fff0cf"), 0.3, false, 1.6), 7)
			if i % 3 == 0:
				Kit.limb(w, p, c + Vector3(0, 1.0, 0), 0.006, 0.006, gold, 4)

static func _outside(w: Node3D, c: Vector3, h: float, hx: float, hz: float) -> void:
	var m := Kit.mat(CREAM)
	var tile := Kit.mat(TILE, 0.45)
	var dome := []
	for i in 13:
		var a := i / 12.0 * PI / 2.0
		dome.append(Vector2(3.0 * cos(a), 0.6 + 2.7 * sin(a)))
	dome[12] = Vector2(0, 3.3)
	Kit.put(w, Kit.lathe([Vector2(3.0, 0), Vector2(3.0, 0.6)], 28), m, c + Vector3(0, h + 0.3, 0))
	Kit.put(w, Kit.lathe(dome, 28), tile, c + Vector3(0, h + 0.3, 0))
	Kit.crescent(w, c + Vector3(0, h + 4.1, 0), 0.32, Kit.mat(GOLD, 0.3))
	for i in 21:
		Kit.box(w, Vector3(0.42, 0.5, 0.2), c + Vector3(-hx - 0.1 + i * 0.76, h + 0.55, hz + 0.3), m)
	var front := c + Vector3(0, 0, hz + 0.2)
	for x: float in [-4.8, 0.0, 4.8]:
		var wide := 3.5 if x == 0.0 else 3.1
		Kit.put(w, Kit.arch_wall(wide, 4.3, 0.16, [Vector3(0, wide - 0.6, 3.6)]), Kit.mat(Color("e4d9bf"), 0.7), front + Vector3(x, 0, 0.02))
	w.sign_board(front + Vector3(0, 4.05, 0.14), 0.0, "Masjid An-Noor", Vector2(3.0, 0.42), TILE)
	# Minaret.
	var t := c + Vector3(hx + 2.2, 0, hz - 1.2)
	Kit.box(w, Vector3(2.0, 13.0, 2.0), t + Vector3(0, 6.5, 0), m, true)
	for y: float in [3.5, 7.0]:
		Kit.box(w, Vector3(2.1, 0.14, 2.1), t + Vector3(0, y, 0), Kit.mat(GOLD, 0.4))
	Kit.box(w, Vector3(2.6, 0.3, 2.6), t + Vector3(0, 10.6, 0), tile)
	Kit.put(w, Kit.lathe([Vector2(1.1, 0), Vector2(0.8, 1.2), Vector2(0, 2.4)], 12), tile, t + Vector3(0, 13, 0))
	Kit.crescent(w, t + Vector3(0, 15.7, 0), 0.22, Kit.mat(GOLD, 0.3))
	# Shoe racks on both sides of the door.
	var wood := Kit.mat(Color("8a6748"))
	for x: float in [16.5, 21.9]:
		var r := Vector3(x, 0, -10.95)
		Kit.block(w, Vector3(1.6, 0.9, 0.36), r + Vector3(0, 0.45, 0))
		for y: float in [0.06, 0.42, 0.78]:
			Kit.box(w, Vector3(1.6, 0.04, 0.36), r + Vector3(0, y, 0), wood)
			for i in 6:
				if (i * 7 + int(y * 10) + int(x)) % 4 != 0:
					for s: float in [-0.05, 0.05]:
						Kit.blob(w, r + Vector3(-0.66 + i * 0.26 + s, y + 0.06, 0.02), Vector3(0.036, 0.045, 0.12), Kit.mat([Color("23272c"), Color("6b452b"), Color("8d9499"), Color("3d4654"), Color("a3463f")][(i + int(y * 5)) % 5]), 7)
		for s: float in [-0.8, 0.8]:
			Kit.box(w, Vector3(0.05, 0.9, 0.36), r + Vector3(s, 0.45, 0), wood)

## Taps along the west wall under a roof. The women's side is to the north, behind screens.
static func wudu_area(w: Node3D, c: Vector3) -> void:
	var tile := Kit.mat(TILE, 0.4)
	var pale := Kit.mat(Color("d8e8e4"), 0.35)
	var steel := Kit.mat(Color("c9ced2"), 0.2)
	var stone := Kit.mat(Color("c8c5bc"), 0.6)
	Kit.box(w, Vector3(0.25, 2.0, 6.9), c + Vector3(1.75, 1.0, 0), pale, true)
	Kit.box(w, Vector3(0.28, 0.12, 6.9), c + Vector3(1.75, 2.0, 0), tile)
	for i in 23:
		for y in 3:
			if (i + y) % 2 == 0:
				Kit.box(w, Vector3(0.02, 0.28, 0.28), c + Vector3(1.62, 1.2 + y * 0.28, -3.3 + i * 0.3), tile)
	Kit.box(w, Vector3(3.6, 0.12, 7.2), c + Vector3(0.2, 2.75, 0), Kit.mat(Color("bfc3c4")))
	w._flat(Vector2(3.4, 6.9), c + Vector3(0.1, 0, 0), Color("a9c3c4"), 0.03)
	# The drain, with a grating.
	Kit.box(w, Vector3(0.5, 0.02, 6.7), c + Vector3(1.2, 0.035, 0), Kit.mat(Color("3b4046"), 0.4))
	for i in 34:
		Kit.box(w, Vector3(0.5, 0.02, 0.05), c + Vector3(1.2, 0.045, -3.3 + i * 0.2), steel)
	Kit.box(w, Vector3(0.3, 0.05, 6.7), c + Vector3(1.5, 0.98, 0), stone)
	for i in 5:
		tap(w, c + Vector3(1.62, 0, -2.5 + i * 1.25), 0.0, i < 2)
	for z: float in [-3.4, 3.4]:
		Kit.limb(w, c + Vector3(-1.5, 0, z), c + Vector3(-1.5, 2.7, z), 0.06, 0.06, stone, 8)
	# Screens round the women's side.
	var wood := Kit.mat(Color("8f6440"), 0.7)
	for part: Array in [[Vector3(0.45, 1.0, -0.62), Vector3(2.6, 1.9, 0.07)], [Vector3(-1.5, 1.0, -1.35), Vector3(0.07, 1.9, 1.5)], [Vector3(0.2, 1.0, -3.42), Vector3(3.3, 1.9, 0.07)]]:
		Kit.box(w, part[1], c + part[0], wood, true)
	for x: float in [0.0, 0.4, 0.8]:
		Kit.box(w, Vector3(0.16, 0.5, 0.05), c + Vector3(x, 1.25, 3.36), Kit.mat([Color("f1eee6"), Color("d0a24a"), Color("5b8fb0")][int(x * 2.5)]))
	Kit.limb(w, c + Vector3(-0.2, 1.52, 3.36), c + Vector3(1.0, 1.52, 3.36), 0.012, 0.012, steel, 6)
	w.sign_board(c + Vector3(-1.62, 2.45, 1.4), -PI / 2, "Wudu, men", Vector2(1.7, 0.34), TILE)
	w.sign_board(c + Vector3(-1.62, 2.45, -2.0), -PI / 2, "Wudu, women", Vector2(1.7, 0.34), TILE)
	w._lamp(c + Vector3(0, 2.4, 1.5), 1.1, 5.0)
	w._lamp(c + Vector3(0, 2.4, -1.8), 1.1, 5.0)
	w._place("wudu_area", c + Vector3(-1.1, 0, 0.9), 2.6, 2.0)

## A low tap on a wall with a stool before it. `at` is on the floor by the wall. Unturned, the wall is to the east.
static func tap(w: Node3D, at: Vector3, turn := 0.0, women := false) -> Dictionary:
	var n := Node3D.new()
	w.add_child(n)
	n.position = at
	n.rotation.y = turn
	var steel := Kit.mat(Color("c9ced2"), 0.2)
	var p := Vector3(0, 0.8, 0)
	Kit.limb(n, p, p + Vector3(-0.26, 0, 0), 0.028, 0.024, steel, 8)
	Kit.limb(n, p + Vector3(-0.25, 0, 0), p + Vector3(-0.27, -0.09, 0), 0.024, 0.02, steel, 8)
	Kit.limb(n, p + Vector3(-0.12, 0, 0), p + Vector3(-0.12, 0.09, 0), 0.012, 0.012, steel, 6)
	Kit.box(n, Vector3(0.03, 0.02, 0.13), p + Vector3(-0.12, 0.1, 0), steel)
	Kit.put(n, Kit.lathe([Vector2(0.2, 0), Vector2(0.17, 0.06), Vector2(0.16, 0.26), Vector2(0.21, 0.3), Vector2(0.21, 0.35), Vector2(0, 0.35)], 14), Kit.mat(Color("c8c5bc"), 0.6), Vector3(-0.86, 0.0, 0))
	_bar_of_soap(n, Vector3(-0.12, 1.02, 0.35))
	var t := {"seat": n.transform * Vector3(-0.86, 0, 0), "yaw": PI / 2 + turn, "high": 0.35, "stream": stream(n, p + Vector3(-0.275, -0.09, 0), 0.66), "women": women}
	w.taps.append(t)
	return t

static func _bar_of_soap(w: Node3D, at: Vector3) -> void:
	Kit.blob(w, at, Vector3(0.05, 0.025, 0.035), Kit.mat(Color("e6e4cf"), 0.4), 8)

## Running water, hidden until someone turns the tap.
static func stream(w: Node3D, from: Vector3, drop: float) -> Node3D:
	var n := Node3D.new()
	n.position = from
	n.set_meta("moves", true)
	n.visible = false
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.75, 0.9, 0.95, 0.6)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	w.add_child(n)
	Kit.limb(n, Vector3.ZERO, Vector3(-0.02, -drop, 0), 0.014, 0.022, m, 8)
	Kit.put(n, Kit.lathe([Vector2(0.14, 0), Vector2(0.09, 0.02), Vector2(0, 0.015)], 14), m, Vector3(-0.02, -drop + 0.01, 0))
	var drops := CPUParticles3D.new()
	drops.amount = 22
	drops.lifetime = 0.35
	drops.position = Vector3(-0.02, -drop + 0.04, 0)
	drops.direction = Vector3.UP
	drops.spread = 60.0
	drops.initial_velocity_min = 0.5
	drops.initial_velocity_max = 1.1
	var ball := SphereMesh.new()
	ball.radius = 0.009
	ball.height = 0.018
	ball.radial_segments = 5
	ball.rings = 3
	ball.material = m
	drops.mesh = ball
	n.add_child(drops)
	return n
