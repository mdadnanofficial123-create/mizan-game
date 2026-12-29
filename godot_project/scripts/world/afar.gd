extends Node3D
## People far away: light figures that walk along the pavements, all of one outfit drawn at once and moved by the graphics card.
## One thing owns them, this script. Between two corners nothing is worked out: the shader knows where a figure set off, how fast and when.
## Nearer than NEAR a real person of the same kind takes over in the same place (crowd.gd `take_over`), in soft dots.
## The figures are baked by tools/people_afar.gd.

const Look := preload("res://scripts/world/character_look.gd")
const Kit := preload("res://scripts/world/kit.gd")
const MANY := 110
const NEAR := 74.0  # Metres from the eye at which a real person takes over.
const KEEP := 82.0  # Nobody turns towards the player nearer than this while no real person is free.
const EDGE := 230.0  # Farther than this they start anew somewhere else.
const FADE := 0.9
const CLOSE := 16  # So many real passers-by nearer than NEAR are enough.
const OUTFITS := {"man": "man", "student": "man", "worker": "man", "trader": "man", "thobe": "robe", "woman": "woman", "sister": "woman",
	"elder": "elder", "grandmother": "grandmother", "boy": "boy", "girl": "girl"}

var crowd: Node3D
var folk: Array[Dictionary] = []  # {like, outfit, slot, from, to, corner, last, pace, set_off, wait, on, gone}
var kinds := {}  # outfit: {"multi", "stuff", "tall", "stride", "pace"}
var now := 0.0  # Seconds; stands still with the game.
var next := 0
var likes: Array = []  # The real people without a workplace: whom they look like, and who steps in.
var rested := 0.0  # No two step in at once: each time costs a little.
var rng := RandomNumberGenerator.new()

func setup(c: Node3D) -> void:
	crowd = c
	rng.seed = 77
	likes = c.strangers.filter(func(n: Node3D) -> bool: return not n.has_meta("post") and OUTFITS.has(n.get_meta("type")))
	if likes.is_empty():
		return
	var count := {}
	for i in MANY:
		var like: Node3D = likes[i % likes.size()]
		var outfit: String = OUTFITS[like.get_meta("type")]
		count[outfit] = int(count.get(outfit, 0)) + 1
		folk.append({"like": like, "outfit": outfit, "slot": count[outfit] - 1, "pace": like.pace * rng.randf_range(0.92, 1.08), "wait": 0.0, "on": false, "gone": 0.0, "rank": rng.randf(), "from": Vector3.ZERO, "to": Vector3.ZERO, "corner": 0, "last": -1, "set_off": 0.0})
	var baked: Dictionary = FileAccess.open("res://assets/ready/people/afar.bin", FileAccess.READ).get_var()
	for outfit: String in count:
		_make(outfit, baked[outfit], count[outfit])
	for f: Dictionary in folk:
		_begin(f, true)

func _make(outfit: String, b: Dictionary, many: int) -> void:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	var which := PackedVector2Array()
	for i: int in b["wide"]:
		v.append(Vector3(0, 1, 0))
		which.append(Vector2(i, b["zone"][i]))
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = which
	a[Mesh.ARRAY_INDEX] = b["ix"]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var stuff := ShaderMaterial.new()
	stuff.shader = preload("res://assets/shaders/afar.gdshader")
	stuff.set_shader_parameter("walk", ImageTexture.create_from_image(Image.create_from_data(b["wide"], (int(b["frames"]) + 1) * 2, false, Image.FORMAT_RGBAH, b["picture"])))
	stuff.set_shader_parameter("frames", b["frames"])
	stuff.set_shader_parameter("metres", float(b["pace"]) * float(b["stride"]))
	mesh.surface_set_material(0, stuff)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.use_custom_data = true
	multi.mesh = mesh
	multi.instance_count = many
	multi.custom_aabb = AABB(Vector3(-400, -5, -400), Vector3(800, 40, 800))
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # A few dots at this distance, and dearer than the figures themselves.
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(node)
	kinds[outfit] = {"multi": multi, "stuff": stuff}

func _process(delta: float) -> void:
	now += delta
	for outfit: String in kinds:
		kinds[outfit]["stuff"].set_shader_parameter("now", now)

func _physics_process(_delta: float) -> void:
	for i in mini(8, folk.size()):  # Everybody is looked at about four times a second.
		next = (next + 1) % folk.size()
		_mind(folk[next])

func place(f: Dictionary) -> Vector3:
	if f["wait"] > 0.0:
		return f["from"]
	var way: Vector3 = f["to"] - f["from"]
	return f["from"] + way.limit_length(f["pace"] * maxf(0.0, now - f["set_off"]))

func _mind(f: Dictionary) -> void:
	if f["gone"] > 0.0:
		if now > f["gone"]:
			f["gone"] = 0.0
			f["on"] = false
			_begin(f, false)
		return
	var at := place(f)
	var eye: Vector3 = crowd.player.global_position
	var far := at.distance_to(eye)
	if f["on"] and far < NEAR:
		if _step_in(f, at) or not crowd.watched(at) or far < NEAR - 14.0:
			_leave(f)
		elif f["wait"] == 0.0 and f["last"] >= 0 and f["to"].distance_squared_to(eye) < at.distance_squared_to(eye):  # Nobody is free to take over: they turn back.
			var back: int = f["last"]
			f["last"] = f["corner"]
			_walk(f, at, back)
		return
	if far > EDGE or (f["on"] != _out(f) and not crowd.watched(at)):
		if f["on"]:
			_leave(f)
		elif _out(f):
			_begin(f, false)
		return
	if not f["on"]:
		return
	if f["wait"] > 0.0:
		if now > f["wait"]:
			_onward(f, at)
	elif at.distance_squared_to(f["to"]) < 0.01:
		_onward(f, at)

func _step_in(f: Dictionary, at: Vector3) -> bool:
	if now < rested or likes.filter(func(n: Node3D) -> bool: return n.visible and n.global_position.distance_squared_to(crowd.player.global_position) < NEAR * NEAR).size() >= CLOSE:
		return false
	rested = now + 0.25
	return crowd.take_over(f["like"], at, f["corner"])

## How many are out goes by the hour and the rain, as with the real ones.
func _out(f: Dictionary) -> bool:
	var hour: float = PrayerClock.hour
	var share := 1.0 if hour > 6.5 and hour < 20.5 else (0.45 if hour > 5.0 and hour < 22.5 else 0.12)
	return f["rank"] < share * (0.55 if crowd.rain > 0.3 else 1.0)

## Somewhere on the pavements far off, where nobody looks or so far that nobody can tell.
func _begin(f: Dictionary, first: bool) -> void:
	if not _out(f):
		_show(f, false)
		return
	var eye: Vector3 = crowd.player.global_position
	for i in 10:
		var c: int = rng.randi() % crowd.paths.corners.size()
		var at: Vector3 = crowd.paths.corner(c)
		var far := at.distance_to(eye)
		if far > NEAR + 12.0 and far < EDGE - 20.0 and (first or not crowd.watched(at)):
			f["on"] = true
			f["last"] = -1
			f["corner"] = c
			_onward(f, at)
			if first and f["wait"] == 0.0:
				f["set_off"] = now - rng.randf() * f["from"].distance_to(f["to"]) / f["pace"]
				_show(f, true)
			return
	_show(f, false)

## From this corner to one of the next, not back where they came from. Over a road only while people may walk.
func _onward(f: Dictionary, at: Vector3) -> void:
	var here: int = f["corner"]
	var eye: Vector3 = crowd.player.global_position
	var ways := Array(crowd.paths.map.get_point_connections(here)).filter(func(c: int) -> bool: return c < crowd.paths.corners.size() and c != f["last"])
	var away := ways.filter(func(c: int) -> bool: return crowd.paths.corner(c).distance_to(eye) > KEEP)
	if not away.is_empty() and rng.randf() < 0.6:
		ways = away
	if ways.is_empty():
		ways = [f["last"]] if f["last"] >= 0 else []
	if ways.is_empty():
		return
	var c: int = ways[rng.randi() % ways.size()]
	var guard: Variant = crowd.paths._guard(crowd.paths.corners[here], crowd.paths.corners[c])
	if guard != null and not crowd.traffic.may_walk(guard):
		f["from"] = at
		f["to"] = crowd.paths.corner(c)
		f["wait"] = now + rng.randf_range(0.6, 1.4)
		_show(f, true)
		return
	f["last"] = here
	_walk(f, at, c)

func _walk(f: Dictionary, at: Vector3, c: int) -> void:
	var p: Vector3 = crowd.paths.corner(c)
	f["corner"] = c
	f["from"] = at
	f["to"] = p + crowd.paths.Roads.right_of((p - at).normalized()) * crowd.paths.KEEP_RIGHT
	f["set_off"] = now
	f["wait"] = 0.0
	_show(f, true)

func _leave(f: Dictionary) -> void:
	f["gone"] = now + FADE
	_show(f, true)

func _show(f: Dictionary, on: bool) -> void:
	var multi: MultiMesh = kinds[f["outfit"]]["multi"]
	f["on"] = on
	if not on:
		multi.set_instance_transform(f["slot"], Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -50, 0)))
		return
	var way: Vector3 = f["to"] - f["from"]
	var size: Vector3 = f["like"].model.scale
	var stands: bool = f["wait"] > 0.0
	multi.set_instance_transform(f["slot"], Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)).scaled_local(size), f["from"]))
	var look: Dictionary = f["like"].model.get_meta("look")
	var top := Color(str(look.get("thobe", look.get("top", "#6b5a45")))).srgb_to_linear()
	var pants := Color(str(look.get("pants", top.darkened(0.3).linear_to_srgb().to_html(false)))).srgb_to_linear()
	var head := Color(str(look.get("scarf", look.get("head_color", "#f4efe4") if look.get("head", "") != "" else look.get("hair", "#2c1f18")))).srgb_to_linear()
	var skin := Color(str(look.get("skin", "#bd8a64"))).srgb_to_linear()
	top.a = f["gone"]
	multi.set_instance_color(f["slot"], top)
	multi.set_instance_custom_data(f["slot"], Color(_pack(pants, skin), _pack(head, skin, true), f["set_off"], 0.0 if stands else f["pace"]))

## A colour and half of a second one in one number that a fraction of 24 bits holds exactly.
static func _pack(c: Color, skin: Color, second := false) -> float:
	var r := func(x: float) -> int: return clampi(roundi(sqrt(x) * 31.0), 0, 31)
	return float(r.call(c.r) + r.call(c.g) * 32 + r.call(c.b) * 1024 + (r.call(skin.r) if second else r.call((skin.g + skin.b) * 0.5)) * 32768)
