extends Node3D
## The one owner of the player's camera: where it looks, how far away it stands, how wide it sees, whether it shakes. (CAMERA_PLAN.md)
## Nobody else writes any of that. Whoever needs another view asks for it by name (`ask`) and gives it back (`leave`); with "as_long" it
## goes back by itself, whatever ended the thing. From one view to the next it glides; a cut only behind a dark screen (`cut`).
## The hand on the mouse always wins: nothing turns or tips the view while it moves, nor for REST seconds after.
## It works in every picture and not in the steps of the physics, so the mouse is felt at once.

const Pad := preload("res://scripts/pad.gd")
const Options := preload("res://scripts/options.gd")
const Look := preload("res://scripts/world/character_look.gd")

const BALL := 0.2  # What the camera needs around it, so that nothing is cut open by the edge of the picture.
const WARY := 0.5  # From here on it already comes closer.
const LEAST := 0.02
const OUT := 4.5  # m/s back out,
const PATIENCE := 0.25  # but only this long after the last thing in the way, so that a row of posts does not make it pump.
const LIGHT := 40.0  # Kilos. A loose thing below this does not stop the camera.
const GONE := 0.32  # Metres from the camera to the middle of a body: here nothing of it is left,
const WHOLE := 0.85  # and from here on it is all there.
const REST := 1.5
const DOWN := -70.0
const UP := 15.0
const SOON := 0.28  # So many seconds ahead it feels for walls.
const PLAIN := 58.0  # The setting "Width of the view" as it comes. Another number moves all views by the difference.

## far: metres. up: height of the point it turns round, over the feet; `head` does the same in shares of the body. wide: degrees up and
## down. side: how far the player stands beside the middle. behind / rate: comes back behind by itself. fixed: the wheel does not change it.
const VIEWS := {
	"walk": {"far": 3.4, "head": 0.87, "wide": 58.0, "side": 0.35},
	"run": {"far": 3.9, "head": 0.85, "wide": 63.0, "side": 0.35},
	"room": {"far": 2.6, "head": 0.87, "wide": 60.0, "side": 0.30},
	"sit": {"far": 3.0, "head": 0.62, "wide": 58.0, "side": 0.25},
	"swim": {"far": 3.8, "head": 0.87, "wide": 60.0, "side": 0.0},
	"climb": {"far": 4.0, "head": 0.70, "wide": 60.0, "side": 0.0},
	"cycle": {"far": 4.2, "head": 0.95, "wide": 60.0, "side": 0.0},
	"talk": {"far": 2.5, "up": 1.45, "wide": 50.0, "side": 0.0, "rate": 1.6},
	"scene": {"far": 2.6, "head": 0.68, "wide": 52.0, "side": 0.0, "fixed": true},
	"fight": {"far": 3.7, "up": 1.25, "wide": 60.0, "side": 0.0, "rate": 1.3},
	"door": {"far": 4.2, "up": 1.2, "wide": 58.0, "side": 0.0},
	"car": {"far": 5.4, "up": 1.75, "wide": 60.0, "side": 0.0, "rate": 2.0, "lead": 0.35},
	"heavy": {"far": 8.6, "up": 3.6, "wide": 60.0, "side": 0.0, "rate": 1.7, "lead": 0.25},
	"bike": {"far": 4.3, "up": 1.6, "wide": 60.0, "side": 0.0, "rate": 2.2, "lead": 0.30},
	"sunk": {"far": 3.4, "up": 1.3, "wide": 60.0, "side": 0.0, "rate": 2.0},
	"coach": {"far": 10.0, "up": 2.8, "wide": 60.0, "side": 0.0, "rate": 2.0},
	"boat": {"far": 6.0, "up": 1.5, "wide": 62.0, "side": 0.0, "rate": 2.0},
	"craft": {"far": 12.0, "up": 1.2, "wide": 62.0, "side": 0.0, "rate": 2.6},
	"air": {"far": 5.5, "up": 1.2, "wide": 66.0, "side": 0.0, "rate": 2.0},
	"train": {"far": 9.0, "up": 2.2, "wide": 60.0, "side": 0.0, "rate": 2.0},
	"inside": {"far": 0.0, "up": 0.0, "wide": 64.0, "side": 0.0, "fixed": true}}

var yaw := 0.0
var pitch := -0.3
var rest := 0.0  # Until the view may move by itself again.
var closer := 1.0  # The wheel of the mouse.
var name_now := ""
var shown := 3.4
var thin := 0.0  # How much of the player has faded.
var asked := {}  # name: the view asked for. The last one counts.
var far := 3.4
var up := 1.5
var wide := PLAIN
var side := 0.0
var roll := 0.0
var _speeds := {}
var _drift := Vector3.ZERO  # What is left of the way from the last point it turned round to the new one.
var _drift_time := 1.0
var _drift_long := 0.7  # Seconds; a long way takes longer.
var _centre := Vector3.INF
var _behind := 0.0  # The feet a little ahead when one runs.
var _trail := Vector3.ZERO
var _turn := {}  # A turn that somebody asked for: from, to, time, gone.
var _heading := NAN
var _bend := 0.0
var _last_yaw := 0.0
var _swing := 0.0
var _pinched := 0.0
var _apart := 1.0  # How much of the shoulder is left: none where a corner would hide the player from there.
var _hides := 0.0
var _shaking := 0.0
var _cut := true
var cuts := 0  # How often it was set elsewhere without gliding; the bots count.
var _spared: Array[RID] = []  # What the player sits in.
var _own: Array[RID] = []
var _near := SphereShape3D.new()
var _wide := SphereShape3D.new()
@onready var who: CharacterBody3D = get_parent()
@onready var cam: Camera3D = $Camera3D

func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 90  # After everybody has moved.
	_near.radius = BALL
	_wide.radius = WARY
	_own = [who.get_rid()]
	cam.doppler_tracking = Camera3D.DOPPLER_TRACKING_IDLE_STEP  # Who passes is heard to pass.

# --- What others may ask for -------------------------------------------------

## A view by name. `more` may hold any value of VIEWS, and:
## at: Callable, the point it turns round. behind: Callable, the way that is behind, or NAN for none. along: a Node3D whose turning carries
## the view. lean: Callable, radians. as_long: Callable, false gives the view back. yaw, pitch: turns there once, within `turn` seconds.
## back: gives the old angles back at the end.
func ask(id: String, more := {}) -> void:
	var v: Dictionary = (VIEWS[id] as Dictionary).merged(more, true)
	v["name"] = id
	if v.get("back", false):
		v["old"] = [yaw, pitch]
	asked.erase(id)
	asked[id] = v
	_heading = NAN  # The turning of what one sat in before has nothing to do with this.
	if v.has("yaw") or v.has("pitch"):
		look(v.get("yaw", yaw), v.get("pitch", pitch), v.get("turn", 0.7))

func leave(id: String, at_once := false) -> void:
	if not asked.has(id):
		return
	var v: Dictionary = asked[id]
	asked.erase(id)
	if v.has("old"):
		look(v["old"][0], v["old"][1], 0.0 if at_once else 0.6)
	if at_once:
		cut()

## Changes something in a view that is still asked for.
func change(id: String, more: Dictionary) -> void:
	if asked.has(id):
		asked[id].merge(more, true)

## Turns to these angles. A hand on the mouse ends that.
func look(to_yaw: float, to_pitch := NAN, seconds := 0.0) -> void:
	var down := pitch if is_nan(to_pitch) else to_pitch
	if seconds <= 0.0:
		_turn = {}
		yaw = to_yaw
		pitch = down
		_last_yaw = yaw
		return
	_turn = {"from": Vector2(yaw, pitch), "to": Vector2(yaw + angle_difference(yaw, to_yaw), down), "time": seconds, "gone": 0.0}

## Behind a dark screen, or after one was set down somewhere else: no gliding.
func cut() -> void:
	_cut = true

func shake(force: float) -> void:
	Pad.rumble(force)
	if Options.on("shake"):
		_shaking = maxf(_shaking, force)

## The hand on the mouse.
func by_hand(turn: Vector2) -> void:
	yaw -= turn.x
	pitch = clampf(pitch - turn.y, deg_to_rad(DOWN), deg_to_rad(UP))
	if turn.length() < 0.003:  # A pixel, or the empty movement that comes when the mouse is caught again after a menu.
		return
	rest = REST
	_turn = {}

func wheel(way: float) -> void:
	closer = clampf(closer * (1.0 + 0.1 * way), 0.6, 2.0)

## What somebody sits in is not in the way, but only as long as they sit in it.
func spare(rid: RID) -> void:
	if not _spared.has(rid):
		_spared.append(rid)

## On foot again: everything is in the way, also what they just got out of.
func settle() -> void:
	_spared.clear()

# --- Every picture -----------------------------------------------------------

func _process(delta: float) -> void:
	var v := _choose()
	var id: String = v["name"]
	rest = maxf(rest - delta, 0.0)
	_angles(v, delta)
	# The point it turns round.
	var feet: Vector3 = who.get_global_transform_interpolated().origin
	var at: Vector3 = (v["at"] as Callable).call() if v.has("at") else feet + Vector3(0, who.hoist, 0)
	if not at.is_finite():
		at = feet
	if _centre != Vector3.INF and _centre.distance_to(at) > 5.0 + who.velocity.length() * delta * 2.0 and id == name_now:
		_cut = true  # Set down somewhere else.
	if id != name_now:
		if name_now != "" and _centre != Vector3.INF:
			_drift = _centre + _drift * (1.0 - smoothstep(0.0, 1.0, _drift_time)) - at
			_drift_time = 0.0
			_drift_long = clampf(_drift.length() * 0.22, 0.7, 1.6)
			if _drift.length() > 12.0:
				_cut = true
		name_now = id
	_centre = at
	if _cut:
		_drift_time = 1.0
		_speeds.clear()
		_trail = Vector3.ZERO
	_drift_time = minf(_drift_time + delta / _drift_long, 1.0)
	var often := closer * Options.value("distance") if not v.get("fixed", false) else 1.0
	far = _glide("far", far, float(v["far"]) * often, 0.30 + absf(float(v["far"]) * often - far) * 0.06, delta)
	up = _glide("up", up, float(v["up"]) if v.has("up") else float(v["head"]) * who.tall, 0.28, delta)
	wide = _glide("wide", wide, float(v["wide"]) + Options.value("wide") - PLAIN, 0.35, delta)
	side = _glide("side", side, float(v["side"]) * (-1.0 if Options.on("left_side") else 1.0), 0.30, delta)
	var leans := 0.0
	if v.has("lean") and Options.on("lean"):
		leans = clampf((v["lean"] as Callable).call() * -0.14, -0.07, 0.07)
	roll = _glide("roll", roll, leans, 0.2, delta)
	# Whoever runs is followed a little later.
	var goes := Vector3(who.velocity.x, 0, who.velocity.z) if not v.has("at") and not who.frozen else Vector3.ZERO
	_trail = _trail.lerp((goes * -0.055).limit_length(0.32), 1.0 - exp(-delta * 5.0))
	var pivot := at + Vector3(0, up, 0) + _trail + _drift * (1.0 - smoothstep(0.0, 1.0, _drift_time))
	_place(pivot, goes, delta)
	_shake(delta)
	cuts += int(_cut)
	_cut = false

## The view that counts now. Views whose reason is gone are given back.
func _choose() -> Dictionary:
	for id: String in asked.keys():
		if asked[id].has("of") and not is_instance_valid(asked[id]["of"]):  # What it belongs to is gone. Its questions would ask nothing.
			leave(id)
		elif asked[id].has("as_long") and (not (asked[id]["as_long"] as Callable).is_valid() or not (asked[id]["as_long"] as Callable).call()):
			leave(id)
	if not asked.is_empty():
		return asked[asked.keys().back()]
	var id := "walk"
	if who.swimming:
		id = "swim"
	elif who.ride:
		id = "cycle"
	elif not who.ladder.is_empty():
		id = "climb"
	elif not who.seat.is_empty():
		id = "sit"
	elif who.indoors:
		id = "room"
	elif Vector2(who.velocity.x, who.velocity.z).length() > (3.4 if name_now == "run" else 4.2) and not who.frozen:
		id = "run"
	var v: Dictionary = VIEWS[id].duplicate()
	v["name"] = id
	if id == "cycle":
		v["wide"] += clampf(who.ride_speed / 9.0, 0.0, 1.0) * 5.0
		v["lean"] = func() -> float: return who.model.rotation.z
	return v

func _angles(v: Dictionary, delta: float) -> void:
	if v.get("along") is Node3D:  # One sits inside: the view goes round with it.
		var h := (v["along"] as Node3D).get_global_transform_interpolated().basis.get_euler().y
		if not is_nan(_heading):
			yaw += angle_difference(_heading, h)
			if not _turn.is_empty():
				_turn["from"].x += angle_difference(_heading, h)
				_turn["to"].x += angle_difference(_heading, h)
		_heading = h
	if not _turn.is_empty():
		_turn["gone"] += delta
		var k := smoothstep(0.0, 1.0, float(_turn["gone"]) / float(_turn["time"]))
		var now: Vector2 = (_turn["from"] as Vector2).lerp(_turn["to"], k)
		yaw = now.x
		pitch = now.y
		if k >= 1.0:
			_turn = {}
	elif v.has("behind"):
		var to: float = (v["behind"] as Callable).call()
		if is_nan(to):
			_heading = NAN
		else:
			# Into the bend it looks a little ahead.
			if delta > 0.0 and not is_nan(_heading):
				_bend = lerpf(_bend, clampf(angle_difference(_heading, to) / delta, -1.2, 1.2), 1.0 - exp(-delta * 4.0))
			_heading = to
			if rest <= 0.0 and (Options.on("centre") or v.get("always", false)):
				yaw = lerp_angle(yaw, to + _bend * float(v.get("lead", 0.0)), 1.0 - exp(-delta * float(v.get("rate", 2.0))))
				if v.has("down"):
					pitch = lerpf(pitch, float(v["down"]), 1.0 - exp(-delta * 1.5))
	if not v.has("behind") and not v.has("along"):
		_heading = NAN
		_bend = 0.0
	yaw += float(v.get("creep", 0.0)) * delta

## Softly to where it wants to be, starting softly as well.
func _glide(id: String, now: float, to: float, time: float, delta: float) -> float:
	if _cut:
		return to
	var w := 2.0 / time
	var x := w * delta
	var e := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var off := now - to
	var s: float = _speeds.get(id, 0.0)
	var t := (s + w * off) * delta
	_speeds[id] = (s - w * t) * e
	return to + (off + t) * e

func _place(pivot: Vector3, goes: Vector3, delta: float) -> void:
	var turned := Basis.from_euler(Vector3(pitch, yaw, 0))
	var way := turned.z.normalized()
	_hides = maxf(_hides - delta, 0.0)
	_apart = 0.0 if _cut and _hides > 0.0 else move_toward(_apart, 0.0 if _hides > 0.0 else 1.0, delta * (5.0 if _hides > 0.0 else 1.5))
	var over := side * clampf(shown / 1.6, 0.0, 1.0) * _apart
	var straight := pivot
	if absf(over) > 0.01:
		var out := turned.x * signf(over)
		pivot += out * maxf(reach(pivot, out, absf(over) + 0.08) - 0.08, 0.0)
	global_position = pivot
	global_basis = turned
	_swing = lerpf(_swing, clampf(angle_difference(_last_yaw, yaw) / maxf(delta, 0.001), -3.0, 3.0), 1.0 - exp(-delta * 12.0))
	_last_yaw = yaw
	if far > 0.05:
		var free := reach(pivot, way, far)
		var soft := _cast(_wide, pivot, way, far)
		var want := free if soft < 0.0 else clampf(soft + (WARY - BALL) * 0.5, minf(free, 1.2), free)
		if absf(_swing) > 0.3 or goes.length() > 1.0:  # Where it will be in a moment.
			var soon := reach(pivot + goes * SOON, Basis.from_euler(Vector3(pitch, yaw + _swing * SOON, 0)).z, far)
			want = minf(want, lerpf(free, soon, 0.7)) if soon < free else want
		_pinched = PATIENCE if want < shown - 0.02 else maxf(_pinched - delta, 0.0)
		if _cut:
			shown = free
		elif want < shown:
			shown = minf(free, lerpf(shown, want, 1.0 - exp(-delta * 9.0)))
		elif _pinched <= 0.0:
			shown = minf(want, shown + delta * maxf(OUT, (want - shown) * 3.0))
		shown = minf(shown, free)
	else:
		shown = _glide("shown", shown, 0.0, 0.3, delta)
	if absf(side) > 0.05 and far > 1.0 and _corner(pivot + way * shown, straight, turned.x * -signf(side)):
		_hides = 0.6
	cam.position = Vector3(0, 0, shown)
	cam.rotation = Vector3(0, 0, roll)
	cam.fov = clampf(wide, 35.0, 95.0)
	_thin(who.model, near(cam.global_position, who.model.global_position, who.tall) if cam.current and far > WHOLE else 0.0)

func _shake(delta: float) -> void:
	if _shaking <= 0.0:
		return
	_shaking = maxf(_shaking - delta * maxf(_shaking, 0.25) * 6.0, 0.0)
	var t := Time.get_ticks_msec() * 0.001
	cam.h_offset = sin(t * 61.0) * cos(t * 37.0) * _shaking * 0.10
	cam.v_offset = sin(t * 53.0 + 1.3) * cos(t * 43.0) * _shaking * 0.10
	if _shaking < 0.01:
		_shaking = 0.0
		cam.h_offset = 0.0
		cam.v_offset = 0.0

## How much of an upright body has to go for a camera at this place, 0 to 1.
static func near(eye: Vector3, feet: Vector3, tall: float) -> float:
	var high := clampf(eye.y, feet.y, feet.y + tall)
	var k := 1.0 - smoothstep(GONE, WHOLE, eye.distance_to(Vector3(feet.x, high, feet.z)))
	return k if k < 0.9 else 1.0  # The last few dots would only be dirt on the picture.

func _thin(model: Node3D, k: float) -> void:
	if absf(k - thin) < 0.03 and (k > 0.0 or thin == 0.0):
		return
	thin = k
	for m: GeometryInstance3D in model.find_children("*", "GeometryInstance3D", true, false):
		Look.gone(m, k)

# --- What is in the way ------------------------------------------------------

## How far the camera can go from here without touching anything.
func reach(from: Vector3, way: Vector3, most: float) -> float:
	var got := _cast(_near, from, way, most)
	if got < 0.0:  # Tight against something already: a thin line still tells how far it is free.
		var ray := PhysicsRayQueryParameters3D.create(from, from + way * most, 1, _own + _spared)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		got = most if hit.is_empty() else from.distance_to(hit["position"]) - BALL
	return clampf(got, minf(LEAST, most), most)

## Whether a corner hides the player, or the half of them that looks out beside it.
func _corner(eye: Vector3, body: Vector3, out: Vector3) -> bool:
	for off: float in [0.0, 0.28]:
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(body + out * off, eye, 1, _own + _spared))
		if not hit.is_empty() and not _passes(hit["collider"]) and not _is_thin(get_world_3d().direct_space_state, hit["position"], (eye - body).normalized(), _own + _spared):
			return true
	return false

## -1 when it is in something from the start.
func _cast(ball: SphereShape3D, from: Vector3, way: Vector3, most: float) -> float:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.collision_mask = 1
	var out: Array[RID] = _own + _spared
	var space := get_world_3d().direct_space_state
	var done := 0.0
	for i in 7:  # Past a few people, small things and posts.
		q.exclude = out
		q.motion = way * (most - done)
		q.transform.origin = from + way * done
		var got := space.cast_motion(q)
		if got[0] >= 1.0:
			return most
		var at: float = done + (most - done) * got[0]
		q.transform.origin = from + way * (done + (most - done) * got[1])
		var there := space.intersect_shape(q, 8)
		var through := there.filter(func(hit: Dictionary) -> bool: return _passes(hit["collider"]))
		if not through.is_empty():
			for hit: Dictionary in through:
				out.append(hit["rid"])
		elif not who.indoors and _is_small(there):  # It glides through; what is before the lens has come apart, see before.gdshaderinc.
			for hit: Dictionary in there:
				out.append(hit["rid"])
		elif not who.indoors and _is_thin(space, from + way * at, way, out):
			done = at + 0.75  # Behind it. The rest of the same thing may be a wall.
			if done >= most:
				return most
		elif got[0] <= 0.0 and not there.is_empty():
			return -1.0 if done == 0.0 else done - 0.75
		else:
			return at
	return most

## By its own measures: long or not, it is less than a man's width across, like a lamp, a signal head or a sign on its pole.
static var _across := {}

static func _is_small(there: Array[Dictionary]) -> bool:
	for hit: Dictionary in there:
		var body := hit["collider"] as CollisionObject3D
		if body == null or body is CharacterBody3D or not (body is StaticBody3D):
			return false
		var shape := body.shape_owner_get_shape(body.shape_find_owner(hit["shape"]), 0) if body.shape_owner_get_shape_count(body.shape_find_owner(hit["shape"])) == 1 else null
		if shape == null:
			return false
		var id := shape.get_instance_id()
		if not _across.has(id):
			var size := Vector3.INF
			if shape is BoxShape3D:
				size = shape.size
			elif shape is CylinderShape3D or shape is CapsuleShape3D:
				size = Vector3(shape.radius * 2.0, shape.height, shape.radius * 2.0)
			elif shape is ConvexPolygonShape3D and not shape.points.is_empty():
				var box := AABB(shape.points[0], Vector3.ZERO)
				for q: Vector3 in shape.points:
					box = box.expand(q)
				size = box.size
			var sides := [size.x, size.y, size.z]
			sides.sort()
			_across[id] = sides[1]
		if _across[id] > 0.65:
			return false
	return not there.is_empty()

## A post, a trunk, the arm of a lamp: free on both sides, or above and below.
func _is_thin(space: PhysicsDirectSpaceState3D, at: Vector3, way: Vector3, out: Array[RID]) -> bool:
	var right := way.cross(Vector3.UP).normalized()
	if not right.is_finite() or right.is_zero_approx():
		return false
	for off: Vector3 in [right * 0.55, right.cross(way) * 0.55, right.cross(way) * 0.95]:
		var free := true
		for s: float in [-1.0, 1.0]:
			var from := at - way * 0.25
			var a := from + off * s
			# First to the side: a house is hollow to a ray, so one that began inside its wall would find nothing.
			free = free and space.intersect_ray(PhysicsRayQueryParameters3D.create(from, a, 1, out)).is_empty()
			free = free and space.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + way * 1.1, 1, out)).is_empty()
		if free:
			return true
	return false

## What the camera goes through.
static func _passes(what: Object) -> bool:
	return what != null and (what.has_meta("person") or (what is RigidBody3D and (what as RigidBody3D).mass < LIGHT))
