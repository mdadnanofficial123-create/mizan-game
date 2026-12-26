extends Node
## Decides what happens when an everyday object is used. New objects need data, not code.

var game: Node3D

func prompt(p: Area3D) -> String:
	if p.info["kind"] == "rest" and PrayerClock.upcoming().is_empty():
		return ""
	return str(p.info["prompt_on"]) if p.on and p.info.has("prompt_on") else str(p.info["prompt"])

func use(p: Area3D) -> void:
	var d: Dictionary = p.info
	if d.has("sound"):
		game.sound.play(d["sound"])
	game.player.act(d.get("act", "interact"))
	match d["kind"]:
		"rest":
			await game._rest()
		"light":
			p.on = not p.on
			for l: OmniLight3D in p.lamps:
				l.visible = p.on
		"switch":
			p.on = not p.on
			p.screen.material_override = game.Kit.mat(Color("7fb7d6"), 0.3, false, 0.9) if p.on else game.Kit.mat(Color("23272c"), 0.3)
		"open":
			p.on = not p.on
			p.create_tween().tween_property(p.lid, "rotation:y", p.lid_angle if p.on else 0.0, 0.4).set_trans(Tween.TRANS_SINE)
			if p.on:
				_say(p)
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
			if await game.popup.ask(d["title"], d["text"], [d["buy"], d["leave"]]) == 0:
				GameState.record(d["title"], 0.0, 0.0, -int(d["price"]))
				GameState.remember(p.place_id, "paid", true, ["shopkeeper"])
				game.hud.show_toast(d["line"])

func _say(p: Area3D) -> void:
	var lines: Array = p.info["lines"]
	game.hud.show_toast(lines[p.next_line % lines.size()])
	p.next_line += 1
