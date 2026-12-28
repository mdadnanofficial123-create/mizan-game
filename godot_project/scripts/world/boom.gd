extends SpringArm3D
## Holds the camera behind the player. It never goes through anything solid: it is pulled in at once when something is in the
## way, begins to come closer a little before that, and goes back out slowly. `spring_length` is how far away it wants to be.

const BALL := 0.2  # What the camera needs around it, so that nothing is cut open by the edge of the picture.
const WARY := 0.5  # From here on it already comes closer.
const LEAST := 0.02
const OUT := 4.5  # m/s back out.
const CLOSE := 1.3  # Nearer than this the player would fill the picture or be out of it.
const ABOVE := 0.85
const DOWN := 42.0  # Degrees, and right above the head STEEP.
const STEEP := 64.0

var shown := 3.5
var raised := 0.0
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
	# With the back to a wall there is no room behind: the camera goes up over the head and looks down on them instead.
	var tight := smoothstep(CLOSE, 0.45, shown) if spring_length > CLOSE else 0.0
	var at := from + way * shown
	if tight > 0.0:
		tight *= maxf(0.0, _cast(_near, at, Vector3.UP, ABOVE)) / ABOVE
	raised = lerpf(raised, tight, 1.0 - exp(-delta * 9.0)) if tight > raised else tight if tight < raised - 0.3 else lerpf(raised, tight, 1.0 - exp(-delta * 9.0))
	var cam := get_child(0) as Node3D
	cam.position = Vector3(0, 0, shown) + global_basis.inverse() * Vector3(0, ABOVE * raised, 0)
	cam.rotation.x = -deg_to_rad(lerpf(STEEP, DOWN, clampf(shown / 0.4, 0.0, 1.0))) * raised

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
	q.exclude = _own + _spared
	var space := get_world_3d().direct_space_state
	var got := space.cast_motion(q)
	if got[0] <= 0.0 and not space.intersect_shape(q, 1).is_empty():
		return -1.0
	return got[0] * far
