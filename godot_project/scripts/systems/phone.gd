extends Node
## The phone (P) and the notebook (J). Apps are added by other systems through `apps`.

var game: Node3D
var apps := {}  # Name: [note, action]. Filled by later systems.
var shooting := false

const Held := preload("res://scripts/world/held.gd")
const Postures := preload("res://scripts/world/postures.gd")

var held: Node3D  # The phone in the hand.
var pose_now := ""
var clip := ""  # The recording that plays while it is used.

func message(from: String, text: String, reply := {}) -> void:
	GameState.city.get_or_add("messages", []).push_front({"from": from, "text": text, "new": true, "day": GameState.day, "hour": PrayerClock.hour, "reply": reply})
	if GameState.city["messages"].size() > 30:
		GameState.city["messages"].resize(30)
	game.sound.play("note")
	game.hud.show_toast("Phone: a message from %s. P opens it." % from)

func unread() -> int:
	return GameState.city.get("messages", []).filter(func(m: Dictionary) -> bool: return m["new"]).size()

## The phone comes out of the pocket and is looked at, as recorded. `what`: phone_look, phone_shoot or phone_ear.
func take_out(what := "phone_look") -> void:
	var p: CharacterBody3D = game.player
	if p.swimming or p.ride or p.down or p.carrying or game.rides.mode != "" or not p.ladder.is_empty():
		return
	var fresh := held == null
	if fresh:
		held = Held.phone(p.model)
		game.sound.play("cloth", null, -8.0)
	pose_now = what
	clip = _clip_for() if what == "phone_look" else ""
	if clip == "":
		held.visible = true
		held.transform = Held.in_palm(p.model)
		_pose(what, 0.45)
		return
	Postures.stop(p.model)
	p.anim.speed_scale = 1.0
	held.transform = Held.lies(p.model, clip)
	if fresh and p.seat.is_empty():
		p.anim.set_blend_time("phone_out", clip, 0.35)
		p.anim.play("phone_out", 0.2)
		p.anim.queue(clip)
		held.visible = false
		var h := held
		get_tree().create_timer(Held.DRAWN, false).timeout.connect(func() -> void:
			if is_instance_valid(h):
				h.visible = true)
	else:
		p.alive.flow(0.4)
		p.anim.play(clip, 0.0)

## The recorded way to use it, on the feet or on the seat of this moment. Empty: only the pose is there.
func _clip_for() -> String:
	var p: CharacterBody3D = game.player
	if p.seat.is_empty():
		return "phone_use" if ["phone_out", "phone_use", "phone_away"].all(func(id: String) -> bool: return p.anim.has_animation(id)) else ""
	return Held.phone_on_seat(p.model, _seat_pose())

func _seat_pose() -> Dictionary:
	var p: CharacterBody3D = game.player
	var id := str(p.seat.get("pose", "bench"))
	return Postures.seated(id, p.seat["high"], p.tall)[0] if p.seat.has("high") else Postures.pose(id)

func _pose(what: String, seconds: float) -> void:
	var p: CharacterBody3D = game.player
	if not p.seat.is_empty() and p.seat.has("high"):
		Postures.take(p.model, Postures.on_seat(what, p.seat["high"], p.tall), seconds)
	elif not p.seat.is_empty():
		Postures.apply(p.model, what, seconds, str(p.seat.get("pose", "bench")))
	else:
		Postures.apply(p.model, what, seconds, "at_ease")

func put_away() -> void:
	if held == null:
		return
	var p: CharacterBody3D = game.player
	if pose_now == "phone_shoot":
		p.set_frozen(false)
	pose_now = ""
	var h := held
	held = null
	var by_hand: bool = clip != "" and p.seat.is_empty()
	clip = ""
	if by_hand and p.anim.current_animation in ["phone_use", "phone_out"]:
		p.anim.play("phone_away", 0.2)
		p.anim.set_blend_time("phone_away", "idle", 0.3)
		p.anim.queue("idle")
		p.action_time = p.anim.get_animation("phone_away").length - 0.1
	elif not p.seat.is_empty():
		Postures.take(p.model, _seat_pose(), 0.4)
	elif not by_hand:
		_pose("at_ease", 0.35)
	get_tree().create_timer(Held.GONE if by_hand else 0.28, false).timeout.connect(func() -> void: Held.drop(h))
	if p.seat.is_empty():
		await get_tree().create_timer(0.38, false).timeout
		if held == null and p.anim.current_animation == "":
			p.anim.play("carry" if p.carrying else "idle", 0.2)

func open() -> void:
	# Standing still comes first. Later it would undo the pose of the hand.
	var p: CharacterBody3D = game.player
	var was: bool = p.frozen
	p.set_frozen(true)
	take_out()
	game.sheet.skin = "phone"
	await _screen()
	game.sheet.skin = ""
	game.sheet.skins["phone"].hide()
	if not was and not shooting and game.rides.mode in ["", "bike"]:
		p.set_frozen(false)
	if not shooting:
		await put_away()

func _screen() -> void:
	while true:
		var n := unread()
		var rows := [{"text": "Messages", "note": "%d new" % n if n > 0 else "Nothing new", "badge": n}, {"text": "Map", "note": "The whole city"}, {"text": "Camera", "note": "%d photos taken" % int(GameState.city.get("photos", 0))},
			{"text": "Weather", "note": "%s now" % game.weather.KINDS[game.weather.now]["name"]}, {"text": "Prayer times and calendar", "note": game.city.date_text()}, {"text": "Scroll for a while", "note": "%.1f hours this week" % float(GameState.city.get("screen", 0.0))}]
		for a: String in apps:
			rows.append({"text": a, "note": apps[a][0].call() if apps[a][0] is Callable else apps[a][0], "badge": game.city.law.fines.size() if a == "Fines" else 0})
		var i: int = await game.sheet.open("Phone", "%s     %d coins" % [game.city.date_text(), GameState.coins], rows, "home")
		if i < 0:
			return
		match i:
			0: await _messages()
			1:
				game.hud.city.visible = true
				return
			2:
				shooting = true
				_camera.call_deferred()
				return
			3: await _forecast()
			4: await _calendar()
			5:
				await _scroll()
				return
			_:
				if await apps[rows[i]["text"]][1].call():
					return

func _messages() -> void:
	while true:
		var list: Array = GameState.city["messages"]
		var i: int = await game.sheet.open("Messages", "" if list.size() > 0 else "Nobody has written yet.", list.map(func(m: Dictionary) -> Dictionary: return {"text": str(m["from"]), "note": str(m["text"]).left(64) + ("..." if str(m["text"]).length() > 64 else ""), "new": m["new"]}), "messages")
		if i < 0:
			return
		var m: Dictionary = list[i]
		m["new"] = false
		var answers: Array = m["reply"].get("answers", []) if m["reply"] is Dictionary else []
		var pick: int = await game.sheet.open(m["from"], _thread(m), (answers if answers.size() > 0 else ["Close"]).map(func(a: String) -> Dictionary: return {"text": a}), "chat")
		if pick >= 0 and answers.size() > 0:
			var r: Dictionary = m["reply"]
			m["reply"] = {}
			m["said"] = answers[pick]
			await game.city.replied(r, pick)

## Everything this person wrote and what was answered, the oldest first.
func _thread(m: Dictionary) -> String:
	var out: Array[String] = []
	var all: Array = GameState.city["messages"].filter(func(o: Dictionary) -> bool: return o["from"] == m["from"])
	all.reverse()
	for o: Dictionary in all:
		out.append("<" + str(o["text"]).replace("\n", " "))
		if o.has("said"):
			out.append(">" + str(o["said"]))
		if is_same(o, m):
			break
	return "\n".join(out)

func _forecast() -> void:
	game.sheet.skins["phone"].weather = game.weather.now
	await game.sheet.open("Weather", "%s now, and likely to change around %s.\n%s" % [game.weather.KINDS[game.weather.now]["name"], PrayerClock.clock_text(minf(game.weather.until, 23.0)), {"rain": "Roads are slippery. Take an umbrella.", "storm": "Stay off the water and drive slowly.", "fog": "Hard to see far ahead.", "hot": "Drink more than you think you need.", "windy": "A good day for kites, and a bad one for umbrellas."}.get(game.weather.now, "A fine day to be outside.")], [{"text": "Close"}], "weather")

func _calendar() -> void:
	var rows := []
	for p: Dictionary in PrayerClock.PRAYERS:
		rows.append({"text": p["name"], "note": "Prayed" if GameState.prayed.has(p["id"]) else "until " + PrayerClock.clock_text(p["end"]), "right": PrayerClock.clock_text(p["start"])})
	var owed: Array = GameState.city.get("qada", [])
	await game.sheet.open("Prayer times", game.city.date_text() + ("" if owed.is_empty() else "\n%d missed prayers to make up. Use a prayer mat when no prayer is due." % owed.size()), rows)

## Half an hour that was meant to be five minutes.
func _scroll() -> void:
	PrayerClock.advance(0.5)
	game.city.needs.pass_time(0.5)
	GameState.city["screen"] = float(GameState.city.get("screen", 0.0)) + 0.5
	game.city.needs.add("stress", -6.0 if float(GameState.city["screen"]) < 3.0 else 5.0)
	game.city.needs.add("energy", -3.0)
	game.hud.comment(["Half an hour is gone. You cannot name one thing you saw.", "A stranger's holiday, an argument, a cat. Half an hour.", "You put the phone down more tired than you picked it up."].pick_random())

# --- Camera ------------------------------------------------------------------

func _camera() -> void:
	shooting = true
	game.player.set_frozen(true)
	take_out("phone_shoot")
	game.hud.comment("Left mouse takes a photo. Esc puts the camera away.")
	await get_tree().create_timer(1.8, false).timeout
	game.hud.toast_box.hide()

func _unhandled_input(event: InputEvent) -> void:
	if not shooting:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		shooting = false
		put_away()
	elif event.is_action_pressed("strike") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		get_viewport().set_input_as_handled()
		snap()

func snap() -> void:
	shooting = false
	game.get_node("UI").visible = false
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute("user://photos")
		get_viewport().get_texture().get_image().save_jpg("user://photos/photo_%d.jpg" % int(Time.get_unix_time_from_system()))
	game.get_node("UI").visible = true
	GameState.city["photos"] = int(GameState.city.get("photos", 0)) + 1
	GameState.practise("photography", 1.0)
	game.sound.play("click")
	put_away()
	await game.city.photographed()

# --- Reading -----------------------------------------------------------------

## The player reads in a book for some moments, on the feet or on the seat, and turns a page. Walking off ends it. False when it cannot be.
func read(seconds := 5.2) -> bool:
	var p: CharacterBody3D = game.player
	if held or p.swimming or p.ride or p.down or p.carrying or game.rides.mode != "" or not p.ladder.is_empty():
		return false
	var was: bool = p.frozen
	p.set_frozen(true)
	var id := Held.reading(p.model, {} if p.seat.is_empty() else _seat_pose(), p.seat.has("table"))
	if id != "":
		var book := Held.book(p.model, id)
		Postures.stop(p.model)
		p.anim.speed_scale = 1.0
		p.alive.flow(0.45)
		p.anim.play(id, 0.0)
		game.sound.play("cloth", null, -10.0)
		var heard := false
		var time := 0.0
		while time < seconds and p.anim.current_animation == id and not (game.scene.on and game.scene.skipped):
			await get_tree().process_frame
			time += get_process_delta_time()
			if time > 0.8 and Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.3:
				break
			Held.leaf(book, p.anim.current_animation_position)
			if not heard and Held.turn_of(p.anim.current_animation_position) > 0.3:
				heard = true
				game.sound.play("cloth", null, -14.0, 1.6)
		Held.drop(book)
		if p.anim.current_animation == id:
			if p.seat.is_empty():
				p.anim.play("idle", 0.3)
			else:
				Postures.take(p.model, _seat_pose(), 0.4)
	if not was:
		p.set_frozen(false)
	return id != ""

# --- Notes -------------------------------------------------------------------

## The journal. Three spreads of an open book, turned with the tabs below.
func notes() -> void:
	game.sheet.skin = "book"
	var at := 0
	while at >= 0:
		var rows: Array = [_journal_today, _journal_deeds, _journal_self][at].call()
		for t: String in JOURNAL:
			rows.append({"text": t, "kind": "turn"})
		var i: int = await game.sheet.open(JOURNAL[at], "%s, %s" % [game.city.date_text(), PrayerClock.clock_text(PrayerClock.hour)], rows)
		at = i - (rows.size() - JOURNAL.size()) if i >= 0 else -1
	game.sheet.skin = ""
	game.sheet.skins["book"].hide()

const JOURNAL := ["Promises and news", "What you did", "How you are"]

func _journal_today() -> Array:
	var rows := [{"text": "Promises", "kind": "head"}]
	for p: Dictionary in game.city.promises.list():
		rows.append({"text": "Promise to " + str(p["name"]), "note": game.city.promises.line(p), "kind": "task", "late": int(p["day"]) == GameState.day})
	if rows.size() == 1:
		rows.append({"text": "Nobody is waiting for you.", "kind": "plain"})
	rows.append({"text": "Prayers today", "kind": "head"})
	for p: Dictionary in PrayerClock.PRAYERS:
		rows.append({"text": p["name"], "note": "%s to %s" % [PrayerClock.clock_text(p["start"]), PrayerClock.clock_text(p["end"])], "kind": "task", "done": GameState.prayed.has(p["id"])})
	rows.append({"text": "Heard and noticed", "kind": "head", "page": 1})
	for l: Dictionary in GameState.city.get("leads", []):
		rows.append({"text": l["title"], "note": l["text"], "page": 1})
	if GameState.city.get("leads", []).is_empty():
		rows.append({"text": "Nothing yet. Talk to people and keep your eyes open.", "page": 1})
	return rows

func _journal_deeds() -> Array:
	var deen: float = HonorManager.honor_score
	var rows := [{"text": "Where you stand", "kind": "head"},
		{"text": "Deen %+d" % int(deen), "kind": "gauge", "share": (deen + 100.0) / 200.0, "color": "2f8a80"},
		{"text": "Barakah %d" % int(GameState.barakah), "kind": "gauge", "share": GameState.barakah / 100.0, "color": "c9922e"},
		{"text": "Good, by Allah's leave", "kind": "head"}, {"text": "To put right", "kind": "head", "page": 1}]
	var many := [0, 0]
	for i in range(GameState.ledger.size() - 1, -1, -1):
		var e: Dictionary = GameState.ledger[i]
		var side := 0 if e["good"] else 1
		if many[side] < (11 if side == 0 else 14):
			many[side] += 1
			rows.append({"text": e["label"], "note": "Put right" if e.get("repaired", false) else "", "page": side, "kind": "good" if side == 0 else "slip"})
	if many[0] == 0:
		rows.append({"text": "The first page is still white."})
	if many[1] == 0:
		rows.append({"text": "Nothing written here. Alhamdulillah.", "page": 1})
	else:
		rows.append({"text": "The door of tawbah is open.", "note": "Ask forgiveness, and make it good with the people it touched.", "page": 1})
	return rows

func _journal_self() -> Array:
	var c := GameState.city
	var rows := [{"text": "Your body", "kind": "head"}]
	for q: Array in [["Health", game.city.body.health, "b8443c"], ["Stamina", game.city.body.stamina * 100.0, "5f8f4a"]]:
		rows.append({"text": q[0], "kind": "gauge", "share": float(q[1]) / 100.0, "color": q[2]})
	var ph: Node = game.city.physique
	rows.append({"text": "%s, %d kg" % [ph.words(), roundi(ph.weight())], "note": "Food and drink heal. Training after a meal builds muscle, and eating too much adds fat. Sleep and rest make your breath last longer."})
	for q: Array in [["Fat", ph.fat, "c9a24a"], ["Muscle", ph.muscle, "8a4a3a"]]:
		rows.append({"text": q[0], "kind": "gauge", "share": float(q[1]) / 100.0, "color": q[2]})
	rows.append({"text": "Where your money came from", "kind": "head"})
	var inc: Dictionary = c["income"]
	for q: Array in [["Clean", "clean"], ["Doubtful", "doubtful"], ["Wrong", "wrong"]]:
		rows.append({"text": "%s: %d coins" % [q[0], int(inc[q[1]])], "kind": "good" if q[1] == "clean" else "slip"})
	rows.append({"text": "What you can do", "kind": "head", "page": 1})
	var any := false
	for id: String in game.city.SKILLS:
		if GameState.skill(id) > 0:
			any = true
			rows.append({"text": game.city.SKILLS[id], "kind": "level", "level": GameState.skill(id), "page": 1})
	if not any:
		rows.append({"text": "Nothing special yet. Skills grow by doing.", "page": 1})
	return rows
