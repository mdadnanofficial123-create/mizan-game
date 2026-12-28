extends Node
## A prebuilt scene, for everything that is worth one: prayer, wudu, reading the Qur'an, reading in the library. (Eating and sleeping are none.)
## It has a camera of its own with a row of shots, black bars that slide in, and E skips it. What happens in it is told by whoever plays it:
##   game.scene.begin(model, people)     from here on the camera is the scene's (begin while the screen is dark, or it cuts)
##   game.scene.shot([view, ...], 4.0)   the first view that nothing stands in the way of; a view is [from, to, look at, angle], and with
##                                       a fifth `true` it goes up and down with the body
##   if await game.scene.wait(2.0): ...  true at once when it is skipped, and from then on always
##   await game.scene.end()
## Places are told from the feet of the person: left, up and ahead, in metres for somebody 1.78 m tall; others get them to their measure.
## The very first time an act is done it is taught step by step, not here: see taught().

const Controls := preload("res://scripts/controls.gd")
const Style := preload("res://scripts/ui/style.gd")
const Look := preload("res://scripts/world/character_look.gd")
const BAR := 0.085  # Of the height of the screen, above and below.

var game: Node3D
var on := false
var skipped := false
var lesson := false  # Taught step by step with the same camera: E goes on to the next step, nothing is skipped.
var went_on := false
var cam: Camera3D
var layer: CanvasLayer
var bars: Array[ColorRect] = []
var hint: Label
var who: Node3D
var others: Array = []
var view := []
var gone := 0.0
var long := 1.0
var since := 0.0
var open := 0.0
var middle := -1.0  # Height of the middle of the body, for shots that go up and down with it.

func _ready() -> void:
	layer = CanvasLayer.new()
	layer.layer = 1
	layer.visible = false
	add_child(layer)
	for i in 2:
		var b := ColorRect.new()
		b.color = Color.BLACK
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(b)
		bars.append(b)
	hint = Style.label("", 12)
	hint.modulate.a = 0.6
	layer.add_child(hint)

## Whether somebody has done this before. The first time is the lesson, from the second on it is a scene.
static func taught(what: String) -> bool:
	return GameState.steps.has(what) or GameState.steps.keys().any(func(k: Variant) -> bool: return str(k).begins_with(what + "_"))

func begin(model: Node3D, people := [], taught_now := false) -> void:
	who = model
	others = people
	skipped = false
	lesson = taught_now
	went_on = false
	on = true
	since = 0.0
	open = 0.0
	view = []
	cam = Camera3D.new()
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.near = 0.05
	var old := get_viewport().get_camera_3d()
	if old:
		cam.far = old.far
		cam.attributes = old.attributes
		cam.cull_mask = old.cull_mask
		cam.global_transform = old.global_transform
	var lamp := OmniLight3D.new()  # A soft light from beside the camera, or a face in the shade is black.
	lamp.omni_range = 3.2
	lamp.light_energy = 0.55
	lamp.light_specular = 0.2
	lamp.light_color = Color("fff1e0")
	lamp.position = Vector3(0.5, 0.4, 0.1)
	cam.add_child(lamp)
	add_child(cam)
	cam.make_current()
	hint.text = Controls.words("E  Continue" if lesson else "E  Skip")
	layer.visible = true
	game.hud.bare(true)
	game.hud.toast_box.visible = false  # What was said before the scene does not stand in it.
	game.hud.hide_prompt()

func end() -> void:
	if not on:
		return
	on = false
	layer.visible = false
	game.hud.bare(false)
	game.player.spring_arm.get_child(0).make_current()
	cam.queue_free()
	cam = null

func shot(views: Array, seconds: float) -> void:
	var good := views.filter(clear)
	view = good[0] if good else views[0]
	gone = 0.0
	middle = -1.0
	long = maxf(seconds, 0.5)
	_look()

## The same shot from the other side as well.
static func both(v: Array) -> Array:
	var m := Vector3(-1, 1, 1)
	return [v, [v[0] * m, v[1] * m, v[2] * m, v[3]]]

## In the world, from a place told as left, up, ahead.
func place(at: Vector3) -> Vector3:
	var tall := Look.height(who) / 1.78
	return who.global_transform.orthonormalized() * (at * tall)

## Nothing stands between the camera and what it looks at, neither at the beginning nor at the end of the shot.
func clear(v: Array) -> bool:
	var space := get_viewport().world_3d.direct_space_state
	var to := place(v[2])
	for k in 2:
		var from := place(v[k])
		var q := PhysicsRayQueryParameters3D.create(to, from + (from - to).normalized() * 0.35, 1, [game.player.get_rid()])
		q.hit_from_inside = false
		var hit := space.intersect_ray(q)
		if hit and hit["position"].distance_to(to) > 0.45:  # A mat, a stool or a desk close to the person belongs to the picture.
			return false
		for n: Node3D in others:
			if n == who or n.is_ancestor_of(who) or not n.is_visible_in_tree():
				continue
			for ahead: float in [0.0, 0.4, 0.8]:  # Whoever bows or prostrates reaches forward.
				var body := n.global_position + n.global_basis.z.normalized() * ahead
				var near := Geometry2D.get_closest_point_to_segment(Vector2(body.x, body.z), Vector2(from.x, from.z), Vector2(to.x, to.z))
				if near.distance_to(Vector2(body.x, body.z)) < 0.36:
					return false
	return true

func _look() -> void:
	if view.is_empty() or not is_instance_valid(who):
		return
	var k := smoothstep(-0.15, 1.15, gone / long)
	var from := place(v_at(0).lerp(v_at(1), k))
	var to := place(v_at(2))
	if view.size() > 4:
		var sk := Look.skeleton_of(who)
		var now := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hips"))).origin.lerp((sk.global_transform * sk.get_bone_global_pose(sk.find_bone("head"))).origin, 0.55).y
		middle = now if middle < -0.5 else lerpf(middle, now, 1.0 - exp(-get_process_delta_time() * 5.0))
		from.y += (middle - to.y) * 0.45
		to.y = middle
	cam.global_position = from
	cam.look_at(to)
	cam.fov = view[3]

func v_at(i: int) -> Vector3:
	return view[i]

func _process(delta: float) -> void:
	if not on:
		return
	since += delta
	gone += delta
	_look()
	open = move_toward(open, 1.0, delta * 2.2)
	var s := get_viewport().get_visible_rect().size
	var high := s.y * BAR * smoothstep(0.0, 1.0, open)
	bars[0].size = Vector2(s.x, high)
	bars[1].size = Vector2(s.x, high)
	bars[1].position = Vector2(0, s.y - high)
	hint.position = Vector2(s.x - hint.size.x - 26.0, s.y - high * 0.5 - hint.size.y * 0.5)

func _unhandled_input(event: InputEvent) -> void:
	if on and since > 0.7 and event.is_action_pressed("interact") and not event.is_echo():
		get_viewport().set_input_as_handled()
		went_on = true
		skipped = not lesson

## In a lesson: until one goes on by oneself.
func go_on() -> void:
	went_on = false
	while on and not went_on:
		await get_tree().process_frame

## Goes on after so many seconds. True as soon as the scene is skipped.
func wait(seconds: float) -> bool:
	var left := seconds
	while left > 0.0 and not skipped:
		await get_tree().process_frame
		left -= get_process_delta_time()
	return skipped
