extends RefCounted
## Steps that are known beforehand: which foot goes where, how high and when. The body is the recorded walk, every moment of
## it matched to the step that is made, and the feet are led to their places (`tread` in alive.gd). For stairs, narrow doors
## and gangways inside of something that has a place of its own, for anybody. All in metres in the space of `on`.

const Look := preload("res://scripts/world/character_look.gd")
const Recorded := preload("res://scripts/world/recorded.gd")
const CLIP := "stroll"

static var _lands := {}  # Body: when each foot lands in the clip, as a share of it.

static func can(model: Node3D) -> bool:
	var anim := model.get_node_or_null("AnimationPlayer") as AnimationPlayer
	return anim != null and anim.has_animation(CLIP) and Recorded.is_on(CLIP)

## The moment a foot is farthest ahead of the other: there it lands.
static func landing(model: Node3D, side: String) -> float:
	var body: String = Look.skeleton_of(model).get_meta("body")
	if not _lands.has(body):
		var long := (model.get_node("AnimationPlayer") as AnimationPlayer).get_animation(CLIP).length
		var most := {".L": [-9.0, 0.0], ".R": [-9.0, 0.0]}
		for i in 40:
			var k := i / 40.0
			var ahead := Recorded.bone_at(model, CLIP, k * long, "foot.L").origin.z - Recorded.bone_at(model, CLIP, k * long, "foot.R").origin.z
			if ahead > most[".L"][0]:
				most[".L"] = [ahead, k]
			if -ahead > most[".R"][0]:
				most[".R"] = [-ahead, k]
		_lands[body] = {".L": most[".L"][1], ".R": most[".R"][1]}
	return _lands[body][side]

## From now on the feet stand where `feet` says ({".L": place, ".R": place}, on the floor). Change the places and they go along.
static func lead(model: Node3D, on: Node3D, feet: Dictionary) -> void:
	var alive: Node = model.get_meta("alive")
	var sk := Look.skeleton_of(model)
	var rest := sk.get_bone_global_rest(sk.find_bone("foot.L")).origin.y * model.scale.y
	alive.feet_on = false
	alive.tread = func(side: String, ankle: Vector3) -> Vector3:
		if not is_instance_valid(on):
			return ankle
		# The heel leaves the ground and the foot swings through as high as recorded.
		var high := (sk.get_global_transform_interpolated().affine_inverse() * ankle).y * model.scale.y - rest
		return on.global_transform.orthonormalized() * ((feet[side] as Vector3) + Vector3(0, rest + clampf(high, 0.0, 0.16) * float(feet.get("lift", 1.0)), 0))

static func let_go(model: Node3D) -> void:
	model.get_meta("alive").tread = Callable()

## A foot on its way from one place to the next: first up and then on, or first on and then down.
static func swung(a: Vector3, b: Vector3, k: float) -> Vector3:
	var up := smoothstep(0.0, 0.65, k) if b.y > a.y + 0.05 else (smoothstep(0.40, 1.0, k) if b.y < a.y - 0.05 else smoothstep(0.0, 1.0, k))
	var late := 0.12 + 0.30 * clampf(absf(b.y - a.y) - 0.3, 0.0, 1.0)  # Over a high sill only once it is up there.
	var on := smoothstep(late, 1.0, k) if b.y > a.y + 0.05 else (smoothstep(0.0, 1.0 - late, k) if b.y < a.y - 0.05 else smoothstep(0.0, 1.0, k))
	return Vector3(lerpf(a.x, b.x, on), lerpf(a.y, b.y, up) + sin(PI * k) * minf(0.02 + 0.12 * absf(b.y - a.y), 0.07), lerpf(a.z, b.z, on))

## Where the body is over two feet: between them, and not higher than the lower leg reaches.
static func over(feet: Dictionary) -> Vector3:
	var mid: Vector3 = ((feet[".L"] as Vector3) + (feet[".R"] as Vector3)) / 2.0
	mid.y = lerpf(minf(feet[".L"].y, feet[".R"].y), maxf(feet[".L"].y, feet[".R"].y), 0.30)
	return mid

## Goes the steps `falls`: [[side, place, which way the body faces then, seconds], ...]. `feet` as in lead(), it is changed on the
## way. `also` is told at every moment. Ends standing with the feet where the last steps put them.
static func go(model: Node3D, on: Node3D, feet: Dictionary, yaw: float, falls: Array, also := Callable()) -> Tween:
	var anim := model.get_node("AnimationPlayer") as AnimationPlayer
	var long := anim.get_animation(CLIP).length
	feet["lift"] = 0.0
	lead(model, on, feet)
	anim.play(CLIP, 0.18, 0.0)
	var t := model.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var at := {"yaw": yaw}
	for i in falls.size():
		var f: Array = falls[i]
		var side: String = f[0]
		var end := landing(model, side)
		var share := 0.25 if i == 0 or i == falls.size() - 1 else 0.5  # Out of standing and back into it are half a step.
		var from := {}
		t.tween_callback(func() -> void:
			from.merge({"foot": feet[side], "body": over(feet), "yaw": at["yaw"]}, true))
		t.tween_method(func(k: float) -> void:
			if not is_instance_valid(on) or from.is_empty():
				return
			feet[side] = swung(from["foot"], f[1], k)
			feet["lift"] = smoothstep(0.0, 0.4, k) if i == 0 else (1.0 - smoothstep(0.2, 0.9, k) if i == falls.size() - 1 else 1.0)  # Begins and ends flat on both soles.
			var goal := feet.duplicate()
			goal[side] = f[1]
			at["yaw"] = lerp_angle(from["yaw"], f[2], smoothstep(0.0, 1.0, k))
			var body: Vector3 = (from["body"] as Vector3).lerp(over(goal), k)
			model.global_transform = on.global_transform.orthonormalized() * Transform3D(Basis(Vector3.UP, at["yaw"]) * Basis.from_scale(model.scale), body)
			var phase := end - share * (1.0 - k) if i < falls.size() - 1 else end - 0.5 + share * k
			anim.seek(fposmod(phase, 1.0) * long, true)
			if also.is_valid():
				also.call(), 0.0, 1.0, f[3])
	return t
