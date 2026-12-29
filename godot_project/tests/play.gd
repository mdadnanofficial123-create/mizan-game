extends SceneTree
## Bot that plays childhood through the same prompts and keys a player uses.
## Env PLAN: good (every mission, every prayer), bad (worst choices, amends, misses prayers at ten),
## objects (every door and object), start (menu, birth, first morning), walk (keyboard movement), save (save, reload, replay day, single life).
var gs: Node
var clock: Node
var cm: Node
var honor: Node
var fails := 0
var plan := OS.get_environment("PLAN")
var own := [load("res://scripts/controls.gd"), load("res://scripts/options.gd")]  # Their settings are kept apart from the player's.

## Hears every script error, so that a bot can fail on it.
class Ear extends Logger:
	var errors: Array[String] = []
	func _log_error(_function: String, file: String, line: int, code: String, why: String, _notify: bool, type: int, _trace: Array[ScriptBacktrace]) -> void:
		if type == ERROR_TYPE_SCRIPT:
			errors.append("%s:%d %s %s" % [file, line, code, why])

var ear := Ear.new()

## Cars of the traffic leave while their engines and tyres are heard.
func cars_leave(g: Node3D) -> void:
	var t: Node3D = g.world.traffic
	for i in 6:
		var c: Dictionary = t.cars[0]
		var held: Array = g.sound.layers.passing.filter(func(one: Dictionary) -> bool: return t.cars.any(func(k: Dictionary) -> bool: return is_same(k, one["car"])))
		if not held.is_empty():
			c = held[0]["car"]
		t.remove_car(c)
		await wait(0.4)
	check(ear.errors.is_empty(), "cars that leave the street leave no error behind %s" % [ear.errors.slice(0, 3)])

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
	print(("PASS  " if ok else "FAIL  ") + what)

func wait(s: float) -> void:
	await create_timer(s).timeout

func key(code: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code as Key
	e.keycode = code as Key
	e.pressed = down
	Input.parse_input_event(e)

func tap(code: int) -> void:
	key(code, true)
	await process_frame
	key(code, false)
	await process_frame

var popup: Control:
	get: return current_scene.get_node("UI/EncounterPopup")

## Answers any open card. Lessons are answered from the lesson data, choices by plan.
func answer() -> void:
	if not popup.visible or popup.count == 0:
		return
	var texts: Array = popup.texts.duplicate()
	var pick := 0
	var want_bad := plan == "bad"
	for cat: String in cm.CATEGORIES:
		for m: Dictionary in cm.get_current_chapter()[cat]:
			for s: Dictionary in m.get("steps", []) + [m]:
				var best := -999.0
				for o: Dictionary in s.get("options", []):
					if texts.has(o["text"]) and s["options"].size() == texts.size():
						var v: float = o["deen"] * (-1.0 if want_bad else 1.0) + (0.5 if o["good"] != want_bad else 0.0)
						if v > best:
							best = v
							pick = texts.find(o["text"])
	for id: String in ["wudu", "fatihah"]:
		var steps: Array = gs.lessons[id]["steps"]
		if texts.size() == 3 and steps.has(texts[0]):
			for i in steps.size() - 1:
				if ("Last: " + str(steps[i])) in popup.body:
					pick = texts.find(steps[i + 1])
	popup.choose(pick)

func settle() -> void:
	for i in 4000:
		await process_frame
		var g := current_scene
		if g == null or not g.has_node("UI/EncounterPopup"):
			return
		if popup.visible:
			answer()
		elif g.scene.on:  # A scene is skipped, as many players will.
			if g.scene.since > 0.9 and not g.scene.skipped:
				await tap(KEY_E)
		elif g.salah.active:
			if g.salah.still >= 1.4:
				await tap(KEY_E)
		elif not g.busy and not paused:
			return
	check(false, "settled")

func use(id: String) -> bool:
	var g := current_scene
	await settle()
	var spot: Node3D = null
	for s: Node3D in get_nodes_in_group("interactable"):
		if s.place_id == id and not s.is_queued_for_deletion():
			spot = s
			break
	if spot == null:
		return false
	var away: Vector3 = Vector3(0, 0, 0) - spot.position
	away.y = 0
	g.player.global_position = spot.position + away.normalized() * 0.75 + Vector3(0, 0.15, 0)
	var sides := [g.player.global_position]
	if id in ["mother", "father", "grandfather", "yusuf", "worker"]:
		sides = [Vector3(0.6, 0.15, 0.6), Vector3(-0.6, 0.15, 0.6), Vector3(0.6, 0.15, -0.6), Vector3(-0.6, 0.15, -0.6)]
	for side: Vector3 in sides:
		g.player.global_position = side if sides.size() == 1 else spot.position + side
		g.player.velocity = Vector3.ZERO
		for i in 8:
			await physics_frame
		if g.player.focus and g.player.focus.place_id == id:
			break
	if g.player.focus == null or g.player.focus.place_id != id:
		check(false, "reach %s (focus %s)" % [id, g.player.focus.place_id if g.player.focus else "none"])
		return false
	await tap(KEY_E)
	await process_frame
	await settle()
	return true

func do_missions() -> void:
	for turn in 60:
		await settle()
		var places: Array = current_scene.missions.active_places()
		if places.is_empty():
			return
		var target := ""
		for p: String in places:
			if not current_scene.missions.at_place(p).is_empty():
				target = p
				break
		if target == "" or not await use(target):
			check(false, "mission stuck at " + str(places))
			return
	check(false, "missions finished in time")

func pray() -> void:
	var due: Dictionary = clock.due()
	if due.is_empty():
		return
	if not gs.wudu:
		await use("wudu_area")
	await use("carpet" if due["id"] != "dhuhr" else "home_mat")
	check(gs.prayed.has(due["id"]), "age %d prayed %s" % [gs.age(), due["name"]])

func _initialize() -> void:
	OS.add_logger(ear)
	await process_frame
	gs = root.get_node("GameState")
	for o: GDScript in own:
		o.file = "user://test_options_%s.cfg" % plan
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_options_%s.cfg" % plan))
	clock = root.get_node("PrayerClock")
	cm = root.get_node("ChapterManager")
	honor = root.get_node("HonorManager")
	gs.save_path = "user://test_%s.json" % plan
	gs.new_life({"gender": "girl" if plan == "bad" else "boy"})
	Engine.time_scale = 1.0 if plan in ["lakeside", "walk", "city", "people", "rides", "drive", "life", "moves", "acts", "fight", "harm", "visit", "travel", "wheels", "sport", "nature", "living", "motor", "street", "brawl", "lift", "stock", "homely", "seats", "reading", "canvas", "resting", "belongings", "hinges", "guide", "physique", "pilot", "settings", "blocks", "peril", "popping", "bridges", "breaks", "handling", "jumping", "pad", "machines", "afar", "mind", "rolls", "heaps", "keepers", "kindness", "smash", "smash_car", "smash_truck", "smash_motorbike", "smash_tuktuk", "smash_sport", "smash_bus", "banter", "tempers", "crashes", "glass", "heft", "water", "steady", "view", "taps", "acoustics", "layers", "wind", "island", "shops", "closing"] else (4.0 if plan == "salah" else 16.0)
	if plan == "start":
		await start()
		gs.clear_save()
		print("RESULT start: %d failures" % fails)
		quit(1 if fails else 0)
		return
	if plan in ["lakeside", "drive", "fight", "harm", "visit", "travel", "wheels", "living", "motor", "street", "events", "brawl", "lift", "stock", "homely", "seats", "reading", "canvas", "resting", "belongings", "hinges", "guide", "physique", "pilot", "settings", "blocks", "peril", "popping", "bridges", "breaks", "handling", "jumping", "pad", "machines", "afar", "mind", "rolls", "heaps", "keepers", "kindness", "smash", "smash_car", "smash_truck", "smash_motorbike", "smash_tuktuk", "smash_sport", "smash_bus", "banter", "tempers", "crashes", "glass", "heft", "water", "steady", "view", "taps", "acoustics", "layers", "wind", "island", "shops", "closing"]:
		gs.start_exploring("boy")
	change_scene_to_file("res://scenes/courtyard.tscn")
	await wait(4.5)
	match plan:
		"objects": await objects()
		"walk": await walk()
		"city": await city()
		"blocks": await blocks()
		"peril": await peril()
		"popping": await popping()
		"bridges": await bridges()
		"island": await island()
		"breaks": await breaks()
		"handling": await handling()
		"jumping": await jumping_out()
		"pad": await pad()
		"crashes": await crashes()
		"heaps": await heaps()
		"taps": await taps()
		"steady": await steady()
		"view": await view()
		"kindness": await kindness()
		"keepers": await keepers()
		"smash": await smash()
		"smash_car": await smash()
		"smash_truck": await smash()
		"smash_motorbike": await smash()
		"smash_tuktuk": await smash()
		"smash_sport": await smash()
		"smash_bus": await smash()
		"rolls": await rolls()
		"machines": await machines()
		"afar": await afar()
		"mind": await mind()
		"seats": await seats()
		"reading": await reading()
		"banter": await banter()
		"tempers": await tempers()
		"glass": await glass()
		"acoustics": await acoustics()
		"heft": await heft()
		"layers": await layers_heard()
		"water": await waters()
		"wind": await windy()
		"people": await strangers()
		"paths": await paths()
		"rides": await rides()
		"drive": await drive()
		"clothes": await clothes()
		"life": await park_life()
		"moves": await moves()
		"acts": await acts()
		"fight": await fights()
		"harm": await harms()
		"visit": await visits()
		"travel": await travels()
		"wheels": await wheels()
		"sport": await sports()
		"lakeside": await lakeside()
		"salah": await prayers()
		"save": await saves()
		"nature": await nature()
		"living": await living()
		"motor": await motor()
		"events": await events()
		"street": await street()
		"brawl": await brawl()
		"lift": await lifts()
		"stock": await stocks()
		"homely": await homely()
		"resting": await resting()
		"canvas": await canvas()
		"belongings": await belongings()
		"hinges": await hinges()
		"shops", "closing": await shops(plan)
		"guide": await guide()
		"physique": await physique()
		"pilot": await pilot()
		"settings": await settings()
		"", "good", "bad": await life()
		_: check(false, "there is no test called " + plan)
	gs.clear_save()
	gs.clear_city()
	print("RESULT %s: %d failures" % [plan, fails])
	quit(1 if fails else 0)

func life() -> void:
	for d in 4:
		await wait(4.0)
		await settle()
		clock.running = false
		clock.hour = 5.1
		check(gs.day == d, "day %d, age %d" % [d + 1, gs.age()])
		if plan == "bad" and d == 0:
			await use("mother")
			await use("wudu_area")
			check(gs.wudu_learned, "wudu learned")
		if plan == "good" and d == 0:
			await use("mother")
			await use("wudu_area")
		if plan == "good":
			await pray()
		await do_missions()
		clock.running = true
		for h: float in [12.3, 15.6, 18.3, 19.7]:
			clock.advance(h - clock.hour)
			await settle()
			await wait(0.3)
			await settle()
			if plan == "good" or h > 19.0:
				await pray()
		if plan == "bad" and d == 2:
			var before: float = honor.honor_score
			check(gs.open_faults().size() > 0, "faults recorded: %d" % gs.open_faults().size())
			await use("mother")
			check(gs.open_faults().is_empty() and honor.honor_score > before, "amends restored %.0f to %.0f" % [before, honor.honor_score])
		if plan == "bad" and d == 3:
			check(gs.ledger.any(func(e: Dictionary) -> bool: return "Missed" in e["label"]), "missing prayer at ten costs Deen")
		var left: Array = cm.open_missions().filter(func(t: Dictionary) -> bool: return not t["completed"] and t["id"] != "d1_evening_reflection")
		check(left.is_empty(), "age %d missions done %s" % [gs.age(), left.map(func(t: Dictionary) -> String: return t["id"])])
		print("      deen %.0f  barakah %.0f  coins %d  prayers %d" % [honor.honor_score, gs.barakah, gs.coins, gs.prayer_total])
		await use("bed")
	await wait(1.0)
	check(cm.get_current_chapter()["random_encounters"].all(func(t: Dictionary) -> bool: return t["completed"]), "all encounters happened")
	check(current_scene.name == "MainMenu", "review shown, then back to menu")

func walk() -> void:
	var p: CharacterBody3D = current_scene.player
	await wait(2.0)
	for t: Array in [[KEY_W, Vector3(0, 0, -1)], [KEY_D, Vector3(1, 0, 0)], [KEY_S, Vector3(0, 0, 1)], [KEY_A, Vector3(-1, 0, 0)]]:
		p.global_position = Vector3(0, 0.1, 1)
		p.yaw = 0.0
		await wait(0.2)
		var a := p.global_position
		key(t[0], true)
		await wait(0.7)
		var moved := (p.global_position - a).normalized()
		var facing: Vector3 = p.model.global_basis.z
		key(t[0], false)
		check(moved.dot(t[1]) > 0.95 and facing.dot(t[1]) > 0.9, "%s moves and faces %s" % [OS.get_keycode_string(t[0]), t[1]])
	p.yaw = PI / 2
	p.global_position = Vector3(0, 0.1, 1)
	var b := p.global_position
	key(KEY_W, true)
	key(KEY_SHIFT, true)
	await wait(0.7)
	var run := p.global_position - b
	check(run.normalized().dot(Vector3(-1, 0, 0)) > 0.95 and p.model.global_basis.z.dot(Vector3(-1, 0, 0)) > 0.9 and run.length() > 3.0, "Shift runs, still faces ahead with camera turned (%.1f m)" % run.length())
	key(KEY_SHIFT, false)
	p.yaw = 0.0
	key(KEY_W, false)
	# start, key, seconds, axis, must pass (+) or must stay short of (-) this value along the key's direction
	for t: Array in [
		["walks into the masjid", Vector3(19, 0.1, -8), KEY_W, 3.2, true, -13.0],
		["closed front door is solid", Vector3(-14, 0.1, -7), KEY_W, 1.4, false, -9.0],
		["walks through the open front door", Vector3(-14, 0.1, -7), KEY_W, 2.4, true, -10.5],
		["home wall is solid", Vector3(-20, 0.1, -7), KEY_W, 1.4, false, -9.0],
		["walks into the shop", Vector3(13, 0.1, 6), KEY_S, 1.6, true, 9.0],
		["shop window is solid", Vector3(16.1, 0.1, 6), KEY_S, 1.4, false, 7.6],
		["north edge is closed", Vector3(-20, 0.1, -92.5), KEY_W, 1.8, false, -95.2],
		["south edge is closed", Vector3(-26, 0.1, 97), KEY_S, 1.8, false, 99.8],
		["west edge is closed", Vector3(-92.5, 0.1, 0), KEY_A, 1.8, false, -95.2],
		["east edge is closed", Vector3(92.5, 0.1, 4.5), KEY_D, 2.2, false, 95.2]]:
		if "open front" in t[0]:
			current_scene.world.doors["door_home"].toggle()
			await wait(0.6)
		p.global_position = t[1]
		p.velocity = Vector3.ZERO
		await wait(0.2)
		key(t[2], true)
		await wait(t[3])
		key(t[2], false)
		var at: float = p.global_position.x if t[2] in [KEY_A, KEY_D] else p.global_position.z
		var beyond: bool = at < t[5] if t[2] in [KEY_W, KEY_A] else at > t[5]
		check(beyond == t[4] and p.global_position.y > -0.05, "%s %s" % [t[0], p.global_position])
	check(current_scene.world.is_indoors(Vector3(-14, 0, -11)) and not current_scene.world.is_indoors(Vector3(0, 0, 1)), "knows indoors from outdoors")

## Stands at every door and object, as a player would, and uses it with E.
func objects() -> void:
	var g := current_scene
	await settle()
	gs.coins = 10
	g.missions.process_mode = Node.PROCESS_MODE_DISABLED
	clock.running = false
	clock.hour = 9.0
	await dialogue()
	for id: String in g.world.doors:
		var d: Node3D = g.world.doors[id]
		if d.automatic:
			g.player.global_position = d.global_position + Vector3(0, 0.1, -1.5)
			await wait(1.0)
			check(d.is_open, id + " slides open")
			g.player.global_position = d.global_position + Vector3(0, 0.1, -8)
			await wait(1.0)
			check(not d.is_open, id + " closes again")
			continue
		var was: bool = d.is_open
		for turn in 2:
			# People open doors for themselves, so wait until nobody is about to walk through this one.
			for i in 120:
				if not g.crowd.everyone().any(func(n: Node3D) -> bool: return n.visible and not n.route.is_empty() and n.global_position.distance_to(d.global_position) < 8.0):
					break
				await wait(0.5)
			check(await reach(d, d.global_basis * Vector3(0, 0.1, 0.9)), id + " can be reached")
			await tap(KEY_E)
			await wait(0.8)
			check(d.is_open == (was if turn == 1 else not was), "%s %s" % [id, "opens" if d.is_open else "closes"])
	for id: String in g.world.props:
		var p: Node3D = g.world.props[id]
		var reached := false
		for off: Vector3 in [Vector3.ZERO, Vector3(0.5, 0, 0), Vector3(-0.5, 0, 0), Vector3(0, 0, 0.5), Vector3(0, 0, -0.5)]:
			if await reach(p, off + Vector3(0, 0.1, 0)):
				reached = true
				break
		check(reached, "%s can be reached (focus %s)" % [id, g.player.focus.place_id if g.player.focus else "none"])
		if not reached:
			continue
		g.hud.toast_box.hide()
		var was: bool = p.on
		var kind: String = p.info["kind"]
		var hour: float = clock.hour
		var coins: int = gs.coins
		await tap(KEY_E)
		await wait(0.4)
		if popup.visible:
			popup.choose(0)
		if kind == "wardrobe":
			await sheet("")
		await settle()
		await wait(0.3)
		var worked: bool = g.hud.toast_box.visible
		match kind:
			"light", "switch", "open": worked = p.on != was
			"wudu": worked = true
			"rest": worked = clock.hour > hour
			"buy": worked = gs.coins == coins - int(p.info["price"])
			"swing": worked = true
			"wardrobe": worked = g.hud.toast_box.visible
		check(worked, "%s (%s) works" % [id, kind])
		if kind == "light":
			check(p.lamps.size() > 0 and p.lamps.all(func(l: Node3D) -> bool: return not l.visible), id + " turns its lamps off")

## Choices: E alone never picks one, arrows then E does, numbers do, and the world stays alive.
func dialogue() -> void:
	var got := [-1]
	var ask := func() -> void: got[0] = await popup.ask("Test", "Pick one.", ["First", "Second"])
	ask.call()
	await wait(0.4)
	check(not paused and current_scene.player.frozen, "world stays alive while the player waits")
	await tap(KEY_E)
	await wait(0.2)
	check(got[0] == -1 and popup.visible, "E alone does not pick an answer")
	await tap(KEY_DOWN)
	await tap(KEY_E)
	await wait(0.2)
	check(got[0] == 0 and not popup.visible and not current_scene.player.frozen, "arrow then E picks the first answer")
	ask.call()
	await wait(0.2)
	await tap(KEY_2)
	await wait(0.2)
	check(got[0] == 1, "number key picks the second answer")

func quiet() -> Node:
	var g := current_scene
	await settle()
	g.missions.process_mode = Node.PROCESS_MODE_DISABLED
	clock.running = false
	clock.hour = 6.9
	return g

## In the open city nobody is held: walking on is an answer as well, and so is waiting too long.
func free_talk() -> void:
	var got := [-1]
	var p: CharacterBody3D = current_scene.player
	got[0] = -1
	var street := func(secs: float) -> void: got[0] = await popup.ask("Test", "Pick one.", ["First", "Second"], popup.LAST, secs)
	street.call(0.0)
	await wait(0.4)
	check(popup.visible and not p.frozen, "one can walk while a question stands")
	await tap(KEY_1)
	await wait(0.2)
	check(got[0] == 0 and not popup.visible and not p.frozen, "the number gives the answer")
	got[0] = -1
	street.call(0.0)
	await wait(0.3)
	p.global_position += Vector3(0, 0, 6)
	await wait(0.4)
	check(got[0] == 1 and not popup.visible, "going away is an answer")
	p.global_position -= Vector3(0, 0, 6)
	got[0] = -1
	street.call(1.0)
	await wait(1.6)
	check(got[0] == 1 and not popup.visible, "waiting too long is an answer")

## Presses E until the choice opens, then picks the answer with this text.
func pick(text: String) -> void:
	for i in 300:
		await process_frame
		if popup.visible:
			break
	popup.choose(popup.texts.find(text))
	await process_frame

## Until the player sits in the saddle.
func _mounted(g: Node) -> void:
	for i in 60:
		if not g.rides.stepping:
			return
		await wait(0.1)
	check(false, "and is in the saddle at some time")

## On and off everything that is sat on astride, watched picture for picture: nothing jumps, no limb flips, no thigh in the saddle.
func _astride(g: Node) -> void:
	var r: Node = g.rides
	var watch: RefCounted = load("res://tests/saddle_watch.gd").new(g)
	for o: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(o)
	for kind: String in ["bicycle", "motorbike", "scooter", "quad"]:
		var c: CharacterBody3D = null
		var on: Node3D = r.bike
		if kind == "bicycle":
			on.global_position = Vector3(1.75, 0, 60)
			on.rotation = Vector3(0, PI, -0.12)
		else:
			c = r.new_car(g.city.garage.new_state(kind, "4f7a8c", true))
			c.global_position = Vector3(1.75, 0.02, 60)
			c.rotation.y = PI
			r.car = c
			on = c.hull
		watch.machine = on
		watch.scan(kind, g.player.bike_size() if kind == "bicycle" else 1.0)
		g.player.global_position = on.global_position + Vector3(-1.6, 0.1, -0.6)
		await wait(0.6)
		for way: String in ["on", "off"]:
			var done := [false]
			var act: Callable = {"on": r.ride_bike if c == null else r.get_in, "off": r.get_off_bike if c == null else r.get_out}[way]
			var run := func() -> void:
				await act.call()
				done[0] = true
			run.call()
			watch.track.clear()
			var after := 0
			for i in 600:
				await process_frame
				watch.step()
				after += int(done[0])
				if after > 24:
					break
			watch.measure(kind + "_" + way, false)
			var w: Dictionary = watch.worst
			check(done[0] and w["jerk"] < 6.0 and w["turn"] < 35.0 and w["deep"] < 7.5, "%s, getting %s: nothing jumps and no leg is in the saddle (%.1f cm, %.0f degrees, %.1f cm deep)" % [kind, way, w["jerk"], w["turn"], w["deep"]])
			if way == "on":
				var s: RefCounted = r.saddle
				check(s != null and r.mode == ("bike" if c == null else "drive"), "%s: and sits on it" % kind)
				if s != null:
					var inv: Transform3D = (s.on as Node3D).get_global_transform_interpolated().orthonormalized().affine_inverse()
					var far: float = maxf((inv * (watch.probe["toes.R"] as Vector3)).distance_to(s.peg(".R") + Vector3(0, s.ball, 0)), 0.0)
					var hands: float = maxf((inv * (watch.probe["hand.L"] as Vector3)).distance_to(s.grip(".L")), (inv * (watch.probe["hand.R"] as Vector3)).distance_to(s.grip(".R")))
					check(far < 0.02 and hands < 0.13, "%s: the foot is on its peg and the hands are on the grips (%.3f, %.3f m)" % [kind, far, hands])
		check(r.mode == "" and r.saddle == null, "%s: and stands beside it again" % kind)
		if c:
			r.fleet.erase(c)
			r.car = r.fleet[0]
			c.queue_free()
		else:
			on.global_position.x += 12.0
		await wait(0.3)

## Bicycle, bus and a lift from Father.
func rides() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	p.global_position = g.rides.BIKE_HOME + Vector3(0, 0.1, 0.9)
	await wait(0.3)
	check(p.focus == g.rides.bike_spot, "the bicycle can be reached")
	await tap(KEY_E)
	check(g.rides.mode == "bike", "E gets on the bicycle")
	await _mounted(g)
	p.global_position = Vector3(-8, 0.1, -5)
	p.model.rotation.y = -PI / 2
	p.yaw = PI / 2
	key(KEY_W, true)
	key(KEY_SHIFT, true)
	await wait(3.0)
	key(KEY_W, false)
	key(KEY_SHIFT, false)
	check(p.global_position.x < -22.0 and absf(p.global_position.z + 5.0) < 1.0, "it rides ahead (%s)" % p.global_position)
	await wait(1.5)
	await tap(KEY_E)
	for i in 60:
		if g.rides.mode == "":
			break
		await wait(0.1)
	check(g.rides.mode == "" and g.rides.bike.global_position.distance_to(p.global_position) < 1.2, "E gets off and leaves it there")
	await g.rides.ride_bike()
	p.global_position = Vector3(-14, 0.1, -11)
	await wait(0.2)
	check(g.rides.mode == "", "the bicycle stays outside")
	# The bus, ridden all the way, then skipped.
	await _bus(g, "stop_home", "School Road", false)
	await _bus(g, "stop_school", "Market", true)
	# Father.
	clock.hour = 6.9
	p.global_position = g.rides.CAR_HOME + Vector3(0, 0.1, 1.7)
	await wait(0.3)
	check(p.focus == g.rides.car_spot, "the car can be reached")
	await tap(KEY_E)
	await pick("Clinic")
	await wait(1.5)
	check(g.rides.mode == "lift" and not p.model.visible and not g.rides.car.visible, "Father drives")
	var time := 0
	while g.rides.mode != "" and time < 9000:
		await physics_frame
		time += 1
	await wait(1.0)
	var at: Vector3 = g.world.Streets.stop_place(g.rides.at_stop("stop_clinic"))
	check(time < 9000 and p.model.visible and p.global_position.distance_to(at) < 1.0, "the lift ends at the clinic (%.0f s)" % (time / 60.0))
	for i in 3600:
		if g.rides.car.visible:
			break
		await physics_frame
	check(g.rides.car.visible, "the car is home again")

func _bus(g: Node, from: String, to: String, skip: bool) -> void:
	var p: CharacterBody3D = g.player
	p.global_position = g.world.Streets.stop_place(g.rides.at_stop(from)) + Vector3(0, 0.1, 0)
	await wait(0.3)
	check(p.focus != null and p.focus.place_id == from, from + " can be reached")
	await tap(KEY_E)
	await pick(to)
	var coach: Node = g.rides.coach
	await wait(0.6)
	check(coach.phase == "in" or (coach.phase == "wait" and not p.frozen), "nobody is held at the stop while the bus comes (%s)" % coach.phase)
	var wait_ := 0.0
	var largest := 0.0
	var last: Vector3 = p.model.global_position
	while coach.phase != "ride" and wait_ < 75.0:
		await physics_frame
		wait_ += 1.0 / 60.0
		if coach.phase == "in":
			largest = maxf(largest, p.model.global_position.distance_to(last))
		last = p.model.global_position
	check(g.rides.mode == "bus" and coach.phase == "ride" and wait_ < 70.0, "the bus comes, and one sits in it after %.0f s" % wait_)
	check(largest < 0.12 and p.model.visible, "every step into it is seen (largest %.2f m)" % largest)
	var n: Node3D = coach.bus["node"]
	await wait(1.0)
	check((n.global_transform.affine_inverse() * p.model.global_position).distance_to(coach.Passenger.seated(p.model, "bus", coach.Passenger.PLACES["bus"]["seat"])[0]) < 0.05, "on the seat by the door")
	if skip:
		await tap(KEY_E)
	var time := 0
	while g.rides.mode != "" and time < 12000:
		await physics_frame
		time += 1
	await wait(1.0)
	var stop: Dictionary = g.world.Streets.STOPS.filter(func(s: Dictionary) -> bool: return s["name"] == to)[0]
	var off: float = p.global_position.distance_to(g.world.Streets.stop_place(stop))
	check(time < 12000 and p.model.visible and not p.frozen and not g.busy and off < 7.0 and p.is_on_floor(), "gets off at %s after %.0f s (%.1f m from the sign)" % [to, time / 60.0, off])

## Explore mode: drives the car, which stops for people and walls.
func drive() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	check(gs.explore and not gs.has_save() and g.missions.active_places().is_empty() and p.kind == "adult", "open city: adult, no missions, the story save is untouched")
	p.global_position = g.rides.CAR_HOME + Vector3(0, 0.1, 1.7)
	await wait(0.3)
	await tap(KEY_E)
	await wait(4.0)
	check(g.rides.mode == "drive", "E starts the car")
	var car: CharacterBody3D = g.rides.car
	car.global_position = Vector3(1.75, 0.02, 30)
	car.rotation.y = PI
	for c: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(c)
	key(KEY_W, true)
	await wait(2.5)
	check(car.global_position.z < 22.0 and car.speed > 8.0, "W drives ahead (%.1f m/s)" % car.speed)
	check(p.is_visible_in_tree() and p.model.visible and p.spring_arm.get_node("Camera3D").get_global_transform_interpolated().origin.distance_to(car.global_position) < 9.0, "the camera comes along")
	key(KEY_A, true)
	await wait(0.4)
	key(KEY_A, false)
	check(car.rotation.y > PI + 0.1 or car.rotation.y < 0.0, "A steers left")
	await lamps(g, car)
	# A child stands in the way. Nobody else is spared any more.
	var who: Node3D = g.crowd.strangers.filter(func(n: Node3D) -> bool: return g.actions.is_child(n))[0]
	who.busy = true
	who.visible = true
	car.global_position = Vector3(1.75, 0.02, 34)
	car.rotation.y = PI
	car.speed = 13.0
	key(KEY_W, false)
	who.global_position = Vector3(1.75, 0, 12)
	var least := 99.0
	for i in 300:
		await physics_frame
		var gap: Vector3 = car.to_local(who.global_position).abs() - Vector3(car.spec["wide"], 0, car.spec["half"])
		least = minf(least, maxf(gap.x, gap.z))
	check(least > 0.15 and not who.has_meta("down"), "a child in the road is never touched (%.2f m away)" % least)
	who.global_position = Vector3(60, 0, 60)
	key(KEY_W, true)
	car.global_position = Vector3(-16, 0.02, 0)
	car.rotation.y = PI
	await wait(2.5)
	check(car.global_position.z > -9.2, "walls stop the car (%.1f)" % car.global_position.z)
	key(KEY_W, false)
	await wait(1.5)
	await tap(KEY_E)
	await wait(3.2)
	check(g.rides.mode == "" and p.model.visible and not p.frozen, "E gets out")

## Indicators, hazard lights, headlights and brakes: what the model is told, and that the indicator goes out after the turn.
func lamps(g: Node3D, car: CharacterBody3D) -> void:
	var made: Node3D = car.hull.get_child(-1)
	var shown := func() -> Vector4: return made.get_node("body").get_instance_shader_parameter("lamps") if made.get_node("body").get_instance_shader_parameter("lamps") != null else Vector4(-1, 0, 0, 0)
	var ticks := [0]
	car.ticked.connect(func(_on: bool) -> void: ticks[0] += 1)
	key(KEY_W, false)
	car.global_position = Vector3(1.75, 0.02, 34)
	car.rotation.y = PI
	car.speed = 0.0
	car.blink = 0
	await wait(0.6)
	await tap(KEY_Z)
	await wait(0.1)
	check(car.blink == 1 and shown.call().y == 1.0 and shown.call().z == 0.0, "Z: the left indicator is lit (%s)" % shown.call())
	await wait(0.4)
	check(shown.call().y == 0.0 and ticks[0] >= 2, "and dark a moment later, with a tick (%d)" % ticks[0])
	await tap(KEY_X)
	await wait(0.1)
	check(car.blink == -1 and shown.call().z == 1.0 and shown.call().y == 0.0, "X: the right one instead")
	await tap(KEY_X)
	await wait(0.1)
	check(car.blink == 0 and shown.call().z == 0.0, "X again takes it back")
	await tap(KEY_K)
	await wait(0.1)
	check(shown.call().y == 1.0 and shown.call().z == 1.0, "K: hazard lights on both sides")
	await tap(KEY_K)
	await tap(KEY_L)
	await wait(0.1)
	var first: float = shown.call().x
	var beams: bool = car.beam.visible
	await tap(KEY_L)
	await wait(0.1)
	check((first == 1.0) == beams and shown.call().x == 1.0 - first, "L switches the headlights, by day too (%.0f, then %.0f)" % [first, shown.call().x])
	# Parts instead of the one mesh, as for an open door: the lamps are the same.
	await tap(KEY_K)
	await wait(0.1)
	check(g.rides.Panels.split(made, car.spec["model"]) and (made.get_node("part_body").get_instance_shader_parameter("lamps") as Vector4).x == shown.call().x, "the parts of the vehicle have the same lamps")
	g.rides.Panels.join(made)
	await tap(KEY_K)
	# A turn at the pace of a corner.
	car.speed = 5.0
	key(KEY_W, true)
	key(KEY_A, true)
	await wait(0.8)
	check(car.blink == 1, "steering round a corner sets the indicator by itself")
	key(KEY_A, false)
	key(KEY_W, false)
	key(KEY_S, true)
	await wait(0.15)
	check(shown.call().w == 1.0, "the brake lamps are lit while it brakes")
	key(KEY_S, false)
	car.global_position = Vector3(1.75, 0.02, 40)
	car.rotation.y = PI
	car.faced = PI
	car.speed = 9.0
	await wait(1.2)
	check(car.blink == 0 and shown.call().w == 0.0, "it goes out when the car drives straight again")
	# The traffic: a car before a junction where it turns.
	var t: Node3D = g.world.traffic
	var found := {}
	var near: Array = t.junctions.keys()  # Not a far one: the traffic there is brought near the player.
	near.sort_custom(func(m: Vector2i, n: Vector2i) -> bool: return t.Roads.at(m).distance_to(car.global_position) < t.Roads.at(n).distance_to(car.global_position))
	for from: Vector2i in near:
		for over: Vector2i in t.Roads.neighbours(from):
			for to: Vector2i in t.Roads.neighbours(over):
				if to != from and found.is_empty() and t.Roads.length(from, over) > 40.0 and t._side_of(from, over, to) != 0:
					found = {"a": from, "b": over, "next": to}
	var c: Dictionary = t.add_car("car", Color("33506e"), found["a"], found["b"], t.Roads.length(found["a"], found["b"]) - 20.0)
	c["next"] = found["next"]
	await wait(0.3)
	var side: int = t._side_of(found["a"], found["b"], found["next"])
	var seen: Vector4 = c["node"].get_meta("lamps", Vector4.ZERO)
	check(c["blinks"] == side and (seen.y if side > 0 else seen.z) >= 2.0 and (seen.z if side > 0 else seen.y) == 0.0, "traffic blinks before it turns (%s)" % seen)
	t.remove_car(c)
	key(KEY_W, false)

## Every prayer has its postures, and the player, the imam and the rows pray them in the right order.
func prayers() -> void:
	var g := await quiet()
	var Salah: GDScript = load("res://scripts/salah.gd")
	for prayer: Dictionary in clock.PRAYERS:
		var list: Array = Salah.order(prayer["id"], prayer["rakat"]).map(func(s: Array) -> String: return s[0])
		var n: int = prayer["rakat"]
		check(list.count("ruku") == n and list.count("qiyam") == n and list.count("sujud") == n * 2 and list.count("sit") == n and list.count("tashahhud") == (2 if n > 2 else 1) and list[0] == "takbir" and list[-1] == "salam_left" and list[-2] == "salam_right", "%s: %d rak'ahs, %d postures" % [prayer["name"], n, list.size()])
	var short: Array = Salah.order("isha", 4, true)
	check(short.size() < 18 and short[-1][0] == "salam_left", "the shorter view leaves out the middle")
	# At home alone, in full, pressing E too soon in the first two postures.
	gs.wudu = true
	clock.hour = 5.2
	var p: CharacterBody3D = g.player
	g._guard(g._pray.bind("home_mat", clock.due()))
	while not g.salah.active:
		await process_frame
	var seen := []
	var hips := []
	while g.salah.active and seen.size() < 60:
		await wait(1.5 if seen.size() > 1 else 0.3)
		if not g.salah.active:
			break
		seen.append(g.hud.banner_tr.text)
		var sk: Skeleton3D = g.Look.skeleton_of(p.model)
		hips.append((sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hips"))).origin.y / p.tall)
		await tap(KEY_E)
		await process_frame
	check(seen.size() == 16 and hips.max() > 0.5 and hips.min() < 0.3, "Fajr at home takes %d postures" % seen.size())
	await pick("Show the first and the last rak'ah")
	await settle()
	check(gs.prayed == ["fajr"] and gs.steps["short_salah"] and g.sound.calm == 0.0 and g.hud.calm_edge.modulate.a == 0.0 and not p.frozen, "it is written down, and the view goes back")
	# From the second time on it is a scene: it goes by itself, and skipped halfway it counts the same.
	clock.hour = 12.4
	g._guard(g._pray.bind("home_mat", clock.due()))
	var ran := 0.0
	var poses := {}
	while not g.scene.on:
		await process_frame
	while g.scene.on and ran < 70.0:
		await wait(0.4)
		ran += 0.4
		poses[g.hud.banner_tr.text] = true
	await settle()
	check(gs.prayed.has("dhuhr") and poses.size() > 5 and ran > 12.0 and ran < 60.0, "the scene of the prayer goes by itself (%.0f s, %d lines)" % [ran, poses.size()])
	await settle()
	clock.hour = 15.7
	g._guard(g._pray.bind("home_mat", clock.due()))
	while not g.scene.on:
		await process_frame
	await wait(4.0)
	await tap(KEY_E)
	await wait(4.0)
	check(gs.prayed.has("asr") and not g.scene.on and not p.frozen and p.get_viewport().get_camera_3d() == p.spring_arm.get_child(0), "skipped halfway it is prayed all the same, and the view is back")
	await settle()
	# In the masjid behind an imam, as taught the first time. E too early does nothing.
	for k: String in gs.steps.keys():
		if k.begins_with("salah_seen"):
			gs.steps.erase(k)
	clock.hour = 18.4
	g._guard(g._pray.bind("carpet", clock.due()))
	while not g.salah.active:
		await process_frame
	var imam: Skeleton3D = g.Look.skeleton_of(g.people["father"].model)
	var mine: Skeleton3D = g.Look.skeleton_of(p.model)
	var bone: int = imam.find_bone("upper_arm.L")
	if bone < 0:
		bone = imam.find_bone("hips")
	await wait(0.5)
	var line: String = g.hud.banner_tr.text
	await tap(KEY_E)
	check(g.hud.banner_tr.text == line, "nobody moves before the imam")
	await wait(1.6)
	await tap(KEY_E)
	var a0: Quaternion = imam.get_bone_pose_rotation(bone)
	var b0: Quaternion = mine.get_bone_pose_rotation(bone)
	await wait(0.35)
	check(imam.get_bone_pose_rotation(bone).angle_to(a0) > mine.get_bone_pose_rotation(bone).angle_to(b0), "the imam moves first")
	await settle()
	check(gs.prayed.has("maghrib") and gs.prayer_total == 4, "Maghrib is prayed behind him (%s)" % [gs.prayed])
	# The congregation prays by itself too.
	g.crowd.call_to_prayer()
	var crowd: Node3D = g.crowd
	var men: Array = crowd.jamaah.filter(func(n: Node3D) -> bool: return not n.get_meta("female"))
	check(men.size() > 1 and men.filter(func(n: Node3D) -> bool: return n.get_meta("seat") == crowd.carpet() + crowd.IMAM).size() == 1, "one of the men leads")

func mouse(button: int, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = down
	Input.parse_input_event(e)

## A quiet place on the grass with one stranger in front of the player.
func meet(type: String, at: Vector3) -> Node3D:
	var g := current_scene
	var n: Node3D = g.crowd.strangers.filter(func(o: Node3D) -> bool: return o.get_meta("type") == type and not o.has_meta("post") and not o.busy)[0]
	n.visible = true
	n.crossing = null
	n.waiting = null
	n.route = []
	n.global_position = at
	n.settle_down()
	g.player.global_position = at + Vector3(0, 0.1, 1.2)
	g.player.velocity = Vector3.ZERO
	g.player.model.rotation.y = PI
	await wait(0.3)
	return n

const Door := preload("res://scripts/world/door.gd")
const LAWN := Vector3(-60, 0.02, 57)

## Every entry of the wheel, with people it suits and people it does not.
func acts() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	var a: Node = g.actions
	p.global_position = LAWN + Vector3(8, 0.1, 0)
	await wait(0.3)
	await tap(KEY_Q)
	check(a.wheel.visible and p.frozen and a.wheel.slots[0]["off"] != "", "Q opens the wheel, and greeting needs somebody")
	await tap(KEY_7)
	await wait(0.4)
	check(p.anim.current_animation == "wave" and not a.wheel.visible, "7 waves")
	await wait(1.6)
	check(not p.frozen and not g.busy, "and it ends")
	var boy := await meet("boy", LAWN)
	var id: String = a.id_of(boy)
	var deen: float = honor.honor_score
	await tap(KEY_Q)
	await tap(KEY_1)
	await wait(3.0)
	check(honor.honor_score > deen and gs.trust(id) > 0.0 and not boy.busy, "a greeting is written down once")
	deen = honor.honor_score
	await a.perform("greet", boy)
	check(honor.honor_score == deen, "and not twice in a day")
	await a.perform("shake", boy)
	await a.perform("hug", boy)
	check(gs.memory.any(func(m: Dictionary) -> bool: return m["id"] == "act_hug"), "a friend can be hugged")
	check(p.global_position.distance_to(boy.global_position) < 0.7, "and stands close (%.2f m)" % p.global_position.distance_to(boy.global_position))
	var woman := await meet("woman", LAWN + Vector3(-9, 0, 0))
	check(a.close_enough(woman), "a child may take a woman's hand")
	gs.coins = 3
	g._guard(a.perform.bind("give", woman))
	await pick("Give 1 coin")
	await wait(2.0)
	check(gs.coins == 2 and gs.trust(a.id_of(woman)) >= 2.0, "a coin is given")
	var man := await meet("man", LAWN + Vector3(9, 0, 0))
	a.trip(man)
	await wait(0.8)
	check(man.has_meta("down") and p.focus and p.focus.place_id == "fallen", "somebody who tripped can be helped (%s)" % p.focus_prompt)
	await tap(KEY_E)
	var took := 0.0
	while (man.has_meta("down") or man.busy or a.fallen != null or p.frozen) and took < 9.0:
		await wait(0.1)
		took += 0.1
	check(not man.has_meta("down") and not man.busy and a.fallen == null and not p.frozen, "and stands again")
	a.trip(man)
	a.lying = 0.3
	took = 0.0
	while (man.has_meta("down") or man.busy) and took < 9.0:
		await wait(0.1)
		took += 0.1
	check(not man.has_meta("down") and not man.busy, "or gets up alone")
	p.global_position = LAWN + Vector3(4, 0.1, 4)
	await a.perform("sit", null)
	check(not p.seat.is_empty(), "sits on the grass")
	await a.perform("dua", null)
	check(gs.steps["used_today"].has("dua") and not p.seat.is_empty(), "dua can be made sitting")
	p.stand_up()
	p.global_position = Vector3(-14, 0.1, -12)
	await wait(0.2)
	await a.perform("tidy", null)
	check(gs.steps["used_today"].has("tidy"), "the house can be tidied")
	gs.save_game()
	var kept := gs.trust(id) as float
	gs.steps = {}
	check(gs.load_game() and gs.trust(id) == kept, "trust is saved")
	gs.start_exploring("boy")
	reload_current_scene()
	await wait(5.0)
	g = await quiet()
	a = g.actions
	woman = await meet("woman", LAWN)
	await a.perform("shake", woman)
	check(not gs.memory.any(func(m: Dictionary) -> bool: return m["id"] == "act_shake"), "a man greets a woman he does not know without touching")

## Harm always costs, defence never does, and there is always a way out.
func fights() -> void:
	var g := await quiet()
	if gs.explore:
		g.city.mind.always = "off"  # What the others in the street make of it is for the bot "mind".
	var p: CharacterBody3D = g.player
	var f: Node = g.fight
	var a: Node = g.actions
	var man := await meet("man", LAWN)
	var id: String = a.id_of(man)
	var deen: float = honor.honor_score
	var count: int = gs.ledger.size()
	mouse(MOUSE_BUTTON_LEFT, true)
	mouse(MOUSE_BUTTON_LEFT, false)
	await wait(0.5)
	check(honor.honor_score < deen and gs.ledger.size() > count and gs.wrongs(id).size() == 1 and gs.trust(id) < -10.0, "striking without cause costs Deen and trust (%.0f)" % (honor.honor_score - deen))
	check(f.foe == man and not f.began and p.stance == "guard", "and he is angry")
	mouse(MOUSE_BUTTON_RIGHT, true)
	for i in 22:  # Three blows take between 5 and 10 seconds.
		await wait(0.5)
		if f.heat < 3:
			break
	check(f.breath == 5 and f.heat < 3, "blocking stops every blow (breath %d, anger %d)" % [f.breath, f.heat])
	mouse(MOUSE_BUTTON_RIGHT, false)
	deen = honor.honor_score
	while f.foe:
		await wait(0.1)
		if not g.busy and f.foe:
			g._guard(f.calm)
			await wait(2.1)
	check(honor.honor_score == deen and gs.wrongs(id).size() == 1, "calming your own fight earns nothing, and the harm stays")
	await wait(0.8)
	man.route = []
	g._guard(f.sorry.bind(man))
	await pick("Ask to be forgiven")
	await wait(0.3)
	check(gs.wrongs(id).is_empty() and honor.honor_score > deen, "he can forgive it")
	# Children and family.
	var boy := await meet("boy", LAWN + Vector3(9, 0, 0))
	count = gs.ledger.size()
	mouse(MOUSE_BUTTON_LEFT, true)
	mouse(MOUSE_BUTTON_LEFT, false)
	await wait(0.6)
	check(gs.ledger.size() == count and boy.anim.current_animation != "hurt", "a child cannot be hit")
	var elder := await meet("elder", LAWN + Vector3(-9, 0, 0))
	deen = honor.honor_score
	await tap(KEY_X)
	await wait(0.6)
	check(honor.honor_score < deen and f.foe == null, "an old man does not fight back, and pushing him costs")
	await wait(1.5)
	# Protecting somebody.
	for how: String in ["strike", "hold", "words", "walk"]:
		for o: Node3D in g.crowd.strangers:
			if o.global_position.distance_to(LAWN) < 14.0 and not o.has_meta("post"):
				o.busy = false
				o.route = []
				o.global_position = Vector3(-20, 0, 48)
		gs.steps.get("used_today", {}).erase("anger")
		var bad := await meet("worker", LAWN + Vector3(2, 0, 3))
		var weak: Node3D = g.crowd.strangers.filter(func(o: Node3D) -> bool: return o.get_meta("type") == "student" and not o.has_meta("post"))[0]
		f.begin(bad, weak)
		p.global_position = bad.global_position + Vector3(1.0, 0.1, 0.6)
		p.face(bad.global_position)
		await wait(0.4)
		check(p.focus_prompt == "Step in", how + ": you can step in (%s)" % p.focus_prompt)
		deen = honor.honor_score
		count = gs.wrongs(a.id_of(bad)).size()
		match how:
			"strike":
				for i in 16:
					if f.foe == null and f.trouble.is_empty():
						break
					p.face(bad.global_position)
					f._hit("strike")
					await wait(0.8)
				check(bad.has_meta("down"), "he goes down after a few blows")
				check(honor.honor_score >= deen and gs.wrongs(a.id_of(bad)).size() == count, "and it is no sin to protect someone")
				for o: Node3D in g.crowd.everyone():  # Whoever stands nearer would get the blow.
					if o != bad and o.global_position.distance_to(bad.global_position) < 5.0:
						o.global_position += Vector3(0, 0, -12)
				p.global_position = bad.global_position + Vector3(0, 0.1, 1.0)
				p.face(bad.global_position)
				await wait(0.7)
				f._hit("strike")
				await wait(0.5)
				check(gs.wrongs(a.id_of(bad)).size() == count + 1, "but striking someone who is down is")
				a.lying = 0.0
				await wait(2.0)
			"hold":
				while f.foe or not f.trouble.is_empty():
					p.face(bad.global_position)
					await tap(KEY_V)
					await wait(2.4)
				check(honor.honor_score > deen, "holding back is rewarded")
			"words":
				g._guard(f._step_in)
				await pick("Calm them both")
				await wait(2.4)
				await f.calm()
				check(f.trouble.is_empty() and honor.honor_score > deen, "so are calm words")
			"walk":
				g._guard(f._step_in)
				await pick("Step between them")
				await wait(0.3)
				check(f.foe == bad and f.began, "he turns on the player")
				p.global_position += Vector3(12, 0, 0)
				await wait(1.6)
				check(f.foe == null and honor.honor_score > deen, "walking away is always open")
		await wait(0.5)
		check(not weak.busy and not bad.busy and not p.frozen, how + ": everyone goes on with the day")
	# Losing.
	man = await meet("man", LAWN + Vector3(0, 0, -3))
	f._engage(man, true, 3)
	f.breath = 1
	for i in 200:
		await wait(0.1)
		if p.down:
			break
	check(p.down, "without defence the player is knocked down")
	for i in 500:  # Sometimes they hold the player by the collar first, and it takes longer.
		await wait(0.1)
		if not p.down and not p.frozen and f.foe == null:
			break
	check(not p.down and not p.frozen and f.foe == null, "and gets up again")
	# A child can only push.
	gs.new_life({})
	reload_current_scene()
	await wait(5.0)
	g = await quiet()
	p = g.player
	boy = await meet("boy", LAWN)
	mouse(MOUSE_BUTTON_LEFT, true)
	mouse(MOUSE_BUTTON_LEFT, false)
	await wait(0.1)
	check(p.anim.current_animation == "push", "a child pushes instead of striking")
	await wait(0.6)
	check(g.fight.foe == null and gs.wrongs(g.actions.id_of(boy)).size() == 1, "and has to say sorry too")

## Taking hold of people, things swung as weapons, and stealing.
func brawl() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	var h: Node = g.city.harm
	g.city.mind.driver_does = "out"
	var gr: Node = g.city.grapple
	var f: Node = g.fight
	g.city.director.gap = 1e9
	# Take hold with the key, strike, drag and throw.
	var man := await meet("man", LAWN)
	var id: String = g.actions.id_of(man)
	await tap(KEY_G)
	await wait(0.5)
	check(gr.held == man and p.frozen and man.busy, "G takes hold of somebody")
	check(p.anim.current_animation in ["clinch", "choke"] and man.anim.current_animation in ["clinched", "choked"], "both are seen to struggle (%s, %s)" % [p.anim.current_animation, man.anim.current_animation])
	var hp: float = h.health(man)
	gr.how = "front"
	gr.cool = 0.0
	await wait(0.3)
	mouse(MOUSE_BUTTON_LEFT, true)
	await wait(0.1)
	mouse(MOUSE_BUTTON_LEFT, false)
	await wait(0.7)
	check(h.health(man) < hp and gr.held == man, "a blow while holding (%.0f)" % h.health(man))
	var was: Vector3 = p.global_position
	key(KEY_S, true)
	await wait(0.9)
	key(KEY_S, false)
	check(p.global_position.distance_to(was) > 0.4 and gr.held == man and man.global_position.distance_to(p.global_position) < 1.0, "they are dragged along (%.1f m)" % p.global_position.distance_to(was))
	gr.cool = 0.0
	was = man.global_position
	await tap(KEY_G)
	await wait(1.3)
	check(gr.held == null and man.global_position.distance_to(was) > 0.8, "thrown (%.1f m)" % man.global_position.distance_to(was))
	for i in 40:
		await wait(0.2)
		if not man.has_meta("down"):
			break
	check(not man.has_meta("down") and not p.frozen and gs.trust(id) < 0.0, "they get up, and remember it (down %s, frozen %s, trust %.0f, busy %s, dying %s, health %.0f, foe %s)" % [man.has_meta("down"), p.frozen, gs.trust(id), g.busy, man.has_meta("dying"), h.health(man), f.foe])
	f.drop()
	# Around the neck, and let go in time.
	h.list.erase(id)
	man = await meet("worker", LAWN)
	id = g.actions.id_of(man)
	gr.seize(man)
	gr.how = "back"
	await wait(0.4)
	check(p.anim.current_animation == "choke" and man.anim.current_animation == "choked", "an arm around the neck")
	for i in 40:
		gr.grip = 1.0
		g.city.body.stamina = 1.0
		await wait(0.2)
		if h.health(man) < 18.0:
			break
	await wait(0.2)
	check(man.anim.current_animation == "limp" and not man.has_meta("dying"), "they go limp first")
	gr.let_go()
	await wait(0.5)
	check(gr.held == null and man.has_meta("down") and not man.has_meta("dead") and not p.frozen, "let go in time, they live")
	# They break free.
	man = await meet("trader", LAWN + Vector3(7, 0, 0))
	gr.seize(man)
	gr.grip = 0.01
	await wait(0.6)
	check(gr.held == null and not p.frozen, "they can break free")
	# And can take hold of you.
	f._engage(man, true, 3)
	p.global_position = man.global_position + Vector3(0, 0.05, 0.9)
	p.down = false
	await wait(0.1)
	gr.caught_by(man)
	await wait(0.2)
	check(gr.holder == man and p.frozen, "somebody has you by the collar")
	for i in 14:
		await tap(KEY_SPACE)
	await wait(0.2)
	check(gr.holder == null and not p.frozen, "tapping Space breaks free")
	f.drop()
	# Children are out of reach.
	var boy := await meet("boy", LAWN + Vector3(9, 0, 0))
	gr.cool = 0.0
	gr._reach()
	check(gr.held == null, "a child cannot be held")
	check(not g.actions.slots(boy).any(func(s: Dictionary) -> bool: return s["id"] == "steal"), "and nothing is taken from one")
	# Weapons.
	g.city.bag.add("pipe")
	await tap(KEY_B)
	await wait(0.3)
	check(g.city.arms.hand == "pipe" and g.city.arms.shown != null and g.city.arms.shown.visible, "B takes the pipe in hand")
	man = await meet("man", LAWN + Vector3(-7, 0, 0))
	h.list.erase(g.actions.id_of(man))
	hp = h.health(man)
	f.cool = 0.0
	f._hit("strike")
	await wait(0.9)
	check(hp - h.health(man) >= 15.0, "a pipe hurts more than a hand (%.0f)" % (hp - h.health(man)))
	f.drop()
	g.city.arms.put_away()
	g.city.bag.add("bottle")
	g.city.arms.take_up("bottle")
	g.city.arms.used(p.global_position + Vector3(0, 1, 0))
	check(not g.city.bag.has("bottle") and g.city.arms.hand == "", "a bottle breaks")
	# Stealing from people.
	g.city.law.last.clear()
	man = await meet("man", LAWN + Vector3(-12, 0, 0))
	man.shelter(true)
	var deen: float = honor.honor_score
	g._guard(g.city.theft.from.bind(man))
	await pick("Snatch the umbrella")
	await wait(1.2)
	check(g.city.bag.has("umbrella") and man.brolly == null and honor.honor_score < deen, "an umbrella is snatched, and it costs you")
	# They run after you.
	var ch: Node = g.city.pursuit
	for i in 200:
		await process_frame
		if ch.on() and not g.busy:
			break
	check(ch.who == man, "the owner comes after you")
	p.global_position = man.global_position + Vector3(9, 0.1, 0)
	var from: Vector3 = man.global_position
	await wait(0.8)
	check(man.global_position.distance_to(from) > 2.0 and man.anim.current_animation in ["jog", "run"], "running (%.1f m, %s)" % [man.global_position.distance_to(from), man.anim.current_animation])
	await pick("Give it back")
	await wait(0.3)
	check(not ch.on() and not g.city.bag.has("umbrella") and not p.frozen, "caught, and it is given back")
	g.city.bag.add("umbrella")
	ch.begin(man, "umbrella", 12)
	p.global_position = man.global_position + Vector3(6, 0.1, 0)
	ch.grip = 0.0
	g.city.body.stamina = 1.0
	await pick("Break free")
	await wait(0.2)
	p.global_position = man.global_position + Vector3(46, 0.1, 0)  # The stubborn run up to 42 m.
	await calm_down()
	await wait(1.5)
	check(not ch.on() and g.city.bag.has("umbrella"), "or far enough away, and you are gone")
	# A shopkeeper who has to come round the counter.
	var hall: Dictionary = g.world.venues["household"]
	p.global_position = hall["at"] + Vector3(0, 0.05, 0)
	clock.hour = 10.0
	await wait(0.8)
	var keeper: Node3D = g.city.service.keeper()
	check(keeper != null, "there is somebody behind the counter")
	g.city.service.hand_over("pan")
	await wait(1.6)
	check(g.city.service.going and keeper.busy, "the thing is handed over the counter")
	for i in 400:
		await process_frame
		if not g.city.service.going:
			break
	check(not g.city.service.going and not keeper.busy, "and both have their hands free again")
	g.city.bag.add("pan")
	ch.begin(keeper, "pan", 6, "household")
	p.global_position = hall["door"] + Vector3(0, 0.1, 0)
	from = keeper.global_position
	await wait(2.5)
	check(keeper.global_position.distance_to(from) > 1.5, "the keeper gets round the counter (%.1f m, %.1f m to go)" % [keeper.global_position.distance_to(from), keeper.global_position.distance_to(p.global_position)])
	ch.wind = 0.0
	p.global_position = LAWN
	await calm_down()
	await wait(2.2)
	check(not keeper.busy and keeper.global_position.distance_to(from) < 0.3, "and is back at work later (%.1f m)" % keeper.global_position.distance_to(from))
	clock.hour = 6.9
	await calm_down()
	f.drop()
	# A car at the kerb.
	var th: Node = g.city.theft
	var w: Dictionary = g.world.parked_cars[0]
	p.global_position = th.door(w) + w["node"].global_basis.x * 0.6 + Vector3(0, 0.1, 0)
	await wait(0.6)
	check(p.focus_prompt.begins_with("Break into"), "a parked car offers itself (%s)" % p.focus_prompt)
	var fleet: int = g.rides.fleet.size()
	th.near = {"parked": w, "node": w["node"], "kind": w["kind"]}
	g.wires.auto = 1.0
	var stood: Vector3 = w["node"].global_position
	await g._guard(th.take_vehicle)
	await wait(0.5)
	check(g.rides.car.global_position.distance_to(stood) < 0.004, "the vehicle does not hop when somebody gets in (%.3f m)" % g.rides.car.global_position.distance_to(stood))
	check(g.rides.car.state.get("pane", "") != "" and not g.rides.Panels.panes_whole(g.rides.Panels.model(g.rides.car)), "its window is broken")
	check(g.rides.mode == "drive" and g.rides.fleet.size() == fleet + 1 and not w["node"].visible and g.rides.car.state["stolen"], "it is driven away")
	key(KEY_W, true)
	await wait(1.5)
	key(KEY_W, false)
	check(g.rides.car.speed > 1.0, "and it moves")
	g.rides.car.speed = 0.0
	g.rides._stop_driving()
	await wait(0.4)
	# A car with somebody in it.
	var c: Dictionary = {}
	for k: Dictionary in g.world.traffic.cars:
		if k["kind"] == "car":
			c = k
			break
	var many: int = g.world.traffic.cars.size()
	c["dwell"] = 20.0
	c["v"] = 0.0
	p.global_position = th.door({"node": c["node"]}) + c["node"].global_basis.x * 0.5 + Vector3(0, 0.1, 0)
	await wait(0.4)
	c["v"] = 0.0
	th.near = {"car": c, "node": c["node"], "kind": "car"}
	var shut_early := [0, 0]
	var watch := func() -> void:  # Nobody passes through a closed door.
		var v: Node3D = g.rides.car
		if g.rides.stepping and is_instance_valid(v) and p.anim.current_animation == "car_in":
			var leaf: Node3D = g.rides.Panels.part(g.rides.Panels.model(v), "door_fl")
			shut_early[0] += 1
			if leaf and leaf.transform.basis.get_rotation_quaternion().angle_to((leaf.get_meta("rest") as Transform3D).basis.get_rotation_quaternion()) < 0.7:
				shut_early[1] += 1
	physics_frame.connect(watch)
	g.city.law.last.clear()
	g.city.nerve.always = "call"
	g.city.mind.always = "call"
	await g._guard(th.take_vehicle)
	physics_frame.disconnect(watch)
	check(shut_early[0] > 20 and shut_early[1] == 0, "the door stays open until one sits inside (shut in %d of %d moments)" % [shut_early[1], shut_early[0]])
	await wait(0.5)
	check(g.rides.mode == "drive" and not c in g.world.traffic.cars and g.world.traffic.cars.size() >= many - 1, "the driver is dragged out")
	for i in 300:  # Not at once: the driver gets up, goes to the pavement and makes the call.
		g.rides.car.speed = 0.0
		if g.city.law.heat() >= 5.0:
			break
		await wait(0.1)
	check(g.city.law.heat() >= 5.0, "and the police hear of it (%.0f)" % g.city.law.heat())
	g.rides.car.speed = 0.0
	g.rides._stop_driving()
	await calm_down()
	th.morning()
	check(w["node"].visible, "the next morning the street is as it was")
	# From a shelf.
	seed(3)
	var got := 0
	for i in 200:
		got += 1 if randf() < th.chance("bread", "shop") else 0
	check(got > 90 and got < 195 and th.chance("toolbox", "household") < th.chance("bread", "shop"), "dear things are harder to slip away (%d of 200)" % got)

## Picking up, carrying, setting down and throwing loose things.
## Goods: they stand in shops, on stalls and by the road, fall, roll, are dented, break, are eaten, thrown and put into the bag.
## Umbrellas and walking sticks: out of the hand after a blow, by their own weight, and into the bag or back to their owner.
func belongings() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	var bl: Node = g.city.belongings
	g.city.director.gap = 1e9
	var old: Node3D
	var wet: Node3D
	for n: Node3D in g.crowd.strangers:
		if g.actions.is_child(n) or n.has_meta("post"):
			continue
		if old == null and n.model.get_meta("kind") == "elder" and g.actions.Look.skeleton_of(n.model).has_node("Stick"):
			old = n
		elif wet == null and n.get_index() % 5 in [2, 3] and not n in g.crowd.jamaah and n.model.get_meta("kind") != "elder":
			wet = n
	check(old != null and wet != null, "an elder with a stick and somebody else")
	p.global_position = LAWN + Vector3(0, 0.1, 5)
	for n: Node3D in [old, wet]:
		n.visible = true
		n.set_meta("scene", true)
		n.route = []
		n.global_position = LAWN + Vector3(-1.5 if n == old else 1.5, 0, 0)
		n.settle_down("")
	g.weather.set_to("rain", true)
	for i in 50:
		await wait(0.1)
		if wet.brolly and wet.brolly.visible:
			break
	await wait(1.4)  # Taken up, opened, lifted.
	check(wet.brolly != null, "an umbrella in the rain (%.2f, busy %s, jamaah %s, %s, route %d, indoors %s)" % [g.crowd.rain, wet.busy, wet in g.crowd.jamaah, wet.get_meta_list(), wet.route.size(), g.world.is_indoors(wet.global_position)])
	var seen := {}  # Only right after the hand has been laid round the shaft: outside of that the bones show the plain movement.
	var bones: Skeleton3D = g.actions.Look.skeleton_of(wet.model)
	bones.skeleton_updated.connect(func() -> void: seen["hand"] = (bones.global_transform * bones.get_bone_global_pose(bones.find_bone("fingers1.R"))).origin)
	await wait(0.1)
	var hand: Vector3 = seen.get("hand", Vector3.ZERO)
	check(hand.distance_to(wet.brolly.global_position) < 0.09, "the hand holds the shaft (%.2f m)" % hand.distance_to(wet.brolly.global_position))
	check(wet.brolly.visible, "the umbrella is open")
	var high: float = (wet.brolly.global_transform * Vector3(0, 0.75, 0)).y - wet.global_position.y
	check(high > wet.tall * 0.98, "its rim is above the head (%.2f of %.2f)" % [high, wet.tall])
	g.actions.knock_down(wet, 60.0, Vector3(0, 1.0, -2.5), "chest", Vector3(0, 0, -2.0))
	g.city.impact.struck(old, Vector3(0, 0, -1), 2.5, 1.0, null)
	await wait(0.2)
	check(bl.fallen.size() == 2, "both let go (%d)" % bl.fallen.size())
	check(not wet.brolly.visible and not g.actions.Look.skeleton_of(old.model).get_node("Stick").visible, "the hands are empty")
	var lie: Array = bl.fallen.map(func(f: Array) -> RigidBody3D: return f[0])
	await wait(1.8)
	for b: RigidBody3D in lie:
		var low: float = (b.global_transform * Vector3(0, 0.4, 0)).y - LAWN.y  # Its middle: an umbrella may lie on its cloth, crook in the air.
		check(is_instance_valid(b) and low > -0.05 and low < 0.75 and b.linear_velocity.length() < 1.5, "%s lies on the ground (%.2f m, %.1f m/s)" % [b.get_meta("item"), low, b.linear_velocity.length()])
	var had: int = g.city.bag.count("umbrella")
	var brolly: RigidBody3D = lie.filter(func(b: RigidBody3D) -> bool: return b.get_meta("item") == "umbrella")[0]
	p.global_position = brolly.global_position + Vector3(0, 0.3, 0.9)
	await wait(0.6)
	check(g.city.lift.near == brolly, "the player can reach it")
	await g.city.lift.use()
	check(g.city.bag.count("umbrella") == had + 1 and g.city.arms.hand == "umbrella", "it is in the hand")
	await wait(0.3)
	check(p.holds_brolly(), "it was picked up open and stays open, without rain")
	await one_hand(g, old, brolly)
	for i in 80:  # The owner of the stick gets up beside it.
		if not old.has_meta("down"):
			break
		await wait(0.1)
	await wait(1.4)
	check(g.actions.Look.skeleton_of(old.model).get_node("Stick").visible and bl.fallen.is_empty(), "the elder takes the stick back (%s, %s)" % [bl.fallen, old.get_meta_list()])
	# Taken from the elder, there is no second one, whatever the elder does next.
	g.city.arms.put_away()
	var sticks: int = g.city.bag.count("stick")
	old.set_meta("down", true)
	bl.had[old] = true
	bl.let_go(old)
	var fell: RigidBody3D = bl.fallen[-1][0]
	await wait(1.0)
	p.global_position = fell.global_position + Vector3(0, 0.3, 0.8)
	await wait(0.6)
	await g.city.lift.use()
	old.remove_meta("down")
	await wait(1.5)
	g.actions.Look.show_stick(old.model, true)  # As after a prayer.
	check(g.city.bag.count("stick") == sticks + 1 and g.city.arms.hand == "stick" and not g.actions.Look.skeleton_of(old.model).get_node("Stick").visible, "one and the same stick: in your hand, not in the elder's (%d of %d, %s, %s)" % [g.city.bag.count("stick"), sticks + 1, g.city.arms.hand, bl.fallen])
	g.city.arms.put_away()
	g.actions.lying = 0.05
	await wait(3.0)
	check(not wet.brolly.visible, "who lost the umbrella walks in the rain")
	# Two states, one key.
	var arms: Node = g.city.arms
	p.global_position = LAWN + Vector3(0, 0.1, 6)
	g.city.bag.add("umbrella")
	if arms.hand != "umbrella":
		arms.take_up("umbrella")
	await wait(0.3)
	if not p.holds_brolly():
		arms.handle()
	await wait(0.4)
	arms.handle()
	await wait(0.2)
	check(not p.holds_brolly() and arms.shown.visible, "one key closes it, and it is a stick to strike with")
	arms.handle()
	await wait(0.4)
	check(p.holds_brolly() and arms.may_open(), "and opens it again")
	# From hanging to over the head and back: the hand never lets go, and it may turn back at any moment.
	var sk_: Skeleton3D = g.actions.Look.skeleton_of(p.model)
	var off := {"worst": 0.0}  # How far the shaft is from the middle of the fist, right after the arm has been led.
	var look_ := func() -> void:
		var fist: Vector3 = (sk_.global_transform * sk_.get_bone_global_pose(sk_.find_bone("hand.R")).origin).lerp(sk_.global_transform * sk_.get_bone_global_pose(sk_.find_bone("fingers1.R")).origin, 0.6)
		var shaft: Transform3D = p.brolly.global_transform
		off["worst"] = maxf(off["worst"], Geometry3D.get_closest_point_to_segment(fist, shaft * Vector3(0, -0.12, 0), shaft * Vector3(0, 0.2, 0)).distance_to(fist))
	sk_.skeleton_updated.connect(look_)
	key(KEY_W, true)
	for turn in [26, 14, 40, 70, 20, 70]:
		arms.handle()
		for i in turn:
			await process_frame
	sk_.skeleton_updated.disconnect(look_)
	var worst: float = off["worst"]
	key(KEY_W, false)
	check(worst < 0.09, "the umbrella stays in the hand, walking, opened, shut and turned back halfway (%.1f cm)" % (worst * 100.0))
	check(sk_.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n.has_method("set_open")).size() == 1, "and there is only one")
	if not p.holds_brolly():
		arms.handle()
	await wait(1.2)
	check(p.brolly.go >= 1.0 and (p.brolly.global_transform * Vector3(0, 0.9, 0)).y > p.global_position.y + p.tall, "over the head at last")
	g.city.arms.ready()
	check(not p.holds_brolly(), "a blow closes it")
	await wait(1.9)
	check(p.holds_brolly(), "afterwards it is open again")

	await kept_in_hand()


## One thing in the hand: nothing else is picked up, it strikes, B puts it into the bag, T throws it, and it is still the same thing.

func one_hand(g: Node3D, by: Node3D, _was: Variant) -> void:
	var p: CharacterBody3D = g.player
	var a: Node = g.city.arms
	var l: Node = g.city.lift
	var stick: RigidBody3D = g.city.belongings.fallen.filter(func(f: Array) -> bool: return f[2] == "stick")[0][0]
	var back := p.global_position
	var lay := stick.global_transform
	p.global_position = stick.global_position + Vector3(0, 0.3, 0.8)
	await wait(0.5)
	check(p.focus_prompt.begins_with("Your hand is full"), "the stick is not offered while the hand is full (%s)" % p.focus_prompt)
	await l.use()
	check(is_instance_valid(stick) and g.city.belongings.fallen.any(func(f: Array) -> bool: return f[0] == stick) and a.hand == "umbrella", "and it stays where it is")
	p.global_position = back
	await wait(0.1)
	stick.global_transform = lay  # The feet may have kicked it, and its owner takes it only from close by.
	stick.linear_velocity = Vector3.ZERO
	var ran: bool = root.get_node("PrayerClock").running
	root.get_node("PrayerClock").running = true
	await wait(0.6)
	check(p.holds_brolly(), "the umbrella is open in the rain")
	await tap(KEY_B)
	await wait(0.4)
	check(a.hand == "" and not p.holds_brolly() and g.city.bag.has("umbrella"), "B puts it into the bag, and it stays there")
	await tap(KEY_B)
	await wait(0.4)
	check(a.hand == "umbrella" and p.holds_brolly(), "B takes it out again")
	g.fight.cool = 0.0
	mouse(MOUSE_BUTTON_LEFT, true)
	await wait(0.2)
	mouse(MOUSE_BUTTON_LEFT, false)
	check(p.anim.current_animation.begins_with("swing") and not p.holds_brolly() and a.shown.visible, "left mouse strikes with it, shut (%s)" % p.anim.current_animation)
	await wait(2.2)
	var many: int = g.city.bag.count("umbrella")
	p.model.rotation.y = 0.0
	await tap(KEY_T)
	await wait(0.6)
	var mine: Array = g.city.belongings.fallen.filter(func(f: Array) -> bool: return f[1] == null)
	check(a.hand == "" and g.city.bag.count("umbrella") == many - 1 and mine.size() == 1, "T throws it")
	var b: RigidBody3D = mine[0][0]
	await wait(2.2)
	check(b.linear_velocity.length() < 0.3, "and stays where it fell, in the wind too (%.2f m/s)" % b.linear_velocity.length())
	check(b.global_position.distance_to(p.global_position) > 2.0 and b.global_position.y < LAWN.y + 0.7 and b.global_position.y > LAWN.y - 0.1, "it flies and lies on the ground (%.1f m)" % b.global_position.distance_to(p.global_position))
	p.global_position = b.to_global(b.center_of_mass) + Vector3(0, 0.3, 0.8)
	await wait(0.5)
	check(p.focus_prompt.begins_with("Pick up"), "and offers itself again (%s; %.1f m, %.1f m/s, foe %s, busy %s, %s)" % [p.focus_prompt, b.global_position.distance_to(p.global_position), b.linear_velocity.length(), g.fight.foe, g.busy, a.hand])
	await l.use()
	check(a.hand == "umbrella" and g.city.bag.count("umbrella") == many, "back in the hand (%s, %d of %d, near %s %s, fallen %s, busy %s)" % [a.hand, g.city.bag.count("umbrella"), many, l.near, l.near.get_meta_list() if l.near else [], g.city.belongings.fallen, g.busy])
	root.get_node("PrayerClock").running = ran

## The fronts of the shops: every one is walked through in both directions, and some are tried at closing time, at night and with a broken pane.
func _walk_on(p: CharacterBody3D, d: Node3D, yaw: float, seconds: float, until: Callable, run := false) -> bool:
	p.yaw = yaw
	Input.action_press("move_forward")
	if run:
		Input.action_press("run")
	var left := seconds
	while left > 0.0 and not until.call():
		await wait(0.05)
		var l := d.to_local(p.global_position)  # Whoever walks looks where the door is.
		var on := -1.0 if absf(angle_difference(yaw, d.global_rotation.y)) < 1.0 else 1.0
		p.yaw = yaw if l.z * on > 0.3 else atan2(-(d.to_global(Vector3(0, 0, l.z + on * 0.6)) - p.global_position).x, -(d.to_global(Vector3(0, 0, l.z + on * 0.6)) - p.global_position).z)
		left -= 0.05
	Input.action_release("move_forward")
	Input.action_release("run")
	return until.call()

func shops(plan: String) -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	g.city.director.gap = 1e9
	var w: Node3D = g.world
	var closing: Node = g.city.closing
	var ids: Array = w.shop_doors.keys()
	check(ids.size() > 40, "shops: %d fronts stand" % ids.size())
	var bad := []
	for id: String in ids if plan == "shops" else []:
		var d: Node3D = w.shop_doors[id]
		clock.hour = 12.0
		await wait(0.1)
		var out: Vector3 = d.to_global(Vector3(0, 0.1, 1.9))
		var yaw := d.global_rotation.y
		p.global_position = out
		p.velocity = Vector3.ZERO
		await wait(0.35)
		if d.leaves.size() > 0 and d.side != 0.0:
			bad.append(id + " open before anybody comes")
		if not await _walk_on(p, d, yaw, 3.5, func() -> bool: return d.to_local(p.global_position).z < -0.8, ids.find(id) % 3 == 2):
			bad.append("%s in: %s, leaf %s" % [id, d.to_local(p.global_position).snapped(Vector3.ONE * 0.01), d.leaves.map(func(l: Node3D) -> float: return snappedf(l.rotation.y, 0.01))])
			continue
		if not await _walk_on(p, d, yaw + PI, 3.5, func() -> bool: return d.to_local(p.global_position).z > 1.0):
			bad.append("%s out: %s" % [id, d.to_local(p.global_position).snapped(Vector3.ONE * 0.01)])
	check(bad.is_empty(), "shops: one walks in and out of every one %s" % [bad])
	if plan == "shops":
		return
	for id: String in ["cafe", "phones", "library", "garage", "bakery"]:
		var d: Node3D = w.shop_doors[id]
		var yaw := d.global_rotation.y
		var shut := float(d.hours[1])
		clock.hour = shut - 0.2
		p.global_position = d.to_global(Vector3(0, 0.1, -1.6))
		await wait(1.0)
		check(d.state == 1, "%s: closing is announced a quarter of an hour before (%d)" % [id, d.state])
		clock.hour = shut + 0.02
		await wait(1.0)
		check(d.state == 1 and d.drop == 0.0, "%s: not locked while a guest is inside (%d)" % [id, d.state])
		check(await _walk_on(p, d, yaw + PI, 4.0, func() -> bool: return d.to_local(p.global_position).z > 1.7), "%s: the guest gets out (%s, frozen %s, busy %s, leaf %s, drop %s)" % [id, d.to_local(p.global_position), p.frozen, g.busy, d.side, d.drop])
		await wait(6.0)
		check(d.state == 2 and d.side == 0.0 and (d.steel == null or d.drop == 1.0), "%s: then it is locked (%d, shutter %.2f)" % [id, d.state, d.drop])
		check(not await _walk_on(p, d, yaw, 1.6, func() -> bool: return d.to_local(p.global_position).z < 0.0), "%s: nobody walks through the locked door" % id)
		check("closed" in d.prompt(), "%s: it says when it opens (%s)" % [id, d.prompt()])
		p.global_position = d.to_global(Vector3(0, 0.1, -1.6))
		await wait(0.6)
		check(await _walk_on(p, d, yaw + PI, 7.0, func() -> bool: return d.to_local(p.global_position).z > 1.0), "%s: whoever is locked in gets out (%s)" % [id, d.to_local(p.global_position)])
		await wait(2.0)
	var cafe: Node3D = w.shop_doors["cafe"]
	clock.hour = 23.5
	p.global_position = cafe.to_global(Vector3(0, 0.1, 1.2))
	await wait(1.0)
	g.city.breakage._break(cafe.glass[0], w.frails[cafe.glass[0]], g.city.breakage.hurt.get_or_add(cafe.glass[0], {"broken": false, "taken": 0.0, "at": g.city.breakage.time, "pieces": [], "stand": null}), Vector3.FORWARD, 2.0, cafe.global_position + Vector3(0, 1.3, 0))
	await wait(0.5)
	check(cafe.gap() and "Reach" in cafe.prompt(), "cafe: a hand gets in through the broken pane (%s)" % cafe.prompt())
	cafe.use()
	await wait(0.6)
	check(cafe.state == 3, "cafe: and turns the lock")
	check(await _walk_on(p, cafe, cafe.global_rotation.y, 3.0, func() -> bool: return cafe.to_local(p.global_position).z < -0.8), "cafe: the way is open")
	clock.hour = 10.0
	await wait(1.0)
	check(cafe.state == 0, "cafe: open again the next morning (%d)" % cafe.state)

## Doors on hinges: of the wardrobe, the fridge and the rooms. They push who stands in their way, stop where nobody can give way,
## stay solid when open, and keep what is behind them out of reach while shut.
func hinges() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	g.city.director.gap = 1e9
	var space: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	for id: String in ["wardrobe", "fridge"]:
		var prop: Node3D = g.world.props[id]
		var leaf: Node3D = prop.leaves[0]
		check(prop.inside.size() > 0 and prop.inside.all(func(n: Node3D) -> bool: return not n.is_visible_in_tree()), "%s: shut, nothing in it can be seen or reached" % id)
		var front: Vector3 = leaf.global_position + Vector3(-signf(leaf.wide) * 0.3, 0.05, 0.42)  # Right before the door, where it swings.
		p.global_position = front
		await wait(0.3)
		var was := p.global_position
		for l: Node3D in prop.leaves:
			l.swing(1.0)
		await wait(3.4)
		for l: Node3D in prop.leaves:
			check(l.rotation.y / l.wide > 0.97, "%s: the door opens all the way past the player (%.2f of %.2f)" % [id, l.rotation.y, l.wide])
		check(p.global_position.distance_to(was) > 0.1 and p.global_position.distance_to(was) < 1.6 and p.global_position.y < was.y + 0.15, "%s: and pushes the player aside (%.2f m)" % [id, p.global_position.distance_to(was)])
		check(not _stuck(p), "%s: the player does not stand in the door" % id)
		var middle: Vector3 = leaf.global_transform * Vector3(-signf(leaf.wide) * 0.4, 1.0, 0.0)
		var across := leaf.global_basis.z * 0.5
		var past: Array[RID] = [p.get_rid()]
		var solid := false
		var other := ""
		for i in 6:  # The cupboard next to it may stand in the way of the ray.
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(middle + across, middle - across, 0xffffffff, past))
			if hit.is_empty():
				break
			solid = solid or leaf.is_ancestor_of(hit["collider"])
			other += "%s " % hit["collider"].get_path().get_concatenated_names().right(40)
			past.append(hit["rid"])
		check(solid, "%s: the open door is solid (%s)" % [id, other])
		var through := ""  # From the hinge to beyond the edge of the open door: no wall and nothing else may be there.
		for l: Node3D in prop.leaves:
			var own: Array[RID] = [p.get_rid()]
			for c: CollisionObject3D in l.find_children("*", "CollisionObject3D", true, false):
				own.append(c.get_rid())
			for high: float in [0.4, 1.0, 1.7]:
				var out := Vector3(-signf(l.wide), 0, 0)
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(l.to_global(out * 0.12 + Vector3(0, high, 0)), l.to_global(out * 0.76 + Vector3(0, high, 0)), 1, own))
				if not hit.is_empty():
					through = "%s at %.1f m" % [hit["collider"].get_path().get_concatenated_names().right(40), high]
		check(through == "", "%s: no open door stands in a wall %s" % [id, through])
		p.global_position = leaf.global_position + Vector3(0, 0.05, 2.0)
		for l: Node3D in prop.leaves:
			l.swing(0.0)
		await wait(2.5)
		check(prop.leaves.all(func(l: Node3D) -> bool: return absf(l.rotation.y) < 0.02), "%s: it shuts again" % id)
	# A door of a room, with a loose body against it, then with one that cannot give way.
	var doors: Array = g.world.find_children("*", "Area3D", true, false).filter(func(n: Node) -> bool: return n is Door and not n.automatic and n.leaves.size() == 1 and n.locked() == "" and n.is_visible_in_tree())
	check(doors.size() > 0, "there are doors of rooms (%d)" % doors.size())
	var d: Node3D = doors[0]
	if d.is_open:
		d.toggle()
		await wait(2.5)
	for heavy: bool in [false, true]:
		p.global_position = d.to_global(Vector3(0, 0.05, 1.6))
		await wait(0.2)
		var box := RigidBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.35, 0.5, 0.35)
		cs.shape = shape
		box.add_child(cs)
		box.mass = 400.0 if heavy else 4.0
		g.add_child(box)
		var arm: Node3D = d.leaves[0]
		box.global_position = d.to_global(Vector3(d.width * 0.1, 0.3, -0.45))  # It opens away from the player.
		await wait(0.6)
		var stood := box.global_position
		d.toggle()
		await wait(3.5)
		var far: float = absf(arm.rotation.y)
		if heavy:
			check(far < deg_to_rad(90.0) and box.global_position.distance_to(stood) < 0.1, "a door stops at what cannot be moved (%.0f degrees)" % rad_to_deg(far))
		else:
			check(far > deg_to_rad(94.0) and box.global_position.distance_to(stood) > 0.1, "a door pushes a light box away (%.0f degrees, %.2f m)" % [rad_to_deg(far), box.global_position.distance_to(stood)])
		box.queue_free()
		await wait(0.1)
		d.toggle()
		await wait(3.0)
		check(absf(arm.rotation.y) < 0.02, "and shuts (%.2f)" % arm.rotation.y)

func _stuck(p: CharacterBody3D) -> bool:
	var hit := p.move_and_collide(Vector3.ZERO, true, 0.0)
	return hit != null and hit.get_depth() > 0.03

## Stretched cloth carries whoever lands on it, and torn cloth falls, lies still above the ground and stays.
func canvas() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	var b: Node = g.city.breakage
	var Canvas: GDScript = load("res://scripts/world/canvas.gd")
	g.city.director.gap = 1e9
	load("res://scripts/options.gd").flags["mortal"] = false
	for n: Node3D in g.crowd.strangers:
		n.busy = true
		n.global_position = Vector3(0, -20, 0)
	var stalls := []
	for i in g.world.frails.size():
		if g.world.frails[i].get("kind", "") == "stall":
			stalls.append(i)
	var spots := []  # [what, its place, where one lands, lowest and highest place for the feet].
	for i: int in stalls.slice(0, 2):
		spots.append(["stall %d" % i, g.world.frails[i]["node"].global_transform, Vector3(0.3, 3.4, 0.1), 2.30, 2.46])
	var fronts: GDScript = load("res://scripts/world/districts.gd")
	for wide: float in [6.4, 9.0]:  # Shop fronts of two widths, put up here: those of the island only stand while one is near.
		var front := Node3D.new()
		g.world.add_child(front)
		front.global_position = LAWN + Vector3(wide * 2.0 - 12.0, 0.0, -6.0)
		fronts._awning(front, wide, Color("b5552e"))
		for a: Node in front.find_children("*", "Area3D", true, false):
			if a.get_script() == Canvas:
				spots.append(["awning %.1f m wide" % wide, a.global_transform, Vector3(0.7, 3.7, 0.65), 2.60, 2.78])
	check(spots.size() == 4, "stalls and awnings to land on (%d)" % spots.size())
	for s: Array in spots:
		var at: Transform3D = s[1]
		p.global_position = at * (s[2] as Vector3)
		p.velocity = Vector3.ZERO
		await wait(1.2)
		var foot: Vector3 = at.affine_inverse() * p.global_position
		check(p.is_on_floor() and foot.y > s[3] and foot.y < s[4], "%s: carries the player (feet at %.2f m)" % [s[0], foot.y])
		check(Canvas._loads.size() == 1, "%s: sags below the feet" % s[0])
		await wait(0.8)
		check((at.affine_inverse() * p.global_position).distance_to(foot) < 0.03, "%s: one stands still on it" % s[0])
		p.global_position = at * Vector3(0, 0.1, 2.2)
		await wait(0.3)
		check(Canvas._loads.is_empty(), "%s: springs back" % s[0])
	var hold: Transform3D = g.world.frails[stalls[0]]["node"].global_transform
	var ball := RigidBody3D.new()
	var round_ := CollisionShape3D.new()
	round_.shape = SphereShape3D.new()
	(round_.shape as SphereShape3D).radius = 0.12
	ball.add_child(round_)
	g.world.add_child(ball)
	ball.global_position = hold * Vector3(0.0, 1.5, 0.35)
	ball.linear_velocity = Vector3(0, 6, 0)
	await wait(0.35)
	check((hold.affine_inverse() * ball.global_position).y < 2.4, "what flies up below the roof does not go through it")
	ball.global_position = hold * Vector3(-0.5, 4.5, -0.2)
	ball.linear_velocity = Vector3(0, -12, 0)
	await wait(0.4)
	check((hold.affine_inverse() * ball.global_position).y > 2.2, "what falls on the roof does not go through it")
	ball.queue_free()
	for i: int in stalls.slice(0, 4):
		var f: Dictionary = g.world.frails[i]
		b._break(i, f, b.hurt.get_or_add(i, {"broken": false, "taken": 0.0, "at": b.time, "pieces": [], "stand": null}), f["node"].global_basis.x, 14.0, f["node"].global_transform * Vector3(-1.6, 0.6, 0))
	await wait(1.0)
	var many: int = b.cloths.size()
	check(many >= 3, "the cloth of four stalls comes down (%d; of more at once the rest comes down stiff)" % many)
	for k in 60:
		await wait(0.25)
		if b.cloths.all(func(c: Node3D) -> bool: return c.lies()):
			break
	check(b.cloths.size() == many and b.cloths.all(func(c: Variant) -> bool: return is_instance_valid(c) and c.lies()), "all of it lies still and is still there")
	var before: Array = b.cloths.map(func(c: Node3D) -> PackedVector3Array: return c.points())
	await wait(1.0)
	for k in b.cloths.size():
		var now: PackedVector3Array = b.cloths[k].points()
		var low := 1e9
		var high := -1e9
		for q in now:
			low = minf(low, q.y)
			high = maxf(high, q.y)
		check(now == before[k] and low > -0.02 and high < 2.0, "cloth %d: does not tremble, lies on the ground (%.3f to %.2f m)" % [k, low, high])
	p.global_position = hold * Vector3(0.3, 3.4, 0.1)
	await wait(1.2)
	check((hold.affine_inverse() * p.global_position).y < 2.0, "the roof of a broken stall carries nobody")
	p.global_position = hold * Vector3(0, 0.1, 5)
	await wait(0.1)
	check(b.mend(stalls[0]), "the stall is mended")
	p.global_position = hold * Vector3(0.3, 3.4, 0.1)
	await wait(1.2)
	check(absf((hold.affine_inverse() * p.global_position).y - 2.37) < 0.1, "and its roof carries again")

## Something solid carries it: it does not float.
func lies_on(r: RigidBody3D) -> bool:
	for c: CollisionShape3D in r.find_children("*", "CollisionShape3D", false, false):
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = c.shape
		q.transform = c.global_transform.translated(Vector3(0, -0.05, 0))
		q.exclude = [r.get_rid()]
		if not r.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			return true
	return false

## Goods from everywhere are knocked off their places. Each has to come to rest on what is solid below, and to stay there.
func resting() -> void:
	var g := await quiet()
	var st: Node = g.city.stock
	st.set_physics_process(false)  # Nothing is tidied away in between.
	g.city.director.gap = 1e9
	var all := get_nodes_in_group("stock")
	seed(7)
	all.shuffle()
	var space: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	var sunk := {}
	var gone := {}
	var lost := {}
	var tried := 0
	var each := []
	for n: Node3D in all:
		for i in n.get_meta("stock")["places"].size():
			each.append([n, i])
	each.shuffle()
	print("  %d rows, %d goods" % [all.size(), each.size()])
	for wave in 8:
		var list := []
		for e: Array in each.slice(wave * 130, wave * 130 + 130):
			var n: Node3D = e[0]
			var i: int = e[1]
			var s: Dictionary = n.get_meta("stock")
			var at: Vector3 = (n.global_transform * (s["places"][i] as Transform3D)).origin
			var way := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
			for b: RigidBody3D in st.wake(n, i):
				b.linear_velocity = way * (randf_range(0.8, 3.0) if wave % 2 == 0 else 9.0) + Vector3(0, 0.4 if wave % 2 == 0 else -4.0, 0)
				list.append([b, s["id"], at, s["shop"]])
				tried += 1
		await wait(4.0)
		for l: Array in list:
			var b: Variant = l[0]
			var say := "%s in '%s' at %s" % [l[1], l[3], (l[2] as Vector3).snapped(Vector3.ONE * 0.1)]
			if not is_instance_valid(b):
				gone[l[1]] = gone.get(l[1], 0) + 1
				continue
			var here: Vector3 = b.global_position
			if here.distance_to(b.start.origin) < 0.001 and here.y > 0.05 and not b.sleeping:
				lost[say] = "back at its start"
			var q := PhysicsRayQueryParameters3D.create(here, here + Vector3(0, -b.tall - 0.6, 0), 1, [b.get_rid()])
			q.hit_from_inside = true
			var hit := space.intersect_ray(q)
			var up := PhysicsRayQueryParameters3D.create(l[2] + Vector3(0, 0.1, 0), l[2] + Vector3(0, -6, 0), 1, [b.get_rid()])
			var floor_ := space.intersect_ray(up)
			if hit.is_empty() and b.linear_velocity.length() > 1.5 or here.y < -0.4 and (floor_.is_empty() or floor_["position"].y > here.y + 0.3):
				sunk[say] = "%s v %.1f, floor %s" % [here.snapped(Vector3.ONE * 0.1), b.linear_velocity.length(), floor_.get("position", "none")]
		for l: Array in list:
			if is_instance_valid(l[0]):
				st._drop(l[0])
		await wait(0.1)
	print("  broken or gone: ", gone)
	for k: String in lost:
		print("  LOST ", k, " ", lost[k])
	for k: String in sunk:
		print("  SUNK ", k, " ", sunk[k])
	print("  held above the ground by the guard: ", g.city.footing.saved)
	check(sunk.is_empty(), "none of %d goods goes through the floor (%d)" % [tried, sunk.size()])
	check(lost.is_empty(), "none jumps back (%d)" % lost.size())

func stocks() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	var st: Node = g.city.stock
	var l: Node = g.city.lift
	g.city.director.gap = 1e9
	var all := get_nodes_in_group("stock")
	var many := 0
	var ids := {}
	var free := 0
	for n: Node in all:
		many += n.get_meta("stock")["places"].size()
		ids[n.get_meta("stock")["id"]] = true
		free += 1 if n.get_meta("stock")["shop"] == "" else 0
	check(many > 3000 and ids.size() > 120, "%d goods of %d sorts are set out" % [many, ids.size()])
	check(free > 25, "%d things stand on tables, benches and by the road" % free)
	var lay := func(id: String, off: Vector3) -> MultiMeshInstance3D:
		g.world.Kit.shop = ""
		var n: MultiMeshInstance3D = load("res://scripts/world/interiors.gd").single(g.world, id, Transform3D(Basis(), LAWN + off))
		st.look = -1.0
		return n
	p.global_position = LAWN + Vector3(0, 0.1, 6)
	await wait(0.6)
	# Weight and rolling.
	var a: MultiMeshInstance3D = lay.call("apple", Vector3(0, 1.0, 0))
	await wait(0.1)
	var three: Array = st.wake(a, 0)
	check(three.size() == 3, "three apples are three things (%d)" % three.size())
	for b: RigidBody3D in three:
		b.linear_velocity = Vector3(1.6, 0, 0)
	await wait(2.0)
	check(three.all(func(b: RigidBody3D) -> bool: return b.global_position.y < 0.3 and b.global_position.y > -0.05 and b.global_position.x - LAWN.x > 0.6), "they fall and roll on (%s)" % [three.map(func(b: RigidBody3D) -> float: return snappedf(b.global_position.x - LAWN.x, 0.1))])
	# A tray bursts: its fruit tumbles without bodies, lies on the ground and can be taken like any other.
	var tray: MultiMeshInstance3D = g.city.tumble.scatter("orange", Transform3D(Basis(), LAWN + Vector3(-9, 1.0, -4)), AABB(Vector3(-0.4, 0, -0.4), Vector3(0.8, 0.1, 0.8)), 22, Color.WHITE, Vector3(1, 0, 0), 3.0, "")
	await wait(4.0)
	var below: Array = tray.get_meta("stock")["places"].map(func(q: Transform3D) -> float:
		var mid: Vector3 = tray.global_transform * q * g.city.tumble.box_of(tray.get_meta("stock")).get_center()
		var hit: Dictionary = g.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(mid, mid - Vector3(0, 3, 0), 1))
		return mid.distance_to(hit["position"]) if not hit.is_empty() else 9.0)
	check(g.city.tumble.flying.is_empty() and below.max() < 0.09, "spilled oranges lie on something solid (%.2f to %.2f m)" % [below.min(), below.max()])
	var one: Array = st.wake(tray, 0)
	check(one.size() == 1 and one[0].global_position.y < 0.9, "one of them can be taken where it lies")
	tray.queue_free()
	# Dents and breaks.
	var tin: RigidBody3D = st.wake(lay.call("bean_tin", Vector3(2, 0.1, 0)), 0)[0]
	var was := _corners(tin)
	st.knocked(tin, 6.5, tin.global_position + Vector3(0, 0, 0.05), Vector3(0, 0, -1))
	await wait(0.6)
	check(is_instance_valid(tin) and _moved(was, _corners(tin)) > 0.002, "a tin is dented, not broken (%.1f mm)" % (_moved(was, _corners(tin)) * 1000.0))
	var before: int = g.city.breakage.pieces.size()
	var vase: RigidBody3D = st.wake(lay.call("vase", Vector3(-2, 2.2, 0)), 0)[0]
	vase.linear_velocity = Vector3(0, -3, 0)
	await wait(1.5)
	check(not is_instance_valid(vase) and g.city.breakage.pieces.size() > before + 3, "a vase breaks on the ground (%d pieces)" % (g.city.breakage.pieces.size() - before))
	var jar: RigidBody3D = st.wake(lay.call("sweets", Vector3(-3, 0.05, 1)), 0)[0]
	await wait(1.0)
	check(is_instance_valid(jar), "a jar that is only set down stays whole")
	# Eaten.
	await calm_down()
	var food := g.city.needs.c.get("food", 50.0) as float
	g.city.needs.c["food"] = 40.0
	lay.call("banana", Vector3(0, 0.0, 3.0))
	p.global_position = LAWN + Vector3(0, 0.1, 3.7)
	p.model.rotation.y = PI
	await wait(0.8)
	check(p.focus_prompt.begins_with("Take the banana"), "it offers itself (%s)" % p.focus_prompt)
	await tap(KEY_E)
	await wait(2.2)
	check(l.held != null and l.held.get_meta("good", "") == "banana", "it is in the hand")
	check(p.focus_prompt.begins_with("Eat it") and "throws" in p.focus_prompt and "bag" in p.focus_prompt, "eat, throw or bag (%s)" % p.focus_prompt)
	await tap(KEY_E)
	await wait(7.0)
	check(l.held == null and float(g.city.needs.c["food"]) > 44.0 and not g.busy, "eaten (%.0f)" % g.city.needs.c["food"])
	g.city.needs.c["food"] = food
	# Into the bag, by its size.
	for q: Array in [["soap", true], ["broom", false]]:
		lay.call(q[0], Vector3(6, 0.0, 3.0))
		p.global_position = LAWN + Vector3(6, 0.1, 3.7)
		p.model.rotation.y = PI
		await wait(0.8)
		var had: int = g.city.bag.count(q[0])
		await tap(KEY_E)
		await wait(2.2)
		check(l.held != null, "%s picked up" % q[0])
		check(p.focus_prompt.begins_with("Throw it") and ("bag" in p.focus_prompt) == q[1], "%s: %s" % [q[0], p.focus_prompt])
		await _press("bag")
		await wait(1.2)
		check((g.city.bag.count(q[0]) == had + 1) == q[1], "%s %s into the bag" % [q[0], "goes" if q[1] else "does not go"])
	# Thrown.
	var b: RigidBody3D = l.held
	mouse(MOUSE_BUTTON_LEFT, true)
	await wait(0.1)
	mouse(MOUSE_BUTTON_LEFT, false)
	await wait(1.6)
	check(l.held == null and (not is_instance_valid(b) or Vector2(b.global_position.x - p.global_position.x, b.global_position.z - p.global_position.z).length() > 1.5), "and is thrown")
	# A blow sweeps a shelf.
	var row := []
	for i in 5:
		row.append(lay.call("mug", Vector3(-6.4 + i * 0.2, 1.1, 2.75)))
	p.global_position = LAWN + Vector3(-6, 0.1, 3.7)
	p.model.rotation.y = PI
	await wait(0.6)
	st.swung("jab", 0.0)
	check(row.filter(func(n: Node) -> bool: return n.has_meta("gone") and n.get_meta("gone").size() > 0).size() >= 2, "a fist sweeps mugs off")
	await wait(2.0)
	# In the morning.
	st.morning()
	await wait(0.2)
	check(row.all(func(n: Node) -> bool: return n.get_meta("gone", []).is_empty()) and st.out.is_empty(), "in the morning everything stands in its place")

## Loose things in homes and offices: they are there, they stand on something, they belong to somebody, and walls keep them.
func homely() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	var st: Node = g.city.stock
	var l: Node = g.city.lift
	g.city.director.gap = 1e9
	var shelf_mesh: Callable = load("res://scripts/world/interiors.gd").shelf_mesh
	var own := Rect2(-25, -20, 18, 11)
	var offices: Array = g.world.venues.values().filter(func(v: Dictionary) -> bool: return v["kind"] in ["office", "station"]).map(func(v: Dictionary) -> String: return v["id"])
	var sums := {"own": 0, "homes": {}, "offices": {}}
	var floating := []
	var tried := 0
	var space: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	for n: MultiMeshInstance3D in get_nodes_in_group("stock"):
		var s: Dictionary = n.get_meta("stock")
		var here := Vector2(n.global_position.x, n.global_position.z)
		if s["shop"] == "" and own.has_point(here) and n.is_visible_in_tree():
			sums["own"] += s["places"].size()
		elif s["shop"].begins_with("home:"):
			sums["homes"][s["shop"]] = int(sums["homes"].get(s["shop"], 0)) + s["places"].size()
		elif s["shop"] in offices and s["id"] in ["monitor", "keyboard", "telephone", "papers", "desk_bell"]:
			sums["offices"][s["shop"]] = int(sums["offices"].get(s["shop"], 0)) + 1
		else:
			continue
		if s["id"].begins_with("painted") or s["id"] == "cushion":
			continue
		for t: Transform3D in [s["places"][0], s["places"][-1]]:
			tried += 1
			var box: AABB = (n.global_transform * t) * (shelf_mesh.call(s["id"])[1] as AABB)
			var foot := Vector3(box.get_center().x, box.position.y, box.get_center().z)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(foot + Vector3(0, 0.06, 0), foot - Vector3(0, 0.3, 0), 1))
			if hit.is_empty() or absf(hit["position"].y - foot.y) > 0.03:
				floating.append("%s in %s: %s" % [s["id"], s["shop"], "nothing" if hit.is_empty() else "%.1f cm" % ((foot.y - hit["position"].y) * 100.0)])
	check(sums["own"] > 60, "%d loose things in the own home" % sums["own"])
	check(sums["homes"].size() >= 14 and sums["homes"].values().all(func(k: int) -> bool: return k >= 12), "%d homes with loose things, %s at least" % [sums["homes"].size(), sums["homes"].values().min()])
	check(sums["offices"].size() >= 2, "things on the desks of %d offices" % sums["offices"].size())
	var kinds := {}
	for f: String in floating:
		kinds[f] = int(kinds.get(f, 0)) + 1
	check(floating.is_empty(), "all of them stand on something (%d looked at, %d do not) %s" % [tried, floating.size(), kinds])
	# In the own home everything may be taken.
	await calm_down()
	var bowl: MultiMeshInstance3D = _nearest_good("fruit_bowl", Vector3(-17.2, 0.5, -12.1))
	p.global_position = Vector3(bowl.global_position.x, 0.1, bowl.global_position.z + 0.75)
	p.model.rotation.y = PI
	await wait(0.8)
	check(p.focus_prompt.begins_with("Take the fruit bowl"), "the bowl on the table offers itself (%s)" % p.focus_prompt)
	await tap(KEY_E)
	await wait(2.2)
	check(l.held != null and not "not" in p.focus_prompt, "taken at home, and it is one's own (%s)" % p.focus_prompt)
	await calm_down()
	if l.held:
		l._release()
	# The stove is still the stove.
	for id: String in ["stove", "desk", "radio"]:
		check(await reach(g.world.props[id], Vector3(0, 0.05, 0)), "%s is offered before what lies beside it (%s)" % [id, p.focus_prompt])
	# Not through the wall, not through the glass.
	p.global_position = Vector3(-25.65, 0.1, -15.0)
	p.model.rotation.y = PI / 2.0
	await wait(0.8)
	check(st.reachable().is_empty(), "nothing is taken through the wall of the house")
	check(st.jolt(Vector3(-24.7, 1.0, -15.0), 0.6, Vector3(3, 0, 0), 5, true) == 0, "and no blow goes through it")
	p.global_position = Vector3(9.25, 0.1, 9.23)
	p.model.rotation.y = -PI / 2.0
	await wait(0.8)
	var cold: MultiMeshInstance3D = _nearest_good("cola", Vector3(8.5, 0.4, 9.23))
	check(cold.global_position.distance_to(Vector3(8.5, 0.4, 9.23)) < 0.5 and st.reachable().is_empty(), "the pane keeps the drinks (%s)" % p.focus_prompt)
	# In the home of others it is theft.
	var id_ := ""
	for q: String in g.world.homes:
		if g.city.homes.host(q) != null and id_ == "":
			id_ = q
	g.city.homes.guest = id_
	var pot: MultiMeshInstance3D
	for n: MultiMeshInstance3D in get_nodes_in_group("stock"):
		if n.get_meta("stock")["shop"] == "home:" + id_ and n.get_meta("stock")["id"] == "mint_tea":
			pot = n
	p.global_position = Vector3(pot.global_position.x, 0.1, pot.global_position.z) + (g.world.homes[id_]["host"] - pot.global_position).slide(Vector3.UP).normalized() * 0.75
	p.model.rotation.y = atan2(pot.global_position.x - p.global_position.x, pot.global_position.z - p.global_position.z)
	await wait(0.8)
	for turn in 8:  # Something larger may stand nearer on that side of the table.
		if p.focus_prompt.begins_with("Take the") and not "bowl" in p.focus_prompt:
			break
		p.global_position = Vector3(pot.global_position.x, 0.1, pot.global_position.z) + Vector3(0, 0, 0.75).rotated(Vector3.UP, turn * PI / 4.0)
		p.model.rotation.y = atan2(pot.global_position.x - p.global_position.x, pot.global_position.z - p.global_position.z)
		await wait(0.6)
	var who: String = g.actions.id_of(g.city.homes.host(id_))
	var trust: float = gs.trust(who)
	check(p.focus_prompt.begins_with("Take the"), "a thing in another home (%s)" % p.focus_prompt)
	await tap(KEY_E)
	await wait(2.2)
	check(l.held != null and "not yours" in p.focus_prompt, "the hint says whose it is (%s)" % p.focus_prompt)
	var deeds: int = gs.ledger.size()
	await _press("bag")
	await wait(1.2)
	check(gs.ledger.size() > deeds and gs.trust(who) < trust, "putting it into the bag is theft (trust %.0f to %.0f)" % [trust, gs.trust(who)])
	await calm_down()
	# A picture falls, a lamp breaks.
	var art: MultiMeshInstance3D = _nearest_good("painted_hills", Vector3(-18.1, 1.9, -14.4))
	p.global_position = Vector3(-17.0, 0.1, -11.0)
	await wait(0.4)
	var b: RigidBody3D = st.wake(art, 0)[0]
	var high := b.global_position.y
	var pieces: int = g.city.breakage.pieces.size()
	await wait(1.6)
	check(not is_instance_valid(b) or b.global_position.y < high - 0.3, "a picture that comes loose falls")
	var lamp: RigidBody3D = st.wake(_nearest_good("table_lamp", Vector3(-15.85, 0.5, -14.1)), 0)[0]
	st.smash(lamp, lamp.global_position, Vector3(0, 0, 1), 5.0)
	await wait(0.5)
	check(g.city.breakage.pieces.size() > pieces + 2, "a lamp breaks into its parts (%d)" % (g.city.breakage.pieces.size() - pieces))
	st.morning()
	await wait(0.2)
	check(st.out.is_empty() and not 0 in art.get_meta("gone", []), "in the morning the picture hangs again")

func _nearest_good(id: String, at: Vector3) -> MultiMeshInstance3D:
	var best: MultiMeshInstance3D
	for n: MultiMeshInstance3D in get_nodes_in_group("stock"):
		if n.get_meta("stock")["id"] == id and (best == null or n.global_position.distance_to(at) < best.global_position.distance_to(at)):
			best = n
	return best

func _press(action: String) -> void:
	for down: bool in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = down
		Input.parse_input_event(e)
		await wait(0.1)

func _corners(b: Node) -> PackedVector3Array:
	for c: Node in b.get_children():
		if c is MeshInstance3D:
			var out := PackedVector3Array()
			for i in c.mesh.get_surface_count():
				out.append_array(c.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
			return out
	return PackedVector3Array()

func _moved(a: PackedVector3Array, b: PackedVector3Array) -> float:
	var most := 0.0
	for i in mini(a.size(), b.size()):
		most = maxf(most, a[i].distance_to(b[i]))
	return most

func lifts() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	var l: Node = g.city.lift
	g.city.director.gap = 1e9
	var things: Array = g.world.loose.filter(func(b: RigidBody3D) -> bool: return b.has_meta("item"))
	check(things.size() >= 10 and things.all(func(b: RigidBody3D) -> bool: return b.global_position.y > -0.2 and b.global_position.y < 1.0), "%d things stand in front of the shops" % things.size())
	var box: RigidBody3D = g.world.loose.filter(func(b: RigidBody3D) -> bool: return not b.has_meta("item") and l.name_of(b) == "the crate" and b.mass <= 12.0)[0]
	box.global_position = LAWN + Vector3(0, 0.4, 0)
	box.linear_velocity = Vector3.ZERO
	p.global_position = LAWN + Vector3(0, 0.1, 0.9)
	p.model.rotation.y = PI
	await wait(0.8)
	check(p.focus_prompt == "Pick up the crate", "a crate offers itself (%s)" % p.focus_prompt)
	await tap(KEY_E)
	await wait(1.8)
	check(l.held == box and p.carrying and not p.frozen, "it is in both hands")
	check(box.global_position.y - p.global_position.y > 0.6 and box.global_position.distance_to(p.global_position) < 1.6, "in front of the chest (%.2f m up)" % (box.global_position.y - p.global_position.y))
	var from: Vector3 = p.global_position
	key(KEY_W, true)
	await wait(1.8)
	key(KEY_W, false)
	check(p.global_position.distance_to(from) > 0.8 and Vector2(box.global_position.x - p.global_position.x, box.global_position.z - p.global_position.z).length() < 0.9, "and goes where you go (%.1f m, %.2f m apart, frozen %s, %s)" % [p.global_position.distance_to(from), box.global_position.distance_to(p.global_position), p.frozen, p.global_position - LAWN])
	await tap(KEY_E)
	await wait(0.9)
	check(l.held == null and not p.carrying and box.global_position.y - p.global_position.y < 0.6, "set down again")
	# Thrown at somebody.
	var man := await meet("man", LAWN + Vector3(12, 0, 0))
	var id: String = g.actions.id_of(man)
	await l.pick_up(box)
	p.global_position = man.global_position + Vector3(0, 0.05, 2.4)
	p.model.rotation.y = PI
	await wait(0.3)
	var hp: float = g.city.harm.health(man)
	mouse(MOUSE_BUTTON_LEFT, true)
	await wait(0.1)
	mouse(MOUSE_BUTTON_LEFT, false)
	await wait(0.9)
	check(l.held == null and g.city.harm.health(man) < hp and gs.trust(id) < 0.0, "thrown, it hits and hurts (%.0f to %.0f)" % [hp, g.city.harm.health(man)])
	await calm_down()
	g.fight.drop()
	# Never a child.
	var boy := await meet("boy", LAWN + Vector3(24, 0, 0))
	await l.pick_up(box)
	p.global_position = boy.global_position + Vector3(0, 0.05, 2.4)
	p.model.rotation.y = PI
	await wait(0.3)
	await l.throw()
	await wait(1.0)
	check(not boy.busy and not boy.has_meta("down"), "it does not hit a child")
	# Into the bag.
	var ball: RigidBody3D = things.filter(func(b: RigidBody3D) -> bool: return is_instance_valid(b) and b.get_meta("item") == "football")[0]
	p.global_position = ball.global_position + Vector3(0.8, 0.1, 0)
	await wait(0.4)
	await l.pick_up(ball)
	var deen: float = honor.honor_score
	await tap(KEY_I)
	await wait(0.3)
	check(g.city.bag.has("football") and l.held == null and not g.sheet.visible and honor.honor_score < deen, "what stands in front of a shop is not yours")

## Health, blood, and what follows when somebody dies.
func harms() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	var h: Node = g.city.harm
	var body: Node = g.city.body
	var man := await meet("man", LAWN)
	var id: String = g.actions.id_of(man)
	# The world is solid around people who lie, bow or sit.
	man.busy = true
	g.Postures.apply(man.model, "sujud", 0.1)
	await wait(0.8)
	check(man.low and (man.body.get_child(0).shape as BoxShape3D).size.z > 0.6, "somebody in sujud is as long as they look (%s)" % (man.body.get_child(0).shape as BoxShape3D).size)
	var head: Vector3 = man.to_global(Vector3(0, 0, 0.55))
	p.global_position = head + man.global_basis.x * 1.4 + Vector3(0, 0.1, 0)
	p.yaw = atan2(man.global_basis.x.x, man.global_basis.x.z)
	await wait(0.2)
	key(KEY_W, true)
	await wait(1.6)
	key(KEY_W, false)
	check((p.global_position - man.global_position).dot(man.global_basis.x) > 0.3, "nobody walks through a person who prays")
	g.Postures.release(man.model)
	man.busy = false
	man.anim.play("idle")
	await wait(0.3)
	check(not man.low, "standing up gives the usual shape back")
	h.hurt(man, 30.0, "nose", 0.6)
	check(h.health(man) == 70.0 and gs.city["hurt"][id]["marks"].size() == 1, "a blow takes health and leaves a mark")
	var boy := await meet("boy", LAWN + Vector3(9, 0, 0))
	h.hurt(boy, 90.0, "nose", 1.0)
	check(h.health(boy) == 100.0 and not boy.has_meta("down"), "a child cannot be hurt")
	h.hurt(g.people["father"], 500.0)
	check(h.health(g.people["father"]) > 0.0 and not g.people["father"].has_meta("dying"), "family lives")
	clock.hour += 5.0
	h._heal()
	check(h.health(man) > 95.0, "time heals")
	clock.hour -= 5.0
	h._heal()
	# Saved in time.
	h.hurt(man, 200.0)
	await wait(1.5)
	check(not h.dying.is_empty() and man.has_meta("dying"), "at nothing they lie dying")
	p.global_position = man.global_position + Vector3(1.0, 0.1, 0)
	await wait(0.3)
	check(p.focus_prompt.begins_with("Save"), "and can be saved (%s)" % p.focus_prompt)
	g._guard(h.save_them)
	await pick("Call an ambulance")
	await calm_down()
	check(h.dying.is_empty() and not man.has_meta("dead") and h.health(man) > 0.0, "help comes in time")
	# A death, the police, the court and prison.
	var other := await meet("worker", LAWN + Vector3(-6, 0, 0))
	id = g.actions.id_of(other)
	var deen: float = honor.honor_score
	h.hurt(other, 200.0)
	h.die(other, "fight", true)
	check(gs.city["dead"].has(id) and honor.honor_score < deen - 20.0 and gs.city.has("wanted"), "killing is the heaviest thing on the scale (%.0f)" % (honor.honor_score - deen))
	await wait(3.0)
	check(other.has_meta("down") and other.visible, "the body lies there")
	h.chase = 0.05
	await pick("Give yourself up")
	var day: int = gs.day
	await pick("Offer blood money, 320 coins")
	await pick("Go with the officers")
	await pick("Learn Qur'an")
	await wait(6.0)
	check(gs.day == day + 25 and not gs.city.has("wanted") and gs.city["jail"] == 25, "court, blood money and prison (day %d)" % gs.day)
	check(g.city.law.fines.size() > 0, "what cannot be paid is owed")
	check(not gs.city["dead"].has(id) and gs.trust(id) == 0.0, "after a while somebody new lives there (seen %s, dead %s, trust %s)" % [other.visible, gs.city["dead"].has(id), gs.trust(id)])
	# Your own body.
	body.hurt(12.0, "a blow")
	check(h.mine.size() > 0, "you carry marks as well")
	h.wash()
	check(h.mine.all(func(m: Array) -> bool: return m[1] <= 0.0), "water washes the blood away")
	gs.city["bag"].append(["first_aid", 1, gs.day])
	gs.city["health"] = 50.0
	h.dress_own()
	check(body.health > 80.0, "wounds can be dressed")
	body.throw(Vector3(2, 2, 0), 0.4)
	await wait(4.5)
	check(not p.down and not p.frozen, "a fall ends on two feet")

## Knocking, sitting with a neighbour, and a door that was forced.
func visits() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	var homes: Node = g.city.homes
	clock.hour = 16.0
	check(g.world.homes.size() >= 14, "many homes can be visited (%d)" % g.world.homes.size())
	var done := {}
	for id: String in g.world.homes:
		var n: Node3D = homes.host(id)
		if n == null:
			check(false, "somebody lives in " + id)
		elif not done.has("in") and homes.may_enter(n) and absi(hash(id + str(gs.day))) % 3 != 0:
			done["in"] = id
		elif not done.has("out") and not homes.may_enter(n):
			done["out"] = id
	var h: Dictionary = g.world.homes[done["in"]]
	var door: Node3D = g.world.doors[done["in"]]
	p.global_position = h["door"] + Vector3(0, 0.1, 0)
	await wait(1.0)
	check(p.focus_prompt.begins_with("Knock"), "a private door is knocked on (%s)" % p.focus_prompt)
	key(KEY_E, true)
	await wait(0.1)
	key(KEY_E, false)
	await pick("Come in")
	await wait(1.2)
	check(door.is_open and homes.guest == done["in"], "the host opens")
	p.global_position = h["in"] + Vector3(0, 0.1, 0)
	await wait(0.6)
	check(homes.inside == done["in"] and p.indoors, "and you are inside")
	p.sit(g.seats.nearest(6.0))
	await wait(9.0)
	await pick("Chat for a while")
	await wait(0.5)
	check(gs.trust(g.actions.id_of(homes.host(done["in"]))) >= 7.0, "tea and talk bring people closer")
	p.stand_up()
	p.global_position = h["door"] + (h["door"] - h["in"]).normalized() * 9.0 + Vector3(0, 0.1, 0)
	await wait(1.2)
	check(homes.guest == "" and not door.is_open, "the door closes behind a guest")
	# Three times, then you go.
	var other: Dictionary = g.world.homes[done["out"]]
	await calm_down()
	clock.hour = 21.7
	p.global_position = other["door"] + Vector3(0, 0.1, 0)
	await wait(0.6)
	check(p.focus_prompt.begins_with("Knock") and not g.busy, "the next door (%s, busy %s)" % [p.focus_prompt, g.busy])
	key(KEY_E, true)
	await wait(0.1)
	key(KEY_E, false)
	await pick("Say salam again")
	await pick("Say salam again")
	await pick("Go back")
	await wait(0.5)
	check(gs.steps.get("used_today", {}).has("went_back"), "three knocks and you go back")
	# The bad road.
	g._guard(homes.force.bind(done["out"]))
	await wait(1.5)
	check(g.world.doors[done["out"]].is_open and g.city.law.fines.size() > 0, "a forced door is a crime")
	p.global_position = other["chest"] + Vector3(0, 0.1, 0)
	await pick("Say nothing")
	await wait(0.8)
	var coins: int = gs.coins
	g._guard(homes._drawer.bind(done["out"]))
	await pick("Take it")
	await wait(0.4)
	check(gs.coins == coins + 35 and homes._emptied(done["out"]), "and what was in the drawer is on you")
	# Shops that opened their doors.
	for id: String in ["lamps", "copper", "nuts", "toys", "soap", "hospital"]:
		check(g.world.is_indoors(g.world.venues[id]["at"]), id + " can be walked into")

## Until the traveller sits in the train, and until they stand on a platform again.
func _aboard(t: Node) -> void:
	await wait(0.5)
	for i in 1200:
		if t.moving == "" and not t.riding.is_empty():
			break
		await physics_frame
	await wait(0.3)

func _ashore(g: Node) -> void:
	for i in 1800:
		if g.rides.mode == "":
			break
		await physics_frame
	await wait(0.4)

## Trains, the airport, boats and the new vehicles.
func travels() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	var t: Node = g.city.trains
	var rail: Array = g.world.rail
	check(rail.size() == 7 and t.trains.size() == 2, "a ring with seven stations and two trains")
	# From one station to the next with a real ride.
	var from: Dictionary = rail[1]
	p.global_position = from["out"]
	t._bring(from)
	await wait(0.6)
	check(p.focus_prompt == "Board the train", "a train stands at the platform (%s)" % p.focus_prompt)
	var coins: int = gs.coins
	g._guard(t.travel.bind(from))
	await wait(0.3)
	g.sheet.choose(0)
	await _aboard(t)
	check(g.rides.mode == "train" and t.moving == "" and gs.coins == coins - 2, "a ticket is paid and you sit inside")
	var far: float = p.global_position.distance_to(rail[2]["out"])
	await wait(20.0)
	check(p.global_position.distance_to(rail[2]["out"]) < far - 30.0, "the train carries you (%.0f of %.0f m left)" % [p.global_position.distance_to(rail[2]["out"]), far])
	await tap(KEY_E)
	await _ashore(g)
	check(g.rides.mode == "" and p.global_position.distance_to(rail[2]["out"]) < 6.0 and not p.frozen, "and you step out at the airport")
	# A ticket while no train stands there: the city stays open, and the ticket stays good.
	from = rail[0]
	t.trains[0].merge({"d": float(rail[3]["d"]), "stop": 3, "dwell": 60.0, "v": 0.0}, true)
	t.trains[1].merge({"d": float(rail[5]["d"]), "stop": 5, "dwell": 60.0, "v": 0.0}, true)
	p.global_position = from["out"]
	await wait(0.4)
	coins = gs.coins
	g._guard(t.travel.bind(from))
	await wait(0.3)
	g.sheet.choose(1)
	await pick("Stand and wait")
	await wait(0.4)
	check(not g.busy and not p.frozen and gs.coins == coins - 2, "with a ticket in the pocket you are free to go")
	check(p.focus_prompt.begins_with("Wait for the train to " + str(rail[2]["name"])), "the platform knows the ticket (%s)" % p.focus_prompt)
	var own_car: CharacterBody3D = g.rides.car
	p.global_position = own_car.global_position + own_car.basis.x * 1.7 + Vector3(0, 0.15, 0)
	_nobody_near(p.global_position)  # Else E greets whoever happens to stand there.
	await wait(0.5)
	await tap(KEY_E)
	await wait(4.0)  # Round the car, the door, and in.
	check(g.rides.mode == "drive", "and any vehicle can still be driven (%s)" % g.rides.mode)
	g.rides._stop_driving()
	await wait(0.3)
	p.global_position = from["out"]
	t._bring(from)
	await wait(0.6)
	check(p.focus_prompt == "Board the train to " + str(rail[2]["name"]), "the ticket is still good (%s)" % p.focus_prompt)
	await tap(KEY_E)
	await _aboard(t)
	check(g.rides.mode == "train" and gs.coins == coins - 2 and t.ticket().is_empty(), "it is used once and not paid twice")
	# A blow that ends in a faint, while something else still holds the player.
	g.city.body.health = 1.0
	g.city.body.hurt(5.0, "a test")
	await wait(0.5)
	check(g.rides.mode == "train", "a faint waits for the ride to end")
	await tap(KEY_E)
	await _ashore(g)
	await wait(8.0)
	check(g.rides.mode == "" and not p.frozen and not g.busy and not g.city.body.fainting and p.global_position.distance_to(g.world.venues["hospital"]["door"]) < 4.0, "and then you wake up in the hospital")
	for how: String in ["boat", "cab", "bike"]:
		match how:
			"boat": g.city.boats._board(g.city.boats.boats[0])
			"cab": t._take_cab(t._bring(rail[1]))
			"bike": g.rides.ride_bike()
		await wait(0.3)
		var on: String = g.rides.mode
		g.city.body.health = 1.0
		g.city.body.hurt(5.0, "a test")
		await wait(4.5)
		check(on != "" and g.rides.mode == "" and not p.frozen and not g.busy and p.model.visible and p.global_position.distance_to(g.world.venues["hospital"]["door"]) < 4.0, "fainting ends the %s" % how)
	gs.city["health"] = 100.0
	p.global_position = Vector3(1, 0.1, 60)
	await wait(0.3)
	# Over the crossing on foot, unless a train comes.
	t.trains[0].merge({"d": float(rail[4]["d"]), "stop": 4, "dwell": 60.0, "v": 0.0}, true)
	t.trains[1].merge({"d": float(rail[6]["d"]), "stop": 6, "dwell": 60.0, "v": 0.0}, true)
	await wait(3.5)
	p.global_position = Vector3(-214.5, 0.1, 220)
	p.yaw = PI / 2
	key(KEY_W, true)
	await wait(12.0)
	key(KEY_W, false)
	check(p.global_position.x < -228.0, "the crossing leads to the airport (%s)" % p.global_position)
	t.trains[0].merge({"d": g.world.Outskirts.Railway.along(1, 185.0), "stop": 2, "dwell": 0.0, "v": 14.0}, true)
	await wait(1.6)
	check(t.closed.values()[0] > 0.5, "the poles come down for a train")
	p.global_position = g.world.Outskirts.Railway.at(float(t.trains[0]["d"]) + 24.0)[0] + Vector3(0.6, 0.1, 0)
	var health: float = g.city.body.health
	await wait(2.0)
	check(g.city.body.health < health - 15.0, "standing on the track ends badly")
	await wait(4.0)
	gs.city["health"] = 100.0
	# Flying.
	var f: Node = g.city.flights
	gs.earn(200)
	g._guard(f.lesson)
	await wait(1.5)
	check(g.rides.mode == "fly", "the lesson begins on the runway")
	key(KEY_W, true)
	await wait(4.5)
	key(KEY_W, false)
	key(KEY_S, true)
	await wait(4.0)
	key(KEY_S, false)
	check(f.aloft and f.small.position.y > 4.0, "the small aeroplane flies (%.0f m)" % f.small.position.y)
	f.small.position = Vector3(-318, 5.0, 330)
	f.small.rotation.y = 0.0
	f.pitch = -0.08
	f.bank = 0.0
	key(KEY_SPACE, true)
	for i in 400:
		await physics_frame
		if not f.aloft and f.speed < 1.0:
			break
	key(KEY_SPACE, false)
	check(not f.aloft and f.landings > 0, "and lands again")
	await tap(KEY_E)
	await wait(2.0)
	check(g.rides.mode == "" and p.model.visible and gs.city["skills"].get("flying", 0.0) > 0.0, "the lesson is over, and something was learned")
	# A boat.
	var b: Node = g.city.boats
	b._board(b.boats[0])
	key(KEY_W, true)
	await wait(3.0)
	key(KEY_W, false)
	check(b.boats[0]["node"].global_position.distance_to(b.HOMES["river"][0]) > 5.0, "the boat goes out on the river")
	await wait(4.0)
	b._leave()
	await wait(0.5)
	check(g.rides.mode == "" and not p.frozen, "and lets you off")
	# Every kind of vehicle can be driven.
	for k: String in g.city.garage.kinds:
		var c: CharacterBody3D = g.rides.new_car(g.city.garage.new_state(k, "2f7d6b"))
		c.global_position = Vector3(-306, 0.02, 235)  # The apron: no traffic in the way.
		c.rotation.y = 0.0
		g.rides.car = c
		g.rides._drive()
		key(KEY_W, true)
		await wait(1.4)
		key(KEY_W, false)
		check(c.speed > 2.0 and p.model.visible == (c.open_air() or g.rides.Wheel.has(c.spec["model"])), "%s drives (%.1f, z %.1f, mode %s)" % [c.spec["name"], c.speed, c.global_position.z, g.rides.mode])
		c.speed = 0.0
		g.rides._stop_driving()
		g.rides.fleet.erase(c)
		g.rides.car = g.rides.fleet[0]
		c.queue_free()
		await wait(0.1)

## A crash hurts both vehicles: one in traffic, one that is parked, and another one of your own.
func both_hurt(g: Node) -> void:
	var w: Node = g.city.wreck
	var car: CharacterBody3D = g.rides.car
	var shape_of := func(n: Node3D) -> Array:
		return n.find_children("*", "MeshInstance3D", true, false).map(func(m: MeshInstance3D) -> int: return m.mesh.get_instance_id() if m.mesh else 0)
	var ram := func(at: Vector3) -> void:
		car.global_position = at + Vector3(0, 0.02, 9.0)
		car.rotation.y = PI
		car.slip = 0.0
		car.hull.rotation = Vector3.ZERO
		if g.rides.mode != "drive":
			g.rides._drive()
		car.speed = 12.0
		car.state["dents"] = 0.0
		car.reset_physics_interpolation()
		for i in 70:
			await physics_frame
		car.speed = 0.0
	var a := Vector2i(0, 1)
	var b := Vector2i(0, 0)
	var t: Dictionary = g.world.traffic.add_car("car", Color("33506e"), a, b, 20.0)
	t["dwell"] = 60.0
	await wait(0.2)
	var stood: Vector3 = t["node"].global_position
	var before: Array = shape_of.call(t["node"])
	await ram.call(stood)
	check(w.others.has(t["node"]) and float(w.others[t["node"]]["dents"]) > 15.0 and shape_of.call(t["node"]) != before, "the other car is dented too (%s)" % str(w.others.get(t["node"], {}).get("dents", 0)))
	check(float(car.state["dents"]) > 5.0 and t["node"].global_position.distance_to(stood) > 0.25, "it is pushed out of its place (%.2f m), and yours is hurt as well" % t["node"].global_position.distance_to(stood))
	await ram.call(t["node"].global_position)
	check(w.others[t["node"]]["smoke"] != null, "a second hard blow makes it smoke")
	t["dwell"] = 0.0
	car.global_position = Vector3(60, 0.02, 200)
	await wait(4.0)
	check(not is_instance_valid(t["node"]) or float(t["v"]) > 0.5 and (t["knock"][0] as Vector3).length() < 0.5, "then it drives on in its lane")
	var spot: Dictionary = g.world.parked_cars[0]
	(spot["node"] as Node3D).global_position = Vector3(1.75, 0, 80)
	before = shape_of.call(spot["node"])
	await wait(0.1)
	await ram.call(Vector3(1.75, 0, 80))
	check(shape_of.call(spot["node"]) != before and w.others.has(spot["node"]), "a parked car is dented as well")
	var taken: Dictionary = g.city.garage.new_state("hatch", "33506e", true)
	w.inherit(spot["node"], taken)
	check(float(taken["dents"]) > 5.0 and taken["marks"].size() > 0, "and keeps its marks for whoever takes it")
	(spot["node"] as Node3D).global_position = Vector3(1.75, 0, 40)
	var second: CharacterBody3D = g.rides.new_car(g.city.garage.new_state("hatch", "2f7d6b"))
	second.global_position = Vector3(1.75, 0.02, 80)
	await wait(0.2)
	await ram.call(Vector3(1.75, 0, 80))
	check(float(second.state["dents"]) > 5.0, "your second car is hurt by your first (%.0f)" % float(second.state["dents"]))
	g.rides.fleet.erase(second)
	second.queue_free()
	car.state.merge({"dents": 0.0, "engine": 100.0, "steering": 100.0, "gearbox": 100.0, "lamps": 100.0, "glass": 100.0, "marks": []}, true)  # Mended, or the drives that follow test a bent car.
	car.state.erase("pulls")
	gs.city["health"] = 100.0
	gs.city["heat"] = 0.0  # Four crashes in a row bring the police, who would stop the drives that follow.
	gs.city["fines"].clear()
	g.city.law.last.clear()
	g.rides._stop_driving()

## Wheels meet people and walls.
func wheels() -> void:
	var g := await quiet()
	var h: Node = g.city.harm
	var car: CharacterBody3D = g.rides.car
	for c: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(c)
	var ready_car := func(z: float, speed: float) -> void:
		car.global_position = Vector3(1.75, 0.02, z)
		car.rotation.y = PI
		car.speed = speed
	g.rides._drive()
	await wait(0.2)
	var man: Node3D = await meet("man", Vector3(30, 0, 30))
	var id: String = g.actions.id_of(man)
	man.busy = true
	man.global_position = Vector3(1.75, 0, 20)
	g.city.impact.noticed[man] = [g.city.impact.time + 1.0, false]
	ready_car.call(26.0, 9.0)
	key(KEY_W, true)
	await wait(1.0)
	key(KEY_W, false)
	check(man.has_meta("down") and h.health(man) < 80.0 and not g.city.impact.case.is_empty(), "a car hits somebody, and they are hurt (%.0f)" % h.health(man))
	check(gs.wrongs(id).size() > 0, "and it is written down")
	g.city.impact._leave_case()
	check(g.city.law.heat() > 3.0 or man.has_meta("dead"), "driving on brings the police")
	gs.city["wanted"] = {}
	gs.city.erase("wanted")
	h.chase = -1.0
	var boy: Node3D = await meet("boy", Vector3(30, 0, 30))
	boy.busy = true
	boy.global_position = Vector3(1.75, 0, 20)
	ready_car.call(28.0, 9.0)
	await wait(1.4)
	check(not boy.has_meta("down"), "a child is always clear of it")
	# Damage.
	var was := float(car.state["dents"])
	gs.city["heat"] = 0.0
	await calm_down()
	var wall := StaticBody3D.new()
	wall.add_child(CollisionShape3D.new())
	wall.get_child(0).shape = BoxShape3D.new()
	wall.get_child(0).shape.size = Vector3(8, 4, 1)
	g.world.add_child(wall)
	wall.global_position = Vector3(1.75, 2, 12)
	ready_car.call(24.0, 14.0)
	key(KEY_W, true)
	await wait(1.2)
	key(KEY_W, false)
	check(float(car.state["dents"]) > was, "a wall leaves dents (%.0f, was %.0f, z %.1f, speed %.1f, mode %s)" % [float(car.state["dents"]), was, car.global_position.z, car.speed, g.rides.mode])
	car.state["dents"] = 90.0
	await wait(1.0)
	load("res://scripts/options.gd").flags["mortal"] = false
	var Smoke: GDScript = load("res://scripts/world/smoke.gd")
	var burns: Dictionary = g.city.wreck.known[car]
	g.city.wreck._show(car, burns, 3)
	check(burns["smoke"].mesh.material == Smoke.look("puff") and burns["fire"][0].mesh.material == Smoke.look("fire") and burns["light"] != null, "a burning car has the smoke and flames made in Blender, and their light")
	g.city.wreck._show(car, burns, 0)
	check(burns["smoke"] == null and burns["fire"] == null and burns["light"] == null, "and nothing of it stays when it is out")
	g.city.wreck._burst(car, g.city.wreck.known[car])
	wall.queue_free()
	await wait(6.0)
	check(car.state.get("burnt", false) and g.rides.mode == "", "a burnt car is only a shell")

## The camera (world/view.gd, CAMERA_PLAN.md): one owner, nothing that turns or jumps by itself, and every view given back.
func view() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	var arm: Node3D = p.spring_arm
	var eye: Node = load("res://tests/view_watch.gd").new(p)
	g.add_child(eye)
	g.city.director.gap = 1e9
	var writes := RegEx.create_from_string("(player|\\bp)\\.(yaw|pitch) *[-+]?= |spring_arm\\.(yaw|pitch|far|up|wide|side|shown|roll|rotation|position|closer|spring_length) *[-+]?= |spring_arm\\.cam\\.\\w+ *= ")
	var others: Array[String] = []
	for dir: String in ["", "systems/", "world/", "ui/"]:
		for f: String in DirAccess.get_files_at("res://scripts/" + dir):
			if f.ends_with(".gd") and f != "view.gd" and writes.search(FileAccess.get_file_as_string("res://scripts/" + dir + f)):
				others.append(f)
	check(others.is_empty(), "nobody but the camera itself writes where it looks %s" % [others])
	# On foot, past stalls, lamps and corners.
	for from: Array in [[Vector3(58, 0.1, 22), 0.0], [Vector3(6.2, 0.1, 40), 0.0], [Vector3(6.2, 0.1, 40), -PI / 2], [Vector3(-19, 0.1, -16), 1.2]]:
		p.global_position = from[0]
		p.yaw = from[1]
		p.pitch = -0.2
		arm.cut()
		await wait(0.4)
		eye.clear()
		key(KEY_W, true)
		await wait(1.6)
		key(KEY_SHIFT, true)
		await wait(1.6)
		key(KEY_SHIFT, false)
		key(KEY_W, false)
		await wait(0.4)
		check(eye.jumps.is_empty() and eye.turned < 0.001, "on foot from %s it neither jumps nor turns by itself: %s" % [from[0], eye.says()])
		check(eye.hidden * 20 <= eye.pictures, "and the player is seen (%d of %d pictures without)" % [eye.hidden, eye.pictures])
	# Along a house wall: a house is hollow, and the camera once took the wall for a post and went into it.
	for turned: float in [0.0, 0.2, 0.35, 0.5]:
		p.global_position = Vector3(-200.08, 0.05, -115.55)
		p.velocity = Vector3.ZERO
		p.yaw = turned
		p.pitch = -0.2
		arm.cut()
		await wait(0.3)
		check(arm.cam.global_position.x < -198.65, "beside a wall it stays outside (%.2f m from it)" % (-198.5 - arm.cam.global_position.x))
	# The mouse wins over any turn.
	p.global_position = Vector3(6.2, 0.1, 40)
	arm.look(0.0)
	await wait(0.3)
	arm.look(2.0, -0.2, 1.0)
	await wait(0.3)
	var before: float = arm.yaw
	arm.by_hand(Vector2(0.1, 0))
	await wait(0.6)
	check(before > 0.05 and absf(arm.yaw - before + 0.1) < 0.2, "a hand on the mouse ends a turn (%.2f, then %.2f)" % [before, arm.yaw])
	# Views are given back, however the thing ends.
	arm.look(0.5, -0.25)
	var goes := [true]
	arm.ask("scene", {"yaw": 2.0, "pitch": -0.1, "turn": 0.0, "back": true, "as_long": func() -> bool: return goes[0]})
	await wait(0.4)
	check(arm.name_now == "scene" and absf(arm.yaw - 2.0) < 0.01, "a view that is asked for comes")
	goes[0] = false
	await wait(1.2)
	check(arm.asked.is_empty() and absf(arm.yaw - 0.5) < 0.02 and absf(arm.pitch + 0.25) < 0.02, "and goes with its reason, back to the old angles (%.2f, %.2f)" % [arm.yaw, arm.pitch])
	# A car: in, off, by hand, back behind, out.
	p.global_position = g.rides.CAR_HOME + Vector3(0, 0.1, 1.7)
	arm.cut()
	await wait(0.6)
	eye.clear()
	print("PROMPT ", p.focus_prompt, " ", g.rides.car.global_position, " ", p.global_position)
	g.rides.get_in()
	await wait(0.8)
	var door: bool = arm.name_now == "door"
	await wait(4.2)
	check(door and g.rides.mode == "drive" and arm.name_now == "car" and eye.jumps.is_empty(), "getting in is seen from beside the door, then from behind: %s" % eye.says())
	var car: CharacterBody3D = g.rides.car
	car.global_position = Vector3(1.75, 0.02, 60)
	car.rotation.y = PI
	for c: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(c)
	arm.cut()
	await wait(0.3)
	eye.clear()
	key(KEY_W, true)
	await wait(1.5)
	for i in 20:
		arm.by_hand(Vector2(0.04, 0))
		await process_frame
	await wait(1.0)
	var off := absf(angle_difference(arm.yaw, car.rotation.y + PI))
	await wait(2.4)
	var back := absf(angle_difference(arm.yaw, car.rotation.y + PI))
	check(off > 0.6 and back < 0.25, "it stays where the mouse put it, then comes back behind the car (%.2f, %.2f)" % [off, back])
	own[1].set_flag("centre", false)
	for i in 20:
		arm.by_hand(Vector2(0.04, 0))
		await process_frame
	await wait(3.0)
	check(absf(angle_difference(arm.yaw, car.rotation.y + PI)) > 0.6, "with that switched off it stays")
	own[1].set_flag("centre", true)
	key(KEY_W, false)
	check(eye.jumps.is_empty() and eye.inside == 0, "and never jumps on the way: %s" % eye.says())
	car.speed = 0.0
	car.velocity = Vector3.ZERO
	await wait(0.3)
	eye.clear()
	await tap(KEY_E)
	await wait(5.0)
	check(g.rides.mode == "" and arm.asked.is_empty() and eye.jumps.is_empty(), "out again it is the view on foot: %s" % eye.says())
	# Settings.
	var far_was: float = arm.far
	var side_was: float = arm.side
	own[1].set_value("distance", 1.4)
	own[1].set_flag("left_side", true)
	own[1].set_value("wide", 68.0)
	await wait(1.5)
	check(arm.far > far_was * 1.3 and arm.side < 0.0 and side_was > 0.0 and absf(arm.cam.fov - 68.0) < 1.0, "distance, shoulder and width follow the settings (%.1f m, %.2f, %.0f degrees)" % [arm.far, arm.side, arm.cam.fov])
	own[1].set_value("distance", 1.0)
	own[1].set_flag("left_side", false)
	own[1].set_value("wide", 58.0)
	# Two people in a fight are both in the picture.
	p.global_position = Vector3(58, 0.1, 20)
	arm.cut()
	var n: Node3D = g.crowd.free_walkers(0.0, 400.0)[0]
	n.busy = true
	n.global_position = p.global_position + Vector3(0.3, 0, 1.3)
	g.fight._engage(n, true, 1)
	await wait(1.6)
	var lens: Camera3D = arm.cam
	var there := Vector3(0, 1.1, 0)
	check(arm.name_now == "fight" and lens.is_position_in_frustum(p.global_position + there) and lens.is_position_in_frustum(n.global_position + there), "in a fight both are in the picture (%s)" % arm.name_now)
	if g.fight.foe:
		g.fight._end("left")
	await wait(1.0)
	check(arm.asked.is_empty(), "and afterwards the view is free again %s" % [arm.asked.keys()])

## What the audit of 28 December 2026 saw and no bot had asked: people taken for walls by the camera, running on the spot at a wall,
## standing upright in the air, a motorbike that stays up without a rider, a fight that never ends, a face hidden by the camera.
func steady() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	var arm: Node3D = p.spring_arm
	p.global_position = Vector3(-5, 0.1, 5)
	p.yaw = 0.0
	p.pitch = -0.2
	await wait(1.0)
	var free: float = arm.shown
	var n: Node3D = g.crowd.free_walkers(0.0, 200.0)[0]
	n.busy = true
	for off: Vector3 in [Vector3(0.6, 0, 0.3), Vector3(0, 0, 0.8), Vector3(0, 0, 1.8), Vector3(0.2, 0, 2.6)]:
		n.global_position = p.global_position + off
		var least := 99.0
		var tilt: float = p.pitch
		for i in 5:
			await wait(0.1)
			least = minf(least, arm.shown)
		check(least > free - 0.15 and is_equal_approx(p.pitch, tilt), "a person at %s is no wall for the camera (%.2f of %.2f m)" % [off, least, free])
	n.busy = false
	# At the bookshelf, with the wall behind one.
	p.global_position = Vector3(-24.4, 0.1, -14.0)
	var tight := 0
	for yaw: float in [0.0, PI / 2, PI, -PI / 2]:
		p.yaw = yaw
		await wait(0.7)
		tight += int(arm.shown < 0.5)
		check(arm.shown > 0.8 or arm.thin > 0.5, "too near to see round them, the player fades (%.2f m, %.2f)" % [arm.shown, arm.thin])
	check(tight > 0, "and one of the four views was that tight")
	# Against a wall.
	p.global_position = Vector3(20.2, 0.1, 9.2)
	p.yaw = -PI / 2
	await wait(0.4)
	key(KEY_W, true)
	key(KEY_SHIFT, true)
	await wait(1.5)
	var at := p.global_position
	await wait(0.6)
	check(p.global_position.distance_to(at) < 0.1 and p.anim.current_animation == "idle", "whoever runs into a wall stands there (%s)" % p.anim.current_animation)
	key(KEY_W, false)
	key(KEY_SHIFT, false)
	# A beam 1.45 m above the ground: too low to walk under, high enough to creep.
	var beam := StaticBody3D.new()
	var solid := CollisionShape3D.new()
	solid.shape = BoxShape3D.new()
	(solid.shape as BoxShape3D).size = Vector3(4, 0.4, 1.2)
	beam.add_child(solid)
	g.add_child(beam)
	beam.global_position = Vector3(-5, 1.65, 2.5)
	p.global_position = Vector3(-5, 0.1, 5)
	p.yaw = 0.0
	await wait(0.4)
	key(KEY_W, true)
	await wait(2.0)
	check(p.global_position.z > 3.2, "a head does not go through a low beam (%.2f)" % p.global_position.z)
	Input.action_press("crouch")
	await wait(0.9)
	key(KEY_W, false)
	await wait(0.3)
	check(absf(p.global_position.z - 2.5) < 1.0, "crouched one gets under it (%.2f)" % p.global_position.z)
	Input.action_release("crouch")
	await wait(0.6)
	check(p.crouched, "and cannot stand up there")
	key(KEY_W, true)
	await wait(2.2)
	key(KEY_W, false)
	await wait(0.3)
	check(not p.crouched and p.global_position.z < 1.7, "behind it one stands by oneself (%.2f)" % p.global_position.z)
	beam.queue_free()
	# Off a height.
	p.global_position = Vector3(-5, 4.0, 5)
	p.velocity = Vector3.ZERO
	var clips := {}
	for i in 16:
		await wait(0.05)
		if p.velocity.y < -3.0:
			clips[p.anim.current_animation] = true
	check(not clips.is_empty() and not clips.has("idle") and not clips.has("walk"), "nobody falls standing upright (%s)" % str(clips.keys()))
	await wait(3.0)
	# Without its rider.
	for o: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(o)
	var c: CharacterBody3D = g.rides.new_car(g.city.garage.new_state("motorbike", "4f7a8c", true))
	c.global_position = Vector3(0, 0.05, 40)
	g.rides.car = c
	g.rides._drive()
	await wait(0.8)
	c.speed = 10.0
	g.rides.thrown_off(Vector3(0, 2.4, 6))
	var steps := 0.0
	var was: float = c.hull.rotation.z
	for i in 40:
		await wait(0.05)
		steps = maxf(steps, absf(angle_difference(was, c.hull.rotation.z)))
		was = c.hull.rotation.z
	check(absf(was) > 1.0 and steps < 0.6, "a motorbike without a rider falls over, and not in one step (%.2f, largest step %.2f)" % [was, steps])
	await wait(4.0)
	p.global_position = c.global_position + Vector3(1.4, 0.1, 0)
	await wait(1.2)
	await tap(KEY_E)
	await wait(5.0)
	check(absf(c.hull.rotation.z) < 0.3 and g.rides.mode != "", "it is lifted before one rides it (%.2f, %s)" % [c.hull.rotation.z, g.rides.mode])
	g.rides.release(Vector3(-5, 0.1, 5))
	await wait(1.0)
	# Out of a fight.
	var man := await meet("man", LAWN)
	g.fight.foe = man
	p.global_position = man.global_position + Vector3(20, 0.1, 0)
	await wait(0.5)
	check(g.fight.foe == null, "a fight is over when one is 20 m away")

## Water one can use at the sink, the basin, the masjid and every fountain; reading the Qur'an and in the library.
func taps() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	var sk: Skeleton3D = g.Look.skeleton_of(p.model)
	clock.hour = 10.0
	gs.wudu = true
	var pool: Array = g.world.pools[0]
	var spots := {"sink": [Vector3(-15.8, 0.1, -18.3), Vector3(-16.07, 1.0, -19.516)], "basin": [Vector3(-8.9, 0.1, -18.4), Vector3(-8.9, 0.95, -19.649)],
		"fountain": [Vector3(22.0, 0.1, 8.0), Vector3(22.4, 1.0, 8.54)], "pool": [pool[0] + Vector3(pool[1] + 0.6, 0.1, 0), pool[0] + Vector3(pool[1] - 0.42, 0.36, 0)]}
	for what: String in spots:
		p.global_position = spots[what][0]
		await wait(0.8)
		check(p.focus_prompt != "", what + ": can be used (%s)" % p.focus_prompt)
		await tap(KEY_E)
		var near := 9.0
		var time := 0.0
		var fastest := 0.0  # Nobody is carried to the water: H1 of the audit went across the square at 30 m/s.
		var last := p.global_position
		while time < 0.5 or g.busy and time < 16.0:
			await wait(0.1)
			time += 0.1
			fastest = maxf(fastest, Vector2(p.global_position.x - last.x, p.global_position.z - last.z).length() / 0.1)
			last = p.global_position
			if spots[what][1] != null:
				near = minf(near, (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("fingers1.R"))).origin.distance_to(spots[what][1]))
		check(not g.busy and not p.frozen and time > 2.0, "%s: over after %.1f s" % [what, time])
		check(fastest < 2.2 and p.global_position.distance_to(spots[what][0]) < p.STEPS + 0.2, "%s: one walks there oneself (%.1f m/s, %.1f m)" % [what, fastest, p.global_position.distance_to(spots[what][0])])
		check(near < 0.17, "%s: the hand is in the water (%.2f m)" % [what, near])
	# Walking on ends it at once.
	p.global_position = spots["basin"][0]
	await wait(0.8)
	await tap(KEY_E)
	await wait(1.5)
	key(KEY_S, true)
	await wait(1.0)
	key(KEY_S, false)
	check(not g.busy and not p.frozen, "whoever wants to go on may")
	# The Qur'an: not without wudu, taught the first time, a scene from then on.
	var q: Node = g.city.quran
	var stands := get_nodes_in_group("rehal")
	check(stands.size() > 3, "%d stands" % stands.size())
	for n: Node3D in stands:
		if not n.is_visible_in_tree():
			continue
		p.global_position = q._seat(n) + Vector3(0, 0.05, 0)
		await wait(0.6)
		check(q.stand != null and q.stand.global_position.distance_to(n.global_position) < 1.2, "the stand at %s can be used" % n.global_position.snapped(Vector3.ONE * 0.1))
	p.global_position = q._seat(stands[0]) + Vector3(0, 0.05, 0)
	gs.wudu = false
	await wait(0.6)
	await tap(KEY_E)
	await wait(0.5)
	check(not g.busy, "wudu comes first")
	gs.wudu = true
	await tap(KEY_E)
	await wait(1.5)
	check(g.busy and g.scene.lesson, "the first time it is taught")
	var took := 1.5
	while g.busy and took < 60.0:
		await tap(KEY_E)
		await wait(0.8)
		took += 0.8
	check(not g.busy and not p.frozen, "the lesson ends (%.0f s)" % took)
	await wait(0.6)
	await tap(KEY_E)
	await wait(1.5)
	check(g.scene.on and not g.scene.lesson, "the second time it is a scene")
	took = 1.5
	while g.scene.on and took < 60.0:
		await wait(0.5)
		took += 0.5
	check(took > 18.0 and took < 45.0, "it goes by itself (%.0f s)" % took)
	await wait(1.4)
	await tap(KEY_E)
	await wait(5.0)
	await tap(KEY_E)
	await wait(2.5)
	check(not g.busy and not p.frozen and not g.scene.on, "skipped halfway")
	# The library.
	var from := p.global_position
	g._guard(g.city.books.library)
	await wait(3.0)
	check(g.scene.on and p.seat.has("table") and p.anim.current_animation.ends_with("_table"), "at a table of the library (%s)" % p.anim.current_animation)
	await tap(KEY_E)
	await wait(2.5)
	check(not g.busy and p.seat.is_empty() and not p.frozen and p.global_position.distance_to(from) < 0.5, "skipped, one stands where one stood")
	check(ear.errors.is_empty(), "no script errors %s" % [ear.errors.slice(0, 3)])
## The keeper of a broken stall: calls out, gathers with his own hands; helping, paying, going away and coming back; two stalls more than hands.
func keepers() -> void:
	var g := await quiet()
	clock.hour = 10.0
	var k: Node = g.city.keepers
	var b: Node = g.city.breakage
	var p: CharacterBody3D = g.player
	for c: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(c)
	check(k.stalls.size() >= 9 and not k.is_physics_processing(), "every keeper knows his stall (%d), and nothing runs while they stand" % k.stalls.size())
	var ids: Array = k.stalls.keys().filter(func(i: int) -> bool: return b._stands(g.world.frails[i]).origin.distance_to(Vector3(60, 0, 15)) < 20.0)
	var crush := func(i: int, mine: bool) -> void:  # As a vehicle does it, without having to steer one here.
		var f: Dictionary = g.world.frails[i]
		var at: Vector3 = b._stands(f).origin
		b.hurt[i] = {"broken": false, "taken": 0.0, "at": b.time, "pieces": [], "stand": null}
		b._break(i, f, b.hurt[i], (at - k.stalls[i].global_position).normalized(), 7.0, at + Vector3(0, 0.6, 0))
		if mine:
			k.jobs[-1]["mine"] = true
			k._open()[g.actions.id_of(k.stalls[i])] = {"day": gs.day, "cost": k._fair(i), "left": false, "night": false}
	var i: int = ids[0]
	var n: Node3D = k.stalls[i]
	var id: String = g.actions.id_of(n)
	var at: Vector3 = b._stands(g.world.frails[i]).origin
	p.global_position = at + (at - n.global_position).normalized() * 6.0 + Vector3(0, 0.1, 0)
	await wait(1.0)
	await crush.call(i, true)
	var j: Dictionary = k.jobs[0]
	var seen := {}
	var most := 0
	var all := 0.0
	var steps := 0.0
	var last: Vector3 = n.global_position
	for s in 60 * 45:
		await physics_frame
		seen[j["stage"]] = true
		most = maxi(most, k.cost_us)
		all += k.cost_us / (60.0 * 45.0)
		steps = maxf(steps, n.global_position.distance_to(last))
		last = n.global_position
		if j["rounds"] >= 2 and j["saved"] > 1:
			break
	check(["jumped", "cry", "walk", "kneel"].all(func(w: String) -> bool: return seen.has(w)), "he jumps clear, calls out, walks round and kneels down %s" % [seen.keys()])
	check(j["saved"] > 1, "his hands put things together (%d in %d rounds, %d still lie)" % [j["saved"], j["rounds"], k._lying(j).size()])
	check(steps < 0.12, "without a jump from place to place (%.2f m)" % steps)
	print("      slowest step %d us, mean below %.0f us" % [most, all])
	check(k.in_ruins(at), "nobody sells at a heap of boards")
	# Help: by the hands of the player.
	p.global_position = n.global_position + (p.global_position - n.global_position).normalized() * 1.3
	await wait(0.6)
	check(k._prompt().begins_with("Talk to"), "one can speak with him (%s)" % k._prompt())
	var trust: float = gs.trust(id)
	k._help(j)
	var gap := 9.0  # Between the two while both are on their knees.
	for s in 60 * 30:
		await physics_frame
		if p.anim.current_animation == "kneel_work" and j["stage"] == "kneel":
			gap = minf(gap, p.global_position.distance_to(n.global_position))
		if j["helped"] or not p.frozen:
			break
	check(gap > 1.3, "each has room for himself (%.1f m)" % gap)
	await wait(0.3)
	check(j["helped"] and gs.trust(id) > trust and not k._open().has(id), "helping is remembered, and nothing is left open")
	check(not p.frozen and not p.alive.palm.is_valid() and not p.alive.tread.is_valid(), "afterwards the player is free again")
	var coins: int = gs.coins
	var cost: int = j["cost"]
	k._pay(j)
	check(j["paid"] and gs.coins == coins - cost and k._prompt() == "", "and it can be paid as well (%d coins)" % cost)
	# He is struck in the middle of it, gets up and goes on; then the stall stands again.
	n.set_meta("down", true)
	await wait(0.3)
	check(j["stage"] == "away" and not n.has_meta("scene") and not n.alive.palm.is_valid(), "whoever is struck is left to those who look after him")
	n.remove_meta("down")
	g.fight._resume(n)
	await wait(4.0)
	check(j["stage"] != "away", "and he goes on when he is up (%s)" % j["stage"])
	p.global_position = at + Vector3(0, 0.1, -9.0)
	check(b.mend(i), "the stall stands again")
	await wait(0.3)
	check(k.jobs.is_empty() and n.global_position.distance_to(k._post(n)) < 0.05 and not n.busy and not n.has_meta("scene"), "he stands behind his stall as before")
	var said: String = k.line(n)
	check(said.contains("boards"), "and says a word of thanks: " + said)
	# Broken a second time, and away.
	await crush.call(i, true)
	await wait(1.0)
	trust = gs.trust(id)
	p.global_position = at + Vector3(-60, 0.1, 0)
	await wait(0.5)
	check(k._open()[id]["left"] and gs.trust(id) < trust and gs.wrongs(id).size() == 1, "going away is remembered")
	b.mend(i)
	gs.city = JSON.parse_string(JSON.stringify(gs.city))  # As after loading.
	p.global_position = k._post(n) + Vector3(1.0, 0.1, 0.6)
	await wait(0.8)
	check(k._prompt().contains("about the stall") and k.line(n).contains("wheel"), "the next time he speaks of it")
	gs.coins = 100
	k._old_matter(n, id)
	await wait(0.4)
	check(popup.visible, "he asks")
	await tap(KEY_1)
	await wait(0.4)
	check(not k._open().has(id) and gs.wrongs(id).is_empty() and gs.coins < 100, "it can still be made good")
	# Four at once: two work.
	for q: int in ids.slice(0, 4):
		await crush.call(q, false)
	most = 0
	for s in 60 * 14:
		await physics_frame
		most = maxi(most, k.jobs.filter(func(o: Dictionary) -> bool: return o["stage"] in ["walk", "turn", "kneel"]).size())
	check(k.jobs.size() == 4 and most in [1, 2], "of four keepers no more than two work (%d)" % most)
	check(not k.jobs[0]["mine"] and k._open().is_empty(), "and nobody blames who was not there")
	clock.hour = 22.5
	p.global_position = Vector3(-60, 0.1, 0)
	await wait(8.0)
	check(k.jobs.is_empty() and ids.slice(0, 4).all(func(q: int) -> bool: return not k.stalls[q].visible), "at night they are at home")
	b.morning()
	clock.hour = 10.0
	await wait(1.0)
	check(ids.slice(0, 4).all(func(q: int) -> bool: return k.stalls[q].visible and k.stalls[q].global_position.distance_to(k._post(k.stalls[q])) < 0.05), "and in the morning at work")
	check(not k.is_physics_processing(), "and nothing runs any more")

## Lamps, signs and fences: a slow touch is stopped, a harder one leaves them leaning, a hard one breaks them.
## What came apart leaves the physics once it lies still, and is solid again before anybody reaches it.
## Shoes at the door, washing taken in before the rain, bread for ducks and cats.
func kindness() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	var s: Node = g.city.shoes
	var bare := func() -> bool: return p.model.get_meta("look").get("barefoot", false)
	clock.hour = 10.0
	g.weather.set_process(false)
	g.nature.rain = 0.0
	g.nature.wet = 0.0
	var go := func(to: Vector3) -> void:  # On foot, in steps too small for a jump to another place.
		var from := p.global_position
		var steps := ceili(from.distance_to(to) / 0.1)
		for i in steps:
			p.global_position = from.lerp(to, (i + 1.0) / steps)
			await physics_frame
		await wait(0.25)
	await wait(0.4)
	check(s.off and bare.call() and is_instance_valid(s.pair) and s.on_rack, "at home the shoes stand on the rack")
	g.clothes.wear()
	check(bare.call(), "other clothes do not bring the shoes back on")
	await wait(0.3)
	g.world.doors.values().map(func(d: Node3D) -> void: if d.global_position.distance_to(Vector3(-14, 0, -9)) < 2.0 and not d.is_open: d._move(true, 1.0))
	p.global_position = Vector3(-14, 0.1, -10.4)
	await wait(0.3)
	await go.call(Vector3(-14, 0.1, -7.0))
	check(not s.off and not bare.call(), "outside they are worn again")
	await go.call(Vector3(-14, 0.1, -10.2))
	await wait(1.6)
	check(s.off and bare.call() and not s.on_rack and not p.frozen, "whoever walks in leaves them beside the door")
	p.global_position = Vector3(-13.3, 0.1, -10.1)
	await wait(0.5)
	check(p.focus_prompt == "Put your shoes on the rack", "they can be put on the rack (%s)" % p.focus_prompt)
	await tap(KEY_E)
	await wait(1.2)
	check(s.on_rack and s.off, "and then stand there")
	# The masjid: at the rack with E, then in and out.
	p.global_position = Vector3(16.9, 0.1, -10.0)
	await wait(0.6)
	check(not s.off and not bare.call(), "away from home in one step, the shoes come along")
	check(p.focus_prompt == "Take your shoes off", "the rack of the masjid asks for them (%s)" % p.focus_prompt)
	await tap(KEY_E)
	await wait(0.9)
	check(s.off and bare.call() and s.pair.global_position.distance_to(Vector3(16.5, 0.47, -10.95)) < 0.1, "the pair stands on the rack")
	check(p.action_time <= 0.45 and not p.frozen, "that holds nobody up")
	await go.call(Vector3(18.6, 0.1, -10.4))
	await go.call(Vector3(18.6, 0.1, -13.0))
	check(s.off and bare.call(), "barefoot on the carpet")
	load("res://scripts/world/character_look.gd").shoes(p.model, true)
	check(bare.call(), "nobody puts them on in the hall, not after a prayer either")
	await go.call(Vector3(18.6, 0.1, -10.4))
	check(p.focus_prompt == "" or s.off, "at the door there is time to go to the rack")
	await go.call(Vector3(19.0, 0.1, -6.0))
	check(not s.off and not bare.call() and s.pair == null, "whoever walks off wears them")
	await go.call(Vector3(18.6, 0.1, -13.0))
	check(s.off, "in at a run")
	p.global_position = Vector3(40, 0.1, 5)
	await wait(0.4)
	check(not s.off and not bare.call(), "and gone at once: the shoes are on")
	var guest: Node3D = g.crowd.strangers.filter(func(n: Node3D) -> bool: return not n.has_meta("post") and n.crossing == null)[0]
	p.global_position = Vector3(19, 0.1, -6)
	guest.busy = true
	guest.route = []
	guest.global_position = Vector3(19, 0.05, -14)
	await wait(2.5)
	check(guest.model.get_meta("look").get("barefoot", false), "visitors are barefoot in the hall")
	guest.global_position = Vector3(22, 0.0, -5)
	await wait(2.5)
	check(not guest.model.get_meta("look").get("barefoot", false), "and wear shoes in the street")
	guest.busy = false
	# Washing.
	var lines := get_nodes_in_group("washing")
	check(lines.size() > 3 and lines.all(func(l: Node3D) -> bool: return l.out), "washing hangs on %d lines" % lines.size())
	var mine: Node3D = lines.filter(func(l: Node3D) -> bool: return l.global_position.distance_to(Vector3(-63, 2, -69)) < 1.0)[0]
	p.global_position = Vector3(-63, 0.1, -62)
	p.yaw = 0.0
	g.nature.rain = 0.5
	g.nature.wet = 0.6
	await wait(3.0)
	check(mine.out and lines.all(func(l: Node3D) -> bool: return l == mine or not l.out), "in the rain it is taken in, but not before one's eyes")
	p.yaw = PI
	await wait(1.6)
	check(not mine.out and not mine.get_child(0).visible, "as soon as one looks away it is gone")
	g.nature.rain = 0.0
	await wait(1.6)
	check(not mine.out, "it stays in while everything is wet")
	g.nature.wet = 0.0
	await wait(1.6)
	check(mine.out and mine.get_child(0).visible and mine.get_child(0).get_child(0).transparency == 0.0, "and hangs there again when it is dry")
	# Ducks.
	var f: Node = g.city.feeding
	var ducks := get_nodes_in_group("ducks")
	p.global_position = Vector3(-24.2, 0.3, 57.4)
	await wait(0.6)
	while g.city.bag.take("bread"):
		pass
	await wait(0.4)
	check(ducks.size() == 5 and p.focus_prompt == "Watch the ducks", "without bread one watches the ducks (%s)" % p.focus_prompt)
	g.city.bag.add("bread", 3)
	await wait(0.4)
	check(p.focus_prompt == "Throw some bread to the ducks", "with bread one can feed them (%s)" % p.focus_prompt)
	var was: float = gs.barakah
	await tap(KEY_E)
	await wait(1.6)
	check(g.city.bag.count("bread") == 2 and f.crumbs.size() >= 2 and f.loaf == 2, "one bread is torn open, a handful of %d pieces flies" % f.crumbs.size())
	check(gs.barakah > was, "a small kindness counts")
	var took := 0.0
	while not f.crumbs.is_empty() and took < 30.0:
		await wait(0.5)
		took += 0.5
	check(f.crumbs.is_empty(), "the ducks come and eat it all (%.1f s)" % took)
	check(ducks.all(func(d: Node3D) -> bool: return Vector2(d.global_position.x + 20.0, d.global_position.z - 66.0).length() < 7.8), "and stay on the water")
	was = gs.barakah
	await tap(KEY_E)
	await wait(1.0)
	check(gs.barakah == was and g.city.bag.count("bread") == 2 and f.loaf == 1, "it counts once a day, and the same bread goes on")
	# A cat.
	var cat: Area3D = get_nodes_in_group("animals")[0]
	p.global_position = cat.global_position + Vector3(0.9, 0.1, 0)
	await wait(0.5)
	check(p.focus_prompt == "Give the cat some bread", "a cat takes bread too (%s)" % p.focus_prompt)
	await tap(KEY_E)
	await wait(1.4)
	check(g.city.bag.count("bread") == 1 and not f.crumbs.is_empty(), "it lies on the ground")
	took = 0.0
	while f.crumbs.any(func(c: Node3D) -> bool: return not c.get_meta("water")) and took < 30.0:
		await wait(0.5)
		took += 0.5
	check(took < 30.0, "the cat eats it (%.1f s)" % took)
	g.city.bag.add("bread")
	p.global_position = cat.global_position + Vector3(0.7, 0.1, 0)
	await wait(0.4)
	check(p.focus_prompt == "Stroke the cat", "and is full (%s)" % p.focus_prompt)
	# The hand goes over its back, and whoever walks away has stopped at once.
	cat = p.focus
	await tap(KEY_E)
	var least := 9.0
	var low := 9.0
	for i in 150:
		await physics_frame
		for h: String in p.alive.grips:
			var from: Vector3 = p.alive.sk.global_transform * p.alive.sk.get_bone_global_pose(p.alive.ix["upper_arm" + h]).origin
			if i > 90 and (p.alive.grips[h] as Vector3).distance_to(cat.back(0.5)) < 0.25:
				least = minf(least, from.distance_to(p.alive.grips[h]) / p.tall)
		low = minf(low, (p.alive.sk.global_transform * p.alive.sk.get_bone_global_pose(p.alive.ix["head"]).origin).y - p.global_position.y)
	check(least < 0.43 and low < p.tall * 0.72 and cat.enjoys, "the back of the cat is within the arm's reach (%.2f of the height), down on one's heels (%.2f)" % [least, low])
	key(KEY_S, true)
	await wait(1.0)
	key(KEY_S, false)
	check(not p.frozen and not cat.enjoys and p.alive.grips.is_empty(), "walking away ends it")
	# Moves of the arms stand on the recorded legs, and nobody squats a little for them.
	var made: AnimationPlayer = p.model.get_node("AnimationPlayer")
	var hips := func(id: String, t: float) -> float: return p.Recorded.bone_at(p.model, id, t, "hips").origin.y
	for id: String in ["give", "interact", "greet", "shake", "comfort"]:
		check(absf(hips.call(id, 0.5) - hips.call("idle", 0.5)) < 0.004 * p.tall, "%s: the hips stay where they are when one stands (%.3f m)" % [id, hips.call(id, 0.5) - hips.call("idle", 0.5)])
	check(hips.call("pick_up", made.get_animation("pick_up").length * 0.55) < 0.32 * p.tall, "picking up goes down on the heels (%.2f m)" % hips.call("pick_up", made.get_animation("pick_up").length * 0.55))
	p.global_position = Vector3(150, 0.2, 0)
	await wait(0.6)
	check(not ducks[0].is_processing(), "far from the pond the ducks cost nothing")
	check(ear.errors.is_empty(), "no script errors %s" % [ear.errors.slice(0, 3)])

func heaps() -> void:
	var g := await quiet()
	clock.hour = 10.0  # The market is open.
	var b: Node = g.city.breakage
	var car: CharacterBody3D = g.rides.car
	for c: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(c)
	var i: int = range(g.world.frails.size()).filter(func(k: int) -> bool: return not g.world.frails[k].is_empty() and g.world.frails[k]["kind"] == "stall")[0]
	var stands: Transform3D = b._stands(g.world.frails[i])
	var way := stands.basis.z.normalized()
	g.player.global_position = stands.origin - way * 8.0
	await wait(1.0)
	g.rides._drive()
	car.state.merge({"dents": 0.0, "engine": 100.0, "fuel": 30.0}, true)
	car.people = func() -> Array: return []  # It would stop by itself for a child that happens to stand there, as it should.
	var solid_car: int = car.collision_layer
	var beside := [Vector3.ZERO]  # How far to the side of the old stand it drives.
	var put := func(far: float, speed: float) -> void:
		car.collision_layer = 0  # Set down elsewhere, not driven there in one step: that would fling away whatever it touches.
		car.global_position = stands.origin - way * far + beside[0] + Vector3(0, 0.05, 0)
		car.rotation.y = atan2(way.x, way.z)
		car.slip = 0.0
		car.speed = speed
		car.reset_physics_interpolation()
		for k in 3:
			await physics_frame
		car.collision_layer = solid_car
	await put.call(6.0, 12.0)
	await wait(1.5)
	check(b.hurt.get(i, {}).get("broken", false), "the stall is broken")
	check(g.city.keepers.jobs.size() == 1 and g.city.keepers.jobs[0]["mine"] and g.city.keepers._open().size() == 1, "and its keeper knows who was at the wheel")
	car.speed = 0.0
	await put.call(45.0, 0.0)
	var h: Dictionary = b.heaps.heaps[i]
	print("      wind ", g.nature.wind, " player ", g.player.global_position.round(), " car ", car.global_position.round())
	var took := 0.0
	while not h["out"] and took < 14.0:
		await wait(0.25)
		took += 0.25
		car.speed = 0.0
	for p: Variant in h["bodies"]:  # Who keeps it awake.
		if not h["out"] and is_instance_valid(p) and not p.sleeping:
			print("      awake: ", p.get_meta("of"), " ", p.global_position.round(), " ", p.linear_velocity.length(), " turning ", p.angular_velocity.length())
	var restless := func() -> int:
		return g.city.footing.moving.filter(func(m: Variant) -> bool: return is_instance_valid(m) and m.get("wet") != true and not m.sleeping and m.linear_velocity.length() < 0.05).size()
	var settled := 0.0
	while restless.call() > 2 and settled < 8.0:
		await wait(0.25)
		settled += 0.25
	check(restless.call() < 3, "piles of crates lie still too (%d restless after %.1f s more)" % [restless.call(), settled])
	if not h["out"]:
		print("      heap ", h["calm"], " ", h["middle"], " ", h["reach"], " movers ", b.heaps._movers().filter(func(m: Array) -> bool: return m[0].distance_to(h["middle"]) < 40.0), " touching ", b.heaps._touching(i).size())
	check(h["out"], "its pieces leave the physics when they lie still (%.1f s, %d pieces)" % [took, h["bodies"].size()])
	var solid := func() -> int:
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = SphereShape3D.new()
		q.shape.radius = float(h["reach"]) + 1.0
		q.transform.origin = h["middle"]
		q.collision_mask = 1 << 5
		return g.get_world_3d().direct_space_state.intersect_shape(q, 200).filter(func(r: Dictionary) -> bool: return r["collider"] in h["bodies"]).size()
	check(h["bodies"].all(func(p: RigidBody3D) -> bool: return p.global_position.distance_to(stands.origin) < 45.0 and p.global_position.y < 6.0), "nothing was flung over the city (%.0f m, %.0f m high)" % [h["bodies"].map(func(p: RigidBody3D) -> float: return p.global_position.distance_to(stands.origin)).max(), h["bodies"].map(func(p: RigidBody3D) -> float: return p.global_position.y).max()])
	var those: Array = h["bodies"].duplicate()  # The list itself is made anew all the time.
	var places: Array = those.map(func(p: RigidBody3D) -> Vector3: return p.global_position)
	await wait(0.2)
	check(solid.call() == 0 and h["bodies"].all(func(p: RigidBody3D) -> bool: return p.is_visible_in_tree()), "they are seen and cost nothing (%d still solid)" % solid.call())
	await put.call(float(h["reach"]) + 5.0 - (h["middle"] - stands.origin).dot(way), 0.0)
	await wait(0.4)
	check(not h["out"] and solid.call() == h["bodies"].size(), "near a vehicle all are solid again (%d of %d)" % [solid.call(), h["bodies"].size()])
	await wait(0.6)
	var most := 0.0
	for k in places.size():
		if not is_instance_valid(those[k]):
			continue
		most = maxf(most, (places[k] as Vector3).distance_to(those[k].global_position))
	check(most < 0.06, "and none of them has jumped (%.3f m)" % most)
	# The pieces roll somewhere else each time: it drives at the one nearest the middle of its way, not at the place of the stand.
	var side := way.cross(Vector3.UP)
	var offs: Array = places.map(func(p: Vector3) -> float: return (p - stands.origin).dot(side))
	offs.sort_custom(func(a: float, b: float) -> bool: return absf(a) < absf(b))
	beside[0] = side * clampf(offs[0], -2.5, 2.5)
	await put.call(float(h["reach"]) + 5.0 - (h["middle"] - stands.origin).dot(way), 11.0)
	await wait(2.6)
	beside[0] = Vector3.ZERO
	var moved := 0
	for k in places.size():
		if is_instance_valid(those[k]) and (places[k] as Vector3).distance_to(those[k].global_position) > 0.1:
			moved += 1
	if moved == 0:  # What was in its way?
		print("HEAPS car %s speed %.1f mode %s, start %s, middle %s, reach %.1f, out %s, offs %s, solid %d of %d" % [car.global_position, car.speed, g.rides.mode, stands.origin, h["middle"], h["reach"], h["out"], offs.slice(0, 4), solid.call(), those.filter(func(p: Variant) -> bool: return is_instance_valid(p)).size()])
	check(moved > 0, "a vehicle pushes them aside (%d)" % moved)
	await put.call(45.0, 0.0)
	took = 0.0
	while not h["out"] and took < 14.0:
		await wait(0.25)
		took += 0.25
	check(h["out"] and b.mend(i), "they rest again, and the stall is mended while they do (%.1f s)" % took)
	await wait(0.3)
	check(not b.hurt.has(i) and h["bodies"].all(func(p: Variant) -> bool: return not is_instance_valid(p)), "nothing of it is left over")

func breaks() -> void:
	var g := await quiet()
	var b: Node = g.city.breakage
	# A dent belongs to one thing alone: the sheets it is worked out from serve all others of its kind.
	var sheet := SphereMesh.new().get_mesh_arrays()
	var before := (sheet[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	var bent: Array = g.city.wreck._bent([sheet], [sheet], Transform3D.IDENTITY, Vector3(0.5, 0, 0), 1.0, 0.3, 0.4)
	check(not bent.is_empty() and bent[0][Mesh.ARRAY_VERTEX] != before and sheet[Mesh.ARRAY_VERTEX] == before, "a dent in one vehicle is not in the others")
	var finer: Array = g.city.stock._finer(sheet, Vector3(0.5, 0, 0), 0.15)
	check((finer[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() > before.size() and sheet[Mesh.ARRAY_VERTEX] == before, "nor one in a tin in the other tins")
	var car: CharacterBody3D = g.rides.car
	for c: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(c)
	for n: Node3D in g.crowd.strangers:
		n.busy = true
		n.global_position = Vector3(0, -20, 0)
	load("res://scripts/options.gd").flags["mortal"] = false
	var all: Array = g.world.frails
	var kinds := {}
	for f: Dictionary in all:
		kinds[f["kind"]] = int(kinds.get(f["kind"], 0)) + 1
	print("      ", kinds)
	check(b.KINDS.keys().all(func(k: String) -> bool: return kinds.has(k)), "every kind of breakable thing stands in the city (%d)" % all.size())
	g.rides._drive()
	await wait(0.2)
	# Which one of a kind has room for a run-up, and from where.
	var run_up := func(kind: String) -> Array:
		for i in all.size():
			var f: Dictionary = all[i]
			# "crossing" is the warning post at the railway, which bears the arm.
			if f["kind"] != ("signal" if kind == "crossing" else kind) or b.hurt.has(i) or (kind == "signal" and f.has("bears")) or (kind == "crossing" and not f.has("bears")):
				continue
			var stands: Transform3D = b._stands(f)
			var mid: Vector3 = stands * Vector3(f["middle"])
			mid.y = 0.02
			for turn in 8:
				var way: Vector3 = stands.basis * (Vector3.RIGHT if f["size"].x < f["size"].z else Vector3.BACK).rotated(Vector3.UP, turn * PI / 4.0)
				if maxf(f["size"].x, f["size"].z) > 1.0 and turn % 4 != 0:
					continue
				var from := mid - way * 9.0
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = BoxShape3D.new()
				q.shape.size = Vector3(2.4, 1.0, 22.0 if f["size"][f["size"].max_axis_index()] < 3.2 and not kind in ["board", "crossing"] else 13.4)
				q.transform = Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)), mid - way * (2.0 if q.shape.size.z > 20.0 else 6.4) + Vector3(0, 1.0, 0))
				q.exclude = [car.get_rid(), f["body"].get_rid()]
				if g.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty() and g.world.water_at(from).is_empty():
					return [i, way, mid]
		return []
	var drive_at := func(spot: Array, speed: float, seconds: float) -> void:
		car.global_position = spot[2] - spot[1] * (float(car.spec["half"]) + 1.0 + speed * 0.12)
		car.rotation.y = atan2(spot[1].x, spot[1].z)
		car.slip = 0.0
		car.speed = speed
		car.reset_physics_interpolation()
		await wait(seconds)
	for kind: String in ["lamp", "signal", "crossing", "sign", "post", "wire", "rail", "wood", "board", "arm"]:
		if kind == "arm":
			for bar: Dictionary in g.world.barriers:  # They are only solid while a train comes.
				bar["shape"].disabled = false
			g.city.trains.process_mode = Node.PROCESS_MODE_DISABLED
			await physics_frame
		var spot: Array = run_up.call(kind)
		if spot.is_empty():
			check(false, "room to drive at a %s" % kind)
			continue
		var i: int = spot[0]
		var f: Dictionary = all[i]
		car.state.merge({"dents": 0.0, "engine": 100.0, "fuel": 30.0}, true)
		await drive_at.call(spot, 2.2, 1.4)
		var past: float = (car.global_position - spot[2]).dot(spot[1])
		check(not b.hurt.has(i) and past < 0.0, "%s: a slow touch is stopped (%.1f m)" % [kind, past])
		var needs := sqrt(2.0 * float(b.KINDS[f["kind"]]["hold"]) / 1300.0)
		if needs > 4.0:
			await drive_at.call(spot, needs * 0.8, 1.2)
			past = (car.global_position - spot[2]).dot(spot[1])
			check(b.hurt.has(i) and not b.hurt[i]["broken"] and past < 0.0 and (f["node"].global_basis.y.angle_to(Vector3.UP) > 0.05), "%s: a knock at %.0f km/h leaves it leaning %.0f degrees" % [kind, needs * 0.8 * 3.6, rad_to_deg(f["node"].global_basis.y.angle_to(Vector3.UP))])
			car.global_position = spot[2] - spot[1] * (float(car.spec["half"]) + 0.15)  # It may have rolled back from the knock.
			car.speed = 0.0
			check(not b.mend(i), "%s: not mended while the car stands there" % kind)
			car.global_position += spot[1] * -8.0
			b.mend(i)
			check(not b.hurt.has(i) and f["node"].global_basis.y.angle_to(Vector3.UP) < 0.01, "%s: it can be mended" % kind)
		car.state["dents"] = 0.0
		await drive_at.call(spot, 14.0, 0.35)
		var broke: bool = b.hurt.get(i, {}).get("broken", false)
		past = (car.global_position - spot[2]).dot(spot[1])
		check(broke and f["body"].collision_layer == 0 and not f["node"].visible, "%s: at 50 km/h it breaks" % kind)
		if car.speed < 2.0:  # What is in the way?
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = BoxShape3D.new()
			q.shape.size = Vector3(2.0, 0.8, 5.6)
			q.transform = Transform3D(Basis(Vector3.UP, car.rotation.y), car.global_position + Vector3(0, 0.75, 0))
			q.exclude = [car.get_rid()]
			for hit: Dictionary in g.get_world_3d().direct_space_state.intersect_shape(q, 8):
				var n: Node3D = hit["collider"]
				print("      in the way: ", n.get_path(), " at ", n.global_position, " ", n.get_children().map(func(k: Node) -> String: return (k.shape.get_class() if k is CollisionShape3D else k.get_class())).slice(0, 5), " car ", car.global_position, " number ", i)
		check(past > -1.0 and car.speed < 14.0 and car.speed > 2.0, "%s: the car goes on, slower (%.1f m/s, %.1f m)" % [kind, car.speed, past])
		check(float(car.state["dents"]) > 0.0 or kind in ["board", "arm"], "%s: it leaves a mark on the car (%.1f)" % [kind, car.state["dents"]])
		if not broke:
			continue
		if f.has("light"):
			check(float(f["light"].get_meta("power")) == 0.0, "lamp: its light is out")
		var bits: Array = b.hurt[i]["pieces"]
		check(bits.all(func(r: Variant) -> bool: return not r is RigidBody3D or not r.find_children("*", "CollisionShape3D", false, false).is_empty()), "%s: no piece without a solid shape" % kind)
		check(bits.all(func(r: Variant) -> bool: return not r is RigidBody3D or r.find_children("*", "CollisionShape3D", false, false).all(func(c: CollisionShape3D) -> bool: return not c.shape is BoxShape3D)), "%s: each piece is solid in its own shape" % kind)
		if f.has("bears"):
			check(b.hurt[f["bears"]]["broken"], "crossing: its arm falls with it")
		car.speed = 0.0
		for n in 25:
			await wait(0.2)
			if n > 4 and bits.all(func(r: RigidBody3D) -> bool: return r.sleeping):
				break
		check(bits.size() > 0 and bits.all(func(r: RigidBody3D) -> bool: return (r.global_position.y < maxf(1.4, f["size"].y / 2.0 + 0.2) or lies_on(r)) and r.global_position.y > -4.0 and r.linear_velocity.length() < 2.0), "%s: %d pieces come to rest (%s)" % [kind, bits.size(), bits.map(func(r: RigidBody3D) -> String: return "%.1f up, %.1f m away" % [r.global_position.y, r.global_position.distance_to(spot[2])])])
		if g.rides.mode != "drive":
			check(false, "still at the wheel")
			g.rides._drive()
	# The wreckage lies in the way, and the car drives on over it.
	var lamp: Array = run_up.call("lamp")
	await drive_at.call(lamp, 14.0, 3.0)
	await drive_at.call(lamp, 8.0, 0.8)
	check((car.global_position - lamp[2]).dot(lamp[1]) > 1.0, "a fallen lamp does not hold the car up")
	# Along a fence one only scrapes.
	var wire: Array = run_up.call("wire")
	var along: Vector3 = (wire[1] as Vector3).cross(Vector3.UP)
	var broken_then: int = b.hurt.size()
	car.global_position = wire[2] - wire[1] * (float(car.spec["wide"]) + 0.16) - along * 3.0
	car.rotation.y = atan2(along.x, along.z) + 0.06 * signf(along.cross(wire[1]).y)
	car.speed = 9.0
	await wait(0.6)
	check(b.hurt.size() == broken_then, "scraping along a fence does not tear it down")
	# Two wheels are too light for a lamp, and the rider flies.
	g.city.garage.list.append({"kind": "scooter", "color": "a83232", "fuel": 8.0, "engine": 100.0, "tyres": 100.0, "brakes": 100.0, "dents": 0.0, "dirt": 0.0, "km": 0.0, "ups": {}})
	car.speed = 0.0
	g.rides.release(car.global_position + Vector3(0, 0.1, 0) - car.basis.x * 2.0)
	car.global_position = Vector3(1.75, 0.02, 60)
	var bike: CharacterBody3D = g.rides.new_car(g.city.garage.list[-1])
	g.rides.car = bike
	g.rides._drive()
	await wait(0.2)
	var other: Array = run_up.call("lamp")
	bike.global_position = other[2] - other[1] * 3.5
	bike.rotation.y = atan2(other[1].x, other[1].z)
	bike.speed = 11.0
	await wait(0.8)
	check(not b.hurt.get(other[0], {}).get("broken", false) and g.rides.mode == "", "a scooter does not fell a lamp, and its rider is thrown off (%s, %.1f m/s, %.1f m)" % [g.rides.mode, bike.speed, (bike.global_position - other[2]).dot(other[1])])
	await wait(5.0)
	# Mended when nobody is near, and overnight. Nothing of it goes into the save.
	check(not str(gs.city).contains("frail"), "broken things are not saved")
	b.morning()
	check(b.hurt.keys() == [other[0]], "not where a vehicle has been left")
	bike.global_position = car.global_position + Vector3(0, 0, 8)
	b.mend(other[0])
	for i in all.size():  # One of everything, all over the city.
		if i % 60 == 0 and not all[i].is_empty():  # Empty: went with a tile of the island.
			b.hurt[i] = {"broken": false, "taken": 0.0, "at": b.time, "pieces": [], "stand": null}
			b._break(i, all[i], b.hurt[i], Vector3.RIGHT, 10.0, b._stands(all[i]).origin)
	await wait(1.2)
	check(b.pieces.size() <= b.MOST and b.hurt.size() > 8, "never more loose pieces than the computer can bear (%d)" % b.pieces.size())
	var gone: Array = b.hurt.keys()
	b.time += 1000.0
	g.player.global_position = Vector3(1.75, 0.1, 60)
	b._tidy()
	var near: Array = b.hurt.keys()
	check(near.size() < gone.size() and near.all(func(k: int) -> bool: return b._stands(all[k]).origin.distance_to(g.player.global_position) <= b.FAR), "out of sight it is mended (%d of %d)" % [gone.size() - near.size(), gone.size()])
	b.morning()
	check(b.hurt.is_empty() and all.all(func(f: Dictionary) -> bool: return f.is_empty() or (f["node"].visible and f["body"].collision_layer & 1 == 1)), "by morning everything stands again")
	await wait(1.2)
	check(b.pieces.is_empty() or b.pieces.all(func(r: Variant) -> bool: return not is_instance_valid(r) or r.is_queued_for_deletion() or r.has_meta("part")), "and the wreckage is gone")  # What fell off a vehicle is its own.

## Windows, shelters and car windows break. What is thrown at them has to be hard and heavy enough.
func glass() -> void:
	var g := await quiet()
	var b: Node = g.city.breakage
	var l: Node = g.city.lift
	var p: CharacterBody3D = g.player
	g.city.director.gap = 1e9
	load("res://scripts/options.gd").flags["mortal"] = false
	for n: Node3D in g.crowd.strangers:
		n.busy = true
		n.global_position = Vector3(0, -20, 0)
	var all: Array = g.world.frails
	var panes := range(all.size()).filter(func(i: int) -> bool: return all[i]["kind"] == "pane")
	var shops := panes.filter(func(i: int) -> bool: return all[i]["sill"])
	print("      ", panes.size(), " panes, ", shops.size(), " above a wall")
	check(panes.size() > 40 and shops.size() > 25, "windows and shelters of the city are glass that can break")
	# A window with four metres of free ground before it.
	var spot := -1
	var out := Vector3.ZERO
	for i: int in shops:
		var at: Transform3D = all[i]["node"].global_transform
		out = at.basis.z
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = BoxShape3D.new()
		q.shape.size = Vector3(1.0, 1.2, 3.6)
		q.transform = Transform3D(at.basis, at.origin * Vector3(1, 0, 1) + out * 2.3 + Vector3(0, 0.9, 0))
		if str(all[i]["owner"]).begins_with("shop_") and g.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			spot = i
			break
	check(spot >= 0, "a shop window with room before it")
	if spot < 0:
		return
	var f: Dictionary = all[spot]
	var mid: Vector3 = f["node"].global_position
	var throw_it := func(thing: RigidBody3D) -> void:
		thing.global_position = mid * Vector3(1, 0, 1) + out * 2.4 + Vector3(0, 0.5, 0)
		thing.linear_velocity = Vector3.ZERO
		p.global_position = mid * Vector3(1, 0, 1) + out * 2.6 + Vector3(0, 0.1, 0)
		p.velocity = Vector3.ZERO
		await l.pick_up(thing)
		p.global_position = mid * Vector3(1, 0, 1) + out * 2.6 + Vector3(0, 0.1, 0)
		p.model.rotation.y = atan2(-out.x, -out.z)
		await wait(0.3)
		await l.throw()
		await wait(1.2)
	var ball: RigidBody3D = g.world.loose.filter(func(r: RigidBody3D) -> bool: return r.of == "rubber" and not r.has_meta("item"))[0]
	await throw_it.call(ball)
	check(not b.hurt.get(spot, {}).get("broken", false) and (ball.global_position - mid).dot(out) > 0.0, "a ball bounces off (%.1f m before it)" % (ball.global_position - mid).dot(out))
	var crate: RigidBody3D = g.world.loose.filter(func(r: RigidBody3D) -> bool: return not r.has_meta("item") and l.name_of(r) == "the crate" and r.mass <= 12.0)[0]
	var trust: float = gs.trust(f["owner"])
	await throw_it.call(crate)
	var broke: bool = b.hurt.get(spot, {}).get("broken", false)
	check(broke and not f["node"].visible, "a crate goes through it (%.1f m behind)" % -(crate.global_position - mid).dot(out))
	check(gs.trust(f["owner"]) < trust and gs.memory[-1]["id"] == "broke_window", "and the owner knows who threw it")
	if not broke:
		return
	var bits: Array = b.hurt[spot]["pieces"]
	check(bits.size() >= 3 and bits.all(func(r: RigidBody3D) -> bool: return r.mass < 3.0), "%d large pieces fall" % bits.size())
	check(b.hurt[spot]["stump"].get_child_count() == 2, "teeth stay in the frame and splinters on the ground")
	p.global_position = mid * Vector3(1, 0, 1) + out * 0.9 + Vector3(0, 1.2, 0)
	for k in 40:
		p.velocity = -out * 4.0
		p.move_and_slide()
		await physics_frame
	check((p.global_position - mid).dot(out) > 0.0, "nobody climbs in through it (%.1f m before it)" % (p.global_position - mid).dot(out))
	p.global_position = mid + out * 9.0
	check(b.mend(spot) and f["node"].visible and f["body"].collision_layer & 1 == 1, "it can be mended")
	# A car drives through a bus shelter.
	var car: CharacterBody3D = g.rides.car
	for c: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(c)
	var wall: int = panes.filter(func(i: int) -> bool: return all[i]["size"].x > 3.0 and all[i]["owner"] == "")[0]
	var side: Vector3 = all[wall]["node"].global_basis.z
	g.rides._drive()
	await wait(0.2)
	car.global_position = (all[wall]["node"].global_position + side * 6.0) * Vector3(1, 0, 1) + Vector3(0, 0.05, 0)
	car.rotation.y = atan2(-side.x, -side.z)
	car.reset_physics_interpolation()
	car.speed = 9.0
	await wait(0.6)
	check(b.hurt.get(wall, {}).get("broken", false) and car.speed > 5.0, "the glass of a shelter does not stop a car (%.1f m/s)" % car.speed)
	# The windows of the car itself.
	car.speed = 0.0
	car.state.merge({"glass": 100.0, "dents": 0.0, "engine": 100.0}, true)
	car.windows()
	car.take(4.0, Vector3(0, 0.6, 2.0))
	check(car.glazing.visible, "a light crash leaves the windows whole")
	car.take(12.0, Vector3(0, 0.6, 2.0))
	check(not car.glazing.visible, "a hard one breaks them")
	car.dress(Color("33506e"))
	check(not car.glazing.visible, "new paint does not mend them")
	car.state["glass"] = 100.0
	car.windows()
	check(car.glazing.visible and g.city.garage.SERVICE.has("glass"), "the garage does")
	# Many at once.
	car.global_position = Vector3(1.75, 0.02, 60)
	for i: int in panes:
		if not b.hurt.has(i):
			b.hurt[i] = {"broken": false, "taken": 0.0, "at": b.time, "pieces": [], "stand": null}
			b._break(i, all[i], b.hurt[i], -all[i]["node"].global_basis.z, 6.0, all[i]["node"].global_position)
	await wait(0.6)
	check(b.pieces.size() <= b.MOST + b.BITS, "never too many loose pieces (%d)" % b.pieces.size())
	b.morning()
	await wait(0.2)
	check(b.hurt.is_empty() and panes.all(func(i: int) -> bool: return all[i]["node"].visible), "by morning all windows are whole")
	# Older saves do not know the windows of a vehicle.
	check(g.city.garage.list.all(func(s: Dictionary) -> bool: return s.has("glass")), "older vehicles get windows")

## Loose things: weight, stacking, dragging, tipping over and the sound of it.
func heft() -> void:
	var g := await quiet()
	var h: Node = g.city.heft
	var l: Node = g.city.lift
	var p: CharacterBody3D = g.player
	g.city.director.gap = 1e9
	for n: Node3D in g.crowd.strangers:
		n.busy = true
		n.global_position = Vector3(0, -20, 0)
	var crates: Array = g.world.loose.filter(func(b: RigidBody3D) -> bool: return not b.has_meta("item") and l.name_of(b) == "the crate" and b.mass <= l.HEAVY)
	var big: Array = g.world.loose.filter(func(b: RigidBody3D) -> bool: return l.name_of(b) == "the big crate")
	var barrels: Array = g.world.loose.filter(func(b: RigidBody3D) -> bool: return l.name_of(b) == "the barrel")
	var tyres: Array = g.world.loose.filter(func(b: RigidBody3D) -> bool: return l.name_of(b) == "the tyre")
	check(big.size() > 0 and barrels.size() > 0 and tyres.size() > 1, "%d big crates, %d barrels, %d tyres stand outside" % [big.size(), barrels.size(), tyres.size()])
	check((big + barrels + tyres).all(func(b: RigidBody3D) -> bool: return b.global_position.distance_to(b.start.origin) < 0.15 and b.global_basis.y.y > 0.97), "and they stand still and upright")
	crates.sort_custom(func(a: RigidBody3D, b: RigidBody3D) -> bool: return a.tall > b.tall)
	check(crates[0].mass > crates[-1].mass * 1.3, "a larger crate is heavier (%.1f and %.1f kg)" % [crates[0].mass, crates[-1].mass])
	# Three crates on top of each other.
	var set_at := func(b: RigidBody3D, at: Vector3) -> void:
		b.global_transform = Transform3D(Basis.IDENTITY, at + Vector3(0, b.tall * 0.5 + 0.03, 0))
		b.linear_velocity = Vector3.ZERO
		b.angular_velocity = Vector3.ZERO
		b.sleeping = false
	set_at.call(crates[0], LAWN)
	for k in [1, 2]:
		set_at.call(crates[k], LAWN + Vector3(3, 0, k * 1.5))
		await wait(0.3)
		p.global_position = LAWN + Vector3(3, 0.1, k * 1.5 + 0.8)
		await l.pick_up(crates[k])
		p.global_position = LAWN + Vector3(0, 0.1, 0.75 + crates[k].tall * 0.3)
		p.model.rotation.y = PI
		await wait(0.4)
		check(l.spot.prompt_source.call().begins_with("Put it on top"), "number %d goes on top (%s)" % [k + 1, l.spot.prompt_source.call()])
		l.put_down()
		await wait(1.2)
	var stands: bool = crates[1].global_position.y > crates[0].global_position.y + 0.3 and crates[2].global_position.y > crates[1].global_position.y + 0.3
	check(stands, "a tower of three stands (%.2f, %.2f, %.2f m)" % [crates[0].global_position.y, crates[1].global_position.y, crates[2].global_position.y])
	# A tyre thrown at it brings it down. Every throw spins differently and may only shift the top crate, so there are three tries.
	var tries := 0
	while tries < 3 and crates[2].global_position.y >= LAWN.y + 0.95:
		tries += 1
		set_at.call(tyres[0], LAWN + Vector3(3, 0, 0))
		await l.pick_up(tyres[0])
		p.global_position = LAWN + Vector3(0, 0.1, 2.2)
		p.model.rotation.y = PI
		await wait(0.3)
		await l.throw()
		await wait(1.6)
	check(crates[2].global_position.y < LAWN.y + 0.95, "a tyre thrown at it brings the top down (%.2f m, throw %d)" % [crates[2].global_position.y, tries])
	check([crates[0], crates[1], crates[2], tyres[0]].any(func(b: RigidBody3D) -> bool: return b.has_meta("rang")), "and one hears it")
	# Dragging.
	var box: RigidBody3D = big[0]
	var field := LAWN + Vector3(8, 0, 0)
	set_at.call(box, field)
	p.global_position = field + Vector3(0, 0.1, 1.0)
	p.velocity = Vector3.ZERO
	p.yaw = 0.0
	await wait(0.8)
	check(h.near == box and p.focus_prompt == "Drag the big crate", "a big crate can be dragged (%s)" % p.focus_prompt)
	await tap(KEY_E)
	await wait(0.2)
	check(h.held == box, "both hands on it")
	for way: Array in [[KEY_W, -1.0, "pushed"], [KEY_S, 1.0, "pulled"]]:
		var from: Vector3 = box.global_position
		var mine: Vector3 = p.global_position
		key(way[0], true)
		await wait(2.0)
		key(way[0], false)
		await wait(0.3)
		var went: float = (box.global_position.z - from.z) * way[1]
		check(went > 0.8 and went < p.walk_speed * 2.0 * 0.9 and h.held == box, "%s it goes along, slowly (%.1f m, the player %.1f m)" % [way[2], went, absf(p.global_position.z - mine.z)])
		check(box.global_basis.y.y > 0.95, "and does not fall over")
	await tap(KEY_E)
	await wait(0.2)
	check(h.held == null and not p.carrying, "let go")
	check(h.need(box) > h.STRONG * 0.45 and h.need(barrels[0]) < h.STRONG * 0.45, "a child can move a barrel, but not the big crate")
	# A barrel on its side rolls.
	var roll: RigidBody3D = barrels[0]
	roll.global_transform = Transform3D(Basis(Vector3.FORWARD, PI / 2.0), field + Vector3(4, 0.32, 0))
	roll.linear_velocity = Vector3(0, 0, 2.0)
	roll.angular_velocity = Vector3(2.0 / 0.29, 0, 0)
	roll.sleeping = false
	await wait(1.5)
	check(roll.global_position.z - field.z > 1.2, "a barrel on its side rolls (%.1f m)" % (roll.global_position.z - field.z))

## Places, walls and layers change what is heard. Everything is read from the buses, as it is played.
func acoustics() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	var a: Node = g.sound.place
	g.city.director.gap = 1e9
	g.weather.set_to("clear", true)
	for n: Node3D in g.crowd.strangers:
		n.busy = true
		n.global_position = Vector3(0, -20, 0)
	var stand := func(at: Vector3, seconds := 2.6) -> Dictionary:
		p.global_position = at
		p.velocity = Vector3.ZERO
		p.reset_physics_interpolation()
		await wait(seconds)
		return {"kind": a.kind, "wet": a.effect("World", 0).wet, "size": a.effect("World", 0).room_size, "slap": a.effect("Steps", 1).tap1_level_db, "tone": a.effect("Outside", 0).cutoff_hz}
	var middle := func(r: Rect2) -> Vector3: return Vector3(r.get_center().x, 0.1, r.get_center().y)
	# Rooms.
	var kinds := {}
	for r: Rect2 in g.world.rooms:
		var k: String = a.room_kind(r)
		kinds[k] = int(kinds.get(k, 0)) + 1
	print("      ", kinds)
	check(["small", "room", "hall", "masjid", "stair", "court"].all(func(k: String) -> bool: return kinds.has(k)), "small rooms, halls, the masjid, stairwells and courts are told apart")
	var heard := {}
	heard["field"] = await stand.call(Vector3(-60, 0.1, 60))
	heard["masjid"] = await stand.call(Vector3(19, 0.1, -15))
	for k: String in ["small", "room", "hall", "stair"]:
		heard[k] = await stand.call(middle.call(g.world.rooms.filter(func(r: Rect2) -> bool: return a.room_kind(r) == k)[0]))
	heard["under"] = await stand.call(Vector3(-27.5, 0.1, 39.5))
	# The narrowest place of the city, found on a grid.
	var best := Vector3.ZERO
	var score := 0.0
	for x in range(-200, 200, 9):
		for z in range(-200, 140, 9):
			var at := Vector3(x, 0.1, z)
			if a.room_at(at).has_area() or g.world.blocks.any(func(b: Dictionary) -> bool: return absf(b["at"].x - x) < b["size"].x / 2.0 + 0.6 and absf(b["at"].z - z) < b["size"].z / 2.0 + 0.6) or not g.world.water_at(at).is_empty():
				continue
			a.narrow = 0.0
			a._look_around(at)
			a._look_around(at)
			if a.cover == 0.0 and a.narrow > score:
				score = a.narrow
				best = at
	heard["street"] = await stand.call(best)
	print("      narrowest at ", best, " ", score)
	for k: String in heard:
		print("      %-7s %s" % [k, heard[k]])
	check(heard.keys().all(func(k: String) -> bool: return heard[k]["kind"] == k), "every place is known for what it is")
	check(heard["field"]["wet"] < 0.01 and heard["field"]["slap"] < -50.0, "an open field gives no echo")
	check(heard["small"]["wet"] < heard["room"]["wet"] and heard["room"]["wet"] < heard["hall"]["wet"] and heard["hall"]["wet"] < heard["masjid"]["wet"] and heard["small"]["size"] < heard["masjid"]["size"] - 0.4, "the larger the room, the longer it answers")
	check(heard["street"]["slap"] > -30.0 and heard["under"]["wet"] > heard["street"]["wet"], "walls of a narrow street answer, and a bridge overhead more so")
	check(heard["room"]["tone"] < 1200.0 and heard["field"]["tone"] > 12000.0, "the city is dull indoors and clear outside")
	# No jump on the way from the field to the masjid.
	await stand.call(Vector3(-60, 0.1, 60))
	p.global_position = Vector3(19, 0.1, -15)
	var most := 0.0
	var was: float = a.effect("World", 0).wet
	for i in 150:
		await process_frame
		most = maxf(most, absf(a.effect("World", 0).wet - was))
		was = a.effect("World", 0).wet
	check(most < 0.02 and was > 0.2, "one place blends into the next (largest step %.3f)" % most)
	await stand.call(Vector3(5, 0.1, 9), 2.2)
	await cars_leave(g)
	# Walls. What really comes out is recorded and measured: how loud it is, and how much of it lies above 1000 Hz.
	var tape := AudioEffectCapture.new()
	tape.buffer_length = 4.0
	AudioServer.add_bus_effect(0, tape)
	for h: Node in get_nodes_in_group("hum"):
		h.stop()
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Ambience"), true)
	var listen := func(id: String, at: Vector3) -> Array:
		seed(5)  # The same recording at the same pitch each time.
		g.sound.last.clear()
		g.sound.left.clear()
		tape.clear_buffer()
		g.sound.play(id, at, 6.0)
		var until := Time.get_ticks_msec() + 900
		while Time.get_ticks_msec() < until:
			await process_frame
		var low := 0.0
		var all := 0.0
		var high := 0.0
		for v: Vector2 in tape.get_buffer(tape.get_frames_available()):
			var x := (v.x + v.y) / 2.0
			low = lerpf(low, x, 0.13)  # One pole at about 1000 Hz.
			all += x * x
			high += (x - low) * (x - low)
		return [linear_to_db(sqrt(all) + 1e-6), high / (all + 1e-12)]
	var inside := Vector3(19, 0.1, -15)
	await stand.call(inside, 1.0)
	for h: Node in get_nodes_in_group("hum"):
		h.stop()
	check(a.behind(inside + Vector3(3, 1, 0)) == 0.0 and a.behind(inside + Vector3(0, 1, 12)) > 0.6, "a wall stands between the prayer hall and the street, and none within the hall")
	var out := inside + Vector3(0, 1, 9.0)
	var veiled: Array = await listen.call("crash", out)
	a.player = null  # Without a listener no wall is felt: the same sound at the same place, unhindered.
	var free: Array = await listen.call("crash", out)
	a.player = p
	print("      without the wall %.1f dB, %.3f high; behind it %.1f dB, %.3f high" % [free[0], free[1], veiled[0], veiled[1]])
	check(veiled[0] < free[0] - 5.0 and veiled[1] < free[1] * 0.5, "a sound behind the wall is softer and duller")
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Ambience"), false)
	AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	# An open door lets the street in.
	var door: Node3D = null
	for id: String in g.world.doors:
		var d: Node3D = g.world.doors[id]
		if not d.automatic and d.locked() == "" and (door == null or d.global_position.distance_to(Vector3(-18, 0, -14)) < door.global_position.distance_to(Vector3(-18, 0, -14))) and a.room_at(d.global_position).has_area():
			door = d
	var beside: Vector3 = door.global_position + (middle.call(a.room_at(door.global_position)) - door.global_position).limit_length(1.5)
	if door.is_open:
		door.toggle()
	var shut: Dictionary = await stand.call(beside)
	var closed: float = a.goal["loss"]
	door.toggle()
	var open: Dictionary = await stand.call(beside)
	check(open["tone"] > shut["tone"] * 1.8 and a.goal["loss"] < closed - 1.0, "an open door lets the street in (%d Hz to %d Hz)" % [shut["tone"], open["tone"]])
	door.toggle()
	# Outside, a house between you and an engine takes the edge off it, and the change is smooth.
	var house := {}
	for b: Dictionary in g.world.blocks:
		if b["size"].x > 9.0 and b["size"].x < 22.0 and b["size"].y > 7.0 and absf(b["at"].x) < 85.0 and absf(b["at"].z) < 85.0:
			house = b
	var west: Vector3 = house["at"] - Vector3(house["size"].x / 2.0 + 2.0, -0.1, 0)
	var east: Vector3 = house["at"] + Vector3(house["size"].x / 2.0 + 2.0, 0.6, 0)
	var hum: AudioStreamPlayer3D = g.world.traffic.cars.map(func(c: Dictionary) -> Array: return c["node"].find_children("*", "AudioStreamPlayer3D", false, false)).filter(func(e: Array) -> bool: return not e.is_empty())[0][0]
	var old: Node = hum.get_parent()
	old.remove_child(hum)
	g.add_child(hum)
	hum.play()
	hum.global_position = west + Vector3(0, 0.5, 3)
	await stand.call(west, 1.6)
	var clear: float = hum.attenuation_filter_cutoff_hz
	hum.global_position = east
	var step := 0.0
	var last := clear
	for i in 150:
		await process_frame
		step = maxf(step, absf(hum.attenuation_filter_cutoff_hz - last))
		last = hum.attenuation_filter_cutoff_hz
	print("      engine: %d Hz in view, %d Hz behind the house, largest step %d Hz, bus %s, %d engines" % [clear, last, step, hum.bus, a.hums.size()])
	check(clear > 4000.0 and last < 1500.0 and step < clear * 0.25 and hum.bus == &"World", "an engine behind a house is muffled, little by little")
	hum.queue_free()

## What the sound costs on a street at noon, with its traffic and its people, and in the masjid. Run it alone for a true number.
func sound_cost(g: Node3D) -> void:
	var p: CharacterBody3D = g.player
	var a: Node = g.sound.place
	var l: Node = g.sound.layers
	var hour: float = clock.hour
	clock.hour = 12.0
	var cost := {}
	for spot: Array in [["street", Vector3(5, 0.1, 9)], ["masjid", Vector3(19, 0.1, -15)]]:
		p.global_position = spot[1]
		p.velocity = Vector3.ZERO
		await wait(1.5)
		var from := Time.get_ticks_usec()
		for i in 200:
			a.feel()
		var felt := (Time.get_ticks_usec() - from) / 200.0
		from = Time.get_ticks_usec()
		for i in 200:
			g.sound._listen()
		var listened := (Time.get_ticks_usec() - from) / 200.0
		from = Time.get_ticks_usec()
		for i in 200:
			a._process(0.0)
			l._process(0.0)
			g.sound._process(0.0)
		cost[spot[0]] = {"places": felt, "layers": listened, "each frame": (Time.get_ticks_usec() - from) / 200.0,
			"cars": g.world.traffic.cars.size(), "people within 45 m": g.crowd.everyone().filter(func(n: Node3D) -> bool: return n.visible and n.global_position.distance_to(p.global_position) < 45.0).size()}
		print("      microseconds, places and layers 4 times a second, %s: %s" % [spot[0], cost[spot[0]]])
	clock.hour = hour
	check(cost.values().all(func(c: Dictionary) -> bool: return c["places"] + c["layers"] < 3000.0 and c["each frame"] < 400.0), "listening costs next to nothing")

## Rain on what is above, tyres by ground and speed, wind by height, people by number, the city by the hour.
func layers_heard() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	g.city.director.gap = 1e9
	load("res://scripts/options.gd").flags["mortal"] = false
	await sound_cost(g)
	for n: Node3D in g.crowd.strangers:
		n.busy = true
		n.global_position = Vector3(0, -20, 0)
	g.weather.set_to("clear", true)
	var stand := func(at: Vector3, seconds: float) -> void:
		p.global_position = at
		p.velocity = Vector3.ZERO
		p.reset_physics_interpolation()
		await wait(seconds)
	var a: Node = g.sound.place
	var l: Node = g.sound.layers
	var loud := func(id: String) -> float: return g.sound.loops[id].volume_db if g.sound.loops[id].playing else -60.0
	check(l.LOOPS.keys().all(func(id: String) -> bool: return AudioServer.get_bus_index(l.LOOPS[id][0]) > 0 and g.sound.loops[id].bus == StringName(l.LOOPS[id][0])), "every layer plays on its own bus")
	check(["roof", "tyre", "gust"].all(func(id: String) -> bool: return g.sound.loops[id].stream.loop_mode == AudioStreamWAV.LOOP_FORWARD and g.sound.loops[id].stream.get_length() > 5.0), "the layers go round without an end")
	check(loud.call("roof") < -50.0 and loud.call("metal") < -50.0 and loud.call("brolly") < -50.0, "no rain, no drops")
	g.weather.set_to("storm", true)
	await stand.call(Vector3(-60, 0.1, 60), 3.0)
	check(loud.call("rain") > -8.0 and loud.call("roof") < -45.0, "in the open the rain itself is heard")
	g.city.bag.add("umbrella")  # One that is not there cannot stay in the hand.
	p.shelter(true)
	await wait(3.0)
	check(p.holds_brolly() and loud.call("brolly") > -12.0, "and drops on the umbrella (%.0f dB)" % loud.call("brolly"))
	var shop: Rect2 = g.world.rooms.filter(func(r: Rect2) -> bool: return a.room_kind(r) == "room" and r.position.x > -400.0)[0]
	await stand.call(Vector3(shop.get_center().x, 0.1, shop.get_center().y), 3.5)
	check(loud.call("roof") > -10.0 and loud.call("brolly") < -30.0 and loud.call("rain") < -5.0, "under a roof it drums above (%.0f dB)" % loud.call("roof"))
	# Beside a road the tyres of others pass, and may be gone at any moment.
	await stand.call(Vector3(5, 0.1, 9), 1.0)
	var rolling := false
	for i in 40:
		rolling = rolling or l.passing.any(func(one: Dictionary) -> bool: return one["p"].playing and one["p"].volume_db > -30.0)
		await wait(0.25)
	check(rolling, "tyres of passing cars are heard")
	await cars_leave(g)
	# At the wheel.
	var car: CharacterBody3D = g.rides.car
	g.rides._drive()
	await wait(3.5)
	check(a.kind == "cabin" and loud.call("metal") > -10.0 and loud.call("roof") < -30.0, "in the car it drums on the metal (%.0f dB)" % loud.call("metal"))
	for c: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(c)
	var roll := func(at: Vector3, seconds := 2.6) -> Dictionary:
		car.global_position = at
		car.rotation.y = 0.0
		car.slip = 0.0
		var rough := 0.0
		var under := {}
		for i in int(seconds * 60.0):
			car.speed = 11.0
			await physics_frame
			under[g.world.ground.at(p.global_position)] = true
			rough = maxf(rough, l.amount["tyre_rough"])
		return {"under": under.keys(), "most rough": rough, "tyre": l.amount["tyre"], "wet": l.amount["tyre_wet"], "rough": l.amount["tyre_rough"], "speed": l.speed}
	var road := Vector3(1.75, 0.1, 20)
	var rainy: Dictionary = await roll.call(road)
	g.weather.set_to("clear", true)
	var dry: Dictionary = await roll.call(road)
	var field: Dictionary = await roll.call(Vector3(-60, 0.1, 45))
	print("      tyres: wet road ", rainy, " dry road ", dry, " field ", field)
	check(rainy["wet"] > 0.15 and dry["wet"] < 0.01 and dry["tyre"] > 0.2 and dry["most rough"] == 0.0 and field["most rough"] > 0.15, "tyres hiss on wet roads, hum on dry ones and crunch on the field")
	car.speed = 0.0
	g.rides._stop_driving()
	await wait(0.5)
	# Height, people, hours.
	p.set_physics_process(false)
	await stand.call(Vector3(-60, 0.1, 60), 1.5)
	var down: float = l.amount["gust"]
	await stand.call(Vector3(-60, 45.0, 60), 1.5)
	check(down < 0.05 and l.amount["gust"] > 0.2 and l.high > 0.6, "wind grows with height (%.2f to %.2f)" % [down, l.amount["gust"]])
	p.set_physics_process(true)
	await stand.call(Vector3(-60, 0.1, 60), 1.0)
	var alone: float = l.amount["murmur"]
	var folk: Array = g.crowd.strangers.slice(0, 9)
	for i in folk.size():
		folk[i].visible = true
		folk[i].global_position = p.global_position + Vector3(4, 0, 0).rotated(Vector3.UP, i * 0.7)
	await wait(0.6)
	check(alone < 0.02 and l.amount["murmur"] > 0.5, "nine people around you murmur, an empty lawn does not (%.2f)" % l.amount["murmur"])
	for n: Node3D in folk:
		n.global_position = Vector3(0, -20, 0)
	clock.hour = 8.0
	await wait(0.6)
	var morning: float = g.sound.goals["city"]
	clock.hour = 3.0
	await wait(0.6)
	check(morning > g.sound.goals["city"] + 8.0 and g.sound.goals["far"] > -25.0, "the city sleeps at night, and is still there far off")
	clock.hour = 6.9
	# The city makes room for a voice and for what happens close by.
	var gain := func(bus: String) -> float: return a.effect(bus, 0 if bus == "Ambience" else 2).volume_db
	await wait(3.0)
	check(gain.call("Ambience") > -0.5 and gain.call("World") > -0.5, "nobody speaks, nothing steps back")
	a.speech.line("Shopkeeper", "He smiles. \"The bread is still warm. Take two.\"")
	await wait(1.2)
	var low: float = gain.call("Ambience")
	check(low < -5.5 and gain.call("World") < -3.0, "the city steps back for a voice (%.1f dB)" % low)
	a.speech.hush()
	await wait(0.3)
	var soon: float = gain.call("Ambience")
	await wait(3.5)
	check(soon < -4.0 and gain.call("Ambience") > -0.6, "and comes back slowly")
	g.sound.play("crash", p.global_position + Vector3(4, 1, 0))
	await wait(0.4)
	var dip: float = gain.call("Ambience")
	await wait(4.0)
	g.sound.step_at(p.global_position + Vector3(2, 0, 0))
	await wait(0.4)
	check(dip < -2.0 and dip > -4.0 and gain.call("Ambience") > -0.6, "a crash close by takes a little of it away, a step does not (%.1f dB)" % dip)
	# Nothing sounds the same twice in a row.
	var same := []
	g.sound.left.clear()
	g.sound.last.clear()
	var beyond := []
	for id: String in g.sound.banks:
		var many: int = g.sound.banks[id].size()
		var before := [-1, 0.0]
		var heard := {}
		for i in many * 6:
			g.sound.play(id)
			var one: Array = g.sound.last[id]
			if (many > 1 and one[0] == before[0]) or absf(one[1] - before[1]) < 0.004:
				same.append(id)
			if absf(one[1] - 1.0) > 0.12:
				beyond.append(id)
			before = one
			heard[one[0]] = true
			if i == many - 1 and heard.size() < many:
				same.append(id)
	check(same.is_empty() and beyond.is_empty(), "no sound plays twice alike in a row, and none is bent far (%s %s)" % [same, beyond])
## Floating and sinking, the current, splashes, wakes, and how a boat gathers and loses speed.
func waters() -> void:
	var g := await quiet()
	var w: Node = g.city.water
	g.city.gusts.process_mode = Node.PROCESS_MODE_DISABLED  # Only the water moves things here.
	var l: Node = g.city.lift
	var p: CharacterBody3D = g.player
	g.city.director.gap = 1e9
	load("res://scripts/options.gd").flags["mortal"] = false
	var named := func(id: String) -> Array: return g.world.loose.filter(func(b: RigidBody3D) -> bool: return l.name_of(b) == id)
	var drop := func(b: RigidBody3D, at: Vector3) -> void:
		b.global_transform = Transform3D(Basis.IDENTITY, at)
		b.linear_velocity = Vector3.ZERO
		b.angular_velocity = Vector3.ZERO
		b.sleeping = false
	p.global_position = Vector3(-10, 0.1, 96)
	var crate: RigidBody3D = named.call("the crate")[0]
	var ball: RigidBody3D = named.call("the ball")[0]
	var barrel: RigidBody3D = named.call("the barrel")[0]
	var tyre: RigidBody3D = named.call("the tyre")[0]
	var pots: RigidBody3D = g.world.loose.filter(func(b: RigidBody3D) -> bool: return b.has_meta("item") and b.get_meta("item") == "pots")[0]
	var x := -30.0
	for b: RigidBody3D in [crate, ball, barrel, tyre, pots]:
		drop.call(b, Vector3(x, 0.9, 118))
		x += 4.0
	await wait(1.1)
	check(w.rings.any(func(r: MeshInstance3D) -> bool: return r.visible), "a splash and rings where something falls in")
	await wait(5.0)
	var level := -0.6
	check([crate, ball, barrel].all(func(b: RigidBody3D) -> bool: return absf(b.global_position.y - level) < b.tall * 0.6 + 0.1), "wood, a ball and an empty barrel float (%.2f, %.2f, %.2f m)" % [crate.global_position.y - level, ball.global_position.y - level, barrel.global_position.y - level])
	check([tyre, pots].all(func(b: RigidBody3D) -> bool: return b.global_position.y < level - 1.2), "a tyre and pots go to the bottom (%.2f, %.2f m)" % [tyre.global_position.y - level, pots.global_position.y - level])
	check([crate, ball, barrel].all(func(b: RigidBody3D) -> bool: return b.linear_velocity.length() < 1.2 and b.angular_velocity.length() < 2.5), "and they lie calmly on the waves")
	# The current: fast in the middle, slow at the bank.
	drop.call(crate, Vector3(-30, -0.5, 122))
	drop.call(ball, Vector3(-30, -0.5, 101.5))
	await wait(6.0)
	check(crate.global_position.x > -29.0 and crate.global_position.x - ball.global_position.x > 0.6, "the current takes them along, faster in the middle (%.1f and %.1f m)" % [crate.global_position.x + 30.0, ball.global_position.x + 30.0])
	p.global_position = Vector3(-10, -1.6, 122)
	p.velocity = Vector3.ZERO
	await wait(4.0)
	check(p.swimming and p.global_position.x > -9.2, "and a swimmer too (%.1f m)" % (p.global_position.x + 10.0))
	p.yaw = PI / 2.0
	key(KEY_W, true)
	await wait(4.0)
	var before: float = p.global_position.x
	await wait(2.0)
	key(KEY_W, false)
	check(p.global_position.x < before - 1.0, "who can still swim against it (%.1f m)" % (before - p.global_position.x))
	# Wreckage.
	var b: Node = g.city.breakage
	var all: Array = g.world.frails
	p.global_position = Vector3(-10, 0.1, 96)
	for kind: String in ["wood", "rail"]:
		var i: int = range(all.size()).filter(func(k: int) -> bool: return all[k]["kind"] == kind)[0]
		b.hurt[i] = {"broken": false, "taken": 0.0, "at": b.time, "pieces": [], "stand": null}
		b._break(i, all[i], b.hurt[i], Vector3.RIGHT, 1.0, all[i]["node"].global_position)
		await wait(0.3)
		var bit: RigidBody3D = b.hurt[i]["pieces"][0]
		drop.call(bit, Vector3(10, 0.2, 120))
		await wait(4.0)
		var y: float = bit.global_position.y
		check(y > level - 0.35 if kind == "wood" else y < level - 1.0, "%s of a broken fence %s (%.2f m)" % [kind, "floats" if kind == "wood" else "sinks", y - level])
	# A boat gathers speed, and the water stops it.
	var boats: Node = g.city.boats
	boats._board(boats.boats[0])
	await wait(0.3)
	var n: CharacterBody3D = boats.boats[0]["node"]
	n.global_position = Vector3(-60, n.global_position.y, 122)
	n.rotation.y = PI / 2.0
	n.reset_physics_interpolation()
	key(KEY_W, true)
	await wait(1.0)
	var early: float = boats.speed
	await wait(8.0)
	var late: float = boats.speed
	key(KEY_W, false)
	check(early < 3.2 and late > 7.5 and late <= boats.TOP + 0.1, "a boat gathers speed (%.1f, then %.1f m/s)" % [early, late])
	check(w.foam.size() == 3 and w.foam.all(func(f: CPUParticles3D) -> bool: return f.emitting), "and leaves a wake")
	await wait(1.0)
	var first: float = late - boats.speed
	await wait(5.0)
	check(boats.speed < 2.6 and first > 1.2, "the water takes the speed off, at first quickly (%.1f in the first second, %.1f left)" % [first, boats.speed])
	check(absf(n.global_position.y - level) < 0.4, "and it lies on the water")

## What a storm does to light things, and what it leaves alone.
func windy() -> void:
	var g := await quiet()
	var w: Node = g.city.gusts
	var l: Node = g.city.lift
	var p: CharacterBody3D = g.player
	g.city.director.gap = 1e9
	var named := func(id: String) -> RigidBody3D: return g.world.loose.filter(func(b: RigidBody3D) -> bool: return l.name_of(b) == id)[0]
	var ball: RigidBody3D = named.call("the ball")
	var cone: RigidBody3D = named.call("the cone")
	var crate: RigidBody3D = named.call("the crate")
	var big: RigidBody3D = named.call("the big crate")
	var things := [ball, cone, crate, big]
	var lay := func() -> void:
		for i in 4:
			things[i].global_transform = Transform3D(Basis.IDENTITY, LAWN + Vector3(8.0 + i * 1.6, things[i].tall * 0.5 + 0.05, 4))
			things[i].linear_velocity = Vector3.ZERO
			things[i].angular_velocity = Vector3.ZERO
			things[i].sleeping = false
	var went := func() -> Array: return range(4).map(func(i: int) -> float: return (things[i].global_position - LAWN - Vector3(8.0 + i * 1.6, 0, 4)).slide(Vector3.UP).length())
	p.global_position = LAWN + Vector3(10, 0.1, 10)
	g.weather.process_mode = Node.PROCESS_MODE_DISABLED
	for calm in [true, false]:
		g.nature.wind = Vector3(0.0, 0.35 if calm else 1.5, -1.0)
		lay.call()
		await wait(1.0)
		var from: Array = went.call()
		await wait(7.0)
		var d: Array = went.call()
		if calm:
			check(range(4).all(func(i: int) -> bool: return d[i] < 0.6), "on a calm day all stays where it is (%.2f, %.2f, %.2f, %.2f m)" % d)
		else:
			check(d[0] > 3.0, "a storm rolls the ball away (%.1f m)" % d[0])
			check(d[1] > 0.3 and d[2] < d[1] and d[2] < 2.0 and d[3] < 0.3, "it takes a cone along too, a crate hardly moves, and the big crate stays (%.2f, %.2f, %.2f m)" % [d[1], d[2], d[3]])
	p.global_position = LAWN + Vector3(200, 0.1, 0)
	w.turn = 599
	await wait(0.1)
	check(ball.global_position.distance_to(ball.start.origin) < 1.0, "what was blown away is back where it belongs, once nobody is near")
	p.global_position = LAWN + Vector3(10, 0.1, 10)
	# In the lee of a wall.
	var wall: StaticBody3D = g.world.Kit.block(g.world, Vector3(4, 3, 0.3), LAWN + Vector3(8, 1.5, 5.5))
	lay.call()
	w.open.clear()  # It was carried here, not blown.
	await wait(5.0)
	check(went.call()[0] < 1.5, "behind a wall the ball is sheltered (%.2f m)" % went.call()[0])
	wall.queue_free()
	# Walking against it.
	var took := []
	for yaw: float in [0.0, PI]:  # With the wind, and against it.
		p.global_position = LAWN + Vector3(-6, 0.1, 0)
		p.velocity = Vector3.ZERO
		p.yaw = yaw
		await wait(0.2)
		var start: Vector3 = p.global_position
		w.time = 0.0  # The same gusts both times.
		g.nature.blown = 0.0
		key(KEY_W, true)
		await wait(3.0)
		key(KEY_W, false)
		took.append(p.global_position.distance_to(start))
		await wait(0.4)
	check(took[0] > took[1] + 0.1 and took[1] > took[0] * 0.6, "walking against a storm is slower (%.2f and %.2f m)" % took)
	g.weather.process_mode = Node.PROCESS_MODE_INHERIT

## Tyres, springs, gears and parts of a vehicle.
## Traffic is made of people: habits, giving way, overtaking, and what they do after a hit. And people on foot who are struck.
func tempers() -> void:
	var g := await quiet()
	var t: Node3D = g.world.traffic
	var car: CharacterBody3D = g.rides.car
	var nerve: Node = g.city.nerve
	var Roads: GDScript = load("res://scripts/world/roads.gd")
	g.city.director.gap = 1e9
	g.weather.set_to("clear")
	load("res://scripts/options.gd").flags["mortal"] = false
	var clear := func() -> void:
		for c: Dictionary in t.cars.duplicate():
			t.remove_car(c)
		nerve.chasing.clear()
	clear.call()
	for n: Node3D in g.crowd.strangers:
		n.busy = true
		n.global_position = Vector3(0, -20, 0)
	# The longest straight road of the old city.
	var a := Vector2i.ZERO
	var b := Vector2i.ZERO
	var long := 0.0
	for e: Array in Roads.edges():
		if Roads.open(e[0], e[1]) and not Roads.bridge(e[0], e[1]) and Roads.length(e[0], e[1]) > long and Roads.at(e[0]).length() < 260.0:
			long = Roads.length(e[0], e[1])
			a = e[0]
			b = e[1]
	var put := func(s: float, back := false) -> void:
		var d: Vector3 = Roads.heading(a, b, s)
		car.global_position = Roads.lane(a, b, s) + Vector3(0, 0.02, 0)
		car.rotation.y = atan2(d.x, d.z) + (PI if back else 0.0)
		car.speed = 0.0
		car.slip = 0.0
		car.spin = 0.0
		car.state.merge({"fuel": 30.0, "engine": 100.0, "dents": 0.0, "steering": 100.0, "tyres": 100.0}, true)
		car.reset_physics_interpolation()
	car.global_position = Roads.lane(a, b, long * 0.5) + Vector3(0, 0.02, 0)
	if car.state.is_empty():
		car.state = g.city.garage.new_state("hatch", "33506e", true)
	g.rides._drive()
	await wait(0.2)
	# No two alike.
	var paces := {}
	for i in 12:
		paces[snappedf(t._habit("car")["pace"], 0.01)] = true
	check(paces.size() > 5, "no two drivers are alike (%d kinds in 12)" % paces.size())
	# My car stands in the lane: the one behind waits a little and goes round.
	put.call(long * 0.4)
	var c: Dictionary = t.add_car("car", Color("33506e"), a, b, 2.0)
	c["habit"]["bold"] = 0.9
	var out := 0.0
	var past := false
	var close := 99.0
	for i in 60 * 22:
		await physics_frame
		car.speed = 0.0
		out = minf(out, c["aside"])
		close = minf(close, c["node"].global_position.distance_to(car.global_position))
		if c["curve"] == null and c["a"] == a and float(c["s"]) > long * 0.4 + 7.0:
			past = true
			break
	check(past and out < -2.0 and close > 1.9, "a driver goes round a car that stands in the road (%.1f m over, %.1f m away, road %.0f m)" % [out, close, long])
	# I come up fast from behind: it moves over.
	clear.call()
	c = t.add_car("car", Color("33506e"), a, b, long * 0.45)
	c["habit"]["bold"] = 0.2
	put.call(long * 0.45 - 22.0)
	var over := 0.0
	for i in 100:
		await physics_frame
		car.speed = maxf(car.speed, 11.0) if i < 60 else 7.0
		over = maxf(over, c["aside"])
	check(over > 0.3, "who is in front moves over when the player comes from behind (%.2f m)" % over)
	# Hit from behind. The calm one gets over it and drives on.
	clear.call()
	nerve.always = "calm"
	c = t.add_car("car", Color("33506e"), a, b, long * 0.4)
	c["dwell"] = 1.0
	put.call(long * 0.4 - 8.0)
	car.speed = 13.0
	var was: int = g.rides.marks.laid
	await wait(1.0)
	car.speed = 0.0
	check(c.has("mood") and c["mood"] == "wary", "a driver who was hit remembers it (%s)" % str(c.get("mood", "")))
	check(float(g.city.wreck.others[c["node"]]["dents"]) < 50.0, "one blow is one blow (%d dents)" % int(g.city.wreck.others[c["node"]]["dents"]))
	check(g.rides.marks.laid > was, "a shoved car leaves marks on the road (%d)" % (g.rides.marks.laid - was))
	var from: Vector3 = c["node"].global_position
	await wait(6.0)
	check(is_instance_valid(c["node"]) and c["node"].global_position.distance_to(from) > 8.0, "and drives on after the fright (%.1f m)" % c["node"].global_position.distance_to(from))
	# The angry one comes after me.
	clear.call()
	nerve.always = "angry"
	c = t.add_car("car", Color("7a2f34"), a, b, long * 0.4)
	c["dwell"] = 1.0
	put.call(long * 0.4 - 8.0)
	car.speed = 13.0
	await wait(0.9)
	car.speed = 0.0
	check(c["mood"] == "angry", "another one loses their temper")
	put.call(long * 0.4 + 26.0)
	car.state["dents"] = 0.0
	var rams := 0
	for i in 60 * 14:
		await physics_frame
		if c.has("chase"):
			rams = maxi(rams, int(c["chase"]["rams"]))
		if rams > 0:
			break
	check(rams > 0 and float(car.state["dents"]) > 0.5, "and rams the player (%d times, dents %.1f)" % [rams, float(car.state["dents"])])
	# Away from it: it gives up and is part of the traffic again.
	nerve.always = "calm"
	car.global_position += Vector3(0, 0, 85)
	for i in 60 * 26:
		await physics_frame
		car.speed = 0.0
		if not c.has("chase"):
			break
	check(not c.has("chase") and nerve.chasing.is_empty(), "in the end it goes back to its lane")
	await wait(3.0)
	check(is_instance_valid(c["node"]) and (not c.has("knock") or (c["knock"][0] as Vector3).length() < 2.0), "and drives like the others")
	# A slide that is held with the accelerator, and caught with the wheel.
	clear.call()
	car.ground_at = func(_p: Vector3) -> String: return "asphalt"
	car.spec = car.spec.duplicate()
	car.spec["model"] = "sport"  # Pulled by its back wheels. With front wheels alone nobody holds a slide by power.
	car.global_position = Vector3(1.75, 0.02, 200)
	car.rotation.y = PI
	car.speed = 16.0
	key(KEY_A, true)
	key(KEY_SPACE, true)
	await wait(0.45)
	key(KEY_SPACE, false)
	key(KEY_W, true)
	var held := 0
	var most := 0.0
	for i in 90:
		await physics_frame
		most = maxf(most, absf(car.slip) / maxf(absf(car.speed), 1.0))
		held += 1 if absf(car.slip) > absf(car.speed) * 0.12 else 0
	check(held > 50 and most < 0.9, "the back hangs out as long as one keeps the power on (%.1f s, %.0f degrees)" % [held / 60.0, rad_to_deg(atan(most))])
	key(KEY_A, false)
	key(KEY_D, true)
	var calm := 0
	while absf(car.slip) > 0.6 and calm < 120:
		await physics_frame
		calm += 1
	key(KEY_D, false)
	key(KEY_W, false)
	check(calm < 45, "steering into the slide catches it (%.1f s)" % (calm / 60.0))
	car.speed = 0.0
	# On foot: the same blow, three kinds of people.
	await wait(0.2)
	g.rides._stop_driving()
	await wait(0.5)
	g.player.global_position = Vector3(6.5, 0.1, 60)
	var man: Node3D = g.crowd.strangers.filter(func(n: Node3D) -> bool: return n.visible and not g.actions.is_child(n) and not n.has_meta("post") and str(n.model.get_meta("kind")) != "elder")[0]
	for how: String in ["run", "fight"]:
		nerve.always = how
		man.busy = false
		man.rest_pose = ""
		g.player.global_position = Vector3(6.5, 0.1, 60)
		man.global_position = g.player.global_position + Vector3(0, 0, 1.2)
		await g.fight._wrong(man, "strike")
		await wait(0.3)
		if how == "run":
			check(g.fight.foe == null and man.pace > 3.0, "one who is struck runs away")
			await wait(4.0)
			check(man.global_position.distance_to(g.player.global_position) > 7.0, "and gets away (%.1f m)" % man.global_position.distance_to(g.player.global_position))
		else:
			check(g.fight.foe == man, "another one fights back")
			g.fight._end("left")
	nerve.always = ""
	var kinds := {}
	for n: Node3D in g.crowd.strangers:
		if not g.actions.is_child(n):
			kinds[nerve.of(n)] = int(kinds.get(nerve.of(n), 0)) + 1
	check(kinds.size() == 3, "the city has all kinds of people (%s)" % str(kinds))
	# Every vehicle goes the same way: dents, smoke, black smoke, flames, explosion.
	load("res://scripts/options.gd").flags["mortal"] = false
	if g.rides.mode == "drive":
		g.rides._stop_driving()
	g.world.traffic.set_process(true)
	var w: Node = g.city.wreck
	var road: Node3D = g.world.traffic
	var legs: Array = road.BUS_ROUTE
	for i in 7:
		var kind: String = ["bus", "car", "van", "truck", "pickup", "sport", "tuktuk"][i]
		road.add_car(kind, Color("4f7a8c"), legs[i], legs[i + 1], 6.0)
	var some := {}
	for z: Dictionary in g.world.traffic.cars:
		if not z.has("chase") and not some.has(z["kind"]):
			some[z["kind"]] = [z["node"], z, z["kind"]]
	var still: Dictionary = g.world.parked_cars[0]
	some["parked"] = [still["node"], {}, still["kind"]]
	var seen := {}
	for k: String in some:
		var v: Array = some[k]
		seen[k] = [Vector3(v[0].global_position)]
		g.player.global_position = Vector3(v[0].global_position) + Vector3(0, 0.1, 20)
		for blow in 3:
			w.dent(v[0], v[1], Vector3(0, 0.7, 1.5), 12.0, v[2])
			w._mind_others(0.01)
			seen[k].append(w.others[v[0]]["stage"])
	check(some.size() == 8 and seen.values().all(func(a: Array) -> bool: return a.slice(1) == [0, 1, 3]), "all vehicles: dents, then smoke, then flames (%s)" % [seen.keys()])
	check(w.lost(still["node"]), "nobody gets into a burning vehicle")
	g.player.global_position = LAWN
	await wait(3.0)
	check(some.values().all(func(v: Array) -> bool: return v[1].is_empty() or float(v[1]["v"]) == 0.0), "a burning vehicle stands still")
	for k: String in some:
		if w.others.has(some[k][0]):
			w.others[some[k][0]]["burning"] = 0.05
	await wait(0.4)
	check(some.values().all(func(v: Array) -> bool: return not is_instance_valid(v[0]) or not w.others.has(v[0]) or w.others[v[0]].has("burnt")), "then it blows up, and a black shell stays")
	await wait(1.0)
	g.player.global_position = Vector3(0, 0.1, 700)
	await wait(0.5)
	check(g.world.traffic.cars.filter(func(c: Dictionary) -> bool: return c["bus"] and not c.has("wreck")).size() == 1, "the bus line gets another bus")

func handling() -> void:
	var g := await quiet()
	var car: CharacterBody3D = g.rides.car
	for c: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(c)
	for n: Node3D in g.crowd.strangers:
		n.busy = true
		n.global_position = Vector3(0, -20, 0)
	g.weather.set_to("clear")
	load("res://scripts/options.gd").flags["mortal"] = false
	# The table and where everything lies.
	var land: RefCounted = g.world.ground
	var seen := {}
	for x in range(-220, 220, 3):
		for z in range(-220, 340, 3):
			seen[land.at(Vector3(x, 0, z))] = true
	check(seen.size() == land.table()["surfaces"].size(), "every surface of the table lies somewhere (%s)" % str(seen.keys()))
	check(land.at(Vector3(1.75, 0, 60)) == "asphalt" and land.at(Vector3(-178, 0, 190)) == "mud" and land.at(Vector3(150, 0, 240)) == "sand" and land.at(Vector3(-60, 0, 60)) == "grass" and land.at(Vector3(0, 6, 288)) == "grass", "roads, fields, tracks and lawns are told apart")
	g.rides._drive()
	await wait(0.2)
	var fresh := func() -> void: car.state.merge({"fuel": 30.0, "engine": 100.0, "tyres": 100.0, "brakes": 100.0, "steering": 100.0, "gearbox": 100.0, "lamps": 100.0, "dents": 0.0}, true)
	fresh.call()
	# The same stop on every surface, dry and wet. The car stands on the road and is told what lies under it.
	var real: Callable = car.ground_at
	var way := {}
	for id: String in ["asphalt", "gravel", "grass", "mud", "sand"]:
		for rain: float in [0.0, 0.6]:
			car.ground_at = func(_p: Vector3) -> String: return id
			g.nature.wet = rain
			car.global_position = Vector3(1.75, 0.02, 80)
			car.rotation.y = PI
			car.slip = 0.0
			car.speed = 14.0
			key(KEY_SPACE, false)
			key(KEY_S, true)
			for i in 400:
				await physics_frame
				g.nature.wet = rain
				if car.speed <= 0.3:
					break
			key(KEY_S, false)
			way["%s %s" % [id, "wet" if rain > 0.0 else "dry"]] = 80.0 - car.global_position.z
	print("      stops from 50 km/h: ", way.keys().map(func(k: String) -> String: return "%s %.1f m" % [k, way[k]]))
	check(way["asphalt wet"] > way["asphalt dry"] + 1.0 and way["mud wet"] > way["asphalt wet"] + 1.0 and way["grass wet"] > way["grass dry"], "it takes longer to stop in the wet and on soft ground")
	check(way["asphalt dry"] < 16.0 and way["mud wet"] < 32.0, "and it does stop everywhere")
	g.nature.wet = 0.0
	# Full power on asphalt and in the mud, and the gears.
	var runs := {}
	var top_gear := 0
	for id: String in ["asphalt", "sand"]:
		car.ground_at = func(_p: Vector3) -> String: return id
		car.global_position = Vector3(1.75, 0.02, 92)
		car.rotation.y = PI
		car.speed = 0.0
		key(KEY_W, true)
		var highest := 0.0
		for i in 270:
			await physics_frame
			top_gear = maxi(top_gear, car.gear)
			highest = maxf(highest, car.lean.x)
			if i == 20:
				check(car.lean.x < -0.004 or id != "asphalt", "the nose lifts when it pulls away (%.1f degrees)" % rad_to_deg(car.lean.x))
		runs[id] = car.speed
		key(KEY_W, false)
	check(runs["asphalt"] > 10.0 and runs["sand"] < runs["asphalt"] - 1.0, "sand slows it down (%.1f, %.1f m/s)" % [runs["asphalt"], runs["sand"]])
	check(top_gear >= 3, "the gearbox shifts by itself (up to %d)" % top_gear)
	car.ground_at = real
	car.global_position = Vector3(1.75, 0.02, 80)
	car.speed = 14.0
	key(KEY_S, true)
	await wait(0.35)
	var nose: float = car.lean.x
	check(nose > 0.012, "it nods when braking (%.1f degrees)" % rad_to_deg(nose))
	key(KEY_S, false)
	# Off the accelerator it slows down by itself, quicker than it used to but far from a stop with the brakes.
	car.global_position = Vector3(1.75, 0.02, 92)
	car.rotation.y = PI
	car.speed = 14.0
	car.slip = 0.0
	await wait(1.0)
	var after: float = car.speed
	check(after < 12.0 and after > 8.0, "let go of the accelerator and it slows down (14.0 to %.1f m/s in a second)" % after)
	await wait(3.0)
	check(car.speed < 5.0, "and rolls out (%.1f m/s after four)" % car.speed)
	# Marks on the road, only where the wheels rub.
	var lines: Node = g.rides.marks
	car.global_position = Vector3(1.75, 0.02, 92)
	car.speed = 14.0
	await wait(0.4)
	var bare: int = lines.laid
	await wait(0.4)
	check(lines.laid == bare, "rolling leaves nothing on asphalt")
	key(KEY_S, true)
	await wait(0.9)
	key(KEY_S, false)
	check(lines.laid > bare + 8, "braking hard leaves marks (%d pieces)" % (lines.laid - bare))
	bare = lines.laid
	car.ground_at = func(_p: Vector3) -> String: return "sand"
	car.speed = 6.0
	await wait(0.5)
	check(lines.laid > bare + 4, "and every wheel leaves a track in sand (%d)" % (lines.laid - bare))
	car.ground_at = real
	var fumes: Node = g.rides.get_node("Fumes")
	var puffs := func() -> bool: return range(fumes.MOST).any(func(q: int) -> bool: return not fumes.takes[q].is_empty() and fumes.takes[q][0] == car and fumes.pool[q].emitting)
	var hour_was: float = clock.hour
	clock.hour = 13.0
	fumes.engines[car] = {"warm": 1.0, "load": 0.0, "worn": 0.0, "beat": 0.0}
	car.state["engine"] = 100.0
	car.speed = 0.0
	fumes.since = 10.0
	await wait(1.0)
	check(not puffs.call(), "a warm engine in order shows no smoke")
	fumes.engines[car]["load"] = 1.0
	await wait(0.1)
	check(puffs.call(), "a hard push gives a burst")
	await wait(1.2)
	check(not puffs.call(), "which is over at once")
	clock.hour = 6.0
	fumes.engines[car]["warm"] = 0.0
	await wait(0.3)
	check(puffs.call(), "a cold engine steams in the morning")
	clock.hour = hour_was
	for kind: String in ["car", "sport", "pickup", "van", "bus", "truck", "tuktuk", "motorbike", "scooter", "quad"]:
		var ends: Array = load("res://scripts/world/car.gd").pipes(kind)
		check(not ends.is_empty() and ends[0].z < 0.2 and ends[0].y > 0.1, "%s has a pipe (%s)" % [kind, ends])
	# A bend: the body leans outwards, and comes back level.
	car.global_position = Vector3(1.75, 0.02, 80)
	car.rotation.y = PI
	car.speed = 10.0
	key(KEY_A, true)
	await wait(0.4)
	check(car.lean.y > 0.01, "it leans outwards in a bend (%.1f degrees)" % rad_to_deg(car.lean.y))
	key(KEY_A, false)
	car.speed = 0.0
	await wait(1.2)
	check(car.lean.length() < 0.01 and car.hull.position.y > -0.02, "and rests level when it stands")
	# Straight on stays straight: nothing in the new parts may make it wander.
	car.global_position = Vector3(1.75, 0.02, 90)
	car.rotation.y = PI
	car.speed = 12.0
	key(KEY_W, true)
	await wait(1.4)
	key(KEY_W, false)
	check(absf(car.global_position.x - 1.75) < 0.05, "hands off the wheel it keeps straight on (%.2f m)" % (car.global_position.x - 1.75))
	# Parts suffer where they are hit.
	fresh.call()
	car.take(8.0, Vector3(0.6, 0.6, 2.2))
	check(float(car.state["lamps"]) < 80.0 and float(car.state["steering"]) < 100.0 and float(car.state["gearbox"]) == 100.0 and car.spin > 0.0, "a blow in front breaks lamps and steering, and turns the car")
	car.spin = 0.0
	fresh.call()
	car.take(8.0, Vector3(0, 0.6, -2.2))
	check(float(car.state["gearbox"]) < 95.0 and float(car.state["steering"]) == 100.0, "a blow from behind hurts the gearbox")
	car.state["steering"] = 15.0
	car.state["pulls"] = 1.0
	car.global_position = Vector3(1.75, 0.02, 90)
	car.rotation.y = PI
	car.speed = 12.0
	await wait(1.0)
	var off: float = absf(car.global_position.x - 1.75)
	check(off > 0.15 and off < 4.0, "bent steering pulls to one side (%.2f m)" % off)
	car.state["lamps"] = 15.0
	car.take(0.1, Vector3(0, 0.6, 2.2))
	check(not car.beam.visible, "broken lamps stay dark")
	check(g.city.garage.SERVICE.keys().all(func(k: String) -> bool: return car.state.has(k)), "the garage can mend every part")
	# The hill in the rain, from a standstill: slower, but nobody is stuck.
	fresh.call()
	var climbed := []
	for rain: float in [0.0, 0.6]:
		car.global_position = Vector3(0, g.world.Outskirts.height(0, 246) + 0.1, 246)
		car.rotation.y = 0.0
		car.speed = 0.0
		key(KEY_W, true)
		for i in 240:
			await physics_frame
			g.nature.wet = rain
		key(KEY_W, false)
		climbed.append(car.global_position.y - g.world.Outskirts.height(0, 246))
	g.nature.wet = 0.0
	check(climbed[0] > 1.5 and climbed[1] > 0.7, "it climbs the hill, dry and wet (%.1f m, %.1f m)" % climbed)
	# Every vehicle drives.
	fresh.call()
	var slowest := []
	for kind: String in g.city.garage.kinds:
		car.spec = g.city.garage.kinds[kind]
		car.dress(Color("4f7a8c"))
		car.global_position = Vector3(1.75, 0.02, 92)
		car.rotation.y = PI
		car.speed = 0.0
		car.slip = 0.0
		car.gear = 1
		key(KEY_W, true)
		await wait(3.0)
		key(KEY_W, false)
		if car.speed < 5.5 or absf(car.global_position.x - 1.75) > 0.3 or car.global_position.y > 0.2:
			slowest.append("%s %.1f m/s %s" % [kind, car.speed, car.global_position])
	check(slowest.is_empty(), "all %d vehicles pull away and keep their lane %s" % [g.city.garage.kinds.size(), slowest])

## A bout won, a bout lost, and a race that is fair to run.
func sports() -> void:
	var g := await quiet()
	clock.hour = 10.0
	await wait(1.0)
	var p: CharacterBody3D = g.player
	var s: Node = g.sport
	var keys := [KEY_W, KEY_S, KEY_D, KEY_A]
	for win: bool in [true, false]:
		p.global_position = s.RING + Vector3(1.0, 0.2, 0)
		await wait(0.4)
		check(p.focus_prompt == "Wrestle", "the ring can be used (%s)" % p.focus_prompt)
		await tap(KEY_E)
		await pick("Agreed, bismillah")
		for i in 600:
			await wait(0.05)
			if popup.visible:
				break
			if s.cue >= 0 and win:
				await tap(keys[s.cue])
		check(popup.visible and popup.texts[0].begins_with("Shake hands" if win else "Take the hand"), "the bout is %s" % ("won" if win else "lost"))
		popup.choose(0)
		await wait(3.6)
		check(not g.busy and not p.frozen and not s.wrestler.busy, "and ends with a handshake")
	p.global_position = s.START + Vector3(0, 0.1, 0.5)
	await wait(0.4)
	check(p.focus_prompt == "Race around the pitch", "the race can be started (%s)" % p.focus_prompt)
	await tap(KEY_E)
	await wait(0.1)
	popup.choose(0)
	await wait(2.6)
	check(s.racing and not p.frozen, "the race is on")
	key(KEY_W, true)
	for i in 700:
		if not s.racing or s.mine >= s.COURSE.size():
			break
		var to: Vector3 = s.COURSE[s.mine] - p.global_position
		p.yaw = atan2(-to.x, -to.z)
		key(KEY_SHIFT, not p.winded)
		await wait(0.1)
	key(KEY_W, false)
	key(KEY_SHIFT, false)
	check(s.mine == s.COURSE.size() and s.time > 24.0 and s.time < 45.0, "the course can be run (%.1f s, rival at corner %d of %d)" % [s.time, s.theirs, s.COURSE.size()])
	for i in 200:
		await wait(0.1)
		if not g.busy:
			break
	check(not g.busy and not p.frozen and s.runner.global_position.distance_to(s.START) < 3.0 and gs.steps.has("best_race"), "and both are back at the start")

## The two races at the lake, from the word to the friend being back at the shore.
func lakeside() -> void:
	var g := await quiet()
	clock.hour = 10.0
	await wait(1.0)
	var p: CharacterBody3D = g.player
	var s: Node = g.sport
	var popup: Node = g.popup
	for id: String in ["ride", "swim"]:
		p.global_position = s.friend.global_position + Vector3(0.5, 0.1, -1.0)
		await wait(1.0)
		check(p.focus_prompt.begins_with("Race with"), "the friend at the lake offers a race (%s)" % p.focus_prompt)
		await tap(KEY_E)
		await wait(0.2)
		popup.choose(0 if id == "ride" else 1)
		await wait(0.4)
		check(s.waiting == id, "the %s is agreed on" % id)
		if id == "ride":
			p.global_position = g.rides.bike.global_position + Vector3(1.0, 0.1, 0)
			await wait(0.3)
			g.rides.ride_bike()
			for i in 80:
				await wait(0.1)
				if g.rides.mode == "bike" and not g.rides.stepping and p.ride:
					break
		p.global_position = s.RACES[id]["start"] + Vector3(-0.6, 0.1 if id == "ride" else -0.7, 0)
		for i in 500:
			await wait(0.1)
			if s.racing:
				print("the friend took %.1f s" % (i / 10.0))
				break
		check(s.racing, "it begins at the line (at %s, swims %s, mode %s, busy %s, waiting %s, frozen %s)" % [p.global_position.round(), p.swimming, g.rides.mode, g.busy, s.waiting, p.frozen])
		var worst := 0.0
		var got := 0  # Rings of the friend.
		key(KEY_W, true)
		for i in 1600:
			if not s.racing or s.mine >= s.rings.size():
				break
			got = s.theirs
			var to: Vector3 = s.rings[s.mine] - p.global_position
			p.yaw = atan2(-to.x, -to.z)
			key(KEY_SHIFT, not p.winded and s.wind > 0.05)
			var was: Vector3 = s.friend.global_position
			await wait(0.1)
			if s.time > 1.0:
				worst = maxf(worst, was.distance_to(s.friend.global_position))
		key(KEY_W, false)
		key(KEY_SHIFT, false)
		var all: int = s.RACES[id]["gates"].size() * int(s.RACES[id].get("laps", 1))
		check(s.mine == all, "the course can be done (%.1f s, rival at ring %d of %d)" % [s.time, got, all])
		check(worst < (1.2 if id == "ride" else 0.5), "the rival moves without a jump (%.2f m in 0.1 s)" % worst)
		check(got > all * 0.7, "and is a match")
		await wait(1.0)
		check(not g.busy and not p.frozen and gs.steps.has(s.RACES[id]["best"]), "the time is kept and the player is free at once")
		if id == "swim":
			p.global_position = Vector3(-100, 0.2, 250)  # Walks off and looks away.
			p.yaw = -0.8
		for i in 900:
			await wait(0.1)
			if not s.friend.busy:
				break
		check(not s.friend.busy and s.friend.global_position.distance_to(s.LAKE) < 6.0 and s.friend.global_position.y > -0.1, "the friend is back at the shore (%s)" % s.friend.global_position)
		if id == "ride":
			g.rides.leave_bike()
			for i in 60:
				await wait(0.1)
				if g.rides.mode == "" and not g.rides.stepping and not p.frozen:
					break

## Sitting, crouching, reaching, and that every body fits every prayer posture.
func moves() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	check(g.world.seats.size() > 20, "%d places to sit" % g.world.seats.size())
	for t: Array in [["a park bench", Vector3(-13.6, 0.1, 24.4)], ["a kitchen chair", Vector3(-16.6, 0.1, -17.9)]]:
		p.global_position = t[1]
		await wait(0.4)
		check(p.focus_prompt == "Sit down", "%s offers a seat (%s)" % [t[0], p.focus_prompt])
		await tap(KEY_E)
		await wait(0.9)
		var sk: Skeleton3D = g.Look.skeleton_of(p.model)
		var hips: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hips")).origin
		check(not p.seat.is_empty() and hips.y > 0.42 and hips.y < 0.65, "sits on %s (hips at %.2f m)" % [t[0], hips.y])
		key(KEY_W, true)
		await wait(0.5)
		key(KEY_W, false)
		check(p.seat.is_empty() and p.global_position.y < 0.2, "walking gets up from " + t[0])
	p.global_position = Vector3(0, 0.1, 1)
	p.yaw = 0.0
	await wait(0.3)
	key(KEY_CTRL, true)
	key(KEY_W, true)
	await wait(1.0)
	check(p.crouched and p.velocity.length() < 1.6 and p.anim.current_animation == "sneak", "Ctrl walks low and slowly")
	key(KEY_W, false)
	await wait(0.4)
	check(p.anim.current_animation == "crouched", "and stays low")
	key(KEY_CTRL, false)
	await wait(0.3)
	bodies(g)

## Every age, man and woman, in every posture of prayer.
func bodies(g: Node3D) -> void:
	var Rig: GDScript = load("res://scripts/world/rig.gd")
	for kind: String in ["child", "young_adult", "adult", "elder"]:
		for f: bool in [false, true]:
			var m: Node3D = g.Look.person(kind, {"female": f})
			g.add_child(m)
			var sk: Skeleton3D = g.Look.skeleton_of(m)
			var tall: float = g.Look.height(m)
			var bad := []
			for id: String in ["takbir", "qiyam", "ruku", "stand", "sujud", "sit", "tashahhud", "salam_right", "salam_left", "bench"]:
				var at: Array = Rig.solve(sk, g.Postures.pose(id))["at"]
				var y := func(b: String) -> float: return (at[sk.find_bone(b)] as Vector3).y / tall
				var z := func(b: String) -> float: return (at[sk.find_bone(b)] as Vector3).z / tall
				for b: String in ["foot.L", "foot.R", "toes.L", "toes.R", "hand.L", "hand.R", "shin.L", "shin.R"]:
					if y.call(b) < 0.004:
						bad.append("%s %s under the floor" % [id, b])
				if id == "sujud" and (y.call("hand.L") > 0.05 or y.call("shin.L") > 0.07 or y.call("head") > 0.16 or y.call("hips") < y.call("chest")):
					bad.append("sujud does not rest on hands, knees and forehead (hand %.2f knee %.2f head %.2f)" % [y.call("hand.L"), y.call("shin.L"), y.call("head")])
				if id == "ruku" and absf(y.call("chest") - y.call("hips")) > 0.12:
					bad.append("ruku back is not level")
				if id == "ruku" and Vector3(at[sk.find_bone("hand.L")]).distance_to(at[sk.find_bone("shin.L")]) > 0.1 * tall:
					bad.append("hands do not reach the knees")
				if id == "qiyam" and at[sk.find_bone("hand.R")].distance_to(at[sk.find_bone("hand.L")]) > 0.12 * tall:
					bad.append("hands are not folded")
				if id == "sit" and (z.call("hips") > z.call("shin.L") or y.call("hips") > 0.2):
					bad.append("does not sit on the feet")
			check(bad.is_empty(), "%s %s fits every posture %s" % [kind, "woman" if f else "man", bad])
			m.queue_free()

## Cap, scarf, outfits and what is saved.
func clothes() -> void:
	var g := await quiet()
	var hat := func() -> bool: return ["kufi", "cap", "turban"].any(func(l: String) -> bool: return g.Look.wears(g.player.model, l))
	check(hat.call(), "starts with a cap")
	await tap(KEY_C)
	await wait(1.0)
	check(not hat.call() and not gs.head_on, "C takes the cap off")
	await tap(KEY_C)
	await wait(1.0)
	check(hat.call(), "C puts it on again")
	g.clothes.change()
	await wait(0.3)
	var tiles: Array = g.sheet.skins["wardrobe"].find_children("*", "Button", true, false)
	tiles[g.sheet.texts.find("White thobe")].grab_focus()
	await wait(0.2)
	check(g.Look.wears(g.player.model, "thobe") and gs.outfit == "everyday", "what is looked at is tried on, and not kept")
	await sheet("White thobe")
	await sheet("Dyed")
	var dyed: String = gs.body["dyes"].values()[0]
	check(g.player.model.get_meta("look")["thobe"] == dyed, "the thobe is dyed (%s)" % dyed)
	await sheet("As it was bought")
	await sheet("Take the cap off")
	check(not hat.call(), "the cap comes off at the wardrobe")
	await sheet("Put the cap on")
	await sheet("")
	await wait(0.6)
	check(gs.outfit == "thobe" and g.Look.wears(g.player.model, "thobe") and hat.call(), "the thobe is worn")
	check(g.get_viewport().get_camera_3d() == g.player.get_node("SpringArm3D/Camera3D") and not g.player.frozen, "the view goes back to the player, who can walk")
	check(g.clothes.remark("father") != "" and g.clothes.remark("father") == "", "Father remarks on it once")
	gs.body = {"skin": "#7d4f33", "face": "b", "top": "#3d86b3"}
	g.clothes.wear()
	check(g.player.model.get_meta("look")["skin"] == "#7d4f33" and g.player.model.get_meta("look").get("top", "") != "#3d86b3", "chosen looks are worn, the colour only on everyday clothes")
	gs.save_game()
	gs.outfit = "everyday"
	gs.body = {}
	check(gs.load_game() and gs.outfit == "thobe" and gs.body["face"] == "b", "clothes and looks are saved")
	gs.new_life({"gender": "girl"})
	gs.outfit = "everyday"
	g.clothes.wear()
	g.player.global_position = Vector3(-18, 0.1, -11)
	await wait(0.3)
	await tap(KEY_C)
	check(not gs.head_on, "the scarf comes off at home")
	g.player.global_position = Vector3(0, 0.1, -6)
	await wait(0.5)
	check(gs.head_on, "it goes on at the door")
	await wait(1.0)
	await tap(KEY_C)
	check(gs.head_on, "and stays on outside")

## Wudu with its eight parts, an errand for the shop, cats and football.
func park_life() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	gs.wudu_learned = true
	gs.steps["wudu_seen"] = true
	for place: String in ["taps", "home"]:
		gs.wudu = false
		p.global_position = g.world.places["wudu_area"]["pos"] + Vector3(-0.5, 0.1, 0) if place == "taps" else Vector3(-8.9, 0.1, -18.2)
		await wait(0.3)
		g._guard(g._wudu)
		await wait(1.0)
		var tap: Dictionary = g.Wudu._tap(g, place == "home")
		check(absf(angle_difference(p.model.rotation.y, tap["yaw"])) < 0.05, place + ": you face the tap")
		check(tap["stream"].visible and p.frozen and p.global_position.distance_to(tap["seat"]) < 0.3, place + ": water runs and you sit or stand at it")
		var time := 1.0
		while g.busy and time < 60.0:
			await wait(0.2)
			time += 0.2
			if place == "home" and time > 6.0 and g.scene.on and not g.scene.skipped:
				await tap(KEY_E)
		check(gs.wudu and not p.frozen and not tap["stream"].visible and not g.scene.on and (time > 20.0 and time < 55.0 if place == "taps" else time < 11.0), "%s: wudu takes %.0f s" % [place, time])
	# An errand.
	clock.hour = 9.0
	p.global_position = g.world.places["shop"]["pos"] + Vector3(-0.3, 0.1, 0)
	await wait(0.3)
	check(p.focus_prompt == "Talk to the shopkeeper", "the shopkeeper can be reached (%s)" % p.focus_prompt)
	await tap(KEY_E)
	await pick("I will take it")
	check(not g.errands.active.is_empty() and g.errands.active["to"] in g.goals(), "the errand is on the map")
	var coins: int = gs.coins
	p.global_position = g.world.places[g.errands.active["to"]]["pos"] + Vector3(0, 0.1, 0.4)
	await wait(0.3)
	check(p.focus_prompt == "Hand over the parcel", "the parcel can be handed over")
	await tap(KEY_E)
	await settle()
	await wait(0.2)
	check(gs.coins >= coins + 2 and g.errands.done_today() and g.carried == null, "it pays once a day")
	# A cat.
	var cat: Node3D = get_nodes_in_group("interactable").filter(func(n: Node3D) -> bool: return n.place_id == "cat")[0]
	p.global_position = cat.global_position + Vector3(0.4, 0.1, 0.2)
	await wait(0.3)
	g.hud.toast_box.hide()
	check(p.focus == cat, "the cat is in reach")
	await tap(KEY_E)
	for i in 40:  # One steps up to it first.
		if g.hud.toast_box.visible:
			break
		await wait(0.1)
	check(g.hud.toast_box.visible and cat.enjoys, "a cat can be stroked")
	# Football.
	p.global_position = g.football.MIDDLE + Vector3(3, 0.1, 5)
	var far := 0.0
	for i in 900:
		await physics_frame
		far = maxf(far, g.football.position.distance_to(g.football.MIDDLE))
	check(far > 4.0, "the boys play (ball went %.0f m)" % far)
	g.football.mates = []
	g.football.centre_ball()
	g.football.position += Vector3(8, 0, 0)
	p.global_position = g.football.position + Vector3(-0.8, 0, 0)
	p.yaw = -PI / 2
	await wait(0.2)
	var goals: int = g.football.goals
	await tap(KEY_E)
	await wait(1.6)
	check(g.football.goals == goals + 1, "a shot goes in")

## No wall, tree or post stands where people walk.
func paths() -> void:
	var g := current_scene
	var c: Node3D = g.crowd
	await settle()
	# Static things on any pavement line would make people walk through them.
	var blocked := []
	var skip := [g.player.get_rid()]
	for n: Node3D in c.everyone():
		skip.append(n.body.get_rid())
	for car: Dictionary in g.world.traffic.cars:
		skip.append(car["node"].find_children("*", "AnimatableBody3D", true, false)[0].get_rid())
	var ball := SphereShape3D.new()
	ball.radius = 0.2
	var map: AStar3D = c.paths.map
	for i in map.get_point_ids():
		for k in map.get_point_connections(i):
			var a := map.get_point_position(i)
			var b := map.get_point_position(k)
			var side: Vector3 = Vector3(-(b - a).z, 0, (b - a).x).normalized() * 0.4
			for step in int(a.distance_to(b) / 0.3):
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = ball
				q.exclude = skip
				q.transform.origin = a.move_toward(b, step * 0.3) + side + Vector3(0, 1.0, 0)
				if not g.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
					var at := q.transform.origin.snappedf(1.0)
					if not at in blocked:
						blocked.append(at)
	check(blocked.is_empty(), "pavements are clear %s" % str(blocked))

## People keep apart and out of the way of cars, the family follows its day,
## strangers answer a greeting and pray together after the adhan.
func strangers() -> void:
	var g := current_scene
	var looks := {}
	for n: Node3D in current_scene.crowd.strangers.slice(0, 10):
		looks[str(n.model.get_meta("look")) + str(n.model.get_meta("kind"))] = true
	check(looks.size() == 10, "ten people all look different")
	var c: Node3D = g.crowd
	await settle()
	g.missions.process_mode = Node.PROCESS_MODE_DISABLED
	c.needed = Callable()
	clock.running = false
	g.player.global_position = Vector3(-20, 0.1, 15)
	# The family follows its day.
	clock.hour = 9.4
	await physics_frame
	await physics_frame
	clock.hour = 9.51
	var close := 0
	var touched := 0
	var moved := {}
	var was := {}
	for i in 4200:
		await physics_frame
		var out: Array = c.everyone().filter(func(n: Node3D) -> bool: return n.visible)
		for n: Node3D in out:
			moved[n] = float(moved.get(n, 0.0)) + n.global_position.distance_to(was.get(n, n.global_position))
			was[n] = n.global_position
			if n.crossing != null:
				for car: Dictionary in g.world.traffic.cars:
					var to: Vector3 = n.global_position - car["node"].position
					if absf(to.dot(car["node"].basis.z)) < car["half"] and absf(to.dot(car["node"].basis.x)) < car["wide"]:
						touched += 1
		if i % 10 == 0:
			for a in out.size():
				for b in range(a + 1, out.size()):
					if out[a].speed > 0.2 and out[b].speed > 0.2 and out[a].global_position.distance_to(out[b].global_position) < 0.3:
						close += 1
	var walkers: Array = c.strangers.filter(func(n: Node3D) -> bool: return not n.has_meta("post") and n.visible)
	var stuck: Array = walkers.filter(func(n: Node3D) -> bool: return moved.get(n, 0.0) < 8.0)
	check(walkers.size() >= 25 and stuck.is_empty(), "%d people walk about, %d stuck" % [walkers.size(), stuck.size()])
	check(touched == 0, "no car touches a person (%d)" % touched)
	check(close < 20, "people keep apart (%d of 420 looks)" % close)
	var mother: Node3D = g.people["mother"]
	for i in 3600:
		if mother.route.is_empty():
			break
		await physics_frame
	check(mother.global_position.distance_to(Vector3(59.6, 0, 10.4)) < 1.0, "Mother walked to the market (%s)" % mother.global_position)
	# Greeting a stranger with E.
	var who: Node3D = c.strangers[8]
	g.player.global_position = who.global_position + Vector3(0.2, 0.1, 1.0)
	for i in 6:
		await physics_frame
	check(g.player.focus == c.greeter, "a stranger can be greeted")
	await tap(KEY_E)
	await process_frame
	check(popup.visible and popup.count == 4, "the stranger answers, and can be asked more")
	popup.choose(3)
	await settle()
	# After the adhan.
	g.player.global_position = Vector3(3, 0.1, 5)
	clock.hour = 12.24
	clock.running = true
	var most := 0
	var prayed := false
	for i in 4800:
		await physics_frame
		most = maxi(most, c.jamaah.size())
		if c.prayer_step >= 4:
			prayed = true
			break
	var inside: Array = c.jamaah.filter(func(n: Node3D) -> bool: return g.world.is_indoors(n.global_position))
	check(prayed and inside.size() >= 3, "%d of %d people pray in the masjid after the adhan" % [inside.size(), most])

## Traffic keeps moving, never overlaps, obeys red lights and stops for the player. The city lights up at night.
func city() -> void:
	var g := current_scene
	var t: Node3D = g.world.traffic
	await settle()
	g.missions.process_mode = Node.PROCESS_MODE_DISABLED
	clock.running = false
	clock.hour = 9.0
	var overlap := 0
	var jumped := 0
	var far := {}
	var seen := {}
	g.player.global_position = Vector3(-20, 0.1, 12)
	for i in 1500:
		await physics_frame
		await physics_frame
		for a: Dictionary in t.cars:
			var id: int = a["node"].get_instance_id()
			far[id] = float(far.get(id, 0.0)) + a["node"].position.distance_to(seen.get(id, a["node"].position))
			seen[id] = a["node"].position
			if a["curve"] != null and a.get("was_lane", false) and t.junctions[a["b"]]["lit"] and t._light(t.junctions[a["b"]], a["a"]) == "red":
				jumped += 1
			a["was_lane"] = a["curve"] == null
			for b: Dictionary in t.cars:
				if a["node"] != b["node"] and _touch(a, b):
					overlap += 1
					if overlap % 20 == 1:
						for c: Dictionary in [a, b]:
							print("  overlap: %s %s>%s>%s s %.1f v %.1f %s" % [c["kind"], c["a"], c["b"], c["next"], c["s"], c["v"], "turning" if c["curve"] else "lane"])
	var least := 9999.0
	for id: int in far:
		least = minf(least, far[id])
	check(least > 40.0, "every vehicle keeps moving in 50 seconds (least %.0f m)" % least)
	check(overlap == 0, "vehicles never overlap (%d)" % overlap)
	check(jumped == 0, "no vehicle enters on red (%d)" % jumped)
	# Stand in the road in front of a moving car, several times.
	var hit := 0
	var stopped := 0
	for turn in 6:
		var c := {}
		for i in 2000:
			await physics_frame
			for a: Dictionary in t.cars:
				if a["curve"] == null and a["v"] > 6.0 and a["s"] < 12.0:
					c = a
			if not c.is_empty():
				break
		if c.is_empty():
			break
		g.player.global_position = c["node"].position + c["node"].basis.z * (c["half"] + 9.0) + Vector3(0, 0.1, 0)
		for i in 240:
			await physics_frame
			var to: Vector3 = g.player.global_position - c["node"].position
			if absf(to.dot(c["node"].basis.z)) < c["half"] + 0.3 and absf(to.dot(c["node"].basis.x)) < c["wide"] + 0.3:
				hit += 1
		stopped += int(c["v"] < 0.1)
		g.player.global_position = Vector3(-20, 0.1, 12)
	check(hit == 0 and stopped == 6, "cars stop for the player (%d of 6, touched %d)" % [stopped, hit])
	# Every sound the scripts ask for has a file, and no file has a hard edge.
	var lost := []
	var asked := RegEx.create_from_string("sound\\.(?:play|later)\\(\"([a-z_]+)\"")
	for d: String in ["res://scripts", "res://scripts/systems", "res://scripts/world"]:
		for f: String in DirAccess.get_files_at(d):
			if f.ends_with(".gd"):
				for m: RegExMatch in asked.search_all(FileAccess.get_file_as_string(d + "/" + f)):
					var id: String = g.sound.NAMES.get(m.get_string(1), m.get_string(1))
					if not g.sound.banks.has(id):
						lost.append(id)
	check(lost.is_empty() and g.sound.banks["step_stone"].size() == 6, "every sound has its recording %s" % [lost])
	check(g.sound.loops["city"].stream.loop and g.sound.engine.stream.loop, "the city and the engine sound without a break")
	var windows: ShaderMaterial = current_scene.Kit.window_mat()
	check(windows.get_shader_parameter("night") == 0.0, "windows are dark by day")
	clock.hour = 21.0
	await wait(0.3)
	check(windows.get_shader_parameter("night") > 0.9, "windows light up at night")
	clock.hour = 9.0

## Two vehicles seen from above, as turned boxes.
func _touch(a: Dictionary, b: Dictionary) -> bool:
	var to: Vector3 = b["node"].position - a["node"].position
	if to.length() > a["half"] + b["half"] + 1.0:
		return false
	for axis: Vector3 in [a["node"].basis.x, a["node"].basis.z, b["node"].basis.x, b["node"].basis.z]:
		var reach_a: float = a["half"] * absf(a["node"].basis.z.dot(axis)) + a["wide"] * absf(a["node"].basis.x.dot(axis))
		var reach_b: float = b["half"] * absf(b["node"].basis.z.dot(axis)) + b["wide"] * absf(b["node"].basis.x.dot(axis))
		if absf(to.dot(axis)) >= reach_a + reach_b:
			return false
	return true

func reach(spot: Node3D, off: Vector3) -> bool:
	var p: CharacterBody3D = current_scene.player
	p.global_position = spot.global_position + off
	p.velocity = Vector3.ZERO
	for i in 20:
		await physics_frame
	return p.focus == spot

func data() -> void:
	var known: Dictionary = current_scene.world.places
	for ch: Dictionary in cm.chapters_data["chapters"]:
		for cat: String in cm.CATEGORIES:
			for m: Dictionary in ch[cat]:
				var ids := {}
				check(m.has("who"), m["id"] + " says who it touches")
				for s: Dictionary in m.get("steps", []) + [m]:
					check(not s.has("at") or s["at"] == "litter" or known.has(s["at"]), "%s: place %s exists" % [m["id"], s.get("at", "-")])
					for o: Dictionary in s.get("options", []):
						check(o.has("id") and not ids.has(o["id"]), "%s: choice id %s" % [m["id"], o.get("id", "missing")])
						ids[o.get("id", "")] = true

## A save written by the desert version must open in this one.
func old_save() -> void:
	var from := FileAccess.get_file_as_string("res://tests/fixtures/save_v1.json")
	var write := func(text: String) -> void:
		var f := FileAccess.open(gs.save_path, FileAccess.WRITE)
		f.store_string(text)
		f.close()
	write.call(from)
	check(gs.load_game() and gs.age() == 9 and gs.profile["name"] == "Maryam" and gs.ledger.size() == 3, "old save opens")
	check(gs.steps["carrying"] == "cat_food" and gs.memory.is_empty() and gs.stage_id == "childhood", "old save is converted")
	check(cm.find_task("m1_learn_wudu")["completed"], "old save keeps finished missions")
	write.call(FileAccess.get_file_as_string("res://tests/fixtures/save_v2.json"))
	check(gs.load_game() and gs.day == 2 and gs.memory.size() == 2 and gs.outfit == "everyday" and gs.head_on, "a save from before the wardrobe opens")
	write.call(FileAccess.get_file_as_string("res://tests/fixtures/save_v3.json"))
	check(gs.load_game() and gs.day == 1 and gs.coins == 7 and gs.outfit == "eid" and not gs.head_on and gs.household()["id"] == "merchant" and gs.steps["used_today"].has("errand") and gs.body.is_empty(), "a save from the end of phase 1 opens")
	write.call(FileAccess.get_file_as_string("res://tests/fixtures/save_v4.json"))
	check(gs.load_game() and gs.body["face"] == "b" and gs.trust("stranger_3") == -20.0 and gs.wrongs("stranger_3").size() == 1, "a save from the end of phase 2 opens, with trust and harm")
	write.call(from)
	gs.load_game()
	reload_current_scene()
	await wait(5.0)
	await settle()
	check(await use("cat_bowl") and cm.find_task("s1_feed_animals")["completed"], "old save can finish the mission it was in")
	write.call(from.replace('{"barakah"', '{"version":99,"barakah"'))
	check(not gs.load_game(), "a save from a newer game is refused")

func saves() -> void:
	await wait(4.0)
	data()
	await use("grandfather")
	var deen: float = honor.honor_score
	check(deen > 0, "greeting scored")
	check(gs.memory.size() == 1 and gs.memory[0]["id"] == "d1_greet_peace" and gs.memory[0]["who"] == ["grandfather"], "greeting remembered")
	gs.prayed = ["fajr", "dhuhr", "asr", "maghrib", "isha"]
	gs.next_day()
	gs.save_game()
	gs.record("Test slip", -10.0)
	check(gs.load_game() and honor.honor_score == deen and gs.day == 1 and gs.streak == 1, "reload restores the morning")
	check(cm.find_task("d1_greet_peace")["completed"], "finished missions survive reload")
	check(gs.memory.size() == 1 and gs.memory[0]["choice"] == "as_salamu_alaykum_grandfather", "memory survives reload")
	await old_save()
	gs.new_life({"ruleset": "custom", "custom": {"missed_salah_at_ten": false}})
	check(gs.rule("missed_salah_at_ten") == 0.0 and gs.rule("beard_trim") == -5.0, "custom ruleset")
	gs.new_life({"ruleset": "moderate", "ironman": true})
	check(gs.rule("beard_trim") == -1.0 and gs.ledger.is_empty() and honor.honor_score == 0.0, "new life starts clean")
	await tap(KEY_ESCAPE)
	await process_frame
	check(popup.visible and not popup.texts.has("Start this day again"), "single life hides day replay")

func start() -> void:
	Engine.time_scale = 4.0
	for g: String in ["boy", "girl"]:
		change_scene_to_file("res://scenes/main_menu.tscn")
		await wait(1.0)
		current_scene._pick_gender(g)
		current_scene.begin()
		await wait(1.0)
		check(current_scene.name == "Birth", g + ": birth scene opens")
		for i in 400:
			await tap(KEY_E)
			await wait(0.1)
			if current_scene == null or current_scene.name != "Birth":
				break
			if popup.visible:
				popup.choose(0)
		await wait(6.0)
		check(current_scene.name == "Courtyard" and gs.is_girl() == (g == "girl"), g + ": wakes at seven in the courtyard")
		check(gs.barakah >= 55.0 and gs.has_save() and not current_scene.busy, "%s: aqeeqah counted, %s, saved" % [g, gs.household()["name"]])

# --- Phase 3 -----------------------------------------------------------------

## Answers the list on the left by the text of a row. An empty text closes it.
func sheet(text: String) -> bool:
	var g := current_scene
	for i in 720:
		if g.sheet.visible:
			break
		await process_frame
	if not g.sheet.visible:
		check(false, "a list opens for '%s'" % text)
		return false
	var at := -1
	for i in g.sheet.texts.size():
		if text != "" and g.sheet.texts[i].begins_with(text) and not g.sheet.offs[i]:
			at = i
			break
	if text != "" and at < 0:
		check(false, "'%s' can be chosen in %s" % [text, g.sheet.texts])
	g.sheet.choose(at)
	await process_frame
	await process_frame
	return text == "" or at >= 0

func calm_down() -> void:
	var g := current_scene
	for i in 1800:
		await process_frame
		if popup.visible:
			popup.choose(0)
		elif g.sheet.visible:
			g.sheet.choose(-1)
		elif not g.busy:
			return
	check(false, "everything came to rest")

func nature() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	# A crate is pushed by walking into it.
	var box: RigidBody3D = g.world.loose.filter(func(b: RigidBody3D) -> bool: return b.global_position.distance_to(Vector3(80, 0.3, 14.2)) < 1.0)[0]
	var was := box.global_position
	p.global_position = was + Vector3(-1.3, 0.1, 0)
	p.yaw = -PI / 2
	key(KEY_W, true)
	await wait(1.6)
	key(KEY_W, false)
	check(box.global_position.distance_to(was) > 0.2, "walking into a crate moves it (%.2f m)" % box.global_position.distance_to(was))
	var floats: Array = g.world.loose.filter(func(b: RigidBody3D) -> bool: return Rect2(-60, 100, 120, 44).has_point(Vector2(b.global_position.x, b.global_position.z)))
	check(floats.size() == 4 and floats.all(func(b: RigidBody3D) -> bool: return b.global_position.y > -1.4), "crates and a ball float in the river")
	# Swimming.
	p.global_position = Vector3(-10, 0.0, 111.5)
	p.yaw = PI
	await wait(1.5)
	check(p.swimming and p.global_position.y > -2.2 and p.global_position.y + p.tall > -0.6, "you float with your head above water (%.2f)" % p.global_position.y)
	var z := p.global_position.z
	key(KEY_W, true)
	await wait(2.5)
	check(p.global_position.z > z + 1.5, "W swims ahead (%.1f m)" % (p.global_position.z - z))
	p.yaw = 0.0
	p.global_position = Vector3(20, -1.6, 101.7)
	p.model.rotation.y = PI
	await wait(1.2)
	await tap(KEY_SPACE)
	key(KEY_W, false)
	await wait(1.0)
	for i in 300:  # Until they stand: the recorded climb takes a little longer than a second.
		if not p.frozen:
			break
		await physics_frame
	check(not p.swimming and p.global_position.y > -0.4, "Space climbs out onto the bank (%s)" % p.global_position)
	# A low wall, then a ladder.
	p.global_position = Vector3(-1.2, 0.1, -20)
	var l: Dictionary = g.world.ladders[0]
	p.global_position = l["foot"] + Vector3(-0.3, 0.1, 0)
	await wait(0.3)
	check(p.focus != null and p.focus.place_id == "ladder", "the ladder can be reached")
	await tap(KEY_E)
	key(KEY_W, true)
	for i in 500:
		await physics_frame
		if p.ladder.is_empty():
			break
	key(KEY_W, false)
	await wait(2.8)  # Over the edge and onto the feet, as recorded.
	check(p.global_position.y > 6.0 and p.ladder.is_empty() and p.is_on_floor(), "it leads to the roof (%.1f m)" % p.global_position.y)
	p.global_position = Vector3(0, 9, 8)
	p.velocity = Vector3.ZERO
	await wait(1.9)
	check(p.down, "a long fall knocks you down")
	var took := 1.9
	while (p.down or p.frozen) and took < 12.0:
		await wait(0.1)
		took += 0.1
	check(took < 9.0, "and you get up again (after %.1f s)" % took)
	# Weather.
	for id: String in g.weather.KINDS:
		g.weather.set_to(id, true)
		await wait(0.1)
	g.weather.set_to("rain", true)
	check(g.nature.rain > 0.5 and g.weather.grip() < 0.85 and g.light_node.gloom > 0.9, "rain wets the road and darkens the sky")
	var kinds := {}
	for d in 40:
		gs.day = d
		g.weather.new_day()
		kinds[g.weather.now] = true
	gs.day = 0
	check(kinds.size() >= 5, "the days differ: %s" % [kinds.keys()])

func living() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	var c: Dictionary = gs.city
	var bag: Node = g.city.bag
	g.hands.auto = 0.9
	await free_talk()
	# The body.
	c["health"] = 50.0
	g.city.needs.eat(g.city.bag.items["dates"], "dates")
	check(float(c["health"]) > 52.0, "food heals (%.0f)" % float(c["health"]))
	c["food"] = 0.0
	g.city.needs.pass_time(20.0)
	check(float(c["health"]) > 52.0 and g.city.needs.signs().is_empty(), "nobody has to eat")
	g.city.needs.rest(3.0)
	check(g.city.needs.rested() >= 3.0, "sleep gives stronger breath for some hours")
	# Running obeys the bar.
	p.global_position = LAWN
	g.city.body.stamina = 0.12
	key(KEY_SHIFT, true)
	key(KEY_W, true)
	await wait(0.6)
	check(p.sprint, "a full stride as long as there is breath")
	for k in 40:
		await wait(0.1)
		if p.winded:
			break
	await wait(0.6)
	check(p.winded and not p.sprint and Vector2(p.velocity.x, p.velocity.z).length() < p.walk_speed + 0.3, "nobody runs on an empty bar (%.1f m/s)" % Vector2(p.velocity.x, p.velocity.z).length())
	key(KEY_W, false)
	await wait(2.4)
	key(KEY_W, true)
	await wait(0.5)
	check(p.sprint, "and runs again when some is back (%.2f)" % g.city.body.stamina)
	key(KEY_W, false)
	key(KEY_SHIFT, false)
	g.city.body.stamina = 1.0
	# The bag.
	await tap(KEY_I)
	await sheet("Dates")
	await sheet("Eat it")
	await sheet("")
	await calm_down()
	check(bag.count("dates") == 2, "I opens the bag, and a date is eaten")
	c["bag"].append(["milk", 1, -9])
	check(bag.count("milk") == 0 and not bag.take("milk"), "spoiled milk cannot be used")
	# Shops.
	gs.coins = 200
	clock.hour = 10.0
	g._guard(g.city.trade.visit.bind("household"))
	await sheet("Buy")
	for i: String in ["Toolbox", "Screws", "Wooden plank", "Light bulb", "Tin of paint"]:
		await sheet(i)
	await sheet("")
	await calm_down()
	check(bag.has("toolbox") and bag.has("plank") and gs.coins < 165, "things are bought at the household shop")
	var before: int = g.city.trade.price("pots", "household")
	for lucky in 50:  # A day on which the shopkeeper is in a good mood.
		g.city.trade.rng.seed = lucky
		if g.city.trade.rng.randf() > 0.75:
			g.city.trade.rng.seed = lucky
			break
	g._guard(g.city.trade._haggle.bind("household"))
	await pick("Ask for a better price")
	await calm_down()
	check(g.city.trade.price("pots", "household") < before, "haggling lowers the price")
	bag.add("cloth", 1)
	var had: int = gs.coins
	g._guard(g.city.trade.visit.bind("household"))
	await sheet("Sell")
	await sheet("Roll of cloth")
	await calm_down()
	check(gs.coins > had and not bag.has("cloth") and int(c["income"]["clean"]) > 0, "and goods are sold")
	seed(3)
	g.city.trade.rng.seed = 5
	had = gs.memory.size()
	for i in 6:
		g._guard(g.city.trade.wrong_change.bind("shop", 10))
		await wait(0.1)
		await calm_down()
	check(gs.memory.slice(had).any(func(m: Dictionary) -> bool: return m["id"] == "wrong_change" and m["axis"] == "people"), "wrong change can be given back, and is remembered")
	# Cooking.
	g._guard(g.city.kitchen.cook)
	await sheet("Lentil soup")
	await calm_down()
	check(gs.city["skills"].has("cooking") and bag.count("lentils", "store") == 1, "soup is cooked from what is at home")
	# The fridge: groceries put away with their age, one taken, one eaten.
	bag.list("store").clear()
	bag.list().append(["apple", 3, gs.day - 1])
	bag.list("store").append(["bread", 1, gs.day - 9])
	g._guard(g.city.kitchen.fridge)
	await sheet("Put away the food in your bag")
	check(bag.count("apple", "store") == 3 and bag.count("apple") == 0, "groceries are put away")
	check(bag.list("store").any(func(s: Array) -> bool: return s[0] == "apple" and int(s[2]) == gs.day - 1), "and keep their age")
	await sheet("Throw out what is spoiled")
	check(not bag.list("store").any(bag.spoiled), "what has spoiled is thrown out")
	await sheet("Apple")
	await sheet("Put one in the bag")
	await sheet("Apple")
	await sheet("Put all 2")
	check(bag.count("apple") == 3 and bag.count("apple", "store") == 0, "one is taken, then the rest")
	await sheet("")
	await calm_down()
	check(not g.sheet.visible and g.sheet.skin == "", "the fridge is closed")
	# Repairs.
	var r: Dictionary = g.city.repairs.list.filter(func(x: Dictionary) -> bool: return g.city.repairs.broken(x))[0]
	bag.add(r["needs"])
	p.global_position = Vector3(r["pos"][0], 0.1, r["pos"][2])
	await wait(0.3)
	check(p.focus != null and str(p.focus.place_id).begins_with("repair_"), "a broken thing can be reached")
	g._guard(g.city.repairs.mend.bind(r))
	await calm_down()
	check(not g.city.repairs.broken(r) and gs.memory[-1]["id"].begins_with("repair_"), "it is mended")
	# Promises.
	g.city.replied({"id": "groceries", "items": ["honey", "coffee"]}, 0)
	check(g.city.promises.list().size() == 1 and g.city.goals_list().size() == 1, "a promise is written down")
	bag.add("honey")
	bag.add("coffee")
	check(g.city.promises.bring_home() and g.city.promises.list().is_empty() and gs.trust("mother") > 5.0, "and kept")
	g.city.replied({"id": "groceries", "items": ["honey"]}, 0)
	clock.hour = 19.2
	await wait(0.3)
	check(g.city.promises.list().is_empty() and gs.memory[-1]["choice"] == "broken" and g.city.phone.unread() == 1, "or broken, and a message comes")
	# The phone.
	for app: String in ["Messages", "Weather", "Prayer times", "Scroll"]:
		g._guard(g.city.phone.open)
		await sheet(app)
		await wait(0.1)
		await calm_down()
	check(float(c["screen"]) == 0.5, "scrolling costs half an hour")
	await g.city.phone.snap()
	check(int(c["photos"]) == 1, "a photo is taken")
	g._guard(g.city.phone.notes)
	await sheet("")
	await calm_down()
	# Tasks, played with the keys.
	g.hands.auto = -1.0
	var out := []
	var run := func(kind: String) -> void: out.append(await g.hands.play(kind, kind, 5))
	run.call("order")
	for i in 900:
		await process_frame
		if not g.hands.visible:
			break
		if g.hands.word != "":
			await tap(g.hands.KEYS[g.hands.word[0]])
	run.call("timing")
	for i in 1500:
		await process_frame
		if not g.hands.visible:
			break
		if g.hands.at > g.hands.zone.x + 0.04:
			await tap(KEY_E)
	run.call("steady")
	for i in 900:
		await process_frame
		if not g.hands.visible:
			break
		key(KEY_A, g.hands.at > 0.55)
		key(KEY_D, g.hands.at < 0.45)
	key(KEY_A, false)
	key(KEY_D, false)
	check(out.size() == 3 and out[0] > 0.9 and out[1] > 0.9 and out[2] > 0.6, "hand tasks can be won with the keys %s" % [out])
	# Missed prayers, saving in the middle of a day, and the night.
	clock.hour = 15.0
	gs.prayed = []
	c["qada"] = []
	clock.advance(1.0)
	check(c["qada"] == ["dhuhr"], "a missed prayer is owed")
	gs.wudu = true
	clock.hour = 9.0
	Engine.time_scale = 8.0
	check("Make up Dhuhr" == g._prompt_for("home_mat"), "and can be made up")
	g._guard(g._pray.bind("home_mat", g.city.owed(), true))
	await settle()
	Engine.time_scale = 1.0
	check(c["qada"].is_empty() and gs.memory[-1]["id"] == "prayer_made_up", "it is made up")
	p.global_position = Vector3(5, 0.1, 5)
	clock.hour = 13.5
	g.city.save()
	var coins: int = gs.coins
	gs.new_life({})
	check(gs.load_game(true) and gs.explore and gs.coins == coins and gs.city["skills"].has("trade"), "the open city has its own save")
	reload_current_scene()
	await wait(4.5)
	g = current_scene
	check(absf(clock.hour - 13.5) < 0.2 and g.player.global_position.distance_to(Vector3(5, 0, 5)) < 1.0, "it goes on at the same hour and place")
	await calm_down()
	clock.hour = 21.0
	gs.city["rested"] = 0.0
	g._guard(g.city.bed)
	await pick("Sleep until just before Fajr")
	await wait(12.0)  # To the bed, down, the night, and up again.
	check(gs.day == 1 and clock.hour < 5.5 and float(gs.city["rested"]) > 4.0 and gs.prayed.is_empty(), "sleep brings a new day")
	check(g.city.phone.unread() >= 1, "Mother writes in the morning")

## The wide city: vehicles and their care, the law, places to find, taxi, second bus line and other masjids.
func motor() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	var c: Dictionary = gs.city
	var car: CharacterBody3D = g.rides.car
	gs.coins = 3000
	g.weather.set_to("clear")
	var go := func(at: Vector3) -> void:
		p.global_position = at + Vector3(0, 0.1, 0)
		p.velocity = Vector3.ZERO
	# Fuel.
	check(car.state["kind"] == "family" and c["vehicles"].size() == 1, "the family car is yours to look after")
	var pump: Vector3 = g.world.places["fuel"]["pos"]
	car.global_position = pump + Vector3(3, 0.02, 0)
	go.call(pump)
	await wait(0.4)
	await tap(KEY_E)
	await sheet("Fill it up")
	await calm_down()
	check(float(car.state["fuel"]) == 40.0 and gs.coins < 3000, "the tank is filled and paid for")
	# Driving burns fuel, and an empty tank stops the car.
	for o: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(o)
	for n: Node3D in g.crowd.strangers:
		n.busy = true
		n.global_position = Vector3(0, -20, 0)
	await both_hurt(g)
	car.global_position = Vector3(1.75, 0.02, 38)
	car.rotation.y = PI
	g.rides._drive()
	await wait(0.3)
	key(KEY_W, true)
	await wait(2.0)
	var fast: float = car.speed
	check(float(car.state["fuel"]) < 40.0 and fast > 7.0, "driving burns fuel (%.2f l left)" % car.state["fuel"])
	# On a wet road the same bend slides more.
	var slides := []
	for wet: float in [0.0, 1.0]:
		g.nature.wet = wet
		car.global_position = Vector3(1.75, 0.02, 200)
		car.rotation.y = PI
		car.speed = 19.0
		car.slip = 0.0
		var most := 0.0
		key(KEY_A, true)
		for i in 40:
			await physics_frame
			g.nature.wet = wet
			most = maxf(most, absf(car.slip))
		key(KEY_A, false)
		slides.append(most)
	check(slides[1] > slides[0] + 0.1, "wet roads are slippery (%.2f, %.2f)" % slides)
	# But a driver keeps the car: a quick swerve to both sides in the rain, also on worn tyres.
	for tyres: float in [100.0, 40.0]:
		car.state["tyres"] = tyres
		car.global_position = Vector3(1.75, 0.02, 200)
		car.rotation.y = PI
		car.speed = 14.0
		car.slip = 0.0
		var most := 0.0
		for leg: Array in [[KEY_A, 24], [KEY_D, 44], [KEY_A, 20], [KEY_W, 0]]:
			key(leg[0], leg[1] > 0)
			for i: int in leg[1]:
				await physics_frame
				g.nature.wet = 1.0
				most = maxf(most, absf(car.slip))
			key(leg[0], false)
		var calm := 0
		while absf(car.slip) > 0.3 and calm < 200:
			await physics_frame
			calm += 1
		check(most < 2.2 and calm < 36, "a swerve in the rain stays in hand, tyres %d (slides %.2f m/s, calm after %.1f s)" % [int(tyres), most, calm / 60.0])
	car.state["tyres"] = 100.0
	g.nature.wet = 0.0
	key(KEY_W, true)
	# Up the hill.
	car.global_position = Vector3(0, 0.1, 222)
	car.global_position.y = g.world.Outskirts.height(0, 222) + 0.1
	car.rotation.y = 0.0
	car.speed = 6.0
	var low: float = car.global_position.y
	await wait(2.5)
	check(car.global_position.y > low + 1.0, "the car climbs the hill (%.1f m)" % (car.global_position.y - low))
	car.state["fuel"] = 0.0
	car.global_position = Vector3(1.75, 0.02, 38)
	car.rotation.y = PI
	car.speed = 5.0
	await wait(4.0)
	check(absf(car.speed) < 0.2, "without fuel it rolls to a stop")
	key(KEY_W, false)
	# Speeding, a fine, and the police.
	car.state["fuel"] = 30.0
	seed(3)
	c["heat"] = 0.0
	c["fines"].clear()
	g.city.law.last.clear()
	g.city.law.offence("speeding", true)
	check(g.city.law.owed() == 14 and c["messages"].size() > 0, "a fine comes by phone")
	c["heat"] = 6.0
	g._guard(g.city.law.pulled_over)
	await wait(0.2)
	popup.choose(0)
	await calm_down()
	check(float(c["heat"]) == 0.0, "owning up settles it")
	car.global_position = Vector3(1.0, 0.02, 25)
	car.speed = 0.0
	await tap(KEY_E)
	for i in 80:  # Until they are out: that takes as long as it does in the recording.
		if g.rides.mode == "" and not g.rides.stepping:
			break
		await wait(0.1)
	check(g.rides.mode == "" and car.state["bad_park"], "a car left in the road is bad parking")
	go.call(g.world.venues["police"]["at"])
	await wait(0.4)
	await tap(KEY_E)
	await sheet("Pay your fines")
	await calm_down()
	check(g.city.law.owed() == 0, "fines are paid at the police station")
	# The workshop.
	car.state.merge({"engine": 50.0, "tyres": 40.0, "dents": 30.0}, true)
	car.global_position = g.world.venues["garage"]["door"] + Vector3(4, 0.02, -3)
	go.call(g.world.venues["garage"]["at"])
	await wait(0.4)
	await tap(KEY_E)
	await sheet("New tyres")
	await sheet("Tuned engine")
	g.hands.auto = 1.0
	await sheet("Work on it yourself")
	await sheet("New paint")
	await sheet("Teal")
	await sheet("")
	await calm_down()
	check(float(car.state["tyres"]) == 100.0 and int(car.state["ups"]["engine"]) == 1 and float(car.state["dents"]) < 30.0 and car.state["color"] == "2f7d6b", "the car is mended, tuned and painted")
	# A motorbike.
	go.call(g.world.venues["dealer"]["at"])
	await wait(0.4)
	await tap(KEY_E)
	await sheet("Buy")
	await sheet("Motorbike")
	await sheet("")
	await calm_down()
	check(c["vehicles"].size() == 2 and g.rides.fleet.size() == 2, "a motorbike is bought")
	var bike: CharacterBody3D = g.rides.fleet[1]
	go.call(bike.global_position + Vector3(1.2, 0, 0))
	await wait(0.5)
	await tap(KEY_E)
	await wait(0.4)
	for i in 60 * 8:  # The leg goes over the saddle first.
		if g.rides.mode == "drive" and not p.frozen:
			break
		await physics_frame
	await wait(0.6)
	check(g.rides.mode == "drive" and g.rides.car == bike and p.model.visible, "you sit on it, for all to see")
	await tap(KEY_E)
	for i in 60 * 8:
		if g.rides.mode == "":
			break
		await physics_frame
	await wait(0.4)
	check(g.rides.mode == "" and p.model.visible, "and get off again")
	# Places.
	var known: Dictionary = c["known"]
	check(known.has("garage") and known.has("dealer") and not known.has("farm"), "places you have been to are on the map")
	go.call(Vector3(0, g.world.Outskirts.height(0, 288) + 0.2, 288))
	await wait(1.6)
	check(known.has("view_summit") and known.has("farm"), "the hill shows you the country around")
	g.city.atlas.set_mark(Vector2(30, 60))
	check(g.world.places.has("own_mark"), "your own mark is on the map")
	go.call(Vector3(30, 0, 60))
	await wait(1.4)
	check(not g.world.places.has("own_mark"), "and goes when you arrive")
	g._guard(g.city.atlas.taxi)
	await sheet(g.world.venues["farm"]["name"])
	await wait(1.5)
	await calm_down()
	check(p.global_position.distance_to(g.world.venues["farm"]["door"]) < 3.0, "a taxi brings you to the farm")
	# Prayer in another masjid.
	clock.hour = 13.0
	gs.wudu = true
	go.call(g.world.places["mat_west_masjid"]["pos"])
	await wait(0.4)
	check(p.focus_prompt.begins_with("Pray Dhuhr"), "you can pray in the west masjid (%s)" % p.focus_prompt)
	# Buying in the Old Quarter.
	go.call(g.world.venues["herbs"]["at"])
	await wait(0.4)
	await tap(KEY_E)
	await sheet("Buy")
	await sheet("Honey")
	await calm_down()
	check(g.city.bag.count("honey") > 0, "honey is bought from the herbalist")
	# All is kept.
	g.city.save()
	gs.load_game(true)
	check(gs.city["vehicles"].size() == 2 and gs.city["known"].has("farm"), "vehicles and places are saved")

## Every encounter through every way out, with good and with clumsy hands.
func events() -> void:
	var g := await quiet()
	var d: Node = g.city.director
	d.quick = true
	d.gap = 1e9
	PrayerClock_stop()
	var p: CharacterBody3D = g.player
	var ways := 0
	var faults := []
	var fresh: Dictionary = gs.city.duplicate(true)
	for e: Dictionary in d.list:
		if e["ways"].size() < 3:
			faults.append([e["id"], "too few ways"])
		for i in e["ways"].size() + 1:
			for hand: float in [1.0, 0.0]:
				var w: Dictionary = e["ways"][i] if i < e["ways"].size() else {}
				if hand == 0.0 and not w.has("play"):
					continue
				gs.coins = 50
				gs.city = fresh.duplicate(true)
				for item: String in ["tyre_kit", "water_bottle", "rope", "first_aid", "cat_food", "toolbox", "bread", "torch", "eggs"]:
					g.city.bag.add(item)
				g.hands.auto = hand
				clock.hour = 13.0
				var before: int = gs.memory.size()
				if e["where"] == ["phone"]:
					if i == e["ways"].size():
						continue
					d.answered({"enc": e["id"]}, i)
				else:
					d.now = {}
					if not d.stage(e, Vector3(-22 if e["where"] != ["home"] else -14, 0, 20)):
						faults.append([e["id"], "cannot be staged"])
						continue
					g._guard(d.begin)
					for k in 90:
						if popup.visible:
							break
						await process_frame
					if popup.count != e["ways"].size() + 1 or popup.body.contains("{"):
						faults.append([e["id"], "words", popup.body])
					popup.choose(i)
				for k in 400:
					await process_frame
					if not g.busy and gs.memory.size() > before:
						break
				ways += 1
				if gs.memory.size() == before or g.busy or gs.coins < 0:
					faults.append([e["id"], i, "did not finish"])
				var said: String = g.hud.toast_box.text
				if said.contains("{") or (i < e["ways"].size() and said.length() < 12):
					faults.append([e["id"], i, said])
				if i < e["ways"].size() and gs.memory[-1]["choice"] != w["id"]:
					faults.append([e["id"], i, "wrong way", gs.memory[-1]["choice"]])
				d._send_home()
	check(faults.is_empty(), "%d ways through %d encounters all work %s" % [ways, d.list.size(), faults.slice(0, 6)])
	check(d.list.size() >= 40 and ways > 200, "there are at least forty encounters")
	check(d.lingering.size() < 3, "nobody is left standing in a scene")

func PrayerClock_stop() -> void:
	root.get_node("PrayerClock").running = true

## Living streets: scenes appear by themselves out of sight, people know each other, weather, good works.
func street() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	var d: Node = g.city.director
	var go := func(at: Vector3) -> void:
		p.global_position = at + Vector3(0, 0.1, 0)
		p.velocity = Vector3.ZERO
	clock.hour = 10.0
	g.weather.set_to("clear", true)
	seed(5)
	d.rng.seed = 5
	d.gap = 1e9
	clock.running = true
	# Places are found in every kind of district, never in front of the player's eyes.
	var where := {"street": Vector3(-5, 0, 6), "market": Vector3(62, 0, 14), "old quarter": Vector3(-148, 0, -118), "country": Vector3(-20, 0, 200), "docks": Vector3(112, 0, 190)}
	for id: String in where:
		go.call(where[id])
		await wait(0.3)
		var place: Dictionary = d._find_place()
		check(not place.is_empty() and d.unseen(place["at"]) and d.road_near(place["at"]) > 4.2, "a scene finds room: %s" % id)
	go.call(where["street"])
	# One scene from beginning to end, on foot and by hand.
	var e: Dictionary = d.by_id["fallen_bags"]
	await wait(0.3)
	check(d.stage(e), "the scene is set")
	var n: Node3D = d.now["cast"][0]
	var key: String = n.get_meta("key")
	check(n.visible and n.busy and n.global_position.distance_to(d.now["at"]) < 1.0, "%s stands there" % n.get_meta("who"))
	go.call(d.now["at"] + d.now["node"].basis.z * 1.5)
	await wait(0.6)
	check(p.focus_prompt == "Help with the shopping", "you can take part (%s)" % p.focus_prompt)
	await tap(KEY_E)
	await pick("Pick everything up")
	await wait(4.0)
	check(gs.trust(key) >= 5.0 and gs.memory[-1]["choice"] == "gather" and not g.busy and not p.frozen, "helping is remembered by %s" % n.get_meta("who"))
	await wait(3.0)
	check(not n.has_meta("scene") and n.route.size() > 0, "and goes on (scene %s, route %d, waiting %s, time %.1f)" % [n.has_meta("scene"), n.route.size(), d.lingering, d.time])
	# News travels to friends.
	var friend: Node3D = g.city.folk.friends_of(n)[0]
	var was: float = gs.trust(friend.get_meta("key"))
	g.city.folk.morning()
	check(gs.trust(friend.get_meta("key")) > was or friend == n, "a friend of theirs hears of it")
	check(g.city.folk.home_of(n) != "", "everybody lives somewhere (%s)" % g.city.folk.home_of(n))
	# Messages that come back days later.
	d._later({"days": 1, "from": "Bilal", "text": "Here it is.", "coins": 12})
	gs.day += 1
	var had: int = gs.coins
	await wait(1.2)
	check(gs.coins == had + 12 and gs.city["messages"][0]["from"] == "Bilal", "a loan comes back")
	# Phone encounters.
	d.stage(d.by_id["prize"])
	check(gs.city["messages"][0]["reply"]["enc"] == "prize", "some things come by phone")
	# Rain.
	g.city.bag.add("umbrella")
	g.weather.set_to("rain", true)
	go.call(Vector3(-5, 0, 6))
	await wait(0.6)
	check(p.holds_brolly() and g.crowd.strangers.any(func(o: Node3D) -> bool: return o.brolly != null and o.brolly.visible), "umbrellas open in the rain (you %s, %d others, rain %.2f, indoors %s busy %s)" % [p.holds_brolly(), g.crowd.strangers.filter(func(o: Node3D) -> bool: return o.brolly != null).size(), g.crowd.rain, p.indoors, g.busy])
	check(g.world.traffic.careful < 0.95 and g.city.market_factor("umbrella") > 1.0, "traffic slows, umbrellas cost more")
	g.weather.set_to("clear", true)
	await wait(0.4)
	check(not p.holds_brolly(), "and close again")
	# Good works.
	g.hands.auto = 1.0
	go.call(g.world.venues["food_bank"]["at"])
	await wait(0.4)
	await tap(KEY_E)
	await sheet("Pack boxes")
	await calm_down()
	check(gs.memory[-1]["id"] == "food_bank", "helped at the food bank")
	go.call(g.world.places.get("sick", {"pos": g.world.venues["hospital"]["door"] + Vector3(4.2, 0, 1.0)})["pos"])
	await wait(0.4)
	await tap(KEY_E)
	await pick("Only listen")
	await calm_down()
	check(gs.memory[-1]["id"] == "visited_sick", "visited the sick (%s)" % p.focus_prompt)
	g.city.bag.add("sapling")
	for at: Vector3 in [Vector3(-30, 0, 190), Vector3(-52, 0, 200), Vector3(20, 0, 200), Vector3(30, 0, 230), Vector3(-60, 0, 240)]:
		go.call(at + Vector3(0, d._ground(at), 0))
		await wait(0.3)
		g._guard(g.city.works.plant)
		await calm_down()
		if g.city.works.grown.size() > 0:
			break
	check(gs.city.get("trees", []).size() == 1 and g.city.works.grown.size() == 1, "a tree is planted (%s, free %s)" % [g.hud.toast_box.text, d._free(p.global_position + Vector3(1, 0, 0))])
	g.city.save()
	gs.load_game(true)
	check(gs.city["trees"].size() == 1 and gs.city["met"].has("fallen_bags"), "trees and meetings are saved")

## The arrow on the map, and the way to a mark.
func guide() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	var way: Node = g.city.guide
	g.city.director.gap = 1e9
	var Roads: GDScript = load("res://scripts/world/roads.gd")
	# On foot the arrow points where the walk goes, whatever the camera does.
	p.global_position = LAWN
	for yaw: float in [0.0, 1.2, -2.4]:
		p.yaw = yaw
		var from: Vector3 = p.global_position
		key(KEY_W, true)
		await wait(0.9)
		var gone: Vector3 = p.global_position - from
		check(absf(angle_difference(way.facing(), atan2(gone.x, gone.z))) < 0.25, "the arrow follows the walk (camera %.1f)" % yaw)
		key(KEY_W, false)
		await wait(0.3)
	# In a car it is the car that points.
	var car: CharacterBody3D = g.rides.car
	car.global_position = Vector3(1.75, 0.02, 60)
	car.rotation.y = 0.0
	g.rides._drive()
	await wait(0.4)
	car.rotation.y = 1.5
	await wait(0.2)
	check(absf(angle_difference(way.facing(), 1.5)) < 0.1, "in a car the arrow turns with the car")
	# A mark on the map gives a way that stays on open roads.
	for goal: Vector2 in [Vector2(140, -180), Vector2(-200, 10), Vector2(148, 210), Vector2(-39.5, 39.5)]:
		car.global_position = Vector3(1.75, 0.02, 60)
		await physics_frame
		await physics_frame
		g.city.atlas.set_mark(goal, "there")
		var line: PackedVector2Array = way.path
		var ok: bool = line.size() > 2
		for i in range(1, line.size() - 2):
			var mid: Vector2 = (line[i] + line[i + 1]) / 2.0
			ok = ok and float(way._on_road(mid)[0]) < 0.5
		check(ok and way.left < 3.0 * goal.distance_to(Vector2(0, 60)) + 60.0, "a way to %s over the roads, %d m" % [goal, int(way.left)])
	# The words fit the bend.
	car.global_position = Roads.at(Vector2i(2, 3)) + Vector3(0, 0.02, 20)
	car.rotation.y = PI
	await wait(0.1)
	g.city.atlas.set_mark(Vector2(39.5, 39.5), "the corner")
	check(way.turn == "right" and absf(way.turn_in - 20.0) < 2.0, "right in 20 m (%s in %d)" % [way.turn, int(way.turn_in)])
	car.rotation.y = 0.0
	await wait(0.1)
	way.find()
	check(way.turn == "back", "facing the wrong way it says turn round (%s)" % way.turn)
	# Being there takes the mark away.
	car.global_position = Vector3(39.5, 0.02, 41)
	await wait(1.0)
	check(not way.on and gs.city["mark"].is_empty(), "arriving ends the guidance")
	g.rides._stop_driving()
	await wait(0.3)
	# The app on the phone.
	g._guard(g.city.phone.open)
	await wait(0.4)
	await sheet("Navigate")
	await wait(0.2)
	await sheet("Home")
	await wait(0.3)
	check(way.on and way.name_text == "Home", "the phone shows the way home (%s)" % way.name_text)

## Fat, muscle and the meters that change how the game plays.
func physique() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	var ph: Node = g.city.physique
	var c: Dictionary = gs.city
	g.city.director.gap = 1e9
	p.global_position = LAWN
	var front := func() -> float:  # How far the body reaches forward.
		var most := 0.0
		var a: Array = (g.actions.Look.skeleton_of(p.model).get_node("Body") as MeshInstance3D).mesh.surface_get_arrays(0)
		for v: Vector3 in a[Mesh.ARRAY_VERTEX]:
			if v.y > 0.95 and v.y < 1.15:
				most = maxf(most, v.z)
		return most
	var slim: float = front.call()
	c["food"] = 95.0
	for i in 12:
		c["food"] = 95.0
		g.city.needs.eat(g.city.bag.items["date_cake"], "date_cake")
	check(ph.fat > 60.0 and ph.full > 0.0, "eating far too much makes you fat (%.0f) and heavy" % ph.fat)
	check(front.call() > slim + 0.03, "and the belly shows it (%.3f, was %.3f)" % [front.call(), slim])
	check(ph.weight() > 80.0 and ph.speed() < 0.9 and ph.breath() > 1.2, "more weight, less speed, less breath (%.0f kg)" % ph.weight())
	var fat: float = ph.fat
	c["food"] = 5.0
	g.city.needs.pass_time(16.0)
	check(ph.fat < fat - 5.0, "days with little food take it away again (%.0f)" % ph.fat)
	fat = ph.fat
	c.merge({"food": 60.0, "water": 60.0, "energy": 90.0}, true)
	var strong: float = ph.muscle
	key(KEY_SHIFT, true)
	key(KEY_W, true)
	await wait(4.0)
	key(KEY_W, false)
	key(KEY_SHIFT, false)
	check(ph.fat < fat, "running burns fat")
	ph.work(20.0)
	var fed: float = ph.muscle - strong
	strong = ph.muscle
	c["food"] = 5.0
	ph.work(20.0)
	check(fed > 5.0 and ph.muscle - strong < fed * 0.75, "training builds muscle, and more of it after a meal (%.1f and %.1f)" % [fed, ph.muscle - strong])
	ph.muscle = 85.0
	var hard: float = ph.force()
	ph.muscle = 15.0
	check(hard > 1.3 and ph.force() < 0.95, "muscle gives force (%.2f and %.2f)" % [hard, ph.force()])
	c["fat"] = 90.0
	gs.save_game()
	gs.load_game()
	check(is_equal_approx(float(gs.city["fat"]), 90.0), "the body is saved")

## Aircraft that are flown alone, the parachute, the train's handle, and vehicles that stand about.
func pilot() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	var a: Node = g.city.pilot
	g.city.director.gap = 1e9
	gs.earn(200)
	check(a.crafts.size() == 4 and a.walls.size() == 10, "four aircraft, and the walls of the city do not stop them (%d, %d)" % [a.crafts.size(), a.walls.size()])
	var small: Dictionary = a.crafts[0]
	var heli: Dictionary = a.crafts[1]
	var jet: Dictionary = a.crafts[3]
	# None of them stands inside something.
	for c: Dictionary in a.crafts:
		var n: Node3D = c["node"]
		var q := PhysicsShapeQueryParameters3D.new()
		q.exclude = [c["body"].get_rid()]
		var free := true
		for piece: Array in a._pieces(c):
			q.shape = piece[0]
			q.transform = n.global_transform * Transform3D(Basis.IDENTITY, piece[1])
			free = free and p.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
		check(free, "the %s stands free at %s" % [c["kind"], n.global_position])
	# Renting needs skill.
	p.global_position = small["node"].global_transform * Vector3(2.4, 0.1, 0)
	await wait(0.6)
	check(p.focus_prompt == "Climb into the small aeroplane", "the door can be opened (%s)" % p.focus_prompt)
	g._guard(a.climb_in.bind(small))
	await wait(0.4)
	check(g.sheet.offs[0], "nobody rents it to a beginner")
	gs.city["skills"]["flying"] = 100.0
	g.sheet.choose(g.sheet.offs.size() - 1)
	await wait(0.4)
	g._guard(a.climb_in.bind(small))
	await wait(0.4)
	var coins: int = gs.coins
	g.sheet.choose(0)
	await wait(0.6)
	check(g.rides.mode == "pilot" and gs.coins == coins - 25 and not gs.city.has("wanted"), "rented, and nobody is after you")
	var n: Node3D = small["node"]
	# From the runway.
	n.position = Vector3(-318, 0, 190)
	n.rotation = Vector3.ZERO
	key(KEY_W, true)
	await wait(4.5)
	key(KEY_W, false)
	key(KEY_S, true)
	await wait(4.0)
	key(KEY_S, false)
	check(small["aloft"] and n.position.y > 8.0, "it flies (%.0f m high, %.0f m/s)" % [n.position.y, small["speed"]])
	var was := n.rotation.y
	key(KEY_A, true)
	await wait(3.0)
	key(KEY_A, false)
	check(angle_difference(was, n.rotation.y) > 0.4, "it turns left (%.2f)" % angle_difference(was, n.rotation.y))
	check(absf(angle_difference(g.city.guide.facing(), n.rotation.y)) < 0.05, "the map shows where the nose points")
	await wait(3.0)
	# The throttle stays where it is left, and there is more than one way to slow down.
	var up_there := func(speed: float, power: float) -> void:
		n.position = Vector3(-100, 140, 100)
		n.rotation = Vector3.ZERO
		small.merge({"aloft": true, "speed": speed, "throttle": power, "pitch": 0.0, "bank": 0.0, "flaps": 0}, true)
	up_there.call(36.0, 0.5)
	await wait(2.0)
	check(absf(float(small["throttle"]) - 0.5) < 0.01 and absf(small["speed"] - 32.0) < 5.0, "hands off, the power stays (%.0f %%, %.0f m/s)" % [small["throttle"] * 100.0, small["speed"]])
	key(KEY_CTRL, true)
	await wait(1.6)
	key(KEY_CTRL, false)
	check(small["throttle"] < 0.05, "less power (%.0f %%)" % (small["throttle"] * 100.0))
	up_there.call(45.0, 0.0)
	await wait(2.0)
	var glide: float = 45.0 - small["speed"]
	up_there.call(45.0, 0.0)
	key(KEY_SPACE, true)
	await wait(2.0)
	key(KEY_SPACE, false)
	var braked: float = 45.0 - small["speed"]
	check(glide > 3.0 and braked > glide * 1.8, "it slows down in the air: %.1f m/s without power, %.1f with the air brake" % [glide, braked])
	check(small["aloft"] and n.position.y > 90.0, "and does not fall like a stone (%.0f m)" % n.position.y)
	key(KEY_SHIFT, true)
	await wait(2.2)
	key(KEY_SHIFT, false)
	check(small["throttle"] > 0.95, "full power again")
	var plain: float = a.least(small)
	await tap(KEY_F)
	await tap(KEY_F)
	check(small["flaps"] == 2 and a.least(small) < plain * 0.8, "flaps let it fly slower (%.0f instead of %.0f m/s)" % [a.least(small), plain])
	await tap(KEY_F)
	up_there.call(36.0, 0.5)
	was = n.rotation.y
	key(KEY_X, true)
	await wait(1.5)
	key(KEY_X, false)
	check(angle_difference(n.rotation.y, was) > 0.2 and absf(small["bank"]) < 0.05, "the rudder turns it without leaning (%.2f)" % angle_difference(n.rotation.y, was))
	load("res://scripts/options.gd").flags["easy_flying"] = false
	key(KEY_D, true)
	await wait(0.4)
	key(KEY_D, false)
	var leans: float = small["bank"]
	await wait(1.0)
	check(leans > 0.2 and absf(small["bank"] - leans) < 0.02, "without the easy way it stays as it was left (%.2f)" % small["bank"])
	load("res://scripts/options.gd").flags["easy_flying"] = true
	# Down again.
	n.position = Vector3(-318, 6.0, 300)
	n.rotation = Vector3.ZERO
	small["pitch"] = -0.08
	small["bank"] = 0.0
	small["speed"] = 24.0
	key(KEY_SPACE, true)
	for i in 700:
		await physics_frame
		if not small["aloft"] and small["speed"] < 1.0:
			break
	key(KEY_SPACE, false)
	check(not small["aloft"] and not small["wreck"] and small["speed"] < 1.0, "and lands in one piece (%.0f)" % small["health"])
	await tap(KEY_E)
	await wait(0.5)
	check(g.rides.mode == "" and not p.frozen and p.model.visible, "you climb out where you landed")
	# Out of the air under a parachute.
	a.take_off(small)
	await wait(0.2)
	n.position = Vector3(-60, 130, 40)
	small.merge({"aloft": true, "speed": 36.0, "pitch": 0.0, "bank": 0.0}, true)
	await wait(0.4)
	await tap(KEY_E)
	await wait(1.0)
	check(g.rides.mode == "chute" and not a.chute.is_empty() and a.chute["open"] <= 0.0 and a.chute["v"].y < -6.0, "you jump, and fall freely")
	var top := p.global_position.y
	await wait(1.0)
	check(a.chute["v"].y < -13.0 and p.global_position.y < top - 8.0, "faster and faster (%.0f m/s)" % -a.chute["v"].y)
	await tap(KEY_SPACE)
	await wait(2.6)
	check(not a.chute.is_empty() and a.chute["open"] >= 1.0 and a.chute["v"].y > -6.0, "Space opens the parachute, and it slows down")
	var health: float = g.city.body.health
	for i in 3600:
		await physics_frame
		if g.rides.mode == "":
			break
	check(g.rides.mode == "" and not p.frozen and g.city.body.health > health - 15.0 and g.world.water_at(p.global_position).is_empty(), "it sets you down alive at %s" % p.global_position)
	for i in 1200:
		if small["wreck"]:
			break
		await physics_frame
	check(small["wreck"], "the empty aeroplane comes down somewhere")
	# The helicopter.
	gs.city["health"] = 100.0
	p.global_position = heli["node"].global_transform * Vector3(2.0, 0.1, 0)
	a.take_off(heli)
	n = heli["node"]
	await wait(2.5)
	key(KEY_SPACE, true)
	await wait(4.0)
	key(KEY_SPACE, false)
	var up := n.position.y
	check(up > 15.0, "the helicopter goes straight up (%.0f m)" % up)
	var from := n.position
	key(KEY_W, true)
	await wait(3.0)
	key(KEY_W, false)
	check(n.position.distance_to(from) > 25.0 and absf(n.position.y - up) < 12.0, "and forward (%.0f m)" % n.position.distance_to(from))
	n.position = Vector3(-318, 10, 250)
	heli["v"] = Vector3.ZERO
	key(KEY_CTRL, true)
	for i in 400:
		await physics_frame
		if not heli["aloft"]:
			break
	key(KEY_CTRL, false)
	check(not heli["aloft"] and not heli["wreck"], "and sits down softly")
	await tap(KEY_E)
	await wait(0.4)
	check(g.rides.mode == "", "and lets you out")
	a.morning()
	# Taking the passenger plane.
	for i in 600:
		if g.city.flights.standing:
			break
		await physics_frame
	check(g.city.flights.standing, "the passenger plane stands at the building")
	g._guard(a.climb_in.bind(jet))
	await wait(0.4)
	g.sheet.choose(0)
	await wait(0.6)

	check(g.rides.mode == "pilot" and g.city.law.heat() >= 8.0, "taking it makes you wanted")
	n = jet["node"]
	n.position = Vector3(-318, 0, 172)
	n.rotation = Vector3.ZERO
	key(KEY_W, true)
	await wait(6.5)
	key(KEY_W, false)
	key(KEY_S, true)
	await wait(4.0)
	key(KEY_S, false)
	check(jet["aloft"] and n.position.y > 8.0, "the big one flies as well (%.0f m, %.0f m/s)" % [n.position.y, jet["speed"]])
	# Into a tower: the end of the plane, and nearly yours.
	load("res://scripts/options.gd").flags["mortal"] = false
	gs.city["health"] = 100.0
	n.position = Vector3(19.7, 9.0, -60)
	n.rotation = Vector3(0, PI, 0)
	jet.merge({"aloft": true, "speed": 60.0, "pitch": 0.0, "bank": 0.0}, true)
	await wait(1.6)
	check(jet["wreck"] and g.rides.mode != "pilot" and g.city.body.health < 80.0, "a building ends the flight (%.0f health)" % g.city.body.health)
	gs.city.erase("wanted")
	await wait(12.0)
	gs.city["health"] = 100.0
	a.morning()
	check(not jet["wreck"] and not small["wreck"] and small["node"].position.distance_to(small["home"]) < 0.1 and not g.city.flights.taken, "in the morning they stand in their places")
	# The train.
	var t: Node = g.city.trains
	t._bring(g.world.rail[1])
	await wait(0.4)
	t._take_cab(t.here(g.world.rail[1]))
	check(t.cab and g.rides.mode == "train", "you stand at the handle of the train")
	var r: Dictionary = t.riding
	r["dwell"] = 0.05
	t.trains[1 if is_same(r, t.trains[0]) else 0].merge({"d": float(g.world.rail[5]["d"]), "stop": 5, "dwell": 500.0, "v": 0.0}, true)
	await wait(0.3)
	key(KEY_W, true)
	await wait(6.0)
	key(KEY_W, false)
	check(float(r["v"]) > 6.0, "it obeys (%.0f m/s)" % float(r["v"]))
	r["d"] = float(g.world.rail[r["stop"]]["d"]) - 9.0
	r["v"] = 6.0
	key(KEY_S, true)
	for i in 400:
		await physics_frame
		if float(r["dwell"]) > 0.0:
			break
	key(KEY_S, false)
	check(float(r["dwell"]) > 0.0, "and stops at the platform")
	await tap(KEY_E)
	await wait(3.0)
	check(g.rides.mode == "" and not t.cab and not p.frozen, "and you get off")
	# What stands about in the city.
	var kinds := {}
	for w: Dictionary in g.world.parked_cars:
		kinds[w["kind"]] = w
	check(g.city.theft.ABOUT.all(func(x: Array) -> bool: return kinds.has(x[0])), "motorbikes, scooters, a bus and more stand about (%s)" % [kinds.keys()])
	var bus: Dictionary = kinds["bus"]
	p.global_position = g.city.theft.door(bus) + bus["node"].global_basis.x * 0.6
	await wait(0.6)
	check(p.focus_prompt == "Break into this vehicle", "even the bus can be taken (%s)" % p.focus_prompt)

## The settings: pages, keys that move, and the switches for what may happen.
func settings() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	var Controls: GDScript = load("res://scripts/controls.gd")
	var Options: GDScript = load("res://scripts/options.gd")
	g.city.director.gap = 1e9
	Controls.reset()
	await tap(KEY_M)
	await wait(0.2)
	check(g.hud.city.visible, "M opens the map")
	await tap(KEY_ESCAPE)
	await wait(0.2)
	check(not g.hud.city.visible and not popup.visible and not paused, "Esc closes the map and nothing else")
	await tap(KEY_ESCAPE)
	await process_frame
	check(popup.visible and popup.texts == ["Continue", "Settings", "Save and leave the city"], "the pause menu is short (%s)" % [popup.texts])
	popup.choose(1)
	await process_frame
	await process_frame
	var s: Control = g.settings
	check(s.visible and paused, "the settings open, and the game waits")
	for page: String in s.PAGES:
		s.show_page(page)
		await process_frame
		check(s.body.get_child_count() > 1, "page %s has something on it" % page)
	# Haze, glow, blur and grain: each goes off and on by itself.
	var day: Node = get_first_node_in_group("sun").get_meta("day")
	var lens: CompositorEffect = load("res://scripts/world/lens.gd").new()
	var shown := func() -> Array:
		lens.choose(Options.on("motion"), Options.on("grain"))
		return [day.env.volumetric_fog_enabled, lens.blurs and lens.enabled, lens.grains and lens.enabled, day.env.glow_enabled]
	var ids := ["fog", "motion", "grain", "bloom"]
	for i in 4:
		for yes: bool in [false, true]:
			for id: String in ids:
				Options.set_flag(id, yes if id == ids[i] else not yes)
			Options.apply(g)
			var now: Array = shown.call()
			check(range(4).all(func(k: int) -> bool: return now[k] == (yes if k == i else not yes)), "%s alone is %s (%s)" % [ids[i], "on" if yes else "off", now])
	for id: String in ids:
		Options.set_flag(id, true)
	Options.apply(g)
	# The screen stays free of small remarks and of keys.
	g.hud.toast_box.hide()
	g.hud.comment("A small thing happened.")
	check(not g.hud.toast_box.visible, "small remarks stay away")
	g.hud.show_toast("Something that matters.")
	check(g.hud.toast_box.visible, "warnings and speech are shown")
	# Another key for using things.
	s.show_page("Keys")
	s._ask_key("interact")
	await tap(KEY_F)
	check(Controls.named("interact") == "F" and g.hud.key_cap.text == "F", "E becomes F, also on the screen")
	s._ask_key("grab")
	await tap(KEY_F)
	check(Controls.named("grab") == "F" and Controls.named("interact") == "G", "two actions trade keys when they want the same one")
	s._ask_key("push")
	await tap(KEY_ESCAPE)
	check(Controls.named("push") == "X" and s.visible, "Esc leaves a key as it was")
	Controls.reset()
	s._ask_key("move_forward")
	await tap(KEY_T)
	check(Controls.words("WASD to ride, A and D turn, E to get off. A boat.") == "T A S D to ride, A and D turn, E to get off. A boat.", "texts name the chosen keys (%s)" % Controls.words("WASD to ride, A and D turn, E to get off. A boat."))
	Controls.add()
	check(Controls.named("move_forward") == "T", "the choice is kept on this computer")
	await tap(KEY_ESCAPE)
	await process_frame
	await process_frame
	check(not s.visible and popup.visible, "Esc goes back to the pause menu")
	popup.choose(0)
	await wait(0.3)
	check(not paused and not g.busy, "and on with the game")
	p.global_position = LAWN
	await wait(0.4)
	var at := p.global_position
	key(KEY_T, true)
	await wait(1.0)
	key(KEY_T, false)
	check(p.global_position.distance_to(at) > 1.0, "the new key walks")
	await wait(0.5)  # Until the last step is done.
	at = p.global_position
	key(KEY_W, true)
	await wait(0.6)
	key(KEY_W, false)
	check(p.global_position.distance_to(at) < 0.3, "the old key does not (%.2f m)" % p.global_position.distance_to(at))
	Controls.reset()
	# What may happen.
	Options.set_flag("deaths", false)
	var n: Node3D = await meet("man", LAWN + Vector3(0, 0, 3))
	g.city.harm.hurt(n, 500.0, "", 0.5, true, "fight")
	check(g.city.harm.health(n) > 0.0 and not n.has_meta("dying"), "with deaths off nobody dies")
	Options.set_flag("deaths", true)
	Options.set_flag("fights", false)
	var health: float = g.city.harm.health(n)
	p.global_position = n.global_position + Vector3(0, 0, 1.0)
	p.model.rotation.y = PI
	g.fight._hit("strike")
	await wait(0.8)
	check(g.city.harm.health(n) == health, "with fights off your hand stops")
	Options.set_flag("fights", true)
	var im: Node = g.city.impact
	Options.set_flag("run_over", false)
	var car := Basis.IDENTITY
	im.recent.clear()
	im._sweep(n.global_position - Vector3(0, 0, 2.3), car, 12.0, 2.1, 0.86, g.rides.car)
	await wait(0.8)
	check(not n.has_meta("down"), "with it off, vehicles hit nobody")
	Options.set_flag("run_over", true)
	var cat: Node3D = get_nodes_in_group("animals")[0]
	Options.set_flag("animals", false)
	im._sweep(cat.global_position - Vector3(0, 0, 2.2), car, 9.0, 2.1, 0.86, g.rides.car)
	await wait(0.6)
	check(cat.fine, "a cat gets away")
	Options.set_flag("animals", true)
	im._sweep(cat.global_position - Vector3(0, 0, 2.2), car, 9.0, 2.1, 0.86, g.rides.car)
	check(not cat.fine, "or is hurt, if that is allowed")

## Every closed building has a front door that can be reached, and the rooms with a purpose can be used.
func blocks() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	var b: Node = g.city.blocks
	g.city.director.gap = 1e9
	clock.hour = 11.0
	g.hands.auto = 1.0
	check(g.world.fronts.size() > 60, "%d closed buildings have a front door" % g.world.fronts.size())
	var kinds := {}
	var stuck := []
	var space: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	for f: Dictionary in g.world.fronts:
		kinds[f["kind"]] = int(kinds.get(f["kind"], 0)) + 1
		var q := PhysicsShapeQueryParameters3D.new()
		var body := CapsuleShape3D.new()
		body.radius = 0.28
		body.height = 1.5
		q.shape = body
		q.exclude = [p.get_rid()]
		q.transform.origin = f["at"] + Vector3(sin(f["yaw"]), 0, cos(f["yaw"])) * 1.2 + Vector3(0, 1.0, 0)
		var hits := space.intersect_shape(q, 1)
		if hits.size() > 0 and not hits[0]["collider"] is CharacterBody3D and not hits[0]["collider"] is RigidBody3D:
			stuck.append("%s %s by %s" % [f["at"].snapped(Vector3.ONE * 0.1), f["kind"], hits[0]["collider"].get_parent().name])
	check(kinds.size() == 3, "stairwells, courts and towers %s" % kinds)
	check(stuck.is_empty(), "every door has room in front of it %s" % [stuck])
	var shut: Array = g.world.blocks.filter(func(o: Dictionary) -> bool: return o["size"].y > 4.2 and minf(o["size"].x, o["size"].z) > 5.5 and not g.world.fronts.any(func(f: Dictionary) -> bool: return f["mid"] == o["at"]))
	check(shut.is_empty(), "no large building is left closed %s" % [shut.map(func(o: Dictionary) -> Vector3: return o["at"])])
	for kind: String in ["stair", "court", "tower"]:
		var i := 0
		while g.world.fronts[i]["kind"] != kind:
			i += 1
		var f: Dictionary = g.world.fronts[i]
		var before: Vector3 = f["at"] + Vector3(sin(f["yaw"]), 0, cos(f["yaw"])) * 0.9
		p.global_position = before + Vector3(0, 0.1, 0)
		await wait(0.5)
		check(p.focus_prompt != "", "%s: the door says '%s'" % [kind, p.focus_prompt])
		await tap(KEY_E)
		await wait(1.2)
		check(p.global_position.x < -400.0 and b.now.get("hall", "") == kind and g.world.is_indoors(p.global_position), "%s: inside" % kind)
		check(g.world.outside != null and g.world.outside.distance_to(f["at"]) < 0.5, "%s: the map still shows the building" % kind)
		if kind != "tower":
			g._guard(b.knock.bind(kind, 0))
			for k in 40:
				await wait(0.15)
				if popup.visible and popup.count > 0:
					popup.choose(0)
				if not g.busy:
					break
			check(not g.busy, "%s: knocked at a flat" % kind)
		g._guard(b.climb)
		await wait(0.3)
		if kind == "stair":
			check(g.sheet.texts.size() >= 2, "the stairs offer %s" % [g.sheet.texts])
			g.sheet.choose(0)
			await wait(1.0)
			check(int(b.now["floor"]) > 0, "stood on floor %d" % int(b.now["floor"]))
			g._guard(b.climb)
			await wait(0.3)
		if kind == "tower":
			g.sheet.choose(0)
			await wait(1.0)
			check(b.now["hall"] == "office", "the office floor")
			g._guard(b.out_there.bind("office"))
			await wait(1.0)
			check(b.now["hall"] == "tower", "and down again")
			g._guard(b.climb)
			await wait(0.3)
		if g.sheet.visible:
			g.sheet.choose(g.sheet.texts.size() - 1)
		await wait(1.5)
		check(b.now.is_empty() and absf(p.global_position.y - float(f["high"])) < 0.6, "%s: on the roof at %.1f of %.1f" % [kind, p.global_position.y, float(f["high"])])
		check(p.focus_prompt == "Go down into the house", "and a way down '%s'" % p.focus_prompt)
		g._guard(b.enter)
		await wait(1.2)
		g._guard(b.out_there.bind(kind))
		await wait(1.2)
		check(p.global_position.distance_to(f["at"]) < 2.5 and p.global_position.y < 0.6, "%s: back in the street" % kind)
	# Saved inside, and found inside again.
	b.near = {"i": 0, "kind": g.world.fronts[0]["kind"], "at": g.world.fronts[0]["at"]}
	g._guard(b.enter)
	await wait(1.2)
	g.city.save()
	gs.load_game(true)
	check(not b.now.is_empty(), "the building is remembered in the save")
	g._guard(b.out_there.bind(b.now["hall"]))
	await wait(1.0)
	# Rooms: every service opens, and its first possible way can be done.
	for id: String in g.city.places.data["places"]:
		gs.coins = 100
		if g.world.venues.has(id):
			var h: Array = g.world.venues[id]["hours"]
			clock.hour = clampf(11.0, float(h[0]) + 0.1, float(h[1]) - 1.0)
			p.global_position = g.world.venues[id]["at"] + Vector3(0, 0.1, 0)
		await wait(0.1)
		g._guard(g.city.places.visit.bind(id))
		await wait(0.25)
		var free := -1
		for k in g.sheet.offs.size():
			if not g.sheet.offs[k] and free < 0:
				free = k
		var had: bool = g.sheet.visible and free >= 0
		g.sheet.choose(free)
		for k in 160:  # Reading is as recorded and takes over five seconds; it goes on as soon as the hands are free.
			await wait(0.1)
			if g.sheet.visible:
				g.sheet.choose(-1)
			if popup.visible and popup.count > 0:
				popup.choose(0)
			if not g.busy:
				break
		check(had and not g.busy, "%s can be used" % id)
	clock.hour = 11.0
	# The hospital treats wounds.
	g.city.body.health = 40.0
	gs.coins = 50
	g._guard(g.city.places.care.bind("hospital"))
	await wait(0.2)
	popup.choose(0)
	await wait(1.6)
	check(g.city.body.health > 95.0 and gs.coins == 44, "wounds are treated (health %d, coins %d)" % [int(g.city.body.health), gs.coins])
	for id: String in g.city.trade.shops:
		var s: Dictionary = g.city.trade.shops[id]
		for k: String in s["sells"]:
			if not g.city.bag.items.has(k):
				check(false, "%s sells an unknown thing: %s" % [id, k])
		check(not s.has("at") and (not s.has("venue") or g.world.rooms_mid.has(s["venue"])), "%s is a room" % id)

## Cars flood and sink, the driver can drown, a blast kills, and life goes on from the last save.
func peril() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	g.city.director.gap = 1e9
	load("res://scripts/options.gd").flags["mortal"] = true
	clock.hour = 11.0
	var car: CharacterBody3D = g.rides.car
	check(car.visible and not car.open_air(), "a car stands ready")
	# On the bridge nothing happens.
	g.rides._drive()
	car.global_position = Vector3(-88, 0.05, 122)
	await wait(1.0)
	check(car.flood == 0.0, "a bridge is not water")
	# Off the bank.
	car.global_position = Vector3(20, 0.1, 112)
	car.rotation.y = 0.0
	car.speed = 9.0
	key(KEY_W, true)
	await wait(1.2)
	check(car.flood > 0.1 and car.flood < 0.6, "water runs in (%.2f)" % car.flood)
	await wait(2.5)
	var at := car.global_position
	await wait(1.0)
	check(Vector2(car.global_position.x - at.x, car.global_position.z - at.z).length() < 1.2, "the engine is dead")
	await wait(3.5)
	key(KEY_W, false)
	check(car.global_position.y < -2.0 and car.flood >= 1.0, "it sinks (%.1f m)" % car.global_position.y)
	check(g.city.peril.air < 13.0 and g.hud.meter_text.text == "Air", "the air runs out (%.1f s)" % g.city.peril.air)
	await tap(KEY_E)
	await wait(2.5)
	check(g.rides.mode == "" and p.swimming and p.global_position.y > -2.0 and g.city.body.health > 60.0, "out of the door and up (%.1f)" % p.global_position.y)
	p.global_position = car.global_position
	g.rides._drive()
	check(g.rides.mode == "", "nobody drives it from the bottom")
	check(g.city.wreck.stage(car) == 0, "no smoke under water")
	# A tow brings it out.
	gs.earn(100)
	g._guard(func() -> void: await g.city.wreck.tow())
	await wait(0.4)
	g.sheet.choose(g.city.garage.list.find(car.state))
	await wait(1.0)
	check(car.flood == 0.0 and car.global_position.y > -0.2, "the tow truck brings it out")
	# The bicycle.
	p.global_position = g.rides.bike_spot.global_position + Vector3(0, 0.1, 0)
	await wait(0.3)
	await g.rides.ride_bike()
	p.global_position = Vector3(20, -0.6, 118)
	await wait(1.0)
	check(g.rides.mode == "" and p.swimming, "a bicycle does not swim")
	# A small wound faints, a blast far off hurts, a blast close by ends the life.
	p.global_position = Vector3(2, 0.1, 30)
	await wait(0.5)
	g.city.body.health = 100.0
	g.city.wreck.blast(p.global_position + Vector3(7.5, 0, 0), 9.0)
	await wait(4.0)
	check(g.city.body.health < 85.0 and g.city.body.health > 20.0 and not g.city.peril.dead, "a blast at some distance hurts (%.0f)" % g.city.body.health)
	g.city.body.health = 5.0
	g.city.body.hurt(9.0, "a blow")
	await wait(7.0)
	check(not g.city.peril.dead and g.city.body.health > 40.0, "a small wound only makes you faint")
	gs.coins = 77
	g.city.save()
	gs.coins = 3
	g.city.body.health = 100.0
	g.city.wreck.blast(p.global_position + Vector3(1.5, 0, 0), 9.0)
	check(g.city.peril.dead, "a blast close by kills at once")
	for i in 100:
		await wait(0.1)
		if popup.visible:
			break
	check(popup.visible and popup.texts.size() == 2, "the end offers two ways")
	popup.choose(0)
	await wait(1.0)
	for i in 400:
		await process_frame
		if current_scene != null and current_scene != g and current_scene.has_node("UI/EncounterPopup") and current_scene.city.on:
			break
	await wait(2.0)
	g = current_scene
	check(gs.explore and gs.coins == 77 and g.city.body.health > 50.0, "life goes on from the last saved moment (%d coins)" % gs.coins)
	# Drowning.
	p = g.player
	g.city.director.gap = 1e9
	car = g.rides.car
	g.rides._drive()
	car.global_position = Vector3(20, -1.0, 118)
	await wait(5.0)
	g.city.peril.air = 0.3
	await wait(7.0)
	check(g.city.peril.dead, "whoever stays in the car drowns")

## How much of somebody is seen: people come and go in dots (`Look.gone`).
func _there(n: Node3D) -> float:
	var least := 1.0
	for m: GeometryInstance3D in n.find_children("*", "GeometryInstance3D", true, false):
		var k: Variant = m.get_instance_shader_parameter("gone")
		least = minf(least, 1.0 - maxf(m.transparency, k if k != null else 0.0))
	return least

## Nobody within view pops up or vanishes from one moment to the next.
func popping() -> void:
	var g := await quiet()
	g.city.director.gap = 1e9
	var crowd: Node = g.crowd
	var sudden := 0
	var changed := 0
	var spots := [Vector3(0, 0.1, 3), Vector3(63, 0.1, -19), Vector3(-42, 0.1, 40), Vector3(0, 0.1, 60)]
	for s in spots.size():
		g.player.global_position = spots[s]
		clock.hour = [7.9, 8.9, 16.9, 21.3][s]
		await wait(1.5)
		clock.running = true
		var was := {}
		var faded := {}
		var seen := {}
		var places := {}
		for i in 480:
			await process_frame
			g.player.yaw += 0.013
			for n: Node3D in crowd.strangers:
				if was.has(n) and was[n] != n.visible:
					changed += 1
					if seen.has(n) and g.get_viewport().get_camera_3d().is_position_in_frustum(n.global_position + Vector3(0, 1, 0)) and n.global_position.distance_to(g.player.global_position) < 160.0 and _there(n) > 0.2 and not faded.has(n) and not crowd.world.is_indoors(n.global_position):
						sudden += 1
						print("POP step ", s, " frame ", i, " on ", n.visible, " at ", n.global_position, " was ", places.get(n), " hour ", clock.hour)
				was[n] = n.visible
				places[n] = n.global_position
				if crowd.watched(n.global_position):
					seen[n] = true
				else:
					seen.erase(n)
			faded = crowd.fading.duplicate()
		clock.running = false
	check(sudden == 0, "nobody pops up in view (%d of %d changes)" % [sudden, changed])
	# Fading is finished in the end.
	var n: Node3D = crowd.strangers.filter(func(o: Node3D) -> bool: return o.visible and not o.has_meta("post"))[0]
	n.global_position = g.player.global_position + Vector3(sin(g.player.yaw + PI), 0, cos(g.player.yaw + PI)) * 6.0
	crowd.appear(n, false)
	await wait(0.4)
	check(n.visible, "someone in view fades")
	await wait(1.2)
	check(not n.visible and crowd.fading.is_empty(), "and is gone after a second")

## Walks one key's way until a place is reached, and says how high the player got.
func _stride(goal: Callable, limit: float) -> float:
	var p: CharacterBody3D = current_scene.player
	var top := p.global_position.y
	key(KEY_W, true)
	for i in int(limit / 0.1):
		await wait(0.1)
		top = maxf(top, p.global_position.y)
		if goal.call():
			break
	key(KEY_W, false)
	await wait(0.3)
	return top

## Up one side of an overbridge, over the road and down again. Then over the river on foot.
func bridges() -> void:
	var g := current_scene
	var p: CharacterBody3D = g.player
	g.city.director.gap = 1e9
	var over: Vector3 = g.world.Districts.Bridges.OVER[1][0]
	p.global_position = over + Vector3(7.0, 0.1, 13.0)
	p.yaw = 0.0  # Looks along -Z.
	await wait(0.3)
	var top := await _stride(func() -> bool: return p.global_position.z < over.z + 0.6, 14.0)
	check(top > 5.0 and p.global_position.y > 5.0, "the stairs of the overbridge can be climbed, height %.1f" % top)
	p.yaw = PI / 2.0  # And along -X over the road.
	await _stride(func() -> bool: return p.global_position.x < over.x - 6.8, 10.0)
	check(p.global_position.y > 5.0 and p.global_position.x < over.x - 6.0, "one walks over the road, above the traffic")
	p.yaw = PI
	await _stride(func() -> bool: return p.global_position.z > over.z + 12.0, 14.0)
	check(p.global_position.y < 0.4 and p.global_position.z > over.z + 11.0, "and down on the other side")
	p.global_position = Vector3(-39.5, 0.1, 97.5)
	await wait(0.3)
	top = await _stride(func() -> bool: return p.global_position.z > 146.0, 30.0)
	check(p.global_position.z > 145.0 and top > 2.0, "the footbridge leads over the river, height %.1f" % top)
	check(absf(p.global_position.y) < 0.4, "and ends on the south bank")
	print("RESULT bridges: %d failures" % fails)

## Out of the city over the ring line into Crescent Heights, where tiles come and go. Everything of the city must be there too.
func island() -> void:
	var g := current_scene
	var p: CharacterBody3D = g.player
	var isle: Node3D = g.world.island
	var Roads: GDScript = load("res://scripts/world/roads.gd")
	var Rail: GDScript = g.world.Outskirts.Railway
	g.city.director.gap = 1e9
	await wait(1.0)
	var frails: int = g.world.frails.size()
	var parked: int = g.world.parked_cars.size()
	check(isle.here.is_empty(), "at home no tile of the island is loaded (%d)" % isle.here.size())
	# Trains far away, then north over the crossing on the pavement of College Avenue.
	for i in 2:
		g.city.trains.trains[i].merge({"d": float(g.world.rail[4 + i * 2]["d"]), "stop": 4 + i * 2, "dwell": 200.0, "v": 0.0}, true)
	p.global_position = Vector3(82, 0.1, -205)
	p.yaw = 0.0
	await wait(0.3)
	var t := Time.get_ticks_msec()
	while not isle.ready_here() and Time.get_ticks_msec() - t < 30000:
		await wait(0.2)
	check(isle.ready_here() and isle.here.size() >= 4, "%d tiles stand after %.1f s, all within reach" % [isle.here.size(), (Time.get_ticks_msec() - t) / 1000.0])
	key(KEY_W, true)
	await wait(17.0)
	key(KEY_W, false)
	check(p.global_position.z < -236.0 and p.global_position.y > -0.3, "one walks out of the city over the crossing (%s)" % p.global_position)
	# Counted on streets of the island: each kind of thing that a street of the city has.
	var kinds := {}
	for f: Dictionary in g.world.frails.slice(frails):
		kinds[f.get("kind", "gone")] = int(kinds.get(f.get("kind", "gone"), 0)) + 1
	for id: String in ["lamp", "signal", "sign"]:
		check(int(kinds.get(id, 0)) >= 3, "streets of the island have what breaks: %s (%d)" % [id, kinds.get(id, 0)])
	# And each kind of piece from Blender.
	var laid := {}
	for k: Vector2i in isle.here:
		for id: String in isle.guests[k]["laid"]:
			laid[id] = int(laid.get(id, 0)) + int(isle.guests[k]["laid"][id])
	for id: String in ["kerb", "kerb_drop", "gully", "mark_dash", "mark_zebra", "mark_stop", "mark_line", "manhole", "cover", "pit", "lamp"]:
		check(int(laid.get(id, 0)) >= 2, "pieces from Blender on the island: %s (%d)" % [id, laid.get(id, 0)])
	check(kinds.get("pane", 0) > 0 and g.world.places.has("stop_crossing"), "a bus stop stands on the island")
	# Line 7 has a road all the way, and turns nowhere on the spot.
	var way: Array = g.world.traffic.seven
	var broken := []
	for i_ in way.size():
		var a: Vector2i = way[i_]
		var b: Vector2i = way[(i_ + 1) % way.size()]
		var c_: Vector2i = way[(i_ + 2) % way.size()]
		if not Roads.has_road(a, b) or not Roads.open(a, b) or not Roads.has_road(b, c_) or Roads.heading(a, b, Roads.length(a, b)).dot(Roads.heading(b, c_)) < -0.7:
			broken.append(i_)
	check(way.size() == 17 and broken.is_empty(), "bus line 7 has a road all the way round (%s)" % [broken])
	check(g.world.traffic.cars.filter(func(c: Dictionary) -> bool: return c["line"] == 7).size() == 2, "two buses run on it")
	check(g.world.parked_cars.size() > parked, "cars are parked there (%d)" % (g.world.parked_cars.size() - parked))
	var lit := 0
	for n: Vector2i in g.world.traffic.junctions:
		if n.y >= 1000 and g.world.traffic.junctions[n]["lamps"].size() >= 3:
			lit += 1
	check(lit >= 3, "traffic lights work with the traffic (%d junctions)" % lit)
	# A lamp breaks as in the city.
	var i := frails
	while g.world.frails[i].get("kind", "") != "lamp":
		i += 1
	var f: Dictionary = g.world.frails[i]
	var car: CharacterBody3D = g.rides.car
	car.global_position = f["node"].global_position + Vector3(3, 0.1, 0)
	car.rotation.y = -PI / 2
	car.speed = 18.0
	check(g.city.breakage.knock(i, car), "a lamp of the island gives way to a car")
	# What lies under the wheels.
	var road: RefCounted = Roads.net().closest(Vector2(100, -300))[2]
	var mid: Vector3 = road.lane(road.length() / 2.0)
	check(g.world.ground.at(mid) == "asphalt" and g.world.ground.at(Vector3(-390, 0, -250)) == "grass", "the ground knows road and grass (%s, %s)" % [g.world.ground.at(mid), g.world.ground.at(Vector3(-390, 0, -250))])
	# Right through the district and to its edge. The floor never ends, and traffic follows.
	var missing := 0
	var most := 0
	for to: Vector3 in [Vector3(100, 0.1, -420), Vector3(20, 0.1, -560), Vector3(-200, 0.1, -470), Vector3(-330, 0.1, -330)]:
		p.global_position = to
		await wait(0.3)
		t = Time.get_ticks_msec()
		while not isle.ready_here() and Time.get_ticks_msec() - t < 30000:
			await wait(0.2)
		missing += 0 if isle.ready_here() else 1
		most = maxi(most, isle.here.size())
		check(p.global_position.y > -0.3, "ground at %s" % to)
	check(missing == 0 and most < 26, "tiles are built everywhere and let go again (at most %d stood)" % most)
	await wait(6.0)
	var near: int = g.world.traffic.cars.filter(func(c: Dictionary) -> bool: return c["node"].position.distance_to(p.global_position) < 170.0).size()
	check(near >= 6, "traffic is there (%d cars near)" % near)
	p.global_position = Vector3(-60, 0.1, -676)
	p.yaw = 0.0
	key(KEY_W, true)
	await wait(5.0)
	key(KEY_W, false)
	check(p.global_position.z > -685.0, "the district ends at its edge (%s)" % p.global_position)
	# A car at full speed towards the end of the open part stops before the rails, unharmed, and can go back.
	var c: CharacterBody3D = g.rides.car
	check(g.world.edge.places.size() > 15, "roads that go on are closed for the eye (%d)" % g.world.edge.places.size())
	var hits: Array[String] = []
	var note := func(force: float) -> void:
		var on: Variant = c.hit_on
		hits.append("%.0f at %s by %s" % [force, c.global_position.snapped(Vector3.ONE * 0.1), "%s %s at %s" % [on.get_class(), on.get_parent().name, on.global_position.snapped(Vector3.ONE * 0.1)] if is_instance_valid(on) else "?"])
	c.crashed.connect(note)
	var end_road: Vector3 = g.world.edge.places.filter(func(v: Vector3) -> bool: return absf(v.x + 57.0) < 3.0 and v.z < -670.0)[0]
	var lane_at: Vector3 = Roads.net().closest(Vector2(-60, -645))[2].lane(8.0)
	for other: float in [8.0, 20.0, 32.0]:  # A spot on the right side of the road, clear of its middle.
		var spot: Vector3 = Roads.net().closest(Vector2(-60, -645))[2].lane(other)
		if spot.distance_to(Vector3(-60, 0, -632)) < lane_at.distance_to(Vector3(-60, 0, -632)):
			lane_at = spot
	for one: Array in [[lane_at + Vector3(0, 0.1, 0), 0.0], [lane_at + Vector3(0, 0.1, 0), 0.02]]:
		one[1] += atan2(end_road.x + 4.0 - lane_at.x, end_road.z - lane_at.z)
		c.global_position = one[0]
		c.rotation.y = one[1]
		p.global_position = one[0] + Vector3(1.8, 0, 0)
		await wait(0.5)
		g.rides._drive()
		await wait(0.8)
		var dents: float = c.state["dents"]
		c.speed = 16.0
		key(KEY_W, true)
		await wait(6.0)
		key(KEY_W, false)
		var end: float = c.global_position.z
		check(c.state["dents"] == dents and end < -655.0 and end > -678.0 and absf(c.speed) < 0.6, "the car rolls to a stop at the closed road, unharmed (z %.1f, speed %.1f, dents %.0f to %.0f, hits %s)" % [end, c.speed, dents, c.state["dents"], hits])
		key(KEY_S, true)
		await wait(2.5)
		key(KEY_S, false)
		check(c.global_position.z > end + 2.0, "and can go back (%.1f m)" % (c.global_position.z - end))
		c.speed = 0.0
		g.rides.let_go()
		await wait(0.8)
	c.crashed.disconnect(note)
	# A barrier stops the traffic on the avenue.
	var here_d: float = Rail.along(0, 88.0)
	g.city.trains.trains[0].merge({"d": fposmod(here_d - 100.0, Rail.total()), "stop": 0, "dwell": 0.0, "v": 9.0}, true)
	p.global_position = Vector3(96, 0.1, -205)
	await wait(1.5)
	check(g.city.trains.shut().size() >= 2, "traffic hears that the crossing is shut")
	# South of home, more than 270 m away: nothing of the island may stay behind.
	p.global_position = Vector3(1, 0.1, 62)
	await wait(6.0)
	var left: int = g.world.frails.slice(frails).filter(func(f_: Dictionary) -> bool: return not f_.is_empty()).size()
	check(isle.here.is_empty() and left == 0 and g.world.parked_cars.size() == parked, "all of it is let go (%d tiles, %d things, %d cars)" % [isle.here.size(), left, g.world.parked_cars.size() - parked])
	# A save made there opens there.
	p.global_position = Vector3(88, 0.1, -330)
	await wait(1.0)
	check(p.global_position.y > -0.3, "one can stand there before its tile is ready")

## Plants under the wheels, parts that come off, a van that turns over, and the door of a car.
## Bends: a car keeps its wheels on the road, a truck does not, and a slide into a kerb throws a car over.
func rolls() -> void:
	var g := current_scene
	g.city.director.gap = 1e9
	for o: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(o)
	var car: CharacterBody3D = g.rides.car
	g.rides._drive()
	var most := func(kind: String, v: float, secs: float) -> float:
		car.spec = g.city.garage.kinds[kind]
		car.global_position = Vector3(0, 0.02, 200)
		car.rotation.y = PI
		car.reset_physics_interpolation()
		car.speed = v
		car.slip = 0.0
		car.tip = 0.0
		car.tip_v = 0.0
		var high := 0.0
		key(KEY_A, true)
		for i in int(secs * 60.0):
			await physics_frame
			high = maxf(high, absf(car.tip))
			car.speed = maxf(car.speed, v * 0.9) if not is_instance_valid(car.tumbling) else 0.0
		key(KEY_A, false)
		return high
	var was: Dictionary = car.spec
	var own: float = await most.call("family", 15.0, 1.4)
	check(own < 0.02, "a car keeps its wheels down in a hard bend (%.2f)" % own)
	var high: float = await most.call("truck", 13.5, 0.8)
	check(high > 0.03 and high < 0.5, "a truck lifts its inner wheels in the same bend (%.2f)" % high)
	car.spec = was
	car.tip = 0.0
	car.tip_v = 0.0
	car.speed = 0.0
	await wait(0.5)
	check(absf(car.wheel) < 0.01, "the steering goes back to the middle")
	# It slides sideways into the kerb of a street.
	var over := false
	for slide: float in [9.0, -9.0]:
		car.global_position = Vector3(0, 0.02, 200)
		car.rotation.y = PI
		car.reset_physics_interpolation()
		car.speed = 14.0
		for i in 90:
			car.slip = slide if i < 60 and absf(car.tip) < 0.01 and absf(car.tip_v) < 0.3 else car.slip
			await physics_frame
			if is_instance_valid(car.tumbling) or absf(car.tip) > 0.1:
				over = true
				break
		if over:
			break
	check(over, "a slide into the kerb lifts a car off its wheels")
	await wait(1.0)
	# Let go on a corner, where the shape of the vehicle could balance: it falls back or goes over, it never stays halfway.
	for kind: String in ["tuktuk", "van", "quad"]:
		var half := 0
		for lies: Vector3 in [Vector3(0.63, 0.75, -0.2), Vector3(-0.63, 0.75, -0.2), Vector3(0.45, 0.88, 0.1)]:
			var c: CharacterBody3D = g.rides.new_car(g.city.garage.new_state(kind, "4f7a8c", true))
			c.global_position = Vector3(1.75, 0.02, 60)
			await wait(0.2)
			var turned := Basis(Quaternion(lies.normalized(), Vector3.UP))
			var low := 0.0
			for h: ConvexPolygonShape3D in load("res://scripts/world/car.gd").hulls(kind):
				for q: Vector3 in h.points:
					low = minf(low, (turned * q).y)
			c.hull.transform = Transform3D(turned, Vector3(0, -low, 0))
			g.city.rollover.let_go(c, kind, {}, Vector3.ZERO, Vector3.ZERO)
			for i in 60 * 12:
				await physics_frame
				if not is_instance_valid(c.tumbling):
					break
			var up: float = c.hull.global_basis.y.normalized().y
			half += int(is_instance_valid(c.tumbling) or (up > 0.45 and up < 0.94))
			g.rides.fleet.erase(c)
			g.rides.car = car
			c.queue_free()
			await wait(0.1)
		check(half == 0, "%s: tipped on a corner it stands or lies in the end, never between (%d of 3 between)" % [kind, half])

## Bars, forks and wheels turn with the steering, brakes hold as tyres do, and going over is one movement without a hop.
## People far away: light figures on the pavements, for which a real person steps in when one comes closer.
func afar() -> void:
	var g := current_scene
	var a: Node3D = g.crowd.afar
	root.get_node("PrayerClock").hour = 10.0
	g.player.global_position = Vector3(5, 0.2, -70)
	await wait(4)
	var out := func() -> Array: return a.folk.filter(func(f: Dictionary) -> bool: return f["on"])
	check(out.call().size() > 90, "in the morning the far streets are full (%d of %d)" % [out.call().size(), a.folk.size()])
	var was := {}
	var steps := 0.0
	var close := 0
	var odd := 0
	var taken := 0
	for i in 40 * 60:  # Along the street at a run, as somebody who looks ahead.
		await physics_frame
		g.player.global_position = Vector3(5, 0.2, -70 + i * 0.06)
		for k in a.folk.size():
			var f: Dictionary = a.folk[k]
			if not f["on"]:
				was.erase(k)
				continue
			var at: Vector3 = a.place(f)
			if f["gone"] > 0.0 and was.has(k) and was[k][1] == 0.0:
				taken += 1
				var there: bool = g.crowd.strangers.any(func(n: Node3D) -> bool: return n.visible and n.global_position.distance_to(at) < 1.5)
				if not there and g.crowd.watched(at) and at.distance_to(g.player.global_position) < a.NEAR - 14.0 + 1.0:
					close += 1
				var who: Array = g.crowd.strangers.filter(func(n: Node3D) -> bool: return n.global_position.distance_to(at) < 0.3 and not n.has_meta("post"))
				if not who.is_empty() and not who.any(func(n: Node3D) -> bool: return a.OUTFITS.get(n.get_meta("type"), "") == f["outfit"]):
					odd += 1
			if was.has(k):
				if was[k][1] == 0.0:
					steps = maxf(steps, at.distance_to(was[k][0]))
			was[k] = [at, f["gone"]]
	check(taken > 4, "real people step in for those who come closer (%d times)" % taken)
	check(close == 0, "nobody vanishes close by without somebody real in their place (%d)" % close)
	check(odd == 0, "a man for a man, a child for a child (%d wrong)" % odd)
	check(steps < 0.2, "nobody jumps (%.2f m at most in one step)" % steps)
	root.get_node("PrayerClock").hour = 23.5
	g.player.global_position = Vector3(5, 0.2, 0)
	await wait(20)
	check(out.call().size() < 45, "at night few are out (%d)" % out.call().size())

func machines() -> void:
	var g := current_scene
	g.city.director.gap = 1e9
	for o: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(o)
	var r: Node = g.rides
	var p: CharacterBody3D = g.player
	var Wheels: GDScript = load("res://scripts/world/wheels.gd")
	for kind: String in ["motorbike", "scooter", "quad"]:
		var c: CharacterBody3D = r.new_car(g.city.garage.new_state(kind, "4f7a8c", true))
		c.global_position = Vector3(1.75, 0.02, 60)
		c.rotation.y = PI
		r.car = c
		p.global_position = c.global_position + Vector3(-1.6, 0.1, -0.6)
		await wait(0.5)
		var w: Node = Wheels.of(c)
		if kind == "motorbike":
			check(w.stands and w.stand.basis.is_equal_approx(Basis.IDENTITY), "motorbike: it stands on its side stand")
		await r.get_in()
		await wait(1.2)
		if kind == "motorbike":
			check(w.stand.basis.y.y < 0.3, "motorbike: the stand is folded away while somebody rides")
		var grip: Vector3 = r.saddle.grip(".L")
		key(KEY_A, true)
		await wait(0.9)
		check(w.steer > 0.25 and w.bar.basis.get_euler().y > 0.2 and r.saddle.grip(".L").distance_to(grip) > 0.05, "%s: standing, bar and fork turn with the steering, and the hands go along (%.2f)" % [kind, w.steer])
		key(KEY_A, false)
		await wait(0.9)
		check(absf(w.steer) < 0.05, "%s: let go it stands straight again" % kind)
		await r.get_out()
		r.fleet.erase(c)
		r.car = r.fleet[0]
		c.queue_free()
		await wait(0.2)
	var bike: Node3D = r.bike
	bike.global_position = Vector3(1.75, 0, 60)
	bike.rotation = Vector3(0, PI, 0)
	p.global_position = bike.global_position + Vector3(-1.2, 0.1, -0.4)
	await wait(0.3)
	await r.ride_bike()
	p.yaw = bike.global_rotation.y + PI
	key(KEY_W, true)
	await wait(1.0)
	key(KEY_A, true)
	var most := 0.0
	for i in 40:
		await physics_frame
		most = maxf(most, absf(bike.get_node("Wheels").steer))
	key(KEY_A, false)
	key(KEY_W, false)
	check(most > 0.08, "bicycle: bar and front wheel turn in a bend (%.2f)" % most)
	await wait(1.5)
	await r.get_off_bike()
	# A car on the road.
	var car: CharacterBody3D = r.car
	p.global_position = Vector3(6, 0.1, 190)
	r._drive()
	var was: Dictionary = car.spec
	car.spec = g.city.garage.kinds["family"]
	car.global_position = Vector3(1.75, 0.02, 226)
	car.rotation.y = PI
	car.reset_physics_interpolation()
	await wait(0.4)
	car.speed = 20.0
	var from := car.global_position
	key(KEY_S, true)
	for i in 240:
		await physics_frame
		if car.speed <= 0.05:
			break
	key(KEY_S, false)
	var far := from.distance_to(car.global_position)
	check(far > 19.0 and far < 30.0, "from 72 km/h a car needs %.1f m to stop, as real tyres do" % far)
	# One wheel up on the kerb: that wheel goes up, and the car does not jump.
	var up := 0.0
	var was_y := car.global_position.y
	car.global_position = Vector3(3.3, 0.02, 200)
	car.rotation.y = PI
	car.reset_physics_interpolation()
	was_y = car.hull.global_position.y
	for i in 60:
		car.speed = 5.0
		await physics_frame
		up = maxf(up, absf(car.hull.global_position.y - was_y))
		was_y = car.hull.global_position.y
	check(up < 0.03, "over a kerb the body goes up on its springs, not in one jump (%.1f cm a step)" % (up * 100))
	# It goes over: the same place and the same speed before and after the change.
	car.spec = g.city.garage.kinds["truck"]
	car.dress(Color("4f7a8c"))
	car.global_position = Vector3(0, 0.02, 215)
	car.rotation.y = PI
	car.slip = 0.0
	car.reset_physics_interpolation()
	await wait(0.3)
	car.speed = 21.0
	key(KEY_A, true)
	key(KEY_W, true)
	var at: Vector3 = car.hull.global_position
	var step := Vector3.ZERO
	var hop := 0.0
	var v := 0.0
	var gone := -1
	for i in 300:
		await physics_frame
		var now: Vector3 = car.hull.global_position
		if gone < 0 and is_instance_valid(car.tumbling):
			gone = i
			check(car.tumbling.linear_velocity.length() > v * 0.85, "going over, it keeps its speed (%.1f of %.1f m/s)" % [car.tumbling.linear_velocity.length(), v])
		if i > 5 and (gone < 0 or i < gone + 3):
			hop = maxf(hop, (now - at - step).length())
		if gone < 0:
			v = absf(car.speed)
		step = now - at
		at = now
		if gone >= 0 and i > gone + 3:
			break
	key(KEY_A, false)
	key(KEY_W, false)
	check(gone > 0 and hop < 0.16, "a truck in too fast a bend goes over in one movement, without a hop (%.1f cm)" % (hop * 100))
	await wait(6.0)
	r._stop_driving()
	g.city.rollover.upright(car)
	car.spec = was
	car.dress(Color("4f7a8c"))
	# Legs and flaps.
	var jet: Dictionary = g.city.pilot.crafts.filter(func(c: Dictionary) -> bool: return c["kind"] == "small")[0]
	var flap: Node3D = jet["node"].get_node("flap_in_l")
	jet["flaps"] = 2
	await wait(4.5)
	check(flap.basis.get_euler().length() > 0.4, "the flaps of the aeroplane come out where one can see them")
	jet["flaps"] = 0
	await wait(4.5)
	check(flap.basis.get_euler().length() < 0.02, "and go in again")

## Two people stop, take turns and part again. A stranger answers what you ask.
func banter() -> void:
	var g := await quiet()
	g.city.director.gap = 1e9
	clock.hour = 10.0
	var b: Node = g.city.banter
	var men: Array = g.crowd.strangers.filter(func(n: Node3D) -> bool: return b.sort_of(n) in ["man", "worker"] and not n.has_meta("post") and not n.has_meta("scene") and not n in g.crowd.jamaah)
	var one: Node3D = men[0]
	var two: Node3D = men[1]
	b.wait = 1e9
	for c: Dictionary in b.chats.duplicate():
		b._end(c)
	for n: Node3D in [one, two]:
		n.visible = true
		n.settle_down()
		n.route = []
		n.global_position = Vector3(5.6, 0.05, 60) + Vector3(0, 0, 1.4 if n == two else 0.0)
	g.player.global_position = Vector3(8.4, 0.05, 60.6)
	b.begin(one, two)
	check(b.chats.size() == 1 and one.busy and two.busy, "two who meet stop and talk")
	await wait(1.6)
	var tag: Label = g.hud.heard_text
	check(g.hud.heard.visible and tag.text != "" and g.hud.heard_name.text.length() > 1 and one.anim.current_animation in b.HANDS and two.anim.current_animation == "listen", "one speaks with the hands, the other listens, and it can be read")
	check(one.model.get_node("Face").talking and not two.model.get_node("Face").talking, "only the one who speaks moves the mouth")
	for i in 40:
		if b.chats.is_empty():
			break
		await wait(1.0)
	check(b.chats.is_empty() and not one.busy and not two.busy, "then each goes on")
	var done := [false]
	var ask := func() -> void:
		await b.with_you(one, "Peace.")
		done[0] = true
	ask.call()
	await wait(0.3)
	popup.choose(0)
	await wait(0.4)
	check(popup.visible and not done[0], "a question gets an answer")
	popup.choose(2)
	await wait(0.4)
	check(done[0], "and one can say goodbye at any time")

## Every kind of vehicle, slow and fast, into a wall, into every other kind, and among people.
func smash() -> void:
	var g := await quiet()
	g.city.director.gap = 1e9
	var w: Node = g.city.wreck
	for o: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(o)
	for n: Node3D in g.crowd.strangers:
		n.busy = true
		n.global_position = Vector3(0, -20, 0)
	load("res://scripts/options.gd").flags["mortal"] = false
	var Car: GDScript = load("res://scripts/world/car.gd")
	var room := Vector3(150, 0.02, 226)
	var kinds := {}
	for k: String in g.city.garage.kinds:
		kinds[g.city.garage.kinds[k]["model"]] = k
	print("      ", kinds)
	# How big what one sees of the body is, against what it was.
	var size_of := func(made: Node3D) -> Vector3:
		var box := AABB()
		var first := true
		for mi: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
			if mi.is_visible_in_tree() and mi.mesh and not mi.has_meta("wheel") and mi.name != "driver" and mi.name != "Under" and not mi.is_in_group("panes"):
				var b: AABB = made.global_transform.affine_inverse() * mi.global_transform * mi.mesh.get_aabb()
				box = b if first else box.merge(b)
				first = false
		return box.size
	var my := {}  # The vehicle that is driven.
	var start := func(kind: String, v: float, far: float) -> void:
		var car: CharacterBody3D = my.get("car")
		if car:
			if g.rides.mode == "drive":
				g.rides._stop_driving()
			g.rides.let_go()
			g.rides.fleet.erase(car)
			g.rides.car = g.rides.fleet[0]
			car.queue_free()
		for i in 1200:
			if not g.city.body.fainting:
				break
			await physics_frame
		check(not g.city.body.fainting, "nobody lies unconscious for ever (busy %s, mode '%s', dying %s, popup %s)" % [g.busy, g.rides.mode, g.city.peril.get("dying"), popup.visible]) if g.city.body.fainting else null
		g.city.body.fainting = false
		g.city.body.health = 100.0
		gs.city["heat"] = 0.0
		for t in g.player.get_children():
			if t.get_script() == load("res://scripts/world/tumble.gd"):
				t.queue_free()
		g.player.down = false
		g.player.set_frozen(false)
		await physics_frame
		car = g.rides.new_car(g.city.garage.new_state(kinds[kind], "33506e"))
		g.rides.car = car
		my["car"] = car
		car.global_position = room + Vector3(0, 0, -far)
		car.rotation.y = 0.0
		car.reset_physics_interpolation()
		g.rides._drive()
		await physics_frame
		car.speed = v
		car.last_speed = v
	var car: CharacterBody3D
	var dents := {}
	var bad := []
	var wall := StaticBody3D.new()
	wall.add_child(CollisionShape3D.new())
	wall.get_child(0).shape = BoxShape3D.new()
	wall.get_child(0).shape.size = Vector3(10, 4, 1)
	g.world.add_child(wall)
	for kind: String in (kinds if plan == "smash" else {}):
		for v: float in [8.0, 18.0, 32.0]:
			wall.global_position = room + Vector3(0, 2, 4.0 + float(Car.SIZE[kind].z) / 2.0)
			await start.call(kind, v, 0.0)
			car = my["car"]
			var whole: Vector3 = size_of.call(car.hull.get_child(0))
			for i in 50:
				await physics_frame
			var now: Vector3 = size_of.call(car.hull.get_child(0))
			if v == 18.0:
				dents[kind] = [float(car.state["dents"])]
			if car.global_position.z > wall.global_position.z or now.z < whole.z * 0.72 or now.y < whole.y * 0.72 or not car.global_position.is_finite():
				bad.append("%s %d wall z %.1f size %s of %s" % [kind, v, car.global_position.z - room.z, now, whole])
	wall.global_position = Vector3(0, -80, 0)
	check(plan != "smash" or bad.is_empty(), "every vehicle keeps its shape against a wall at 30, 65 and 115 km/h %s" % str(bad))
	bad.clear()
	for kind: String in ([plan.trim_prefix("smash_")] if plan.begins_with("smash_") else []):
		for other: String in Car.SIZE:
			for v: float in [12.0, 32.0]:
				var node: Node3D = Car.build(other, Color("c98a2e"))
				node.set_meta("moves", true)
				g.world.add_child(node)
				node.global_position = room + Vector3(0.3, 0, 4.0 + float(Car.SIZE[kind].z + Car.SIZE[other].z) / 2.0)
				node.rotation.y = 0.6
				var body := StaticBody3D.new()
				Car.solid(other, body)
				node.add_child(body)
				var entry := {"node": node, "kind": other, "color": Color("c98a2e")}
				g.world.parked_cars.append(entry)
				await physics_frame
				var whole: Vector3 = size_of.call(node)
				await start.call(kind, v, 0.0)
				car = my["car"]
				for i in 70:
					await physics_frame
				var now: Vector3 = size_of.call(node)
				# A bonnet or a bumper may go, the rest of it stays.
				if not node.visible or now.z < whole.z * 0.7 or now.y < whole.y * 0.68 or not node.global_position.is_finite() or node.global_position.y < -1.0:
					bad.append("%s %d into %s: %s of %s at %s" % [kind, v, other, now, whole, node.global_position - room])
				if not w.others.has(node):
					bad.append("%s %d never touched %s (%s)" % [kind, v, other, car.global_position - room])
				if v == 12.0 and float(car.state["dents"]) >= 31.0 and float(car.weight) >= 1300.0:
					bad.append("%s is hurt by a standing %s as by a wall (%.0f)" % [kind, other, car.state["dents"]])
				g.world.parked_cars.erase(entry)
				w.others.erase(node)
				g.city.rollover.loose = g.city.rollover.loose.filter(func(l: Dictionary) -> bool: return l["node"] != node)
				node.queue_free()
				await physics_frame
	check(bad.is_empty(), "whatever is rammed keeps its shape, scooters too %s" % str(bad))
	bad.clear()
	if plan != "smash":
		return
	# Three people at once.
	var men: Array = g.crowd.strangers.filter(func(n: Node3D) -> bool: return n.get_meta("type") in ["man", "worker", "trader"] and not n.has_meta("post") and not n in g.crowd.jamaah).slice(0, 3)
	for n: Node3D in men:
		n.set_meta("scene", true)  # Out in any weather.
	for kind: String in kinds:
		if kind in ["motorbike", "scooter"]:
			continue
		for i in men.size():
			var n: Node3D = men[i]
			var t: Node = load("res://scripts/world/tumble.gd").of(n)
			if t:
				t.free()
			for m: String in ["down", "dead", "dying"]:
				if n.has_meta(m):
					n.remove_meta(m)
			g.city.harm.list.erase(g.actions.id_of(n))
			g.city.harm.gone.clear()
			n.busy = true
			n.visible = true
			n.global_position = room + Vector3((i - 1) * 0.55, 0, 9.0 + i * 0.5)
			n.reset_physics_interpolation()
			g.city.impact.recent.erase(n)
			g.city.impact.noticed[n] = [g.city.impact.time + 1.0, false]
		await start.call(kind, 16.0, 0.0)
		car = my["car"]
		for i in 20:
			await physics_frame
		car.speed = maxf(car.speed, 12.0) if car.speed > 9.0 else car.speed
		for i in 40:
			await physics_frame
		var on: float = car.global_position.z - room.z
		if on < 9.0 or float(car.state["dents"]) > 8.0 or men.any(func(n: Node3D) -> bool: return not n.visible or not n.has_meta("down")):
			bad.append("%s: %.1f m on, dents %.1f, seen and down %s" % [kind, on, float(car.state["dents"]), str(men.map(func(n: Node3D) -> Array: return [n.visible, n.has_meta("down")]))])
		if kind == "car":
			dents["people"] = float(car.state["dents"])
	print("      dents ", dents)
	check(bad.is_empty(), "three people are thrown, all stay to be seen, and the vehicle goes on almost unhurt %s" % str(bad))
	check(float(dents["people"]) < float(dents["car"][0]) * 0.1, "a wall hurts it, people hardly")
	bad.clear()
	# Back on its wheels it rolls on.
	await start.call("truck", 14.0, 0.0)
	car = my["car"]
	g.city.rollover.let_go(car, "truck", {}, Vector3(0, 0.5, 14.0), Vector3(0, 0, 0.5))
	for i in 90:
		await physics_frame
		if not is_instance_valid(car.tumbling):
			break
	check(not is_instance_valid(car.tumbling) and car.speed > 7.0, "a vehicle that nearly went over keeps its way (%.1f)" % car.speed)
	# On the bonnet one stands on the bonnet.
	var t: Dictionary = g.world.traffic.add_car("car", Color("33506e"), Vector2i(0, 1), Vector2i(0, 0), 20.0)
	t["dwell"] = 99.0
	await wait(0.3)
	await start.call("car", 0.0, 0.0)
	car = my["car"]
	for n: Node3D in [t["node"], car]:
		if n == car:
			g.rides._stop_driving()
			await wait(0.3)
		var from: Vector3 = n.to_global(Vector3(0, 3, 1.7))
		var hit: Dictionary = g.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 3, 0), 1))
		if hit.is_empty() or hit["position"].y - n.global_position.y > 1.12:
			bad.append(str(hit.get("position", "nothing")))
	check(bad.is_empty(), "one stands on the bonnet and not above it %s" % str(bad))
	# Thrown out, they go round a fence.
	var man: Node3D = men[0]
	for m: String in ["down", "dead", "dying"]:
		if man.has_meta(m):
			man.remove_meta(m)
	var falls: Node = load("res://scripts/world/tumble.gd").of(man)
	if falls:
		falls.free()
	wall.get_child(0).shape.size = Vector3(6, 2, 0.2)
	wall.global_position = room + Vector3(20, 1, 3)
	man.global_position = room + Vector3(20, 0, 0)
	man.busy = false
	man.rest_pose = ""
	man.pace = 4.0
	man.go([[room + Vector3(20, 0, 8), null]])
	man.strayed = true
	var through := false
	for i in 420:
		var last: float = man.global_position.z
		await physics_frame
		if (last - wall.global_position.z) * (man.global_position.z - wall.global_position.z) < 0.0 and absf(man.global_position.x - wall.global_position.x) < 2.95:
			through = true
	check(not through and man.global_position.z > wall.global_position.z, "somebody who was thrown out goes round a fence, not through it (%s)" % str(man.global_position - room))
	wall.queue_free()

func crashes() -> void:
	var g := current_scene
	g.city.director.gap = 1e9
	var car: CharacterBody3D = g.rides.car
	var tread: Node = g.rides.trample
	for o: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(o)
	car.global_position = Vector3(1.75, 0.02, 80)
	car.rotation.y = PI
	g.player.global_position = car.to_global(Vector3(2.2, 0.1, 0))
	await wait(0.5)
	g.rides.get_in()
	await wait(0.9)
	check(g.rides.Panels.model(car).has_meta("panels") and g.rides.mode == "", "the door opens before anybody sits inside")
	await wait(3.2)
	check(g.rides.mode == "drive" and not g.rides.Panels.model(car).has_meta("panels"), "then it is shut and the car is one piece again")
	car.global_position = Vector3(150, 0.02, 226)
	car.rotation.y = 0.0
	car.speed = 7.0
	await wait(0.6)
	check(tread.flat_at(car.to_global(Vector3(0.77, 0, -1.3))) > 0.9, "grass lies flat under the wheels")
	car.speed = 0.0
	car.global_position = Vector3(1.75, 0.02, 80)
	car.rotation.y = PI
	car.reset_physics_interpolation()
	await wait(0.2)
	g.city.wreck.crumple(car, Vector3(0, 0.5, 2.3), 0.2, 11.0)
	check(car.state["lost"].get("bumper_f", "") == "off" and g.city.breakage.pieces.any(func(b: RigidBody3D) -> bool: return b.has_meta("part")), "a hard blow takes the bumper off")
	car.tip_v = 1.6
	g.city.wreck.over(car, 1.0)
	await wait(0.2)
	check(is_instance_valid(car.tumbling), "a car that goes over is thrown about by its own weight")
	await wait(9.6)
	check(not is_instance_valid(car.tumbling) and car.global_position.y > -0.5, "and comes to rest (%.2f)" % car.global_position.y)
	g.rides._stop_driving()
	g.city.rollover.upright(car)
	check(not car.over and g.city.wreck.solid().any(func(h: Array) -> bool: return h[0] == car), "a car that is left on the road is solid for traffic")
	var fire: Array = g.city.wreck._fire_on(car, 2.3)
	check(fire[0].size() >= 2 and fire[0][0].emission_points.size() > 10, "flames stand on the sheets themselves")
	car.state["dents"] = 0.0
	car.dress(Color("4f7a8c"))
	check(not car.state.has("lost"), "the garage puts new parts on")

## Truck and bus in and out, people at every wheel, the phone and a book in the hands.
func seats() -> void:
	var g := current_scene
	g.city.director.gap = 1e9
	var p: CharacterBody3D = g.player
	var Look: GDScript = load("res://scripts/world/character_look.gd")
	var Held: GDScript = load("res://scripts/world/held.gd")
	var Wheel: GDScript = g.rides.Wheel
	var seen := {}
	var listen := func(m: Node3D, into: Dictionary) -> void:
		var sk: Skeleton3D = Look.skeleton_of(m)
		sk.skeleton_updated.connect(func() -> void:
			for b: String in ["hips", "head", "foot.L", "foot.R", "hand.L", "hand.R"]:
				into[b] = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b)))
	listen.call(p.model, seen)
	for o: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(o)
	for kind: String in ["truck", "bus"]:
		var c: CharacterBody3D = g.rides.new_car(g.city.garage.new_state(kind, "4f7a8c", true))
		c.global_position = Vector3(1.75, 0.02, 60)
		c.rotation.y = PI
		g.rides.car = c
		var side := -1.0 if kind == "bus" else 1.0
		p.global_position = c.to_global(Vector3(side * (float(c.spec["wide"]) + 1.2), 0.1, 3.4))
		await wait(0.5)
		g.rides.get_in()
		var inside := 0.0
		var opened := false
		for i in 720:
			await physics_frame
			opened = opened or g.rides.Panels.model(c).has_meta("panels")
			inside = maxf(inside, (seen["foot.L"] as Transform3D).origin.y - c.global_position.y)
			if g.rides.mode == "drive":
				break
		check(g.rides.mode == "drive" and opened, "%s: in by the door, and at the wheel" % kind)
		check(inside > 0.6, "%s: the feet go up to the floor (%.2f m)" % [kind, inside])
		await wait(0.8)
		var hold := 0.0
		for left: bool in [true, false]:
			hold = maxf(hold, (seen["hand.L" if left else "hand.R"] as Transform3D).origin.distance_to(c.hull.to_global(Wheel.rim(kind, left, 0.0))))
		check(hold < 0.16, "%s: both hands are on the wheel (%.2f m)" % [kind, hold])
		g.rides.get_out()
		var last := {}
		var before := {}
		var worst := {"hips": 0.0, "foot.L": 0.0, "foot.R": 0.0}
		var calm := 0
		var lands := false
		for i in 900:
			await process_frame
			for b: String in worst:
				var at: Vector3 = seen[b].origin
				if last.has(b) and before.has(b):
					worst[b] = maxf(worst[b], ((at - last[b]) - (last[b] - before[b])).length())
				if last.has(b):
					before[b] = last[b]
				last[b] = at
			calm = calm + 1 if g.rides.mode == "" and not g.rides.stepping else 0
			lands = lands or (g.rides.mode == "" and p.anim.current_animation == "land")
			if calm > 40:
				break
		check(g.rides.mode == "" and c.to_local(p.global_position).x * side > float(c.spec["wide"]) + 0.1, "%s: out again, beside the door" % kind)
		check(worst["hips"] < 0.035 and maxf(worst["foot.L"], worst["foot.R"]) < 0.08, "%s: nothing jumps on the way out (hips %.3f, feet %.3f %.3f m)" % [kind, worst["hips"], worst["foot.L"], worst["foot.R"]])
		check(not lands, "%s: whoever is out stands, and does not drop onto the road" % kind)
		g.rides.fleet.erase(c)
		g.rides.car = g.rides.fleet[0]
		c.queue_free()
		await wait(0.2)
	# The people of the traffic.
	var lane: Array = load("res://scripts/world/roads.gd").nearest_lane(Vector3(1.75, 0, 60))
	for kind: String in Wheel.AT:
		for o: Dictionary in g.world.traffic.cars.duplicate():
			g.world.traffic.remove_car(o)
		var c: Dictionary = g.world.traffic.add_car(kind, Color("4f7a8c"), lane[0], lane[1], lane[2])
		c["dwell"] = 60.0
		c["v"] = 0.0
		var n: Node3D = c["node"]
		p.global_position = n.global_position + n.global_basis.x.normalized() * 5.0 + Vector3(0, 0.1, 0)
		await wait(0.7)
		var d: Dictionary = g.city.drivers.of(n)
		if d.is_empty():
			check(false, "%s: somebody real sits at the wheel" % kind)
			continue
		var body := {}
		listen.call(d["model"], body)
		await wait(0.1)
		var hold := 0.0
		for left: bool in [true, false]:
			hold = maxf(hold, (body["hand.L" if left else "hand.R"] as Transform3D).origin.distance_to(n.to_global(Wheel.rim(kind, left, d["turn"]))))
		var feet: float = n.to_local((body["foot.L"] as Transform3D).origin).y
		check(hold < 0.16 and absf(feet - Wheel.ankle_on(kind)) < 0.05 and not n.get_node("driver").visible, "%s: a real person, hands on the wheel (%.2f m), feet on the floor (%.2f)" % [kind, hold, feet])
	# The phone and the book.
	for o: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(o)
	p.set_frozen(true)
	await wait(0.4)
	g.city.phone.take_out()
	await wait(2.6)
	var phone: Node3D = g.city.phone.held
	check(p.anim.current_animation == "phone_use" and phone.visible, "the phone is used as recorded (%s)" % p.anim.current_animation)
	var far := 0.0
	for h: String in ["hand.L", "hand.R"]:
		far = maxf(far, phone.global_position.distance_to((seen[h] as Transform3D) * Vector3(0, 0.09, 0.02)))
	check(far < 0.12, "and lies in both hands (%.2f m)" % far)
	g.city.phone.put_away()
	await wait(1.9)
	check(not is_instance_valid(phone) and g.city.phone.held == null and p.anim.current_animation == "idle", "then it goes back into the pocket (%s)" % p.anim.current_animation)
	g.city.phone.read(4.0)
	await wait(1.6)
	var book: Node3D = p.model.find_child("leaf", true, false)
	check(book != null and p.anim.current_animation == "read_book", "a book is read, standing as recorded")
	if book:
		var wide: float = book.global_position.distance_to((seen["hand.L"] as Transform3D).origin) + book.global_position.distance_to((seen["hand.R"] as Transform3D).origin)
		check(wide < 0.42, "and both hands hold it (%.2f m)" % wide)
	await wait(3.4)
	check(p.model.find_child("leaf", true, false) == null, "then it is put away")
	p.set_frozen(false)
	await _astride(g)

## Wherever there is an ordinary book, using it starts the reading animation, and the Qur'an has none yet.
func reading() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	clock.hour = 11.0
	# Every bookcase of the library and the one at home, from where one can stand.
	var places := {"library": g.world.venues["library"]["at"], "home": Vector3(-24.65, 0, -15.0)}
	for id: String in places:
		var cases: Array = get_nodes_in_group("bookcase").filter(func(n: Node3D) -> bool: return n.global_position.distance_to(places[id]) < (13.0 if id == "library" else 1.0))
		var good := 0
		for n: Node3D in cases:
			var s: Vector3 = n.get_meta("books")
			var own: Transform3D = n.global_transform.orthonormalized()
			p.global_position = own * Vector3(0.3, 0.05, s.z / 2.0 + 0.6)
			p.model.rotation.y = atan2(-own.basis.z.x, -own.basis.z.z)
			await wait(0.7)
			good += 1 if p.focus_prompt == "Take a book and read" else 0
			if p.focus_prompt != "Take a book and read":
				print("  prompt at %s: %s" % [n.global_position, p.focus_prompt])
		check(cases.size() >= (6 if id == "library" else 1) and good == cases.size(), "%s: a book can be read at %d of %d bookcases" % [id, good, cases.size()])
	await tap(KEY_E)
	check(await _reads(), "a book from the bookcase at home is read")
	check(not p.frozen and p.anim.current_animation != "read_book", "and put back")
	# The schoolbooks on the desk in the bedroom.
	check(await reach(g.world.props["desk"], Vector3(0, 0.05, 0)), "the desk offers itself")
	await tap(KEY_E)
	check(await _reads(), "the schoolbooks on the desk are read")
	# The Qur'an keeps its words only.
	for id: String in ["home_books", "masjid_books"]:
		await reach(g.world.props[id], Vector3(0, 0.05, 0))
		g.props.use(g.world.props[id])
		check(not await _reads(), "%s: the Qur'an has no book animation" % id)
	# On a seat of the library.
	var seat: Dictionary = {}
	for s: Dictionary in g.world.seats:
		if s["pos"].distance_to(places["library"]) < 12.0 and seat.is_empty():
			seat = s
	p.global_position = seat["pos"] + Vector3(sin(seat["yaw"]), 0.05, cos(seat["yaw"])) * 0.6
	p.sit(seat)
	await wait(1.8)
	await tap(KEY_R)
	check(await _reads(), "a book is read on a seat in the library")
	check(not p.seat.is_empty(), "and one still sits afterwards")
	p.stand_up()
	await wait(1.6)
	# From the bag, and a held one, which stays in the hands. Walking off ends it.
	g.city.bag.add("book")
	g.city.uses["book"][1].call()
	check(await _reads(), "the book in the bag is read")
	var b: RigidBody3D = g.city.stock.wake(_nearest_good("book", Vector3(-17.8, 0.5, -12.1)), 0, true)[0]
	p.global_position = Vector3(-17.5, 0.05, -11.0)
	await g.city.lift.pick_up(b)
	await wait(0.4)
	check(p.focus_prompt.begins_with("Read it"), "a held book says so (%s)" % p.focus_prompt)
	await tap(KEY_E)
	check(await _reads(), "the held book is read")
	check(g.city.lift.held == b and b.visible and p.carrying, "and is in the hands again")
	g.city.lift._release()
	await wait(0.4)
	g.city.phone.read(20.0)
	await wait(1.5)
	Input.action_press("move_forward")
	await wait(0.5)
	Input.action_release("move_forward")
	check(not p.frozen and p.model.find_child("leaf", true, false) == null, "walking off ends the reading")

## Whether somebody begins to read with an open book in the hand; comes back when it is put away.
func _reads() -> bool:
	var p: CharacterBody3D = current_scene.player
	var seen := false
	for i in 90:
		await physics_frame
		seen = seen or (p.anim.current_animation.begins_with("read_book") and p.model.find_child("leaf", true, false) != null)
	for i in 600:
		if not p.anim.current_animation.begins_with("read_book") and not current_scene.busy:
			break
		await physics_frame
	await wait(0.5)
	return seen

## Out of a moving car: a tap only says how, holding the key throws one out, the car rolls on without a driver and stops by itself.
func jumping_out() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	p.global_position = g.rides.CAR_HOME + Vector3(0, 0.1, 1.7)
	await wait(0.3)
	await tap(KEY_E)
	await wait(4.0)
	check(g.rides.mode == "drive", "in the car")
	var c: CharacterBody3D = g.rides.car
	for x: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(x)
	c.global_position = Vector3(1.75, 0.02, 34)
	c.rotation.y = PI
	c.speed = 11.0
	await tap(KEY_E)
	await wait(0.3)
	check(g.rides.mode == "drive" and g.hud.toast_box.visible, "a tap at speed only says how")
	c.speed = 11.0
	var health: float = g.city.body.health
	key(KEY_E, true)
	await wait(0.6)
	key(KEY_E, false)
	check(g.rides.mode == "" and p.down and c.alone, "holding it throws one out (mode '%s', down %s)" % [g.rides.mode, p.down])
	check(c.speed > 7.0 and g.rides.under_way() == c, "the car rolls on (%.1f m/s)" % c.speed)
	var from := c.global_position
	var at := p.global_position
	key(KEY_W, true)  # Nobody is at the pedals.
	await wait(1.0)
	key(KEY_W, false)
	check(c.global_position.distance_to(from) > 4.0 and p.global_position.distance_to(at) > 1.0, "car %.1f m, player %.1f m farther" % [c.global_position.distance_to(from), p.global_position.distance_to(at)])
	check(g.city.body.health < health, "it hurts (%.0f to %.0f)" % [health, g.city.body.health])
	for i in 160:
		await wait(0.1)
		if not c.alone and not p.down:
			break
	check(not c.alone and absf(c.speed) < 0.3 and g.rides.under_way() == null, "it comes to rest")
	check(not p.down and not p.frozen and p.global_position.y > -0.3, "one gets up again")
	var road: Array = c.state.get("at", [])
	check(road.is_empty() or Vector3(road[0], road[1], road[2]).distance_to(c.global_position) < 1.5, "the car is kept where it stands")
	await doors_left(g, c)
	await beside_it(g, c)
	await onto_it(g, c)

## Onto a vehicle from every side, standing and at a run: up there one stands on the metal, and does not hop once more by oneself.
func onto_it(g: Node, c: CharacterBody3D) -> void:
	var p: CharacterBody3D = g.player
	c.global_position = Vector3(-60, 0.05, 74)
	c.rotation.y = 0.0
	c.speed = 0.0
	for d: Dictionary in g.rides.ajar.doors.duplicate():
		g.rides.ajar._slam(d, 0.05)
	for runs: bool in [false, true]:
		for side: Array in [["front", Vector3(0, 0, 1), 0.85], ["back", Vector3(0, 0, -1), 1.03], ["side", Vector3(1, 0, 0), 1.40]]:
			var out: Vector3 = side[1]
			var edge: float = float(c.spec["wide"]) if side[0] == "side" else float(c.spec["half"])
			p.global_position = c.global_position + out * (edge + (4.5 if runs else 0.55)) + Vector3(0, 0.05, 0)
			p.velocity = Vector3.ZERO
			p.yaw = atan2(out.x, out.z)
			p.model.rotation.y = atan2(-out.x, -out.z)
			await wait(0.5)
			if runs:
				key(KEY_W, true)
				key(KEY_SHIFT, true)
				for i in 200:
					await physics_frame
					if (p.global_position - c.global_position).dot(out) - edge < 1.1:
						break
			await tap(KEY_SPACE)
			await wait(0.3)
			key(KEY_W, false)
			key(KEY_SHIFT, false)
			var hop := 0.0
			for i in 260:
				await physics_frame
				if not p.frozen:
					hop = maxf(hop, p.global_position.y - c.global_position.y)
			var high: float = p.global_position.y - c.global_position.y
			check(absf(high - float(side[2])) < 0.12 and p.is_on_floor(), "onto the car, %s%s: one stands on it (%.2f m %s)" % [side[0], ", at a run" if runs else "", high, p.refused])
			check(hop < high + 0.15, "and stays there (%.2f)" % hop)

## Whoever gets out ends beside the vehicle and never in it: at the end, and when one walks off at any moment.
func beside_it(g: Node, c: CharacterBody3D) -> void:
	var p: CharacterBody3D = g.player
	for after: float in [9.0, 1.9, 2.3, 2.8]:
		c.global_position = Vector3(1.75, 0.02, 34)
		c.rotation.y = PI
		c.speed = 0.0
		for d: Dictionary in g.rides.ajar.doors.duplicate():
			g.rides.ajar._slam(d, 0.05)
		if g.rides.mode == "":
			p.global_position = c.to_global(Vector3(float(c.spec["wide"]) + 1.0, 0.1, 0))
			await wait(0.3)
			g.rides._drive()
		await wait(0.6)
		g.rides.get_out()
		await wait(minf(after, 1.6))
		key(KEY_A, true)
		if after > 5.0:
			key(KEY_A, false)
		var inside := 0
		var touched := {}
		_nobody_near(p.global_position)
		for i in 260:
			await physics_frame
			if g.rides.mode == "" and not g.rides.fits(p.global_position):
				inside += 1
				var q := PhysicsShapeQueryParameters3D.new()
				var ball := SphereShape3D.new()
				ball.radius = 0.45
				q.shape = ball
				q.transform.origin = p.global_position + Vector3(0, 0.9, 0)
				q.exclude = [p.get_rid()]
				for h: Dictionary in p.get_world_3d().direct_space_state.intersect_shape(q, 4):
					touched[str(h["collider"].get_path()).right(60)] = true
			if after < 5.0 and i > (after - 1.6) * 60.0:
				key(KEY_A, i % 20 < 10)
		key(KEY_A, false)
		check(g.rides.mode == "" and not p.frozen, "out of the car (%.1f)" % after)
		check(inside <= 2, "and at no moment inside it (%d steps %s)" % [inside, touched.keys()])

## What was in the hand when one left the city is in the hand when one comes back.
func kept_in_hand() -> void:
	var g := current_scene
	g.player.set_frozen(false)
	g.city.bag.add("torch")
	if g.city.arms.hand != "torch":
		g.city.arms.take_up("torch")
	await wait(0.5)
	g.city.save()
	gs.city = {}
	check(gs.load_game(true) and gs.city.get("in_hand", "") == "torch", "the thing in the hand is saved (%s)" % gs.city.get("in_hand", ""))
	change_scene_to_file("res://scenes/courtyard.tscn")
	await wait(5.0)
	g = current_scene
	check(g.city.arms.hand == "torch" and is_instance_valid(g.city.arms.shown) and g.city.bag.has("torch"), "and one comes back with it (%s)" % g.city.arms.hand)

## Everything with a controller: the way it is walked, looked, driven, chosen from a wheel and clicked in a menu.
func joy(b: int, on: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b as JoyButton
	e.pressed = on
	Input.parse_input_event(e)

func tilt(axis: int, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis as JoyAxis
	e.axis_value = v
	Input.parse_input_event(e)

func pad() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	var node: Node = root.get_node("GameState").get_children().filter(func(n: Node) -> bool: return n.has_method("_situation"))[0]
	var Pad: GDScript = node.get_script()
	var C: GDScript = Pad.get_script_constant_map()["Controls"]
	check(not node.seen and not C.on_pad and C.named("interact") == "E", "without a controller nothing changes")
	Pad.menu = 0
	p.global_position = Vector3(-60, 0.1, 74)
	await wait(0.4)
	var speeds := []
	for how: float in [-0.5, -1.0]:
		tilt(JOY_AXIS_LEFT_Y, how)
		await wait(1.6)
		speeds.append(Vector2(p.velocity.x, p.velocity.z).length())
	joy(JOY_BUTTON_LEFT_STICK, true)
	await wait(0.1)
	joy(JOY_BUTTON_LEFT_STICK, false)
	await wait(1.6)
	speeds.append(Vector2(p.velocity.x, p.velocity.z).length())
	check(speeds[0] > 0.5 and speeds[0] < speeds[1] - 0.3 and speeds[1] < speeds[2] - 1.0, "a little tilt strolls, all the way walks, a press on the stick runs (%.1f, %.1f, %.1f m/s)" % speeds)
	tilt(JOY_AXIS_LEFT_Y, 0.0)
	await wait(1.2)
	check(Vector2(p.velocity.x, p.velocity.z).length() < 0.1 and not Input.is_action_pressed("run") and not Input.is_action_pressed("move_forward"), "let go, and one stands")
	check(C.on_pad and C.named("interact") == "X" and C.words("Press E to get off, WASD to walk") == "Press X to get off, the left stick to walk", "the hints name the buttons (%s)" % C.words("Press E to get off, WASD to walk"))
	joy(JOY_BUTTON_A, true)
	await wait(0.25)
	check(not p.is_on_floor(), "A jumps")
	joy(JOY_BUTTON_A, false)
	await wait(1.4)
	joy(JOY_BUTTON_B, true)
	await wait(0.4)
	check(p.crouched, "B crouches")
	joy(JOY_BUTTON_B, false)
	await wait(0.6)
	# Two uses of one button: a short press and a long one.
	g.city.bag.add("umbrella")
	g.city.arms.take_up("umbrella")
	await wait(0.6)
	joy(JOY_BUTTON_DPAD_DOWN, true)
	await wait(0.1)
	joy(JOY_BUTTON_DPAD_DOWN, false)
	await wait(1.0)
	check(p.holds_brolly(), "a short press opens the umbrella")
	var many: int = g.city.bag.count("umbrella")
	joy(JOY_BUTTON_RIGHT_SHOULDER, true)
	await wait(0.6)
	joy(JOY_BUTTON_RIGHT_SHOULDER, false)
	await wait(0.3)
	check(g.city.bag.count("umbrella") == many - 1 and g.city.arms.hand == "", "a long press throws it")
	# The wheel of actions: hold, point, let go.
	var chosen_ := [""]
	var round_: Control = get_first_node_in_group("wheel")
	joy(JOY_BUTTON_LEFT_SHOULDER, true)
	for i in 30:
		await process_frame
		if round_.visible:
			break
	Pad.menu = 1  # In the game the pointer that appears says so.
	await wait(0.2)
	check(round_.visible, "LB opens the wheel")
	round_.picked.connect(func(id: String) -> void: chosen_[0] = id, CONNECT_ONE_SHOT)
	var field := 0  # One that can be picked where nobody is near.
	while field < round_.slots.size() - 1 and round_.slots[field]["off"] != "":
		field += 1
	var to_it := Vector2.from_angle(field * TAU / round_.slots.size() - PI / 2.0)
	tilt(JOY_AXIS_LEFT_X, to_it.x)
	tilt(JOY_AXIS_LEFT_Y, to_it.y)
	await wait(0.4)
	var first: String = round_.slots[field]["id"]
	check(round_.on == field, "the stick points at a field (%d, meant %d)" % [round_.on, field])
	joy(JOY_BUTTON_LEFT_SHOULDER, false)
	await wait(0.2)
	Pad.menu = 0
	tilt(JOY_AXIS_LEFT_X, 0.0)
	tilt(JOY_AXIS_LEFT_Y, 0.0)
	check(not round_.visible and chosen_[0] == first, "letting go picks it (%s)" % chosen_[0])
	await wait(4.0)
	for i in 40:
		if not g.busy and not p.frozen:
			break
		await wait(0.2)
	# A menu: Start opens it, the pointer goes to a button, A presses it, B goes back.
	joy(JOY_BUTTON_START, true)
	await wait(0.1)
	joy(JOY_BUTTON_START, false)
	await wait(0.6)
	check(g.popup.visible, "Start opens the menu")
	Pad.menu = 1
	await wait(0.1)
	var before: Vector2 = node.at
	tilt(JOY_AXIS_LEFT_X, 1.0)
	await wait(0.3)
	tilt(JOY_AXIS_LEFT_X, 0.0)
	check(node.at.x > before.x + float(root.size.y) * 0.2, "the stick moves the pointer (%.0f points)" % (node.at.x - before.x))
	var button: Button = g.popup.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.is_visible_in_tree() and b.text.contains("Continue"))[0]
	node._mouse(button.get_viewport().get_screen_transform() * button.get_global_rect().get_center(), Vector2.ONE)
	await wait(0.1)
	joy(JOY_BUTTON_A, true)
	await wait(0.1)
	joy(JOY_BUTTON_A, false)
	await wait(0.6)
	check(not g.popup.visible, "A presses the button under it")
	Pad.menu = 0
	await wait(0.4)
	# At the wheel the triggers are the pedals.
	var c: CharacterBody3D = g.rides.car
	for x: Dictionary in g.world.traffic.cars.duplicate():
		g.world.traffic.remove_car(x)
	c.global_position = Vector3(1.75, 0.02, 34)
	c.rotation.y = PI
	g.rides._drive()
	await wait(0.5)
	check(C.named("move_forward") == "RT" and C.named("horn") == "B", "in a car the hints change (%s)" % C.named("move_forward"))
	tilt(JOY_AXIS_TRIGGER_RIGHT, 0.45)
	await wait(1.5)
	var gently: float = c.speed
	tilt(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await wait(1.5)
	check(gently > 0.3 and c.speed > gently * 1.6, "half the trigger is half the pedal (%.1f, then %.1f m/s)" % [gently, c.speed])
	tilt(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	tilt(JOY_AXIS_LEFT_X, -1.0)
	var way: float = c.rotation.y
	await wait(0.5)
	check(absf(angle_difference(way, c.rotation.y)) > 0.05, "the stick steers")
	tilt(JOY_AXIS_LEFT_X, 0.0)
	tilt(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await wait(1.2)
	tilt(JOY_AXIS_TRIGGER_LEFT, 0.0)
	c.speed = 0.0
	await wait(0.3)
	joy(JOY_BUTTON_X, true)
	await wait(0.1)
	joy(JOY_BUTTON_X, false)
	await wait(6.0)
	check(g.rides.mode == "", "X gets out (mode '%s', %.1f m/s)" % [g.rides.mode, c.speed])
	await tap(KEY_L)
	check(not C.on_pad and C.named("interact") == "E", "a key pressed, and the hints name keys again")
	for id: String in C.LIST:
		check(["foot", "drive", "fly", "heli"].any(func(w: String) -> bool: return C.button(id, w) != ""), "there is a button for: %s" % id)
	Pad.menu = -1

## Doors that nobody shuts: after a change of mind, after walking off at once. Pushed shut by walking, shut by driving off, torn off by traffic.
func doors_left(g: Node, c: CharacterBody3D) -> void:
	var p: CharacterBody3D = g.player
	var ajar: Node = g.rides.ajar
	c.global_position = Vector3(1.75, 0.02, 34)
	c.rotation.y = PI
	for d: Dictionary in ajar.doors.duplicate():
		ajar._slam(d, 0.05)
	await wait(0.4)
	var beside := func(z: float) -> Vector3: return c.to_global(Vector3(float(c.spec["wide"]) + 1.0, 0.1, z))
	p.global_position = beside.call(0.0)
	await wait(0.4)
	g.rides.get_in()
	for i in 200:
		await physics_frame
		var leaf: Node3D = g.rides.Panels.part(g.rides.Panels.model(c), "door_fl")
		if leaf and leaf.transform.basis.get_rotation_quaternion().angle_to((leaf.get_meta("rest") as Transform3D).basis.get_rotation_quaternion()) > 0.8:
			break
	await tap(KEY_S)
	await wait(0.6)
	var made: Node3D = g.rides.Panels.model(c)
	check(g.rides.mode == "" and not g.rides.stepping and not p.frozen, "a change of mind: not in the car, and free to walk")
	check(ajar.open_of(made, "door_fl") > 0.6, "the door stays open (%.2f)" % ajar.open_of(made, "door_fl"))
	await wait(1.5)
	check(ajar.open_of(made, "door_fl") > 0.6 and g.rides.Panels.part(made, "door_fl").has_node("Solid"), "and goes on standing open, solid")
	# Walking against it from in front turns it towards shut.
	var hinge: Vector3 = (g.rides.Panels.part(made, "door_fl").get_meta("rest") as Transform3D).origin
	p.global_position = c.to_global(Vector3(hinge.x + 0.75, 0.1, hinge.z + 0.55))
	p.yaw = c.rotation.y  # Forward is towards the back of the car.
	var open: float = ajar.open_of(made, "door_fl")
	key(KEY_W, true)
	await wait(0.9)
	key(KEY_W, false)
	check(ajar.open_of(made, "door_fl") < open - 0.15, "walking against it pushes it (%.2f to %.2f)" % [open, ajar.open_of(made, "door_fl")])
	# In by the open door, and out again at a run.
	for d: Dictionary in ajar.doors.duplicate():
		ajar.leave(c, made, d["id"], 1.0)
	p.global_position = beside.call(0.0)
	await wait(0.3)
	await g.rides.get_in()
	check(g.rides.mode == "drive" and ajar.open_of(made, "door_fl") <= 0.0, "one gets in by the open door and shuts it (mode '%s', stepping %s, open %.2f, at %s, focus car %s)" % [g.rides.mode, g.rides.stepping, ajar.open_of(made, "door_fl"), c.to_local(p.global_position), g.rides.car == c])
	g.rides.get_out()
	await wait(0.6)
	key(KEY_W, true)
	await wait(2.4)
	key(KEY_W, false)
	await wait(0.4)
	check(g.rides.mode == "" and not g.rides.stepping and ajar.open_of(made, "door_fl") > 0.6, "who walks off at once leaves it open (%.2f)" % ajar.open_of(made, "door_fl"))
	# Driving off shuts it.
	c.driving = true
	c.speed = 4.0
	await wait(0.6)
	check(ajar.doors.is_empty(), "driving off shuts it")
	c.speed = 0.0
	c.driving = false
	await wait(0.2)
	# Traffic takes it along.
	if g.rides.Panels.split(made, c.spec["model"]):
		ajar.leave(c, made, "door_fl", 1.0)
		var leaf: Node3D = g.rides.Panels.part(made, "door_fl")
		var node := Node3D.new()
		g.world.add_child(node)
		node.global_position = leaf.to_global(Vector3(0, 0, -0.8))
		g.world.traffic.cars.append({"node": node, "v": 9.0, "wide": 0.9, "half": 2.1})
		ajar._struck(ajar.doors[0])
		g.world.traffic.cars.pop_back()
		node.queue_free()
		check(ajar.doors.is_empty() and str(c.state.get("lost", {}).get("door_fl", "off")) == "off", "a passing vehicle tears it off")

## People who see a deed, a driver after a crash, and one whose car is taken.
func mind() -> void:
	var g := await quiet()
	var p: CharacterBody3D = g.player
	var m: Node = g.city.mind
	var law: Node = g.city.law
	g.city.nerve.always = ""
	var kinds := {}
	for k: String in ["theft", "assault", "car_theft"]:
		for n: Node3D in g.crowd.strangers:
			if not g.actions.is_child(n) and not n.has_meta("post"):
				var does: String = m._choose(n, n.global_position + Vector3(7, 0, 0), m.DEEDS[k], g.crowd.strangers[0], false, false)
				kinds[does] = int(kinds.get(does, 0)) + 1
	check(kinds.size() == 6 and kinds.values().max() < 0.6 * 3 * g.crowd.strangers.size(), "people differ in what they do (%s)" % str(kinds))
	# Seen, not seen, and a call that is made to its end.
	for n: Node3D in g.crowd.strangers:
		if n.global_position.distance_to(LAWN) < 60.0 and not n.has_meta("post"):
			n.busy = true
			n.global_position = Vector3(0, -20, 0)
	var man := await meet("man", LAWN)
	p.global_position = LAWN + Vector3(0, 0.1, 8)
	man.rotation.y = PI
	m.always = "call"
	gs.city["heat"] = 0.0
	law.last.clear()
	check(not m.happened("theft", p.global_position) and not man.busy, "behind their back nobody sees a theft")
	man.rotation.y = 0.0
	check(m.happened("theft", p.global_position) and m.calling(man), "who sees it goes for the phone")
	await wait(5.0)
	check(law.heat() == 0.0 and man.busy and man.model.find_child("screen", true, false) != null, "the police know nothing while it rings (%s)" % man.anim.current_animation)
	await wait(12.0)
	check(law.heat() >= 3.0 and not m.calling(man) and not man.has_meta("minds"), "and know it when the call is made (%.0f)" % law.heat())
	check(man.model.find_child("screen", true, false) == null and not man.busy, "the phone is put away, and the day goes on")
	# Stepping up to them and asking.
	gs.city["heat"] = 0.0
	law.last.clear()
	m.last.clear()
	gs.coins = 40
	man = await meet("man", LAWN)
	p.global_position = LAWN + Vector3(0, 0.1, 3)
	man.rotation.y = 0.0
	m.happened("theft", p.global_position)
	await wait(3.0)
	check(g.actions.slots(man).any(func(s: Dictionary) -> bool: return s["id"] == "persuade"), "one can ask them to hang up")
	g._guard(g.actions.perform.bind("persuade", man))
	await pick("\"Put that away, or else.\"")
	await wait(14.0)
	check(not m.calling(man) and not g.busy and not p.frozen, "after that it is settled one way or the other (heat %.0f)" % law.heat())
	# Hit while on the phone: the call is broken off.
	gs.city["heat"] = 0.0
	law.last.clear()
	m.last.clear()
	man = await meet("man", LAWN)
	man.rotation.y = 0.0
	m.happened("theft", p.global_position)
	await wait(4.0)
	man.set_meta("down", true)
	await wait(0.2)
	man.remove_meta("down")
	check(m.doing(man) == "" and man.model.find_child("screen", true, false) == null, "a blow ends the call")
	g.fight._resume(man)
	await wait(12.0)
	check(law.heat() == 0.0, "and nobody has told the police")
	# After a crash the other driver gets out, looks, has a word, and gets in again.
	m.always = "look"
	var t: Node3D = g.world.traffic
	var car: CharacterBody3D = g.rides.car
	var e: Array = _long_road()
	for c: Dictionary in t.cars.duplicate():
		if c["a"] == e[0] and c["b"] == e[1]:
			t.remove_car(c)
	if car.state.is_empty():
		car.state = g.city.garage.new_state("hatch", "33506e", true)
	var Roads: GDScript = load("res://scripts/world/roads.gd")
	var long: float = Roads.length(e[0], e[1])
	var d: Vector3 = Roads.heading(e[0], e[1], long * 0.4)
	car.global_position = Roads.lane(e[0], e[1], long * 0.4) + Vector3(0, 0.02, 0)
	car.rotation.y = atan2(d.x, d.z)
	car.reset_physics_interpolation()
	p.global_position = car.global_position + Vector3(0, 0.5, 0)
	g.rides._drive()
	var c: Dictionary = t.add_car("car", Color("7a2f34"), e[0], e[1], long * 0.4 + 7.5)
	c["dwell"] = 9.0
	c["v"] = 0.0
	await wait(1.5)
	car.hit_at = c["node"].to_global(Vector3(0.2, 0.6, -2.1))
	m.crashed(c, 5.0)
	var stood: Vector3 = c["node"].global_position
	var hop := 0.0
	var n: Node3D = null
	var was := Vector3.INF
	var asked := false
	for i in 60 * 60:
		await physics_frame
		car.speed = 0.0
		if m.scene.is_empty():
			break
		n = m.scene["n"]
		if n and n.visible and c.has("empty"):
			var at: Vector3 = n.alive.sk.global_transform * n.alive.sk.get_bone_global_pose(n.alive.sk.find_bone("hips")).origin
			if was != Vector3.INF and at.distance_to(p.global_position) < 40.0:
				hop = maxf(hop, at.distance_to(was))
			was = at
		if popup.visible:
			asked = true
			popup.choose(1)
	check(asked and m.scene.is_empty(), "the driver gets out and has a word")
	check(hop < 0.16, "and never hops (%.2f m in one step)" % hop)
	check(is_instance_valid(c["node"]) and not c.has("empty") and c["node"].global_position.distance_to(stood) < 1.0, "sits in the car again")
	await wait(5.0)
	check(is_instance_valid(c["node"]) and c["node"].global_position.distance_to(stood) > 5.0, "and drives on")
	# A locked door, and one who wants the car back.
	g.rides._stop_driving()
	await wait(0.5)
	c = t.add_car("car", Color("4f7a8c"), e[0], e[1], long * 0.6)
	c["dwell"] = 30.0
	c["v"] = 0.0
	var th: Node = g.city.theft
	p.global_position = th.door({"node": c["node"], "kind": "car"}) + c["node"].global_basis.x * 0.5 + Vector3(0, 0.1, 0)
	await wait(0.6)
	c["dwell"] = 30.0
	c["v"] = 0.0
	m.driver_does = "locks"
	th.near = {"car": c, "node": c["node"], "kind": "car"}
	await g._guard(th.take_vehicle)
	check(g.rides.mode == "" and c in t.cars and not p.frozen, "a locked door stays shut")
	m.driver_does = "out"
	c.erase("locked")
	c["dwell"] = 30.0
	c["v"] = 0.0
	g.city.nerve.always = "fight"
	p.global_position = th.door({"node": c["node"], "kind": "car"}) + c["node"].global_basis.x * 0.5 + Vector3(0, 0.1, 0)
	await wait(0.3)
	th.near = {"car": c, "node": c["node"], "kind": "car"}
	await g._guard(th.take_vehicle)
	check(g.rides.mode == "drive", "the next one is pulled out")
	for i in 60 * 20:
		await physics_frame
		if g.rides.mode == "drive":
			g.rides.car.speed = 0.0
		if g.fight.foe:
			break
	check(g.rides.mode == "" and g.fight.foe != null, "who does not drive off is pulled out by the owner")
	if g.fight.foe:
		g.fight._end("left")
	m.always = "off"
	g.city.nerve.always = ""
	# The dead and the badly hurt are not taken away while one looks at them.
	await wait(1.0)
	var view: Camera3D = root.get_viewport().get_camera_3d()
	var ahead: Vector3 = -view.global_basis.z * Vector3(1, 0, 1)
	man = await meet("man", LAWN)
	p.global_position = LAWN + Vector3(0, 0.1, 40)
	await wait(1.0)
	ahead = (-view.global_basis.z * Vector3(1, 0, 1)).normalized()
	man.global_position = view.global_position * Vector3(1, 0, 1) + ahead * 45.0
	man.busy = true
	g.city.harm.dead[g.actions.id_of(man)] = {"day": gs.day, "name": "Somebody", "mine": false, "how": "road"}
	g.city.harm.gone.append([man, 0.1])
	await wait(1.0)
	check(man.visible and not man.has_meta("dead"), "whoever lies in sight is not taken away")
	man.global_position = view.global_position * Vector3(1, 0, 1) - ahead * 45.0
	await wait(1.0)
	check(not man.visible, "only when nobody looks")

## Passers-by go somewhere else, so that a test does not hang on who walks past.
func _nobody_near(at: Vector3) -> void:
	for n: Node3D in current_scene.crowd.strangers:
		if n.global_position.distance_to(at) < 25.0 and not n.has_meta("post"):
			n.route = []
			n.global_position = Vector3(0, -20, 0)
			n.busy = true

## The longest straight road of the old city: [from, to].
func _long_road() -> Array:
	var Roads: GDScript = load("res://scripts/world/roads.gd")
	var best := []
	var long := 0.0
	for e: Array in Roads.edges():
		if Roads.open(e[0], e[1]) and not Roads.bridge(e[0], e[1]) and Roads.length(e[0], e[1]) > long and Roads.at(e[0]).length() < 260.0:
			long = Roads.length(e[0], e[1])
			best = [e[0], e[1]]
	return best
