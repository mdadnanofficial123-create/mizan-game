extends SpringArm3D
## Holds the camera behind the player. It never goes through anything solid: it is pulled in at once when something is in the
## way, begins to come closer a little before that, and goes back out slowly. `spring_length` is how far away it wants to be.
## Which way it looks is for the mouse alone: nothing here turns or lifts it. Where there is no room the body in front of it fades instead,
## as in any large game. People and small loose things are no walls: the camera passes them, and who is too near to it fades too (crowd.gd).

const BALL := 0.2  # What the camera needs around it, so that nothing is cut open by the edge of the picture.
const WARY := 0.5  # From here on it already comes closer.
const LEAST := 0.02
const OUT := 4.5  # m/s back out.
const LIGHT := 40.0  # Kilos. A loose thing below this does not stop the camera.
const GONE := 0.32  # Metres from the camera to the middle of a body: here nothing of it is left,
const WHOLE := 0.85  # and from here on it is all there.

var shown := 3.5
var thin := 0.0  # How much of the player has faded.
var _spared: Array[RID] = []  # What the player sits in.
var _own: Array[RID] = []
var _near := SphereShape3D.new()
var _wide := SphereShape3D.new()

func _ready() -> void:
	collision_mask = 0  # The arm of the engine only carries the camera: how far is worked out here.
	_near.radius = BALL
	_wide.radius = WARY
	_own = [(get_parent() as CollisionObject3D).get_rid()]
	shown = spring_length
	(get_child(0) as Camera3D).doppler_tracking = Camera3D.DOPPLER_TRACKING_PHYSICS_STEP  # Who passes is heard to pass.

## The vehicle somebody sits in is not in the way, but only as long as they sit in it.
func spare(rid: RID) -> void:
	if not _spared.has(rid):
		_spared.append(rid)

## On foot again: everything is in the way, also what they just got out of. The length goes over to `far` by itself, see _physics_process
## in player.gd. Set at once, the picture jumped by a metre whenever somebody got out.
func settle(far: float) -> void:
	_spared.clear()
	if absf(spring_length - far) > 12.0:
		spring_length = far

func _physics_process(delta: float) -> void:
	var from := global_position
	var way := global_basis.z.normalized()
	var free := reach(from, way, spring_length)
	var soft := _cast(_wide, from, way, spring_length)
	var want := free if soft < 0.0 else clampf(soft + (WARY - BALL) * 0.5, minf(free, 1.2), free)
	shown = minf(free, lerpf(shown, want, 1.0 - exp(-delta * 12.0)) if want < shown else minf(want, shown + delta * maxf(OUT, (want - shown) * 3.0)))
	var cam := get_child(0) as Camera3D
	cam.position = Vector3(0, 0, shown)
	var who := get_parent()
	_thin(who.model, near(cam.global_position, who.model.global_position, who.tall) if cam.current and spring_length > WHOLE else 0.0)

## How much of an upright body has to go for a camera at this place, 0 to 1.
static func near(eye: Vector3, feet: Vector3, tall: float) -> float:
	var up := clampf(eye.y, feet.y, feet.y + tall)
	var k := 1.0 - smoothstep(GONE, WHOLE, eye.distance_to(Vector3(feet.x, up, feet.z)))
	return k if k < 0.9 else 1.0  # The last few dots would only be dirt on the picture.

func _thin(model: Node3D, k: float) -> void:
	if absf(k - thin) < 0.03 and (k > 0.0 or thin == 0.0):
		return
	thin = k
	for m: GeometryInstance3D in model.find_children("*", "GeometryInstance3D", true, false):
		get_parent().Look.gone(m, k)

## How far the camera can go from here without touching anything.
func reach(from: Vector3, way: Vector3, far: float) -> float:
	var got := _cast(_near, from, way, far)
	if got < 0.0:  # Tight against something already: a thin line still tells how far it is free.
		var ray := PhysicsRayQueryParameters3D.create(from, from + way * far, 1, _own + _spared)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		got = far if hit.is_empty() else from.distance_to(hit["position"]) - BALL
	return clampf(got, minf(LEAST, far), far)

## -1 when it is in something from the start.
func _cast(ball: SphereShape3D, from: Vector3, way: Vector3, far: float) -> float:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.transform.origin = from
	q.motion = way * far
	q.collision_mask = 1
	var out: Array[RID] = _own + _spared
	var space := get_world_3d().direct_space_state
	for i in 6:  # Past at most five people and small things.
		q.exclude = out
		q.transform.origin = from
		var got := space.cast_motion(q)
		if got[0] >= 1.0:
			return far
		q.transform.origin = from + way * far * got[1]
		var there := space.intersect_shape(q, 8)
		var through := there.filter(func(hit: Dictionary) -> bool: return _passes(hit["collider"]))
		if through.is_empty():
			if got[0] <= 0.0 and not there.is_empty():
				return -1.0
			return got[0] * far
		for hit: Dictionary in through:
			out.append(hit["rid"])
	return far

## What the camera goes through.
static func _passes(what: Object) -> bool:
	return what != null and (what.has_meta("person") or (what is RigidBody3D and (what as RigidBody3D).mass < LIGHT))
