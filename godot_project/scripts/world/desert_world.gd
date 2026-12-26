extends Node3D
## Builds the home quarter: dunes, house, masjid, well, stall, pen, palms and animals.
## Every interactable spot is registered in `places` by the id used in CHAPTERS.json.

const Kit := preload("res://scripts/world/kit.gd")
const Animal := preload("res://scripts/world/animal.gd")

const CLAY := Color("d8b48a")
const LIME := Color("f1e6d0")
const WOOD := Color("6b452b")
const TILE := Color("1f7a78")
const GOLD := Color("d9a441")
const RED := Color("a3263b")

var places := {}
var rng := RandomNumberGenerator.new()

func build() -> void:
	rng.seed = 7
	_dunes()
	_house(Vector3(-11, 0, -14.5))
	_masjid(Vector3(10, 0, -14))
	_minaret(Vector3(17.9, 0, -17.2))
	_fountain(Vector3(-1.2, 0, -12.5))
	_well(Vector3(13, 0, 1))
	_stall(Vector3(17.2, 0, -3.5))
	_pen(Vector3(-14, 0, 12))
	_camels()
	_palms()
	_place("bin", Vector3(-5, 0, 3), 1.7)
	_place("bench", Vector3(0, 0, -5.2), 1.7)
	_place("toy", Vector3(9.2, 0, 13.6), 1.6)

func _place(id: String, pos: Vector3, radius := 1.8, height := 2.0) -> void:
	places[id] = {"pos": pos, "radius": radius, "height": height}

func _dunes() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 4
	noise.frequency = 0.011
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	var n := 110
	var size := 420.0
	var height := func(x: float, z: float) -> float:
		var edge := smoothstep(22.0, 62.0, maxf(absf(x), absf(z)))
		var ridge := 1.0 - absf(noise.get_noise_2d(x + z * 0.35, z * 0.7))
		return -0.35 + edge * (pow(ridge, 3.0) * 15.0 + noise.get_noise_2d(z, x) * 5.0 - 2.5)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for zi in n + 1:
		for xi in n + 1:
			# Denser near the courtyard, coarser at the horizon.
			var u := (xi / float(n)) * 2.0 - 1.0
			var v := (zi / float(n)) * 2.0 - 1.0
			var x := signf(u) * pow(absf(u), 1.6) * size / 2.0
			var z := signf(v) * pow(absf(v), 1.6) * size / 2.0
			st.add_vertex(Vector3(x, height.call(x, z), z))
	for zi in n:
		for xi in n:
			var a := zi * (n + 1) + xi
			for q: int in [a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1]:
				st.add_index(q)
	st.generate_normals()
	Kit.put(self, st.commit(), Kit.sand_material())

func _lantern(pos: Vector3, power := 1.6, reach := 9.0) -> void:
	Kit.put(self, Kit.lathe([Vector2(0, 0.2), Vector2(0.09, 0.12), Vector2(0.1, -0.1), Vector2(0.05, -0.18), Vector2(0, -0.18)], 6), Kit.mat(Color("ffcf7d"), 0.5, false, 1.3), pos)
	Kit.put(self, Kit.lathe([Vector2(0, 0.34), Vector2(0.03, 0.26), Vector2(0.12, 0.13)], 6), Kit.mat(Color("5b4028")), pos)
	var l := OmniLight3D.new()
	l.position = pos + Vector3(0, -0.1, 0)
	l.light_color = Color("ffb765")
	l.omni_range = reach
	l.light_energy = 0.0
	l.set_meta("power", power)
	l.add_to_group("lantern")
	add_child(l)

func _jar(pos: Vector3, s := 1.0, color := Color("a8623d")) -> void:
	var j := Kit.put(self, Kit.lathe([Vector2(0, 0), Vector2(0.13, 0), Vector2(0.26, 0.25), Vector2(0.24, 0.45), Vector2(0.11, 0.6), Vector2(0.15, 0.68), Vector2(0.11, 0.66), Vector2(0, 0.5)], 11), Kit.mat(color), pos)
	j.scale = Vector3.ONE * s

func _rug(pos: Vector3, size: Vector2, base: Color, band: Color, accent: Color, lift := 0.015) -> void:
	Kit.box(self, Vector3(size.x, 0.02, size.y), pos + Vector3(0, lift, 0), Kit.mat(base))
	for s: float in [-1.0, 1.0]:
		Kit.box(self, Vector3(size.x * 0.94, 0.022, size.y * 0.05), pos + Vector3(0, lift + 0.002, s * size.y * 0.4), Kit.mat(band))
		Kit.box(self, Vector3(size.x * 0.04, 0.022, size.y * 0.8), pos + Vector3(s * size.x * 0.44, lift + 0.002, 0), Kit.mat(band))
	for i in 3:
		var d := Kit.box(self, Vector3(0.3, 0.022, 0.3) * minf(size.y, size.x) * 0.55, pos + Vector3((i - 1) * size.x * 0.25, lift + 0.003, 0), Kit.mat(accent))
		d.scale.y = 1.0 / maxf(minf(size.y, size.x) * 0.55, 0.01)
		d.rotation.y = PI / 4

func _house(c: Vector3) -> void:
	var clay := Kit.mat(CLAY, 0.95, true)
	var wood := Kit.mat(WOOD)
	Kit.box(self, Vector3(10, 3.4, 6.6), c + Vector3(0, 1.7, 0), clay, true)
	Kit.box(self, Vector3(4.6, 2.3, 4.6), c + Vector3(-2.4, 4.5, -0.7), clay, true)
	for s: float in [-1.0, 1.0]:
		Kit.box(self, Vector3(10.3, 0.45, 0.3), c + Vector3(0, 3.55, s * 3.2), clay)
		Kit.box(self, Vector3(0.3, 0.45, 6.6), c + Vector3(s * 5.0, 3.55, 0), clay)
	for i in 9:
		Kit.limb(self, c + Vector3(-4.4 + i * 1.1, 3.0, 3.2), c + Vector3(-4.4 + i * 1.1, 3.0, 3.75), 0.07, 0.06, wood, 6)
	# Door, framed by a pointed arch.
	Kit.put(self, Kit.arch_wall(2.1, 2.75, 0.24, [Vector3(0, 1.3, 2.3)]), Kit.mat(LIME, 0.95, true), c + Vector3(0, 0, 3.38))
	Kit.box(self, Vector3(1.3, 2.3, 0.08), c + Vector3(0, 1.15, 3.34), Kit.mat(TILE, 0.7))
	for i in 3:
		Kit.box(self, Vector3(1.24, 0.07, 0.04), c + Vector3(0, 0.5 + i * 0.65, 3.4), wood)
	Kit.blob(self, c + Vector3(0.45, 1.1, 3.42), Vector3(0.05, 0.05, 0.05), Kit.mat(GOLD, 0.4), 7)
	for x: float in [-3.3, 3.3]:
		Kit.put(self, Kit.arch_wall(1.3, 1.6, 0.16, [Vector3(0, 0.8, 1.3)]), Kit.mat(LIME, 0.95, true), c + Vector3(x, 1.0, 3.34))
		Kit.box(self, Vector3(0.8, 1.2, 0.05), c + Vector3(x, 1.62, 3.32), Kit.mat(Color("3a2418")))
		for i in 4:
			Kit.box(self, Vector3(0.035, 1.25, 0.05), c + Vector3(x - 0.3 + i * 0.2, 1.62, 3.36), wood)
			Kit.box(self, Vector3(0.8, 0.035, 0.05), c + Vector3(x, 1.2 + i * 0.27, 3.36), wood)
	# Shaded sitting area.
	var a := c + Vector3(-3.2, 0, 5.4)
	for x: float in [-1.9, 1.9]:
		Kit.limb(self, a + Vector3(x, 0, 1.4), a + Vector3(x, 2.35, 1.4), 0.07, 0.06, wood, 6)
	for i in 6:
		var strip := Kit.box(self, Vector3(0.68, 0.04, 3.55), a + Vector3(-1.72 + i * 0.688, 2.55, -0.3), Kit.mat(RED if i % 2 == 0 else LIME))
		strip.rotation.x = 0.13
	_rug(a + Vector3(0, 0, 0.3), Vector2(3.4, 2.0), RED, GOLD, TILE)
	for x: float in [-1.2, 0.0, 1.2]:
		var cushion := Kit.blob(self, a + Vector3(x, 0.17, -0.75), Vector3(0.34, 0.15, 0.24), Kit.mat(TILE if x == 0.0 else GOLD), 8)
		cushion.rotation.x = -0.25
	Kit.put(self, Kit.lathe([Vector2(0, 0.0), Vector2(0.12, 0), Vector2(0.09, 0.22), Vector2(0.42, 0.25), Vector2(0.42, 0.29), Vector2(0, 0.29)], 12), wood, a + Vector3(0, 0.03, 0.4))
	Kit.put(self, Kit.lathe([Vector2(0, 0), Vector2(0.08, 0), Vector2(0.1, 0.1), Vector2(0.05, 0.18), Vector2(0.02, 0.24), Vector2(0, 0.26)], 9), Kit.mat(GOLD, 0.35), a + Vector3(0.05, 0.32, 0.4))
	_jar(c + Vector3(1.7, 0, 3.9), 1.2)
	_jar(c + Vector3(2.3, 0, 4.0), 0.85, Color("8a4c30"))
	_jar(c + Vector3(4.6, 0, 3.8), 1.4)
	_lantern(c + Vector3(1.35, 2.35, 3.65))
	_lantern(a + Vector3(1.9, 2.1, 1.4), 1.2, 7.0)
	_rug(c + Vector3(3.6, 0, 6.0), Vector2(1.0, 1.7), TILE, LIME, GOLD)
	_place("house", c + Vector3(0, 0, 4.2), 1.7, 2.9)
	_place("home_mat", c + Vector3(3.6, 0, 6.2), 1.3)

func _masjid(c: Vector3) -> void:
	var lime := Kit.mat(LIME, 0.95, true)
	var w := 13.0
	var d := 9.0
	var h := 4.4
	Kit.box(self, Vector3(w + 0.8, 0.16, d + 0.8), c + Vector3(0, 0.02, 0), Kit.mat(Color("cdb793"), 0.9, true))
	_low_step(c, Vector2(w + 0.8, d + 0.8), 0.13)
	Kit.box(self, Vector3(w, h, 0.4), c + Vector3(0, h / 2, -d / 2), lime, true)
	for s: float in [-1.0, 1.0]:
		Kit.box(self, Vector3(0.4, h, d), c + Vector3(s * w / 2, h / 2, 0), lime, true)
	var arches := []
	for i in 5:
		arches.append(Vector3(-5.0 + i * 2.5, 1.85, 3.1))
	Kit.put(self, Kit.arch_wall(w, h, 0.45, arches), lime, c + Vector3(0, 0, d / 2), true)
	Kit.box(self, Vector3(w + 0.4, 0.3, d + 0.4), c + Vector3(0, h + 0.1, 0), lime, true)
	# Tile band and stepped crenellations.
	Kit.box(self, Vector3(w + 0.1, 0.32, 0.06), c + Vector3(0, 3.72, d / 2 + 0.24), Kit.mat(TILE, 0.45))
	for i in 26:
		var dia := Kit.box(self, Vector3(0.17, 0.17, 0.05), c + Vector3(-6.25 + i * 0.5, 3.72, d / 2 + 0.255), Kit.mat(LIME))
		dia.rotation.z = PI / 4
	for i in 14:
		var x := -6.5 + i * 1.0
		for z: float in [-d / 2, d / 2]:
			Kit.box(self, Vector3(0.6, 0.35, 0.3), c + Vector3(x, h + 0.42, z), lime)
			Kit.box(self, Vector3(0.28, 0.25, 0.3), c + Vector3(x, h + 0.7, z), lime)
	# Dome on a drum.
	Kit.put(self, Kit.lathe([Vector2(2.75, 0), Vector2(2.75, 0.9), Vector2(2.95, 0.95), Vector2(2.95, 1.1), Vector2(0, 1.1)], 24), lime, c + Vector3(0, h + 0.2, -0.3))
	var prof := []
	for i in 13:
		var k := i / 12.0
		var a := k * PI * 0.5
		prof.append(Vector2(2.8 * cos(a) * (1.0 + 0.13 * sin(k * PI)), 1.1 + 2.75 * sin(a) + 0.55 * pow(k, 7.0)))
	prof[12] = Vector2(0, prof[12].y)
	Kit.put(self, Kit.lathe(prof, 24), Kit.mat(TILE, 0.45), c + Vector3(0, h + 0.2, -0.3))
	_finial(c + Vector3(0, h + 4.45, -0.3), 1.0)
	# Prayer hall: carpet rows, mihrab, minbar, lamps. The qibla is north (-Z).
	Kit.box(self, Vector3(w - 0.6, 0.03, d - 0.7), c + Vector3(0, 0.115, 0), Kit.mat(Color("7c1f33")))
	for i in 6:
		Kit.box(self, Vector3(w - 0.6, 0.034, 0.08), c + Vector3(0, 0.117, -3.7 + i * 1.35), Kit.mat(GOLD))
		for j in 11:
			var m := Kit.box(self, Vector3(0.2, 0.034, 0.2), c + Vector3(-5.5 + j * 1.1, 0.118, -3.0 + i * 1.35), Kit.mat(Color("9a3046")))
			m.rotation.y = PI / 4
	Kit.put(self, Kit.arch_wall(2.6, 3.4, 0.3, [Vector3(0, 1.5, 2.6)]), Kit.mat(TILE, 0.45), c + Vector3(0, 0.1, -d / 2 + 0.32))
	Kit.box(self, Vector3(1.6, 2.7, 0.05), c + Vector3(0, 1.4, -d / 2 + 0.24), Kit.mat(Color("e6d3ac"), 0.9, true))
	for i in 4:
		Kit.box(self, Vector3(0.95, 0.28 * (i + 1), 0.34), c + Vector3(3.1, 0.1 + 0.14 * (i + 1), -d / 2 + 1.9 - i * 0.34), Kit.mat(WOOD))
	for s: float in [-1.0, 1.0]:
		Kit.box(self, Vector3(0.05, 0.95, d - 0.8), c + Vector3(s * (w / 2 - 0.22), 0.6, 0), Kit.mat(TILE, 0.45))
		Kit.box(self, Vector3(w / 2 - 1.5, 0.95, 0.05), c + Vector3(s * (w / 4 + 0.6), 0.6, -d / 2 + 0.23), Kit.mat(TILE, 0.45))
		Kit.box(self, Vector3(w / 2 - 1.5, 0.07, 0.07), c + Vector3(s * (w / 4 + 0.6), 1.1, -d / 2 + 0.23), Kit.mat(GOLD, 0.4))
	for x: float in [-3.6, 0.0, 3.6]:
		Kit.limb(self, c + Vector3(x, h, 0.4), c + Vector3(x, 3.35, 0.4), 0.012, 0.012, Kit.mat(Color("5b4028")), 4)
		_lantern(c + Vector3(x, 3.0, 0.4), 1.3, 8.0)
	# A constant soft light so the hall reads well by day.
	var fill := OmniLight3D.new()
	fill.position = c + Vector3(0, 2.8, 0.5)
	fill.light_color = Color("ffe2b8")
	fill.light_energy = 0.7
	fill.omni_range = 9.0
	add_child(fill)
	# Charity box by the entrance.
	var b := c + Vector3(-7.5, 0, d / 2 + 0.9)
	Kit.box(self, Vector3(0.5, 0.9, 0.4), b + Vector3(0, 0.45, 0), Kit.mat(WOOD), true)
	Kit.box(self, Vector3(0.56, 0.08, 0.46), b + Vector3(0, 0.93, 0), Kit.mat(GOLD, 0.4))
	Kit.box(self, Vector3(0.22, 0.02, 0.04), b + Vector3(0, 0.975, 0), Kit.mat(Color("20140e")))
	_place("sadaqah", b, 1.5, 1.7)
	_place("carpet", c + Vector3(0, 0.13, 0.6), 4.2, 2.3)

## Collision for a low platform with sloped edges, so characters can walk up onto it.
func _low_step(c: Vector3, size: Vector2, h: float) -> void:
	var pts := PackedVector3Array()
	for sx: float in [-0.5, 0.5]:
		for sz: float in [-0.5, 0.5]:
			pts.append(Vector3(sx * size.x, h, sz * size.y))
			pts.append(Vector3(sx * (size.x + 0.8), -0.05, sz * (size.y + 0.8)))
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	var cs := CollisionShape3D.new()
	cs.shape = shape
	var body := StaticBody3D.new()
	body.position = c
	body.add_child(cs)
	add_child(body)

func _finial(p: Vector3, s: float) -> void:
	var gold := Kit.mat(GOLD, 0.3)
	Kit.limb(self, p + Vector3(0, -0.2, 0), p + Vector3(0, 0.7 * s, 0), 0.05 * s, 0.025 * s, gold, 6)
	Kit.blob(self, p + Vector3(0, 0.2 * s, 0), Vector3.ONE * 0.14 * s, gold)
	Kit.crescent(self, p + Vector3(0, 0.98 * s, 0), 0.28 * s, gold)

func _minaret(c: Vector3) -> void:
	var lime := Kit.mat(LIME, 0.95, true)
	Kit.box(self, Vector3(2.5, 4.6, 2.5), c + Vector3(0, 2.3, 0), lime, true)
	Kit.put(self, Kit.lathe([Vector2(1.35, 4.6), Vector2(1.05, 5.1), Vector2(0.98, 9.2), Vector2(1.5, 9.7), Vector2(1.5, 9.85), Vector2(0, 9.85)], 8), lime, c)
	Kit.put(self, Kit.lathe([Vector2(1.03, 7.2), Vector2(1.06, 7.25), Vector2(1.05, 7.75), Vector2(1.02, 7.8)], 8), Kit.mat(TILE, 0.45), c)
	Kit.put(self, Kit.lathe([Vector2(1.5, 9.85), Vector2(1.5, 10.4), Vector2(1.38, 10.4), Vector2(1.38, 9.85)], 8), Kit.mat(TILE, 0.45), c)
	Kit.put(self, Kit.lathe([Vector2(0.72, 9.85), Vector2(0.68, 12.0), Vector2(0.95, 12.15), Vector2(0.95, 12.25), Vector2(0, 12.25)], 8), lime, c)
	Kit.put(self, Kit.lathe([Vector2(0.78, 12.25), Vector2(0.86, 12.6), Vector2(0.7, 13.1), Vector2(0.35, 13.55), Vector2(0, 13.95)], 16), Kit.mat(TILE, 0.45), c)
	for i in 3:
		Kit.box(self, Vector3(0.3, 0.8, 0.05), c + Vector3(0, 1.5 + i * 1.15, 1.26), Kit.mat(Color("3a2418")))
	_finial(c + Vector3(0, 13.95, 0), 0.8)
	_lantern(c + Vector3(0, 11.0, 1.1), 1.6, 8.0)

func _water(pos: Vector3, r: float) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("2f8c94")
	m.roughness = 0.06
	m.metallic = 0.2
	Kit.put(self, Kit.lathe([Vector2(r, 0), Vector2(0, 0.001)], 16), m, pos)

func _fountain(c: Vector3) -> void:
	var lime := Kit.mat(LIME, 0.95, true)
	Kit.put(self, Kit.lathe([Vector2(1.45, 0), Vector2(1.45, 0.62), Vector2(1.55, 0.66), Vector2(1.55, 0.74), Vector2(1.22, 0.74), Vector2(1.22, 0.3)], 8), lime, c, true)
	Kit.put(self, Kit.lathe([Vector2(1.47, 0.22), Vector2(1.47, 0.5)], 8), Kit.mat(TILE, 0.4), c)
	_water(c + Vector3(0, 0.55, 0), 1.25)
	Kit.put(self, Kit.lathe([Vector2(0.3, 0), Vector2(0.24, 1.3), Vector2(0.55, 1.45), Vector2(0.55, 1.55), Vector2(0, 1.55)], 8), lime, c)
	Kit.put(self, Kit.lathe([Vector2(0.45, 1.55), Vector2(0.42, 1.8), Vector2(0.22, 2.05), Vector2(0, 2.25)], 12), Kit.mat(TILE, 0.4), c)
	var stream := StandardMaterial3D.new()
	stream.albedo_color = Color(0.75, 0.93, 0.95, 0.6)
	stream.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in 4:
		var d := Vector3(sin(i * TAU / 4), 0, cos(i * TAU / 4))
		Kit.limb(self, c + d * 0.24 + Vector3(0, 1.1, 0), c + d * 0.5 + Vector3(0, 1.08, 0), 0.035, 0.03, Kit.mat(GOLD, 0.3), 6)
		Kit.limb(self, c + d * 0.5 + Vector3(0, 1.05, 0), c + d * 0.62 + Vector3(0, 0.55, 0), 0.022, 0.03, stream, 6)
		Kit.put(self, Kit.lathe([Vector2(0.2, 0), Vector2(0.22, 0.32), Vector2(0, 0.34)], 8), Kit.mat(WOOD), c + d.rotated(Vector3.UP, PI / 4) * 2.1)
	_place("fountain", c, 2.7, 2.7)

func _well(c: Vector3) -> void:
	var stone := Kit.mat(Color("b59a78"), 0.95, true)
	var wood := Kit.mat(WOOD)
	Kit.put(self, Kit.lathe([Vector2(1.0, 0), Vector2(0.95, 0.8), Vector2(1.05, 0.84), Vector2(1.05, 0.95), Vector2(0.72, 0.95), Vector2(0.72, 0.2)], 12), stone, c, true)
	_water(c + Vector3(0, 0.4, 0), 0.74)
	for s: float in [-1.0, 1.0]:
		Kit.limb(self, c + Vector3(s * 0.88, 0.8, 0), c + Vector3(s * 0.88, 2.4, 0), 0.07, 0.06, wood, 6)
	Kit.limb(self, c + Vector3(-1.05, 2.25, 0), c + Vector3(1.05, 2.25, 0), 0.08, 0.08, wood, 8)
	Kit.limb(self, c + Vector3(0, 2.2, 0.07), c + Vector3(0, 1.35, 0.07), 0.014, 0.014, Kit.mat(Color("c7a873")), 5)
	Kit.put(self, Kit.lathe([Vector2(0, 0), Vector2(0.13, 0), Vector2(0.17, 0.28), Vector2(0.14, 0.28), Vector2(0, 0.2)], 9), wood, c + Vector3(0, 1.05, 0.07))
	_place("well", c, 2.0, 2.9)

func _stall(c: Vector3) -> void:
	var wood := Kit.mat(WOOD)
	Kit.box(self, Vector3(1.1, 0.9, 3.6), c + Vector3(-0.4, 0.45, 0), wood, true)
	for x: float in [-0.95, 0.9]:
		for z: float in [-1.8, 1.8]:
			Kit.limb(self, c + Vector3(x, 0, z), c + Vector3(x, 2.5 if x < 0 else 2.9, z), 0.06, 0.05, wood, 6)
	for i in 7:
		var strip := Kit.box(self, Vector3(2.5, 0.04, 0.56), c + Vector3(-0.15, 2.74, -1.68 + i * 0.56), Kit.mat(GOLD if i % 2 == 0 else LIME))
		strip.rotation.z = 0.2
	var goods := [Color("5a2a18"), Color("c8772d"), Color("d8b13f"), Color("8f2f24"), Color("8c9a45")]
	for i in 5:
		var p := c + Vector3(-0.45, 0.9, -1.4 + i * 0.7)
		Kit.put(self, Kit.lathe([Vector2(0, 0), Vector2(0.2, 0), Vector2(0.29, 0.16), Vector2(0.25, 0.16)], 10), Kit.mat(Color("b8894f")), p)
		for j in 12:
			var a := j * 2.4
			var r := 0.19 * sqrt(j / 12.0)
			Kit.blob(self, p + Vector3(cos(a) * r, 0.2 + (0.19 - r) * 0.45, sin(a) * r), Vector3(0.055, 0.045, 0.07), Kit.mat(goods[i], 0.6), 6)
	for i in 3:
		Kit.blob(self, c + Vector3(-1.4, 0.3, -1.3 + i * 0.62), Vector3(0.26, 0.33, 0.24), Kit.mat(Color("cdb084")), 8, 0.05)
	_lantern(c + Vector3(-1.0, 2.25, 0), 1.3, 7.0)
	_place("stall", c + Vector3(-1.6, 0, 0), 1.8, 2.4)

func _pen(c: Vector3) -> void:
	var wood := Kit.mat(Color("7d5636"))
	var hx := 4.4
	var hz := 4.4
	var corners := [Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz), Vector3(hx, 0, hz), Vector3(-hx, 0, hz)]
	for i in 4:
		var a: Vector3 = c + corners[i]
		var b: Vector3 = c + corners[(i + 1) % 4]
		for j in 6:
			var p := a.lerp(b, j / 6.0)
			Kit.limb(self, p, p + Vector3(rng.randf_range(-0.04, 0.04), 1.05, 0), 0.07, 0.055, wood, 6)
		for y: float in [0.4, 0.8]:
			Kit.limb(self, a + Vector3(0, y, 0), b + Vector3(0, y + 0.05, 0), 0.045, 0.04, wood, 6)
		var along := (b - a).abs()
		Kit.block(self, Vector3(maxf(along.x, 0.15), 1.4, maxf(along.z, 0.15)), (a + b) / 2 + Vector3(0, 0.7, 0))
	Kit.box(self, Vector3(0.7, 0.4, 2.2), c + Vector3(hx - 0.55, 0.25, 0), Kit.mat(WOOD))
	Kit.box(self, Vector3(0.55, 0.06, 2.05), c + Vector3(hx - 0.55, 0.44, 0), Kit.mat(Color("d8b13f")))
	for i in 4:
		var hay := Kit.blob(self, c + Vector3(hx + 1.2 + rng.randf() * 0.5, 0.25, 3.0 + rng.randf() * 1.2), Vector3(0.6, 0.45, 0.6), Kit.mat(Color("d9b14a")), 8, 0.12)
		hay.rotation.y = rng.randf() * TAU
	for i in 7:
		var animal := Animal.new()
		animal.kind = "sheep" if i < 4 else "goat"
		animal.roam = 1.0
		animal.position = c + Vector3([-2.6, 0.0, 1.6, -1.2, -2.6, 0.6, 2.0][i], 0, [-2.6, -1.4, -2.8, 0.8, 2.8, 2.9, 1.2][i])
		add_child(animal)
	_place("trough", c + Vector3(hx + 0.6, 0, 0), 1.7, 1.8)
	_place("hay", c + Vector3(hx + 1.5, 0, 3.6), 1.7, 1.7)

func _camels() -> void:
	for p: Vector3 in [Vector3(14.2, 0, 11.5), Vector3(16.4, 0, 15.4)]:
		var camel := Animal.new()
		camel.kind = "camel"
		camel.roam = 0.9
		camel.position = p
		add_child(camel)
	Kit.box(self, Vector3(1.8, 0.45, 0.7), Vector3(11.4, 0.22, 10.2), Kit.mat(Color("b59a78"), 0.95, true), true)
	Kit.box(self, Vector3(1.55, 0.02, 0.48), Vector3(11.4, 0.45, 10.2), Kit.mat(Color("2f8c94"), 0.06))
	_place("camel", Vector3(11.6, 0, 11.2), 2.0, 1.8)

func _frond_mesh() -> ArrayMesh:
	var t := PackedVector3Array()
	var n := 13
	var spine := func(k: float) -> Vector3: return Vector3(0, 0.75 * k - 1.95 * k * k, 2.7 * k)
	for i in n:
		var k := i / float(n)
		var a: Vector3 = spine.call(k)
		var b: Vector3 = spine.call(k + 1.0 / n)
		t.append_array([a + Vector3(-0.03, 0, 0), b, a + Vector3(0.03, 0, 0)])
		var l := 0.62 * sin(PI * clampf(k * 0.86 + 0.14, 0.0, 1.0)) + 0.08
		for s: float in [-1.0, 1.0]:
			t.append_array([a, b, a + Vector3(s * l, -0.32 * l, 0.42 * l)])
	return Kit.faceted(t)

func _palms() -> void:
	var fronds := _frond_mesh()
	var spots := [Vector3(-17.8, 0, -8.5), Vector3(-4.4, 0, -17.6), Vector3(2.0, 0, -17.8), Vector3(18.2, 0, 4.5), Vector3(11.0, 0, 16.6),
		Vector3(17.9, 0, 18.0), Vector3(-6.0, 0, 18.0), Vector3(3.4, 0, 17.6), Vector3(-18.0, 0, 3.5),
		Vector3(-28, 0, -20), Vector3(-31, 0, -14), Vector3(29, 0, -9), Vector3(33, 0, 3), Vector3(6, 0, -31), Vector3(-12, 0, -33), Vector3(-30, 0, 16), Vector3(26, 0, 27)]
	for p: Vector3 in spots:
		var h := rng.randf_range(4.2, 6.6)
		var lean := Vector3(rng.randf_range(-0.9, 0.9), 0, rng.randf_range(-0.9, 0.9))
		var at := func(k: float) -> Vector3: return p + lean * k * k + Vector3(0, h * k, 0)
		for i in 9:
			Kit.limb(self, at.call(i / 9.0), at.call((i + 1) / 9.0), 0.2 - i * 0.008, 0.155 - i * 0.007, Kit.mat(Color("8a6642") if i % 2 == 0 else Color("77553a")), 8)
		if absf(p.x) < 20 and absf(p.z) < 20:
			Kit.block(self, Vector3(0.4, 3, 0.4), p + Vector3(0, 1.5, 0))
		var crown: Vector3 = at.call(1.0)
		for i in 15:
			var f := Kit.put(self, fronds, Kit.mat(Color("5f7f35") if i % 3 else Color("7b9440"), 0.8), crown)
			f.rotation = Vector3(-0.55 if i % 2 else 0.12, i * TAU / 15.0 * 2.0 + rng.randf() * 0.2, 0)
			f.scale = Vector3.ONE * rng.randf_range(0.85, 1.1)
		for i in 4:
			var d := Vector3(cos(i * 1.6), 0, sin(i * 1.6)) * 0.28
			Kit.blob(self, crown + d + Vector3(0, -0.35, 0), Vector3(0.12, 0.26, 0.12), Kit.mat(Color("8c4a1f")), 7, 0.15)
