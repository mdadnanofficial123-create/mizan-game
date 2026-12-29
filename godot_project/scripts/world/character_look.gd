extends RefCounted
## Makes a person from assets/ready/people and dresses them. Each file holds one skeleton and many layers.
## The layers someone wears are joined into one mesh with a colour for each layer, so a person is one draw.

const Alive := preload("res://scripts/world/alive.gd")
const Moves := preload("res://scripts/world/moves.gd")
const Rig := preload("res://scripts/world/rig.gd")
const Figure := preload("res://scripts/world/figure.gd")
const Face := preload("res://scripts/world/face.gd")

## Pictures: [set, place in the set]. Set 0 is none, 1 skin.png, 2 cloth.png, 3 hair.png. The order is that of tools/blender/packs.py.
const CLOTH := {"shirt": [2, 1], "striped": [2, 0], "jeans": [2, 1], "jacket": [2, 2], "tee": [2, 3], "overalls": [2, 4], "suit": [2, 5], "sweater": [2, 6], "polo": [2, 7], "wool": [2, 8],
	"brown": [2, 9], "black": [2, 10], "sneaker": [2, 11], "weave": [2, 12]}
const HAIR := ["short01", "short02", "short03", "short04", "afro01", "bob01", "bob02", "ponytail01", "braid01", "long01"]
## The names of hairstyles in looks and saves, and the hair that belongs to them. "" is a shaved head.
const STYLES := {"buzz": "", "thin": "", "short": "short01", "side": "short03", "curly": "short02", "sleek": "short04", "afro": "afro01", "long": "long01", "bun": "ponytail01", "ponytail": "ponytail01", "braid": "braid01", "bob": "bob01", "round": "bob02"}
const EYE_TONES := ["#4a2f1a", "#6a4526", "#6a7076", "#5c6b3a", "#3e5a54", "#3a5a8a", "#7aa0c0", "#2a4a9a", "#a8c4d8"]
const BROWS_M := [9, 12, 8, 2, 1]
const BROWS_F := [5, 11, 10, 4, 7]
const EYES := ["#4a2f1a", "#5d3c20", "#39251a", "#6b5a34", "#3e4a3a"]

const FACES := ["a", "b", "c", "d", "e", "f"]
const FAR := [0.004, 0.010, 0.022, 0.045]  # How far off a corner may be, in metres, for each simpler version of a person.

## Clothes that cover others, in the order of COVERS in tools/people_weights.py.
const SLEEVES := ["abaya", "thobe", "kurta", "thobe_trim", "kurta_trim", "shirt", "sweater", "jacket", "jacket_shirt", "suit", "suit_shirt"]
const COVERS := ["abaya", "thobe", "kurta", "shirt", "tee", "polo", "sweater", "jacket", "suit", "overalls", "vest", "apron", "scarf"]
const APRONS := ["#d8c9a8", "#38424f", "#7c2f3d"]  # Canvas, dark blue, red: the first that stands out from what is worn beneath.

static var _bodies := {}
static var _meshes := {}
static var _bent := {}  # Layers of a fuller, thinner or stronger body.
static var _materials: Array[ShaderMaterial] = []

static func body_name(kind: String, look: Dictionary) -> String:
	return kind + ("_f" if look.get("female", false) else "_m")

## A new person, standing idle.
static func person(kind: String, look: Dictionary) -> Node3D:
	var body := body_name(kind, look)
	var data := _body(body)
	# Flags 0: a normal copy would open the file again and bring every layer back.
	var model := (data["rig"] as Node3D).duplicate(0) as Node3D
	model.name = "Person"
	var sk := skeleton_of(model)
	sk.set_meta("body", body)
	model.set_meta("kind", kind)
	model.set_meta("skeleton", sk)
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	mi.skin = data["skin"]
	sk.add_child(mi)
	mi.skeleton = NodePath("..")
	if data["parts"].has("stick"):
		var stick := MeshInstance3D.new()
		stick.name = "Stick"
		stick.skin = data["skin"]
		stick.mesh = _merged(body, [["stick", Color("6b452b"), CLOTH["weave"]]])
		sk.add_child(stick)
		stick.skeleton = NodePath("..")
	var anim := AnimationPlayer.new()
	anim.name = "AnimationPlayer"
	model.add_child(anim)
	anim.add_animation_library("", Moves.library(model, sk))
	var face := Face.new()
	face.name = "Face"
	model.add_child(face)
	face.setup(sk)
	var alive := Alive.new()
	alive.name = "Alive"
	sk.add_child(alive)
	alive.setup(sk)
	model.set_meta("alive", alive)
	alive.take_stick(sk.get_node_or_null("Stick"))
	alive._clips = anim
	apply(model, kind, look)
	return model

## Changes what somebody wears. The body must be the same age and sex.
static func apply(model: Node3D, kind: String, look: Dictionary) -> void:
	var sk := skeleton_of(model)
	model.set_meta("look", look)
	(sk.get_node("Body") as MeshInstance3D).mesh = _merged(body_name(kind, look), layers(kind, look), look.get("shape", Vector2.ZERO))

## Which layers this look needs, and the colour of each.
static func layers(kind: String, look: Dictionary) -> Array:
	var f: bool = look.get("female", false)
	var bare: bool = look.get("bare", false)
	var child := kind == "child"
	var elder := kind == "elder"
	var pick := absi(hash([look.get("skin"), look.get("hair"), look.get("top"), look.get("thobe"), look.get("scarf"), look.get("pants")]))
	var face: String = look.get("face", FACES[pick % FACES.size()])
	var skin := Color(str(look.get("skin", "#bd8a64")))
	var hair := Color(str(look.get("hair", "#c9c7c2" if elder else "#2c1f18")))
	# The picture of the skin: man or woman, age, and which of three; darker skin has one of its own.
	var age := 2 if elder else (1 if kind == "adult" and pick % 3 != 0 else 0)
	var skin_pic := [1, (9 if f else 0) + age * 3 + (2 if skin.get_luminance() < 0.36 else pick % 2)]
	var shade := hair.darkened(0.12 if elder else 0.1).lerp(skin, 0.25)
	var out := [["head_" + face, skin, skin_pic], ["mouth_" + face, Color("e2d9c8"), [0, 0]], ["lash1" if f else "lash4", Color("1c1310").lerp(skin, 0.25 if f else 0.6), [3, 12]],
		["brow%d" % (BROWS_F if f else BROWS_M)[(pick / 11) % 5], shade, [3, 12]]]
	var eyes := _eyes(Color(str(look.get("eyes", EYES[(pick / 3) % EYES.size()]))))
	var shoe := Color(str(look.get("shoe", ["#241f1c", "#4f3524", "#b9b5ab", "#33312d"][(pick / 7) % (4 if str(look.get("wear", "")) != "suit" else 2)])))
	var sporty := not f and not look.has("thobe") and shoe.get_luminance() > 0.3
	for s: String in ["_L", "_R"]:
		out.append_array([["eye" + s, Color.WHITE, [1, 18, eyes]], ["hand" + s, skin, skin_pic]])
		if look.get("barefoot", false):
			out.append(["foot" + s, skin, skin_pic])
		else:
			out.append_array([["sneaker" + s, shoe, CLOTH["sneaker"]] if sporty else ["shoe" + s, shoe, CLOTH["brown" if pick % 2 else "black"]], ["sock" + s, Color("4a4845") if pick % 2 else Color("b9b4aa"), CLOTH["brown"]]])
	# Head.
	var head: String = look.get("head", "kufi" if look.has("kufi") else "")
	var style := ""
	if f and not bare:
		out.append(["scarf", Color(str(look.get("scarf", "#e9dcc6"))), CLOTH["weave"]])
	elif f:
		style = str(look.get("hairstyle", ["long", "bun", "braid", "bob"][pick % 4]))
	else:
		if head != "" and not bare:
			out.append([head, Color(str(look.get("head_color", look.get("kufi", "#f4efe4")))), CLOTH["weave"] if head != "cap" else [0, 0]])
		else:
			style = str(look.get("hairstyle", ("thin" if pick % 2 else "sleek") if elder else ["short", "side", "curly", "sleek"][(pick / 5) % 4]))
		var beard: String = look.get("beard", "full" if elder else "")
		if beard != "" and not child:
			out.append(["beard_" + beard, hair, [3, 10 if beard == "long" else 11] if beard in ["long", "moustache"] else [0, 0], skin])
	if STYLES.get(style, "") != "":
		out.append(["hair_" + STYLES[style], hair, [3, HAIR.find(STYLES[style])]])
	if look.get("glasses", false):
		out.append(["glasses%d" % (pick % 2 + 1), Color("22252a"), [0, 0]])
	# Clothes.
	var top := Color(str(look.get("thobe", look.get("top", "#c98a2e" if child else "#6b5a45"))))
	var pants := Color(str(look.get("pants", "#35618e" if child else "#45443a")))
	var weave: Array = CLOTH["weave"]
	var wear: String = look.get("wear", "thobe" if look.has("thobe") or (f and child) else ("abaya" if f else "shirt"))
	var over := str(look.get("vest", "")) != "" or str(look.get("apron", "")) != "" or str(look.get("bag", "")) != ""
	if wear == "shirt" and str(look.get("jacket", "")) != "":
		wear = "jacket"
	elif wear == "shirt" and not f and not over and not look.has("face"):  # Passers-by do not all wear the same cut.
		wear = ["shirt", "striped", "sweater", "polo", "shirt", "striped", "suit" if not child else "tee", "jacket", "overalls" if kind == "adult" else "shirt"][(pick / 13) % 9]
	var arms := false
	var trousers := true
	match wear:
		"thobe", "abaya", "kurta":
			out.append([wear, top, weave])
			if not f or bare or wear == "kurta":
				out.append(["thobe_trim" if wear != "kurta" else "kurta_trim", top.lightened(0.12) if wear != "kurta" else Color(str(look.get("trim", "#cbbb98"))), weave])
			out.append(["wool", (top.darkened(0.3) if f else top) if wear != "kurta" else (pants if look.has("pants") else top.darkened(0.25)), CLOTH["wool"]])
			trousers = false
		"suit":
			out.append_array([["suit", pants, CLOTH["suit"]], ["suit_shirt", Color("e8e6e0"), CLOTH["suit"]], ["suit_trousers", pants, CLOTH["suit"]]])
			trousers = false
		"overalls":
			out.append_array([["overalls", pants, CLOTH["overalls"]], ["overalls_tee", top, CLOTH["overalls"]]])
			arms = true
			trousers = false
		"jacket":
			out.append_array([["jacket", Color(str(look.get("jacket", "#3c4238"))), CLOTH["jacket"]], ["jacket_shirt", top, CLOTH["jacket"]]])
		"striped":
			out.append(["shirt", top, CLOTH["striped"]])
		_:
			out.append([wear, top, CLOTH.get(wear, weave)])
			arms = wear in ["tee", "polo"]
	if look.get("rolled", false) and not arms:  # The sleeves are pushed up over the elbows, for wudu.
		for l: Array in out:
			if l[0] in SLEEVES:
				l.append("rolled")
		arms = true
	if arms:
		out.append_array([["arm_L", skin, skin_pic], ["arm_R", skin, skin_pic]])
	if trousers:
		out.append(["wool" if pick % 3 == 0 else "jeans", pants if not f or look.has("pants") else top.darkened(0.25), CLOTH["wool" if pick % 3 == 0 else "jeans"]])
	if str(look.get("vest", "")) != "":
		out.append_array([["vest", Color(str(look["vest"])), weave], ["vest_trim", Color("f4ecae"), weave]])
	if str(look.get("apron", "")) != "":
		var apron := Color(str(look["apron"]))
		for c: String in APRONS:
			if _alike(apron, top):  # In the colour of the shirt it would look like one torn garment.
				apron = Color(c)
		out.append(["apron", apron, weave])
	if str(look.get("bag", "")) != "" and not look.get("barefoot", false):  # Put down for wudu and prayer.
		out.append(["bag", Color(str(look["bag"])), weave])
	return out

static func _alike(a: Color, b: Color) -> bool:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length() < 0.32

## The painted eye that comes nearest to a colour.
static func _eyes(c: Color) -> int:
	var best := 0
	var least := INF
	for i in EYE_TONES.size():
		var t := Color(str(EYE_TONES[i]))
		var d := Vector3(t.r - c.r, t.g - c.g, t.b - c.b).length()
		if d < least:
			least = d
			best = i
	return best

static func skeleton_of(model: Node3D) -> Skeleton3D:
	if model.has_meta("skeleton"):
		return model.get_meta("skeleton")
	var found := model.find_children("*", "Skeleton3D", true, false)
	return found[0] if found.size() > 0 else null

## The shoes that go with these clothes, as a thing that can stand by the door: [name, colour].
static func footwear(model: Node3D) -> Array:
	var look: Dictionary = (model.get_meta("look") as Dictionary).duplicate()
	look.erase("barefoot")
	for l: Array in layers(model.get_meta("kind"), look):
		if l[0] in ["shoe_L", "sneaker_L"]:
			return ["shoes" if l[0] == "shoe_L" else "trainers", l[1]]
	return ["shoes", Color("241f1c")]

## Shoes come off for wudu and in the masjid. Where they stand at the door ("unshod", see systems/shoes.gd) nobody gets them on again.
## `soon`: it is worked out bit by bit over the next pictures, see sew(). For people other than the player.
static func shoes(model: Node3D, on: bool, soon := false) -> void:
	on = on and not model.get_meta("unshod", false)
	var look: Dictionary = (model.get_meta("look") as Dictionary).duplicate()
	if look.get("barefoot", false) == on:
		look["barefoot"] = not on
		if soon:
			model.set_meta("look", look)
			_sewing.append([model, look, _job(body_name(model.get_meta("kind"), look), layers(model.get_meta("kind"), look), look.get("shape", Vector2.ZERO))])
		else:
			apply(model, model.get_meta("kind"), look)

static func height(model: Node3D) -> float:
	return Rig.HEIGHT[skeleton_of(model).get_meta("body")]

## True while this layer is worn, such as "kufi" or "thobe".
static func wears(model: Node3D, layer: String) -> bool:
	return layers(model.get_meta("kind"), model.get_meta("look")).any(func(l: Array) -> bool: return l[0] == layer)

static func idle(model: Node3D) -> void:
	var anim := model.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if anim:
		anim.play("idle")
		anim.seek(randf() * 3.0)

static func talk(model: Node3D, on: bool) -> void:
	if model and model.has_node("Face"):
		model.get_node("Face").talking = on

## The elder's walking stick is set aside during salah. Who has lost it gets no second one from here: see belongings.gd.
static func show_stick(model: Node3D, shown: bool) -> void:
	var stick := skeleton_of(model).get_node_or_null("Stick") as MeshInstance3D
	if stick:
		stick.visible = shown and not (model.get_parent() != null and model.get_parent().get_meta("no_stick", false))

## A holder that follows a bone but is placed in model space, with model-aligned axes.
static func attach(model: Node3D, bone: String, model_pos: Vector3) -> Node3D:
	var sk := skeleton_of(model)
	var at := BoneAttachment3D.new()
	at.bone_name = bone
	sk.add_child(at)
	var holder := Node3D.new()
	holder.transform = sk.get_bone_global_rest(sk.find_bone(bone)).affine_inverse() * Transform3D(Basis.IDENTITY, model_pos)
	at.add_child(holder)
	return holder

# --- Building ----------------------------------------------------------------

static func _body(body: String) -> Dictionary:
	if _bodies.has(body):
		return _bodies[body]
	var rig := (load("res://assets/ready/people/%s.glb" % body) as PackedScene).instantiate() as Node3D
	var sk := skeleton_of(rig)
	var parts := {}
	var skin: Skin
	for mi: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
		skin = mi.skin
		parts[String(mi.name).replace(".", "_")] = mi.mesh  # Worked out when somebody first wears it.
		mi.get_parent().remove_child(mi)
		mi.free()
	_bodies[body] = {"rig": rig, "parts": parts, "skin": skin, "bones": sk.get_bone_count(), "pull": _pull(body), "hid": _hid(body)}
	return _bodies[body]

static func _part(body: String, layer: String) -> Array:
	var parts: Dictionary = _body(body)["parts"]
	if parts[layer] is ArrayMesh:
		parts[layer] = _layer(parts[layer], _body(body)["pull"].get(layer, []), _body(body)["hid"].get(layer, {}), layer in ["apron", "vest", "vest_trim", "abaya", "thobe"])
	return parts[layer]

## Where the bones pull at the clothes more evenly than in the model, so that nothing tears in a deep pose (tools/people_weights.py):
## {layer: [places of the corners, where they go, four bones for each, the share of each]}.
static func _pull(body: String) -> Dictionary:
	var out := {}
	var d := FileAccess.get_file_as_bytes("res://assets/ready/people/%s_pull.bin" % body)
	var at := 0
	while at < d.size():
		var n := d.decode_u32(at + 16)
		var from := at + 20
		out[d.slice(at, at + 16).get_string_from_ascii()] = [d.slice(from, from + n * 12).to_float32_array(), d.slice(from + n * 12, from + n * 24).to_float32_array(),
			d.slice(from + n * 24, from + n * 40).to_int32_array(), d.slice(from + n * 40, from + n * 56).to_float32_array()]
		at = from + n * 56
	return out

## Which corners of a cloth lie beneath another cloth: {layer: {place of the corner: a bit for each of COVERS}}.
static func _hid(body: String) -> Dictionary:
	var out := {}
	var d := FileAccess.get_file_as_bytes("res://assets/ready/people/%s_hid.bin" % body)
	var at := 0
	while at < d.size():
		var n := d.decode_u32(at + 16)
		var from := at + 20
		var f := d.slice(from, from + n * 12).to_float32_array()
		var bits := d.slice(from + n * 12, from + n * 16).to_int32_array()
		var of := {}
		for k in n:
			of[Vector3(f[k * 3], f[k * 3 + 1], f[k * 3 + 2])] = bits[k]
		out[d.slice(at, at + 16).get_string_from_ascii()] = of
		at = from + n * 16
	return out

## Leaves out the faces that lie wholly beneath what is worn over them, so that they cannot come through in any pose.
static func _seen(ix: PackedInt32Array, bits: PackedInt32Array, worn: int) -> PackedInt32Array:
	if bits.is_empty() or worn == 0:
		return ix
	var out := ix.duplicate()
	var k := 0
	for i in range(0, ix.size(), 3):
		if not (bits[ix[i]] & worn and bits[ix[i + 1]] & worn and bits[ix[i + 2]] & worn):
			out[k] = ix[i]
			out[k + 1] = ix[i + 1]
			out[k + 2] = ix[i + 2]
			k += 3
	out.resize(k)
	return out

## The light on a cloth that was laid anew.
static func _shade_anew(a: Array) -> void:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var sum := {}
	for i in range(0, ix.size(), 3):
		var n := (v[ix[i + 2]] - v[ix[i]]).cross(v[ix[i + 1]] - v[ix[i]])
		for k in 3:
			var key := v[ix[i + k]].snappedf(0.0005)
			sum[key] = sum.get(key, Vector3.ZERO) + n
	var was: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for i in v.size():
		var n: Vector3 = sum.get(v[i].snappedf(0.0005), Vector3.ZERO)
		if n.length_squared() > 1e-16:
			was[i] = n.normalized()
	a[Mesh.ARRAY_NORMAL] = was

static func _ease(a: Array, pull: Array) -> void:
	var where := {}
	var places: PackedFloat32Array = pull[0]
	for k in places.size() / 3:
		where[Vector3(places[k * 3], places[k * 3 + 1], places[k * 3 + 2])] = k
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var share: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	for i in v.size():
		var k: int = where.get(v[i], -1)
		if k >= 0:
			v[i] = Vector3(pull[1][k * 3], pull[1][k * 3 + 1], pull[1][k * 3 + 2])
			for q in 4:
				bones[i * 4 + q] = pull[2][k * 4 + q]
				share[i * 4 + q] = pull[3][k * 4 + q]
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_BONES] = bones
	a[Mesh.ARRAY_WEIGHTS] = share

## The corners of a layer, its simpler versions for far away, and how it fits the other faces.
static func _layer(mesh: ArrayMesh, pull: Array, hid: Dictionary, laid: bool) -> Array:
	var a := mesh.surface_get_arrays(0)
	var bits := PackedInt32Array()
	if not hid.is_empty():
		for p: Vector3 in a[Mesh.ARRAY_VERTEX]:
			bits.append(hid.get(p, 0))
	if not pull.is_empty():
		_ease(a, pull)
		if laid:
			_shade_anew(a)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var im := ImporterMesh.new()
	var plain := []
	plain.resize(Mesh.ARRAY_MAX)
	for k: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_INDEX]:
		plain[k] = a[k]
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, plain)
	im.generate_lods(60.0, 25.0, [])
	var far := []
	for i in im.get_surface_lod_count(0):
		far.append([im.get_surface_lod_size(0, i), im.get_surface_lod_indices(0, i)])
	far.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	a.append(far)
	var fits := {}
	if mesh.get_blend_shape_count() > 0:
		var shapes := mesh.surface_get_blend_shape_arrays(0)
		for i in shapes.size():
			var to: PackedVector3Array = (shapes[i] as Array)[Mesh.ARRAY_VERTEX]
			if mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE:
				for k in to.size():
					to[k] += v[k]
			fits[String(mesh.get_blend_shape_name(i))] = to
	a.append(fits)
	a.append(bits)
	return a

static func _vertices(body: String, layer: String, shape: Vector2, face: String) -> PackedVector3Array:
	var a := _part(body, layer)
	var v: PackedVector3Array = (a[Mesh.ARRAY_MAX + 1] as Dictionary).get(face, a[Mesh.ARRAY_VERTEX])
	if shape == Vector2.ZERO:
		return v
	var key := "%s %s %s %s" % [body, layer, shape, face]
	if not _bent.has(key):
		var b := a.duplicate()
		b[Mesh.ARRAY_VERTEX] = v
		_bent[key] = Figure.bend(body, skeleton_of(_body(body)["rig"]), layer, b, shape.x, shape.y, Rig.HEIGHT[body])
	return _bent[key]

static func _merged(body: String, list: Array, shape := Vector2.ZERO) -> ArrayMesh:
	var job := _job(body, list, shape)
	while not _stitch(job):
		pass
	return job["mesh"]

static var _sewing := []  # [model, look, job]: clothes that are being changed over several pictures.

## Goes on with them for so many microseconds. Joining a whole person took 10 to 23 ms in one picture. Called by crowd.gd.
static func sew(room: int) -> void:
	var stop := Time.get_ticks_usec() + room
	while not _sewing.is_empty() and Time.get_ticks_usec() < stop:
		if not is_instance_valid(_sewing[0][0]):
			_sewing.pop_front()
		elif _stitch(_sewing[0][2]):
			var done: Array = _sewing.pop_front()
			if is_same(done[0].get_meta("look"), done[1]):  # Else they have changed again since.
				(skeleton_of(done[0]).get_node("Body") as MeshInstance3D).mesh = done[2]["mesh"]

## The joined body as work that can be done in steps: one layer at a time.
static func _job(body: String, list: Array, shape: Vector2) -> Dictionary:
	var key := body + str(list) + ("" if shape == Vector2.ZERO else str(shape))
	if _meshes.has(key):
		return {"mesh": _meshes[key], "done": true}
	var face := "a"
	var solid := []
	var hairs := []  # Hair is drawn on its own, because its shader cuts it up into single hairs.
	for l: Array in list:
		if str(l[0]).begins_with("head_"):
			face = str(l[0]).right(1)
		(hairs if str(l[0]).left(4) in ["hair", "bear", "brow", "lash"] else solid).append(l)
	var groups := []
	for k in 2:
		var group: Array = [solid, hairs][k]
		if not group.is_empty():
			groups.append({"list": group, "hair": k, "next": 0})
	return {"mesh": ArrayMesh.new(), "done": false, "key": key, "body": body, "shape": shape, "face": face, "groups": groups}

## One step of it. True when the body is ready.
static func _stitch(job: Dictionary) -> bool:
	if job["done"]:
		return true
	if not job["groups"].is_empty():
		var g: Dictionary = job["groups"][0]
		if g["next"] == 0:
			_lay_out(g)
		if g["next"] < g["list"].size():
			_add_layer(g, job["body"], g["list"][g["next"]], job["shape"], job["face"])
			g["next"] += 1
		else:
			_surface(job["mesh"], g)
			job["groups"].pop_front()
		return false
	# Room for raised arms and prayer, which reach past the standing shape.
	job["mesh"].custom_aabb = AABB(Vector3(-1.1, -0.2, -1.1), Vector3(2.2, 2.6, 2.2))
	_meshes[job["key"]] = job["mesh"]
	job["done"] = true
	return true

## How rough a layer is. The shader also tells by this number what a layer is made of.
static func _rough(layer: String) -> float:
	for k: String in ["iris", "pupil", "eye"]:
		if layer.begins_with(k):
			return 0.15
	for k: String in ["glasses", "mouth"]:
		if layer.begins_with(k):
			return 0.3
	for k: String in ["head_", "hand", "arm_", "foot", "calf"]:
		if layer.begins_with(k):
			return 0.55
	return 0.6 if layer.begins_with("shoe") or layer.begins_with("stick") else 0.85

static func _lay_out(g: Dictionary) -> void:
	g.merge({"v": PackedVector3Array(), "made": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "uv": PackedVector2Array(),
		"pic": PackedVector2Array(),  # Which picture: the set and the place in it.
		"b": PackedInt32Array(), "w": PackedFloat32Array(), "ix": PackedInt32Array(), "far": [], "worn": 0})
	for k in FAR:
		g["far"].append(PackedInt32Array())
	for l: Array in g["list"]:
		if l[0] in COVERS:
			g["worn"] |= 1 << COVERS.find(l[0])

static func _add_layer(g: Dictionary, body: String, l: Array, shape: Vector2, face: String) -> void:
	var layer: String = l[0]
	if not _body(body)["parts"].has(layer):
		push_error("No layer %s in %s" % [layer, body])
		return
	var worn: int = g["worn"]
	var a := _part(body, layer)
	var first: int = g["v"].size()
	g["v"].append_array(_vertices(body, layer, shape, face))
	g["made"].append_array(a[Mesh.ARRAY_VERTEX])
	g["n"].append_array(a[Mesh.ARRAY_NORMAL])
	g["b"].append_array(a[Mesh.ARRAY_BONES])
	g["w"].append_array(a[Mesh.ARRAY_WEIGHTS])
	if l.size() > 3 and l[3] is String:
		_push_up(g, body, first)
	var color: Color = (l[1] as Color).srgb_to_linear()
	var tint: PackedColorArray = (a[Mesh.ARRAY_COLOR] as PackedColorArray).duplicate()
	var rough := _rough(layer)
	for i in tint.size():
		var t := tint[i] * color
		t.a = rough
		tint[i] = t
	if l.size() > 3 and l[3] is Color and a[Mesh.ARRAY_TEX_UV] != null:  # At the edge of a short beard the skin shows between the hairs.
		var under: Color = (l[3] as Color).srgb_to_linear() * 0.8
		var dense: PackedVector2Array = (a[Mesh.ARRAY_TEX_UV] as PackedVector2Array).duplicate()
		for i in dense.size() if layer != "beard_stubble" else 0:  # Hairs stand closer from the edge inwards, not at once as one dark patch.
			if dense[i].x < 0.0:
				dense[i].x = -1.0 - 0.72 * pow(clampf(-dense[i].x - 1.0, 0.0, 1.0), 1.5)
		a[Mesh.ARRAY_TEX_UV] = dense
		for i in tint.size():
			if dense[i].x < 0.0:
				var t := under.lerp(tint[i], clampf((-dense[i].x - 1.0) * 3.4, 0.0, 1.0))
				t.a = rough
				tint[i] = t
	g["c"].append_array(tint)
	var where: Array = l[2]
	var at := PackedVector2Array()
	if a[Mesh.ARRAY_TEX_UV] == null:
		at.resize(tint.size())
	elif where.size() > 2:  # Nine eyes share one picture.
		at = Transform2D(0.0, Vector2(int(where[2]) % 3, int(where[2]) / 3) / 3.0) * (a[Mesh.ARRAY_TEX_UV] as PackedVector2Array)
	else:
		at = a[Mesh.ARRAY_TEX_UV]
	g["uv"].append_array(at)
	var which := PackedVector2Array()
	which.resize(tint.size())
	which.fill(Vector2(where[0], where[1]))
	if worn:
		_give_way(which, body, layer, worn, a)
	g["pic"].append_array(which)
	var bits: PackedInt32Array = a[Mesh.ARRAY_MAX + 2]
	if layer.begins_with("arm_") and g["list"].any(func(o: Array) -> bool: return o.size() > 3 and o[3] is String):
		bits = _uncovered(body, a[Mesh.ARRAY_VERTEX], bits)
	g["ix"].append_array(_moved(_seen(a[Mesh.ARRAY_INDEX], bits, worn), first))
	for k in FAR.size():
		var best: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for f: Array in a[Mesh.ARRAY_MAX]:
			if f[0] <= FAR[k]:
				best = f[1]
		g["far"][k].append_array(_moved(_seen(best, bits, worn), first))

## How far a layer gives way in depth to what is worn over it, corner by corner: metres, kept in the fraction of the number of its picture.
## Not at the feet and, under short things, not below the knee: there it would sink into the ground or into a chair.
## A gown only below the hip: further up there is skin beneath it, which does not give way.
static func _give_way(which: PackedVector2Array, body: String, layer: String, worn: int, a: Array) -> void:
	var on := func(names: Array) -> bool: return names.any(func(n: String) -> bool: return worn & (1 << COVERS.find(n)) != 0)
	var legs := layer in ["wool", "jeans", "suit_trousers"]
	var far := 0.0
	var gown: bool = on.call(["abaya", "thobe"])
	if legs:
		far = (0.07 if gown or on.call(["kurta"]) else 0.0) + (0.05 if on.call(["apron"]) else 0.0)
	elif layer in ["kurta", "thobe", "abaya"] and on.call(["apron"]):
		far = 0.04
	if far == 0.0:
		return
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var tall: float = (_arms(body)[0][0] as Vector3).y / 0.82
	var low := (0.06 if gown else 0.20) * tall
	for i in v.size():
		which[i].y += far * (clampf((v[i].y - low) / (0.07 * tall), 0.0, 1.0) if legs else clampf((0.50 * tall - v[i].y) / (0.06 * tall), 0.0, 1.0))

const FOLD := 0.045  # So far above the elbow a sleeve ends that is pushed up, in metres.
const BUNCH := 0.060  # And so wide is the cloth that gathers there.

## [shoulder, elbow, wrist, bone of the upper arm, all bones below it] of both arms as the skin counts its bones.
static func _arms(body: String) -> Array:
	var b := _body(body)
	if not b.has("arms"):
		var sk := skeleton_of(b["rig"])
		var skin: Skin = b["skin"]
		var binds := {}
		for i in skin.get_bind_count():
			binds[str(skin.get_bind_name(i)) if skin.get_bind_name(i) != &"" else sk.get_bone_name(skin.get_bind_bone(i))] = i
		b["arms"] = []
		for side: String in [".L", ".R"]:
			var at := func(bone: String) -> Vector3: return sk.get_bone_global_rest(sk.find_bone(bone + side)).origin
			var below := {}
			var todo := [sk.find_bone("forearm" + side)]
			while not todo.is_empty():
				var i: int = todo.pop_back()
				below[binds.get(sk.get_bone_name(i), -1)] = true
				todo.append_array(Array(sk.get_bone_children(i)))
			b["arms"].append([at.call("upper_arm"), at.call("forearm"), at.call("hand"), binds["upper_arm" + side], below])
	return b["arms"]

## Pushes a sleeve up: what lay round the forearm gathers in folds above the elbow and goes with the upper arm.
static func _push_up(g: Dictionary, body: String, first: int) -> void:
	var v: PackedVector3Array = g["v"]
	var nn: PackedVector3Array = g["n"]
	var bones: PackedInt32Array = g["b"]
	var share: PackedFloat32Array = g["w"]
	for arm: Array in _arms(body):
		var elbow: Vector3 = arm[1]
		var up := ((arm[0] as Vector3) - elbow).normalized()
		var down := ((arm[2] as Vector3) - elbow).normalized()
		var long := ((arm[2] as Vector3) - elbow).length()
		for i in range(first, v.size()):
			var held := 0.0
			for q in 4:
				held += share[i * 4 + q] if arm[4].has(bones[i * 4 + q]) or bones[i * 4 + q] == arm[3] else 0.0
			var s := (v[i] - elbow).dot(down)
			if held < 0.6 or s < -FOLD:
				continue
			var out := (v[i] - elbow - down * s)
			var far := out.length()
			out = (out - up * out.dot(up)).normalized()
			var k := clampf((s + FOLD) / (long + FOLD), 0.0, 1.0)
			# Three folds over one another, the hem tucked in under them.
			var wave := sin(k * PI * 5.0)
			var wide := minf(far, 0.062) if k < 0.05 else lerpf(minf(far, 0.056), 0.049, k) + 0.011 * maxf(wave, 0.0)
			v[i] = elbow + up * (FOLD + BUNCH * 0.5 * (1.0 - cos(k * PI * 2.0)) * (1.0 - 0.4 * k)) + out * (wide if k < 0.92 else 0.041)
			nn[i] = (out + up * 0.7 * cos(k * PI * 5.0)).normalized()
			for q in 4:
				bones[i * 4 + q] = arm[3] if q == 0 else 0
				share[i * 4 + q] = 1.0 if q == 0 else 0.0
	g["v"] = v
	g["n"] = nn
	g["b"] = bones
	g["w"] = share

## The skin of the arms shows from the pushed up sleeve downwards.
static func _uncovered(body: String, v: PackedVector3Array, bits: PackedInt32Array) -> PackedInt32Array:
	var out := bits.duplicate()
	for i in out.size():
		for arm: Array in _arms(body):
			var down := ((arm[2] as Vector3) - (arm[1] as Vector3)).normalized()
			if (v[i] - (arm[1] as Vector3)).dot(down) > -FOLD - 0.03 and v[i].distance_to(arm[1]) < 0.6 and signf(v[i].x) == signf((arm[1] as Vector3).x):
				out[i] = 0
	return out

static func _surface(mesh: ArrayMesh, g: Dictionary) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = g["v"]
	arrays[Mesh.ARRAY_NORMAL] = g["n"]
	arrays[Mesh.ARRAY_COLOR] = g["c"]
	arrays[Mesh.ARRAY_BONES] = g["b"]
	arrays[Mesh.ARRAY_WEIGHTS] = g["w"]
	arrays[Mesh.ARRAY_INDEX] = g["ix"]
	arrays[Mesh.ARRAY_TEX_UV] = g["uv"]
	arrays[Mesh.ARRAY_TEX_UV2] = g["pic"]
	# The standing shape goes along with every vertex, so that marks on the skin stay where they are.
	arrays[Mesh.ARRAY_CUSTOM0] = (g["made"] as PackedVector3Array).to_byte_array().to_float32_array()
	var lods := {}
	var last: int = g["ix"].size()
	for k in FAR.size():
		var some: PackedInt32Array = g["far"][k]
		if some.size() < last * 0.9:
			last = some.size()
			lods[FAR[k]] = some
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	mesh.surface_set_material(mesh.get_surface_count() - 1, _material(g["hair"]))

static func _moved(from: PackedInt32Array, by: int) -> PackedInt32Array:
	var out := from.duplicate()  # The stored layer must stay as it is.
	for i in out.size():
		out[i] += by
	return out

## A person, or a part of one, comes or goes: `k` is how much of it is gone, 0 to 1. It happens in dots, like the change of houses,
## because every see-through part would show teeth, eyes and the inside of the clothes through the face.
static func gone(m: GeometryInstance3D, k: float) -> void:
	var mesh: Mesh = m.mesh if m is MeshInstance3D else null
	var ours := false
	for s in (mesh.get_surface_count() if mesh else 0):
		var which := _materials.find(mesh.surface_get_material(s))
		if which >= 0:
			ours = true
			m.set_surface_override_material(s, _materials[which % 2 + 2] if k > 0.0 else null)
	if ours:
		m.set_instance_shader_parameter("gone", k)
	else:
		m.transparency = k  # What they carry.

static func _material(hair: int) -> ShaderMaterial:
	if _materials.is_empty():
		for file: String in ["person", "hair", "person_soft", "hair_soft"]:
			var m := ShaderMaterial.new()
			m.shader = load("res://assets/shaders/%s.gdshader" % file)
			for set_name: String in ["skin", "cloth"] if file.begins_with("person") else ["hair"]:
				m.set_shader_parameter(set_name + "_set", load("res://assets/ready/people/%s.png" % set_name))
			m.render_priority = -1 if file.begins_with("hair") else 0  # Before glass, smoke and water.
			_materials.append(m)
	return _materials[hair]
