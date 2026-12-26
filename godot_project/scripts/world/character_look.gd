extends RefCounted
## Dresses the existing rigs: recolours skin, hair and clothes, and adds a hijab and long dress, a
## thobe, a beard, headwear, an apron, glasses or a bag.

const Kit := preload("res://scripts/world/kit.gd")
const HEAD_RADIUS := {"child": 0.15, "young_adult": 0.142, "adult": 0.146, "elder": 0.146}

static func apply(model: Node3D, kind: String, look: Dictionary) -> void:
	var skeleton := skeleton_of(model)
	if skeleton == null:
		return
	var female: bool = look.get("female", false)
	var bare: bool = look.get("bare", false)
	var tint := {}
	for key: String in ["top", "trim", "pants", "skin", "hair"]:
		if look.has(key):
			tint[key] = Color(str(look[key]))
	if female and tint.has("top"):
		tint["pants"] = tint["top"]
		tint["trim"] = tint["top"]
	if look.has("thobe"):
		for key: String in ["top", "trim", "pants", "lapel", "belt"]:
			tint[key] = Color(str(look["thobe"]))
	if look.has("bag"):
		tint["bag"] = Color(str(look["bag"]))
		tint["bag2"] = tint["bag"].darkened(0.25)
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not mi.mesh or mi.get_parent() is BoneAttachment3D:
			continue
		for i in mi.mesh.get_surface_count():
			var n: String = mi.mesh.surface_get_material(i).resource_name
			if female and n == "hair" and not bare:
				mi.set_surface_override_material(i, _hidden())
			elif tint.has(n):
				mi.set_surface_override_material(i, Kit.mat(tint[n]))
			elif n in ["bag", "bag2"]:
				mi.set_surface_override_material(i, _hidden())
	var r: float = HEAD_RADIUS[kind]
	if female:
		if bare:
			_bun(skeleton, r, tint.get("hair", Color("2c1f18")))
		else:
			_hijab(skeleton, r, Color(str(look.get("scarf", "#e9dcc6"))))
		_dress(skeleton, kind, tint.get("top", Color("3f5d7a")))
		if look.get("glasses", false):
			_glasses(skeleton, r)
		return
	if look.has("thobe"):
		_dress(skeleton, kind, tint["top"])
	if look.get("beard", "") != "":
		_beard(skeleton, r, str(look["beard"]), tint.get("hair", Color("2c1f18")))
	if look.has("apron"):
		_apron(skeleton, Color(str(look["apron"])))
	if look.get("head", "") in ["cap", "turban"]:
		_headwear(skeleton, model, r, look["head"], Color(str(look["head_color"])))
	elif look.get("head", "") == "kufi" or look.has("kufi"):
		var top := _head_top(skeleton, model)
		var cap := Kit.lathe([Vector2(r * 0.93, 0), Vector2(r * 0.95, r * 0.5), Vector2(r * 0.8, r * 0.66), Vector2(0, r * 0.74)], 14)
		var head_z := skeleton.get_bone_global_rest(skeleton.find_bone("head")).origin.z * 1.35
		Kit.put(_attach(skeleton, "head", Vector3(0, top - r * 0.62, head_z - r * 0.08)), cap, Kit.mat(Color(str(look.get("kufi", look.get("head_color", "#f4efe4"))))))

static func _headwear(sk: Skeleton3D, model: Node3D, r: float, kind: String, color: Color) -> void:
	var top := _head_top(sk, model)
	var z := sk.get_bone_global_rest(sk.find_bone("head")).origin.z * 1.35
	var n := _attach(sk, "head", Vector3(0, top - r * 0.62, z - r * 0.08))
	n.name = "Headwear"
	if kind == "cap":
		Kit.put(n, Kit.lathe([Vector2(r * 1.0, -r * 0.12), Vector2(r * 1.02, r * 0.3), Vector2(r * 0.8, r * 0.62), Vector2(0, r * 0.76)], 16), Kit.mat(color))
		Kit.put(n, Kit.lathe([Vector2(r * 0.72, -r * 0.02), Vector2(r * 0.72, r * 0.05), Vector2(0, r * 0.07)], 14), Kit.mat(color.darkened(0.2)), Vector3(0, -r * 0.1, r * 1.02)).scale = Vector3(1, 1, 0.9)
	else:
		for i in 3:
			var wrap := Kit.put(n, Kit.lathe([Vector2(r * 0.8, -r * 0.18), Vector2(r * (1.14 - i * 0.07), -r * 0.1), Vector2(r * (1.18 - i * 0.07), r * 0.1), Vector2(r * 0.7, r * 0.26), Vector2(0, r * 0.28)], 16), Kit.mat(color.darkened(i * 0.05)), Vector3(0, i * r * 0.24, 0))
			wrap.rotation = Vector3(0.12 - i * 0.05, 0, 0.13 * (1 if i % 2 == 0 else -1))
		Kit.put(n, Kit.lathe([Vector2(r * 0.8, 0), Vector2(r * 0.6, r * 0.3), Vector2(0, r * 0.4)], 14), Kit.mat(color.darkened(0.12)), Vector3(0, r * 0.45, 0))

static func _beard(sk: Skeleton3D, r: float, kind: String, color: Color) -> void:
	var neck := sk.get_bone_global_rest(sk.find_bone("head")).origin
	var n := _attach(sk, "head", neck + Vector3(0, r * 0.98, 0))
	var long: float = {"short": 0.34, "full": 0.5, "long": 0.8}[kind]
	var m := Kit.mat(color)
	Kit.blob(n, Vector3(0, -r * (0.56 + long * 0.45), r * 0.52), Vector3(r * 0.6, r * long, r * 0.42), m, 12)
	for s: float in [-1.0, 1.0]:
		Kit.blob(n, Vector3(s * r * 0.6, -r * 0.5, r * 0.5), Vector3(r * 0.16, r * 0.3, r * 0.18), m, 9)
		Kit.blob(n, Vector3(s * r * 0.17, -r * 0.3, r * 0.93), Vector3(r * 0.2, r * 0.06, r * 0.08), m, 7)

static func _bun(sk: Skeleton3D, r: float, color: Color) -> void:
	var n := _attach(sk, "head", sk.get_bone_global_rest(sk.find_bone("head")).origin + Vector3(0, r, 0))
	Kit.blob(n, Vector3(0, r * 0.35, -r * 1.05), Vector3.ONE * r * 0.42, Kit.mat(color), 10)
	Kit.blob(n, Vector3(0, -r * 0.1, -r * 0.55), Vector3(r * 0.85, r * 0.75, r * 0.55), Kit.mat(color), 10)

## Takes off everything apply() put on, so that new clothes can be worn.
static func clear(model: Node3D) -> void:
	var sk := skeleton_of(model)
	for c in sk.get_children():
		if c is BoneAttachment3D and c.has_meta("clothes"):
			sk.remove_child(c)
			c.queue_free()
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh:
			for i in mi.mesh.get_surface_count():
				mi.set_surface_override_material(i, null)

static func _glasses(sk: Skeleton3D, r: float) -> void:
	var n := _attach(sk, "head", sk.get_bone_global_rest(sk.find_bone("head")).origin + Vector3(0, r * 1.05, r * 1.02))
	var m := Kit.mat(Color("22252a"), 0.4)
	for s: float in [-1.0, 1.0]:
		var ring := TorusMesh.new()
		ring.inner_radius = r * 0.17
		ring.outer_radius = r * 0.22
		ring.rings = 14
		ring.ring_segments = 5
		Kit.put(n, ring, m, Vector3(s * r * 0.32, 0, 0)).rotation.x = PI / 2.0
	Kit.box(n, Vector3(r * 0.22, r * 0.05, r * 0.05), Vector3.ZERO, m)

static func _apron(sk: Skeleton3D, color: Color) -> void:
	var hips := sk.get_bone_global_rest(sk.find_bone("hips")).origin
	var m := Kit.mat(color)
	Kit.box(_attach(sk, "hips", hips), Vector3(0.42, 0.5, 0.03), Vector3(0, -0.15, 0.17), m)
	Kit.box(_attach(sk, "chest", hips), Vector3(0.3, 0.34, 0.03), Vector3(0, 0.3, 0.185), m)

static func skeleton_of(model: Node3D) -> Skeleton3D:
	var found := model.find_children("*", "Skeleton3D", true, false)
	return found[0] if found.size() > 0 else null

## Starts the looping idle clip, whatever the importer named it.
static func idle(model: Node3D) -> void:
	var anim := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	for clip: String in ["idle", "idle_loop"]:
		if anim and anim.has_animation(clip):
			anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
			anim.play(clip)
			anim.seek(randf())

## The elder's walking stick is set aside during salah.
static func show_stick(model: Node3D, shown: bool) -> void:
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.skin == null:
			continue
		for i in mi.mesh.get_surface_count():
			if mi.mesh.surface_get_material(i).resource_name == "stick":
				mi.set_surface_override_material(i, null if shown else _hidden())

static func _hidden() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 1, 1, 0)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	return m

static func _head_top(sk: Skeleton3D, model: Node3D) -> float:
	var y := 0.0
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		y = maxf(y, mi.get_aabb().end.y)
	return y if y > 0.0 else sk.get_bone_global_rest(sk.find_bone("head")).origin.y + 0.3

## A holder that follows a bone but is placed in model space, with model-aligned axes.
static func _attach(sk: Skeleton3D, bone: String, model_pos: Vector3) -> Node3D:
	var at := BoneAttachment3D.new()
	at.bone_name = bone
	at.set_meta("clothes", true)
	sk.add_child(at)
	var holder := Node3D.new()
	holder.transform = sk.get_bone_global_rest(sk.find_bone(bone)).affine_inverse() * Transform3D(Basis.IDENTITY, model_pos)
	at.add_child(holder)
	return holder

static func _hijab(sk: Skeleton3D, r: float, color: Color) -> void:
	var neck := sk.get_bone_global_rest(sk.find_bone("head")).origin
	var centre := neck + Vector3(0, r * 0.98, 0)
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 22
	sm.rings = 12
	var faces := sm.get_faces()
	var kept := PackedVector3Array()
	for i in range(0, faces.size(), 3):
		var mid := (faces[i] + faces[i + 1] + faces[i + 2]) / 3.0
		var open := mid.z > 0.45 and Vector2(mid.x / 0.72, (mid.y - 0.02) / 0.78).length() < 1.0
		if not open:
			for j in 3:
				kept.append(faces[i + j] * Vector3(r * 1.13, r * 1.2, r * 1.17))
	var m := Kit.mat(color)
	var head := _attach(sk, "head", centre)
	Kit.put(head, Kit.faceted(kept), m, Vector3(0, 0, -r * 0.05))
	var drape := Kit.lathe([Vector2(r * 0.8, -r * 0.62), Vector2(r * 0.98, -r * 0.95), Vector2(r * 1.32, -r * 1.35), Vector2(r * 1.5, -r * 1.95)], 16)
	var cloth := Kit.put(_attach(sk, "chest", centre), drape, m)
	cloth.scale = Vector3(1.12, 1, 0.92)

static func _dress(sk: Skeleton3D, kind: String, color: Color) -> void:
	var hips := sk.get_bone_global_rest(sk.find_bone("hips")).origin
	var hem := 0.09
	var top_r := 0.13 if kind == "child" else 0.165
	var hem_r := 0.24 if kind == "child" else 0.33
	var dress := Kit.lathe([Vector2(top_r * 0.6, 0.17), Vector2(top_r, 0.13), Vector2(top_r * 1.25, -0.02), Vector2(hem_r, hem - hips.y), Vector2(hem_r * 0.96, hem - hips.y - 0.02)], 16)
	var mi := Kit.put(_attach(sk, "hips", hips), dress, Kit.mat(color))
	mi.scale = Vector3(1, 1, 0.92)
	mi.name = "Dress"
