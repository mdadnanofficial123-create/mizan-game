extends Node
## What the player can do with other people and alone: the action wheel (Q), and helping someone who fell.
## Data in data/actions.json. Good deeds here count once a day for each person.

const Names := preload("res://scripts/names.gd")
const Tumble := preload("res://scripts/world/tumble.gd")
const Wheel := preload("res://scripts/ui/wheel.gd")
const Look := preload("res://scripts/world/character_look.gd")
const Postures := preload("res://scripts/world/postures.gd")
const Interactable := preload("res://scripts/interactable.gd")
const FAMILY := ["mother", "father", "grandfather", "yusuf"]

var game: Node3D
var wheel: Control
var data: Dictionary = GameState.load_json("res://data/actions.json")
var fallen: Node3D  # Somebody lying on the ground.
var lying := 0.0
var helper: Area3D
var outside := 0.0

func _ready() -> void:
	wheel = Wheel.new()
	game.get_node("UI").add_child(wheel)
	helper = Interactable.new()
	helper.place_id = "fallen"
	helper.radius = 1.9
	helper.minor = true
	helper.prompt_source = func() -> String: return "" if fallen == null or game.busy else "Help %s up" % ("her" if female(fallen) else "him")
	helper.used.connect(func(_s: Area3D) -> void: game._guard(perform.bind("help", fallen)))
	game.add_child(helper)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("wheel") and not event.is_echo() and not game.busy and not game.player.frozen and game.rides.mode == "" and not game.hud.city.visible:
		get_viewport().set_input_as_handled()
		game._guard(open)

func open() -> void:
	var p: CharacterBody3D = game.player
	var n := facing(2.6)
	p.set_frozen(true)
	var id: String = await wheel.choose(slots(n), name_of(n) if n else "Nobody is near")
	p.set_frozen(false)
	if id != "":
		await perform(id, n)

func slots(n: Node3D) -> Array:
	var out := []
	for a: Dictionary in data["actions"]:
		var off := ""
		if a.has("needs") and n == null:
			off = "Nobody is near"
		elif n and a["id"] == "help" and not n.has_meta("down"):
			off = "%s is on their feet" % Names.start(n)
		elif n and a.has("needs") and a["id"] != "help" and n.has_meta("down"):
			off = "Help them up first"
		elif a["id"] == "give" and GameState.coins < 1:
			off = "You have no coins"
		elif a["id"] in ["shake", "hug", "give", "help", "comfort", "dua", "tidy"] and game.player.carrying:
			off = "Your hands are full"
		elif a["id"] == "tidy" and not game.clothes.at_home():
			off = "Tidy up at home"
		elif a["id"] == "sit" and not game.player.seat.is_empty():
			off = "You are sitting"
		elif a["id"] == "hug" and n and n.rest_pose != "":
			off = "They are sitting"
		out.append({"id": a["id"], "name": a["name"], "off": off})
	if GameState.explore and n and not is_child(n) and not is_child(game.player) and not id_of(n) in FAMILY and not n.has_meta("dead"):
		out.append({"id": "steal", "name": "Steal", "off": "They are watching you" if n == game.fight.foe else ""})
	if GameState.explore and n and game.city.mind.calling(n):
		out.append({"id": "persuade", "name": "Ask to hang up", "off": ""})
	if game.fight.upset(n):
		out.append({"id": "calm", "name": "Calm down", "off": ""})
	elif n and not GameState.wrongs(id_of(n)).is_empty():
		out.append({"id": "sorry", "name": "Say sorry", "off": ""})
	return out

# --- People ------------------------------------------------------------------

static func id_of(n: Node3D) -> String:
	return n.id if "id" in n else str(n.get_meta("key", ""))

static func name_of(n: Node3D) -> String:
	return Names.head(n)

static func female(n: Node3D) -> bool:
	return bool(n.data.get("female", false)) if "data" in n else bool(n.get_meta("female"))

static func is_child(n: Node3D) -> bool:
	return str(n.model.get_meta("kind")) == "child"

## The person the player is most likely turning to.
func facing(reach: float, narrow := false) -> Node3D:
	var p: CharacterBody3D = game.player
	var ahead := Vector3(sin(p.paces.heading()), 0, cos(p.paces.heading()))
	var best: Node3D = null
	var low := 99.0
	for n: Node3D in game.crowd.everyone():
		var to: Vector3 = n.global_position - p.global_position
		to.y = 0.0
		var d := to.length()
		if d > reach or not n.visible or n.crossing != null or n.has_meta("scene") or (n in game.crowd.jamaah and n.busy):
			continue
		var side := ahead.angle_to(to) if d > 0.01 else 0.0
		if narrow and side > 1.0:
			continue
		var score := d + side * 0.6 - (2.0 if narrow and game.fight.against(n) else 0.0)
		if score < low:
			low = score
			best = n
	return best

## Family and children may be touched, and otherwise men greet men by hand and women greet women.
func close_enough(n: Node3D) -> bool:
	return id_of(n) in FAMILY or is_child(n) or is_child(game.player) or female(n) == GameState.is_girl()

## True once a day for this person and this deed.
func first_today(what: String, n: Node3D = null) -> bool:
	var used: Dictionary = GameState.steps.get_or_add("used_today", {})
	var key := what + ("_" + id_of(n) if n else "")
	if used.has(key):
		return false
	used[key] = true
	return true

func _reward(what: String, n: Node3D, label: String, deen: float, barakah := 0.0, coins := 0, trust := 1.0) -> void:
	if not first_today(what, n):
		return
	if n:
		GameState.change_trust(id_of(n), trust)
		GameState.remember("act_" + what, what, true, [id_of(n)])
	var used: Dictionary = GameState.steps["used_today"]
	used["kindness"] = int(used.get("kindness", 0)) + 1
	if int(used["kindness"]) <= 8:
		GameState.record(label, deen, barakah, coins)
	elif coins != 0:
		GameState.record(label, 0.0, 0.0, coins)

func _say(n: Node3D, what: String) -> void:
	var lines: Array = data[what]
	Look.talk(n.model, true)
	game.hud.show_toast("%s: \"%s\"" % [Names.short(n), lines.pick_random()], 3.5)

# --- Doing it ----------------------------------------------------------------

func perform(id: String, n: Node3D) -> void:
	match id:
		"calm":
			await game.fight.calm()
		"sorry":
			await game.fight.sorry(n)
		"persuade":
			if n and is_instance_valid(n) and game.city.mind.calling(n):
				await game.city.mind.persuade(n)
		"steal":
			await game.city.theft.from(n)
		"wave":
			game.player.stand_up()
			await _solo("wave", 1.5)
			var seen := facing(14.0)
			if seen and first_today("wave", seen) and seen.rest_pose == "":
				GameState.change_trust(id_of(seen), 0.5)
		"sit":
			await _sit()
		"dua":
			await _dua()
		"tidy":
			await _solo("tidy", 1.4)
			if first_today("tidy"):
				GameState.record("Tidied the house", 2.0, 1.0)
			else:
				game.hud.show_toast("The room is already tidy.")
		_:
			if n and is_instance_valid(n):
				await _together(id, n)

func _solo(clip: String, seconds: float) -> void:
	var p: CharacterBody3D = game.player
	p.set_frozen(true)
	p.act(clip)
	await wait(seconds)
	p.set_frozen(false)

func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false, true).timeout

func _sit() -> void:
	var p: CharacterBody3D = game.player
	var s: Dictionary = game.seats.nearest(3.0)
	if s.is_empty():
		s = {"pos": p.global_position, "yaw": p.model.rotation.y, "pose": "ground"}
	p.sit(s)
	await wait(0.6)

func _dua() -> void:
	var p: CharacterBody3D = game.player
	p.set_frozen(true)
	var seated: bool = not p.seat.is_empty()
	Postures.apply(p.model, "dua_stand", 0.6, str(p.seat.get("pose", "bench")) if seated else "stand")
	var d: Dictionary = data["duas"][int(GameState.steps.get("dua", 0)) % data["duas"].size()]
	GameState.steps["dua"] = int(GameState.steps.get("dua", 0)) + 1
	game.hud.show_lines(d["ar"], d["tr"], d["en"])
	await wait(4.5)
	game.hud.hide_lines()
	if seated:
		Postures.apply(p.model, str(p.seat.get("pose", "bench")), 0.4)
	else:
		Postures.apply(p.model, "stand", 0.4)
		await wait(0.4)
		Postures.release(p.model)
	p.set_frozen(false)
	if first_today("dua"):
		GameState.record("Made dua", 2.0, 1.0)

## Stops somebody, steps up to them and turns both to each other. Returns true when nothing is in between.
func meet(n: Node3D, gap: float) -> bool:
	var p: CharacterBody3D = game.player
	p.stand_up()
	p.set_frozen(true)
	if GameState.explore:
		game.city.mind.let_go(n)
	n.busy = true
	if n.rest_pose == "" and not n.has_meta("down"):
		n.anim.speed_scale = 1.0
		n.anim.play("idle", 0.2)
	var off: Vector3 = p.global_position - n.global_position
	off.y = 0.0
	if off.length() < 0.05:
		off = Vector3(0, 0, 1)
	var ray := PhysicsRayQueryParameters3D.create(p.global_position + Vector3(0, 0.6, 0), n.global_position + Vector3(0, 0.6, 0), 0xFFFFFFFF, [p.get_rid(), n.body.get_rid()])
	var free: bool = p.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	var t := create_tween().set_parallel().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_SINE)
	var far := off.length()
	if not n.has_meta("down"):
		game.see_both(n)
	if n.rest_pose == "" and not n.has_meta("down"):
		t.tween_property(n, "rotation:y", n.rotation.y + angle_difference(n.rotation.y, atan2(off.x, off.z)), 0.3)
	t.tween_property(p.model, "rotation:y", p.model.rotation.y + angle_difference(p.model.rotation.y, atan2(-off.x, -off.z)), 0.25)
	if free and absf(far - gap) > 0.04:
		var goal: Vector3 = n.global_position + off / far * gap
		goal.y = p.global_position.y
		var time := clampf(absf(far - gap) / 1.5, 0.35, 0.8)
		t.tween_property(p, "global_position", goal, time)
		if absf(far - gap) > 0.3:
			p.Moves.stride(p.anim, "walk", absf(far - gap) / time / p.Moves.natural_speed(p.tall, "walk"))
	p.interest = n.global_position + Vector3(0, n.tall * 0.88, 0)
	await t.finished
	p._play("idle")
	return free

func part(n: Node3D) -> void:
	Look.talk(n.model, false)
	n.busy = false
	game.player.interest = null
	if n.route.is_empty() or n.rest_pose != "":
		n.settle_down(n.rest_pose)
	game.player.set_frozen(false)

func _together(id: String, n: Node3D) -> void:
	var p: CharacterBody3D = game.player
	var who := Names.mid(n)
	var sizes: float = (p.tall + n.tall) / 2.0
	var uneven := absf(p.tall - n.tall) > 0.3
	if id in ["shake", "hug", "comfort"] and not close_enough(n):
		await meet(n, 1.2)
		p.act("greet")
		if n.rest_pose == "":
			n.anim.play("greet", 0.2)
		game.hud.show_toast("A hand on the heart and a kind word are enough between you.", 4.0)
		await wait(1.6)
		part(n)
		return
	if id == "hug" and not (id_of(n) in FAMILY) and GameState.trust(id_of(n)) < 2.0:
		game.hud.show_toast("You do not know %s well enough yet. Greet them, and shake hands first." % who)
		return
	var gap: float = {"greet": 1.25, "shake": 0.57 * sizes, "hug": 0.30 * sizes, "comfort": 0.42 * p.tall, "give": 0.55 * sizes, "help": 0.52 * p.tall}[id]
	var free := await meet(n, gap)
	if not free and id in ["hug", "comfort"]:
		game.hud.show_toast("You cannot reach from here.")
		part(n)
		return
	match id:
		"greet":
			p.act("greet")
			if n.rest_pose == "":
				n.anim.play("greet", 0.2)
			_say(n, "greet")
			await wait(1.6)
			_reward("greet", n, "Gave salam", 1.0)
		"shake":
			var low: bool = uneven
			p.act("shake_low" if low and p.tall > n.tall else "shake")
			if n.rest_pose == "":
				n.anim.play("shake_low" if low and n.tall > p.tall else "shake", 0.1)
			# Both hands meet in the same place.
			var mid: Vector3 = (p.global_position + n.global_position) / 2.0 + Vector3(0, 0.58 * minf(p.tall, n.tall), 0)
			p.alive.touch(mid, 0.7, 0.4)
			p.alive.hand_side = ".R"
			n.alive.touch(mid, 0.7, 0.4)
			n.alive.hand_side = ".R"
			game.sound.play("cloth", mid)
			_say(n, "shake")
			await wait(1.6)
			_reward("shake", n, "Shook hands with " + who, 1.0)
		"hug":
			p.act("hug_low" if uneven and p.tall > n.tall else "hug")
			n.anim.play("hug_low" if uneven and n.tall > p.tall else "hug", 0.1)
			_say(n, "hug")
			await wait(2.2)
			_reward("hug", n, "Embraced " + who, 1.0, 1.0)
		"comfort":
			p.act("comfort")
			_say(n, "comfort")
			await wait(2.1)
			_reward("comfort", n, "Comforted " + who, 2.0)
		"give":
			var most := mini(5, GameState.coins)
			var pick: int = await game.popup.ask("Give to " + who, "You have %d coins." % GameState.coins, ["Give 1 coin", "Give %d coins" % most, "Keep them"] if most > 1 else ["Give 1 coin", "Keep it"], game.popup.LAST)
			var amount: int = [1, most, 0][pick] if most > 1 else [1, 0][pick]
			if amount > 0:
				p.act("give")
				if n.rest_pose == "":
					n.anim.play("give", 0.2)
				_say(n, "give")
				await wait(1.4)
				if first_today("give", n):
					GameState.change_trust(id_of(n), 2.0)
					GameState.remember("act_give", "give", true, [id_of(n)])
					GameState.record("Gave to " + who, 2.0 + amount * 0.5, 2.0, -amount)
				else:
					GameState.record("Gave to " + who, 0.0, 0.0, -amount)
		"help":
			p.act("help")
			await wait(0.6)
			# A child gives a hand, but the weight of a grown person stays theirs.
			await rise(n, 0.62 if n.tall - p.tall > 0.3 else 1.0)
			n.anim.speed_scale = 1.0
			n.remove_meta("down")
			if n == fallen:
				_stand_again()
			_say(n, "help")
			await wait(0.4)
			_reward("help", n, "Helped %s up" % who, 4.0, 2.0, 0, 4.0)
	part(n)
	if GameState.wrongs(id_of(n)).size() > 0 and id == "help":
		await game.fight.sorry(n)

# --- Somebody trips ----------------------------------------------------------

func _process(delta: float) -> void:
	if fallen:
		helper.global_position = fallen.global_position
		if not game.busy:
			lying -= delta
		if lying <= 0.0 and not game.busy:
			var n := fallen
			_stand_again()
			await rise(n)
			if n.has_meta("dying") or n.has_meta("dead") or fallen == n:
				return
			n.remove_meta("down")
			n.busy = false
			if n.route.is_empty():
				n.settle_down(n.rest_pose)
		return
	helper.global_position = Vector3(0, -50, 0)
	if game.busy or game.player.indoors or not PrayerClock.running or game.fight.foe or game.fight.trouble:
		return
	outside += delta
	if outside < 50.0 or GameState.steps.get("used_today", {}).has("trip"):
		return
	outside = 45.0  # Looks again in five seconds.
	var near: Array = game.crowd.free_walkers(9.0, 24.0)
	if near.size() > 0:
		first_today("trip")
		trip(near[0])

func trip(n: Node3D) -> void:
	knock_down(n, 30.0)
	game.hud.show_toast("%s has tripped, over there." % Names.start(n), 5.0)

## Up again, from wherever and however they lie.
func rise(n: Node3D, pace := 1.0) -> void:
	if not await Tumble.lift(n, pace):
		n.anim.play("rise", 0.1)
		await wait(1.2)

## Off their feet: the body falls loose, the way it was pushed. `bone` is the part that was hit, `blow` how fast it is thrown back.
func knock_down(n: Node3D, seconds: float, push := Vector3.ZERO, bone := "chest", blow := Vector3.ZERO) -> void:
	if n.has_meta("dying") or n.has_meta("dead"):
		return
	if fallen and fallen != n:
		lying = 0.0
		fallen.remove_meta("down")
		fallen.busy = false
	n.busy = true
	n.set_meta("down", true)
	n.anim.speed_scale = 1.0
	if Tumble.of(n) == null:
		if push == Vector3.ZERO:  # Tripped over their own feet.
			push = n.global_basis.z * 1.5 + Vector3(0, 0.3, 0)
		var t := Tumble.fling(n, push, -1.0, func(f: float) -> void: game.sound.play("thud", n.global_position, clampf(f - 7.0, -8.0, 0.0)))
		if t.loose and blow != Vector3.ZERO:
			t.loose.strike(bone, blow)
	fallen = n
	lying = seconds

func _stand_again() -> void:
	fallen = null
