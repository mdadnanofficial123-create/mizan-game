extends Node
## What people make of what they see. A deed is announced once, with `happened`. Whoever stands near enough and could see or hear it
## weighs it by who they are, and does one thing: looks on, tells the player off, goes to help, runs, or takes the phone out.
## The police hear of a deed only when such a call has been made to its end, and until then one can speak to the caller.
## This is the only owner of these reactions: whoever is in `acts` is `busy` or on a way that was given here.

const Names := preload("res://scripts/names.gd")
const Held := preload("res://scripts/world/held.gd")
const Alight := preload("res://scripts/world/alight.gd")
const Roads := preload("res://scripts/world/roads.gd")
const MOST := 7  # Never more people at once; the others walk on, as most do in a city.
const AGAIN := 14.0  # Seconds until the same person takes notice again.
## From how far it is seen and heard, how dangerous it looks, how wrong it is, and what the police write down.
const DEEDS := {
	"theft": {"see": 18.0, "hear": 3.0, "danger": 0.1, "wrong": 0.6, "law": "theft"},
	"car_theft": {"see": 26.0, "hear": 12.0, "danger": 0.5, "wrong": 0.9, "law": "car_theft"},
	"car_try": {"see": 20.0, "hear": 10.0, "danger": 0.25, "wrong": 0.6, "law": "car_try"},
	"assault": {"see": 22.0, "hear": 9.0, "danger": 0.65, "wrong": 0.9, "law": "assault"},
	"crash": {"see": 32.0, "hear": 32.0, "danger": 0.15, "wrong": 0.1, "law": "crash"},
	"hit": {"see": 30.0, "hear": 20.0, "danger": 0.3, "wrong": 0.7, "law": ""}}
const SCOLDS := {"theft": ["I saw that! Put it back!", "That is not yours!", "Fear Allah! That belongs to somebody!"],
	"car_theft": ["That is not your car!", "Hey! I have seen your face!", "What are you doing? Get out of there!"],
	"car_try": ["Leave that car alone!", "Hey! That is not yours!"],
	"assault": ["Leave them alone!", "Stop it! What did they do to you?", "Enough! Step back from them!"],
	"crash": ["Watch where you drive!", "Is everybody all right?", "Slow down, there are children here!"],
	"hit": ["You drove right into them!", "Stop the car! Look what you did!", "Were you asleep?"]}
const ON_PHONE := {"theft": "Yes, a theft. Just now. I can still see them.", "car_theft": "They pulled the driver out and took the car. Yes, a moment ago.", "car_try": "Somebody is trying to take a car here.",
	"assault": "Somebody is being beaten in the street. Please come quickly.", "crash": "There has been a crash, and they simply drove on.", "hit": "Somebody has been run over. We need an ambulance, quickly!"}

var game: Node3D
var always := ""  # For the tests and films: everybody does this. "off": nobody does anything.
var driver_does := ""  # The same for a driver whose door is opened: "out", "locks" or "off".
var acts: Array[Dictionary] = []  # {n, do, deed, at, victim, stage, left, phone}
var last := {}  # Person: when they last took notice.
var clock := 0.0
var had := {}  # How many times each answer was given, for the tests.
var scene := {}  # The driver who has got out after a crash: {c, n, stage}

func trait_of(n: Node3D, what: String) -> float:
	return (absi(hash(what + game.actions.id_of(n))) % 101) / 100.0

# --- It happens --------------------------------------------------------------

## Tells everybody who could notice. True when somebody goes for the phone.
func happened(deed: String, at: Vector3, victim: Node3D = null) -> bool:
	if not GameState.explore or always == "off":
		return false
	var d: Dictionary = DEEDS[deed]
	var near: Array = game.crowd.strangers.filter(func(n: Node3D) -> bool: return n != victim and _free(n) and n.global_position.distance_to(at) < maxf(d["see"], d["hear"]))
	near.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	var calls := acts.any(func(a: Dictionary) -> bool: return a["do"] == "call")
	var helps := false
	for n: Node3D in near:
		if acts.size() >= MOST:
			break
		if not _notices(n, at, d):
			continue
		last[n] = clock
		GameState.change_trust(game.actions.id_of(n), -4.0 * float(d["wrong"]))
		var does := _choose(n, at, d, victim, calls, helps)
		calls = calls or does == "call"
		helps = helps or does == "help"
		_begin(n, does, deed, at, victim)
	return calls

func _free(n: Node3D) -> bool:
	return n.visible and not n.busy and n.crossing == null and not n.has_meta("down") and not n.has_meta("dead") and not n.has_meta("scene") and not n in game.crowd.jamaah \
			and clock - float(last.get(n, -99.0)) > AGAIN and not n.has_meta("chatting")

## Heard, or seen: not behind their back and not behind a wall.
func _notices(n: Node3D, at: Vector3, d: Dictionary) -> bool:
	var to := at - n.global_position
	if to.length() < float(d["hear"]):
		return true
	if n.global_basis.z.dot(to.normalized()) < -0.15:
		return false
	var ray := PhysicsRayQueryParameters3D.create(n.global_position + Vector3(0, n.tall * 0.9, 0), at + Vector3(0, 1.3, 0), 1, [n.body.get_rid(), game.player.get_rid()])
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.is_empty() or hit["position"].distance_to(at) < 2.4

## Each answer gets a weight by who they are and what they see, and the heaviest is taken.
func _choose(n: Node3D, at: Vector3, d: Dictionary, victim: Node3D, calls: bool, helps: bool) -> String:
	if game.actions.is_child(n):
		return "run" if float(d["danger"]) > 0.3 else "look"
	if n.has_meta("post") or n.has_meta("stays") or n.rest_pose != "":
		return "look"  # They stay with their work or on their seat.
	if always != "":
		return always
	var brave := trait_of(n, "brave") * (0.75 if game.actions.female(n) else 1.0)
	var close := 1.0 - n.global_position.distance_to(at) / float(d["see"])
	var elder: bool = str(n.model.get_meta("kind")) == "elder"
	var w := {"look": 0.40 + 0.35 * trait_of(n, "curious"),
		"scold": float(d["wrong"]) * (0.25 + 0.6 * brave + (0.2 if elder else 0.0)) - float(d["danger"]) * 0.3,
		"run": 0.0 if elder else float(d["danger"]) * 1.5 * close * (1.2 - brave) + 0.1,
		"call": float(d["wrong"]) * (0.2 + 0.75 * trait_of(n, "honest")) - (0.7 if calls else 0.0) - (0.0 if d["law"] != "" else 0.1),
		"help": -1.0 if victim == null or helps else 0.25 + 0.75 * trait_of(n, "kind") - float(d["danger"]) * 0.35,
		"on": 0.25 + 0.5 * trait_of(n, "haste")}
	var best := "on"
	for k: String in w:
		w[k] = float(w[k]) + randf() * 0.2
		if w[k] > w[best]:
			best = k
	return best

func _begin(n: Node3D, does: String, deed: String, at: Vector3, victim: Node3D = null) -> void:
	had[does] = int(had.get(does, 0)) + 1
	if does == "on":
		return
	if does == "run":
		game.city.nerve.run(n, false, at)
		return
	var a := {"n": n, "do": does, "deed": deed, "at": at, "victim": victim, "stage": "wait", "left": randf_range(0.15, 0.7), "phone": null, "pose": n.rest_pose}
	acts.append(a)
	n.set_meta("minds", true)

## The one it was done to. They do not simply walk on: they call after the player, and then for the police.
func wronged(n: Node3D, deed: String) -> void:
	if always == "off" or n.has_meta("dead") or n.has_meta("dying") or game.actions.is_child(n) or doing(n) != "":
		return
	last[n] = clock
	_begin(n, "call" if always == "call" or trait_of(n, "honest") > 0.15 else "look", deed, game.player.global_position)
	if doing(n) == "call":
		acts[-1]["own"] = true

func doing(n: Node3D) -> String:
	for a in acts:
		if a["n"] == n:
			return a["do"]
	return ""

# --- What they do ------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if game == null or not GameState.explore:
		return
	clock += delta
	for a: Dictionary in acts.duplicate():
		var n: Node3D = a["n"]
		if not is_instance_valid(n) or n.has_meta("down") or n.has_meta("dead") or not n.visible or game.fight.foe == n or game.city.pursuit.who == n or n in game.crowd.jamaah:
			_forget(a)
		elif not a.get("spoken", false):
			_go_on(a, delta)
	if not scene.is_empty():
		_follow_scene()

func _turn(n: Node3D, to: Vector3, delta: float) -> void:
	var way := to - n.global_position
	n.rotation.y = lerp_angle(n.rotation.y, atan2(way.x, way.z), minf(1.0, delta * 4.5))

func _go_on(a: Dictionary, delta: float) -> void:
	var n: Node3D = a["n"]
	a["left"] = float(a["left"]) - delta
	var done: bool = float(a["left"]) <= 0.0
	var seated: bool = a["pose"] != ""
	var me: Vector3 = game.player.global_position
	var watch: Vector3 = me if a["deed"] != "hit" and me.distance_to(n.global_position) < 30.0 else a["at"]
	if a["stage"] != "wait":
		n.alive.look_at = watch + Vector3(0, 1.4, 0)
	if a["stage"] in ["look", "scold", "talk", "out", "dial", "ear"] and not seated:
		_turn(n, watch, delta)
	match a["stage"]:
		"wait":  # Nobody answers in the same instant.
			if not done:
				return
			if not seated:
				n.busy = true
				n.speed = 0.0
				n.anim.speed_scale = 1.0
				n.alive.lean_goal = Vector2.ZERO
				n.play("idle")
			match a["do"]:
				"look": _stage(a, "look", randf_range(3.0, 7.0))
				"scold": _stage(a, "scold", 2.6)
				"help": _walk_to(a)
				"call" when _kerb(n.global_position) != Vector3.INF:  # Nobody telephones in the middle of the lane.
					_to_kerb(a)
				"call": _stage(a, "scold" if a.get("own", false) else "look", randf_range(0.9, 1.6))
		"look", "scold":
			if not done:
				return
			if a["do"] == "call":
				_stage(a, "out", 0.0)
			elif a["stage"] == "scold":
				_stage(a, "look", randf_range(1.5, 3.5))
			else:
				_end(a)
		"out":
			if done:
				_stage(a, "ear", randf_range(6.0, 9.0))
		"ear":
			if done:
				_told(a)
				_stage(a, "away", 0.45)
		"away":
			if done:
				_end(a)
		"aside":
			if n.route.is_empty() or done:
				n.route = []
				n.busy = true
				n.strayed = false
				n.pace = a["pace"]
				n.play("idle")
				_stage(a, "scold" if a.get("own", false) else "look", 1.4)
		"walk":
			var v: Node3D = a["victim"]
			if not is_instance_valid(v) or v.has_meta("calm_pace") or n.global_position.distance_to(v.global_position) > 16.0:  # They have run away: nobody left to help.
				n.pace = a["pace"]
				n.route = []
				n.busy = true
				n.play("idle")
				a["do"] = "look"
				_stage(a, "look", 2.0)
			elif n.global_position.distance_to(v.global_position) < 1.35:
				n.route = []
				n.busy = true
				n.strayed = false
				n.pace = a["pace"]
				a["at"] = v.global_position
				_stage(a, "talk", 3.6)
			elif not done and (n.route.is_empty() or (n.route[-1][0] as Vector3).distance_to(v.global_position) > 1.8):
				_walk_to(a, float(a["left"]))
			elif done:
				n.pace = a["pace"]
				_end(a)
		"talk":
			_turn(n, a["at"], delta)
			if done:
				_end(a)

func _stage(a: Dictionary, what: String, seconds: float) -> void:
	var n: Node3D = a["n"]
	a["stage"] = what
	a["left"] = seconds
	match what:
		"scold":
			n.play("talk_open")
			_say(n, ["My things! Thief!", "Stop them! They took what is mine!"].pick_random() if a.get("own", false) and a["deed"] == "theft" else ("That is my car! Stop!" if a.get("own", false) else (SCOLDS[a["deed"]] as Array).pick_random()))
		"look":
			if a["pose"] == "":
				n.play("idle")
		"talk":
			n.play("talk_open")
			_say(n, ["Are you hurt? Sit down for a moment.", "Easy. I am with you.", "Shall I call somebody for you?"].pick_random())
		"out":  # Out of the pocket as recorded, and the number.
			var out: float = n.anim.get_animation("phone_out").length if n.anim.has_animation("phone_out") else 0.6
			a["left"] = out + 1.5
			a["phone"] = Held.phone(n.model)
			a["phone"].visible = false
			game.Look.talk(n.model, false)
			if n.anim.has_animation("phone_use"):
				a["phone"].transform = Held.lies(n.model)
				n.anim.set_blend_time("phone_out", "phone_use", 0.35)
				n.anim.play("phone_out", 0.25)
				n.anim.queue("phone_use")
			var h: Node3D = a["phone"]
			get_tree().create_timer(Held.DRAWN, false).timeout.connect(func() -> void:
				if is_instance_valid(h):
					h.visible = true)
		"ear":
			a["phone"].transform = Held.in_palm(n.model)
			game.Postures.apply(n.model, "phone_ear", 0.5, "at_ease")
			_say(n, ON_PHONE[a["deed"]])
		"away":
			game.Postures.apply(n.model, "at_ease", 0.4)

## The call is made to its end: now the police know.
func _told(a: Dictionary) -> void:
	var law: String = DEEDS[a["deed"]]["law"]
	if law != "":
		game.city.law.offence(law, true)

func _walk_to(a: Dictionary, most := 9.0) -> void:
	var n: Node3D = a["n"]
	var to: Vector3 = a["victim"].global_position
	var side := (n.global_position - to) * Vector3(1, 0, 1)
	a["pace"] = a.get("pace", n.pace)
	n.pace = maxf(n.pace, 2.2)
	n.busy = false
	n.go([[to + side.normalized() * 1.0, null]])
	n.strayed = true
	a["stage"] = "walk"
	a["left"] = most

func _to_kerb(a: Dictionary) -> void:
	var n: Node3D = a["n"]
	a["pace"] = n.pace
	n.pace = 2.0
	n.busy = false
	n.go([[_kerb(n.global_position), null]])
	n.strayed = true
	a["stage"] = "aside"
	a["left"] = 7.0

## The nearest place on a pavement for somebody who stands on the road, or INF for all others.
func _kerb(at: Vector3) -> Vector3:
	if Roads.edge_far(at) > 0.3:
		return Vector3.INF
	var l := Roads.nearest_lane(at)
	if l.is_empty():
		return Vector3.INF
	var out := Roads.right_of(Roads.heading(l[0], l[1], l[2]))
	for i in range(1, 30):
		for side: float in [1.0, -1.0]:
			var to := at + out * side * i * 0.5
			if Roads.edge_far(to) > 0.9:
				var ray := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.9, 0), to + Vector3(0, 0.9, 0), 1)
				if game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
					return to
	return Vector3.INF

func _say(n: Node3D, text: String) -> void:
	if n.global_position.distance_to(game.player.global_position) < 24.0:
		game.hud.show_toast("%s: \"%s\"" % [Names.short(n), text], 3.4)

## It is over, and they go on with their day.
func _end(a: Dictionary) -> void:
	var n: Node3D = a["n"]
	var seated: bool = a["pose"] != ""
	_forget(a)
	if not seated:
		game.fight._resume(n)

## Something else has taken hold of them: only what was given here is taken back.
func _forget(a: Dictionary) -> void:
	acts.erase(a)
	Held.drop(a["phone"]) if a["phone"] != null else null
	var n: Node3D = a["n"]
	if not is_instance_valid(n):
		return
	n.remove_meta("minds")
	n.alive.look_at = null
	if a.has("pace"):
		n.pace = a["pace"]
	if a["stage"] in ["ear", "away"] and not n.has_meta("down"):
		game.Postures.release(n.model)
	game.Look.talk(n.model, false)

## Somebody else takes hold of them now: the player speaks to them, or robs them.
func let_go(n: Node3D) -> void:
	for a: Dictionary in acts.duplicate():
		if a["n"] == n:
			_forget(a)
	if scene.get("n") == n:
		scene = {}

# --- Speaking to somebody who calls ------------------------------------------

func calling(n: Node3D) -> bool:
	return doing(n) == "call"

## The player steps up to somebody who is about to call the police, or is on the phone already.
func persuade(n: Node3D) -> void:
	var a: Dictionary = acts.filter(func(o: Dictionary) -> bool: return o["n"] == n)[0]
	a["spoken"] = true  # They hold the phone down while they listen.
	game.player.set_frozen(true)
	game.player.face(n.global_position)
	var i: int = await game.popup.ask(Names.head(n), "The phone is in %s hand, and somebody at the other end is asking for the street." % ("her" if game.actions.female(n) else "his"),
		["Admit it and promise to put it right", "Offer 10 coins to forget it", "\"Put that away, or else.\"", "Leave them"], game.popup.LAST)
	game.player.set_frozen(false)
	if not a in acts or not is_instance_valid(n):
		return
	a["spoken"] = false
	var id: String = game.actions.id_of(n)
	var stops := false
	match i:
		0:
			stops = randf() < 0.35 + 0.08 * GameState.skill("calm") + 0.3 * trait_of(n, "kind") + clampf(GameState.trust(id) * 0.01, -0.2, 0.2)
			GameState.practise("calm", 3.0)
			if stops:
				GameState.deed("self", "owned_up", "Admitted a wrong to somebody who saw it", 3.0, {"choice": "honest", "who": [id]})
			game.hud.show_toast("\"Then go and do it now. I will know if you do not.\"" if stops else "\"Tell that to them, not to me.\"", 4.0)
		1:
			if GameState.coins < 10:
				game.hud.show_toast("You do not have ten coins.", 3.0)
			elif trait_of(n, "honest") < 0.45:
				stops = true
				GameState.spend(10)
				GameState.deed("people", "bribe", "Paid a witness to say nothing", -9.0, {"choice": "witness", "barakah": -6.0, "who": [id]})
				game.hud.show_toast("The coins are gone before you have finished the sentence. Neither of you feels better.", 4.0)
			else:
				a["left"] = minf(a["left"], 1.0)
				GameState.change_trust(id, -10.0)
				game.hud.show_toast("\"And now they are trying to buy me. Did you hear that?\"", 4.0)
		2:
			GameState.deed("people", "threat", "Threatened a witness", -8.0, {"choice": "threat", "barakah": -4.0, "harmed": id, "who": [id]})
			GameState.change_trust(id, -25.0)
			stops = trait_of(n, "brave") < 0.55
			if stops:
				_forget(a)
				game.city.nerve.run(n, false, game.player.global_position)
				return
			a["left"] = minf(a["left"], 1.0)
			game.hud.show_toast("\"They are standing right in front of me. Yes, I can describe them.\"", 4.0)
	if stops:
		a["do"] = "look"
		_stage(a, "away", 0.45)

# --- A driver whose door is opened -------------------------------------------

## Out they come, or they lock the door in time, or they put their foot down. The same driver always does the same.
func at_the_door(c: Dictionary) -> String:
	if driver_does != "":
		return driver_does
	var h := absi(hash(str(c["habit"]))) % 100
	var free: bool = game.world.traffic._free_ahead(c, 60.0) > 7.0
	return "off" if h < 18 and free else ("locks" if h < 40 else "out")

## A driver who was pulled into the road and is up again.
func lost_car(n: Node3D) -> void:
	var car: Node3D = game.rides.car
	var how: String = game.city.nerve.of(n)
	n.pace = maxf(n.pace, 1.9)
	game.fight._resume(n)
	if how == "run":
		game.city.nerve.run(n, false, game.player.global_position)
		get_tree().create_timer(6.0, false).timeout.connect(func() -> void:
			if is_instance_valid(n) and not n.busy and not n.has_meta("down"):
				wronged(n, "car_theft"))
	elif how == "call" or not is_instance_valid(car):
		wronged(n, "car_theft")
	else:
		_after_car(n, car)

## After their own car, on foot. If it still stands there they are at its door, and pull it open.
func _after_car(n: Node3D, car: Node3D) -> void:
	var calm: float = n.pace
	n.set_meta("minds", true)
	n.pace = 4.4 * n.tall / 1.75
	_say(n, ["Stop! Stop the car!", "That is my car! Get out!"].pick_random())
	var began := clock
	var there := false
	while is_instance_valid(n) and is_instance_valid(car) and clock - began < 9.0 and not n.busy and not n.has_meta("down"):
		var door := car.global_transform.orthonormalized() * Vector3(float(car.spec["wide"]) + 0.55, 0, 0.0)
		var far := n.global_position.distance_to(door)
		if far > 34.0 or game.rides.mode != "drive" and far < 6.0:
			break
		if far < 0.8 and absf(car.speed) < 0.8:
			there = true
			break
		if n.route.is_empty() or (n.route[-1][0] as Vector3).distance_to(door) > 0.6:
			n.go([[door, null]])
			n.strayed = true
		await get_tree().create_timer(0.2, false, true).timeout
	if not is_instance_valid(n):
		return
	n.remove_meta("minds")
	n.pace = calm
	if n.busy or n.has_meta("down") or n.has_meta("dead"):
		return
	n.route = []
	if there or (is_instance_valid(car) and game.rides.mode == "" and n.global_position.distance_to(game.player.global_position) < 7.0):
		n.busy = true
		if there:
			await _pull_out(n, car)
		if is_instance_valid(n) and not n.has_meta("down"):
			if game.rides.mode == "" and not game.fight.foe and not game.fight.young() and n.global_position.distance_to(game.player.global_position) < 7.0:
				game.fight._engage(n, false, 3)
				return
			game.fight._resume(n)
	wronged(n, "car_theft")

func _pull_out(n: Node3D, car: Node3D) -> void:
	for k in 3:
		if not is_instance_valid(n) or not is_instance_valid(car) or game.rides.mode != "drive" or game.rides.car != car or absf(car.speed) > 1.0 or n.global_position.distance_to(car.global_position) > 3.4:
			return
		var to := car.global_position - n.global_position
		n.rotation.y = atan2(to.x, to.z)
		n.anim.speed_scale = 1.0
		n.anim.play("push", 0.12)
		n.alive.touch(n.global_position + to.normalized() * 0.5 + Vector3(0, 1.15, 0), 0.15, 0.2)
		game.sound.play("thud", n.global_position, -2.0, 1.4)
		if k == 0:
			_say(n, "Get out! Get out of my car!")
		await game.actions.wait(0.95)
	if is_instance_valid(car) and game.rides.mode == "drive" and game.rides.car == car and absf(car.speed) < 1.0 and not game.rides.stepping and not game.busy:
		n.global_position += car.global_basis.x.normalized() * 0.5 - car.global_basis.z.normalized() * 0.7
		await game.rides.get_out()

# --- After a crash -----------------------------------------------------------

## The other driver gets out, looks at the damage, and wants a word.
func crashed(c: Dictionary, force: float) -> void:
	happened("crash", c["node"].global_position)
	if not scene.is_empty() or c["bus"] or c["rider"] or float(c["goal"]) >= 0.0 or force < 2.5 or c.has("chase") or c.has("wreck") or game.city.wreck.lost(c["node"]) or always == "off":
		return
	if always == "" and randf() > 0.65:
		return
	var mark: Vector3 = c["node"].to_local(game.rides.car.hit_at)
	scene = {"c": c, "n": null, "stage": "sits", "until": clock + 45.0}
	_look_at_damage(scene, mark)

func _still(s: Dictionary) -> bool:
	return scene == s and is_instance_valid(s["c"]["node"]) and s["c"] in game.world.traffic.cars and not s["c"].has("chase") and not s["c"].has("wreck") and not game.city.wreck.lost(s["c"]["node"]) \
			and (s["n"] == null or is_instance_valid(s["n"]) and not s["n"].has_meta("down") and not s["n"].has_meta("dead") and game.fight.foe != s["n"])

## While they are out the car waits.
func _follow_scene() -> void:
	if _still(scene):
		scene["c"]["dwell"] = maxf(float(scene["c"]["dwell"]), 1.0)

func _noise(at: Node3D) -> Callable:
	return func(id: String) -> void:
		if is_instance_valid(at):
			game.sound.play(id, at.global_position)

func _look_at_damage(s: Dictionary, mark: Vector3) -> void:
	var c: Dictionary = s["c"]
	var car: Node3D = c["node"]
	await game.actions.wait(1.6)  # The shock, and until the car has come to rest.
	var quiet := 0
	while _still(s) and quiet < 6 and clock < float(s["until"]):
		var was := car.global_position
		await game.actions.wait(0.1)
		quiet = quiet + 1 if is_instance_valid(car) and car.global_position.distance_to(was) < 0.004 else 0
	var sat: Dictionary = game.city.drivers.of(car) if _still(s) else {}
	var n: Node3D = game.city.drivers.double(sat) if not sat.is_empty() else null
	var spot := Alight.place(n, car, c["kind"]) if n else []
	if spot.is_empty():  # Nobody can get out here: they shake their head behind the glass and drive on.
		scene = {}
		return
	s["n"] = n
	n.busy = true
	n.route = []
	n.set_meta("minds", true)
	n.pace = 1.35
	await Alight.out(n, car, c["kind"], c["wide"], spot[0], _noise(car), func() -> void:
		c["empty"] = true
		if car.has_node("driver"):
			car.get_node("driver").visible = false)
	if _still(s):
		var end := signf(mark.z) if absf(mark.z) > float(c["half"]) * 0.5 else 0.0
		var way := []
		if end != 0.0:
			way = [Vector3(float(c["wide"]) + 0.7, 0, end * (float(c["half"]) + 0.8)), Vector3(clampf(mark.x, -0.6, 0.6), 0, end * (float(c["half"]) + 0.85))]
		elif mark.x < 0.0:
			way = [Vector3(float(c["wide"]) + 0.7, 0, -float(c["half"]) - 0.8), Vector3(-float(c["wide"]) - 0.7, 0, -float(c["half"]) - 0.8), Vector3(-float(c["wide"]) - 0.75, 0, mark.z)]
		else:
			way = [Vector3(float(c["wide"]) + 0.85, 0, mark.z)]
		await _go(s, way.map(func(v: Vector3) -> Vector3: return car.global_transform.orthonormalized() * v), 9.0)
	if _still(s):
		n.alive.look_at = car.to_global(Vector3(mark.x, 0.6, mark.z))
		await _face(n, car.to_global(Vector3(mark.x, 0, mark.z)), 1.9)
	if _still(s):
		n.alive.look_at = null
		await _have_word(s)
	if _still(s) and not n.has_meta("dying"):
		var door := Alight.before(n, car, c["kind"])
		var back := []
		if car.to_local(n.global_position).x < float(c["wide"]) + 0.3:
			var e := -1.0 if car.to_local(n.global_position).z < 0.0 else 1.0
			if car.to_local(n.global_position).x < -float(c["wide"]):
				back.append(car.global_transform.orthonormalized() * Vector3(-float(c["wide"]) - 0.7, 0, e * (float(c["half"]) + 0.8)))
			back.append(car.global_transform.orthonormalized() * Vector3(float(c["wide"]) + 0.75, 0, e * (float(c["half"]) + 0.8)))
		back.append(door[0])
		var there := await _go(s, back, 12.0)
		if _still(s) and there:
			await _face(n, door[0] + Vector3(sin(door[1]), 0, cos(door[1])), 0.3)
			await Alight.into(n, car, c["kind"], c["wide"], _noise(car))
			if is_instance_valid(car):
				c.erase("empty")
				if car.has_node("driver") and game.city.drivers.of(car).is_empty():
					car.get_node("driver").visible = true
			_out_of_sight(n)
	if is_instance_valid(car):
		c["dwell"] = minf(float(c["dwell"]), 0.8)
	if is_instance_valid(n):
		n.remove_meta("minds")
		n.alive.look_at = null
		if n.visible and n.busy and not n.has_meta("down") and game.fight.foe != n and not game.busy:
			game.fight._resume(n)
		if c.has("empty") and c in game.world.traffic.cars and is_instance_valid(car):  # Its driver has other things to do now. It is not left without one for ever.
			c["dwell"] = 14.0
			get_tree().create_timer(12.0, false).timeout.connect(func() -> void: c.erase("empty"))
	if scene == s:
		scene = {}

## On foot by these places. True when they got there.
func _go(s: Dictionary, points: Array, most: float) -> bool:
	var n: Node3D = s["n"]
	n.busy = false
	n.go(points.map(func(v: Vector3) -> Array: return [Vector3(v.x, n.global_position.y, v.z), null, v == points[-1]]))
	n.strayed = true
	var began := clock
	while _still(s) and not n.route.is_empty() and clock - began < most:
		await get_tree().physics_frame
	var there: bool = _still(s) and n.route.is_empty()
	if is_instance_valid(n) and not n.has_meta("down") and game.fight.foe != n:
		n.route = []
		n.strayed = false
		n.busy = true
		n.speed = 0.0
		n.anim.speed_scale = 1.0
		n.play("idle")
	return there

func _face(n: Node3D, to: Vector3, seconds: float) -> void:
	var began := clock
	while is_instance_valid(n) and clock - began < seconds:
		_turn(n, to, get_physics_process_delta_time())
		await get_tree().physics_frame

## They walk up to the player, or see them drive away.
func _have_word(s: Dictionary) -> void:
	var n: Node3D = s["n"]
	var me: CharacterBody3D = game.player
	var fast: bool = game.rides.mode == "drive" and absf(game.rides.car.speed) > 2.0
	if fast or n.global_position.distance_to(me.global_position) > 22.0:
		await _drove_on(s)
		return
	n.play("talk_open")
	_say(n, ["Did you not see me?", "Look at that! Look at my car!", "Where were your eyes?"].pick_random())
	await _face(n, me.global_position, 2.2)
	if not _still(s):
		return
	if game.rides.mode == "drive":
		var mine: Node3D = game.rides.car
		var beside := mine.global_transform.orthonormalized() * Vector3(float(mine.spec["wide"]) + 0.65, 0, 0.1)
		if mine.to_local(n.global_position).x < float(mine.spec["wide"]):
			var e := 1.0 if mine.to_local(n.global_position).z > 0.0 else -1.0
			await _go(s, [mine.global_transform.orthonormalized() * Vector3(float(mine.spec["wide"]) + 0.7, 0, e * (float(mine.spec["half"]) + 0.6)), beside], 9.0)
		else:
			await _go(s, [beside], 9.0)
	else:
		var off := (n.global_position - me.global_position) * Vector3(1, 0, 1)
		if off.length() > 1.6:
			await _go(s, [me.global_position + off.normalized() * 1.3], 8.0)
	if not _still(s):
		return
	if n.global_position.distance_to(me.global_position) > 4.0:
		await _drove_on(s)
		return
	await _face(n, me.global_position, 0.4)
	if _still(s) and not game.busy:
		await game._guard(_settle.bind(s))

func _drove_on(s: Dictionary) -> void:
	var n: Node3D = s["n"]
	_say(n, "They are driving off! Did anybody see the number?")
	n.play("talk_open")
	await game.actions.wait(1.4)
	if not _still(s):
		return
	_begin(n, "call", "crash", game.player.global_position)
	while _still(s) and doing(n) != "":
		await get_tree().physics_frame
	if _still(s):
		n.route = []
		n.busy = true

func _settle(s: Dictionary) -> void:
	var n: Node3D = s["n"]
	var id: String = game.actions.id_of(n)
	var dents: float = game.city.wreck.others.get(s["c"]["node"], {}).get("dents", 10.0)
	var cost := clampi(roundi(dents * 0.5), 5, 40)
	n.play("talk_open")
	var i: int = await game.popup.ask(Names.head(n), "\"You drove into me. Who is going to pay for this?\"", ["Say sorry and pay %d coins" % cost, "Say sorry", "\"It was your own fault.\""], 1, 16.0)
	if not is_instance_valid(n):
		return
	n.play("idle")
	if i == 0 and not GameState.spend(cost):
		game.hud.show_toast("You turn your pockets out. \"Then bring it when you have it,\" they say, and write down your name.", 4.5)
		i = 1
	match i:
		0:
			GameState.deed("people", "paid_damage", "Paid for the damage you did", 4.0, {"choice": "paid", "barakah": 2.0, "who": [id]})
			GameState.change_trust(id, 8.0)
			game.hud.show_toast("\"May Allah reward you. Most people would have driven on.\"", 4.5)
		1:
			var takes: bool = trait_of(n, "kind") > 0.4
			GameState.deed("people", "sorry_crash", "Said sorry for a crash", 2.0, {"choice": "sorry", "who": [id]})
			game.hud.show_toast("\"It is only metal. Alhamdulillah that nobody is hurt.\"" if takes else "\"Sorry does not mend a car.\" They photograph your number.", 4.5)
			if not takes:
				game.city.law.offence("crash", true)
		2:
			GameState.deed("people", "blamed", "Blamed somebody else for your own crash", -4.0, {"choice": "lied", "who": [id]})
			GameState.change_trust(id, -15.0)
			game.hud.show_toast("They look at you for a long moment. \"Then let the police decide that.\"", 4.5)
			game.city.law.offence("crash", true)

## The one who sits at the wheel again is only a picture now. The person goes on somewhere else.
func _out_of_sight(n: Node3D) -> void:
	n.alive.grips = {}
	n.model.transform = Transform3D(Basis.from_scale(n.model.scale), Vector3.ZERO)
	game.Postures.release(n.model)
	var paths: RefCounted = game.crowd.paths
	for i in 40:
		var at: Vector3 = paths.corner(randi() % paths.corners.size())
		if at.distance_to(game.player.global_position) > 60.0 and not game.crowd.watched(at):
			n.global_position = at
			break
	n.reset_physics_interpolation()
	game.fight._resume(n)

func morning() -> void:
	last.clear()
