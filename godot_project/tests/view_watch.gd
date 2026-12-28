extends Node
## Looks at the player's camera in every single picture: does it jump, turn by itself, stand in something solid, lose the player?
var p: CharacterBody3D
var arm: Node3D
var jumps: Array[String] = []
var turned := 0.0  # By itself, on foot, with nobody asking.
var pictures := 0
var hidden := 0
var inside := 0
var where := ""
var _was := Vector3.INF
var _body := Vector3.INF
var _yaw := 0.0
var _cuts := 0
var _views := {}

func _init(player: CharacterBody3D) -> void:
	p = player
	arm = p.spring_arm
	process_priority = 200

func clear() -> void:
	jumps.clear()
	turned = 0.0
	pictures = 0
	hidden = 0
	inside = 0
	_was = Vector3.INF

func _process(delta: float) -> void:
	var eye: Vector3 = arm.cam.global_position
	var body: Vector3 = arm._centre
	if arm.cuts == _cuts and _was != Vector3.INF and delta > 0.0:
		var by := (eye - _was).length() - (body - _body).length()
		if by > maxf(0.4, 14.0 * delta):
			var q2 := PhysicsShapeQueryParameters3D.new()
			var big := SphereShape3D.new()
			big.radius = 0.45
			q2.shape = big
			q2.collision_mask = 1
			q2.transform.origin = eye
			var by_what := p.get_world_3d().direct_space_state.intersect_shape(q2, 4).map(func(h: Dictionary) -> String: return "%s/%s" % [h["collider"].get_parent().name if h["collider"] else "?", h["collider"].shape_owner_get_shape(h["collider"].shape_find_owner(h["shape"]), 0)])
			jumps.append("%.2f m in %s at %s (%.2f of %.2f) %s" % [by, arm.name_now, eye.snapped(Vector3.ONE * 0.1), arm.shown, arm.far, by_what])
		if arm.asked.is_empty() and p.ride == null:
			turned += absf(angle_difference(_yaw, arm.yaw))
	_cuts = arm.cuts
	_was = eye
	_body = body
	_yaw = arm.yaw
	pictures += 1
	_views[arm.name_now] = _views.get(arm.name_now, 0) + 1
	if not arm.cam.current or arm.name_now in ["inside"]:
		return
	var space := p.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.08
	q.shape = ball
	q.collision_mask = 1
	q.exclude = arm._own + arm._spared
	q.transform.origin = eye
	for hit: Dictionary in space.intersect_shape(q, 4):
		if not arm._passes(hit["collider"]):
			inside += 1
			where = "%s in %s" % [eye.snapped(Vector3.ONE * 0.1), hit["collider"]]
			break
	var seen := false
	for high: float in [0.35, 0.65, 0.92]:
		var ray := PhysicsRayQueryParameters3D.create(eye, p.model.global_position + Vector3(0, p.tall * high, 0), 1, arm._own + arm._spared)
		var hit := space.intersect_ray(ray)
		seen = seen or hit.is_empty() or arm._passes(hit["collider"])
	hidden += int(not seen)

func says() -> String:
	return "%d pictures %s, jumps %d %s, turned %.3f, hidden %d, inside %d %s" % [pictures, _views, jumps.size(), jumps.slice(0, 4), turned, hidden, inside, where]
