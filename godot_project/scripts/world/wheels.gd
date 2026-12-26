extends Node3D
## Turns the wheels of a vehicle by the way it really goes, and steers those in front. Every vehicle has one of these.

const NEAR := 45.0

var list := []  # [mesh, place, radius, in front, looks to the left]
var was := Vector3.INF
var was_yaw := 0.0
var angle := 0.0
var steer := 0.0
var rest := Transform3D.IDENTITY  # Keeps the wheels on the ground while the body moves on its springs.

func add(mesh: MeshInstance3D, radius: float) -> void:
	list.append([mesh, mesh.position, radius, mesh.position.z > 0.0, mesh.position.x < 0.0])
	add_child(mesh)

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var t := global_transform
	if cam == null or cam.global_position.distance_squared_to(t.origin) > NEAR * NEAR:
		was = Vector3.INF
		return
	if was != Vector3.INF:
		var way := (t.origin - was).dot(t.basis.z.normalized())
		if absf(way) > 0.0003 and absf(way) < 4.0:
			var yaw := t.basis.get_euler().y
			var bend := wrapf(yaw - was_yaw, -PI, PI) / way * 2.6
			steer = lerpf(steer, clampf(atan(bend), -0.6, 0.6), minf(1.0, delta * 8.0))
			angle = fposmod(angle + way, TAU * 100.0)
			for w: Array in list:
				var b := Basis(Vector3.RIGHT, angle / float(w[2]))
				if w[4]:
					b = b * Basis(Vector3.UP, PI)
				if w[3]:
					b = Basis(Vector3.UP, steer) * b
				(w[0] as MeshInstance3D).basis = b
	for w: Array in list:
		(w[0] as MeshInstance3D).position = rest * (w[1] as Vector3)
	was = t.origin
	was_yaw = t.basis.get_euler().y
