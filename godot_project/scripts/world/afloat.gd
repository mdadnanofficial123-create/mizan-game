extends RefCounted
## How water carries things. The same waves as assets/shaders/water.gdshader, lift by how much of a thing is under water, and
## a drag that grows with the square of the speed. Loose things, wreckage, boats and swimmers all ask here.

const DENSE := 1000.0  # Kilos in a cubic metre of water.

## Height of the water at a place.
static func height(w: Dictionary, p: Vector3) -> float:
	var s: float = {"river": 0.075, "lake": 0.03}.get(w["id"], 0.012) * (0.5 + float(w.get("wind", 0.35)))
	var t := Time.get_ticks_msec() * 0.001
	var a := p.x * 0.55 - t * 1.1 + p.z * 0.2
	var b := p.z * 0.9 + t * 0.8 + p.x * 0.13
	return float(w["level"]) + (sin(a) + 0.6 * sin(b)) * s

## How fast the water itself goes there. It runs in the middle and hardly at the banks.
static func current(w: Dictionary, p: Vector3) -> Vector3:
	var flow: Vector2 = w.get("flow", Vector2.ZERO)
	if flow == Vector2.ZERO:
		return Vector3.ZERO
	var r: Rect2 = w["rect"]
	var across := clampf((p.z - r.position.y) / r.size.y, 0.0, 1.0)
	return Vector3(flow.x, 0, flow.y) * 4.0 * sqrt(4.0 * across * (1.0 - across))

## How many times its own weight the water can lift. `tight` is the share of its room that stays free of water.
static func lift(shape: Shape3D, kilos: float, tight: float) -> float:
	var room := 0.0
	if shape is BoxShape3D:
		room = shape.size.x * shape.size.y * shape.size.z
	elif shape is SphereShape3D:
		room = 4.19 * pow(shape.radius, 3.0)
	elif shape is CylinderShape3D:
		room = PI * shape.radius * shape.radius * shape.height
	else:
		return tight * 3.0
	return minf(room * tight * DENSE / kilos, 40.0)

## One step for a body in water. Lift works under each corner, so that things rock and right themselves.
## Gives the share of it that is under water.
static func carry(b: RigidBody3D, w: Dictionary, ratio: float, tall: float, delta: float) -> float:
	var p := b.global_position
	var under := 0.0
	var round_ := ratio > 12.0 and tall < 0.5
	for k in (1 if round_ else 4):
		var arm := Vector3.ZERO if round_ else b.global_basis * Vector3([-1.0, 1.0, 1.0, -1.0][k], 0, [-1.0, -1.0, 1.0, 1.0][k]) * tall * 0.35
		var q := p + arm
		var deep := clampf((height(w, q) - q.y + tall * 0.5) / tall, 0.0, 1.0)
		if deep > 0.0:
			var share := deep / (1.0 if round_ else 4.0)
			b.apply_force(Vector3.UP * b.mass * 9.8 * ratio * share, arm)
			under += share
	if under <= 0.0:
		return 0.0
	var past := b.linear_velocity - current(w, p)
	# Half the density of water, the side it shows, and how blunt it is.
	var brake := 0.5 * DENSE * tall * tall * 0.9 * under * past.length() / b.mass + 0.9 * under
	b.linear_velocity -= past * minf(0.6, brake * delta)
	b.angular_velocity *= 1.0 - minf(0.5, delta * 3.0 * under)
	return under
