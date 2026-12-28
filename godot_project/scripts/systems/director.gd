extends Node
## Lets things happen in the city: people in trouble, temptations, small comedies. Data in data/encounters.json.
## It looks at the place, hour, weather and history, leaves quiet stretches, and does not repeat itself soon.

const Names := preload("res://scripts/names.gd")
const Roads := preload("res://scripts/world/roads.gd")
const Kit := preload("res://scripts/world/kit.gd")
const Things := preload("res://scripts/world/things.gd")
const Car := preload("res://scripts/world/car.gd")
const Look := preload("res://scripts/world/character_look.gd")
const Interactable := preload("res://scripts/interactable.gd")
const REST := 12  # Days before the same thing may happen again.
const USED_UP := ["tyre_kit", "bread", "cat_food", "first_aid", "water_bottle"]
const CAMERAS := ["bank", "mall", "police", "hall", "gold", "dock_office", "dealer"]

const MEN := ["man", "worker", "trader", "thobe"]

var game: Node3D
var list: Array = GameState.load_json("res://data/encounters.json")["encounters"]
var by_id := {}
var now := {}  # The scene that is standing: {e, cast, node, at, left, near}.
var lingering: Array = []  # People who have played their part and wait to be out of sight.
var quiet := 0.0
var gap := 55.0
var slow := 0.0
var time := 0.0
var roads: Array = []  # Both ends of every road.
var spot: Area3D
var quick := false  # For tests: no waiting.
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.randomize()
	for e: Dictionary in list:
		by_id[e["id"]] = e

func start() -> void:
	spot = Interactable.new()
	spot.radius = 2.0
	spot.prompt_source = func() -> String: return "" if game.busy or now.is_empty() else say(now["e"]["prompt"], now["cast"])
	spot.used.connect(func(_s: Area3D) -> void: game._guard(begin))
	game.add_child(spot)
	spot.global_position = Vector3(0, -50, 0)
	roads = Roads.pieces()
	for id: String in CAMERAS:
		var v: Dictionary = game.world.venues[id]
		var out: Vector3 = (v["door"] - v["at"]).normalized()
		var at: Vector3 = v["door"] - out * 1.55 + Vector3(0, 2.46, 0) + out.rotated(Vector3.UP, PI / 2) * 1.8
		Kit.box(game.world, Vector3(0.12, 0.12, 0.3), at, Kit.mat(Color("e4e6e8"), 0.4))
		Kit.box(game.world, Vector3(0.05, 0.05, 0.05), at + out * 0.17, Kit.mat(Color("16181c"), 0.2))

# --- When and what -----------------------------------------------------------

func _process(delta: float) -> void:
	if not GameState.explore or spot == null:
		return
	slow -= delta
	time += delta
	if slow <= 0.0:
		slow = 0.5
		_post()
		_send_home()
	if game.busy or not PrayerClock.running:
		return
	if not now.is_empty():
		_stand(delta)
		return
	if game.rides.mode in ["bus", "lift", "train", "fly", "pilot", "chute"] or game.fight.foe or not game.fight.trouble.is_empty() or game.actions.fallen:
		return
	quiet += delta
	if quiet > gap:
		quiet = 0.0
		gap = rng.randf_range(65.0, 140.0)
		var e := choose(zone())
		if not e.is_empty() and not stage(e):
			quiet = gap - 8.0  # No room here. Looks again soon.

func zone() -> String:
	var p: Vector3 = game.player.global_position
	if game.world.is_indoors(p):
		return "home" if game.clothes.at_home() else ""
	if p.z > 146.0:
		return "docks" if p.x > 88.0 else "country"
	if game.rides.mode == "drive":
		return "road"
	if Vector2(p.x - 62.0, p.z - 14.0).length() < 26.0 or (p.z < -146.0 and p.x < -2.0) or (p.x < -92.0 and p.z < -92.0):
		return "market"
	return "street"

func fits(e: Dictionary, where: String) -> bool:
	var hours: Array = e.get("hours", [6.5, 21.0])
	var h: float = PrayerClock.hour
	if not where in e["where"] or h < float(hours[0]) or h > float(hours[1]):
		return false
	if GameState.day - int(GameState.city.get("met", {}).get(e["id"], -99)) < REST:
		return false
	if e.has("weather") and not game.weather.now in e["weather"]:
		return false
	if e.get("need_due", false) and PrayerClock.due().is_empty():
		return false
	var name_now := float(GameState.city.get("name", 0.0))
	for k: String in e.get("if", {}):
		var v := float(e["if"][k])
		if (k == "food_below" and float(GameState.city["food"]) >= v) or (k == "name_above" and name_now <= v) or (k == "name_below" and name_now >= v):
			return false
	return true

func choose(where: String) -> Dictionary:
	if where == "":
		return {}
	if rng.randf() < 0.16:
		where = "phone"
	var pool := list.filter(func(e: Dictionary) -> bool: return fits(e, where))
	var total := 0.0
	for e: Dictionary in pool:
		total += _weight(e, where)
	var r := rng.randf() * total
	for e: Dictionary in pool:
		r -= _weight(e, where)
		if r <= 0.0:
			return e
	return {}

## Things that belong only here come up more often.
func _weight(e: Dictionary, _where: String) -> float:
	return float(e.get("weight", 1.0)) * (1.6 if (e["where"] as Array).size() == 1 else 1.0) * (1.5 if e.has("weather") else 1.0)

# --- Setting the scene -------------------------------------------------------

func stage(e: Dictionary, here: Variant = null) -> bool:
	if e["where"] == ["phone"]:
		_met(e)
		game.city.phone.message(e["name"], e["text"], {"id": "enc", "enc": e["id"], "answers": e["ways"].map(func(w: Dictionary) -> String: return w["text"])})
		return true
	var home: bool = e["where"] == ["home"]
	var place: Dictionary = {"at": here, "side": Vector3.RIGHT, "pavement": false} if here != null else ({"at": Vector3(-14, 0, -7.7), "side": Vector3.RIGHT, "pavement": true} if home else _find_place())
	if place.is_empty():
		return false
	var cast: Array = []
	for type: String in _roles(e):
		var n := _actor(type if type in ["boy", "girl"] else e["cast"], cast)
		if n == null:
			return false
		cast.append(n)
	_met(e)
	var node := Node3D.new()
	node.position = place["at"]
	node.rotation.y = atan2(-place["side"].x, -place["side"].z)  # +Z looks to the road, or to the player.
	game.world.add_child(node)
	for i in (e.get("props", []) as Array).size():
		_prop(node, e["props"][i], i)
	for i in cast.size():
		_put(cast[i], node, i, cast.size(), e)
	now = {"e": e, "cast": cast, "node": node, "at": place["at"], "left": 110.0, "near": false, "pavement": place["pavement"], "home": home}
	spot.global_position = place["at"] + Vector3(0, 0.1, 0)
	spot.radius = 3.0 if home else (2.0 if cast.size() < 2 else 2.5)
	if home:
		for i in 3:
			game.sound.later("thud", 0.05 + i * 0.24, place["at"] + Vector3(0, 1.3, -1.0))
		game.hud.show_toast("Somebody is at the door.")
	return true

func _met(e: Dictionary) -> void:
	GameState.city.get_or_add("met", {})[e["id"]] = GameState.day

## One role for each person in the scene. Several types for one person mean: any of these.
func _roles(e: Dictionary) -> Array:
	var c: Array = e["cast"].filter(func(t: String) -> bool: return t != "")
	if e.get("pair", false) or c == ["man", "man"] or c == ["sister", "man"]:
		return c
	return [] if c.is_empty() else ["boy" if c == ["boy"] else ("girl" if c == ["girl"] else "any")]

## Somebody from the street whom nobody is looking at.
func _actor(types: Variant, taken: Array) -> Node3D:
	var want: Array = types if types is Array else [types]
	if want == ["sister", "man"]:
		want = [want[taken.size()]]
	var here: Vector3 = game.player.global_position
	var free: Array = game.crowd.strangers.filter(func(n: Node3D) -> bool:
		return n.get_meta("type") in want and not n in taken and not n.busy and not n.has_meta("post") and not n in game.crowd.jamaah and not n.has_meta("scene") and unseen(n.global_position))
	if free.is_empty() and want.all(func(t: String) -> bool: return t in MEN):  # That one is busy elsewhere: another man takes the part.
		free = game.crowd.strangers.filter(func(n: Node3D) -> bool:
			return n.get_meta("type") in MEN and not n in taken and not n.busy and not n.has_meta("post") and not n in game.crowd.jamaah and not n.has_meta("scene") and unseen(n.global_position))
	if free.is_empty():
		return null
	free.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(here) > b.global_position.distance_to(here))
	return free[rng.randi() % mini(4, free.size())]

func unseen(p: Vector3) -> bool:
	var camera := get_viewport().get_camera_3d()
	if camera == null or p.distance_to(camera.global_position) > 60.0:
		return true
	if p.distance_to(camera.global_position) < 8.0:
		return false
	if not camera.is_position_in_frustum(p + Vector3(0, 1, 0)):
		return true
	var ray := PhysicsRayQueryParameters3D.create(camera.global_position, p + Vector3(0, 1.4, 0))
	return not game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

## A free place a short walk away, where the player does not see it appear.
func _find_place() -> Dictionary:
	var here: Vector3 = game.player.global_position
	var fast: bool = game.rides.mode == "drive"
	var low := 34.0 if fast else 13.0
	var high := 75.0 if fast else 34.0
	var ahead := Vector3(-sin(game.player.yaw), 0, -cos(game.player.yaw))
	var best := {}
	var best_score := INF
	var paths: RefCounted = game.crowd.paths
	var corners: Array = range(paths.corners.size()).filter(func(k: int) -> bool: return paths.corner(k).distance_to(here) < high + 55.0)
	for i in 60:
		var p := Vector3.ZERO
		var side := Vector3.RIGHT
		var paved: bool = here.z < 146.0 and i < 48 and corners.size() > 0
		if paved:
			var a: int = corners[rng.randi() % corners.size()]
			var ways: PackedInt64Array = paths.map.get_point_connections(a)
			if ways.is_empty():
				continue
			var b := int(ways[rng.randi() % ways.size()])
			if paths.corners[a][0] == paths.corners[b][0]:
				continue  # That is a crossing.
			p = paths.corner(a).lerp(paths.corner(b), rng.randf_range(0.2, 0.8))
			var along: Vector3 = (paths.corner(b) - paths.corner(a)).normalized()
			var mid: Vector3 = (Roads.at(paths.corners[a][0]) + Roads.at(paths.corners[b][0])) / 2.0
			side = Vector3(-along.z, 0, along.x)
			if side.dot(p - mid) < 0.0:
				side = -side
			p += side * 0.75
		else:
			var turn := rng.randf() * TAU
			p = here + Vector3(cos(turn), 0, sin(turn)) * rng.randf_range(low, high)
			side = (p - here).normalized()
			if road_near(p) < 5.5:
				continue
		var far := p.distance_to(here)
		if far < low or far > high or not _free(p) or not unseen(p):
			continue
		p.y = _ground(p)
		var score := far - ahead.dot((p - here).normalized()) * 14.0 + (0.0 if paved or here.z > 146.0 else 30.0)
		if score < best_score:
			best_score = score
			best = {"at": p, "side": side, "pavement": paved}
	return best

## Metres to the middle of the nearest road.
func road_near(p: Vector3) -> float:
	var near := INF
	for e: Array in roads:
		near = minf(near, Geometry3D.get_closest_point_to_segment(Vector3(p.x, 0, p.z), e[0], e[1]).distance_to(Vector3(p.x, 0, p.z)))
	return near

func _ground(p: Vector3) -> float:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(p.x, 40, p.z), Vector3(p.x, -3, p.z))
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit["position"].y if hit else 0.0

func _free(p: Vector3) -> bool:
	if game.world.is_indoors(p):
		return false
	for w: Dictionary in game.world.waters:
		if (w["rect"] as Rect2).grow(1.5).has_point(Vector2(p.x, p.z)):
			return false
	var y := _ground(p)
	if p.z < 146.0 and y > 0.5:
		return false  # A roof.
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.75
	q.shape = ball
	q.exclude = [game.player.get_rid()]
	q.transform.origin = Vector3(p.x, y + 1.0, p.z)
	return game.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

func _put(n: Node3D, node: Node3D, i: int, many: int, e: Dictionary) -> void:
	n.set_meta("scene", true)
	n.settle_down()
	n.route = []
	n.busy = true
	n.visible = true
	n.body.get_child(0).set_deferred("disabled", false)
	var off := Vector3((i - (many - 1) / 2.0) * 1.35, 0, 0) if many > 1 else Vector3(0, 0, 0.15)
	n.global_position = node.global_transform * off
	n.rotation.y = node.rotation.y + ((PI / 2 if i == 0 else -PI / 2) if many > 1 else 0.0)
	n.reset_physics_interpolation()
	if e.get("pose", "") == "lying":
		n.set_meta("down", true)
		n.anim.play("fall", 0.05)
	else:
		n.play(e.get("clip", "idle") if e.get("clip", "") == "talk" else "idle")

func _stand(delta: float) -> void:
	var far: float = game.player.global_position.distance_to(now["at"])
	now["left"] -= delta
	if now.has("wave"):
		now["wave"] -= delta
	if far < (26.0 if game.rides.mode == "drive" else 11.0) and not now["near"] and not now["home"]:
		now["near"] = true
		game.hud.show_toast(now["e"]["name"] + ".", 3.0)
	# People look up when somebody comes, and wave for help.
	if now["cast"].size() == 1 and not now["cast"][0].has_meta("down"):
		var n: Node3D = now["cast"][0]
		if far < 9.0:
			var to: Vector3 = game.player.global_position - n.global_position
			n.rotation.y = lerp_angle(n.rotation.y, atan2(to.x, to.z), minf(1.0, delta * 3.0))
		elif far < 40.0 and "road" in now["e"]["where"] and now.get("wave", 0.0) <= 0.0:
			now["wave"] = 5.0
			n.anim.play("wave", 0.2)
			n.anim.queue("idle")
	if far > 95.0 or (now["left"] < 0.0 and (far > 24.0 or now["home"])):
		_ignored()

func _ignored() -> void:
	var g: Dictionary = now["e"].get("ignore", {})
	if now["near"] and g.has("stress"):
		game.city.needs.add("stress", float(g["stress"]) * 0.5)
	clear()

## The scene is over. People go on their way, and things are taken away when nobody looks.
func clear() -> void:
	if now.is_empty():
		return
	for n: Node3D in now["cast"]:
		if n.has_meta("down"):
			n.remove_meta("down")
			n.anim.play("rise", 0.1)
		Look.talk(n.model, false)
		lingering.append([n, time + (1.6 if now["pavement"] else 2000.0)])
	lingering.append([now["node"], 0.0])
	spot.global_position = Vector3(0, -50, 0)
	now = {}

func _send_home() -> void:
	for l: Array in lingering.duplicate():
		var n: Node3D = l[0]
		var gone := unseen(n.global_position) and n.global_position.distance_to(game.player.global_position) > 14.0
		if float(l[1]) == 0.0:
			if gone or quick:
				lingering.erase(l)
				n.queue_free()
		elif time > float(l[1]) or gone or quick:
			lingering.erase(l)
			n.remove_meta("scene")
			n.busy = false
			if gone and n.global_position.z > 140.0 or quick:
				n.global_position = game.crowd.paths.corner(rng.randi() % game.crowd.paths.corners.size())
				n.reset_physics_interpolation()
			game.crowd._wander(n)

# --- Taking part -------------------------------------------------------------

## Puts names and pronouns into a text.
func say(text: String, cast: Array) -> String:
	var her: bool = cast.size() > 0 and cast[0].get_meta("female")
	var who: String = Names.mid(cast[0]) if cast.size() > 0 else ""
	return text.format({"he": "she" if her else "he", "He": "She" if her else "He", "him": "her" if her else "him", "his": "her" if her else "his", "who": who})

func lacks(w: Dictionary) -> String:
	var need: Dictionary = w.get("need", {})
	if need.has("item") and not game.city.bag.has(need["item"]):
		return "you need: " + game.city.bag.name_of(need["item"]).to_lower()
	if need.has("store") and game.city.bag.count(need["store"], "store") + game.city.bag.count(need["store"]) == 0:
		return "there are no %s in your kitchen" % game.city.bag.name_of(need["store"]).to_lower()
	if need.has("coins") and GameState.coins < int(need["coins"]):
		return "you have %d coins" % GameState.coins
	if need.has("vehicle") and game.rides.fleet.is_empty():
		return "you have no car"
	return ""

func begin() -> void:
	if now.is_empty():
		return
	var e: Dictionary = now["e"]
	var cast: Array = now["cast"]
	var n: Node3D = cast[0] if cast.size() > 0 else null
	var p: CharacterBody3D = game.player
	if not quick:
		if n and not now["home"]:
			await game.actions.meet(n, 1.3)
			n.busy = true
			if not n.has_meta("down"):
				Look.talk(n.model, true)
		else:
			p.face(now["at"])
			if n == null:
				p.act("pick_up")
	var done := false
	while not done:
		var texts: Array = e["ways"].map(func(w: Dictionary) -> String: return say(w["text"], cast) + ("" if lacks(w) == "" else "  (%s)" % lacks(w)))
		texts.append("Leave")
		var i: int = await game.popup.ask(e["name"] if n == null or cast.size() > 1 else Names.head(n), say(e["text"], cast), texts, game.popup.LAST)
		if i >= e["ways"].size() or i < 0:
			var g: Dictionary = e.get("ignore", {})
			if g.has("deen"):
				GameState.deed("people", "enc_" + str(e["id"]), g["label"], float(g["deen"]), {"choice": "ignored"})
			game.city.needs.add("stress", float(g.get("stress", 0.0)))
			GameState.remember("enc_" + str(e["id"]), "ignored", true, [])
			break
		if lacks(e["ways"][i]) != "":
			game.hud.show_toast("That is not possible now: %s." % lacks(e["ways"][i]), 3.0)
			if quick:
				break
			continue
		await take(e, e["ways"][i], cast)
		done = true
	p.interest = null
	p.set_frozen(false)
	clear()

## Does one of the ways, with what it costs, what it brings and what people will say.
func take(e: Dictionary, w: Dictionary, cast: Array) -> void:
	var need: Dictionary = w.get("need", {})
	if need.has("coins"):
		GameState.spend(int(need["coins"]))
	if need.has("item") and need["item"] in USED_UP:
		game.city.bag.take(need["item"])
	if need.has("store"):
		game.city.bag.take(need["store"], 1, "store" if game.city.bag.count(need["store"], "store") > 0 else "bag")
	var r: Dictionary = w["ok"]
	if w.has("play"):
		var play: Array = w["play"]
		var score: float = await game.hands.play(play[0], play[1], GameState.skill(play[2]))
		if score < 0.5 and w.has("bad"):
			r = w["bad"]
	elif not quick:
		var clip := "give" if need.has("coins") or need.has("item") else ("pick_up" if e.has("props") and cast.is_empty() else "")
		if clip != "":
			game.player.act(clip)
			await game.actions.wait(1.1)
	await apply(e, w, r, cast)

func apply(e: Dictionary, w: Dictionary, r: Dictionary, cast: Array) -> void:
	var n: Node3D = cast[0] if cast.size() > 0 else null
	var key: String = r.get("trust_id", str(n.get_meta("key")) if n else "")
	var deen := float(r.get("deen", 0.0))
	var hidden: bool = r.get("secret", false)
	var at: Vector3 = now["at"] if not now.is_empty() else game.player.global_position
	var seen := 0 if hidden or e["where"] == ["phone"] else witnesses(at, cast)
	if deen != 0.0:
		var more := {"choice": w["id"], "barakah": float(r.get("barakah", 0.0)), "seen": seen, "who": [key] if key != "" else []}
		if deen <= -5.0 and n and float(r.get("trust", 0.0)) < -5.0:
			more["harmed"] = key
		GameState.deed(r.get("axis", "people"), "enc_" + str(e["id"]), say(str(w["text"]), cast).trim_suffix("."), deen, more)
	else:
		GameState.remember("enc_" + str(e["id"]), w["id"], true, [key] if key != "" else [])
	if r.has("hours"):
		if not quick:
			await game.hud.fade_to(1.0)
		PrayerClock.advance(float(r["hours"]))
		game.city.needs.pass_time(float(r["hours"]))
		if not quick:
			await game.hud.fade_to(0.0)
	if int(r.get("coins", 0)) > 0:
		GameState.earn(int(r["coins"]), r.get("source", "clean"))
	if r.has("item"):
		game.city.bag.add(r["item"])
	if r.has("item_lost"):
		game.city.bag.take(r["item_lost"])
	for k: String in ["energy", "stress", "food"]:
		if r.has(k):
			game.city.needs.add(k, float(r[k]))
	if r.has("skill"):
		GameState.practise(r["skill"][0], float(r["skill"][1]) * 1.5)
	if r.has("found"):
		GameState.city["found"] = int(GameState.city.get("found", 0)) + 1
	if key != "" and r.has("trust"):
		GameState.change_trust(key, float(r["trust"]))
	var talk := float(r.get("name", 0.0))
	if seen > 0:
		talk += deen * (0.35 if deen < 0.0 else 0.22)
	game.city.good_name(talk)
	if r.has("news") and not hidden:
		game.city.folk.tell(r["news"], true, key)
	elif seen > 0 and deen <= -4.0:
		game.city.folk.tell("", false, key)
	if hidden and deen <= -6.0 and _camera_near(at):
		game.city.law.fines.append({"what": "Seen on a camera", "cost": 30, "day": GameState.day})
		_later({"days": 1, "from": "Police", "text": "A camera saw what happened yesterday. You will find 30 coins on your account with us. Come by if you want to explain."})
	if r.has("lead"):
		game.city.lead(r["lead"][0], r["lead"][1], r["lead"][2])
	if r.has("later"):
		_later(r["later"])
	game.sound.play("good" if deen > 0.0 else ("wrong" if deen < 0.0 else "note"))
	game.hud.show_toast(say(r["say"], cast), clampf(str(r["say"]).length() * 0.055, 4.0, 9.0))
	GameState.stats_changed.emit()

## Grown people close enough to see what the player does.
func witnesses(at: Vector3, cast: Array) -> int:
	return game.crowd.strangers.filter(func(o: Node3D) -> bool: return o.visible and not o in cast and o.global_position.distance_to(at) < 14.0 and str(o.model.get_meta("kind")) != "child").size()

func _camera_near(at: Vector3) -> bool:
	return CAMERAS.any(func(id: String) -> bool: return game.world.venues[id]["door"].distance_to(at) < 15.0)

func _later(l: Dictionary) -> void:
	var d := l.duplicate()
	d["day"] = GameState.day + int(l["days"])
	GameState.city.get_or_add("later", []).append(d)

## Messages and money that come back days afterwards.
func _post() -> void:
	if PrayerClock.hour < 8.5 or game.busy:
		return
	var waiting: Array = GameState.city.get("later", [])
	for l: Dictionary in waiting:
		if int(l["day"]) <= GameState.day:
			waiting.erase(l)
			if int(l.get("coins", 0)) > 0:
				GameState.earn(int(l["coins"]), l.get("source", "clean"))
			game.city.phone.message(l["from"], l["text"])
			return

func answered(r: Dictionary, pick: int) -> void:
	var e: Dictionary = by_id[r["enc"]]
	var w: Dictionary = e["ways"][pick]
	if lacks(w) != "":
		game.hud.show_toast("That is not possible now: %s." % lacks(w), 3.0)
		for m: Dictionary in GameState.city["messages"]:
			if m["text"] == e["text"]:
				m["reply"] = r
				return
		return
	await take(e, w, [])

# --- Things in the scene -----------------------------------------------------

## A thing from Blender that lies there.
func _lay(node: Node3D, id: String, at: Vector3, size := 1.0) -> Node3D:
	var made := Things.whole(id, Color.WHITE, size)
	made.position = at
	made.rotation.y = rng.randf() * TAU
	node.add_child(made)
	return made

func _prop(node: Node3D, id: String, i: int) -> void:
	var beside := Vector3(1.1 + i * 0.7, 0, -0.1)
	match id:
		"car":
			var c := Car.build("car", [Color("8a5a3c"), Color("4f6f8c"), Color("7a7f86")].pick_random())
			c.position = Vector3(0.6, 0, 1.85) if game.player.global_position.z < 146.0 else Vector3(0.6, 0, 2.4)
			c.rotation.y = PI / 2
			node.add_child(c)
			Kit.block(c, Vector3(1.8, 1.4, 4.2), Vector3(0, 0.7, 0))
		"wallet":
			node.add_child(Things.whole("wallet"))
			node.get_child(-1).position.y = 0.012
		"groceries", "oranges":
			var what: Array = ["orange"] if id == "oranges" else ["tomato", "bread", "potato", "tomato_tin", "onion", "milk"]
			for k in 6:
				_lay(node, what[k % what.size()], Vector3(rng.randf_range(-1.6, 1.6), 0, rng.randf_range(-1.0, 0.6)))
			if id == "oranges":
				var box := _lay(node, "crate", Vector3(1.4, 0.25, 0.3), 0.5)
				Kit.block(node, Vector3.ONE * 0.5, box.position)
			else:
				_lay(node, "bean_sack", Vector3(0.6, 0, -0.2))
		"branch":
			game.world.Flora.stand(node, Vector3(0, 0.02, -0.5), "branch", 0, Basis.from_scale(Vector3.ONE * 2.2))
			for k in 4:
				game.world.Flora.stand(node, Vector3(0.1 + k * 0.45, 0.0, -0.5 + (k % 2) * 0.3), "bush", k % 3, Basis(Vector3.UP, k * 1.7).scaled(Vector3.ONE * 0.55))
		"cat":
			Kit.blob(node, Vector3(0, 0.09, 0), Vector3(0.08, 0.08, 0.18), Kit.mat(Color("8d8579")), 10)
			Kit.blob(node, Vector3(0.05, 0.13, 0.19), Vector3(0.06, 0.055, 0.055), Kit.mat(Color("8d8579")), 10)
			Kit.put(node, Kit.lathe([Vector2(0.26, 0), Vector2(0.3, 0.8), Vector2(0, 0.86)], 12), Kit.mat(Color("4f6b5a"), 0.6), Vector3(0.6, 0, 0.2), true)
		"water":
			Kit.put(node, Kit.lathe([Vector2(1.5, 0), Vector2(1.4, 0.015), Vector2(0, 0.02)], 18), Kit.water_mat(Vector2(0.4, 0.0), 0.01), Vector3(0, 0.02, 0.9))
			Kit.blob(node, Vector3(0, 0.12, 0.9), Vector3(0.16, 0.18, 0.16), Kit.mat(Color("bfe0ea"), 0.1), 8)
		"crate", "crate2":
			var made := Things.whole("crate", Color.WHITE, 0.5)
			made.position = beside + Vector3(0, 0.25, 0)
			node.add_child(made)
			Kit.block(node, Vector3.ONE * 0.5, made.position)
		"pot":
			_lay(node, "broken_pot", Vector3(0, 0, -0.2))
		"carpet":
			game.world.Joinery.stamp(node, "find carpet", beside + Vector3(0.2, 0.012, -0.2), 0.1, func(q: Node3D) -> void: game.world.Joinery.rug(q, Vector2(1.3, 0.85), Color("8a2f35"), Color("33506e")))
		"sheep":
			Kit.blob(node, Vector3(1.6, 0.55, -0.6), Vector3(0.28, 0.27, 0.42), Kit.mat(Color("efe9dc")), 10, 0.14)
			Kit.blob(node, Vector3(1.6, 0.72, -0.12), Vector3(0.1, 0.12, 0.16), Kit.mat(Color("3a332e")), 8)
			for x: float in [-0.14, 0.14]:
				for z: float in [-0.25, 0.22]:
					Kit.limb(node, Vector3(1.6 + x, 0, -0.6 + z), Vector3(1.6 + x, 0.4, -0.6 + z), 0.035, 0.04, Kit.mat(Color("3a332e")), 5)
		"trough":
			Kit.box(node, Vector3(1.8, 0.4, 0.5), beside + Vector3(0.6, 0.2, 0), Kit.mat(Color("8d9296")), true)
			Kit.limb(node, beside + Vector3(-0.5, 0, 0), beside + Vector3(-0.5, 1.1, 0), 0.06, 0.05, Kit.mat(Color("3f5d4c")), 8)
			Kit.limb(node, beside + Vector3(-0.5, 1.0, 0), beside + Vector3(-0.9, 1.25, 0), 0.03, 0.03, Kit.mat(Color("3f5d4c")), 6)
		"fire":
			for k in 7:
				Kit.blob(node, Vector3(cos(k * 0.9) * 0.36, 0.05, sin(k * 0.9) * 0.36), Vector3.ONE * 0.1, Kit.mat(Color("7d7a74")), 6)
			for k in 3:
				Kit.blob(node, Vector3((k - 1) * 0.12, 0.2 + (k % 2) * 0.1, 0), Vector3(0.1, 0.24, 0.1), Kit.mat(Color("f08a2c"), 0.6, false, 2.5), 6)
			var l := OmniLight3D.new()
			l.light_color = Color("ff9a45")
			l.light_energy = 1.6
			l.omni_range = 5.0
			l.position.y = 0.6
			node.add_child(l)
