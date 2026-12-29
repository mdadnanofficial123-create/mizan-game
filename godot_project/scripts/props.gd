extends Node
## Decides what happens when an everyday object is used. New objects need data, not code.

var game: Node3D

func prompt(p: Area3D) -> String:
	if p.info["kind"] == "rest" and PrayerClock.upcoming().is_empty():
		return ""
	if p.info["kind"] == "wudu" and GameState.wudu_learned and not GameState.wudu:
		return "Make wudu"
	if p.info["kind"] == "switch" and p.on and p.channel < game.world.tv["show"].NAMES.size() - 1:
		return "Change the channel"
	return str(p.info["prompt_on"]) if p.on and p.info.has("prompt_on") else str(p.info["prompt"])

func use(p: Area3D) -> void:
	var d: Dictionary = p.info
	if game.city.on and await _in_the_city(p):
		return
	if p.place_id in ["sink", "basin", "fountain"] and not (d["kind"] == "wudu" and GameState.wudu_learned and not GameState.wudu):
		await game.city.taps.use(p.place_id)
		_say(p)
		return
	if d.get("sound", "") == "water" or d["kind"] == "wudu":
		game.sound.water(true)
		get_tree().create_timer(1.8).timeout.connect(func() -> void: game.sound.water(false))
	else:
		game.sound.play({"light": "click", "switch": "click", "open": "latch", "wardrobe": "door_open", "daily": "page", "swing": "cloth"}.get(d["kind"], "cloth"))
	var door: bool = p.lid != null and d["kind"] in ["open", "wardrobe"]
	if not door:
		game.player.act(d.get("act", "interact"))
	if p.place_id == "desk":  # The schoolbooks are really taken up. The Qur'an gets an animation of its own later.
		await get_tree().create_timer(0.45, false).timeout
		await game.city.phone.read()
		_say(p)
		return
	var at := p.global_position
	at.y = clampf(at.y, game.player.global_position.y + 0.5, game.player.global_position.y + game.player.tall)
	if not door:
		game.player.touch(at)
	match d["kind"]:
		"rest":
			await game._rest()
		"light":
			p.on = not p.on
			for l: OmniLight3D in p.lamps:
				l.visible = p.on
		"switch":
			_television(p)
		"wudu":
			await _wash(p)
		"open":
			p.on = not p.on
			_swing(p, p.on)
			if p.glow:
				p.glow.visible = p.on
			if p.on:
				_say(p)
		"wardrobe":
			await _swing(p, true)
			await game.clothes.change()
			_swing(p, false)
		"look":
			_say(p)
		"swing":
			var t: Tween = p.create_tween().set_trans(Tween.TRANS_SINE)
			for a: float in [0.6, -0.5, 0.4, -0.3, 0.15, 0.0]:
				t.tween_property(p.lid, "rotation:x", a, 0.55)
		"daily":
			var used: Dictionary = GameState.steps.get_or_add("used_today", {})
			if used.has(p.place_id):
				game.hud.show_toast(d["again"])
				return
			used[p.place_id] = true
			GameState.record(d["label"], 0.0, float(d["barakah"]))
			GameState.remember(p.place_id, "used", true)
			game.hud.show_toast(d["line"])
		"buy":
			if GameState.coins < int(d["price"]):
				game.hud.show_toast(d["poor"])
				return
			if await game.popup.ask(d["title"], d["text"], [d["buy"], d["leave"]], game.popup.LAST) == 0:
				GameState.record(d["title"], 0.0, 0.0, -int(d["price"]))
				GameState.remember(p.place_id, "paid", true, ["shopkeeper"])
				game.hud.show_toast(d["line"])

## The door follows the hand: it moves once the hand is there.
func _swing(p: Area3D, wide: bool) -> void:
	var one: Node3D = game.player
	var first: Node3D = p.leaves[0]
	var was: bool = one.frozen
	if wide:  # A step up to it, a little beyond the edge that opens.
		var edge := first.to_global(edge_of(first))
		var out := first.get_parent_node_3d().global_basis.z
		var stand := edge + out * 0.42 + first.get_parent_node_3d().global_basis.x * -signf(first.wide) * (0.12 if p.leaves.size() == 1 else 0.0)
		await one.step_to(stand, atan2(edge.x - stand.x, edge.z - stand.z) if p.leaves.size() == 1 else atan2(-out.x, -out.z))
	else:
		one.set_frozen(true)
	one.act("cabinet_open" if wide else "cabinet_shut")
	one.touch(first.to_global(edge_of(first)), 0.3)
	await get_tree().create_timer(0.34, false).timeout
	if wide:
		for n: Node3D in p.inside:
			n.visible = true
	for i in p.leaves.size():  # One hand after the other.
		p.leaves[i].swing(1.0 if wide else 0.0)
		if i == 0:
			one.lead(first, edge_of(first))
		if i < p.leaves.size() - 1:
			await get_tree().create_timer(0.16, false).timeout
	await p.leaves[-1].arrived
	if not was and one.frozen and not one.down:
		one.set_frozen(false)
	if not wide and not p.on:
		for n: Node3D in p.inside:
			n.visible = absf(p.leaves[0].rotation.y) > 0.02

## Where a hand takes this leaf: the edge away from the hinge, in front, as high as a hand is.
func edge_of(leaf: Node3D) -> Vector3:
	if not leaf.has_meta("edge"):
		var box := AABB()
		for m: MeshInstance3D in leaf.find_children("*", "MeshInstance3D", true, false):
			var its := leaf.global_transform.affine_inverse() * m.global_transform * m.get_aabb()
			box = its if box.size == Vector3.ZERO else box.merge(its)
		leaf.set_meta("edge", Vector3(box.end.x - 0.05 if leaf.wide < 0.0 else box.position.x + 0.05, clampf(game.player.tall * 0.62, box.position.y + 0.1, box.end.y - 0.1), box.end.z))
	return leaf.get_meta("edge")

## In the open city food, water and stalls are real. Returns true when it has been dealt with.
func _in_the_city(p: Area3D) -> bool:
	match p.place_id:
		"fridge":
			game.sound.play("latch")
			await _swing(p, true)
			p.glow.visible = true
			if not game.city.promises.bring_home():
				await game.city.kitchen.fridge()
			_swing(p, false)
			p.glow.visible = false
			return true
		"stove":
			await game.city.kitchen.cook()
			return true
		"market_fruit", "market_dates", "market_sweets", "ice_cream":
			await game.city.trade.visit(p.place_id)
			return true
		"ducks":
			if game.city.feeding._food() == "":
				game.city.feeding.hint()
				return true
		"sink", "fountain":
			game.city.needs.add("water", 40.0)
		"home_books", "masjid_books":
			if game.actions.first_today("study"):
				GameState.practise("knowledge", 3.0)
				game.city.needs.add("stress", -8.0)
	return false

## First press turns it on, the next ones change channel, and the last turns it off.
func _television(p: Area3D) -> void:
	var tv: Dictionary = game.world.tv
	if not p.on:
		p.on = true
		p.channel = 0
	else:
		p.channel += 1
		p.on = p.channel < tv["show"].NAMES.size()
	tv["glow"].visible = p.on
	tv["show"].set_process(p.on)
	tv["view"].render_target_update_mode = SubViewport.UPDATE_ALWAYS if p.on else SubViewport.UPDATE_DISABLED
	if not p.on:
		tv["screen"].material_override = tv["dark"]
		return
	tv["show"].channel = p.channel
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tv["view"].get_texture()
	tv["screen"].material_override = m

## The basin at home works like the taps, once wudu has been learned.
func _wash(p: Area3D) -> void:
	if GameState.wudu_learned and not GameState.wudu:
		await game._wudu()
	else:
		_say(p)

func _say(p: Area3D) -> void:
	var lines: Array = p.info["lines"]
	game.hud.show_toast(lines[p.next_line % lines.size()])
	p.next_line += 1
