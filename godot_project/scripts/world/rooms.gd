extends RefCounted
## Buildings with a ground floor you can walk into. One call makes the walls, the door, the furniture
## of its kind, the light, and the person who works there. The door side is 0: +Z, 1: +X, 2: -Z, 3: -X.

const Kit := preload("res://scripts/world/kit.gd")
const Joinery := preload("res://scripts/world/joinery.gd")
const Interiors := preload("res://scripts/world/interiors.gd")
const ShopDoor := preload("res://scripts/world/shop_door.gd")
const ShopNames := preload("res://scripts/world/shop_names.gd")
const H := 3.4

static var shops: Dictionary = GameState.load_json("res://data/shops.json")
static var shelves: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/shelves.json"))  # What stands beside the things for sale.
static var selling := []  # What the shop being built has for sale.
static var plain := []  # What stands on its shelves: the same, or what such a place has lying about.

## `info`: {id, name, kind, color, sign, floors, high (whole height, instead of floors), plain (no sign or canopy), keeper (type), who, hours, sells}
## How much of a building people come into: width and depth. The rest lies behind a wall, as a store that is always shut.
const ROOMY := {"shop": Vector2(11, 8), "cafe": Vector2(10, 8.4), "books": Vector2(16, 12), "office": Vector2(14, 9.6), "tailor": Vector2(9, 8), "shoes": Vector2(9, 8), "flowers": Vector2(9, 7.5),
	"barber": Vector2(10.6, 8.4), "station": Vector2(14, 11.4), "ward": Vector2(20, 13), "class": Vector2(14.4, 12)}

static func build(w: Node3D, c: Vector3, wide: float, deep: float, side: int, info: Dictionary) -> void:
	info["name"] = ShopNames.of(info["id"], info["name"])
	if not info.has("hours"):  # One place says when a shop is open: here, for its door, its keeper, its counter and its light.
		info["hours"] = shops.get(info["id"], {}).get("hours", [7, 21])
	var front: Vector3 = c
	var yaw := side * PI / 2.0
	var turn := Basis(Vector3.UP, yaw)
	var size := Vector2(wide, deep) if side % 2 == 0 else Vector2(deep, wide)
	var paint := Kit.mat(Color(info.get("color", "d8cdb8")))
	var at := func(x: float, z: float) -> Vector3: return c + turn * Vector3(x, 0, z)
	var hw := wide / 2.0
	var hd := deep / 2.0
	front = at.call(0, hd)
	var gaps := [Vector2(hw - 1.1, 2.2)]
	if wide >= 6.5:
		var ww := 2.2 if wide >= 9.0 else hw - 1.95
		var mid := 3.0 if wide >= 9.0 else 1.5 + ww / 2.0
		gaps = [Vector2(hw - mid - ww / 2.0, ww), Vector2(hw - 1.1, 2.2), Vector2(hw + mid - ww / 2.0, ww)]
		for x: float in [-mid, mid]:
			var p: Vector3 = at.call(x, hd)
			Kit.box(w, Vector3(ww, 0.8, 0.25) if side % 2 == 0 else Vector3(0.25, 0.8, ww), p + Vector3(0, 0.4, 0), paint, true)
			w.pane(Transform3D(turn, p + Vector3(0, 1.6, 0)), Vector3(ww, 1.6, 0.04), "shop_" + str(info["id"]))
	w._wall(at.call(-hw, hd), at.call(hw, hd), H, paint, gaps, 0.25, 2.4)
	w._wall(at.call(-hw, -hd), at.call(hw, -hd), H, paint)
	for x: float in [-hw, hw]:
		w._wall(at.call(x, -hd), at.call(x, hd), H, paint)
	if info["kind"] not in ["masjid", "store"]:
		var stone := Color(info.get("color", "d8cdb8"))
		w.clad.append([at.call(-hw - 0.125, -hd - 0.125), at.call(hw + 0.125, -hd - 0.125), turn * Vector3(0, 0, -1), H, stone])
		for s: float in [-1.0, 1.0]:
			w.clad.append([at.call(s * (hw + 0.125), -hd - 0.125), at.call(s * (hw + 0.125), hd + 0.125), turn * Vector3(s, 0, 0), H, stone])
	# Tiles where things get wet or dirty, carpet where people sit on the ground, and boards everywhere else.
	var under := 13 if info["kind"] in ["ward", "butcher", "barber", "flowers", "cafe", "food", "grocer", "pharmacy"] else (8 if info["kind"] in ["madrasa", "masjid"] else (2 if info["kind"] in ["station", "gym", "depot", "works"] else 4))
	Joinery.ground(w, size, c, Color(info.get("floor", "bfa98a")), 0.03, under)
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
	if not info.get("plain", false) and info["kind"] != "masjid":  # The front in painted wood round the door and the windows.
		var trim := tone.lerp(Color("4a4a48"), 0.25)
		w.Facade.bay(w, "front_door", Transform3D(turn, at.call(0, hd + 0.125)), body, 0, trim)
		if wide >= 6.5:
			var ww := 2.2 if wide >= 9.0 else hw - 1.95
			var mid := 3.0 if wide >= 9.0 else 1.5 + ww / 2.0
			for x: float in [-mid, mid]:
				w.Facade.bay(w, "front_window", Transform3D(turn.scaled_local(Vector3(ww / 2.2, 1, 1)), at.call(x, hd + 0.125)), body, 0, trim)
		w.Facade.bay(w, "fascia", Transform3D(turn.scaled_local(Vector3(minf(wide, 8.8), 1, 1)), at.call(0, hd + 0.115)), body, 0, trim)
	if not info.get("plain", false):
		var hung: Vector2 = info.get("sign_at", Vector2(0.2, 3.0))  # How far out and how high.
		w.sign_board(at.call(0, hd + hung.x) + Vector3(0, hung.y, 0), yaw, info["name"], Vector2(minf(wide * 0.68, info["name"].length() * 0.40 + 0.8), 0.6), tone)
	if not info.get("plain", false):
		Kit.box(w, Vector3(3.0, 0.1, 1.2) if side % 2 == 0 else Vector3(1.2, 0.1, 3.0), at.call(0, hd + 0.6) + Vector3(0, 2.55, 0), Kit.mat(tone.darkened(0.2)))
	w._flat(Vector2(2.4, 1.4) if side % 2 == 0 else Vector2(1.4, 2.4), at.call(0, hd + 0.7), Color("8f8a81"), 0.034)
	var l := OmniLight3D.new()
	var whole := Vector2(hw, hd)
	var most: Vector2 = ROOMY.get(info["kind"], Vector2(99, 99))
	hw = minf(hw, most.x / 2.0)
	hd = minf(hd, most.y / 2.0)
	var mid := turn * Vector3(0, 0, whole.y - hd)  # The room begins at the front, where the door is.
	at = func(x: float, z: float) -> Vector3: return c + mid + turn * Vector3(x, 0, z)
	if hd < whole.y - 0.05:
		w._wall(at.call(-hw, -hd), at.call(hw, -hd), H, paint)
	else:
		hd = whole.y
	if hw < whole.x - 0.05:
		for x: float in [-hw, hw]:
			w._wall(at.call(x, -hd), at.call(x, hd), H, paint)
	else:
		hw = whole.x
	l.position = c + mid + Vector3(0, 2.9, 0)
	l.light_color = Color("ffeeda")
	l.light_energy = 1.7
	l.omni_range = maxf(hw, hd) * 1.5 + 3.0
	l.distance_fade_enabled = true
	l.distance_fade_begin = 38.0
	l.distance_fade_length = 10.0
	w.add_child(l)
	var rect := Rect2(c.x - size.x / 2.0, c.z - size.y / 2.0, size.x, size.y)
	w.rooms.append(rect)
	var door := ShopDoor.new()
	door.setup(w, Transform3D(turn, front), info, wide, rect, l, tone.lerp(Color("4a4a48"), 0.25))
	w.shop_doors[info["id"]] = door
	w.rooms_mid[info["id"]] = c + mid + Vector3(0, 0.03, 0)
	var n := Node3D.new()
	n.position = c + mid
	n.rotation.y = yaw
	n.set_meta("inside", true)
	w.add_child(n)
	var luck: int = absi(hash(str(info["id"])))
	if info["kind"] not in ["garage", "store"]:
		Joinery.stamp(n, "shell %s %s %d" % [hw, hd, luck % 12], Vector3.ZERO, 0.0, func(q: Node3D) -> void: Joinery.shell(q, hw, hd, H, tone, Vector2(0, 2.2), luck))
	# A rug, a lamp, plants and a picture, so that no room is bare.
	if info["kind"] not in ["masjid", "garage", "store", "gym", "butcher", "station", "ward", "class", "madrasa", "cafe", "flowers"]:
		var rug := Vector2(2.0, 1.3) if info["kind"] == "shop" else Vector2(minf(hw * 0.8, 3.4), minf(hd * 0.6, 2.4))
		var field: Color = [Color("8c3b3b"), Color("2f5d57"), Color("33506e"), Color("a8653a")][luck % 4]
		var band: Color = [Color("33506e"), Color("8c3b3b"), Color("b5863a"), Color("2f5d57")][luck / 4 % 4]
		Joinery.stamp(n, "rug %s %d" % [rug, luck % 16], Vector3(0, 0.036, hd - 1.0 if info["kind"] == "shop" else hd * 0.35), 0.0, func(q: Node3D) -> void: Joinery.rug(q, rug, field, band))
	for x: float in [-1.0, 1.0]:
		Joinery.pot_plant(Joinery._node(n, Vector3(x * (hw - 0.55), 0.03, hd - 0.6)), 1.25, 0.23, [Color("b5653f"), Color("e4ddcc"), Color("3f6f7a")][luck % 3])
	var lamps: Array[Node3D] = []
	if hw > 6.5 or info["kind"] in ["ward", "station", "gym", "class"]:
		var cols := maxi(2, int(hw * 2.0 / 4.0))
		var rows := maxi(2, int(hd * 2.0 / 4.0))
		for i in cols:
			for k in rows:
				lamps.append(Joinery.stamp(n, "panel lamp", Vector3(-hw + hw * 2.0 * (i + 0.5) / cols, H - 0.002, -hd + hd * 2.0 * (k + 0.5) / rows), 0.0, Joinery.panel_lamp))
	else:
		var lamp: String = ["shade", "lantern", "crown"][luck % 3]
		var hang := Joinery.stamp(n, "lamp %s" % lamp, Vector3(0, H, 0), 0.0, func(q: Node3D) -> void: Joinery.pendant(q, 0.34, lamp))
		hang.scale = Vector3(1.5, 1.0, 1.5) if hw > 4.5 else Vector3.ONE
		lamps.append(hang)
	door.hang_lamps(lamps)
	var back := -hd + 2.0  # Where the counter stands, near the back wall.
	selling = info.get("sells", shops.get(info["id"], {}).get("sells", [])).duplicate()
	Kit.shop = info["id"]
	for id: String in shelves["also"].get(info["id"], []):
		if not id in selling:
			selling.append(id)
	plain = selling if selling.size() > 0 else shelves["plain"].get(info["kind"], shelves["plain"]["shop"])
	for x: float in [] if info["kind"] in ["tailor", "butcher", "gym", "station", "ward"] else [-hw * 0.72, hw * 0.72]:
		if x < 0.0 or not Interiors.cold(selling, info["kind"], hw):
			Interiors.hang(n, ["hills", "stars", "sea", "flowers"][(luck + (1 if x > 0.0 else 0)) % 4], Vector3(x, 1.95, -hd + 0.125), 0.0, 1.0, luck)
	if info["kind"] in Interiors.KINDS:
		Interiors.furnish(w, n, info, hw, hd, back, tone)
	else:
		_furnish(w, n, info["kind"], hw, hd, back, tone)
	Interiors.fill(w, n, info["kind"], hw, hd, back, tone, selling, luck)
	if selling.size() > 0:
		Interiors.goods(n, selling, hw, hd, back, info["kind"])
	Kit.shop = ""
	var spot: Vector3 = at.call(0, back + 1.3)
	venue(w, info["id"], info["name"], spot, at.call(0, hd + 1.8), info)
	if info.has("keeper"):
		var h: Array = info["hours"]
		var p: Vector3 = at.call(0, back - 0.85)
		w.keepers.append({"id": info["id"], "type": info["keeper"], "pos": [p.x, 0.03, p.z], "yaw": rad_to_deg(yaw), "from": h[0], "to": h[1], "title": info.get("who", "shopkeeper"), "near": 60})

static func venue(w: Node3D, id: String, name_text: String, at: Vector3, door: Vector3, info := {}) -> void:
	w.venues[id] = {"id": id, "name": name_text, "at": at, "door": door, "hours": info.get("hours", [0, 24]), "who": info.get("who", ""), "kind": info.get("kind", "")}

static func _counter(n: Node3D, z: float, wide: float, tone: Color, bare := false) -> void:
	Interiors._counter(n, z, wide, tone, 0.0, bare)

static func _table(n: Node3D, p: Vector3, chairs := 2) -> void:
	var w := n.get_parent()
	var look := absi(hash(n.position.snapped(Vector3.ONE))) % 4
	var wood: Color = [Color("8a6748"), Color("a57a52"), Color("6f4d34"), Color("e4ddcc")][look]
	var cloth: Color = [Color("b5552e"), Color("3f6f7a"), Color("7c2f3d"), Color("6f7a3c")][look]
	Joinery.stamp(n, "round table %s" % wood, p + Vector3(0, 0.03, 0), 0.0, func(q: Node3D) -> void: Joinery.round_table(q, 0.46, 0.74, wood))
	for i in 2:
		var id: String = shelves["tables"][(look * 3 + i * 2 + int(absf(p.x) * 2.0)) % shelves["tables"].size()]
		Interiors.single(n, id, Transform3D(Basis(Vector3.UP, i * 1.3 + look), p + Vector3(-0.2 if i == 0 else 0.02, 0.77, -0.16 + i * 0.05 if i == 0 else -0.24)))
	for i in chairs:
		var s := 1.0 if i % 2 == 0 else -1.0
		var q := p + (Vector3(s * 0.75, 0, 0) if i < 2 else Vector3(0, 0, s * 0.75))
		var way := p - q
		Joinery.stamp(n, "chair %s %s" % [wood, cloth], q + Vector3(0, 0.03, 0), atan2(way.x, way.z), func(d: Node3D) -> void: Joinery.chair(d, Vector3(0.43, 0.92, 0.42), wood.darkened(0.1), cloth))
		if w and "seats" in w:
			w.seats.append({"pos": n.transform * (q + Vector3(0, 0.03, 0)), "yaw": n.rotation.y + atan2(way.x, way.z), "high": 0.46, "table": true})
	Interiors.single(n, "flower_vase", Transform3D(Basis(), p + Vector3(0.12, 0.77, 0.1)), 24.0, look)

## Shelves along a wall: with what is sold here, or with books.
static func _shelves(n: Node3D, p: Vector3, long: float, yaw: float, books := false) -> void:
	if not books:
		Interiors.shelf(n, p, long, yaw, plain, int(absf(p.x) * 3.0 + p.x))
		return
	var s := Vector3(long, 2.15, 0.36)
	var c := Joinery.stamp(n, "shelves %s" % snappedf(long, 0.01), p, yaw, func(q: Node3D) -> void: Joinery.bookcase(q, s, Color("7a5638")))
	Interiors.library(c, s, absi(hash(p.snapped(Vector3.ONE * 0.1))) % 1000)

static func _furnish(w: Node3D, n: Node3D, kind: String, hw: float, hd: float, back: float, tone: Color) -> void:
	match kind:
		"shop":
			_counter(n, back, minf(hw * 1.2, 4.0), tone)
			_shelves(n, Vector3(0, 0, -hd + 0.36), minf(hw * 1.1, 4.6), 0.0)
			for s: float in [-1.0, 1.0]:
				_shelves(n, Vector3(s * (hw - 0.4), 0, 0.3), hd * 1.3, -s * PI / 2.0)
		"books":
			_counter(n, back, minf(hw, 3.0), tone)
			for s: float in [-1.0, 1.0]:
				_shelves(n, Vector3(s * (hw - 0.4), 0, 0), hd * 1.6, -s * PI / 2.0, true)
			if hw > 6.0:
				for x: float in [-hw * 0.5, hw * 0.5]:
					for z: float in [-1.9, 0.5]:
						_shelves(n, Vector3(x, 0, z), 4.0, 0.0, true)
				_table(n, Vector3(0, 0, hd * 0.35), 4)
				for x: float in [-hw * 0.5, hw * 0.5]:
					var z := hd * 0.62
					var t := Joinery.stamp(n, "reading table", Vector3(x, 0.03, z), 0.0, func(q: Node3D) -> void: Joinery.reading_table(q, 3.0))
					for i in 6:
						var way := 0.0 if i < 3 else PI
						var c := Vector3(x - 0.95 + (i % 3) * 0.95, 0.03, z + (-0.78 if i < 3 else 0.78))
						Joinery.stamp(n, "reading chair", c, way, func(q: Node3D) -> void: Joinery.chair(q, Vector3(0.43, 0.92, 0.42), Joinery.WALNUT, Color("7c2f3d")))
						w.seats.append({"pos": n.transform * c, "yaw": n.rotation.y + way, "high": 0.46, "table": true})
		"cafe":
			_counter(n, back, minf(hw * 1.1, 4.0), tone, true)
			_shelves(n, Vector3(0, 0, -hd + 0.4), minf(hw * 1.2, 4.0), 0.0)
		"office":
			_counter(n, back, minf(hw * 1.3, 6.0), tone)
			for x: float in [-hw * 0.6, hw * 0.6]:
				Interiors._waiting(w, n, Vector3(x, 0, hd * 0.4), PI, tone, 4)
				for k in 2:
					var f := Interiors.piece(n, "files", Vector3(x * 1.2 + k * 0.52, 0.03, -hd + 0.46), 0.0, [Color("9aa6a8")])
			Kit.box(n, Vector3(2.4, 1.2, 0.05), Vector3(0, 1.9, -hd + 0.18), Kit.mat(Color("f1eee6")))
		"clinic":
			_counter(n, back, 3.0, tone)
			for s: float in [-1.0, 1.0]:
				for z: float in [-hd * 0.2, hd * 0.35]:
					var p := Vector3(s * (hw - 1.4), 0, z)
					var b := Joinery.stamp(n, "sick bed %s %s" % [s, tone], p + Vector3(0, 0.03, 0), 0.0, func(q: Node3D) -> void: Joinery.sick_bed(q, s, tone))
		"garage":
			_counter(n, back, 3.0, tone)
			for s: float in [-1.0, 1.0]:
				_shelves(n, Vector3(s * (hw - 0.4), 0, -hd * 0.3), hd * 0.9, -s * PI / 2.0)
			Kit.block(n, Vector3(0.62, 0.8, 0.62), Vector3(hw - 1.4, 0.4, hd - 1.2))
			for i in 4:
				Kit.put(n, Kit.lathe([Vector2(0.18, 0), Vector2(0.33, 0.0), Vector2(0.33, 0.2), Vector2(0.18, 0.2)], 14), Kit.mat(Color("22252a")), Vector3(hw - 1.4, i * 0.2, hd - 1.2))
			Kit.box(n, Vector3(1.4, 0.9, 0.6), Vector3(-hw + 1.2, 0.45, hd - 1.4), Kit.mat(Color("c23b2e"), 0.4), true)
		"hall":
			_counter(n, back, 3.0, tone)
			Kit.box(n, Vector3(hw * 1.2, 0.08, hd * 0.9), Vector3(0, 0.07, hd * 0.25), Kit.mat(tone))
			for s: float in [-1.0, 1.0]:
				var f := Joinery.stamp(n, "sofa hall %s %s" % [snappedf(hd, 0.1), tone], Vector3(s * (hw - 0.62), 0.03, hd * 0.2), -s * PI / 2.0, func(q: Node3D) -> void: Joinery.sofa(q, Vector3(hd, 0.82, 0.8), tone.lerp(Color("8a5a48"), 0.3)))
		"masjid":
			for z in int(hd * 2.0 / 1.35) - 1:
				Kit.box(n, Vector3(hw * 1.8, 0.02, 1.2), Vector3(0, 0.045, -hd + 1.3 + z * 1.35), Kit.mat(Color("7c2f3d") if z % 2 == 0 else Color("8c3f49")))
		"store":
			for s: float in [-1.0, 1.0]:
				for z: float in [-hd * 0.5, hd * 0.3]:
					for k in 3:
						Kit.box(n, Vector3(1.3, 1.1, 1.3), Vector3(s * (hw - 1.3), 0.55 + (k % 2) * 1.1, z + (k / 2) * 1.4), Kit.mat([Color("b08d5e"), Color("a17d58"), Color("c0a070")][k]), true)
			_counter(n, back, 3.0, tone)
			_shelves(n, Vector3(0, 0, -hd + 0.36), minf(hw * 1.1, 4.6), 0.0)
