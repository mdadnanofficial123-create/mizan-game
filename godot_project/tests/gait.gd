extends SceneTree
## The everyday moves of the player, measured: start, walk, run, stop, turning, stairs and a slope, in an empty place.
## Headless, about twenty seconds: godot --headless --fixed-fps 60 --path godot_project -s tests/gait.gd
## In a window OUT=<file.png> draws a film strip as well, one row for each move. ONLY=stop,turn takes some of them.
##   slip   how fast the foot that carries slides over the ground: of the feet that are down the slower one (cm/s: mean, worst tenth)
##   twist  how fast a foot that is down turns on the spot (degrees a second, worst tenth)
##   under  how deep a foot goes into the ground (cm)
##   air    share of the time in which no foot is near the ground (a run is in the air for a part of it, a walk never)
##   snap   the hardest change of speed of any joint from one picture to the next (degrees a second)

const STEP := 0.16
const DEEP := 0.30
const COLS := 10
const PIC := Vector2i(200, 260)
const LIMITS := {"slip": 25.0, "twist": 140.0, "under": 3.5, "snap": 1300.0, "snap_quick": 1900.0}  # Quick: running and stairs.

var p: CharacterBody3D
var sk: Skeleton3D
var cam: Camera3D
var film: Image
var row := 0
var bad := 0
var rest := 0.0
var ankle := 0.0
var seen := {}

## Height of the ground of this place. Flat, a flight of stairs along +x from x = 20, a slope along +x from x = 40.
func ground(at: Vector3) -> float:
	if at.x > 20.0 and at.x < 30.0:
		return STEP * clampf(floorf((at.x - 20.0) / DEEP) + 1.0, 0.0, 12.0)
	if at.x > 40.0 and at.x < 50.0:
		return tan(deg_to_rad(14.0)) * (at.x - 40.0)
	return 0.0

func block(at: Vector3, size: Vector3, tilt := 0.0) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.62, 0.62, 0.60)
	m.material_override = mat
	b.add_child(m)
	b.position = at
	b.rotation.z = tilt
	root.get_child(-1).add_child(b)

func keys(names: Array) -> void:
	for k: String in ["move_forward", "move_back", "move_left", "move_right", "run", "crouch"]:
		if k in names:
			Input.action_press(k)
		else:
			Input.action_release(k)

func put(at: Vector3, way: float) -> void:
	keys([])
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.yaw = way - PI  # The camera behind; forward is where the body faces.
	p.model.rotation.y = way
	p.reset_physics_interpolation()
	for i in 45:
		await process_frame

## What was shown last. The poses of a skeleton are only complete, with every last touch, at the moment it says that it was updated.
func look() -> Dictionary:
	return seen.duplicate()

func _see() -> void:
	seen = _look()

func _look() -> Dictionary:
	var world := sk.get_global_transform_interpolated()
	var out := {}
	for s: String in [".L", ".R"]:
		var t := world * sk.get_bone_global_pose(sk.find_bone("toes" + s))
		var f := world * sk.get_bone_global_pose(sk.find_bone("foot" + s))
		var way := t.origin - f.origin
		out[s] = [t.origin, atan2(way.x, way.z), f.origin, t * Vector3(0, 0.03 * p.tall / p.model.scale.y, 0)]
	var turns := []
	for i in sk.get_bone_count():
		turns.append(sk.get_bone_pose_rotation(i))
	out["turns"] = turns
	return out

## Plays one move: [[seconds, keys], ...], measures every picture and says what it found.
func move(id: String, plan: Array, from: Vector3, way := PI / 2, runs := false, during := Callable()) -> void:
	if OS.has_environment("ONLY") and not id in OS.get_environment("ONLY").split(","):
		return
	await put(from, way)
	var total := 0.0
	for a: Array in plan:
		total += a[0]
	var frames := int(total * 60)
	var last := look()
	var speeds := []
	var slips := []
	var twists := []
	var under := 0.0
	var deepest := ""
	var air := 0
	var snap := 0.0
	var where := ""
	var part := 0
	var left: float = plan[0][0]
	keys(plan[0][1])
	if during.is_valid():
		during.call()
	for n in frames:
		await process_frame
		left -= 1.0 / 60.0
		if left <= 0.0 and part < plan.size() - 1:
			part += 1
			left = plan[part][0]
			keys(plan[part][1])
		var now := look()
		var low := 9.0
		var still := [9e9, 0.0]
		for s: String in [".L", ".R"]:
			var at: Vector3 = now[s][0]
			var h := at.y - ground(at) - rest
			var h0: float = (last[s][0] as Vector3).y - ground(last[s][0]) - rest
			low = minf(low, minf(h, minf(now[s][2].y - ankle - ground(now[s][2]), now[s][3].y - ground(now[s][3]) - 0.01)))
			if h < under:
				under = h
				deepest = "%s at %.2f s, x %.2f y %.2f, body %.2f %.2f" % [s, n / 60.0, at.x, at.y, p.global_position.x, p.global_position.y]
			if absf(h) < 0.010 and absf(h0) < 0.010:
				var gone := Vector2(at.x - last[s][0].x, at.z - last[s][0].z).length() * 6000.0
				if gone < still[0]:
					still = [gone, rad_to_deg(absf(angle_difference(now[s][1], last[s][1]))) * 60.0]
		if still[0] < 9e8:
			slips.append(still[0])
			if OS.has_environment("DBG") and still[0] > 40.0:
				print("     SLIP %.2f s: %.0f cm/s  L %s -> %s  R %s -> %s  off %s %s stairs %s" % [n / 60.0, still[0], last[".L"][0], now[".L"][0], last[".R"][0], now[".R"][0], p.alive._foot[".L"]["off"], p.alive._foot[".R"]["off"], p.alive.stairs])
			twists.append(still[1])
		if OS.has_environment("DBG"):
			print("     %.2f %s floor %s on %.2f  L %.3f rise %.3f %s  R %.3f rise %.3f %s  drop %.3f hoist %.3f y %.3f slant %.2f tr %.1f" % [n / 60.0, p.anim.current_animation, p.is_on_floor(), p.alive._feet, now[".L"][0].y - ground(now[".L"][0]) - rest, p.alive._foot[".L"].get("rise", 0), p.alive._foot[".L"].get("held"), now[".R"][0].y - ground(now[".R"][0]) - rest, p.alive._foot[".R"].get("rise", 0), p.alive._foot[".R"].get("held"), p.alive._drop, p.hoist, p.global_position.y, p.paces.slant, p.paces.treads])
		if low > 0.03:
			air += 1
		var speed := []
		for i in now["turns"].size():
			speed.append(rad_to_deg((now["turns"][i] as Quaternion).angle_to(last["turns"][i])) * 60.0)
			if not speeds.is_empty() and not "finger" in sk.get_bone_name(i) and not "lid" in sk.get_bone_name(i) and not "toes" in sk.get_bone_name(i):
				var jump := absf(speed[i] - speeds[i])
				if jump > snap:
					snap = jump
					where = "%s at %.2f s" % [sk.get_bone_name(i), n / 60.0]
		speeds = speed
		last = now
		if film and n % maxi(1, frames / COLS) == 0 and n / maxi(1, frames / COLS) < COLS:
			await shoot(n / maxi(1, frames / COLS))
	keys([])
	slips.sort()
	twists.sort()
	var mean := 0.0
	for s: float in slips:
		mean += s / slips.size()
	var worst: float = slips[int(slips.size() * 0.9)] if slips else 0.0
	var turn: float = twists[int(twists.size() * 0.9)] if twists else 0.0
	var wrong := []
	if mean > LIMITS["slip"]: wrong.append("slip")
	if turn > LIMITS["twist"]: wrong.append("twist")
	if under < -LIMITS["under"] / 100.0: wrong.append("under")
	var quick := runs or id.begins_with("stairs")
	if snap > LIMITS["snap_quick" if quick else "snap"]: wrong.append("snap")
	if not runs and air > frames * (0.20 if quick else 0.03): wrong.append("air")
	bad += wrong.size()
	print("GAIT %-12s %4.1f m  slip %5.1f / %5.1f  twist %4.0f  under %4.1f  air %3d%%  snap %5.0f (%s)  %s" % [id, p.global_position.distance_to(from), mean, worst, turn, -under * 100.0, 100 * air / frames, snap, where, " ".join(wrong) if wrong else "ok"])
	if "under" in wrong:
		print("     deepest: ", deepest)
	if film:
		row += 1

func shoot(col: int) -> void:
	var at := p.global_position + Vector3(0, 0.75, 0)
	cam.global_position = at + Vector3(0.5, 0.25, 3.1)
	cam.look_at(at)
	cam.make_current()
	await process_frame
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	var w := im.get_height() * PIC.x / PIC.y
	im = im.get_region(Rect2i((im.get_width() - w) / 2, 0, w, im.get_height()))
	im.resize(PIC.x, PIC.y, Image.INTERPOLATE_LANCZOS)
	film.blit_rect(im, Rect2i(Vector2i.ZERO, PIC), Vector2i(col * PIC.x, row * PIC.y))

func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.save_path = "user://test_gait_%d.json" % OS.get_process_id()
	gs.start_exploring("boy")
	var place := Node3D.new()
	root.add_child(place)
	block(Vector3(20, -0.5, 0), Vector3(120, 1, 60))
	for i in 12:
		block(Vector3((20.0 + DEEP * i + 30.0) / 2.0, STEP * (i + 0.5), 0), Vector3(30.0 - 20.0 - DEEP * i, STEP, 4))
	block(Vector3(45, tan(deg_to_rad(14.0)) * 5.0, 0) + Vector3(sin(deg_to_rad(14.0)), -cos(deg_to_rad(14.0)), 0) * 0.5, Vector3(10.0 / cos(deg_to_rad(14.0)), 1, 4), deg_to_rad(14.0))
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.5, 0)
	sun.shadow_enabled = true
	place.add_child(sun)
	p = load("res://scenes/player.tscn").instantiate()
	place.add_child(p)
	p.dress("young_adult", {})
	cam = Camera3D.new()
	cam.fov = 40
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	place.add_child(cam)
	sk = p.Look.skeleton_of(p.model)
	sk.skeleton_updated.connect(_see)
	rest = sk.get_bone_global_rest(sk.find_bone("toes.L")).origin.y * p.model.scale.y
	ankle = sk.get_bone_global_rest(sk.find_bone("foot.L")).origin.y * p.model.scale.y
	if OS.has_environment("OUT") and DisplayServer.get_name() != "headless":
		film = Image.create(COLS * PIC.x, 14 * PIC.y, false, Image.FORMAT_RGB8)
	var W := ["move_forward"]
	var R := ["move_forward", "run"]
	var o := Vector3(0, 0.02, 8)
	await move("stand", [[2.0, []]], o)
	await move("start", [[1.2, W]], o)
	await move("walk", [[0.8, W], [2.0, W]], o)
	await move("stop", [[1.0, W], [1.2, []]], o)
	await move("stop_later", [[1.25, W], [1.2, []]], o)
	await move("to_run", [[1.0, W], [1.2, R]], o, PI / 2, true)
	await move("from_run", [[1.2, R], [1.2, W]], o, PI / 2, true)
	await move("run_stop", [[1.4, R], [1.4, []]], o, PI / 2, true)
	await move("bend", [[0.8, W], [0.6, ["move_forward", "move_right"]], [0.8, ["move_right"]]], o)
	await move("back", [[0.8, W], [1.4, ["move_back"]]], o)
	await move("spot", [[2.2, []]], o, PI / 2, false, func() -> void: p.face(p.global_position + Vector3(-3, 0, 0.3)))
	await move("stairs_up", [[0.2, []], [2.4, W]], Vector3(19.2, 0.02, 0))
	await move("stairs_down", [[0.2, []], [2.4, W]], Vector3(24.6, STEP * 12 + 0.02, 0), -PI / 2)
	await move("slope", [[0.2, []], [1.6, W], [0.8, []]], Vector3(42, 0.52, 0))
	if film:
		film.save_png(OS.get_environment("OUT"))
	print("GAIT %d wrong" % bad)
	quit(1 if bad else 0)
