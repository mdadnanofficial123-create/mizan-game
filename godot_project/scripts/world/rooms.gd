extends RefCounted
## Buildings with a ground floor you can walk into. One call makes the walls, the door, the furniture
## of its kind, the light, and the person who works there. The door side is 0: +Z, 1: +X, 2: -Z, 3: -X.

const Kit := preload("res://scripts/world/kit.gd")
const Interiors := preload("res://scripts/world/interiors.gd")
const H := 3.4

static var shops: Dictionary = GameState.load_json("res://data/shops.json")
static var selling := []  # What the shop being built has for sale.

## `info`: {id, name, kind, color, sign, floors, high (whole height, instead of floors), plain (no sign or canopy), keeper (type), who, hours, sells}
static func build(w: Node3D, c: Vector3, wide: float, deep: float, side: int, info: Dictionary) -> void:
	var yaw := side * PI / 2.0
	var turn := Basis(Vector3.UP, yaw)
	var size := Vector2(wide, deep) if side % 2 == 0 else Vector2(deep, wide)
	var paint := Kit.mat(Color(info.get("color", "d8cdb8")))
	var at := func(x: float, z: float) -> Vector3: return c + turn * Vector3(x, 0, z)
	var hw := wide / 2.0
	var hd := deep / 2.0
	var gaps := [Vector2(hw - 1.1, 2.2)]
	if wide >= 6.5:
		var ww := 2.2 if wide >= 9.0 else hw - 1.95
		var mid := 3.0 if wide >= 9.0 else 1.5 + ww / 2.0
		gaps = [Vector2(hw - mid - ww / 2.0, ww), Vector2(hw - 1.1, 2.2), Vector2(hw + mid - ww / 2.0, ww)]
		for x: float in [-mid, mid]:
			var p: Vector3 = at.call(x, hd)
			Kit.box(w, Vector3(ww, 0.8, 0.25) if side % 2 == 0 else Vector3(0.25, 0.8, ww), p + Vector3(0, 0.4, 0), paint, true)
			var pane := Kit.box(w, Vector3(ww, 1.6, 0.04) if side % 2 == 0 else Vector3(0.04, 1.6, ww), p + Vector3(0, 1.6, 0), w.Fittings.glass(), true)
			pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w._wall(at.call(-hw, hd), at.call(hw, hd), H, paint, gaps, 0.25, 2.4)
	w._wall(at.call(-hw, -hd), at.call(hw, -hd), H, paint)
	for x: float in [-hw, hw]:
		w._wall(at.call(x, -hd), at.call(x, hd), H, paint)
	w._flat(size, c, Color(info.get("floor", "bfa98a")), 0.03)
	# Tiles where things get wet or dirty, carpet where people sit on the ground, and boards everywhere else.
	var under := 13 if info["kind"] in ["ward", "butcher", "barber", "flowers", "cafe", "food", "grocer", "pharmacy"] else (8 if info["kind"] in ["madrasa", "masjid"] else (2 if info["kind"] in ["station", "gym", "depot", "works"] else 4))
	w.get_child(-1).set_meta("skin", under)
	Kit.box(w, Vector3(size.x + 0.3, 0.2, size.y + 0.3), c + Vector3(0, H + 0.1, 0), paint, true)
	var floors: int = info.get("floors", 0)
	var over: float = float(info["high"]) - H - 0.2 if info.has("high") else floors * 3.1
	var top := H + 0.2 + over
	var body := Color(info.get("color", "d8cdb8"))
	if over > 2.4:
		# Fronts with a board, a cross or columns higher up keep their flat wall.
		var kind := "front" if info.get("plain", false) or info["id"] in ["hospital", "hall", "bank", "college"] else ("tower" if over > 16.0 else ("mid" if over > 5.5 else "house"))
		w._mass(c + Vector3(0, H + 0.2, 0), Vector3(size.x, over, size.y), body, kind)
	elif over > 0.0:
		w._block(c + Vector3(0, H + 0.2, 0), Vector3(size.x, over, size.y), body)
		w.Skyline.roof(w, c + Vector3(0, top, 0), Vector3(size.x, 0, size.y))
	elif wide < 14.0 and info["kind"] != "garage":
		var flat := PackedVector2Array([Vector2(-size.x / 2.0, -size.y / 2.0), Vector2(size.x / 2.0, -size.y / 2.0), Vector2(size.x / 2.0, size.y / 2.0), Vector2(-size.x / 2.0, size.y / 2.0)])
		var form: String = ("dome" if absf(size.x - size.y) < 5.0 else "vault") if info["kind"] in ["masjid", "madrasa"] else ["room", "flat", "vault", "hip"][absi(hash(str(info["id"]))) % 4]
		w.Massing._roof(w, c, flat, top, form, body, absi(hash(str(info["id"]))), true)
	else:
		w.Skyline.roof(w, c + Vector3(0, top, 0), Vector3(size.x, 0, size.y))
	var tone := Color(info.get("sign", "2f7d6b"))
	if not info.get("plain", false):
		w.sign_board(at.call(0, hd + 0.2) + Vector3(0, 3.0, 0), yaw, info["name"], Vector2(minf(wide - 0.6, info["name"].length() * 0.42 + 0.8), 0.6), tone)
	if not info.get("plain", false):
		Kit.box(w, Vector3(3.0, 0.1, 1.2) if side % 2 == 0 else Vector3(1.2, 0.1, 3.0), at.call(0, hd + 0.6) + Vector3(0, 2.55, 0), Kit.mat(tone.darkened(0.2)))
	w._flat(Vector2(2.4, 1.4) if side % 2 == 0 else Vector2(1.4, 2.4), at.call(0, hd + 0.7), Color("8f8a81"), 0.034)
	var l := OmniLight3D.new()
	l.position = c + Vector3(0, 2.9, 0)
	l.light_color = Color("ffeeda")
	l.light_energy = 1.7
	l.omni_range = maxf(size.x, size.y) * 0.75 + 3.0
	l.distance_fade_enabled = true
	l.distance_fade_begin = 38.0
	l.distance_fade_length = 10.0
	w.add_child(l)
	w.rooms.append(Rect2(c.x - size.x / 2.0, c.z - size.y / 2.0, size.x, size.y))
	w.rooms_mid[info["id"]] = c + Vector3(0, 0.03, 0)
	var n := Node3D.new()
	n.position = c
	n.rotation.y = yaw
	w.add_child(n)
	# A rug, a lamp, plants and a picture, so that no room is bare.
	if info["kind"] not in ["masjid", "garage", "store", "gym", "butcher", "station", "ward", "class", "madrasa"]:
		Kit.box(n, Vector3(minf(hw * 1.1, 6.0), 0.012, minf(hd * 0.9, 4.0)), Vector3(0, 0.046, hd * 0.2), Kit.mat(tone.lerp(Color("d9c48f"), 0.35))).set_meta("skin", 8)
		Kit.box(n, Vector3(minf(hw * 1.1, 6.0) - 0.5, 0.014, minf(hd * 0.9, 4.0) - 0.5), Vector3(0, 0.048, hd * 0.2), Kit.mat(tone.lerp(Color("f1e6cc"), 0.6))).set_meta("skin", 8)
	for x: float in [-1.0, 1.0]:
		var pot := Vector3(x * (hw - 0.55), 0.03, hd - 0.6)
		Kit.put(n, Kit.lathe([Vector2(0.16, 0), Vector2(0.22, 0.36), Vector2(0, 0.34)], 10), Kit.mat(Color("b5653f")), pot)
		load("res://scripts/world/flora.gd").bush(n, pot + Vector3(0, 0.72, 0), Vector3(0.3, 0.46, 0.3))
	Kit.put(n, Kit.lathe([Vector2(0.55, 0), Vector2(0.5, 0.14), Vector2(0, 0.16)], 14), Kit.mat(Color("fff0cf"), 0.5, false, 1.4), Vector3(0, 3.2, 0))
	for x: float in [] if info["kind"] in ["tailor", "butcher", "gym", "station", "ward"] else [-hw * 0.72, hw * 0.72]:
		Kit.box(n, Vector3(1.1, 0.8, 0.04), Vector3(x, 1.9, -hd + 0.16), Kit.mat(Color("5a3a28")))
		Kit.box(n, Vector3(0.95, 0.65, 0.05), Vector3(x, 1.9, -hd + 0.17), Kit.mat(tone.lerp(Color("e9dcc6"), 0.4)))
	var back := -hd + 2.0  # Where the counter stands, near the back wall.
	selling = info.get("sells", shops.get(info["id"], {}).get("sells", []))
	if info["kind"] in Interiors.KINDS:
		Interiors.furnish(w, n, info, hw, hd, back, tone)
	else:
		_furnish(w, n, info["kind"], hw, hd, back, tone)
	if selling.size() > 0:
		Interiors.goods(n, selling, hw, hd, back, info["kind"])
	var spot: Vector3 = at.call(0, back + 1.3)
	venue(w, info["id"], info["name"], spot, at.call(0, hd + 1.8), info)
	if info.has("keeper"):
		var h: Array = info.get("hours", [7, 21])
		var p: Vector3 = at.call(0, back - 0.85)
		w.keepers.append({"id": info["id"], "type": info["keeper"], "pos": [p.x, 0.03, p.z], "yaw": rad_to_deg(yaw), "from": h[0], "to": h[1], "title": info.get("who", "shopkeeper"), "near": 60})

static func venue(w: Node3D, id: String, name_text: String, at: Vector3, door: Vector3, info := {}) -> void:
	w.venues[id] = {"id": id, "name": name_text, "at": at, "door": door, "hours": info.get("hours", [0, 24]), "who": info.get("who", ""), "kind": info.get("kind", "")}

static func _counter(n: Node3D, z: float, wide: float, tone: Color) -> void:
	Kit.box(n, Vector3(wide, 0.95, 0.6), Vector3(0, 0.48, z), Kit.mat(tone.lerp(Color("8a6748"), 0.6)), true)
	Kit.box(n, Vector3(wide + 0.1, 0.06, 0.7), Vector3(0, 0.98, z), Kit.mat(Color("d9cfbd"), 0.4))

static func _table(n: Node3D, p: Vector3, chairs := 2) -> void:
	var w := n.get_parent()
	var wood := Kit.mat(Color("8a6748"))
	Kit.box(n, Vector3(0.9, 0.06, 0.9), p + Vector3(0, 0.72, 0), wood)
	Kit.limb(n, p, p + Vector3(0, 0.7, 0), 0.05, 0.05, wood, 6)
	Kit.block(n, Vector3(0.85, 0.75, 0.85), p + Vector3(0, 0.37, 0))
	for i in chairs:
		var s := 1.0 if i % 2 == 0 else -1.0
		var q := p + (Vector3(s * 0.75, 0, 0) if i < 2 else Vector3(0, 0, s * 0.75))
		Kit.box(n, Vector3(0.42, 0.05, 0.42), q + Vector3(0, 0.44, 0), Kit.mat(Color("b5552e")))
		Kit.box(n, Vector3(0.36, 0.42, 0.36), q + Vector3(0, 0.21, 0), wood)
		if w and "seats" in w:
			var way := p - q
			w.seats.append({"pos": n.transform * (q + Vector3(0, 0.03, 0)), "yaw": n.rotation.y + atan2(way.x, way.z), "high": 0.44})
	Kit.put(n, Kit.lathe([Vector2(0.05, 0), Vector2(0.06, 0.12), Vector2(0, 0.12)], 8), Kit.mat(Color("efe8da")), p + Vector3(0.15, 0.75, 0.1))

static func _shelves(n: Node3D, p: Vector3, long: float, yaw: float, tones: Array, books := false) -> void:
	if not books and selling.size() > 0:
		Interiors.shelf(n, p, long, yaw, selling, int(absf(p.x) * 3.0 + p.x))
		return
	var s := Node3D.new()
	s.position = p
	s.rotation.y = yaw
	n.add_child(s)
	Kit.box(s, Vector3(long, 2.1, 0.04), Vector3(0, 1.05, -0.2), Kit.mat(Color("6f4d34")))
	Kit.block(s, Vector3(long, 2.1, 0.45), Vector3(0, 1.05, 0))
	for y in 4:
		Kit.box(s, Vector3(long, 0.04, 0.42), Vector3(0, 0.1 + y * 0.52, 0), Kit.mat(Color("8a6748")))
		var x := -long / 2.0 + 0.15
		var k := y * 3
		while x < long / 2.0 - 0.1:
			k += 1
			var wide := 0.07 if books else 0.22
			var high := (0.26 + 0.05 * (k % 3)) if books else (0.2 + 0.07 * (k % 3))
			Kit.box(s, Vector3(wide, high, 0.26), Vector3(x, 0.13 + y * 0.52 + high / 2.0, 0.02), Kit.mat(tones[(k * 7 + y) % tones.size()]))
			x += wide + (0.02 if books else 0.07)

static func _furnish(w: Node3D, n: Node3D, kind: String, hw: float, hd: float, back: float, tone: Color) -> void:
	var mix := [Color("c2453c"), Color("3d86b3"), Color("6f9a45"), Color("d9a441"), Color("8a5a80"), Color("e9e4d6")]
	var brown := [Color("5a3a28"), Color("7c2f3d"), Color("3f5d4c"), Color("33506e"), Color("a8743f")]
	match kind:
		"shop":
			_counter(n, back, minf(hw * 1.2, 4.0), tone)
			_shelves(n, Vector3(0, 0, -hd + 0.36), minf(hw * 1.1, 4.6), 0.0, [tone, tone.lightened(0.35), Color("d9a441"), Color("e9e4d6")])
			for s: float in [-1.0, 1.0]:
				_shelves(n, Vector3(s * (hw - 0.4), 0, 0.3), hd * 1.3, -s * PI / 2.0, mix)
		"books":
			_counter(n, back, minf(hw, 3.0), tone)
			for s: float in [-1.0, 1.0]:
				_shelves(n, Vector3(s * (hw - 0.4), 0, 0), hd * 1.6, -s * PI / 2.0, brown, true)
			if hw > 6.0:
				for x: float in [-hw * 0.5, hw * 0.5]:
					_shelves(n, Vector3(x, 0, 0.5), 4.0, 0.0, brown, true)
				_table(n, Vector3(0, 0, hd * 0.35), 4)
		"cafe":
			_counter(n, back, minf(hw * 1.1, 4.0), tone)
			_shelves(n, Vector3(0, 0, -hd + 0.4), minf(hw * 1.2, 4.0), 0.0, [Color("efe8da"), Color("6b3f22"), Color("c98a2e")])
			for x: float in [-hw * 0.6, hw * 0.6]:
				for z: float in [-hd * 0.05, hd * 0.5]:
					_table(n, Vector3(x, 0, z), 2)
		"office":
			_counter(n, back, minf(hw * 1.3, 6.0), tone)
			for x: float in [-hw * 0.6, hw * 0.6]:
				Kit.box(n, Vector3(2.2, 0.08, 0.5), Vector3(x, 0.45, hd * 0.4), Kit.mat(tone), true)
				Kit.box(n, Vector3(2.0, 0.42, 0.3), Vector3(x, 0.21, hd * 0.4), Kit.mat(Color("3b4046")))
				Kit.box(n, Vector3(0.5, 1.3, 0.5), Vector3(x * 1.3, 0.65, -hd + 0.5), Kit.mat(Color("9aa0a3"), 0.5), true)
			Kit.box(n, Vector3(2.4, 1.2, 0.05), Vector3(0, 1.9, -hd + 0.18), Kit.mat(Color("f1eee6")))
		"clinic":
			_counter(n, back, 3.0, tone)
			for s: float in [-1.0, 1.0]:
				for z: float in [-hd * 0.2, hd * 0.35]:
					var p := Vector3(s * (hw - 1.4), 0, z)
					Kit.box(n, Vector3(2.0, 0.5, 0.95), p + Vector3(0, 0.3, 0), Kit.mat(Color("e9ecec")), true)
					Kit.box(n, Vector3(0.45, 0.12, 0.7), p + Vector3(s * 0.7, 0.6, 0), Kit.mat(Color("ffffff")))
					Kit.box(n, Vector3(1.3, 0.06, 0.96), p + Vector3(-s * 0.3, 0.57, 0), Kit.mat(Color("7fb2c4")))
		"garage":
			_counter(n, back, 3.0, tone)
			for s: float in [-1.0, 1.0]:
				_shelves(n, Vector3(s * (hw - 0.4), 0, -hd * 0.3), hd * 0.9, -s * PI / 2.0, [Color("3b4046"), Color("c2453c"), Color("8d9499"), Color("e6c33a")])
			for i in 4:
				Kit.put(n, Kit.lathe([Vector2(0.18, 0), Vector2(0.33, 0.0), Vector2(0.33, 0.2), Vector2(0.18, 0.2)], 14), Kit.mat(Color("22252a")), Vector3(hw - 1.4, i * 0.2, hd - 1.2))
			Kit.box(n, Vector3(1.4, 0.9, 0.6), Vector3(-hw + 1.2, 0.45, hd - 1.4), Kit.mat(Color("c23b2e"), 0.4), true)
		"hall":
			_counter(n, back, 3.0, tone)
			Kit.box(n, Vector3(hw * 1.2, 0.08, hd * 0.9), Vector3(0, 0.07, hd * 0.25), Kit.mat(tone))
			for s: float in [-1.0, 1.0]:
				Kit.box(n, Vector3(0.5, 0.45, hd), Vector3(s * (hw - 0.6), 0.23, hd * 0.2), Kit.mat(Color("8a6748")), true)
		"masjid":
			for z in int(hd * 2.0 / 1.35) - 1:
				Kit.box(n, Vector3(hw * 1.8, 0.02, 1.2), Vector3(0, 0.045, -hd + 1.3 + z * 1.35), Kit.mat(Color("7c2f3d") if z % 2 == 0 else Color("8c3f49")))
		"store":
			for s: float in [-1.0, 1.0]:
				for z: float in [-hd * 0.5, hd * 0.3]:
					for k in 3:
						Kit.box(n, Vector3(1.3, 1.1, 1.3), Vector3(s * (hw - 1.3), 0.55 + (k % 2) * 1.1, z + (k / 2) * 1.4), Kit.mat([Color("b08d5e"), Color("a17d58"), Color("c0a070")][k]), true)
			_counter(n, back, 3.0, tone)
			_shelves(n, Vector3(0, 0, -hd + 0.36), minf(hw * 1.1, 4.6), 0.0, [tone.lerp(Color("c98a2e"), 0.5), tone, Color("b08d5e")])
