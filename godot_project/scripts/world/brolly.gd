extends Node3D
## The umbrella, one and the same thing closed and open, for the player and for everybody in the street. It is fixed to the right
## hand and goes where the hand goes. Closed it hangs by its hook; to open it both hands take it in front of the body, the
## canopy spreads, and only then it goes up. alive.gd leads the arms by `go`; whoever holds it only says what they want.

const Things := preload("res://scripts/world/things.gd")
const Look := preload("res://scripts/world/character_look.gd")
const OPENING := 0.95  # Seconds, from hanging down to over the head,
const CLOSING := 0.80
const HASTE := 0.28  # and shut in a hurry, for a blow or a throw.
const CROWN := 0.957  # Where the ribs meet, on the shaft of the model.
const SHORT := 0.22  # So much of the shaft slides into itself.
const STEPS := 9  # Shapes of the canopy between closed and open.

static var _poses := {}  # [colour, step]: mesh

var own := Color("2f4a5f")
var model: Node3D
var alive: Node  # Leads the arms.
var want := false  # Whoever holds it wants it open.
var go := 0.0  # 0 hangs closed, 1 is open over the head.
var haste := false
var strikes := false  # Held like a stick.
var leaving := false  # Goes away (into a bag) as soon as it is shut.
var size := 1.0
var _wound: MeshInstance3D
var _cloth: MeshInstance3D
var _step := -1
var _hang: Transform3D
var _fist: Transform3D
var _up: Transform3D

static func give(to: Node3D, who: Node, color: Color, tall: float) -> Node3D:
	var n: Node3D = load("res://scripts/world/brolly.gd").new()
	n.own = color
	n.model = to
	n.alive = who
	n.size = clampf(tall / 1.75, 0.7, 1.1)
	n.set_meta("own", color)
	n.visible = false
	var sk := Look.skeleton_of(to)
	var at := BoneAttachment3D.new()
	at.bone_name = "hand.R"
	sk.add_child(at)
	at.add_child(n)
	n._measure(sk)
	who.shaft = n
	return n

func _measure(sk: Skeleton3D) -> void:
	_wound = Things.whole("umbrella", own)
	add_child(_wound)
	_cloth = MeshInstance3D.new()
	add_child(_cloth)
	var wrist := sk.get_bone_global_rest(sk.find_bone("hand.R"))
	var knuckles := sk.get_bone_global_rest(sk.find_bone("fingers1.R")).origin
	var fist := wrist.origin.lerp(knuckles, 0.85) + Vector3(0.030, 0, 0)
	var back := wrist.affine_inverse()
	_fist = back * Transform3D(Basis(Vector3.RIGHT, PI / 2.0 + 0.45) * size, fist)  # As every tool is held, see arms.gd.
	var down := Basis(Vector3.RIGHT, PI + 0.16) * Basis(Vector3.UP, PI)
	_hang = back * Transform3D(down * size, fist - down * Vector3(0, -0.122, -0.032) * size)
	var H: float = alive.d["H"]
	_up = Transform3D(Basis(Vector3(0, 0, -1), Vector3.RIGHT, Vector3(0, -1, 0)) * size, Vector3(0, 0.048, 0.014) * H)  # The shaft goes through the closed hand.

func is_open() -> bool:
	return visible and want

## How far the hand is on its way from hanging down to the place in front of the body, how far from there to over the head, and
## how far the other hand has taken hold.
func raised() -> float:
	return smoothstep(0.0, 0.3, go)

func lifted() -> float:
	return smoothstep(0.58, 1.0, go)

func helped() -> float:
	return smoothstep(0.1, 0.26, go) * (1.0 - smoothstep(0.60, 0.74, go))

func spread() -> float:
	return smoothstep(0.30, 0.66, go)

## Where on the shaft the other hand is, in metres from the right one.
func other_hand() -> float:
	return lerpf(0.14, 0.36, spread()) * size

func set_open(on: bool, fast := false) -> void:
	haste = fast
	if on == want:
		return
	want = on
	if on:
		leaving = false
		visible = true
	set_process(true)

## Into the bag, once it is shut.
func leave() -> void:
	want = false
	leaving = true
	if go <= 0.0:
		visible = false

func _process(delta: float) -> void:
	if not visible:
		go = 0.0
		return
	go = move_toward(go, 1.0 if want else 0.0, delta / (HASTE if haste and not want else (OPENING if want else CLOSING)))
	if go <= 0.0 and leaving:
		visible = false
		return
	_dress()
	if alive and not alive.active and go > 0.0:  # Nobody leads the arms of whoever is out of sight or far away.
		var tall: float = alive.d["H"]
		global_transform = model.global_transform * Transform3D(Basis.from_euler(Vector3(-0.12, 0, -0.13)) * size, Vector3(-0.095, 0.63, 0.125) * tall)
		return
	transform = (_fist if strikes else _hang).interpolate_with(_up, raised())

func _dress() -> void:
	var k := roundi(spread() * STEPS)
	if k == _step:
		return
	_step = k
	_wound.visible = k == 0
	_cloth.visible = k > 0
	if k > 0:
		_cloth.mesh = _pose(own, k)

func _exit_tree() -> void:
	if is_queued_for_deletion():
		get_parent().queue_free()

# --- The canopy --------------------------------------------------------------

## The open umbrella of Blender with its ribs folded down round the crown, `k` of STEPS open.
static func _pose(color: Color, k: int) -> Mesh:
	var key := [color.to_html(false), k]
	if _poses.has(key):
		return _poses[key]
	if k >= STEPS:
		_poses[key] = Things.whole("umbrella_open", color).mesh
		return _poses[key]
	var open := float(k) / STEPS
	var from := Things.whole("umbrella_open", color).mesh
	var out := ArrayMesh.new()
	for s in from.get_surface_count():
		var a := from.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		for i in v.size():
			var p := v[i]
			if p.y < 0.05:
				continue  # The handle.
			var r := Vector2(p.x, p.z).length()
			if r > 0.0125:  # Ribs and cloth turn round the crown. What is thinner is the shaft.
				var way := Vector3(p.x, 0, p.z) / r
				var long := Vector2(r, CROWN - p.y).length()
				var was := atan2(r, CROWN - p.y)
				var shut := asin(clampf((0.008 + 0.022 * minf(1.0, long / 0.35)) / long, 0.0, 1.0)) if long > 0.031 else was
				var now := lerpf(minf(shut, was), was, open)
				p = way * (long * sin(now)) + Vector3(0, CROWN - long * cos(now), 0)
				n[i] = n[i].rotated(Vector3(-way.z, 0, way.x).normalized(), was - now) if absf(was - now) > 0.001 else n[i]
			p.y -= SHORT * (1.0 - open)
			v[i] = p
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(s, from.surface_get_material(s))
	_poses[key] = out
	return out
