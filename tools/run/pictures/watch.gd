extends "res://tests/play.gd"
## Plays one of the bots of tests/play.gd (PLAN) with a window, films what the player sees, and notes by itself what no player should see:
## jumps in place, a body inside something solid, people who vanish or jump in sight, jerks of a vehicle, a camera that climbs or jumps.
## OUT=<folder/name>: sheets <name>_0.jpg ... of 6 by 7 pictures, each with its time.   EVERY=0.7 seconds between pictures.   MOSTLY=6 sheets
var every := float(OS.get_environment("EVERY")) if OS.has_environment("EVERY") else 0.7
var most := int(OS.get_environment("MOSTLY")) if OS.has_environment("MOSTLY") else 6
var out := OS.get_environment("OUT")
var sheet_: Image
var n := 0
var t := 0.0
var next := 5.0
var seen := {}
var was_p := Vector3.INF
var was_cam := Vector3.INF
var was_v := 0.0
var was_mode := ""
var was_up := false
var said := {}
const W := 320
const H := 180

func note(kind: String, what: String) -> void:
	said[kind] = int(said.get(kind, 0)) + 1
	if said[kind] <= 25:
		print("WATCH %.1f %s: %s" % [t, kind, what])

func _process(delta: float) -> bool:
	t += delta
	if t >= next and n < most * 42:
		next = t + every * Engine.time_scale
		var im := root.get_texture().get_image()
		if im and not im.is_empty():
			im.convert(Image.FORMAT_RGB8)
			im.resize(W, H, Image.INTERPOLATE_BILINEAR)
			if sheet_ == null:
				sheet_ = Image.create(W * 6, H * 7, false, Image.FORMAT_RGB8)
			var k := n % 42
			sheet_.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(k % 6 * W, k / 6 * H))
			if k == 0:
				print("SHEET %d from %.1f" % [n / 42, t])
			n += 1
			if n % 42 == 0:
				sheet_.save_jpg("%s_%d.jpg" % [out, n / 42 - 1], 0.82)
				sheet_ = null
	return false

func _finalize() -> void:
	if sheet_:
		sheet_.save_jpg("%s_%d.jpg" % [out, n / 42], 0.82)
	print("WATCHED %s in all %s" % [plan, said])

func _physics_process(delta: float) -> bool:
	var g := current_scene
	if g == null or not "crowd" in g or g.crowd == null or not is_instance_valid(g.player) or t < 5.0:
		return false
	var p: CharacterBody3D = g.player
	var mode: String = g.rides.mode
	var cam := root.get_camera_3d()
	var body: Vector3 = p.model.global_position if mode == "" else p.global_position
	if was_p != Vector3.INF and mode == was_mode:
		var by := body.distance_to(was_p)
		if by > 0.45 + p.velocity.length() * delta * 1.5 and mode == "":
			note("player jumps", "%.2f m to %s clip %s frozen %s" % [by, body.snapped(Vector3.ONE * 0.1), p.anim.current_animation, p.frozen])
	if mode != was_mode:
		print("WATCH %.1f mode '%s' -> '%s'" % [t, was_mode, mode])
	was_p = body
	was_mode = mode
	if cam:
		var rel := cam.global_position - p.global_position
		if was_cam != Vector3.INF and rel.distance_to(was_cam) > 0.7:
			note("camera jumps", "%.2f m, mode '%s'" % [rel.distance_to(was_cam), mode])
		was_cam = rel
	var up: bool = p.spring_arm.raised > 0.25
	if up and not was_up:
		note("camera climbs", "at %s mode '%s'" % [body.snapped(Vector3.ONE * 0.1), mode])
	was_up = up
	if mode == "drive" and is_instance_valid(g.rides.car):
		var v: float = g.rides.car.velocity.length()
		if absf(v - was_v) > 2.5:
			note("speed jerks", "%.1f to %.1f m/s, tip %.2f tumbling %s" % [was_v, v, g.rides.car.tip, is_instance_valid(g.rides.car.tumbling)])
		was_v = v
	if Engine.get_physics_frames() % 12 == 0 and mode == "" and p.seat.is_empty() and not p.frozen:
		var q := PhysicsShapeQueryParameters3D.new()
		var s := SphereShape3D.new()
		s.radius = 0.12
		q.shape = s
		q.transform.origin = p.model.global_position + Vector3(0, 0.95, 0)
		q.collision_mask = 1
		q.exclude = [p.get_rid()]
		for hit: Dictionary in p.get_world_3d().direct_space_state.intersect_shape(q, 1):
			note("player inside", "%s at %s clip %s" % [str((hit["collider"] as Node).get_path()).right(70), body.snapped(Vector3.ONE * 0.1), p.anim.current_animation])
	if cam:
		for m: Variant in g.crowd.strangers:
			if not is_instance_valid(m):
				continue
			var at: Vector3 = m.global_position
			var sight: bool = m.visible and m.is_inside_tree() and at.distance_to(cam.global_position) < 40.0 and cam.is_position_in_frustum(at + Vector3(0, 1, 0))
			if seen.has(m):
				var o: Array = seen[m]
				if o[0] and not m.visible and cam.is_position_in_frustum(at + Vector3(0, 1, 0)):
					note("person vanishes", "%s at %.0f m busy %s metas %s" % [m.get_meta("who", ""), at.distance_to(cam.global_position), m.busy, m.get_meta_list()])
				elif o[0] and sight and at.distance_to(o[1]) > 0.8:
					note("person jumps", "%.1f m, %s, at %.0f m, metas %s" % [at.distance_to(o[1]), m.get_meta("who", ""), at.distance_to(cam.global_position), m.get_meta_list()])
			seen[m] = [sight, at]
	return false
