extends Node
## Taking what is not yours: cars with or without a driver, things out of people's hands and pockets, goods from a
## shelf. It can work. People remember, shops watch, owners report it, and what was gained that way carries no blessing.

const Names := preload("res://scripts/names.gd")
const Wheel := preload("res://scripts/world/wheel.gd")
const Panels := preload("res://scripts/world/panels.gd")
const Aisle := preload("res://scripts/world/aisle.gd")
const Tumble := preload("res://scripts/world/tumble.gd")
const Roads := preload("res://scripts/world/roads.gd")
const MODELS := {"car": "hatch", "van": "van", "pickup": "pickup", "truck": "truck", "tuktuk": "tuktuk", "sport": "sport", "bus": "bus", "motorbike": "motorbike", "scooter": "scooter", "quad": "quad"}
## Vehicles that stand about in the open city, each near a place: [kind, place, colour].
const ABOUT := [["quad", "farm", "6f7a5c"], ["motorbike", "warehouse", "23272c"], ["scooter", "cafe", "c98a2e"], ["sport", "mall", "c23b2e"], ["truck", "dock_office", "33506e"], ["tuktuk", "carpets", "2f7d6b"], ["scooter", "college", "4f7a8c"], ["bus", "stable", "b5552e"], ["quad", "lake", "7a2f34"], ["pickup", "airport", "d8c9a4"]]

var game: Node3D
var spot: Area3D
var near := {}  # {car} from the traffic or {parked} at the kerb.
var tick := 0.0
var alarm := 0.0
var alarm_at := Vector3.ZERO
var beep := 0.0

func start() -> void:
	_stand_about()
	spot = game.place("carjack", Vector3(0, -60, 0), 2.3, func() -> String:
		if near.is_empty() or game.rides.mode != "" or game.fight.foe:
			return ""
		return ("Order the driver out" if Aisle.has(near["kind"]) else "Drag the driver out") if near.has("car") else "Break into this vehicle", func() -> void: await take_vehicle())

## Finds room near each place, off the road, and parks something there.
func _stand_about() -> void:
	var Streets: GDScript = game.world.Streets
	for a: Array in ABOUT:
		var half: float = game.city.garage.kinds[MODELS[a[0]]]["half"]
		var spot_at := _room_near(game.world.venues[a[1]]["door"], half)
		if spot_at.is_empty():
			push_warning("No room for a %s near %s" % [a[0], a[1]])
			continue
		Streets.parked(game.world, a[0], spot_at[0], spot_at[1], Color(a[2]))

func _room_near(by: Vector3, half: float) -> Array:
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.4, 1.6, half * 2.0 + 4.0)
	q.shape = box
	for r in range(5, 40, 2):
		for i in 20:
			var at := by + Vector3(r, 0, 0).rotated(Vector3.UP, i * TAU / 20.0)
			at.y = 0.0
			if absf(at.x) > 215.0 and by.x > -220.0 or not game.world.water_at(at).is_empty() or game.world.is_indoors(at) or game.city.guide.road_far(at) < 5.0 + half * 0.4:
				continue
			for yaw: float in [0.0, PI / 2.0]:
				q.transform = Transform3D(Basis(Vector3.UP, yaw), at + Vector3(0, 1.1, 0))
				if game.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
					return [at, yaw]
	return []

func _physics_process(delta: float) -> void:
	if not GameState.explore:
		return
	if alarm > 0.0:
		alarm -= delta
		beep -= delta
		if beep <= 0.0:
			beep = 0.7
			game.sound.play("horn", alarm_at, -4.0, 1.25)
	tick -= delta
	if tick > 0.0 or game.busy:
		return
	tick = 0.15
	near = {}
	var at: Vector3 = game.player.global_position
	var best := 3.6
	if game.rides.mode == "" and not game.actions.is_child(game.player):
		for c: Dictionary in game.world.traffic.cars:
			var d: float = c["node"].global_position.distance_to(at)
			if d < best + float(c["half"]) - 2.0 and float(c["v"]) < 1.2 and MODELS.has(c["kind"]) and not c["rider"]:
				best = d
				near = {"car": c, "node": c["node"], "kind": c["kind"]}
		for w: Dictionary in game.world.parked_cars:
			if w["node"].visible:
				var d: float = w["node"].global_position.distance_to(at)
				if d < best + maxf(0.0, Panels.Car.SIZE[w["kind"]].z / 2.0 - 2.0):  # The door of a bus is far from its middle.
					best = d
					near = {"parked": w, "node": w["node"], "kind": w["kind"]}
	if not near.is_empty() and game.city.wreck.lost(near["node"]):
		near = {}
	# Never in the way of one's own car.
	if game.rides.car.global_position.distance_to(at) < best:
		near = {}
	spot.global_position = door(near) if not near.is_empty() else Vector3(0, -60, 0)
	for c: CharacterBody3D in game.rides.fleet.duplicate():
		if c.state.get("stolen", false) and c != game.rides.car and c.global_position.distance_to(at) > 130.0:
			_forget(c)

## The driver sits on the left. One stands behind the edge of the door, where it does not hit one as it swings open.
func door(what: Dictionary) -> Vector3:
	var n: Node3D = what["node"]
	var kind: String = what.get("kind", "")
	if Aisle.has(kind):
		return n.global_transform.orthonormalized() * Aisle.before(kind)
	if Panels.drivers_door(kind) != "" and Panels.Car.parts(kind + "_parts").has("door_fl"):
		var hinge: Vector3 = (Panels.Car.parts(kind + "_parts")["door_fl"][1] as Transform3D).origin
		return n.global_position + n.global_basis.x.normalized() * (hinge.x + 0.33) + n.global_basis.z.normalized() * (hinge.z - 1.02)
	if Wheel.has(kind):
		return n.global_position + n.global_basis.x.normalized() * 1.25 + n.global_basis.z.normalized() * (Wheel.AT[kind][0].z - 0.1)
	return n.global_position + n.global_basis.x.normalized() * 1.25 + n.global_basis.z.normalized() * 0.35

func _forget(c: CharacterBody3D) -> void:
	game.rides.fleet.erase(c)
	game.city.wreck.known.erase(c)
	c.queue_free()

func take_vehicle() -> void:
	var what := near
	if what.is_empty():
		return
	var p: CharacterBody3D = game.player
	var n: Node3D = what["node"]
	p.set_frozen(true)
	var at := door(what)
	var out: Vector3 = n.global_basis.x.normalized() * (-1.0 if Aisle.has(what["kind"]) else 1.0)  # The door of a bus is on the right.
	p.face(at - out)
	var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	t.tween_property(p, "global_position", Vector3(at.x, p.global_position.y, at.z) + out * 0.25, 0.3)
	if what.has("car"):
		what["car"]["dwell"] = 8.0
		what["car"]["v"] = 0.0
	await t.finished
	if what.has("car") and (what["car"].get("locked", false) or game.city.mind.at_the_door(what["car"]) != "out"):
		await _shut_out(what, at)
		return
	if what.has("car"):
		p.act("interact")
		p.touch(at + Vector3(0, 0.95, 0), 0.3)
		await game.actions.wait(0.35)
		game.sound.play("car_door_open", at)
		await _drag_out(what, at)
	var paint: String = what["parked"]["color"].to_html(false) if what.has("parked") else str(what["car"].get("color", "4f7a8c"))
	var state: Dictionary = game.city.garage.new_state(MODELS[what["kind"]], paint, true)
	state["stolen"] = true
	state["fuel"] = maxf(12.0, float(state["fuel"]))
	state["dents"] = 0.0
	game.city.wreck.inherit(n, state)
	# The one that stood there gives way to one that can be driven, on the same spot to the hair.
	var c: CharacterBody3D = game.rides.new_car(state)
	c.global_position = n.global_position
	c.rotation.y = n.global_rotation.y
	c.reset_physics_interpolation()
	if what.has("car"):
		game.world.traffic.remove_car(what["car"])
		game.world.traffic.refill(p.global_position)
	else:
		n.visible = false
		for b: CollisionShape3D in n.find_children("*", "CollisionShape3D", true, false):
			b.set_deferred("disabled", true)
	near = {}
	game.rides.car = c
	if what.has("car"):  # The door the driver was pulled out of stands open, also on this one.
		var id := Panels.drivers_door(what["kind"])
		var made := Panels.model(c)
		if Aisle.has(what["kind"]) and Panels.split(made, what["kind"]):
			Aisle.swing(made, what["kind"], 1.0, 0.0)
		elif id != "" and Panels.split(made, what["kind"]) and Panels.part(made, id):
			Panels.part(made, id).transform = Panels.pose(made, id, WIDE)
			Panels.solid(made, id, true)
	if what.has("car"):
		p.set_frozen(false)
		await game.rides.get_in(true)
	else:
		await _smash(c)
		p.set_frozen(false)
		await game.rides.get_in(false, _hotwire.bind(c))
		if not c.state.get("runs", false):
			GameState.deed("people", "car_try", "Broke into somebody's car", -7.0, {"choice": "tried"})
			return
	GameState.deed("people", "car_theft", "Stole a vehicle", -14.0, {"choice": "stole", "barakah": -10.0})
	report("car_theft", 0.0 if what.has("car") else 0.35)  # The driver calls for themselves, see mind.gd.

const BLOW := 0.37  # When the elbow lands in "smash", as a share of the clip.

## The driver's window goes in with an elbow. Everybody near hears it, and some vehicles start to howl.
func _smash(c: CharacterBody3D) -> void:
	var p: CharacterBody3D = game.player
	var made := Panels.model(c)
	var id := Panels.drivers_door(c.spec["model"])
	if id == "" or not Panels.split(made, c.spec["model"]) or Panels.pane(made, id) == null:
		return
	var pane := Panels.pane(made, id)
	var box := pane.mesh.get_aabb()
	var mid: Vector3 = pane.global_transform * box.get_center()
	var out: Vector3 = c.global_basis.x.normalized() * (1.0 if id == "door_fl" else -1.0)
	# A high cab: the fist, at the lower part of the pane, and one stands an arm further off.
	var high: bool = pane.global_transform.origin.y + box.position.y - p.global_position.y > 1.3
	if high:
		mid.y += box.size.y * -0.5 + 0.18
	# The recorded elbow lands ahead and to the left of where one stood.
	var stand := mid + out * (REACH + (0.22 if high else 0.0)) - out.cross(Vector3.UP) * ASIDE
	stand.y = p.global_position.y
	var way := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	p._play("walk")
	way.tween_property(p, "global_position", stand, clampf(p.global_position.distance_to(stand) / 1.6, 0.12, 1.2))
	await way.finished
	p.face(p.global_position - out)
	await game.actions.wait(0.3)
	var clip := "smash" if p.anim.has_animation("smash") else "punch"
	p.alive.flow(0.14)
	p.anim.speed_scale = 1.0
	p.anim.play(clip, 0.0)
	var long: float = p.anim.get_animation(clip).length
	if high:
		await game.actions.wait(long * BLOW - 0.2)
		p.alive.grips = {".R": mid - out * 0.04}
		p.alive.grip = 1.0
		await game.actions.wait(0.2)
	else:
		await game.actions.wait(long * BLOW)
	if not is_instance_valid(pane):
		return
	pane.visible = false
	p.alive.grip = 0.0
	c.state["pane"] = id
	c.state["glass"] = minf(float(c.state.get("glass", 100.0)), 88.0)  # The garage puts in a new one.
	game.city.breakage.burst(Transform3D(c.global_basis.orthonormalized(), mid), Vector3(0.05, box.size.y * 0.8, box.size.z * 0.8), -out * 2.2, 70)
	game.sound.play("bottle", mid, 10.0, 1.15)
	game.sound.play("tool", mid, 0.0, 1.5)
	GameState.practise("sleight", 4.0)
	report("car_try", 0.1)
	if randf() < 0.55:
		alarm = 16.0
		alarm_at = mid
	await game.actions.wait(long * (1.0 - BLOW))
	p._play("idle")

const WIDE := 0.95  # How far the door is pulled open.
const REACH := 1.13  # How far from the pane one stands, and how far to the side.
const ASIDE := 0.5

## Sitting at the wheel: the engine has to be brought to life. True when it runs.
func _hotwire(c: CharacterBody3D) -> bool:
	var p: CharacterBody3D = game.player
	if p.anim.has_animation("hotwire") and c.open_air():
		p.anim.play("hotwire", 0.2)
	var w: Control = game.wires
	w.on_turn = func(k: float) -> void:
		if not is_instance_valid(c):
			return
		if k < 0.0:
			game.sound.play("tool", c.global_position, -8.0, 2.0)
			if alarm <= 0.0 and randf() < 0.3:
				alarm = 12.0
				alarm_at = c.global_position
			return
		game.sound.play("engine_start", c.global_position, -4.0 + 4.0 * k, 0.8 + 0.2 * k)
	var runs: bool = await w.play(GameState.skill("mechanics"))
	w.on_turn = Callable()
	GameState.practise("mechanics", 2.0)
	if runs:
		c.state["runs"] = true
		alarm = 0.0
	return runs

## The driver was quicker: the lock clicks, or they put their foot down. Frightened, and on the phone as soon as they are round the corner.
func _shut_out(what: Dictionary, at: Vector3) -> void:
	var p: CharacterBody3D = game.player
	var c: Dictionary = what["car"]
	var n: Node3D = what["node"]
	var off: bool = game.city.mind.at_the_door(c) == "off"
	c["locked"] = true
	p.act("interact")
	p.touch(at + Vector3(0, 0.95, 0), 0.3)
	await game.actions.wait(0.3)
	game.sound.play("tool", at, -4.0, 1.8)
	game.world.traffic.hooted.emit(n.global_position)
	game.hud.show_toast("They put their foot down before you have hold of the door." if off else "The lock clicks. Behind the glass somebody shakes their head and leans on the horn.", 4.0)
	c["mood"] = "wary"
	c["mood_time"] = 30.0
	c["dwell"] = 0.0 if off else 3.0
	near = {}
	tick = 4.0
	await game.actions.wait(0.5)
	p.set_frozen(false)
	GameState.deed("people", "car_try", "Tried to take somebody's car", -7.0, {"choice": "tried"})
	report("car_try", 0.8)

## Somebody was sitting there. They land in the road, and get up angry or afraid.
func _drag_out(what: Dictionary, at: Vector3) -> void:
	var p: CharacterBody3D = game.player
	var car: Node3D = what["node"]
	var side: Vector3 = car.global_basis.x.normalized()
	var sat: Dictionary = game.city.drivers.of(car)
	var id := Panels.drivers_door(what["kind"])
	if id != "" and Panels.split(car, what["kind"]) and Panels.part(car, id):
		await Panels.swing(car, id, WIDE, 0.3).finished
	var n: Node3D = game.city.drivers.double(sat) if not sat.is_empty() else null
	if n == null:
		n = game.city.director._actor(["man", "worker", "trader", "thobe", "student"], [])
	what["car"]["empty"] = true
	if car.has_node("driver"):
		car.get_node("driver").visible = false
	p.anim.play("clinch", 0.15)
	if n == null:
		await game.actions.wait(0.5)
		return
	n.busy = true
	n.route = []
	n.set_meta("down", true)
	n.play("idle")
	if not sat.is_empty() and Aisle.can(n.model, what["kind"]):
		await _ordered_out(n, car, what["kind"])
		_thrown(n, car, -side, 1.6)
		await game.actions.wait(0.7)
		return
	var out := Vector3(float(what["car"]["wide"]) + 0.38, 0.0, Wheel.AT[what["kind"]][0].z - 0.1 if Wheel.has(what["kind"]) else 0.0)
	n.global_position = car.to_global(out)
	n.global_position.y = p.global_position.y
	n.rotation.y = atan2(side.x, side.z)
	n.reset_physics_interpolation()
	if not sat.is_empty():
		# Both hands on their arm, a step back, and they come out sideways, bent and off balance.
		Wheel.sit(n.model, car.global_transform, what["kind"])
		n.model.reset_physics_interpolation()
		var arm: Skeleton3D = n.model.get_meta("skeleton")
		var hold := func(_k: float) -> void:
			if is_instance_valid(arm):
				p.alive.grips = {".L": arm.global_transform * arm.get_bone_global_pose(arm.find_bone("forearm.L")).origin, ".R": arm.global_transform * arm.get_bone_global_pose(arm.find_bone("upper_arm.L")).origin}
		p.alive.grip = 1.0
		var pull := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		pull.tween_method(hold, 0.0, 1.0, 0.25)
		await pull.finished
		var back := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_SINE)
		back.tween_method(hold, 0.0, 1.0, 0.5)
		back.parallel().tween_property(p, "global_position", p.global_position + side * 0.30 - car.global_basis.z.normalized() * 0.55, 0.5)  # Out of their way.
		await Wheel.move(n.model, car, car.to_local(n.global_position), PI / 2.0, Wheel.HAULED, 0.5).finished
		p.alive.grips = {}
		n.model.transform = Transform3D(Basis.from_scale(n.model.scale), Vector3.ZERO)
	else:
		p.act("heave")
		await game.actions.wait(0.25)
	_thrown(n, car, side, 2.8)
	await game.actions.wait(0.7)

## Into the road with them, and up again, angry or afraid.
func _thrown(n: Node3D, car: Node3D, side: Vector3, force: float) -> void:
	var fall := Tumble.fling(n, side * force + car.global_basis.z * 0.2 + Vector3(0, 0.6, 0), 1.0, func(_h: float) -> void: game.sound.play("thud", n.global_position))
	game.city.harm.hurt(n, 9.0, "palm_l", 0.3, true, "thrown")
	GameState.change_trust(game.actions.id_of(n), -60.0)
	game.hud.show_toast("%s: \"%s\"" % [Names.short(n), ["My car! Somebody stop them!", "My children's seats are in there!", "Fear Allah! That is my living!"].pick_random()], 4.0)
	fall.up.connect(func() -> void:
		if n.has_meta("dead") or n.has_meta("dying"):
			return
		n.remove_meta("down")
		game.city.mind.lost_car(n))

## The driver of a bus sits too far from the door for anybody's arm: they get up and come out by themselves, and are pulled off
## the last step.
func _ordered_out(n: Node3D, car: Node3D, kind: String) -> void:
	var p: CharacterBody3D = game.player
	var ground := p.global_position.y
	n.global_position = car.global_transform.orthonormalized() * Aisle.before(kind)
	n.reset_physics_interpolation()
	Wheel.sit(n.model, car.global_transform, kind)
	n.model.reset_physics_interpolation()
	if not Panels.split(car, kind):
		return
	var aside := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	p._play("walk")
	aside.tween_property(p, "global_position", p.global_position + car.global_basis.z.normalized() * 0.95 - car.global_basis.x.normalized() * 0.25, 0.8)
	aside.tween_callback(func() -> void:
		p._play("idle")
		p.face(car.global_transform.orthonormalized() * Aisle.before(kind)))
	await Aisle.leave(n.model, car, car, kind, ground - car.global_position.y)
	n.global_position = Vector3(n.model.global_position.x, ground, n.model.global_position.z)
	n.rotation.y = n.model.global_rotation.y
	n.model.transform = Transform3D(Basis.from_scale(n.model.scale), Vector3.ZERO)
	p.act("push")
	await game.actions.wait(0.25)

## Tells those who could see it (mind.gd): the police hear of it when one of them has made the call. `sure` is the chance that the owner
## finds out and reports it when nobody does, a little later.
func report(what: String, sure := 0.0) -> void:
	if game.city.mind.happened(what, game.player.global_position) or randf() >= sure:
		return
	get_tree().create_timer(randf_range(12.0, 25.0), false).timeout.connect(func() -> void:
		if GameState.explore:
			game.city.law.offence(what, true))

# --- People ------------------------------------------------------------------

## What can be taken from this person now.
func options(n: Node3D) -> Array:
	var out := []
	var asleep := n.has_meta("down")
	var hand: bool = game.city.lift.hand_free()  # One thing at a time.
	if hand and n.brolly and n.brolly.is_open():
		out.append(["Snatch the umbrella", "umbrella"])
	if hand and str(n.model.get_meta("kind")) == "elder" and not game.actions.female(n) and not n.get_meta("no_stick", false):
		out.append(["Take the walking stick", "stick"])
	if (n.model.get_meta("look") as Dictionary).get("bag", "") is String and str((n.model.get_meta("look") as Dictionary).get("bag", "")) != "":
		out.append(["Pull the bag away", "bag"])
	out.append(["Go through the pockets" if asleep else "Pick the pocket", "pocket"])
	return out

func from(n: Node3D) -> void:
	var who := Names.mid(n)
	if game.actions.is_child(n):
		game.hud.show_toast("You take nothing from a child.")
		return
	var all := options(n)
	var i: int = await game.popup.ask(Names.head(n), "%s has not noticed you yet." % Names.start(n) if not n.has_meta("down") else "%s cannot stop you." % Names.start(n), all.map(func(o: Array) -> String: return o[0]) + ["Leave it"], game.popup.LAST)
	if i < 0 or i >= all.size():
		return
	var what: String = all[i][1]
	var p: CharacterBody3D = game.player
	var down := n.has_meta("down")
	game.city.mind.let_go(n)
	n.busy = true
	p.set_frozen(true)
	p.face(n.global_position)
	p.act("pick_up" if down else "interact")
	p.touch(n.global_position + Vector3(0, 0.3 if down else n.tall * (0.62 if what == "umbrella" else 0.5), 0), 0.25)
	await game.actions.wait(0.55)
	p.set_frozen(false)
	var id: String = game.actions.id_of(n)
	var quiet: bool = what == "pocket" and (down or randf() < 0.38 + 0.12 * GameState.skill("sleight") + (0.15 if n.global_basis.z.dot(p.global_position - n.global_position) < 0.0 else 0.0))
	GameState.practise("sleight", 4.0 if quiet else 2.0)
	var got := ""
	var taken := 0
	match what:
		"umbrella":
			n.shelter(false)
			n.brolly.queue_free()
			n.brolly = null
			n.set_meta("no_brolly", true)
			game.city.bag.add("umbrella")
			game.city.arms.take_up("umbrella")
			got = "The umbrella is yours, and the rain is theirs."
		"stick":
			n.set_meta("no_stick", true)
			game.actions.Look.show_stick(n.model, false)
			game.city.bag.add("stick")
			game.city.arms.take_up("stick")
			got = "The stick is worn smooth where a hand has held it for thirty years."
		"bag":
			var look: Dictionary = (n.model.get_meta("look") as Dictionary).duplicate()
			look["bag"] = ""
			game.actions.Look.apply(n.model, n.model.get_meta("kind"), look)
			var coins := randi_range(6, 24)
			GameState.earn(coins, "wrong")
			game.city.bag.add("book")
			taken = coins
			got = "%d coins, a book, and a photograph of somebody's mother." % coins
		"pocket":
			if quiet or down:
				var coins := randi_range(2, 14)
				GameState.earn(coins, "wrong")
				got = "%d coins. Nobody noticed." % coins if not down else "%d coins, from somebody who could not lift a hand." % coins
			else:
				got = "A hand closes around your wrist."
	GameState.deed("people", "theft", "Stole from %s" % who, -9.0 if not down else -12.0, {"choice": what, "barakah": -6.0, "harmed": id, "who": [id]})
	game.hud.show_toast(got, 4.5)
	if quiet:
		game.fight._resume(n) if not down else null
		return
	GameState.change_trust(id, -35.0)
	if down:
		return
	var weak: bool = str(n.model.get_meta("kind")) == "elder" or game.actions.female(n)
	if what != "pocket" and str(n.model.get_meta("kind")) != "elder" and not game.city.pursuit.on():
		# They felt it go. A moment of surprise, and then they run.
		n.anim.speed_scale = 1.0
		n.anim.play("calm", 0.1)
		await game.actions.wait(0.9)
		if is_instance_valid(n) and not n.has_meta("down"):
			game.city.pursuit.begin(n, "umbrella" if what == "umbrella" else "", 12 if what == "umbrella" else taken)
		return
	report("theft")
	if weak or randf() < 0.4:
		n.anim.play("calm", 0.1)
		await game.actions.wait(1.0)
		if is_instance_valid(n) and not n.has_meta("down"):
			game.fight._resume(n)
			game.city.mind.wronged(n, "theft")
	else:
		game.fight._engage(n, false, 3)

# --- Shops -------------------------------------------------------------------

## Something slipped into the bag while the keeper looks away.
func shoplift(id: String) -> void:
	var s: Dictionary = game.city.trade.shops[id]
	var i: int = await game.sheet.open(s["name"], "%s is busy with the shelf behind. Dear things are watched more closely." % s["keeper"], s["sells"].map(func(k: String) -> Dictionary: return {"text": game.city.bag.name_of(k), "note": "Chance to go unseen: %d%%" % roundi(chance(k, id) * 100.0)}))
	if i < 0:
		return
	var item: String = s["sells"][i]
	var luck := chance(item, id)
	GameState.practise("sleight", 4.0)
	GameState.deed("people", "shoplift", "Took %s without paying" % game.city.bag.name_of(item).to_lower(), -7.0, {"choice": item, "barakah": -5.0, "harmed": "shop_" + id, "who": ["shop_" + id]})
	GameState.city.get_or_add("lifted", {})[id] = GameState.day
	if randf() < luck:
		game.city.bag.add(item)
		game.sound.play("cloth", null, -6.0)
		game.hud.comment("It is in your bag, and nobody has said a word. The door seems a long way off.", 4.5)
		return
	GameState.change_trust("shop_" + id, -40.0)
	var k: int = await game.popup.ask(s["keeper"], "\"Open the bag, please.\" The whole shop has gone quiet.", ["Put it back, say sorry", "Pay double", "Run"], game.popup.LAST)
	var cost: int = game.city.trade.price(item, id) * 2
	if k == 1 and GameState.spend(cost):
		game.hud.comment("The coins are counted without a word.")
	elif k == 2:
		game.city.bag.add(item)
		var keeper: Node3D = game.city.service.keeper()
		if keeper and str(keeper.model.get_meta("kind")) != "elder":
			await game.actions.wait(0.2)
			game.city.pursuit.begin(keeper, item, maxi(1, game.city.trade.price(item, id)), id)
		else:
			game.city.law.offence("theft", true)
		game.hud.comment("\"Thief!\" You are out of the door before the bell stops ringing.", 4.0)
	else:
		GameState.change_trust("shop_" + id, 12.0)
		game.city.needs.add("stress", 12.0)
		game.hud.show_toast("\"If you are hungry, ask me,\" the keeper says quietly. That is worse than shouting.", 5.0)

func chance(item: String, id: String) -> float:
	var again: bool = int(GameState.city.get("lifted", {}).get(id, -9)) == GameState.day
	return clampf(0.72 + 0.07 * GameState.skill("sleight") - float(game.city.bag.items[item]["price"]) * 0.02 - (0.3 if again else 0.0) + clampf(GameState.trust("shop_" + id) * 0.002, -0.1, 0.1), 0.05, 0.93)

func morning() -> void:
	alarm = 0.0
	for w: Dictionary in game.world.parked_cars:
		if not w["node"].visible:
			w["node"].visible = true
			for b: CollisionShape3D in w["node"].find_children("*", "CollisionShape3D", true, false):
				b.set_deferred("disabled", false)
	for c: CharacterBody3D in game.rides.fleet.duplicate():
		if c.state.get("stolen", false) and game.rides.mode != "drive":
			if c == game.rides.car:
				game.rides.car = game.rides.fleet[0]
			_forget(c)
