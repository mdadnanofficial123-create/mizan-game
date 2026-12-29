extends Node3D
## The people of the city. Strangers walk the pavements, wait at the lights, sit, trade and talk, and
## some answer the adhan. Also moves the family members and tells the traffic who is on the road.

const Names := preload("res://scripts/names.gd")
const Loading := preload("res://scripts/ui/loading.gd")
const Pavements := preload("res://scripts/world/pavements.gd")
const Walker := preload("res://scripts/world/walker.gd")
const Look := preload("res://scripts/world/character_look.gd")
const Postures := preload("res://scripts/world/postures.gd")
const Salah := preload("res://scripts/salah.gd")
const Interactable := preload("res://scripts/interactable.gd")
const View := preload("res://scripts/world/view.gd")

const MASJID := Vector3(19, 0, -17)
const GAP := 0.66  # From one to the next in a row: shoulder to shoulder.
const ABREAST := 9  # In one row of men.
const MEN := 10
const WOMEN := 4
const IMAM := Vector3(0, 0, -2.75)

signal footfall(at: Vector3)

var paths := Pavements.new()
var traffic: Node3D
var world: Node3D
var player: CharacterBody3D
var family := {}
var voice := Callable()  # What somebody says to you beyond the usual.
var habit := Callable()  # The corner somebody walks to by habit, or -1.
var rain := 0.0
var needed := Callable()  # Places that missions need now.
var strangers: Array[Node3D] = []
var greeter: Area3D
var nearby: Node3D  # The stranger close enough to greet.
var rng := RandomNumberGenerator.new()
var info: Dictionary
var fading := {}  # People who are fading out: their tween.
var near_eyes := {}  # Who has faded because the camera is so close: how much.
var last_hour := -1.0
var jamaah: Array[Node3D] = []  # Strangers on their way to the masjid or praying there.
var prayer_step := -1
var prayer_time := 0.0
var prayer_long := 0.0  # What the way into this posture takes longer than usual.
var player_prays := false
var praying := {}  # The prayer the congregation is in.
var doors_open := {}
const CELL := 2.5
var cells := {}  # Who is where, in squares of CELL metres. Filled once per physics step.
var all: Array = []
var tick := 0
var afar: Node3D  # The light figures in the distance, see afar.gd.
var owed := {}  # Time that people far away have not walked yet.

func setup(w: Node3D, p: CharacterBody3D, people: Dictionary) -> void:
	world = w
	traffic = w.traffic
	player = p
	family = people
	rng.seed = 23
	info = GameState.load_json("res://data/crowd.json")
	for n: Node3D in family.values():
		n.crowd = self
	for post: Dictionary in info["posts"]:
		var n := _person(post["type"])
		n.set_meta("post", post)
		n.position = Vector3(post["pos"][0], post["pos"][1], post["pos"][2])
		n.home_yaw = deg_to_rad(float(post["yaw"]))
		n.rotation.y = n.home_yaw
		n.rest_clip = post.get("clip", "idle")
		n.settle_down(post.get("pose", ""))
	var kinds: Array = info["walkers"] + (["man", "woman", "trader", "student", "sister", "worker", "thobe", "elder"] if w.wide else [])
	for i in kinds.size():
		var n := _person(kinds[i])
		n.set_meta("night", i % 3 == 0)
		var c := rng.randi() % paths.corners.size() if i > 9 else paths.nearest(Vector3([-5, 5, -34.5, 34.5][i % 4], 0, [-5, 5, -34.5][i % 3]))
		n.position = paths.corner(c) + Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
		_wander(n)
		# Start part of the way along, so that they do not all leave from corners.
		n.position = n.position.lerp(n.route[0][0], rng.randf_range(0.1, 0.8) if n.route[0][1] == null else 0.0)
		n.arrived.connect(_on_arrived.bind(n))
	for k: Dictionary in w.keepers:
		if k.is_empty():
			continue
		var n := _person(k["type"])
		n.set_meta("post", k)
		n.position = Vector3(k["pos"][0], k["pos"][1], k["pos"][2])
		n.home_yaw = deg_to_rad(float(k["yaw"]))
		n.rotation.y = n.home_yaw
		n.set_meta("key", "at_" + str(k["id"]))
		Names.role(n, str(k["title"]))
		n.rest_clip = k.get("clip", "idle")
		n.set_meta("prays", n.get_meta("prays") and not k.has("pose"))
		n.settle_down(k.get("pose", ""))
	w.traffic.player = p
	# A door the player has used is no longer theirs to close.
	for id: String in world.doors:
		world.doors[id].used.connect(func(_s: Area3D) -> void: doors_open.erase(id))
	if w.wide:  # Whoever walks far away.
		afar = preload("res://scripts/world/afar.gd").new()
		add_child(afar)
		afar.setup(self)
	greeter = Interactable.new()
	greeter.place_id = "stranger"
	greeter.radius = 1.7
	greeter.minor = true
	add_child(greeter)

const SHAPES := [Vector2.ZERO, Vector2(0.5, 0), Vector2(-0.5, -0.2), Vector2(0.9, 0), Vector2(0.1, 0.7), Vector2(0.3, 0.3)]

## The body and the clothes of somebody of this type: [model, look]. Always the same for the same number.
func look_of(type: String, number: int) -> Array:
	var t: Dictionary = info["types"][type]
	var pick := func(v: Array, k: int) -> Variant: return v[absi(hash("%s %d %d" % [type, number, k])) % v.size()]
	var look := {}
	for key: String in t["look"]:
		look[key] = pick.call(t["look"][key], look.size()) if t["look"][key] is Array else t["look"][key]
	look["skin"] = pick.call(info["skins"], 50)
	look["hair"] = pick.call(info["hairs"], 51)
	look["shape"] = SHAPES[number % SHAPES.size()]
	return [t["model"], look]

func _person(type: String) -> Node3D:
	var t: Dictionary = info["types"][type]
	var n := Walker.new()
	add_child(n)
	var look := {}
	for key: String in t["look"]:
		var v: Variant = t["look"][key]
		look[key] = v[rng.randi() % v.size()] if v is Array else v
	look["skin"] = info["skins"][rng.randi() % info["skins"].size()]
	if t["model"] != "elder":
		look["hair"] = info["hairs"][rng.randi() % info["hairs"].size()]
	if t["model"] != "child":  # Bodies differ, as they do in any street.
		look["shape"] = SHAPES[absi(hash(type + str(strangers.size()))) % SHAPES.size()]
	n.dress(t["model"], look)
	n.crowd = self
	var tall := rng.randf_range(0.94, 1.05)
	n.model.scale = Vector3(rng.randf_range(0.93, 1.1), tall, rng.randf_range(0.95, 1.1))
	n.pace = float(t["pace"]) * rng.randf_range(0.88, 1.12)
	n.set_meta("type", type)
	Names.role(n, str(t["title"]))
	n.set_meta("key", "stranger_%d" % strangers.size())
	n.set_meta("line", rng.randi() % 4)
	n.set_meta("prays", t.get("prays", false))
	n.set_meta("female", look.get("female", false))
	strangers.append(n)
	Loading.step(minf(0.90, 0.71 + 0.19 * strangers.size() / 110.0), "Sending people out into the streets")
	return n

func _wander(n: Node3D) -> void:
	var here := paths.nearest(n.position)
	var goal := rng.randi() % paths.corners.size()
	var local := rng.randf() < 0.6  # Most walks end near the player, so the streets around stay busy.
	for i in 14:
		if goal != here and paths.corner(goal).distance_to(player.global_position if local else n.position) < (55.0 if local else 110.0):
			break
		goal = rng.randi() % paths.corners.size()
	if habit.is_valid():
		var usual: int = habit.call(n)
		goal = usual if usual >= 0 and usual != here else goal
	var way := paths.route(paths.corner(here), paths.corner(goal))
	# From the middle of a street, to its corner first. Never straight over the road.
	if way.is_empty() or n.position.distance_to(paths.corner(here)) > 1.0:
		way.push_front([paths.corner(here), null])
	n.go(way)

func _on_arrived(n: Node3D) -> void:
	if n in jamaah:
		return
	await get_tree().create_timer(rng.randf_range(1.0, 5.0)).timeout
	if is_instance_valid(n) and n.route.is_empty() and not n in jamaah:
		_bring_closer(n)
		_wander(n)

## Someone far away starts the next walk near the player, but out of sight, so streets stay alive.
func _bring_closer(n: Node3D) -> void:
	var here := player.global_position
	if n.global_position.distance_to(here) < 75.0 or watched(n.global_position):
		return
	var camera := get_viewport().get_camera_3d()
	for i in 12:
		var c := paths.corner(rng.randi() % paths.corners.size())
		var far := c.distance_to(here)
		if far > 38.0 and far < 70.0 and (camera == null or not camera.is_position_in_frustum(c + Vector3(0, 1, 0))):
			n.global_position = c
			return

## A real person steps in for a light figure from afar, in the same place and on the same way. The one it looks like, or somebody of the same outfit
## who is far off themselves and unseen, and with whom the player has nothing open. False if nobody is free.
func take_over(like: Node3D, at: Vector3, corner: int) -> bool:
	var best: Node3D = null
	for n: Node3D in afar.likes:
		if (n == like or (best == null and afar.OUTFITS.get(n.get_meta("type"), "") == afar.OUTFITS[like.get_meta("type")])) and _free_far(n):
			best = n
			if n == like:
				break
	if best == null:
		return false
	best.crossing = null
	best.waiting = null
	best.global_position = at
	best.reset_physics_interpolation()
	var to := paths.corner(corner) - at
	best.rotation.y = atan2(to.x, to.z)
	best.go([[paths.corner(corner), null]])
	best.visible = false
	appear(best, true)
	return true

func _free_far(n: Node3D) -> bool:
	if not n.visible or n.busy or n.crossing != null or n in jamaah or fading.has(n) or near_eyes.has(n):
		return false
	for k: String in ["post", "scene", "stays", "dead", "down", "chatting"]:
		if n.has_meta(k):
			return false
	return n.global_position.distance_squared_to(player.global_position) > 8100.0 and not watched(n.global_position) and absf(GameState.trust(n.get_meta("key"))) < 0.01

# --- Walking -----------------------------------------------------------------

func everyone() -> Array:
	if all.size() != strangers.size() + family.size():
		all = strangers + family.values()
	return all

func _sort_into_cells() -> void:
	cells.clear()
	for n: Node3D in everyone():
		if n.visible:
			var p := n.global_position
			var key := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
			if cells.has(key):
				cells[key].append(n)
			else:
				cells[key] = [n]

## Visible people in the squares around a point: all within 2.5 metres, and some a little further.
func around(p: Vector3) -> Array:
	var out := []
	var x := floori(p.x / CELL)
	var z := floori(p.z / CELL)
	for i in range(x - 1, x + 2):
		for j in range(z - 1, z + 2):
			var here: Variant = cells.get(Vector2i(i, j))
			if here != null:
				out.append_array(here)
	return out

## Keeps people apart. They pass each other on the right.
func push_on(n: Node3D, way: Vector3) -> Vector3:
	var push := Vector3.ZERO
	var right := Vector3(-way.z, 0, way.x)
	for o: Node3D in around(n.global_position):
		if o != n:
			push += _push(n, o.global_position, 0.75, 2.4, way, right)
	return push + _push(n, player.global_position, 1.0, 4.5, way, right)

func _push(n: Node3D, from: Vector3, reach: float, force: float, way: Vector3, right: Vector3) -> Vector3:
	var to := from - n.global_position
	to.y = 0.0
	var d := to.length()
	if d > reach or to.dot(way) < -0.2:
		return Vector3.ZERO
	return (reach - d) * force * ((-to / d if d > 0.01 else right) + right * 0.7)

func on_road() -> Array:
	var out := []
	for n: Node3D in everyone():
		if n.crossing != null and n.visible:
			out.append([n.global_position, 0.35])
	return out

func _physics_process(delta: float) -> void:
	for n: Vector2i in traffic.junctions:
		traffic.junctions[n]["waiting"] = 0
		traffic.junctions[n]["walkers"] = 0
	var eye := player.global_position
	var camera := get_viewport().get_camera_3d()
	var from := camera.global_position if camera else eye
	var ahead := -camera.global_basis.z if camera else Vector3.FORWARD
	tick += 1
	Look.sew(1000)
	_sort_into_cells()
	var i := 0
	for n: Node3D in everyone():
		i += 1
		# Somebody at a post whom nobody can see has nothing to do.
		if not n.visible and not n.busy and n.has_meta("post"):
			if n.anim.active:
				n.anim.active = false
				n.alive.active = false
			continue
		# People far away take one long step instead of four short ones.
		var close: float = n.global_position.distance_squared_to(eye)
		if close > 3600.0:
			owed[n] = float(owed.get(n, 0.0)) + delta
			if (tick + i) % 4 == 0:
				n.step(owed[n])
				owed[n] = 0.0
		else:
			n.step(delta)
			if n.speed > 0.3 and close < 80.0 and n.visible:
				n.strode += n.speed * delta
				if n.strode > 0.42 * n.tall:
					n.strode = 0.0
					footfall.emit(n.global_position)
			# People glance at whoever comes near, not at everyone and not always.
			n.alive.look_at = eye + Vector3(0, player.tall * 0.88, 0) if close < 10.0 and not n in jamaah and (n.busy or (tick / 200 + i) % 3 > 0) and n.rest_pose != "sleep" else null
		if n.crossing != null:
			traffic.junctions[n.crossing]["walkers"] += 1
		elif n.waiting != null:
			traffic.junctions[n.waiting]["waiting"] += 1
		# Limbs move only where the camera could see them.
		if close > 10000.0 and (tick + i) % 4 != 0 and not n.anim.active:
			continue
		var to: Vector3 = n.global_position - from
		var far := to.length()
		var near: bool = n.visible and far < 85.0 and (far < 14.0 or to.dot(ahead) > far * 0.3)
		if n.anim.active != near:
			n.anim.active = near
			n.alive.active = near
	if tick % 3 == 0:
		_doors()
	if tick % 5 == 0:
		for n: Node3D in all:
			if n.visible and (n.low or n.global_position.distance_squared_to(player.global_position) < 30.0):
				n.shape_up()
	if camera:
		_make_way(camera)
	_masjid(delta)
	if tick % 6 == 0:
		_follow_day()
	_find_stranger()

## Opens doors for people who walk through them, and closes them behind.
func _doors() -> void:
	for id: String in world.doors:
		var d: Node3D = world.doors[id]
		var near := around(d.global_position).any(func(n: Node3D) -> bool: return not n.route.is_empty() and n.global_position.distance_to(d.global_position) < (2.4 if d.automatic else 1.5))
		if d.automatic:
			d.held = near
		elif near and not d.is_open:
			d._move(true, 1.0)
			doors_open[id] = true
		elif not near and doors_open.has(id):
			doors_open.erase(id)
			if d.is_open:
				d._move(false, 1.0)

func _follow_day() -> void:
	var hour: float = PrayerClock.hour
	var jump := last_hour < 0.0 or hour < last_hour or hour - last_hour > 0.25
	last_hour = hour
	var wanted: Array = needed.call() if needed.is_valid() else []
	for id: String in family:
		family[id].follow(hour, id in wanted, jump)
	for n in strangers:
		var post: Dictionary = n.get_meta("post", {})
		var out: bool = (hour >= float(post.get("from", 6.0)) and hour < float(post.get("to", 21.5))) if not post.is_empty() else (n.get_meta("night") or (hour > 5.6 and hour < 21.5))
		# In heavy rain some stay at home. Others open an umbrella.
		if rain > 0.3 and post.is_empty() and n.get_index() % 5 < 2:
			out = false
		if n in jamaah or n.has_meta("scene") or n.has_meta("stays"):
			out = true
		if post.has("near") and out and n.global_position.distance_to(player.global_position) > float(post["near"]) + (AFTER if n.visible else 0.0):
			out = false
		if n.has_meta("dead") or n.has_meta("down"):  # Whoever lies hurt in the road does not go home for the rain or the evening.
			out = n.visible
		if n.has_meta("down") and not n.has_meta("no_brolly"):
			continue  # What was in the hand falls: belongings.gd.
		n.shelter(rain > 0.2 and n.get_index() % 5 in [2, 3] and not n in jamaah and not n.busy and not world.is_indoors(n.global_position))
		if out == (n.visible and not fading.has(n)):
			continue
		if jump:
			n.visible = out
			_solid(n, out)
		elif may_change(n, post, out):
			appear(n, out)

const SOON := 32.0  # Metres. Nearer than this nobody comes out of nothing or goes into it,
const INSIDE := 14.0  # Whoever works in a shop comes to it no closer than this while one looks.
const FAR := 120.0  # farther than this a person is a few dots high and may fade even in the picture.
const AFTER := 10.0  # So much farther off than where they came do they go again, or somebody at the border would come and go.

## Whether somebody may come or go now. The same for everybody, with a workplace or without: never close by, never while one looks at them.
func may_change(n: Node3D, post: Dictionary, on: bool) -> bool:
	var far := n.global_position.distance_to(player.global_position)
	if far > FAR:
		return true
	if post.has("near") and on:  # They work inside and are there when one comes: whoever walks towards the shop looks at it.
		return far > INSIDE or not watched(n.global_position)
	if far < SOON and not (post.has("near") and far > float(post["near"])):
		return false
	return not watched(n.global_position)

## Whether the player could see a person standing there.
func watched(at: Vector3) -> bool:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return false
	# Somewhat wider than the picture, because the view can turn quickly.
	var to := at + Vector3(0, 1, 0) - camera.global_position
	return to.length() < 170.0 and (to.length() < 3.0 or to.normalized().dot(-camera.global_basis.z) > 0.36)

## Whether somebody who lies there may be taken away now: far enough off, and nobody is looking. The one rule for the hurt and the dead.
func may_go(at: Vector3) -> bool:
	return at.distance_to(player.global_position) > 25.0 and not watched(at)

func _solid(n: Node3D, on: bool) -> void:
	n.body.get_child(0).set_deferred("disabled", not on)

## Comes into sight or leaves it. Within view this takes a moment, so that nobody pops up or vanishes.
func appear(n: Node3D, on: bool) -> void:
	if fading.has(n):
		if not on:
			return
		(fading[n] as Tween).kill()
		fading.erase(n)
	_solid(n, on)
	if not watched(n.global_position):
		n.visible = on
		_clear(n, 0.0)
		return
	if on and not n.visible:
		_clear(n, 1.0)
	n.visible = true
	var t := create_tween()
	t.tween_method(func(k: float) -> void: _clear(n, k), 1.0 if on else 0.0, 0.0 if on else 1.0, 0.9)
	if not on:
		fading[n] = t
		t.tween_callback(func() -> void:
			fading.erase(n)
			n.visible = false
			_clear(n, 0.0))

func _clear(n: Node3D, k: float) -> void:
	if is_instance_valid(n):
		for m: GeometryInstance3D in n.find_children("*", "GeometryInstance3D", true, false):
			Look.gone(m, k)

## People out for a walk, off the road, between these distances from the player. Nearest first.
func free_walkers(from: float, to: float) -> Array:
	var here := player.global_position
	var out := strangers.filter(func(n: Node3D) -> bool:
		var d := n.global_position.distance_to(here)
		return d > from and d < to and n.visible and not n.busy and n.crossing == null and n.waiting == null and not n.has_meta("post") and not n in jamaah and not n.route.is_empty() and n.global_position.y < 0.2)
	out.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(here) < b.global_position.distance_to(here))
	return out

## Whoever stands right in front of the player's own camera fades, as the player does: see boom.gd.
func _make_way(camera: Camera3D) -> void:
	var own: bool = camera.get_parent() == player.spring_arm
	var now := {}
	for n: Node3D in around(camera.global_position) if own else []:
		var k := View.near(camera.global_position, n.global_position, n.tall)
		if k > 0.0 and not fading.has(n):
			now[n] = k
	for n: Node3D in near_eyes.keys():
		if not is_instance_valid(n):
			near_eyes.erase(n)
		elif not now.has(n):
			near_eyes.erase(n)
			if not fading.has(n):
				_clear(n, 0.0)
	for n: Node3D in now:
		if absf(float(near_eyes.get(n, 0.0)) - now[n]) > 0.03:
			near_eyes[n] = now[n]
			_clear(n, now[n])

# --- Greeting ----------------------------------------------------------------

func _find_stranger() -> void:
	var best: Node3D = null
	var far := 1.7
	for n: Node3D in around(player.global_position):
		var d := n.global_position.distance_to(player.global_position)
		if d < far and n.has_meta("type") and (not n.busy or n.has_meta("chatting")) and n.crossing == null:
			best = n
			far = d
	nearby = best
	greeter.global_position = best.global_position if best else Vector3(0, -50, 0)

func greet(game: Node3D) -> void:
	var n := nearby
	if n == null:
		return
	if await game.fight.sorry(n):
		return
	game.city.banter.stop_for(n)
	n.busy = true
	var pose: String = n.rest_pose
	Look.talk(n.model, true)
	if pose == "":
		var to := player.global_position - n.global_position
		n.rotation.y = atan2(to.x, to.z)
		n.play("talk")
		n.anim.speed_scale = 1.0
	await game.city.banter.with_you(n, "Wa alaykumu s-salam. " + line_for(n))
	if not is_instance_valid(n):
		return
	n.busy = false
	Look.talk(n.model, false)
	if pose == "" and n.route.is_empty():
		n.settle_down()
	game.actions._reward("greet", n, "Gave salam", 1.0)

func line_for(n: Node3D) -> String:
	if voice.is_valid():
		var own: String = voice.call(n)
		if own != "":
			return own
	var lines: Array = info["types"][n.get_meta("type")]["lines"].duplicate()
	var hour: float = PrayerClock.hour
	if hour < 7.0:
		lines = info["times"]["dawn"]
	elif hour > 20.0:
		lines = info["times"]["night"]
	elif n in jamaah:
		lines = info["times"]["prayer"]
	var i: int = n.get_meta("line")
	n.set_meta("line", i + 1)
	return lines[i % lines.size()]

# --- The masjid --------------------------------------------------------------

## Those who are close enough set off when the adhan sounds.
func call_to_prayer() -> void:
	if jamaah.size() > 0:
		_leave_masjid()
	praying = PrayerClock.current()
	var near := strangers.filter(func(n: Node3D) -> bool: return n.get_meta("prays") and not n.has_meta("post") and not n.has_meta("scene"))
	near.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(MASJID) < b.global_position.distance_to(MASJID))
	var men := 0
	var women := 0
	for n: Node3D in near:
		var spot := Vector3.ZERO
		if (women >= WOMEN if n.get_meta("female") else men >= MEN) or not _come_closer(n):
			continue
		if n.get_meta("female"):
			spot = back_place(women)
			women += 1
		else:
			spot = row_place(men - 1) if men > 0 else IMAM  # The nearest man leads.
			men += 1
		n.visible = true
		n.set_meta("seat", carpet() + spot)
		jamaah.append(n)
		_send(n, _to_masjid(n, carpet() + spot))
	prayer_step = -1
	prayer_time = 0.0

## People far off and out of sight start again on a nearer street. False if somebody cannot get there in time.
func _come_closer(n: Node3D) -> bool:
	var unseen := n.global_position.distance_to(player.global_position) > 32.0 and not (n.visible and watched(n.global_position))
	if n.global_position.distance_to(MASJID) < 45.0:
		return n.visible or unseen
	if not unseen:
		return false
	var spots := range(paths.corners.size()).filter(func(i: int) -> bool:
		return paths.corner(i).distance_to(MASJID) < 55.0 and paths.corner(i).distance_to(player.global_position) > 32.0 and not watched(paths.corner(i)))
	if spots.is_empty():
		return false
	n.crossing = null
	n.waiting = null
	n.global_position = paths.corner(spots[rng.randi() % spots.size()]) + Vector3(rng.randf_range(-0.8, 0.8), 0, rng.randf_range(-0.8, 0.8))
	return true

## Place number `k` in the rows of the men: from the middle, right behind the imam, outwards, then the next row.
static func row_place(k: int) -> Vector3:
	var i := k % ABREAST
	return Vector3(GAP * ((i + 1) / 2) * (1.0 if i % 2 else -1.0), 0, -1.0 + 1.35 * (k / ABREAST))

## And of the women, behind the men and beside the way in, so that nobody who comes late walks through their row.
static func back_place(k: int) -> Vector3:
	return Vector3(-0.95 - GAP * k, 0, 1.7)

## Closes the gaps: whoever is there moves up, in the order they stand, and late ones get the places after them.
## `taken`: places at the front that belong to others.
func _close_up(there: Array, taken := 0, taken_back := 0) -> void:
	var order := there + jamaah.filter(func(n: Node3D) -> bool: return not n in there)
	for women: bool in [false, true]:
		var row := order.filter(func(n: Node3D) -> bool: return n.get_meta("female") == women)
		var k := taken_back if women else taken
		if not women and taken == 0 and not row.is_empty():
			var leads := row.filter(func(n: Node3D) -> bool: return n.get_meta("seat") == carpet() + IMAM)
			if leads.is_empty() or not leads[0] in there:  # The one who should lead is not here yet.
				leads = [row[0]]
			row.erase(leads[0])
			leads[0].set_meta("seat", carpet() + IMAM)
		for n: Node3D in row:
			n.set_meta("seat", carpet() + (back_place(k) if women else row_place(k)))
			k += 1

func carpet() -> Vector3:
	return world.places["carpet"]["pos"]

func _send(n: Node3D, points: Array) -> void:
	# Someone in the middle of a crossing finishes it first.
	if n.crossing != null:
		points.push_front(n.route[0])
	n.go(points)

func _to_masjid(n: Node3D, seat: Vector3) -> Array:
	var from := paths.corner(paths.nearest(n.route[0][0] if n.crossing != null else n.global_position))
	var points := []
	if n.crossing == null and n.global_position.distance_to(from) > 0.6:
		points.append([from, null])
	points.append_array(paths.route(from, Vector3(19, 0, -5)))
	points.append_array([[Vector3(19.6, 0, -9.6), null], [Vector3(19.6, 0.05, -12.6), null]])
	if not n.get_meta("female"):
		points.append_array([[Vector3(19.5, 0.05, -14.2), null], [Vector3(19.5, 0.05, -15.9), null]])
	points.append([seat, null, true])
	return points

## Prays together once enough people have come, unless the player is leading a prayer there now.
func _masjid(delta: float) -> void:
	if jamaah.is_empty() or player_prays:
		return
	prayer_time += delta
	if prayer_step < 0:
		var there := jamaah.filter(func(n: Node3D) -> bool: return n.route.is_empty())
		for n: Node3D in there:
			n.home_yaw = PI
			Look.shoes(n.model, false, true)
		if there.size() == jamaah.size() or (there.size() > 0 and prayer_time > 40.0):
			prayer_step = 0
			prayer_time = -1.0  # Time to close up.
			prayer_long = 0.0
			_close_up(there)
			for n: Node3D in jamaah:
				if n in there:
					if n.global_position.distance_to(n.get_meta("seat")) > 0.06:
						n.go([[n.get_meta("seat"), null, true]])
				else:
					n.route[-1][0] = n.get_meta("seat")
		return
	if prayer_time >= 1.9 + prayer_long:
		prayer_time = 0.0
		prayer_long = 0.0
		var order: Array = Salah.order(praying.get("id", "dhuhr"), int(praying.get("rakat", 4)))
		if prayer_step >= order.size():
			_leave_masjid()
			return
		for n in jamaah:
			if not n.route.is_empty():
				continue  # Still coming. Joins the row on arrival.
			n.busy = true
			n.rotation.y = PI
			Look.show_stick(n.model, false)
			if n.get_meta("seat") == carpet() + IMAM:
				prayer_long = maxf(prayer_long, Salah.go(n.model, order[prayer_step][0]) - 0.75)
			else:
				_after_imam(n, order[prayer_step][0])
		prayer_step += 1

## The rows move a moment after the imam.
func _after_imam(n: Node3D, pose: String) -> void:
	await get_tree().create_timer(rng.randf_range(0.35, 0.55), false).timeout
	if is_instance_valid(n) and n.busy and n in jamaah and not player_prays:
		prayer_long = maxf(prayer_long, Salah.go(n.model, pose) - 0.75)

func _leave_masjid() -> void:
	var leaving := jamaah.duplicate()
	jamaah.clear()
	prayer_step = -1
	for n: Node3D in leaving:
		Postures.release(n.model)
		Look.show_stick(n.model, true)
		Look.shoes(n.model, true, true)
		n.busy = false
		n.home_yaw = 0.0
		if n.global_position.z > -10.5 or n.global_position.distance_to(MASJID) > 12.0:
			# Did not make it in time. Finishes a crossing, then walks on.
			if n.crossing == null:
				_wander(n)
			else:
				n.go([n.route[0]])
			continue
		var out := [] if n.get_meta("female") or n.global_position.z > -14.5 else [[Vector3(18.5, 0.05, -15.8), null], [Vector3(18.5, 0.05, -14.2), null]]
		out.append_array([[Vector3(18.4, 0.05, -12.4), null], [Vector3(18.4, 0, -9.6), null], [Vector3(19, 0, -5), null]])
		out.append_array(paths.route(Vector3(19, 0, -5), paths.corner(rng.randi() % paths.corners.size())))
		n.go(out)

## The rows for a prayer the player joins. Everyone who set out is there.
func stand_in_rows() -> Array:
	player_prays = true
	var girl := GameState.is_girl()
	_close_up(jamaah.duplicate(), 2 if girl else 3, 2 if girl else 1)
	for n in jamaah:
		n.busy = true
		n.crossing = null
		n.route = []
		n.global_position = n.get_meta("seat")
		n.rotation.y = PI
		Look.show_stick(n.model, false)
		Look.shoes(n.model, false)
	return jamaah.duplicate()

func rows_done() -> void:
	player_prays = false
	_leave_masjid()

## Close enough to the camera for the feet to be seen.
func near_eye(at: Vector3, far := 14.2) -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam != null and at.distance_squared_to(cam.global_position) < far * far
