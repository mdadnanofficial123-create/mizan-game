extends RefCounted
## What lies between standing and walking, for the player: the first step, coming to a stand, turning on the spot, and stairs.
## Each is a recording, and the body goes exactly as far as the recorded person did, so that the feet stay where they stand.
## Any key takes over at once. player.gd asks step() for the speed over the ground and shows() whether a clip of this plays.

const Moves := preload("res://scripts/world/moves.gd")
const Recorded := preload("res://scripts/world/recorded.gd")
## Share of the clip in which the second foot lands: the walk may be at any moment when somebody stops.
const HALF := {"stop": 0.343, "halt": 0.182}
const LIFT := 0.12  # Share of a gait at which the left foot stands and the right one leaves the ground: a first step begins there.
const GETS_GOING := 5.0  # m/s for each second, from a stand.
const HIGH := 0.25  # The highest step that is simply walked up, in metres. Above that one climbs (mantle).
const ROUND := 0.25  # Radius of the capsule of the player.
const UP_STAIRS := {"walk": 0.95, "run": 2.1}  # m/s over the ground.

var p: CharacterBody3D
var id := ""
var way := PackedVector2Array()
var long := 1.0
var gone := 0.0  # Seconds into the clip.
var rate := 1.0
var gain := 1.0
var first := ""  # The gait of the first step.
var dir := Vector2.ZERO
var ways := {}
var turns := PackedFloat32Array()
var turn_from := 0.0
var turn_by := 0.0
var slant := 0.0  # How steep the last half metre was: 0.5 is half a metre up for each metre on.
var treads := 0.0  # Above 0 while there are steps under the feet.
var smooth_y := 0.0
var last := Vector3.ZERO

func _way(clip: String) -> PackedVector2Array:
	if not ways.has(clip):
		ways[clip] = Recorded.travel(p.model, clip)
	return ways[clip]

func fresh() -> void:  # Another body.
	ways.clear()
	id = ""

func has(clip: String) -> bool:
	return p.anim != null and Recorded.is_on(clip) and p.anim.has_animation(clip)

func shows() -> bool:
	return id != ""

func drop() -> void:
	id = ""

## Metres a second in the clip as it plays.
func _pace(at: float) -> float:
	var d := 0.02
	return (Recorded.on_way(way, (at + d) / long).x - Recorded.on_way(way, (at - d) / long).x) / (2.0 * d) if way.size() > 1 else 0.0

## The first step out of a stand is the gait one is going to have, from where a foot leaves the ground, and the speed grows evenly.
## The recording of a start that stood here until 29 December 2026 rushed, slowed down and sank in the knees (user: clunky, leans).
func _set_off(wish: Vector2) -> void:
	id = "go"
	first = Moves.gait(p.tall, minf(wish.length(), 2.3))[0]
	gain = 0.25
	p.anim.play(first, 0.25)
	p.anim.seek(LIFT * p.anim.current_animation_length, true)

func _begin(clip: String, at: float, blend: float) -> void:
	id = clip
	way = _way(clip)
	long = p.anim.get_animation(clip).length
	gone = at * long
	p.anim.play(clip, blend)
	p.anim.seek(gone, true)

## The speed over the ground for this step of the physics. `was` is how fast one goes, `wish` how fast one wants to, `flat` what it
## would be without a recording. `plain`: nothing is carried, held, aimed at.
func step(delta: float, was: Vector2, wish: Vector2, flat: Vector2, plain: bool) -> Vector2:
	var wants := wish.length() > 0.1
	if not plain or treads > 0.0:
		if id.begins_with("turn") and not wants:
			_cut_short()
		id = ""
		return flat
	if id == "" or id.begins_with("turn"):
		var now := String(p.anim.current_animation)
		if wants and was.length() < 0.3:
			_set_off(wish)
		elif not wants and was.length() > 1.1 and Moves.GAITS.has(now):
			var kind := "halt" if was.length() > 3.4 else "stop"
			if not has(kind + "_l"):
				return flat
			var phase: float = p.anim.current_animation_position / p.anim.current_animation_length
			_begin(kind + ("_l" if phase < 0.5 else "_r"), fmod(phase, 0.5) * 2.0 * HALF[kind], 0.14)
			var here := maxf(_pace(gone), 0.3)
			rate = clampf(was.length() / here, 1.0, 2.2)
			gain = was.length() / (here * rate)
			dir = was.normalized()
		elif id == "":
			return flat
	if id == "go":
		if not wants or p.anim.current_animation != first:
			id = ""
			return flat
		# Whoever has to turn round first turns while the first foot is on its way.
		var off := absf(angle_difference(p.model.rotation.y, atan2(wish.x, wish.y)))
		gain = minf(gain + GETS_GOING * clampf(1.4 - off, 0.15, 1.0) * delta, wish.length())
		p.anim.speed_scale = clampf(gain / Moves.natural_speed(p.tall, first), 0.2, 1.7)
		if gain >= minf(wish.length(), 2.3) - 0.01:
			id = ""
		return wish.normalized() * gain
	if id.begins_with("turn"):
		return _turning(delta, wants, flat)
	if wants:  # Changed their mind: walk on with the same foot.
		var k: float = clampf(gone / long / (HALF[id.left(4)] * 2.0), 0.0, 1.0)
		var phase := fposmod((0.0 if id.ends_with("_l") else 0.5) + k * 0.5, 1.0)
		id = ""
		p.anim.play(Moves.gait(p.tall, maxf(was.length(), 0.5))[0], 0.16)
		p.anim.seek(phase * p.anim.current_animation_length, true)
		return flat
	gone += delta * rate
	p.anim.speed_scale = rate
	# The recorded person comes to rest with bent knees and the hips ahead of the feet. As soon as the way is done one stands as one stands.
	if gone >= long * 0.99 or was.length() < 0.25 and gone > long * 0.55:
		id = ""
		return Vector2.ZERO
	return dir * maxf(0.0, _pace(gone)) * rate * gain

## Turns the player by `by` (radians) with recorded steps. False if it is too little for them.
func turn(by: float) -> bool:
	var clip := "turn_l" if by > 0.0 else "turn_r"
	if absf(by) < 0.6 or not has(clip) or p.carrying or not p.is_on_floor() or p.velocity.length() > 0.3:
		return false
	turns = Recorded.turning(p.model, clip)
	if turns.size() < 2:
		return false
	_begin(clip, 0.0, 0.10)
	rate = clampf(1.6 * absf(turns[-1] / by), 1.0, 1.9)
	turn_from = p.model.rotation.y
	turn_by = by
	return true

func _turning(delta: float, wants: bool, flat: Vector2) -> Vector2:
	if wants:
		id = ""
		return flat
	carry_turn(delta)
	return Vector2.ZERO

## Something else came in between, such as a blow: the rest of the turn is done at once, or one would stay turned half away.
func _cut_short() -> void:
	id = ""
	p.turn_to(turn_from + turn_by)

## Which way one looks, or will as soon as the turn is done.
func heading() -> float:
	return turn_from + turn_by if id.begins_with("turn") else p.model.rotation.y

func carry_turn(delta: float) -> void:
	if p.anim.current_animation != id:
		_cut_short()
		return
	gone += delta * rate
	p.anim.speed_scale = rate
	var x := clampf(gone / long, 0.0, 1.0) * (turns.size() - 1)
	var i := mini(int(x), turns.size() - 2)
	p.model.rotation.y = turn_from + turn_by * lerpf(turns[i], turns[i + 1], x - i) / turns[-1]
	if gone >= long:
		id = ""

## Which gait goes with the stairs, or "".
func on_stairs() -> String:
	if treads <= 0.0 or absf(slant) < 0.22:
		return ""
	var clip := "stairs_up" if slant > 0.0 else "stairs_down"
	if Vector2(p.velocity.x, p.velocity.z).length() > 1.4:
		clip += "_two"
	return clip if has(clip) else ""

func top_speed(speed: float, runs: bool) -> float:
	return minf(speed, UP_STAIRS["run" if runs else "walk"]) if treads > 0.0 and absf(slant) > 0.22 else speed

## Before the body is moved: steps are walked up and down. The round foot of the capsule is led over the edge of a step instead of
## running into it, and while there is an edge under it, that edge counts as ground.
func ledge(delta: float) -> void:
	treads = maxf(0.0, treads - delta)
	var go := Vector3(p.velocity.x, 0, p.velocity.z)
	p.floor_max_angle = deg_to_rad(46.0)
	p.floor_snap_length = 0.1
	if not p.is_on_floor() or p.velocity.y > 0.5:
		return
	var at := p.global_position
	var ahead := go.normalized() if go.length() > 0.05 else Vector3(sin(p.model.rotation.y), 0, cos(p.model.rotation.y))
	var here := _under(at)
	var there := _under(at + ahead * (ROUND + 0.04 + go.length() * delta))
	var back := _under(at - ahead * ROUND)
	var rise := there - at.y
	var steps := (absf(there - here) > 0.02 and absf(there - here) <= HIGH) or (absf(back - here) > 0.02 and absf(back - here) <= HIGH)
	if not steps:
		return
	p.floor_max_angle = deg_to_rad(86.0)
	p.floor_snap_length = HIGH + 0.02
	if absf(there - here) > 0.07 or absf(back - here) > 0.07:
		treads = 0.5
	if rise < 0.02 or rise > HIGH or go.length() < 0.05:
		return
	var low := at + Vector3(0, rise - 0.015, 0)
	var face: Dictionary = p._ray(low, low + ahead * (ROUND + 0.1))
	if face.is_empty():
		return
	var off := maxf(0.0, low.distance_to(face["position"]) - go.length() * delta)
	if off >= ROUND:
		return
	var up := rise - ROUND + sqrt(ROUND * ROUND - off * off) + 0.003
	if up > 0.0 and not p.test_move(p.global_transform, Vector3(0, up, 0)):
		p.global_position.y += up

## Height of level ground under a point, or -999.
func _under(at: Vector3) -> float:
	var hit: Dictionary = p._ray(at + Vector3(0, HIGH + 0.05, 0), at - Vector3(0, HIGH + 0.05, 0))
	if hit and hit["collider"].has_meta("steps"):
		treads = 0.5
	return hit["position"].y if hit and hit["normal"].y > 0.99 and hit["collider"] is StaticBody3D else -999.0

## After the body was moved: how steep the way is, and the body seen goes evenly over the steps although the capsule goes up and down.
func even(delta: float) -> void:
	var at := p.global_position
	var by := at - last
	last = at
	if by.length() > 0.6:
		smooth_y = at.y
		slant = 0.0
	var far := Vector2(by.x, by.z).length()
	if far > 0.002:
		slant = lerpf(slant, clampf(by.y / far, -1.5, 1.5), 1.0 - exp(-far * 3.5))
	else:
		slant *= exp(-delta * 3.0)
	if p.floor_max_angle > 1.0 or treads > 0.0:
		smooth_y = lerpf(smooth_y, at.y, 1.0 - exp(-delta * 11.0))
	else:
		smooth_y = at.y + move_toward(smooth_y - at.y, 0.0, delta * 0.8)
	if not p.is_on_floor() and treads <= 0.0:
		smooth_y = at.y
	var off := clampf(smooth_y - at.y, -0.2, 0.2)
	if absf(off) > 0.0005 or absf(p.hoist) > 0.0005:
		p.model.position.y += off - p.hoist
		p.hoist = off
