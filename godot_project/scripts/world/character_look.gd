extends RefCounted
## Makes a person from assets/ready/people and dresses them. Each file holds one skeleton and many layers.
## The layers someone wears are joined into one mesh with a colour for each layer, so a person is one draw.

const Alive := preload("res://scripts/world/alive.gd")
const Moves := preload("res://scripts/world/moves.gd")
const Rig := preload("res://scripts/world/rig.gd")
const Figure := preload("res://scripts/world/figure.gd")
const Face := preload("res://scripts/world/face.gd")

const EYES := ["#4a2f1a", "#5d3c20", "#39251a", "#6b5a34", "#3e4a3a"]

static var _bodies := {}
static var _meshes := {}
static var _bent := {}  # Layers of a fuller, thinner or stronger body.
static var _material: ShaderMaterial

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
		stick.mesh = _merged(body, [["stick", Color("6b452b")]])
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
	var face: String = look.get("face", ["a", "b", "c"][pick % 3])
	var skin := Color(str(look.get("skin", "#bd8a64")))
	var hair := Color(str(look.get("hair", "#c9c7c2" if elder else "#2c1f18")))
	var out := [["head_" + face, skin], ["lips_" + face, skin.lerp(Color("a8483f"), 0.42 if f else 0.3)], ["mouth_" + face, Color("3a1614")]]
	for s: String in ["_L", "_R"]:
		out.append_array([["brow" + s + "_" + face, hair.darkened(0.2) if not elder else hair.darkened(0.12)], ["eye" + s, Color("f3efe8")], ["iris" + s, Color(str(look.get("eyes", EYES[(pick / 3) % EYES.size()])))],
			["pupil" + s, Color("120d0a")], ["lid" + s, skin.darkened(0.05)], ["lash" + s, Color("1c1310")], ["underlid" + s, skin.darkened(0.03)], ["hand" + s, skin]])
		if look.get("barefoot", false):
			out.append(["foot" + s, skin])
		else:
			var shoe := Color(str(look.get("shoe", ["#33302e", "#6a4a34", "#e6e3da", "#3a4656"][(pick / 7) % 4])))
			out.append_array([["shoe" + s, shoe], ["sole" + s, Color("d8d4cb") if shoe.get_luminance() < 0.6 else Color("8d9499")]])
	# Head.
	var head: String = look.get("head", "kufi" if look.has("kufi") else "")
	if f and not bare:
		out.append(["scarf", Color(str(look.get("scarf", "#e9dcc6")))])
	elif f:
		out.append(["hair_" + str(look.get("hairstyle", "long" if child or pick % 2 == 0 else "bun")), hair])
	else:
		if head != "" and not bare:
			out.append([head, Color(str(look.get("head_color", look.get("kufi", "#f4efe4"))))])
			out.append(["hair_buzz", hair])
		else:
			out.append(["hair_" + str(look.get("hairstyle", "thin" if elder else ["short", "side", "curly", "short"][(pick / 5) % 4])), hair])
		var beard: String = look.get("beard", "full" if elder else "")
		if beard != "" and not child:
			out.append(["beard_" + beard, hair])
	if look.get("glasses", false):
		out.append(["glasses", Color("22252a")])
	# Clothes.
	var top := Color(str(look.get("thobe", look.get("top", "#c98a2e" if child else "#6b5a45"))))
	var trim := Color(str(look.get("trim", "#2f8f9d" if child else "#cbbb98")))
	var pants := Color(str(look.get("pants", "#35618e" if child else "#45443a")))
	var wear: String = look.get("wear", "thobe" if look.has("thobe") or (f and child) else ("abaya" if f else "shirt"))
	out.append([wear, top])
	if wear in ["thobe", "abaya"]:
		out.append(["trousers", top.darkened(0.3) if f else top])
		if not f or bare:
			out.append(["thobe_trim", top.lightened(0.12)])
	else:
		out.append(["trousers", pants if not f or look.has("pants") else top.darkened(0.25)])
		if wear in ["shirt", "kurta"]:
			out.append([wear + "_trim", trim])
		if wear == "tee":
			out.append_array([["arm_L", skin], ["arm_R", skin]])
	if str(look.get("jacket", "")) != "":
		out.append(["jacket", Color(str(look["jacket"]))])
	if str(look.get("vest", "")) != "":
		out.append_array([["vest", Color(str(look["vest"]))], ["vest_trim", Color("f4ecae")]])
	if str(look.get("apron", "")) != "":
		out.append(["apron", Color(str(look["apron"]))])
	if str(look.get("bag", "")) != "" and not look.get("barefoot", false):  # Put down for wudu and prayer.
		out.append(["bag", Color(str(look["bag"]))])
	return out

static func skeleton_of(model: Node3D) -> Skeleton3D:
	if model.has_meta("skeleton"):
		return model.get_meta("skeleton")
	var found := model.find_children("*", "Skeleton3D", true, false)
	return found[0] if found.size() > 0 else null

## Shoes come off for wudu and in the masjid.
static func shoes(model: Node3D, on: bool) -> void:
	var look: Dictionary = (model.get_meta("look") as Dictionary).duplicate()
	if look.get("barefoot", false) == on:
		look["barefoot"] = not on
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

## The elder's walking stick is set aside during salah.
static func show_stick(model: Node3D, shown: bool) -> void:
	var stick := skeleton_of(model).get_node_or_null("Stick") as MeshInstance3D
	if stick:
		stick.visible = shown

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
		parts[String(mi.name).replace(".", "_")] = mi.mesh.surface_get_arrays(0)
		mi.get_parent().remove_child(mi)
		mi.free()
	_bodies[body] = {"rig": rig, "parts": parts, "skin": skin, "bones": sk.get_bone_count()}
	return _bodies[body]

static func _vertices(body: String, layer: String, shape: Vector2) -> PackedVector3Array:
	var a: Array = _body(body)["parts"][layer]
	if shape == Vector2.ZERO:
		return a[Mesh.ARRAY_VERTEX]
	var key := "%s %s %s" % [body, layer, shape]
	if not _bent.has(key):
		_bent[key] = Figure.bend(body, skeleton_of(_body(body)["rig"]), layer, a, shape.x, shape.y, Rig.HEIGHT[body])
	return _bent[key]

static func _merged(body: String, list: Array, shape := Vector2.ZERO) -> ArrayMesh:
	var key := body + str(list) + ("" if shape == Vector2.ZERO else str(shape))
	if _meshes.has(key):
		return _meshes[key]
	var parts: Dictionary = _body(body)["parts"]
	var v := PackedVector3Array()
	var made := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var b := PackedInt32Array()
	var w := PackedFloat32Array()
	var ix := PackedInt32Array()
	for l: Array in list:
		if not parts.has(l[0]):
			push_error("No layer %s in %s" % [l[0], body])
			continue
		var a: Array = parts[l[0]]
		var first := v.size()
		v.append_array(_vertices(body, l[0], shape))
		made.append_array(a[Mesh.ARRAY_VERTEX])
		n.append_array(a[Mesh.ARRAY_NORMAL])
		b.append_array(a[Mesh.ARRAY_BONES])
		w.append_array(a[Mesh.ARRAY_WEIGHTS])
		var color: Color = (l[1] as Color).srgb_to_linear()
		var layer: String = l[0]
		color.a = 0.15 if layer.begins_with("iris") or layer.begins_with("pupil") or layer.begins_with("eye") else (0.3 if layer.begins_with("shoe") or layer.begins_with("glasses") else (0.55 if layer.begins_with("lips") or layer.begins_with("head") or layer.begins_with("hand") else 0.85))
		var tint := PackedColorArray()
		tint.resize((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
		tint.fill(color)
		c.append_array(tint)
		var from: PackedInt32Array = (a[Mesh.ARRAY_INDEX] as PackedInt32Array).duplicate()  # The stored layer must stay as it is.
		for i in from.size():
			from[i] += first
		ix.append_array(from)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_BONES] = b
	arrays[Mesh.ARRAY_WEIGHTS] = w
	arrays[Mesh.ARRAY_INDEX] = ix
	# The standing shape goes along with every vertex, so that marks on the skin stay where they are.
	var rest := PackedFloat32Array()
	rest.resize(v.size() * 3)
	for i in v.size():
		rest[i * 3] = made[i].x
		rest[i * 3 + 1] = made[i].y
		rest[i * 3 + 2] = made[i].z
	arrays[Mesh.ARRAY_CUSTOM0] = rest
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	mesh.surface_set_material(0, _skin_material())
	# Room for raised arms and prayer, which reach past the standing shape.
	mesh.custom_aabb = AABB(Vector3(-1.1, -0.2, -1.1), Vector3(2.2, 2.6, 2.2))
	_meshes[key] = mesh
	return mesh

static func _skin_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = load("res://assets/shaders/person.gdshader")
	return _material
