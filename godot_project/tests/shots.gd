extends SceneTree
## Dev tool that renders set views. Env: SHOT_DIR, GROUP (menu, play, indoors, salah, map, street, district, inside, people, rides, acts, deeds, khushu, anger, sport, faith, life, fps), GENDER.
## godot --path godot_project -s tests/shots.gd
var dir := OS.get_environment("SHOT_DIR")
var cam: Camera3D
func snap(n: String) -> void:
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(dir + "/" + n + ".png")
func wait(s: float) -> void:
	await create_timer(s).timeout
func ChapterManagerRef() -> Node:
	return root.get_node("ChapterManager")
func look(from: Vector3, to: Vector3) -> void:
	cam.position = from
	cam.look_at(to)
func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	var clock := root.get_node("PrayerClock")
	var gender := OS.get_environment("GENDER") if OS.has_environment("GENDER") else "boy"
	var group := OS.get_environment("GROUP")
	gs.save_path = "user://test_shots_%s%s.json" % [group, gender]
	gs.new_life({"gender": gender})
	if group == "menu":
		change_scene_to_file("res://scenes/main_menu.tscn")
		await wait(1.0)
		await snap("menu")
		current_scene._show("form")
		current_scene._pick_gender("girl")
		await wait(0.4)
		await snap("form")
		current_scene._pick_gender("boy")
		current_scene._open_looks(false, "form")
		current_scene._pick_look("skin", "#a9714a")
		current_scene._pick_look("top", "#3d86b3")
		current_scene._pick_look("hairstyle", "curly")
		await wait(1.2)
		await snap("look_boy")
		current_scene._explore_look("girl")
		await wait(0.8)
		await snap("look_woman")
		change_scene_to_file("res://scenes/birth.tscn")
		await wait(8.0)
		await snap("birth")
		quit()
		return
	if group in ["living", "world", "streets", "events", "work", "play7"]:
		gs.start_exploring(gender)
	change_scene_to_file("res://scenes/courtyard.tscn")
	await wait(4.5)
	var g := current_scene
	clock.running = false
	clock.hour = 10.0
	g.hud.hide_lines()
	cam = Camera3D.new()
	g.add_child(cam)
	cam.current = true
	if group == "play":
		cam.current = false
		g.player.get_node("SpringArm3D/Camera3D").current = true
		g.player.global_position = Vector3(2, 0.1, 2)
		g.player.yaw = -0.5
		g.hud.toast_box.hide()
		await wait(0.5)
		await snap("p_walk")
		g.player.global_position = Vector3(-14.4, 0.1, 14.2)
		g.player.yaw = PI + 0.5
		g._guard(g._talk.bind("yusuf"))
		await wait(0.6)
		await snap("p_talk")
		g.popup.choose(0)
		await wait(0.4)
		g.player.global_position = Vector3(-14, 0.1, -7.6)
		g.player.yaw = 0.2
		await wait(0.6)
		await snap("p_door")
		g.world.doors["door_home"].toggle()
		await wait(0.7)
		await snap("p_door_open")
		g.missions.run(ChapterManagerRef().find_task("m1_honest_lost_item"))
		await wait(0.4)
		await snap("p_choice")
		g.popup.choose(0)
		await wait(0.3)
		gs.wudu = true
		clock.hour = 12.4
		g._guard(g._pray.bind("carpet", clock.due()))
		await wait(2.4)
		for i in 5:
			await wait(0.9)
			if i in [2, 4]:
				await snap("p_salah%d" % i)
			g.salah.advanced.emit()
		for i in 5:
			await wait(0.1)
			g.salah.advanced.emit()
		await wait(1.5)
		gs.record("Prayed Fajr", 5.0)
		gs.record("The broken flower pot: Say the cat did it", -15.0, -5.0)
		g._review()
		await wait(0.4)
		await snap("p_review")
		quit()
		return
	if group == "indoors":
		cam.current = false
		g.player.get_node("SpringArm3D/Camera3D").current = true
		await wait(0.8)
		await snap("p_morning")
		g.hud.toast_box.hide()
		for v: Array in [["p_living", Vector3(-14.5, 0.1, -12.5), 1.2], ["p_bedroom", Vector3(-20.5, 0.1, -16.5), 0.6], ["p_shop", Vector3(12, 0.1, 10.5), 2.6]]:
			g.player.global_position = v[1]
			g.player.yaw = v[2]
			await wait(1.2)
			await snap(v[0])
		gs.wudu = true
		clock.hour = 12.4
		g._guard(g._pray.bind("home_mat", clock.due()))
		await wait(3.2)
		await snap("p_home_prayer")
		quit()
		return
	if group == "salah":
		g.hud.visible = false
		var rows: Array = g._line_up("carpet")
		g.player.set_frozen(true)
		look(Vector3(23.6, 1.7, -13.6), Vector3(18.8, 0.7, -17.6))
		if gender == "girl":
			look(Vector3(22.5, 1.6, -11.9), Vector3(18.8, 0.7, -15.0))
		for p: String in ["takbir", "qiyam", "ruku", "sujud", "sit", "salam_right"]:
			for b: Node3D in rows:
				g.Postures.apply(b.model, p, 0.1)
			await wait(0.35)
			await snap("%s_%s" % [gender, p])
		quit()
		return
	g.hud.visible = false
	if group == "life":
		g.hud.visible = false
		var cat: Node3D = get_nodes_in_group("interactable").filter(func(n: Node3D) -> bool: return n.place_id == "cat")[0]
		cat.set_physics_process(false)
		look(cat.global_position + Vector3(0.75, 0.5, 0.75), cat.global_position + Vector3(0, 0.18, 0))
		await wait(0.3)
		await snap("l_cat")
		g.player.global_position = g.football.MIDDLE + Vector3(3, 0.1, 4)
		await wait(4.0)
		look(g.football.MIDDLE + Vector3(9, 3.2, 11), g.football.MIDDLE + Vector3(0, 0.6, 0))
		await wait(1.0)
		await snap("l_ball")
		cam.current = false
		g.player.get_node("SpringArm3D/Camera3D").current = true
		g.player.global_position = Vector3(-8.9, 0.1, -18.2)
		gs.wudu_learned = true
		g._guard(g._wudu)
		await wait(3.6)
		await snap("l_home")
		quit()
		return
	if group == "acts":
		cam.current = false
		g.player.get_node("SpringArm3D/Camera3D").current = true
		g.hud.toast_box.hide()
		var p: CharacterBody3D = g.player
		p.pitch = -0.15
		p.spring_arm.closer = 0.9
		for a: Array in [["a_sofa", Vector3(-17.4, 0.1, -12.9), PI + 0.7], ["a_chair", Vector3(-16.6, 0.1, -17.9), 0.6 + PI], ["a_bench", Vector3(-19.4, 0.1, 12.0), PI + 0.8], ["a_free", Vector3(-13.6, 0.1, 24.4), PI / 2 + 0.8]]:
			p.stand_up()
			p.global_position = a[1]
			await wait(0.3)
			p.sit(g.seats.nearest(2.5))
			p.yaw = a[2]
			await wait(1.1)
			await snap(a[0])
		p.stand_up()
		quit()
		return
	if group == "khushu":
		cam.current = false
		g.player.get_node("SpringArm3D/Camera3D").current = true
		g.hud.visible = true
		g.hud.toast_box.hide()
		gs.wudu = true
		clock.hour = 12.3
		g.crowd.call_to_prayer()
		clock.hour = 12.4
		g._guard(g._pray.bind("carpet", clock.due()))
		while not g.salah.active:
			await process_frame
		for i in 14:
			await wait(1.9)
			if i in [0, 1, 2, 4, 5, 13]:
				await snap("k_%s%d" % ["g" if gender == "girl" else "", i])
			g.salah.advanced.emit()
			if i == 6:
				await wait(0.35)
				await snap("k_rise")
		quit()
		return
	if group == "living":
		var p: CharacterBody3D = g.player
		cam.current = false
		p.get_node("SpringArm3D/Camera3D").current = true
		p.global_position = Vector3(-13, 0.1, -16.8)
		p.yaw = 0.4
		gs.city["energy"] = 20.0
		gs.city["food"] = 8.0
		g.city.promises.make("mother", "Mother", "Bring bread and milk home", "bring", {"items": ["bread", "milk"]})
		await wait(0.6)
		g._guard(g.city.bag.open)
		await wait(0.4)
		await snap("l_bag")
		g.sheet.choose(-1)
		await wait(0.3)
		g._guard(g.city.kitchen.cook)
		await wait(0.4)
		await snap("l_cook")
		g.sheet.choose(0)
		await wait(0.9)
		await snap("l_steady")
		g.hands.ended.emit()
		await wait(0.3)
		g.popup.choose(2)
		await wait(0.3)
		g._guard(g.city.phone.open)
		await wait(0.4)
		await snap("l_phone")
		quit()
		return
	if group == "nature":
		var p: CharacterBody3D = g.player
		g.hud.toast_box.hide()
		g.hud.hide()
		g.nature.wind = Vector3(0.8, 1.2, 0.5)
		p.global_position = Vector3(-19, 0.1, 17)
		look(Vector3(-13, 1.5, 24), Vector3(-22, 1.2, 14))
		await wait(1.0)
		await snap("n_park")
		look(Vector3(-17.5, 0.6, 18.4), Vector3(-19, 0.3, 17))
		await wait(0.3)
		await snap("n_grass")
		p.global_position = Vector3(-10, 0.1, 98)
		look(Vector3(-4, 1.8, 97), Vector3(-14, -0.6, 110))
		await wait(0.8)
		await snap("n_river")
		p.global_position = Vector3(-10, 0.3, 111)
		p.yaw = PI
		await wait(1.2)
		look(Vector3(-7.5, 0.9, 110), p.global_position + Vector3(0, 0.6, 0))
		await snap("n_tread")
		var e := InputEventKey.new()
		e.physical_keycode = KEY_W
		e.pressed = true
		Input.parse_input_event(e)
		await wait(1.4)
		look(p.global_position + Vector3(2.2, 1.6, 0.6), p.global_position + Vector3(0, 0.8, 0.6))
		await snap("n_swim")
		e.pressed = false
		Input.parse_input_event(e)
		look(Vector3(-28, 1.6, 74), Vector3(-19, 0.2, 64))
		await wait(0.4)
		await snap("n_pond")
		p.global_position = Vector3(3, 0.1, 8)
		g.weather.set_to("rain", true)
		g.nature.wet = 1.0
		look(Vector3(4.2, 1.7, 9.5), Vector3(-6, 0.8, -4))
		await wait(2.5)
		await snap("n_rain")
		clock.hour = 20.5
		g.weather.set_to("storm", true)
		g.nature.wet = 1.0
		await wait(2.0)
		await snap("n_storm")
		clock.hour = 6.3
		g.weather.set_to("fog", true)
		await wait(1.0)
		await snap("n_fog")
		quit()
		return
	if group == "deeds":
		var p: CharacterBody3D = g.player
		var lawn := Vector3(-60, 0.02, 57)
		var bring := func(type: String, at: Vector3) -> Node3D:
			var n: Node3D = g.crowd.strangers.filter(func(o: Node3D) -> bool: return o.get_meta("type") == type and not o.has_meta("post"))[0]
			n.crossing = null
			n.route = []
			n.visible = true
			n.global_position = at
			n.settle_down()
			return n
		g.hud.toast_box.hide()
		p.global_position = lawn + Vector3(0, 0.1, 1.2)
		p.face(lawn)
		var boy: Node3D = bring.call("boy", lawn)
		var man: Node3D = bring.call("man", lawn + Vector3(6, 0, 0))
		look(lawn + Vector3(2.3, 1.1, 0.9), lawn + Vector3(0, 0.75, 0.5))
		await wait(0.5)
		g._guard(g.actions.open)
		await wait(0.3)
		g.actions.wheel._point(g.actions.wheel.size / 2.0 + Vector2(100, -60))
		await wait(0.1)
		await snap("d_wheel")
		g.actions.wheel.picked.emit("")
		await wait(0.2)
		for a: Array in [["shake", boy, 1.2], ["hug", boy, 1.5], ["shake", man, 1.2], ["comfort", boy, 1.3]]:
			gs.change_trust(g.actions.id_of(a[1]), 5.0)
			var c: Vector3 = a[1].global_position
			p.global_position = c + Vector3(0, 0.1, 1.2)
			look(c + Vector3(2.1, 1.2, 0.9), c + Vector3(0, 0.75, 0.4))
			g._guard(g.actions.perform.bind(a[0], a[1]))
			await wait(a[2])
			await snap("d_%s_%s" % [a[0], a[1].get_meta("type")])
			await wait(2.5)
		p.sit({"pos": p.global_position, "yaw": 0.6, "pose": "ground"})
		look(p.global_position + Vector3(1.4, 1.0, 1.8), p.global_position + Vector3(0, 0.4, 0))
		await wait(0.9)
		await snap("d_ground")
		quit()
		return
	if group == "sport":
		var p: CharacterBody3D = g.player
		var s: Node = g.sport
		g.hud.toast_box.hide()
		look(s.RING + Vector3(3.6, 1.9, 2.6), s.RING + Vector3(0, 0.7, 0))
		await wait(0.5)
		g._guard(s.wrestle)
		await wait(0.3)
		g.popup.choose(0)
		await wait(2.4)
		await snap("s_wrestle")
		for i in 60:
			await wait(0.3)
			if g.popup.visible:
				break
		await snap("s_down")
		g.popup.choose(0)
		await wait(4.0)
		cam.current = false
		p.get_node("SpringArm3D/Camera3D").current = true
		g._guard(s.race)
		await wait(0.3)
		g.popup.choose(0)
		await wait(3.6)
		await snap("s_race")
		quit()
		return
	if group == "anger":
		gs.start_exploring("boy")
		reload_current_scene()
		await wait(5.0)
		g = current_scene
		clock.running = false
		clock.hour = 10.0
		var p: CharacterBody3D = g.player
		g.hud.toast_box.hide()
		var c := Vector3(-60, 0.02, 57)
		cam = Camera3D.new()
		g.add_child(cam)
		cam.current = true
		look(c + Vector3(2.9, 1.7, 1.6), c + Vector3(0, 0.95, 0.5))
		var of := func(type: String) -> Node3D: return g.crowd.strangers.filter(func(o: Node3D) -> bool: return o.get_meta("type") == type and not o.has_meta("post"))[0]
		var bad: Node3D = of.call("worker")
		bad.route = []
		bad.crossing = null
		bad.global_position = c
		bad.rotation.y = 0.0
		g.fight.begin(bad, of.call("elder"))
		p.global_position = c + Vector3(-2.0, 0.1, 0.4)
		p.face(c)
		await wait(0.9)
		await snap("x_trouble")
		p.global_position = c + Vector3(0, 0.1, 1.1)
		g.fight._turn_on_player()
		of.call("elder").global_position = c + Vector3(-3, 0, -2)
		p.face(c)
		g.fight.next = 0.1
		await wait(0.55)
		await snap("x_attack")
		g.fight.next = 9.0
		await wait(1.2)
		p.face(bad.global_position)
		p.act("blocking")
		await wait(0.2)
		await snap("x_block")
		await wait(0.8)
		p.face(bad.global_position)
		p.act("strike")
		await wait(0.26)
		await snap("x_strike")
		await wait(0.7)
		g._guard(g.fight._holding.bind(bad))
		await wait(1.0)
		await snap("x_hold")
		await wait(1.5)
		if g.fight.foe == null:
			g.fight._engage(bad, true, 1)
		p.global_position = bad.global_position + Vector3(0, 0, 1.0)
		p.face(bad.global_position)
		g.fight._hit("strike")
		await wait(1.3)
		await snap("x_down")
		quit()
		return
	if group == "faith":
		g.hud.visible = false
		for v: Array in [["f_front", Vector3(17.5, 2.0, -3.4), Vector3(19, 2.6, -14)], ["f_hall", Vector3(19.6, 2.1, -12.2), Vector3(19, 1.7, -22)], ["f_mihrab", Vector3(17.2, 1.6, -18.2), Vector3(20.2, 1.5, -22)], ["f_wudu", Vector3(6.0, 2.0, -10.6), Vector3(9.8, 0.9, -15)],
			["f_shop", Vector3(9.0, 2.2, 8.2), Vector3(14, 0.9, 13)], ["f_counter", Vector3(13.4, 1.7, 10.6), Vector3(17.2, 1.2, 11.6)], ["f_station", Vector3(20.6, 1.7, 5.4), Vector3(23, 1.1, 9)], ["f_cat", Vector3(-26.0, 0.6, 14.8), Vector3(-27, 0.15, 13.6)]]:
			look(v[1], v[2])
			await wait(0.4)
			await snap(v[0])
		cam.current = false
		g.player.get_node("SpringArm3D/Camera3D").current = true
		g.player.global_position = Vector3(7.8, 0.1, -14)
		gs.wudu_learned = true
		g.hud.visible = true
		g.hud.toast_box.hide()
		g._guard(g._wudu)
		await wait(0.9)
		await snap("w_1")
		for s: Array in [[3.0, "w_2"], [2.4, "w_3"], [3.0, "w_4"], [6.6, "w_5"], [1.3, "w_6"]]:
			await wait(s[0])
			await snap(s[1])
		quit()
		return
	if group == "rides":
		cam.current = false
		g.player.get_node("SpringArm3D/Camera3D").current = true
		g.hud.toast_box.hide()
		await g.rides.ride_bike()
		g.player.global_position = Vector3(-8, 0.1, -5)
		g.player.model.rotation.y = -PI / 2
		g.player.yaw = 0.7
		g.player.pitch = -0.15
		g.player.spring_arm.closer = 0.9
		g.player.ride_speed = 5.0
		for i in 40:
			g.player.ride_speed = 5.0
			await physics_frame
		await snap("r_bike")
		g.rides.leave_bike()
		g.player.spring_arm.closer = 0.75
		g.player.pitch = -0.1
		for o: String in ["everyday", "thobe", "sport", "eid"]:
			gs.outfit = o
			g.clothes.wear()
			g.player.model.rotation.y = 0.5
			g.player.yaw = 0.2
			await wait(0.7)
			await snap("r_" + o)
		gs.head_on = false
		g.clothes.wear()
		await wait(0.6)
		await snap("r_bare")
		g.player.global_position = g.world.Streets.stop_place(g.rides.at_stop("stop_home")) + Vector3(0, 0.1, 0)
		g._guard(g.rides.take_bus.bind("stop_home"))
		await wait(0.5)
		await snap("r_ask")
		g.popup.choose(0)
		await wait(6.0)
		await snap("r_bus")
		quit()
		return
	if group == "people":
		g.hud.visible = false
		var line: Array = g.crowd.strangers.filter(func(n: Node3D) -> bool: return not n.has_meta("post"))
		g.crowd.set_physics_process(false)
		for i in 16:
			var n: Node3D = line[i]
			n.visible = true
			n.settle_down()
			n.global_position = Vector3(-62 + (i % 8) * 0.95, 0.02, -62 if i < 8 else -63.6)
			n.rotation.y = 0.0
		look(Vector3(-58.7, 1.7, -57.4), Vector3(-58.7, 0.95, -62))
		await wait(0.4)
		await snap("people_row")
		look(Vector3(-61.2, 1.65, -60.3), Vector3(-60.6, 1.45, -62))
		await wait(0.2)
		await snap("people_close")
		g.crowd.set_physics_process(true)
		for n: Node3D in line:
			g.crowd._wander(n)
		clock.running = true
		look(Vector3(-7, 2.4, 9), Vector3(4, 1.0, -7))
		await wait(6.0)
		await snap("people_street")
		look(Vector3(47, 2.0, 7.0), Vector3(58, 1.2, 13))
		await wait(0.5)
		await snap("people_market")
		look(Vector3(-22.5, 1.6, 15), Vector3(-19.6, 0.7, 11.2))
		await wait(0.3)
		await snap("people_bench")
		clock.hour = 12.24
		await wait(48.0)
		look(Vector3(24, 2.2, -12.4), Vector3(18.4, 0.8, -17.5))
		await wait(0.5)
		await snap("people_masjid")
		quit()
		return
	if group == "streets":
		await motor_views(g)
		quit()
		return
	if group == "events":
		await event_views(g)
		quit()
		return
	if group == "fps":
		await fps(g)
		quit()
		return
	var sets := {
		"world": {"w_all": [Vector3(10, 330, 420), Vector3(0, 0, 40)], "w_old": [Vector3(-148, 3, -106), Vector3(-148, 3, -150)], "w_square": [Vector3(-139, 2.4, -138), Vector3(-160, 3, -156)], "w_roofs": [Vector3(-200, 7.5, -112), Vector3(-150, 4, -118)], "w_bazaar": [Vector3(-44, 2.2, -90), Vector3(-44, 2.6, -130)], "w_hall": [Vector3(-44, 1.9, -112), Vector3(-41, 2, -150)],
			"w_college": [Vector3(8, 3, -152), Vector3(22, 4, -186)], "w_down": [Vector3(140, 3, -120), Vector3(110, 12, -180)], "w_cityhall": [Vector3(158, 4, -128), Vector3(166, 5, -106)], "w_bank": [Vector3(107, 1.9, -51.5), Vector3(107, 1.2, -62)], "w_works": [Vector3(96, 4, 4), Vector3(125, 3, 24)], "w_garage": [Vector3(110, 2.2, 17), Vector3(104, 1, 27)],
			"w_west": [Vector3(-206, 4, -44), Vector3(-176, 2, -66)], "w_mosque": [Vector3(-104, 3, 4), Vector3(-120, 5, 22)], "w_archery": [Vector3(-170, 2.4, 80), Vector3(-180, 1, 50)], "w_garden": [Vector3(-100, 3, 82), Vector3(-120, 0, 60)], "w_docks": [Vector3(98, 5, 154), Vector3(150, 6, 138)], "w_boxes": [Vector3(150, 6, 170), Vector3(185, 3, 192)],
			"w_farm": [Vector3(-94, 5, 168), Vector3(-130, 2, 188)], "w_mill": [Vector3(40, 4, 166), Vector3(62, 6, 190)], "w_hill": [Vector3(10, 4, 222), Vector3(0, 9, 290)], "w_top": [Vector3(-6, 21, 296), Vector3(0, 5, 100)], "w_lake": [Vector3(-116, 5, 256), Vector3(-155, 0, 285)], "w_camp": [Vector3(150, 2.4, 268), Vector3(150, 1, 286)], "w_bridge": [Vector3(70, 8, 92), Vector3(90, 0, 130)]},
		"map": {"overview": [Vector3(0, 150, 95), Vector3(0, 0, 6)], "from_south": [Vector3(30, 30, 112), Vector3(-6, 0, 20)]},
		"district": {"garden": [Vector3(-60, 1.8, -43.5), Vector3(-64, 3, -60)], "clinic": [Vector3(6, 3, -44), Vector3(22, 3, -68)], "fuel": [Vector3(46, 2.4, -46), Vector3(64, 2, -62)], "school": [Vector3(-46, 2.6, -6), Vector3(-62, 1.6, -22)],
			"east": [Vector3(45, 2, -19.5), Vector3(70, 2, -20)], "houses": [Vector3(-82, 2.2, 6), Vector3(-66, 2, 14)], "market": [Vector3(47, 2.0, 9.6), Vector3(64, 1.4, 16)], "pitch": [Vector3(-43, 3, 52), Vector3(-64, 0, 68)],
			"pond": [Vector3(-33, 2.2, 74), Vector3(-18, 0.5, 64)], "library": [Vector3(8, 2.4, 47), Vector3(22, 3, 62)], "river": [Vector3(-20, 2, 95), Vector3(-50, 2, 110)], "junction": [Vector3(-34, 3.4, -33), Vector3(-42, 0.5, -42)]},
		"street": {"masjid": [Vector3(3, 2.6, 3.5), Vector3(18, 3.6, -14)], "home": [Vector3(-6, 2.6, 4), Vector3(-17, 3.6, -10)],
			"shops": [Vector3(5, 2.6, -4), Vector3(18, 2.4, 9)], "cars": [Vector3(8, 1.7, -0.5), Vector3(12, 0.8, 2.6)], "traffic": [Vector3(33.5, 2.4, 31), Vector3(41, 1.0, 14)], "west_end": [Vector3(-20, 1.7, 0.5), Vector3(-40, 2.5, -1)], "park": [Vector3(-6.4, 3.4, 10), Vector3(-20, 0.6, 20)], "roadworks": [Vector3(23, 2.2, 3), Vector3(30, 1.0, 0)]},
		"inside": {"living_room": [Vector3(-11.6, 2.3, -9.6), Vector3(-20, 0.6, -13)], "living_back": [Vector3(-20.8, 2.0, -13.9), Vector3(-16.6, 0.7, -9.6)], "prayer_corner": [Vector3(-20.3, 1.9, -9.6), Vector3(-23.6, 0.7, -13.8)],
			"bedroom": [Vector3(-18.0, 2.2, -14.9), Vector3(-22.8, 0.5, -19)], "wardrobe": [Vector3(-19.8, 1.7, -17.0), Vector3(-18.2, 1.0, -19.6)], "kitchen": [Vector3(-11.5, 2.2, -14.9), Vector3(-15.8, 0.8, -19.4)], "fridge": [Vector3(-12.5, 1.5, -17.6), Vector3(-11.7, 1.0, -19.4)],
			"bathroom": [Vector3(-10.7, 2.1, -16.2), Vector3(-8.2, 0.7, -19.2)], "shop_inside": [Vector3(17.2, 2.4, 8.2), Vector3(10.5, 0.8, 13)],
			"hall": [Vector3(19, 2.4, -11.8), Vector3(19, 1.2, -21)], "wudu": [Vector3(5.6, 1.9, -10.4), Vector3(10.4, 0.9, -15.6)]}}
	var views: Dictionary = sets[group]
	if group == "map":
		label_places(g)
		g.get_node("WorldEnvironment").environment.fog_enabled = false
		g.hud.visible = true
		g.hud.city.show()
		await wait(0.3)
		await snap("city_map")
		g.hud.city.hide()
		g.hud.visible = false
	if group == "inside":
		for id: String in ["tv", "fridge", "wardrobe"]:
			g.props.use(g.world.props[id])
		await wait(0.8)
	for k: String in views:
		look(views[k][0], views[k][1])
		await wait(0.4)
		await snap(k)
	if group == "street":
		clock.hour = 20.5
		look(Vector3(-5, 3.2, 8), Vector3(12, 3.6, -14))
		await wait(0.5)
		await snap("night")
		look(Vector3(0, 1.7, 12), Vector3(-3, 6, -30))
		await wait(0.3)
		await snap("night_street")
		clock.hour = 18.2
		look(Vector3(2, 2.4, 18), Vector3(8, 5, -14))
		await wait(0.3)
		await snap("dusk")
	quit()

func label_places(g: Node) -> void:
	var names := {"bed": "Home", "carpet": "Masjid", "wudu_area": "Wudu taps", "shop": "Shop", "water_station": "Water station",
		"cat_bowl": "Cats' corner", "toy": "Lost toy", "bench": "Bench", "worker": "Road worker", "sadaqah": "Charity box"}
	for id: String in names:
		var l: Label3D = g.Kit.label(g, names[id], g.world.places[id]["pos"] + Vector3({"shop": -5.0, "water_station": 7.0, "worker": 5.0, "wudu_area": -4.0, "sadaqah": 3.0}.get(id, 0.0), 14.5 if id in ["bed", "carpet", "shop"] else 4.0, {"shop": 3.0, "sadaqah": 3.0}.get(id, 0.0)), 72)
		l.no_depth_test = true
		l.fixed_size = true
		l.pixel_size = 0.0007

## Average and worst frame while turning on the spot at the busiest points. Run this group alone.
func fps(g: Node) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for at: Vector3 in [Vector3(0, 2, 1), Vector3(-8, 2, 6), Vector3(19, 2, -13), Vector3(55, 2, 40), Vector3(-39.5, 2, 45)]:
		for hour: float in [10.0, 20.5]:
			root.get_node("PrayerClock").hour = hour
			look(at, at + Vector3.FORWARD)
			await wait(0.5)
			var times := []
			var last := Time.get_ticks_usec()
			for i in 240:
				look(at, at + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 240.0))
				await process_frame
				times.append((Time.get_ticks_usec() - last) / 1000.0)
				last = Time.get_ticks_usec()
			times.sort()
			var total := 0.0
			for t: float in times:
				total += t
			print("FPS %s %02d:00  average %.0f  slowest 1%% %.0f  draw calls %d" % [at, int(hour), 240000.0 / total, 1000.0 / times[237], Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])

## Vehicles of every kind, driving, and the map of the wide city.
func motor_views(g: Node) -> void:
	var gs := root.get_node("GameState")
	root.get_node("PrayerClock").hour = 10.0
	var x := 0
	for kind: String in ["family", "van", "pickup", "motorbike"]:
		var s: Dictionary = g.city.garage.new_state(kind, ["4f7a8c", "e9e6de", "6f7a5c", "7a2f34"][x])
		var c: Node3D = g.rides.new_car(s)
		c.global_position = Vector3(-9 + x * 4.2, 0.02, 1.0)
		c.rotation.y = 0.5
		x += 1
	look(Vector3(1, 2.4, 8.5), Vector3(-3, 0.7, 1))
	await wait(0.6)
	await snap("m_kinds")
	g.hud.visible = true
	for id: String in g.world.venues:
		if id.length() % 2 == 0:
			g.city.atlas.known[id] = true
	g.city.atlas.set_mark(Vector2(-90, 60))
	g.hud.city.show()
	await wait(0.4)
	await snap("m_map")
	g.hud.city.hide()
	var i := 0
	for c: Node3D in [g.rides.fleet[0], g.rides.fleet[4]]:
		g.rides.car = c
		c.global_position = Vector3(1.75, 0.02, 30)
		c.rotation.y = PI
		g.player.global_position = c.global_position
		g.rides._drive()
		g.player.yaw = 0.35
		g.player.spring_arm.get_node("Camera3D").make_current()
		Input.action_press("move_forward")
		await wait(1.5)
		await snap("m_drive%d" % i)
		Input.action_release("move_forward")
		c.speed = 0.0
		c.driving = false
		g.rides.mode = ""
		g.player.visible = true
		i += 1

## Scenes of the street as they appear, seen from where the player would come.
func event_views(g: Node) -> void:
	root.get_node("PrayerClock").hour = 10.0
	g.city.director.gap = 1e9
	for id: String in ["flat_tyre", "fallen_bags", "parking_row", "fainted", "oranges", "porter", "burst_pipe", "campfire", "loose_sheep"]:
		var d: Node = g.city.director
		g.player.global_position = Vector3(-5, 0.1, 30) if id not in ["campfire", "loose_sheep"] else Vector3(-30, 0.3, 190)
		await wait(0.3)
		var ok: bool = d.stage(d.by_id[id])
		if not ok:
			print("FAIL no room for ", id)
			continue
		await wait(0.7)
		var c: Vector3 = d.now["at"]
		var b: Basis = d.now["node"].basis
		look(c + b.z * 5.4 + b.x * 2.8 + Vector3(0, 2.0, 0), c + Vector3(0, 0.7, 0))
		await wait(0.3)
		await snap("e_" + id)
		d.clear()
	g.weather.set_to("rain", true)
	g.player.global_position = Vector3(-5, 0.1, 10)
	g.city.bag.add("umbrella")
	await wait(2.0)
	look(Vector3(-2.5, 2.1, 15), Vector3(-4, 1, 4))
	await wait(0.4)
	await snap("e_rain")
