extends RefCounted
## The rest of the open city: Old Quarter, Grand Bazaar, New Town, Downtown, the works, the western
## gardens, and over the river the docks, farms, hills and the forest camp.

const Kit := preload("res://scripts/world/kit.gd")
const Fitted := preload("res://scripts/world/fitted.gd")
const Loose := preload("res://scripts/world/loose.gd")
const Skyline := preload("res://scripts/world/skyline.gd")
const Streets := preload("res://scripts/world/streets.gd")
const Districts := preload("res://scripts/world/districts.gd")
const Rooms := preload("res://scripts/world/rooms.gd")
const Railway := preload("res://scripts/world/railway.gd")
const Airport := preload("res://scripts/world/airport.gd")
const House := preload("res://scripts/world/house.gd")
const FAMILIES := ["Haddad", "Rahman", "Karimi", "Osman", "Yilmaz", "Siddiqui", "Farouk", "Mansour", "Bakri", "Nasser", "Chowdhury", "Aziz", "Sow", "Hakim", "Idrisi", "Malik", "Demir"]

const NAMES := {"Airport": Vector2(-268, 200), "Old Quarter": Vector2(-148, -190), "Grand Bazaar": Vector2(-44, -200), "New Town": Vector2(44, -200), "Downtown": Vector2(148, -178), "City Hall": Vector2(178, -118), "The Works": Vector2(148, 30), "West Gardens": Vector2(-148, 0), "Docks": Vector2(148, 176),
	"Hill Farm": Vector2(-120, 176), "The Hills": Vector2(0, 285), "Mill Lake": Vector2(-150, 288), "Forest Camp": Vector2(150, 288)}
const LAKE := Rect2(-182, 262, 62, 44)
const FIELD := Color("8a9a4e")
const MEADOW := Color("7d9a52")
const HILLS := [[0.0, 288.0, 17.0, 27.0], [-46.0, 280.0, 9.0, 20.0], [42.0, 300.0, 10.0, 21.0], [14.0, 262.0, 5.0, 14.0]]

const BAZAAR := ["dates", "spices", "soap", "bowl", "figs", "lentils", "candles", "teapot", "garlic", "sweets", "slippers", "mug", "pomegranate", "lantern"]  # On the open stalls of the hall.

static func build(w: Node3D) -> void:
	var done := 0
	for part: Callable in [_country_ground, _old_quarter, _bazaar, _new_town, _downtown, _works, _west, _docks, _farms, _hills, _camp, Airport.build, load("res://scripts/world/bridges.gd").build]:
		var before := w.get_child_count()
		part.call(w)
		w.merge_since(before)
		done += 1
		w.Loading.step(0.20 + 0.022 * done, "Building the old quarter and the harbour")
	Railway.build(w)
	for id: String in ["old_masjid", "west_masjid", "seamen"]:
		w._place("mat_" + id, w.rooms_mid[id], 2.6, 1.8)

# --- Old Quarter -------------------------------------------------------------

static func _old_quarter(w: Node3D) -> void:
	w._flat(Vector2(108, 108), Vector3(-148, 0, -148), Color("b59c7c"), 0.01, Kit.ground_mat(Color("b59c7c"), 0.35))
	var tones := ["d8c09a", "cfae84", "e0cda8", "c9a27a", "dcc7a4", "bfa07c"]
	var rooms := {Vector2i(2, 3): [3, {"id": "old_masjid", "name": "Masjid al-Atiq", "kind": "masjid", "color": "e6dcc4", "sign": "1f7a78", "keeper": "elder", "who": "keeper of the masjid", "hours": [4, 22]}],
		Vector2i(5, 3): [1, {"id": "coffee", "name": "Old Gate Coffee House", "kind": "cafe", "color": "c9a27a", "sign": "7a4a2a", "keeper": "trader", "who": "coffee maker", "hours": [6, 23]}],
		Vector2i(3, 5): [0, {"id": "binder", "name": "Books and Bindings", "kind": "books", "color": "d8c09a", "sign": "5a3a28", "keeper": "elder", "who": "bookbinder"}],
		Vector2i(4, 2): [2, {"id": "herbs", "name": "Herbs and Honey", "kind": "shop", "color": "dcc7a4", "sign": "6f7a3c", "keeper": "grandmother", "who": "herbalist"}]}
	var heights := [4.4, 6.6, 5.2, 7.4]
	for i in 8:
		for k in 8:
			var c := Vector3(-193.5 + i * 13.0, 0, -193.5 + k * 13.0)
			if (i == 3 or i == 4) and (k == 3 or k == 4):
				continue
			var key := Vector2i(i, k)
			if rooms.has(key):
				Rooms.build(w, c, 10.0, 10.0, (rooms[key][0] as int + 2) % 4 if key.x in [2, 5] else rooms[key][0], rooms[key][1])
				continue
			if key in [Vector2i(1, 1), Vector2i(4, 5), Vector2i(6, 2), Vector2i(1, 4), Vector2i(6, 4)]:
				_home(w, "old_%d_%d" % [i, k], c, 10.0, 10.0, 0 if (i + k) % 2 == 0 else 2, {"color": tones[(i * 5 + k * 3) % 6], "floors": 0.0 if i == 1 else 1.0})
				continue
			# The sixth row is one long run of roofs, joined by planks.
			var h: float = 4.4 if k == 6 else heights[(i * 3 + k * 5) % 4]
			var tone := Color(tones[(i * 5 + k * 3) % 6])
			if k == 6:
				w._block(c, Vector3(10, h, 10), tone)
				for s: float in [-1.0, 1.0]:
					Kit.box(w, Vector3(10.2, 0.4, 0.2), c + Vector3(0, h + 0.2, s * 5.0), Kit.mat(tone.darkened(0.1)))
			else:
				w._mass(c, Vector3(10, h + (3.1 if (i + k * 2) % 5 == 0 else 0.0), 10), tone, "old", true, 3.4)
			if k == 6 and i < 7:
				for z: float in [-0.35, 0.35]:
					Kit.box(w, Vector3(3.6, 0.1, 0.6), c + Vector3(6.5, h + 0.02, z), Kit.mat(Color("8a6748")), true)
			var side: float = 1.0 if (i + k) % 2 == 0 else -1.0
			Districts._door(w, c + Vector3(1.5, 0, side * 5.02), 0.0 if side > 0.0 else PI, Color(["6f4d34", "1f7a78", "7c2f3d", "3f6f8c"][(i + k * 3) % 4]))
			if (i * 7 + k * 3) % 5 == 0:
				Kit.limb(w, c + Vector3(-3, h - 0.3, side * 5.4), c + Vector3(3, h - 0.5, side * 5.4), 0.02, 0.02, Kit.mat(Color("6f4d34")), 4)
				for q in 5:
					Kit.box(w, Vector3(0.55, 0.7, 0.02), c + Vector3(-2.4 + q * 1.2, h - 0.75, side * 5.4), Kit.leaf([Color("f1eee6"), Color("c2706a"), Color("5b8fb0")][q % 3], h - 0.4))
	# Arches over the main lane.
	for z: float in [-187.0, -174.0, -122.0, -109.0]:
		Kit.put(w, Kit.arch_wall(6.0, 4.2, 0.8, [Vector3(0, 2.6, 3.1)]), Kit.mat(Color("cfae84")), Vector3(-148, 0, z))
	# The square with its fountain.
	var c := Vector3(-148, 0, -148)
	_fountain(w, c, 3.2)
	for a in 4:
		w._bench(c + Vector3(7.5, 0, 0).rotated(Vector3.UP, a * PI / 2 + PI / 4), a * PI / 2 + PI / 4 - PI / 2)
	for p: Vector3 in [Vector3(-9, 0, -9), Vector3(9, 0, 9), Vector3(-9, 0, 9), Vector3(9, 0, -9)]:
		w._tree(c + p, 3.6)
	# Minaret and dome of the old masjid.
	var m := Vector3(-167.5, 0, -154.5)
	Kit.put(w, Kit.lathe([Vector2(4.2, 0), Vector2(4.0, 1.4), Vector2(3.0, 2.9), Vector2(1.4, 3.9), Vector2(0, 4.4)], 20), Kit.mat(Color("5f8f8a")), m + Vector3(0, 3.6, 0))
	Kit.put(w, Kit.lathe([Vector2(1.3, 0), Vector2(1.2, 13), Vector2(1.8, 13.4), Vector2(1.8, 14.2), Vector2(0.9, 14.4), Vector2(0.9, 17), Vector2(1.1, 17.2), Vector2(0, 20)], 14), Kit.mat(Color("e6dcc4")), m + Vector3(-6.4, 0, 4.4))
	Kit.block(w, Vector3(2.4, 14, 2.4), m + Vector3(-6.4, 7, 4.4))
	w.ladders.append({"foot": Vector3(-199.45, 0, -115.5), "top": 4.4, "out": Vector3(1, 0, 0)})
	w._lamp(c + Vector3(0, 4, 0), 1.8, 16.0)
	for z: float in [-180.0, -116.0]:
		w._lamp(Vector3(-148, 3.6, z), 1.6, 12.0)
	Streets.StreetGround.alleys(w)

static func _fountain(w: Node3D, c: Vector3, r: float) -> void:
	w.pools.append([c, r])  # One can wash and drink at its rim: taps.gd.
	Kit.put(w, Kit.lathe([Vector2(r, 0), Vector2(r, 0.5), Vector2(r - 0.35, 0.5), Vector2(r - 0.4, 0.2)], 16), Kit.mat(Color("cfc5b2")), c, true)
	Kit.put(w, Kit.lathe([Vector2(r - 0.36, 0.36), Vector2(0, 0.36)], 16), Kit.water_mat(Vector2(0.2, 0.1), 0.01), c).set_meta("keep", true)
	Kit.put(w, Kit.lathe([Vector2(0.4, 0), Vector2(0.25, 1.3), Vector2(1.0, 1.6), Vector2(0.9, 1.7), Vector2(0, 1.6)], 14), Kit.mat(Color("cfc5b2")), c, true)
	var p := CPUParticles3D.new()
	p.amount = 40
	p.lifetime = 1.0
	p.position = c + Vector3(0, 1.75, 0)
	p.direction = Vector3.UP
	p.spread = 16.0
	p.initial_velocity_min = 2.6
	p.initial_velocity_max = 3.4
	var drop := SphereMesh.new()
	drop.radius = 0.035
	drop.height = 0.09
	drop.radial_segments = 5
	drop.rings = 3
	drop.material = Kit.mat(Color("cfe8f0"), 0.1)
	p.mesh = drop
	Kit.fade_far(p, 90.0, 15.0)
	w.add_child(p)

# --- Grand Bazaar ------------------------------------------------------------

static func _bazaar(w: Node3D) -> void:
	w._flat(Vector2(76, 108), Vector3(-44, 0, -148), Color("c2a27e"), 0.01, Kit.ground_mat(Color("c2a27e"), 0.45))
	var goods := [Color("c23b2e"), Color("e08a2e"), Color("d9a441"), Color("6f9a45"), Color("8a5a80"), Color("e6dcc0"), Color("3f6f8c")]
	var signs := ["Lamps", "Copper", "Slippers", "Silk", "Baskets", "Nuts", "Soap", "Knives", "Tiles", "Rugs"]
	var rooms := {1: {"id": "gold", "name": "Yaqut Jewellers", "kind": "shop", "color": "d8c09a", "sign": "c98a2e", "keeper": "trader", "who": "jeweller"}, 2: {"id": "carpets", "name": "Carpets of the East", "kind": "store", "color": "cfae84", "sign": "7c2f3d", "keeper": "trader", "who": "carpet seller"},
		5: {"id": "sweets", "name": "Sweets of Abu Zayd", "kind": "cafe", "color": "e0cda8", "sign": "b5552e", "keeper": "trader", "who": "sweet maker"}, 8: {"id": "antiques", "name": "Old and Rare", "kind": "shop", "color": "c9a27a", "sign": "5a3a28", "keeper": "elder", "who": "antique seller"},
		0: {"id": "lamps", "name": "Lamps of Noor", "kind": "shop", "color": "d8c09a", "sign": "8a5a3c", "keeper": "man", "who": "lamp maker"}, 4: {"id": "copper", "name": "Copper Alley", "kind": "store", "color": "cfae84", "sign": "9c4a36", "keeper": "elder", "who": "coppersmith"},
		7: {"id": "nuts", "name": "Nuts and Spices", "kind": "shop", "color": "e0cda8", "sign": "6f7a3c", "keeper": "trader", "who": "spice seller"}, 9: {"id": "toys", "name": "The Kite Room", "kind": "shop", "color": "dcc7a4", "sign": "3d86b3", "keeper": "woman", "who": "toy maker"},
		13: {"id": "soap", "name": "Soap and Roses", "kind": "shop", "color": "d8c09a", "sign": "8a5a80", "keeper": "sister", "who": "soap maker"}, 11: {"id": "cloth_hall", "name": "Cloth Hall", "kind": "store", "color": "dcc7a4", "sign": "3f6f8c", "keeper": "woman", "who": "cloth merchant"}, 3: {"id": "silk", "name": "Silk and Thread", "kind": "tailor", "color": "d8c09a", "sign": "7c2f3d", "keeper": "grandmother", "who": "silk seller", "sells": ["cloth", "scarf"]}, 6: {"id": "baskets", "name": "Baskets and Mats", "kind": "shop", "color": "d8c09a", "sign": "a8743f", "keeper": "elder", "who": "basket weaver", "sells": ["basket", "carpet"]},
		10: {"id": "blades", "name": "Knives and Tools", "kind": "shop", "color": "cfae84", "sign": "4b5157", "keeper": "man", "who": "tool maker", "sells": ["pan", "spade", "toolbox", "pots"]}, 12: {"id": "slippers", "name": "Slippers", "kind": "shoes", "color": "d8c09a", "sign": "c98a2e", "keeper": "trader", "who": "slipper maker", "sells": ["slippers", "leather"]},
		15: {"id": "tiles", "name": "Tiles and Plates", "kind": "shop", "color": "e0cda8", "sign": "2f7d6b", "keeper": "sister", "who": "potter", "sells": ["plates", "pots"]}, 14: {"id": "barber", "name": "Barber Salim", "kind": "barber", "color": "e0cda8", "sign": "3f6f8c", "keeper": "man", "who": "barber"}}
	var n := 0
	for k in 8:
		for s: float in [-1.0, 1.0]:
			var c := Vector3(-44 + s * 9.0, 0, -192.0 + k * 11.6 + (4.0 if k > 3 else 0.0))
			if rooms.has(n):
				Rooms.build(w, c, 10.6, 9.6, 3 if s > 0.0 else 1, rooms[n])
			else:
				w._mass(c, Vector3(9.6, 5.0, 11.0), Color(["d8c09a", "cfae84", "e0cda8"][n % 3]), "bazaar")
				Districts._shopfront(w, c + Vector3(-s * 4.82, 0, 0), -s * PI / 2.0, 8.0, signs[n % signs.size()], goods[n % goods.size()])
			n += 1
	# Cloth over the covered street, held by arches.
	for k in 14:
		var z := -196.0 + k * 7.3
		Kit.limb(w, Vector3(-48.2, 5.2, z), Vector3(-39.8, 5.2, z), 0.05, 0.05, Kit.mat(Color("6f4d34")), 5)
		if k < 13:
			for q in 3:
				var strip := Kit.box(w, Vector3(8.4, 0.03, 2.0), Vector3(-44, 5.15 - 0.1 * (q % 2), z + 1.3 + q * 2.35), Kit.leaf([Color("c2706a"), Color("e9dcc6"), Color("d9a441")][(k + q) % 3], 5.6))
				strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if k % 2 == 0:
			Kit.blob(w, Vector3(-44, 4.5, z), Vector3(0.22, 0.3, 0.22), Kit.night_mat("market_lamp", Color("f0dca8"), Color("ffc56a"), 2.4), 8)
			if k % 4 == 0:
				w._lamp(Vector3(-44, 4.2, z), 1.8, 12.0)
	for z: float in [-200.5, -96.5]:
		Kit.put(w, Kit.arch_wall(9.6, 6.6, 1.2, [Vector3(0, 5.0, 5.0)]), Kit.mat(Color("e0cda8")), Vector3(-44, 0, z))
		w.sign_board(Vector3(-44, 5.9, z + (0.66 if z > -150.0 else -0.66)), 0.0 if z > -150.0 else PI, "Grand Bazaar", Vector2(4.4, 0.7), Color("7c2f3d"))
	# Open stalls on both sides of the hall.
	for k in 7:
		for s: float in [-1.0, 1.0]:
			var p := Vector3(-44 + s * 22.0, 0, -190.0 + k * 14.0)
			Districts._stall(w, p, s * PI / 2.0, goods[(k * 2 + int(s) + 1) % goods.size()], [BAZAAR[(k * 2 + int(s) + 1) % 14], BAZAAR[(k * 2 + int(s) + 5) % 14], BAZAAR[(k * 2 + int(s) + 10) % 14]])
			w.keepers.append({"id": "stall_%d_%d" % [k, int(s)], "type": "trader", "pos": [p.x + s * 1.1, 0.01, p.z], "yaw": -90.0 * s, "from": 8, "to": 20, "title": "trader"} if k % 3 == 0 else {})
	for s: float in [-1.0, 1.0]:
		for k in 4:
			Skyline.building(w, Vector3(-44 + s * 31.5, 0, -186 + k * 25.0), Vector3(9, 8.0 + 2.0 * (k % 2), 20), Color(["cfae84", "d8c09a", "c9a27a", "dcc7a4"][k]))
	Rooms.venue(w, "auction", "Auction yard", Vector3(-30, 0, -110), Vector3(-30, 0, -108), {"who": "auctioneer", "hours": [9, 13], "kind": "yard"})

# --- New Town ----------------------------------------------------------------

static func _new_town(w: Node3D) -> void:
	Rooms.build(w, Vector3(19.7, 0, -186), 20, 18, 0, {"id": "college", "name": "City College", "kind": "class", "color": "d9c9a5", "sign": "7c2f3d", "floors": 3, "keeper": "woman", "who": "teacher", "hours": [8, 18]})
	_lawn(w, Vector3(19.7, 0, -166), Vector2(23, 14), 3)
	Rooms.build(w, Vector3(63.7, 0, -186), 26, 18, 0, {"id": "sports_hall", "name": "Sports Hall", "kind": "hall", "color": "c4ccd0", "sign": "3f6f8c", "keeper": "man", "who": "coach", "hours": [6, 22]})
	w._flat(Vector2(32, 16), Vector3(63.7, 0, -165), Color("b5653f"), 0.03)
	for i in 5:
		w._flat(Vector2(32, 0.1), Vector3(63.7, 0, -171.0 + i * 3.0), Streets.PAINT, 0.036)
	Rooms.build(w, Vector3(19.7, 0, -118), 23, 16, 0, {"id": "hospital", "name": "City Hospital", "kind": "ward", "beds": 6, "floor": "c9d3d0", "color": "e6e9e8", "sign": "2f8f86", "floors": 6, "keeper": "sister", "who": "ward sister", "hours": [0, 24]})
	Kit.crescent(w, Vector3(14.6, 6.2, -109.8), 0.5, Kit.mat(Color("c23b2e")))
	for b: Array in [[Vector3(54, 0, -130), Vector3(13, 18, 14), "cbb39a"], [Vector3(73, 0, -130), Vector3(13, 21, 14), "bcc3c6"], [Vector3(54, 0, -105), Vector3(13, 15, 14), "d3c7b4"], [Vector3(73, 0, -105), Vector3(13, 24, 14), "c4ccd0"]]:
		if b[0].z < -120.0:
			_home(w, "flat_%d" % int(b[0].x), b[0], 13.0, 14.0, 0, {"color": b[2], "floors": 5.4})
			continue
		Skyline.building(w, b[0], b[1], Color(b[2]))
		Districts._door(w, b[0] + Vector3(0, 0, 7.02), 0.0)
	_lawn(w, Vector3(63.7, 0, -117.5), Vector2(30, 7), 3)

static func _lawn(w: Node3D, c: Vector3, size: Vector2, trees: int) -> void:
	w._flat(size, c, Color("6f9150"), 0.02)
	for i in trees:
		w._tree(c + Vector3(-size.x / 2.0 + size.x * (i + 0.5) / trees, 0, size.y * 0.25 * (1.0 if i % 2 == 0 else -1.0)), w.rng.randf_range(2.8, 4.0))
	w._bench(c, 0.0)

# --- Downtown ----------------------------------------------------------------

static func _tower(w: Node3D, c: Vector3, size: Vector3, tone: String) -> void:
	w._mass(c, size, Color(tone), "tower", true, 4.1)
	Kit.box(w, Vector3(size.x + 0.6, 4.0, size.z + 0.6), c + Vector3(0, 2.0, 0), Kit.mat(Color("b9bdbc")))
	# The lobby: glass all round, and the front door in it.
	var a := size.x / 2.0 + 0.3
	var b := size.z / 2.0 + 0.3
	for wall: Array in [[Vector3(-a, 0, b), Vector3(a, 0, b), Vector3.BACK], [Vector3(-a, 0, -b), Vector3(a, 0, -b), Vector3.FORWARD], [Vector3(a, 0, -b), Vector3(a, 0, b), Vector3.RIGHT], [Vector3(-a, 0, -b), Vector3(-a, 0, b), Vector3.LEFT]]:
		w.clad.append([c + wall[0], c + wall[1], wall[2], 4.0, Color("b9bdbc"), "glass"])
	Kit.box(w, Vector3(size.x + 0.9, 0.3, size.z + 0.9), c + Vector3(0, 4.1, 0), Kit.mat(Color("d9dbdb"), 0.5))

static func _downtown(w: Node3D) -> void:
	for t: Array in [[106, -190, 16, 44, 16, "9fb0ba"], [130, -190, 15, 30, 16, "c4ccd0"], [106, -166, 16, 26, 15, "b8a994"], [166, -190, 16, 36, 16, "aab6bd"], [190, -190, 15, 50, 16, "8fa3b0"], [190, -166, 15, 28, 15, "c9c2b4"],
		[106, -106, 16, 34, 15, "b0bcc2"], [130, -106, 15, 22, 15, "cbb39a"], [190, -106, 14, 32, 15, "9fb0ba"], [132, -63, 13, 40, 26, "8fa3b0"], [192, -63, 13, 30, 28, "b8c4ca"], [106, -19.7, 17, 20, 20, "c4ccd0"], [192, -19.7, 14, 36, 20, "a4b2ba"]]:
		_tower(w, Vector3(t[0], 0, t[1]), Vector3(t[2], t[3], t[4]), t[5])
	Rooms.build(w, Vector3(130, 0, -165), 15, 13, 0, {"id": "paper", "name": "The Daily Scale", "kind": "office", "color": "d9dbd6", "sign": "33506e", "floors": 3, "keeper": "woman", "who": "editor", "hours": [7, 22]})
	Rooms.build(w, Vector3(167, 0, -165), 16, 13, 0, {"id": "police", "name": "Police Station", "kind": "station", "color": "cfd3d6", "sign": "2f4f7f", "floors": 2, "keeper": "man", "who": "duty officer", "hours": [0, 24]})
	Rooms.build(w, Vector3(166, 0, -106), 22, 15, 2, {"id": "hall", "name": "City Hall", "kind": "office", "color": "e6dcc4", "sign": "5a3a28", "sign_at": Vector2(2.42, 5.45), "floors": 3, "keeper": "elder", "who": "clerk", "hours": [8, 16]})
	# A porch: columns with feet and heads carry a beam, and the name stands on the beam.
	var marble := Kit.mat(Color("efe8da"), 0.6)
	for i in 6:
		Kit.put(w, Kit.lathe([Vector2(0.44, 0), Vector2(0.44, 0.16), Vector2(0.37, 0.2), Vector2(0.39, 0.28), Vector2(0.31, 0.36), Vector2(0.30, 2.2), Vector2(0.255, 4.4), Vector2(0.29, 4.46), Vector2(0.27, 4.54), Vector2(0.40, 4.74), Vector2(0.42, 4.9), Vector2(0, 4.9)], 24), marble, Vector3(157.0 + i * 3.6, 0, -115.4))
		Kit.block(w, Vector3(0.55, 4.9, 0.55), Vector3(157.0 + i * 3.6, 2.45, -115.4))
	Kit.box(w, Vector3(19.4, 0.95, 0.75), Vector3(166, 5.38, -115.4), marble)
	Kit.box(w, Vector3(19.8, 0.14, 2.6), Vector3(166, 5.92, -114.6), marble)
	Kit.box(w, Vector3(20.1, 0.12, 2.9), Vector3(166, 6.05, -114.6), marble)
	Rooms.build(w, Vector3(107, 0, -57), 18, 14, 0, {"id": "bank", "name": "Harbour Bank", "kind": "office", "color": "c9ced2", "sign": "1f4a3c", "floors": 5, "keeper": "man", "who": "bank clerk", "hours": [8, 16]})
	Rooms.build(w, Vector3(167, 0, -57), 22, 14, 0, {"id": "mall", "name": "City Stores", "kind": "shop", "color": "d6c6b0", "sign": "b5552e", "floors": 2, "keeper": "woman", "who": "saleswoman", "hours": [9, 22]})
	Rooms.build(w, Vector3(130, 0, -19.7), 15, 14, 0, {"id": "trust_office", "name": "Amanah House", "kind": "office", "color": "dcd6c4", "sign": "2f7d6b", "floors": 2, "keeper": "thobe", "who": "adviser", "hours": [8, 17]})
	Rooms.build(w, Vector3(167, 0, -19.7), 20, 14, 0, {"id": "dealer", "name": "Rafiq Motors", "kind": "garage", "color": "e6e9e8", "sign": "c23b2e", "keeper": "man", "who": "car dealer", "hours": [8, 20]})
	# The plaza.
	w._flat(Vector2(42, 26), Vector3(118, 0, -131), Color("c9a184"), 0.02, Kit.ground_mat(Color("c9a184"), 0.5))
	_fountain(w, Vector3(118, 0, -131), 4.0)
	for x: float in [102.0, 110.0, 126.0, 134.0]:
		w._tree(Vector3(x, 0, -140), 3.4, "palm")
		w._bench(Vector3(x + 2.0, 0, -122), PI)
	_lawn(w, Vector3(178, 0, -132), Vector2(42, 20), 5)
	Rooms.build(w, Vector3(102, 0, -80), 9.0, 8.0, 0, {"id": "kitchen", "name": "Layla's Kitchen", "kind": "cafe", "color": "e0cda8", "sign": "7c2f3d", "keeper": "sister", "who": "cook", "hours": [7, 23]})
	for p: Array in [["car", 154, -38.0, "7a2f34"], ["car", 160, -38.0, "c9ccd0"], ["van", 166, -38.0, "e9e6de"]]:
		Streets.parked(w, p[0], Vector3(p[1], 0, float(p[2]) + 7.6), PI, Color(p[3]))

# --- The Works ---------------------------------------------------------------

static func _works(w: Node3D) -> void:
	for c: Vector3 in [Vector3(118, 0, 19.7), Vector3(178, 0, 19.7), Vector3(118, 0, 63.7), Vector3(178, 0, 63.7)]:
		w._flat(Vector2(44, 24 if c.z < 40.0 else 33), c, Color("6a6d71"), 0.02, Kit.ground_mat(Color("6a6d71")))
	Rooms.build(w, Vector3(106, 0, 22), 16, 13, 2, {"id": "garage", "name": "Idris Repairs", "kind": "garage", "color": "b8bcb8", "sign": "3f6f8c", "keeper": "worker", "who": "mechanic", "hours": [7, 21]})
	Rooms.build(w, Vector3(130, 0, 22), 15, 12, 2, {"id": "courier", "name": "Swift Couriers", "kind": "store", "color": "cfc3b0", "sign": "d9772f", "keeper": "worker", "who": "dispatcher", "hours": [6, 22]})
	Rooms.build(w, Vector3(168, 0, 22), 18, 13, 2, {"id": "warehouse", "name": "Noor Wholesale", "kind": "store", "color": "b0a898", "sign": "2f7d4f", "keeper": "trader", "who": "wholesaler", "hours": [5, 18]})
	Rooms.build(w, Vector3(192, 0, 20), 14, 18, 2, {"id": "cold_store", "name": "Harbour Fish and Ice", "kind": "store", "color": "a4adb4", "sign": "33506e", "high": 9.0, "keeper": "worker", "who": "fish seller", "hours": [4, 16]})
	Rooms.build(w, Vector3(108, 0, 66), 20, 24, 2, {"id": "timber", "name": "Timber and Tools", "kind": "store", "color": "b8a994", "sign": "8a5a3c", "high": 10.0, "keeper": "worker", "who": "carpenter", "hours": [7, 19]})
	Rooms.build(w, Vector3(134, 0, 72), 14, 14, 2, {"id": "outdoor", "name": "Sport and Outdoors", "kind": "shop", "color": "a9b0a8", "sign": "6f7a3c", "high": 8.0, "keeper": "man", "who": "outfitter", "hours": [8, 20], "sells": ["rod", "tent", "rope", "torch", "bat", "kite", "football", "shoes"]})
	Rooms.build(w, Vector3(166, 0, 70), 18, 18, 2, {"id": "iron_gym", "name": "Iron House Gym", "kind": "gym", "color": "9aa6ad", "sign": "c23b2e", "high": 12.0, "floor": "3f4347", "keeper": "man", "who": "trainer", "hours": [5, 24]})
	for i in 3:
		Kit.put(w, Kit.lathe([Vector2(2.6, 0), Vector2(2.6, 8), Vector2(1.6, 9.2), Vector2(0, 9.6)], 16), Kit.mat(Color("d0d4d4"), 0.4), Vector3(186 + i * 6.4, 0, 72))
		Kit.block(w, Vector3(4.6, 9, 4.6), Vector3(186 + i * 6.4, 4.5, 72))
	Kit.put(w, Kit.lathe([Vector2(1.6, 0), Vector2(1.0, 26), Vector2(1.2, 26.5), Vector2(0.9, 26.5)], 14), Kit.mat(Color("b5653f")), Vector3(152, 0, 72))
	Kit.block(w, Vector3(3, 20, 3), Vector3(152, 10, 72))
	for i in 5:
		Loose.crate(w, Vector3(122.0 + i * 1.1, 0, 52.0 + (i % 2) * 0.4), 0.5 + 0.1 * (i % 3))
	for p: Array in [["van", 122, 12, "e9e6de"], ["van", 137, 12, "d9772f"], ["car", 97.5, 12, "6f7a5c"]]:
		Streets.parked(w, p[0], Vector3(p[1], 0, p[2]), 0.0, Color(p[3]))
	w.ladders.append({"foot": Vector3(118.95, 0, 66), "top": 10.0, "out": Vector3(-1, 0, 0)})

# --- West Gardens ------------------------------------------------------------

static func _house(w: Node3D, c: Vector3, yaw: float, tone: String, roof: String) -> void:
	var n := Node3D.new()
	n.position = c
	n.rotation.y = yaw
	w.add_child(n)
	Kit.box(n, Vector3(9, 5.6, 8), Vector3(0, 2.8, 0), Kit.mat(Color(tone)), true)
	var top := Kit.put(n, Kit.extrude(PackedVector2Array([Vector2(-5.0, 0), Vector2(0, 2.8), Vector2(5.0, 0)]), 8.8), Kit.mat(Color(roof)), Vector3(0, 5.6, 0))
	top.name = "Roof"
	Kit.box(n, Vector3(1.2, 2.2, 0.1), Vector3(-2.2, 1.1, 4.02), Kit.mat(Color("6f4d34")))
	Kit.box(n, Vector3(2.0, 0.12, 1.4), Vector3(-2.2, 2.5, 4.6), Kit.mat(Color(roof)))
	for p: Vector3 in [Vector3(1.8, 1.6, 4.02), Vector3(-2.2, 4.2, 4.02), Vector3(1.8, 4.2, 4.02), Vector3(-2, 1.6, -4.02), Vector3(2, 4.2, -4.02)]:
		Kit.box(n, Vector3(1.5, 1.3, 0.06), p, Kit.night_mat("house_window", Color("6b8a99"), Color("ffd596"), 0.9))
	w._map(c, Vector2(9, 8), Color("8d8a84"))

## One of the homes that can be visited, with the next family name.
static func _home(w: Node3D, id: String, c: Vector3, wide: float, deep: float, side: int, info: Dictionary) -> void:
	var k: int = w.homes.size()
	info.merge({"id": "home_" + id, "family": FAMILIES[k % FAMILIES.size()], "who": ["man", "woman", "elder", "thobe", "grandmother", "sister"][k % 6]})
	House.build(w, c, wide, deep, side, info)

static func _west(w: Node3D) -> void:
	var tones := ["e6dccb", "d9b9a0", "cfd3c4", "e3d3b8", "c9b5a0", "d6dbd8"]
	var roofs := ["9c4a36", "6b5442", "5d6b72", "8a5a3c"]
	var special := {Vector2i(1, 1): "food", Vector2i(1, 2): "masjid", Vector2i(0, 3): "archery", Vector2i(1, 3): "garden"}
	var mids := [-63.7, -19.7, 19.7, 63.7]
	var i := 0
	for bx in 2:
		for bz in 4:
			var c := Vector3(-178 + bx * 60, 0, mids[bz])
			var deep: float = 33.0 if bz in [0, 3] else 23.0
			var what: String = special.get(Vector2i(bx, bz), "")
			if what != "":
				continue
			w._flat(Vector2(44, deep), c, Color("6f9150"), 0.02)
			for k in 3:
				for s: float in ([-1.0, 1.0] if deep > 30.0 else [1.0]):
					var h := c + Vector3(-14.5 + k * 14.5, 0, s * (deep / 2.0 - 7.0) if deep > 30.0 else 0.0)
					if i % 2 == 0:
						_home(w, "west_%d" % i, h, 9.0, 8.0, 0 if s > 0.0 else 2, {"color": tones[i % 6], "roof": roofs[(i * 3) % 4]})
					else:
						_home(w, "west_%d" % i, h, 9.0, 8.0, 0 if s > 0.0 else 2, {"color": tones[i % 6], "roof": roofs[(i * 3) % 4], "floors": 0.0})
					w._flat(Vector2(1.6, 5.0), h + Vector3(-2.2 * s, 0, s * 5.6), Color("c9bda2"), 0.03)
					w._tree(h + Vector3(6.8, 0, -s * 2.0), 2.8)
					i += 1
			for s: float in [-1.0, 1.0]:
				for part: Vector2 in [Vector2(-22, -18), Vector2(-12, -3), Vector2(3, 12), Vector2(18, 22)]:
					Kit.box(w, Vector3(part.y - part.x, 0.8, 0.12), c + Vector3((part.x + part.y) / 2.0, 0.4, s * deep / 2.0), Kit.mat(Color("d9d5ca")), true)
	var f := Vector3(-118, 0, -19.7)
	w._flat(Vector2(44, 23), f, Color("c2a27e"), 0.02, Kit.ground_mat(Color("c2a27e"), 0.5))
	Rooms.build(w, f + Vector3(-10, 0, -2), 18, 13, 0, {"id": "food_bank", "name": "Neighbours' Food Bank", "kind": "store", "color": "e0cda8", "sign": "2f7d4f", "keeper": "sister", "who": "volunteer", "hours": [8, 20]})
	Rooms.build(w, f + Vector3(12, 0, -2), 14, 12, 0, {"id": "barakah_cafe", "name": "Garden Cafe", "kind": "cafe", "color": "d9b9a0", "sign": "6f7a3c", "keeper": "woman", "who": "cook", "hours": [7, 22]})
	var m := Vector3(-118, 0, 19.7)
	w._flat(Vector2(44, 23), m, Color("cfc9bd"), 0.02, Kit.ground_mat(Color("cfc9bd"), 0.5))
	Rooms.build(w, m + Vector3(0, 0, 1), 16, 16, 0, {"id": "west_masjid", "name": "Masjid at-Taqwa", "kind": "masjid", "color": "efe8da", "sign": "1f7a78", "keeper": "thobe", "who": "imam", "hours": [4, 22]})
	Kit.put(w, Kit.lathe([Vector2(5.0, 0), Vector2(4.8, 1.6), Vector2(3.6, 3.4), Vector2(1.6, 4.6), Vector2(0, 5.2)], 20), Kit.mat(Color("1f7a78")), m + Vector3(0, 3.6, 1))
	Kit.put(w, Kit.lathe([Vector2(1.0, 0), Vector2(0.9, 15), Vector2(1.5, 15.4), Vector2(1.5, 16.2), Vector2(0.7, 16.4), Vector2(0.7, 19), Vector2(0, 22)], 14), Kit.mat(Color("efe8da")), m + Vector3(13, 0, 6))
	Kit.block(w, Vector3(1.9, 16, 1.9), m + Vector3(13, 8, 6))
	w._tree(m + Vector3(17, 0, -4), 3.4, "palm")
	Rooms.build(w, m + Vector3(-15.4, 0, 1), 12, 14, 0, {"id": "madrasa", "name": "Madrasat an-Nur", "kind": "madrasa", "color": "e0d6bd", "sign": "2f7d6b", "high": 6.8, "keeper": "thobe", "who": "teacher", "hours": [7, 20]})
	# Archery: the lane runs north, with straw targets.
	var a := Vector3(-178, 0, 63.7)
	w._flat(Vector2(44, 33), a, Color("6f9150"), 0.02)
	for k in 3:
		var t := a + Vector3(-12 + k * 12, 0, -13)
		Kit.put(w, Kit.lathe([Vector2(0, -0.12), Vector2(0.62, -0.12), Vector2(0.62, 0.12), Vector2(0, 0.12)], 18), Kit.mat(Color("d9b66a")), t + Vector3(0, 1.3, 0)).rotation.x = PI / 2
		for r: Array in [[0.55, "f1eee6"], [0.42, "3f6f8c"], [0.28, "c23b2e"], [0.12, "e6c33a"]]:
			Kit.put(w, Kit.lathe([Vector2(0, 0), Vector2(r[0], 0), Vector2(r[0], 0.01), Vector2(0, 0.01)], 18), Kit.mat(Color(r[1])), t + Vector3(0, 1.3, 0.13 + 0.012 * (0.6 - r[0]) * 10.0)).rotation.x = PI / 2
		for s: float in [-0.4, 0.4]:
			Kit.limb(w, t + Vector3(s, 0, -0.3), t + Vector3(s * 0.6, 1.5, -0.1), 0.04, 0.04, Kit.mat(Color("8a6748")), 5)
	Kit.box(w, Vector3(44, 3.4, 0.4), a + Vector3(0, 1.7, -16), Kit.mat(Color("8a6748")), true)
	w._flat(Vector2(30, 0.12), a + Vector3(0, 0, 9), Streets.PAINT, 0.04)
	Rooms.venue(w, "archery", "Archery field", a + Vector3(0, 0, 10), a + Vector3(8, 0, 14), {"who": "archery teacher", "kind": "field", "hours": [6, 20]})
	w.keepers.append({"id": "archery", "type": "man", "pos": [a.x + 5.0, 0.02, a.z + 11.0], "yaw": -90, "from": 6, "to": 20, "title": "archery teacher"})
	# Community garden with beds.
	var g := Vector3(-118, 0, 63.7)
	w._flat(Vector2(44, 33), g, Color("6f9150"), 0.02)
	for bx in 4:
		for bz in 3:
			var p := g + Vector3(-15 + bx * 10, 0, -9 + bz * 9)
			Kit.box(w, Vector3(6.4, 0.35, 3.0), p + Vector3(0, 0.17, 0), Kit.mat(Color("8a6748")), true)
			Kit.box(w, Vector3(6.1, 0.05, 2.7), p + Vector3(0, 0.36, 0), Kit.mat(Color("5a4636")))
			if (bx + bz) % 4 != 3:
				var kind: String = ["cabbage", "marigold", "cabbage", "tulip", "lavender"][(bx * 2 + bz) % 5]
				var places: Array[Transform3D] = []
				for q in 24:
					places.append(Transform3D(Basis(Vector3.UP, q * 2.4), p + Vector3(-2.6 + (q % 8) * 0.74, 0.37, -0.9 + (q / 8) * 0.9)))
				w.Flora.many(w, kind, places)
	Rooms.venue(w, "garden_plot", "Community garden", g + Vector3(15, 0, 6.6), g + Vector3(17, 0, 14), {"who": "gardener", "kind": "field"})
	w._bench(g + Vector3(0, 0, 14), 0.0)

# --- South bank --------------------------------------------------------------

## Grass and earth over the river, open where the lake is.
static func _country_ground(w: Node3D) -> void:
	var far := Rect2(-350, 144.1, 700, 400)
	var l := LAKE
	for r: Rect2 in [Rect2(far.position, Vector2(far.size.x, l.position.y - far.position.y)), Rect2(far.position.x, l.end.y, far.size.x, far.end.y - l.end.y), Rect2(far.position.x, l.position.y, l.position.x - far.position.x, l.size.y), Rect2(l.end.x, l.position.y, far.end.x - l.end.x, l.size.y)]:
		var mid := r.get_center()
		w._flat(r.size, Vector3(mid.x, 0, mid.y), MEADOW, 0.0)
		w._map(Vector3(mid.x, 0, mid.y), r.size, MEADOW)
		Kit.block(w, Vector3(r.size.x, 3, r.size.y), Vector3(mid.x, -1.5, mid.y))
	var c := Vector3(l.get_center().x, 0, l.get_center().y)
	Kit.box(w, Vector3(l.size.x, 0.2, l.size.y), c + Vector3(0, -2.1, 0), Kit.mat(Color("4a5a45")), true)
	for s: float in [-1.0, 1.0]:
		Kit.box(w, Vector3(l.size.x, 1.9, 1.0), c + Vector3(0, -1.0, s * (l.size.y / 2.0 - 0.4)), Kit.mat(Color("a08c66")), true)
		Kit.box(w, Vector3(1.0, 1.9, l.size.y), c + Vector3(s * (l.size.x / 2.0 - 0.4), -1.0, 0), Kit.mat(Color("a08c66")), true)
	var plane := PlaneMesh.new()
	plane.size = l.size
	plane.subdivide_width = 40
	plane.subdivide_depth = 30
	Kit.put(w, plane, Kit.water_mat(Vector2(0.2, 0.1), 0.03), c + Vector3(0, -0.35, 0)).set_meta("keep", true)
	w.waters.append({"id": "lake", "rect": l, "level": -0.35, "bed": -2.0})
	w._map(c, l.size, Color("5f9fb5"))
	var plank := Kit.mat(Color("8a6748"))
	Kit.box(w, Vector3(2.4, 0.12, 12), Vector3(-134, -0.02, 268), plank, true)
	for z: float in [264.0, 268.5, 273.0]:
		for x: float in [-135.1, -132.9]:
			Kit.limb(w, Vector3(x, -2, z), Vector3(x, 0.5, z), 0.09, 0.09, Kit.mat(Color("6f4d34")), 6)
	Rooms.venue(w, "lake", "Lake jetty", Vector3(-134, 0, 272), Vector3(-134, 0, 260), {"kind": "water"})
	Rooms.venue(w, "river_jetty", "River jetty", Vector3(-12, -0.3, 107), Vector3(-10, 0, 98), {"kind": "water"})

static func _docks(w: Node3D) -> void:
	w._flat(Vector2(118, 9), Vector3(155, 0, 149), Color("8f8a81"), 0.02, Kit.ground_mat(Color("8f8a81"), 0.8))
	for c: Vector3 in [Vector3(118, 0, 190), Vector3(178, 0, 190)]:
		w._flat(Vector2(46, 46), c, Color("6a6d71"), 0.02, Kit.ground_mat(Color("6a6d71")))
	Rooms.build(w, Vector3(106, 0, 178), 14, 12, 2, {"id": "dock_office", "name": "Dock Office", "sign_at": Vector2(0.2, 3.2), "kind": "office", "color": "b8c4ca", "sign": "33506e", "keeper": "worker", "who": "dock master", "hours": [0, 24]})
	Rooms.build(w, Vector3(130, 0, 178), 16, 12, 2, {"id": "seamen", "name": "Seamen's Mosque Hall", "kind": "masjid", "color": "e6dcc4", "sign": "1f7a78", "keeper": "elder", "who": "retired sailor", "hours": [4, 23]})
	var tones := [Color("b5552e"), Color("3f6f8c"), Color("2f7d6b"), Color("c98a2e"), Color("7c2f3d")]
	var k := 0
	for row in 3:
		for i in 6:
			for high in 1 + (i * 3 + row) % 3:
				Kit.box(w, Vector3(6.0, 2.5, 2.4), Vector3(162 + i * 6.8, 1.27 + high * 2.52, 178 + row * 10.0), Kit.mat(tones[(k * 3 + high) % 5], 0.6), true)
				k += 1
	for i in 2:
		_crane(w, Vector3(120 + i * 50, 0, 150))
	for i in 2:
		_ship(w, Vector3(125 + i * 52, -0.6, 132), [Color("33506e"), Color("7a2f34")][i])
	for x: float in [103.0, 112.0, 146.0, 192.0]:
		Kit.put(w, Kit.lathe([Vector2(0.22, 0), Vector2(0.16, 0.4), Vector2(0.28, 0.5), Vector2(0, 0.56)], 10), Kit.mat(Color("2b2f33"), 0.5), Vector3(x, 0, 145.4))
	Skyline.building(w, Vector3(118, 0, 204), Vector3(38, 11, 14), Color("a4adb4"))
	for i in 6:
		Loose.crate(w, Vector3(138 + (i % 3) * 0.8, 0.0 if i < 3 else 0.7, 150), 0.65)

static func _crane(w: Node3D, c: Vector3) -> void:
	var paint := Kit.mat(Color("d9a441"), 0.5)
	for x: float in [-4.0, 4.0]:
		for z: float in [-3.0, 3.0]:
			Kit.limb(w, c + Vector3(x, 0, z), c + Vector3(x * 0.6, 16, z * 0.6), 0.3, 0.24, paint, 6)
			Kit.block(w, Vector3(0.7, 5, 0.7), c + Vector3(x, 2.5, z))
	Kit.box(w, Vector3(6, 1.2, 5), c + Vector3(0, 16.4, 0), paint)
	Kit.box(w, Vector3(1.2, 1.0, 34), c + Vector3(0, 17.6, -9), paint)
	Kit.box(w, Vector3(2.4, 2.2, 2.4), c + Vector3(0, 15.0, 3.4), Kit.mat(Color("6b8a99"), 0.2))
	Kit.limb(w, c + Vector3(0, 17, -20), c + Vector3(0, 7, -20), 0.04, 0.04, Kit.mat(Color("22252a")), 4)
	Kit.box(w, Vector3(2.6, 0.4, 1.4), c + Vector3(0, 7, -20), Kit.mat(Color("22252a")))

static func _ship(w: Node3D, c: Vector3, tone: Color) -> void:
	var hull := Kit.put(w, Kit.extrude(PackedVector2Array([Vector2(-18, 3.2), Vector2(-16.5, -1.6), Vector2(15, -1.6), Vector2(20, 3.8)]), 7.0), Kit.mat(tone, 0.6), c, true)
	hull.name = "Hull"
	Kit.box(w, Vector3(34, 0.2, 6.6), c + Vector3(0, 3.2, 0), Kit.mat(Color("8a6748")))
	Kit.box(w, Vector3(7, 5.5, 5.6), c + Vector3(-12, 6.0, 0), Kit.mat(Color("efece4")))
	Kit.box(w, Vector3(7.1, 0.9, 5.7), c + Vector3(-12, 7.6, 0), Kit.mat(Color("2b3a44"), 0.2))
	Kit.limb(w, c + Vector3(-13, 8.7, 0), c + Vector3(-13, 12, 0), 0.7, 0.6, Kit.mat(Color("c23b2e")), 10)
	for i in 5:
		Kit.box(w, Vector3(3.6, 2.4, 5.0), c + Vector3(-5 + i * 4.2, 4.5, 0), Kit.mat([Color("3f6f8c"), Color("b5552e"), Color("2f7d6b")][i % 3], 0.6))

static func _farms(w: Node3D) -> void:
	# Rows of crops, thick enough to brush through.
	for f: Array in [[Vector3(-178, 0, 190), Vector2(44, 44), "wheat"], [Vector3(-60, 0, 190), Vector2(34, 44), "maize"], [Vector3(24, 0, 190), Vector2(26, 44), "sunflower"]]:
		w._flat(f[1], f[0], Color("7a5f42"), 0.02)
		var rows := int(f[1].y / 2.2)
		var places: Array[Transform3D] = []
		for i in rows:
			for k in int(f[1].x - 2.0):
				places.append(Transform3D(Basis(Vector3.UP, PI * (k % 2)), f[0] + Vector3(1.5 + k - f[1].x / 2.0, 0.02, -f[1].y / 2.0 + 1.4 + i * 2.2)))
		w.Flora.many(w, f[2], places)
	Rooms.build(w, Vector3(-112, 0, 181), 14, 11, 0, {"id": "farm", "name": "Hill Farm", "kind": "shop", "color": "e0cda8", "sign": "6f7a3c", "keeper": "elder", "who": "farmer", "hours": [5, 20]})
	# Barn, paddock and horses' stable.
	var b := Vector3(-134, 0, 182)
	Kit.box(w, Vector3(14, 6, 11), b + Vector3(0, 3, 0), Kit.mat(Color("8c3b2e")), true)
	Kit.put(w, Kit.extrude(PackedVector2Array([Vector2(-7.6, 0), Vector2(-5, 3.0), Vector2(0, 4.6), Vector2(5, 3.0), Vector2(7.6, 0)]), 11.8), Kit.mat(Color("5d6b72")), b + Vector3(0, 6, 0))
	Kit.box(w, Vector3(4, 4, 0.1), b + Vector3(0, 2, 5.56), Kit.mat(Color("f1eee6")))
	Kit.box(w, Vector3(3.6, 3.6, 0.12), b + Vector3(0, 2, 5.56), Kit.mat(Color("6b2d24")))
	_fence(w, Rect2(-146, 194, 40, 17), 2)
	Rooms.venue(w, "stable", "Stable", Vector3(-124, 0, 192.6), Vector3(-118, 0, 192), {"who": "stable hand", "kind": "field", "hours": [5, 20]})
	w.keepers.append({"id": "stable", "type": "man", "pos": [-126.0, 0.02, 192.4], "yaw": 0, "from": 5, "to": 20, "title": "stable hand"})
	# Orchard.
	for i in 3:
		for k in 5:
			w._tree(Vector3(-32 + i * 8.0, 0, 172 + k * 9.0), 2.9, "pome")
	Rooms.venue(w, "orchard", "Orchard", Vector3(-20, 0, 184), Vector3(-10, 0, 190), {"kind": "field"})
	# Windmill.
	var m := Vector3(62, 0, 190)
	Kit.put(w, Kit.lathe([Vector2(3.4, 0), Vector2(2.4, 9), Vector2(2.7, 9.2), Vector2(1.6, 11), Vector2(0, 11.6)], 14), Kit.mat(Color("e6dcc4")), m)
	Kit.block(w, Vector3(5.6, 9, 5.6), m + Vector3(0, 4.5, 0))
	var sails := Node3D.new()
	sails.name = "Sails"
	sails.position = m + Vector3(0, 9.6, -2.8)
	sails.set_meta("moves", true)
	w.add_child(sails)
	for i in 4:
		var arm := Node3D.new()
		arm.rotation.z = i * PI / 2
		sails.add_child(arm)
		Kit.limb(arm, Vector3.ZERO, Vector3(0, 6.2, 0), 0.1, 0.06, Kit.mat(Color("6f4d34")), 5)
		Kit.box(arm, Vector3(1.2, 4.6, 0.04), Vector3(0.6, 3.7, 0), Kit.mat(Color("f1eee6")))
	w.set_meta("sails", sails)
	for t: Vector3 in [Vector3(-94, 0, 230), Vector3(-104, 0, 236), Vector3(-196, 0, 232), Vector3(-100, 0, 320), Vector3(-196, 0, 318), Vector3(-160, 0, 318), Vector3(-114, 0, 284), Vector3(52, 0, 176), Vector3(74, 0, 206), Vector3(54, 0, 208)]:
		w._tree(t, w.rng.randf_range(3.0, 4.4))

static func _fence(w: Node3D, r: Rect2, rails: int) -> void:
	var wood := Kit.mat(Color("8a6748"))
	var a := r.position
	var b := r.end
	for side: Array in [[Vector2(a.x, a.y), Vector2(b.x, a.y)], [Vector2(a.x, b.y), Vector2(b.x, b.y)], [Vector2(a.x, a.y), Vector2(a.x, b.y)], [Vector2(b.x, a.y), Vector2(b.x, b.y)]]:
		var long: float = side[0].distance_to(side[1])
		var across: bool = side[0].y == side[1].y
		var count := ceili(long / 3.0)
		for i in count:  # Panels of up to 3 metres, each with the post at its start.
			var from := i * 3.0
			var wide := minf(3.0, long - from)
			var p: Vector2 = side[0].lerp(side[1], (from + wide / 2.0) / long)
			w.frail("wood", Transform3D(Basis.IDENTITY, Vector3(p.x, 0, p.y)), Vector3(wide, 1.1, 0.12) if across else Vector3(0.12, 1.1, wide), Vector3(0, 0.55, 0), func(n: Node3D) -> void:
				for y in rails:
					Kit.box(n, Vector3(wide, 0.1, 0.06) if across else Vector3(0.06, 0.1, wide), Vector3(0, 0.5 + y * 0.45, 0), wood)
				for s: float in ([-1.0, 1.0] if i == count - 1 else [-1.0]):
					Kit.box(n, Vector3(0.12, 1.1, 0.12), Vector3(s * wide / 2.0, 0.55, 0) if across else Vector3(0, 0.55, s * wide / 2.0), wood))

# --- Hills and forest --------------------------------------------------------

static func height(x: float, z: float) -> float:
	var h := 0.0
	for g: Array in HILLS:
		var d := Vector2(x - g[0], z - g[1]).length_squared()
		h += g[2] * exp(-d / (g[3] * g[3]))
	h += sin(x * 0.31) * cos(z * 0.27) * 0.25
	return maxf(0.0, h * smoothstep(231.0, 243.0, z) * smoothstep(-94.0, -80.0, x) * smoothstep(92.0, 78.0, x) - 0.25)

## The hills as a picture, for the grass that stands on them. One dot for every corner of the mesh.
static func height_map() -> ImageTexture:
	var im := Image.create(48, 28, false, Image.FORMAT_RF)
	for i in 48:
		for k in 28:
			im.set_pixel(i, k, Color(height(-94.0 + i * 4.0, 230.0 + k * 4.0), 0, 0))
	return ImageTexture.create_from_image(im)

static func _hills(w: Node3D) -> void:
	var tris := PackedVector3Array()
	var cell := 4.0
	for i in 47:
		for k in 27:
			var x := -94.0 + i * cell
			var z := 230.0 + k * cell
			var q := []
			for d: Vector2 in [Vector2(0, 0), Vector2(cell, 0), Vector2(cell, cell), Vector2(0, cell)]:
				q.append(Vector3(x + d.x, height(x + d.x, z + d.y), z + d.y))
			if q.all(func(v: Vector3) -> bool: return v.y <= 0.0):
				continue
			tris.append_array([q[0], q[1], q[2], q[0], q[2], q[3]])
	var mesh := Kit.faceted(tris)
	var smooth := PackedVector3Array()
	for p in tris:
		smooth.append(Vector3(height(p.x - 1.0, p.z) - height(p.x + 1.0, p.z), 2.0, height(p.x, p.z - 1.0) - height(p.x, p.z + 1.0)).normalized())
	var land := Kit.put(w, Kit.shaped(tris, smooth), Kit.lawn_mat(Color("7f9a52")))
	land.set_meta("keep", true)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = Kit.real(mesh).create_trimesh_shape()
	(cs.shape as ConcavePolygonShape3D).backface_collision = true
	body.add_child(cs)
	w.add_child(body)
	for i in 60:
		var p := Vector3(w.rng.randf_range(-84, 84), 0, w.rng.randf_range(238, 326))
		p.y = height(p.x, p.z)
		if p.y > 14.0 or Vector2(p.x, p.z - 288.0).length() < 8.0:
			continue
		if i % 3 == 0:
			var rock: Node3D = w.Flora.fit(w, p - Vector3(0, 0.15, 0), "rock", i / 3 % 4, Vector3(w.rng.randf_range(0.6, 1.6), w.rng.randf_range(0.5, 1.1), w.rng.randf_range(0.6, 1.4)) * 1.9, i * 1.3)
			Fitted.trunk(rock)
		else:
			_pine(w, p, w.rng.randf_range(4.0, 7.0))
	# A path of flat stones and a bench at the top.
	var top := Vector3(0, height(0, 288), 288)
	for i in 26:
		var t := i / 25.0
		var p := Vector3(sin(t * 7.0) * 9.0 * (1.0 - t), 0, lerpf(230.0, 285.0, t))
		p.y = height(p.x, p.z)
		Kit.blob(w, p + Vector3(0, 0.04, 0), Vector3(0.8, 0.09, 0.6), Kit.mat(Color("c9bda2")), 7, 0.1)
	w._bench(top + Vector3(1.5, 0, 0.5), PI)
	Kit.limb(w, top + Vector3(-2, 0, 0), top + Vector3(-2, 4, 0), 0.05, 0.04, Kit.mat(Color("d9dbdb")), 6)
	Kit.box(w, Vector3(1.2, 0.7, 0.03), top + Vector3(-1.4, 3.6, 0), Kit.leaf(Color("1f7a78"), top.y + 4.0))
	Rooms.venue(w, "summit", "Top of the hill", top, top, {"kind": "view"})

static func _pine(w: Node3D, p: Vector3, h: float) -> void:
	w.Flora.tree(w, p, h / 7.0, "conifer")
	Fitted.trunk(w.get_child(-1))
	w.trees.append(Vector3(p.x, p.y + h * 0.7, p.z))

static func _camp(w: Node3D) -> void:
	var c := Vector3(150, 0, 282)
	for i in 70:
		var p := Vector3(w.rng.randf_range(100, 208), 0, w.rng.randf_range(232, 328))
		if p.distance_to(c) > 13.0 and absf(p.x - 150.0) > 3.0:
			_pine(w, p, w.rng.randf_range(4.5, 8.0))
	w._flat(Vector2(3.0, 40), Vector3(150, 0, 246), Color("a08c66"), 0.02)
	w._flat(Vector2(16, 14), c, Color("a08c66"), 0.02)
	for i in 9:
		var a := TAU * i / 9.0
		Kit.blob(w, c + Vector3(cos(a) * 0.8, 0.1, sin(a) * 0.8), Vector3(0.22, 0.17, 0.2), Kit.mat(Color("8f8a81")), 6, 0.2)
	for i in 4:
		Kit.limb(w, c + Vector3(cos(i * 1.6) * 0.5, 0.05, sin(i * 1.6) * 0.5), c + Vector3(-cos(i * 1.6) * 0.1, 0.5, 0), 0.07, 0.05, Kit.mat(Color("5a3a28")), 6)
	Kit.block(w, Vector3(0.7, 0.5, 0.7), c + Vector3(0, 0.25, 0))
	Kit.blob(w, c + Vector3(0, 0.3, 0), Vector3(0.28, 0.4, 0.28), Kit.night_mat("campfire", Color("5a3a28"), Color("ff8a30"), 3.0), 7, 0.2)
	w._lamp(c + Vector3(0, 1.0, 0), 2.6, 14.0)
	for s: float in [-1.0, 1.0]:
		var log := Kit.limb(w, c + Vector3(s * 2.6, 0.25, -1.4), c + Vector3(s * 2.6, 0.25, 1.4), 0.25, 0.25, Kit.mat(Color("6d5138")), 8)
		log.name = "Log"
		w.seats.append({"pos": c + Vector3(s * 2.5, 0, 0), "yaw": -s * PI / 2, "high": 0.48})
	Rooms.venue(w, "camp", "Camp clearing", c + Vector3(0, 0, 3), c + Vector3(0, 0, 6), {"kind": "camp"})
