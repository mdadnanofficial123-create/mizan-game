extends Node
## The health of other people. Blows, falls and wheels take it, time and care give it back. At nothing they lie
## dying, and can still be saved for a short while. Then they die, and that is answered for: by witnesses, the
## police, the family, the court and your own record. Children cannot be hurt at all. Your family can be hurt
## badly, but they live. People who are in the middle of an encounter live as well.

const Wounds := preload("res://scripts/world/wounds.gd")
const Tumble := preload("res://scripts/world/tumble.gd")
const Kit := preload("res://scripts/world/kit.gd")
const NEW_FACE := 3  # Days until somebody else takes an empty place.
const SAVED_IN := 45.0

signal died(id: String, how: String)

var game: Node3D
var dying := {}  # {n, left, mine, how}
var spot: Area3D
var bars: Control
var tick := 0.0
var chase := -1.0  # Seconds until the police arrive. Below zero nobody is looking for you.
var pools: Array[Node3D] = []
var gone: Array = []  # Bodies that will be carried away: [person, seconds].
var list: Dictionary:
	get: return GameState.city.get_or_add("hurt", {})
var dead: Dictionary:
	get: return GameState.city.get_or_add("dead", {})
var mine: Array:
	get: return GameState.city.get_or_add("marks", [])

func start() -> void:
	var f := ConfigFile.new()
	f.load("user://options.cfg")
	Wounds.blood = f.get_value("view", "blood", true)
	spot = game.place("dying", Vector3(0, -60, 0), 2.4, func() -> String: return "" if dying.is_empty() or game.rides.mode != "" else "Save %s" % _who(dying["n"]), save_them)
	bars = load("res://scripts/ui/harm_bars.gd").new()
	bars.harm = self
	game.hud.add_child(bars)
	game.city.uses["first_aid"] = ["Dress your wounds", dress_own]
	game.city.body.hurt_by.connect(_player_hurt)
	Wounds.show(game.player.model, mine)
	for n: Node3D in game.crowd.strangers:
		var id: String = game.actions.id_of(n)
		if dead.has(id):
			_empty(n, id)
	_heal()

func toggle_blood() -> void:
	Wounds.blood = not Wounds.blood
	var f := ConfigFile.new()
	f.load("user://options.cfg")
	f.set_value("view", "blood", Wounds.blood)
	f.save("user://options.cfg")
	_heal()

func _who(n: Node3D) -> String:
	return game.actions.name_of(n).get_slice(",", 0)

func _now() -> float:
	return GameState.day * 24.0 + PrayerClock.hour

func health(n: Node3D) -> float:
	var r: Dictionary = list.get(game.actions.id_of(n), {})
	return float(r.get("hp", 100.0))

# --- Being hurt --------------------------------------------------------------

## Takes health from somebody. `place` is where it shows, `blood` above zero bleeds, below zero bruises.
## Returns true when they are down because of it.
func hurt(n: Node3D, amount: float, place := "", blood := -0.5, by_you := true, how := "fight") -> bool:
	if not GameState.explore or n == null or game.actions.is_child(n) or n.has_meta("dead"):
		return false
	var id: String = game.actions.id_of(n)
	if id == "":
		return false
	var r: Dictionary = list.get_or_add(id, {"hp": 100.0, "marks": [], "t": _now()})
	var least := 6.0 if id in game.actions.FAMILY or "id" in n or n.has_meta("scene") else 0.0
	r["hp"] = maxf(least, float(r["hp"]) - amount)
	if place == "":
		place = (Wounds.FACE + Wounds.LIMBS).pick_random()
	Wounds.add(r["marks"], place, blood)
	Wounds.show(n.model, r["marks"])
	n.hurt = float(r["hp"]) < 40.0
	if blood > 0.0:
		drops(n.global_position, blood)
	if n.has_meta("dying"):
		die(n, how, by_you)
		return true
	if float(r["hp"]) <= 0.0:
		_go_down(n, by_you, how)
		return true
	return false

func _go_down(n: Node3D, by_you: bool, how: String) -> void:
	if game.fight.foe == n:
		game.fight._end("struck")
	if game.actions.fallen == n:
		game.actions.fallen = null
		game.actions.lying = 0.0
	if not dying.is_empty():
		_lost()
	n.busy = true
	n.set_meta("down", true)
	n.set_meta("dying", true)
	if not _tumble(n):
		var away: Vector3 = n.global_position - game.player.global_position
		away.y = 0.0
		Tumble.fling(n, away.normalized() * 1.4 + Vector3(0, 0.9, 0), -1.0)
	dying = {"n": n, "left": SAVED_IN, "mine": by_you, "how": how}
	game.hud.show_toast("%s is not getting up. There is still time: go to them, or call for help." % _who(n), 6.0)

func _tumble(n: Node3D) -> Node:
	for c in n.get_children():
		if c.get_script() == Tumble and not c.is_queued_for_deletion():
			return c
	return null

## Blood on the ground, for a few minutes. Rain takes it away sooner.
func drops(at: Vector3, amount: float, pool := false) -> void:
	if not Wounds.blood:
		return
	for i in (1 if pool else 1 + int(amount * 3.0)):
		var p := at + (Vector3.ZERO if pool else Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6)))
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.5, 0), p - Vector3(0, 1.5, 0), 1)
		var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty() or (hit["normal"] as Vector3).y < 0.9:
			continue
		var r := 0.42 if pool else randf_range(0.02, 0.06)
		var edge := []
		var turn := randf() * TAU
		for k in 20:
			var a := TAU * k / 20.0
			edge.append(Vector3(cos(a), 0, sin(a)) * r * (0.85 + 0.16 * sin(a * 3.0 + turn) + 0.09 * sin(a * 5.0 - turn)))
		var tris := PackedVector3Array()
		for k in 20:
			tris.append_array([Vector3.ZERO, edge[k], edge[(k + 1) % 20]])
		var m := Kit.put(game, Kit.faceted(tris), Kit.mat(Color("5a0f0a"), 0.25))
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(m.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
		m.global_position = hit["position"] + Vector3(0, 0.012 + randf() * 0.004, 0)
		pools.append(m)
		if pool:
			m.scale = Vector3.ONE * 0.1
			create_tween().tween_property(m, "scale", Vector3.ONE, 9.0)
		var dry := create_tween()
		dry.tween_interval(150.0 if game.nature.wet < 0.4 else 25.0)
		dry.tween_property(m, "scale", Vector3.ONE * 0.01, 4.0)
		dry.tween_callback(func() -> void:
			pools.erase(m)
			m.queue_free())
	while pools.size() > 40:
		pools.pop_front().queue_free()

# --- Saving a life, or not ---------------------------------------------------

func save_them() -> void:
	var n: Node3D = dying["n"]
	var who := _who(n)
	var skilled := GameState.skill("aid") >= 1
	var kit: bool = game.city.bag.has("first_aid")
	var p: CharacterBody3D = game.player
	p.face(n.global_position)
	p.act("pick_up")
	dying["left"] += 20.0
	await game.actions.wait(0.8)
	var i: int = await game.popup.ask(who, "Shallow breath, and eyes that look past you. There is not much time.", ["Call an ambulance and press on the wound", "Use the first-aid box" if kit else ("Do what you learned in the course" if skilled else "Try to remember what one does"), "Get up and leave"])
	if dying.is_empty() or i == 2 or i < 0:
		return
	var good := 1.0 if i == 0 else (0.97 if kit and skilled else (0.8 if kit or skilled else 0.45))
	if i == 1:
		GameState.practise("aid", 10.0)
		if kit:
			game.city.bag.take("first_aid")
	await game.hud.fade_to(1.0, 0.5)
	PrayerClock.advance(0.4)
	if randf() < good:
		var c := dying
		_end_dying()
		var id: String = game.actions.id_of(n)
		list[id]["hp"] = 22.0
		list[id]["t"] = _now()
		GameState.deed("people", "saved_life", "Saved a life you had put in danger" if c["mine"] else "Saved a life", 8.0 if c["mine"] else 18.0, {"choice": "saved", "barakah": 6.0, "who": [id]})
		GameState.change_trust(id, 25.0)
		n.remove_meta("dying")
		game.city.impact._carried_away(n, _tumble(n))
		await game.hud.fade_to(0.0, 0.5)
		game.hud.show_toast("The siren, the stretcher, a hand that squeezes back. %s will live, by the will of Allah." % who, 6.0)
	else:
		await game.hud.fade_to(0.0, 0.5)
		die(n, dying.get("how", "fight"), dying.get("mine", true))

func _end_dying() -> void:
	dying = {}
	spot.global_position = Vector3(0, -60, 0)

func _lost() -> void:
	var c := dying
	die(c["n"], c["how"], c["mine"])

func die(n: Node3D, how: String, by_you: bool) -> void:
	if n.has_meta("dead"):
		return
	if not dying.is_empty() and dying["n"] == n:
		_end_dying()
	if game.fight.foe == n:
		game.fight._end("left")
	var id: String = game.actions.id_of(n)
	n.set_meta("dead", true)
	n.set_meta("down", true)
	n.remove_meta("dying")
	n.busy = true
	n.model.get_node("Face").closed = true
	n.alive.look_at = null
	game.crowd.jamaah.erase(n)
	var t := _tumble(n)
	if t:
		t.rest = -1.0
	else:
		Tumble.fling(n, Vector3(0, 0.5, 0), -1.0)
	drops(n.global_position, 1.0, true)
	dead[id] = {"day": GameState.day, "name": game.actions.name_of(n), "mine": by_you, "how": how}
	list.erase(id)
	gone.append([n, 70.0])
	died.emit(id, how)
	var seen := scare(n.global_position, 22.0)
	game.hud.show_toast("%s is dead. Inna lillahi wa inna ilayhi raji'un." % _who(n), 7.0)
	if not by_you:
		return
	var road := how == "road"
	GameState.deed("people", "killed", "Killed %s with a vehicle" % _who(n) if road else "Killed %s" % _who(n), -40.0 if road else -80.0, {"choice": how, "barakah": -25.0 if road else -60.0, "harmed": id, "who": [id]})
	GameState.city["killed"] = int(GameState.city.get("killed", 0)) + 1
	game.city.good_name(-35.0 if road else -60.0)
	game.city.folk.tell("was killed. People lock their doors, and they know whose hands it was" if seen > 0 else "was found dead, and nobody will say who did it", false, id)
	for o: Node3D in game.city.folk.friends_of(n) if n.has_meta("type") else []:
		GameState.change_trust(game.actions.id_of(o), -45.0)
	game.city.needs.add("stress", 45.0)
	GameState.city["heat"] = 10.0
	GameState.city["wanted"] = {"id": id, "name": _who(n), "how": how, "seen": seen > 0, "day": GameState.day}
	chase = randf_range(18.0, 30.0) if seen > 0 else -1.0

## People nearby turn away and run. Returns how many saw it.
func scare(at: Vector3, far: float) -> int:
	var seen := 0
	for o: Node3D in game.crowd.everyone():
		if not o.visible or o.busy or o.has_meta("down") or o.global_position.distance_to(at) > far:
			continue
		seen += 1
		if o.has_meta("type") and not o.has_meta("post") and not o in game.crowd.jamaah and o.crossing == null:
			var was: float = o.pace
			o.pace = 3.6 * o.tall / 1.75
			game.crowd._wander(o)
			get_tree().create_timer(14.0, false).timeout.connect(func() -> void:
				if is_instance_valid(o):
					o.pace = was)
		else:
			GameState.change_trust(game.actions.id_of(o), -6.0)
	return seen

# --- The police and the court ------------------------------------------------

func _chase(delta: float) -> void:
	if not GameState.city.has("wanted") or chase < 0.0 or game.busy or game.player.down or game.city.body.fainting or game.rides.mode in ["bus", "lift", "train"]:
		return
	chase -= delta
	if chase < 0.0:
		game._guard(caught)

func caught() -> void:
	var w: Dictionary = GameState.city.get("wanted", {})
	if w.is_empty():
		return
	if game.rides.mode == "drive":
		game.rides.car.speed = 0.0
	var i: int = await game.popup.ask("Two police officers", "They stand where you wanted to go. \"%s is dead. You know why we are here.\"" % w["name"], ["Hold out your hands", "Run"])
	if i == 1:
		GameState.deed("people", "fled_justice", "Ran from justice", -8.0, {"choice": "ran"})
		GameState.change_trust("police", -30.0)
		if game.city.body.stamina > 0.45 and randf() < 0.65:
			game.city.body.stamina = 0.1
			chase = randf_range(45.0, 90.0)
			game.hud.show_toast("Two alleys, a wall, a yard with a dog. You have lost them, for now. The city is small.", 5.0)
			return
		game.hud.show_toast("You get as far as the corner.", 3.0)
		await game.actions.wait(1.2)
	else:
		GameState.deed("people", "gave_up", "Gave yourself up", 6.0, {"choice": "gave_up"})
	await court(w)

## The family has the right here. The judge asks them, not you.
func court(w: Dictionary) -> void:
	if game.rides.mode == "drive":
		game.rides._stop_driving()
	elif game.rides.mode == "bike":
		game.rides.leave_bike()
	GameState.city.erase("wanted")
	chase = -1.0
	await game.hud.fade_to(1.0, 0.8)
	var road: bool = w["how"] == "road"
	var price := 180 if road else 320
	var i: int = await game.popup.ask("The court", "The mother of %s sits across the room. She has brought a photograph. The judge says that the right is hers and her children's: justice, blood money, or pardon. He asks whether you have anything to say." % w["name"],
		["\"I did it. I have no excuse. I ask you to forgive me.\"", "Offer the blood money: %d coins, and what you lack as a debt" % price, "\"I was not there.\""])
	var days := 0
	var text := ""
	match i:
		0:
			var mild := randf() < (0.6 if road else 0.3)
			days = (3 if mild else 12) if road else (14 if mild else 40)
			GameState.deed("people", "court", "Admitted a killing before the family", 10.0, {"choice": "admitted"})
			text = "She looks at you for a very long time. \"I pardon you for the sake of Allah,\" she says, \"so that He may pardon me. Do not thank me.\"" if mild else "She shakes her head and cannot speak. The judge writes for a while."
			_pay(price if not mild else 0, w)
		1:
			_pay(price, w)
			days = 6 if road else 25
			GameState.deed("people", "court", "Paid blood money", 4.0, {"choice": "paid"})
			text = "The eldest brother counts nothing. \"This does not buy him,\" he says. \"It feeds his children.\""
		_:
			days = 20 if road else 60
			GameState.deed("people", "court", "Denied a killing before the family", -20.0, {"choice": "denied", "barakah": -10.0})
			text = "Three people stand up, one after the other, and say what they saw. You do not look at the photograph."
			_pay(price, w)
	await game.popup.ask("The court", text + "\n\n%d days in prison." % days, ["Go with the officers"])
	var how: int = await game.popup.ask("Prison", "A bed, a small window, and time.", ["Learn from the old man who teaches Qur'an here", "Work in the kitchen", "Turn your face to the wall"])
	match how:
		0:
			GameState.practise("knowledge", 25.0)
			GameState.deed("allah", "prison", "Turned back to Allah in prison", 12.0, {"choice": "learned"})
		1:
			GameState.practise("cooking", 20.0)
			GameState.coins += days
		2: game.city.needs.add("stress", 30.0)
	GameState.city["heat"] = 0.0
	GameState.city["jail"] = int(GameState.city.get("jail", 0)) + days
	GameState.day += days - 1
	GameState.next_day()
	mine.clear()
	GameState.city["health"] = 80.0
	Wounds.show(game.player.model, mine)
	await game.begin_day()
	game.hud.show_toast("%d days later you stand in front of your own door. The street is the same, and it is not." % days, 7.0)

func _pay(price: int, w: Dictionary) -> void:
	var now := mini(GameState.coins, price)
	GameState.coins -= now
	if now < price:
		game.city.law.fines.append({"what": "Blood money for the family of %s" % w["name"], "cost": price - now, "day": GameState.day})
	GameState.stats_changed.emit()

# --- Time --------------------------------------------------------------------

func _process(delta: float) -> void:
	if not GameState.explore or spot == null:
		return
	_chase(delta)
	if not dying.is_empty():
		var n: Node3D = dying["n"]
		spot.global_position = n.global_position
		if not game.busy:
			dying["left"] -= delta
			if dying["left"] <= 0.0:
				_lost()
	for g: Array in gone.duplicate():
		g[1] -= delta
		if g[1] <= 0.0 or g[0].global_position.distance_to(game.player.global_position) > 60.0:
			gone.erase(g)
			var t := _tumble(g[0])
			if t:
				t.queue_free()
			_empty(g[0], game.actions.id_of(g[0]))
	tick -= delta
	if tick <= 0.0:
		tick = 2.0
		_heal()

func _heal() -> void:
	var now := _now()
	var own := float(GameState.city.get("marks_t", now))
	Wounds.fade(mine, maxf(0.0, now - own))
	GameState.city["marks_t"] = now
	Wounds.show(game.player.model, mine)
	if list.is_empty():
		return
	for n: Node3D in game.crowd.everyone():
		var id: String = game.actions.id_of(n)
		if not list.has(id) or n.has_meta("dying"):
			continue
		var r: Dictionary = list[id]
		var hours := maxf(0.0, now - float(r["t"]))
		r["t"] = now
		r["hp"] = minf(100.0, float(r["hp"]) + hours * 7.0)
		Wounds.fade(r["marks"], hours)
		Wounds.show(n.model, r["marks"])
		n.hurt = float(r["hp"]) < 40.0
		if float(r["hp"]) >= 100.0 and r["marks"].is_empty():
			list.erase(id)

## An empty place. After a few days somebody else lives there, with another name and no history with you.
func _empty(n: Node3D, id: String) -> void:
	n.set_meta("dead", true)
	n.visible = false
	n.body.get_child(0).set_deferred("disabled", true)
	if GameState.day - int(dead[id]["day"]) >= NEW_FACE:
		_new_person(n, id)

func _new_person(n: Node3D, id: String) -> void:
	var names: Array = game.crowd.info["names"]["female" if n.get_meta("female") else "male"]
	var was: String = str(dead[id]["name"])
	var fresh: Array = names.filter(func(x: String) -> bool: return not was.begins_with(x))
	n.set_meta("who", "%s, %s" % [fresh[absi(hash(id + str(dead[id]["day"]))) % fresh.size()], was.get_slice(", ", 1)])
	GameState.steps.get_or_add("trust", {})[id] = 0.0
	GameState.city.get_or_add("buried", []).append(dead[id])
	dead.erase(id)
	n.remove_meta("dead")
	n.remove_meta("down")
	n.model.get_node("Face").closed = false
	game.Postures.release(n.model)
	n.visible = true
	n.body.get_child(0).set_deferred("disabled", false)
	Wounds.show(n.model, [])
	if n.has_meta("post"):
		var at: Array = n.get_meta("post")["pos"]
		n.global_position = Vector3(at[0], at[1], at[2])
		n.busy = false
		n.settle_down(n.get_meta("post").get("pose", ""))
	else:
		game.fight._resume(n)

func morning() -> void:
	for n: Node3D in game.crowd.strangers:
		var id: String = game.actions.id_of(n)
		if dead.has(id):
			var t := _tumble(n)
			if t:
				t.queue_free()
			if int(dead[id]["day"]) == GameState.day - 1:
				game.city.phone.message("Masjid An-Noor", "The janazah of %s is after Dhuhr today. May Allah forgive them and have mercy on them." % str(dead[id]["name"]).get_slice(",", 0))
			_empty(n, id)
	gone.clear()
	if GameState.city.has("wanted") and chase < 0.0:
		var w: Dictionary = GameState.city["wanted"]
		if w["seen"] or randf() < 0.6:
			chase = randf_range(40.0, 120.0)
			game.city.phone.message("Unknown number", "They are asking about %s in every street. Somebody gave them your name." % w["name"])
	_heal()

# --- Your own wounds ---------------------------------------------------------

func _player_hurt(amount: float, why: String) -> void:
	var heavy := clampf(amount / 30.0, 0.25, 1.0)
	if why == "a blow":
		Wounds.add(mine, Wounds.FACE.pick_random(), heavy if randf() < 0.45 or amount >= 8.0 else -heavy - 0.2)
	else:
		for i in 1 + int(amount / 18.0):
			Wounds.add(mine, (Wounds.LIMBS + ["brow_l", "back"]).pick_random(), heavy if randf() < 0.6 else -heavy)
	Wounds.show(game.player.model, mine)
	if amount > 9.0:
		drops(game.player.global_position, heavy * 0.6)

func wash() -> void:
	Wounds.wash(mine)
	Wounds.show(game.player.model, mine)

func dress_own() -> void:
	if game.city.body.health > 97.0 and mine.is_empty():
		game.hud.show_toast("You have no wounds to dress.")
		return
	game.city.bag.take("first_aid")
	game.player.act("tidy" if game.player.anim.has_animation("tidy") else "interact")
	wash()
	game.city.body.heal(35.0)
	GameState.practise("aid", 3.0)
	game.hud.show_toast("You clean the cuts and wrap what needs wrapping. It stings, and then it does not.")
