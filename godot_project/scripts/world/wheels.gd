extends Node3D
## Turns the wheels of a vehicle by the way it really goes, and steers those in front, together with the bar and the fork where it has
## them. Every vehicle has one of these, the bicycle too. How far the front stands turned (`steer`) is also where the hands are (saddle.gd).

const NEAR := 45.0
const MOST := {"scooter": 0.30, "motorbike": 0.36, "quad": 0.34}  # Radians to each side, standing: as far as both arms still reach the bar. 0.5 where one has a wheel.
## The axis of the fork: a point on it, and which way it goes up. As modelled in tools/blender/vehicles.py ("steer").
const AXIS := {"motorbike": [Vector3(0, 0.97, 0.405), Vector3(0, 0.66, -0.295)], "scooter": [Vector3(0, 0.95, 0.41), Vector3(0, 0.71, -0.21)],
	"quad": [Vector3(0, 1.0, 0.40), Vector3(0, 0.40, -0.12)], "bicycle": [Vector3(0, 0.60, 0.28), Vector3(0, 0.075, -0.018)]}
const STAND := Vector3(0.02, 0.30, -0.12)  # Where the side stand of the motorbike turns.

var list := []  # [mesh, place, radius, in front, looks to the left]
var was := Vector3.INF
var was_yaw := 0.0
var angle := 0.0
var steer := 0.0
var asked := NAN  # How far whoever steers turns the bar or the wheel, -1 to 1. NAN: nobody tells, then the way it goes shows it.
var rest := Transform3D.IDENTITY  # Keeps the wheels on the ground while the body moves on its springs.
var drop := PackedFloat32Array([0, 0, 0, 0])  # How far each hangs below the springs or is pushed up: front and back on the left, then on the right.
var kind := ""
var bar: MeshInstance3D
var stand: MeshInstance3D
var stands := false  # The side stand is down.
var folded := 0.0  # As modelled it is down.
var base := 2.6  # Metres between the wheels.
var fork := Transform3D.IDENTITY
var shown := NAN

func add(mesh: MeshInstance3D, radius: float) -> void:
	list.append([mesh, mesh.position, radius, mesh.position.z > 0.0, mesh.position.x < 0.0])
	add_child(mesh)
	var ends := list.map(func(w: Array) -> float: return (w[1] as Vector3).z)
	if ends.max() - ends.min() > 0.4:
		base = ends.max() - ends.min()

## What turns about the axis of the fork, as seen from the vehicle.
static func turned(what: String, by: float) -> Transform3D:
	if not AXIS.has(what) or by == 0.0:
		return Transform3D.IDENTITY
	var p: Vector3 = AXIS[what][0]
	var b := Basis((AXIS[what][1] as Vector3).normalized(), by)
	return Transform3D(b, p - b * p)

## Down at once, or up at once: for a vehicle that is only now put there.
func set_stand(down: bool) -> void:
	stands = down
	folded = 0.5  # So that the next picture shows it.

## The wheels of the vehicle below this node.
static func of(machine: Node) -> Node:
	return machine.find_child("Wheels", true, false) if is_instance_valid(machine) else null

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var t := global_transform
	if cam == null or cam.global_position.distance_squared_to(t.origin) > NEAR * NEAR:
		was = Vector3.INF
		return
	var way := 0.0
	var to := steer
	if was != Vector3.INF:
		way = (t.origin - was).dot(t.basis.z.normalized())
		if absf(way) > 0.0003 and absf(way) < 4.0:
			to = clampf(atan(wrapf(t.basis.get_euler().y - was_yaw, -PI, PI) / way * base), -0.6, 0.6)
			angle = fposmod(angle + way, TAU * 100.0)
		else:
			way = 0.0
	if not is_nan(asked):  # Standing, the hands decide. The faster it goes, the more one sees the way it really takes.
		to = lerpf(asked * float(MOST.get(kind, 0.5)), to, clampf(absf(way) / maxf(delta, 0.001) / 5.0, 0.0, 1.0))
	steer = lerpf(steer, to, minf(1.0, delta * 9.0))
	if way != 0.0 or absf(steer - shown) > 0.0005 or is_nan(shown):
		_show()
	for w: Array in list:
		var at: Vector3 = (fork * (w[1] as Vector3)) if w[3] and list.size() == 2 else w[1]
		if list.size() > 2:
			var i := 0 if w[3] else 1
			at.y += drop[i] if at.x > 0.1 else (drop[i + 2] if at.x < -0.1 else (drop[i] + drop[i + 2]) / 2.0)
		(w[0] as MeshInstance3D).position = rest * at
	if stand and folded != (0.0 if stands else 1.0):
		folded = move_toward(folded, 0.0 if stands else 1.0, delta * 3.0)
		var b := Basis(Vector3.RIGHT, 1.45 * smoothstep(0.0, 1.0, folded))
		stand.transform = Transform3D(b, STAND - b * STAND)
	was = t.origin
	was_yaw = t.basis.get_euler().y

func _show() -> void:
	shown = steer
	fork = turned(kind, steer)
	if bar:
		bar.transform = fork
	for w: Array in list:
		var b := Basis(Vector3.RIGHT, angle / float(w[2]))
		if w[4]:
			b = b * Basis(Vector3.UP, PI)
		if w[3]:
			b = (fork.basis if list.size() == 2 else Basis(Vector3.UP, steer)) * b
		(w[0] as MeshInstance3D).basis = b
