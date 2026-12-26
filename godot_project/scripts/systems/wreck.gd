extends Node
## Vehicles that break: the body crumples where it was hit, a hurt engine smokes, and a wreck can burn.
## Smoke first, then black smoke, then fire. There is always time to get out and to use the extinguisher.

const Kit := preload("res://scripts/world/kit.gd")
const BURN := 13.0

var game: Node3D
var known := {}  # Vehicle: {smoke, fire, light, burning, fuse, out}
var spot: Area3D

func start() -> void:
	spot = game.place("fire", Vector3(0, -60, 0), 3.6, func() -> String: return "Use the extinguisher" if _burning_near() != null else "", func() -> void: await _put_out())
	game.city.phone.apps["Tow truck"] = ["35 coins. It brings your vehicle to the garage", tow]

## What condition a vehicle is in: 0 whole, 1 light smoke, 2 black smoke, 3 on fire.
func stage(c: CharacterBody3D) -> int:
	if c.state.is_empty() or c.flood > 0.2:
		return 0
	if known.has(c) and known[c]["burning"] > 0.0:
		return 3
	if c.state.get("burnt", false):
		return 1
	var dents := float(c.state["dents"])
	var engine := float(c.state["engine"])
	return 2 if dents > 78.0 or engine < 22.0 else (1 if dents > 48.0 or engine < 38.0 else 0)

func _process(delta: float) -> void:
	if not GameState.explore:
		return
	var fire_at := Vector3(0, -60, 0)
	for c: CharacterBody3D in game.rides.fleet:
		if not known.has(c):
			_meet(c)
		var k: Dictionary = known[c]
		var s := stage(c)
		if s != k["stage"]:
			k["stage"] = s
			_show(c, k, s)
		if k["burning"] > 0.0 and c.flood > 0.2:
			k["burning"] = 0.0  # The water puts it out.
		if k["burning"] > 0.0:
			k["burning"] -= delta
			fire_at = c.global_position
			k["light"].light_energy = 2.4 + sin(Time.get_ticks_msec() * 0.021) * 0.5 + randf() * 0.4
			if k["burning"] <= 0.0:
				_burst(c, k)
		elif c.has_node("Burning"):
			c.get_node("Burning").free()
	if fire_at.y > -50.0:
		spot.global_position = fire_at
	elif spot.global_position.y > -50.0:
		spot.global_position = Vector3(0, -60, 0)

func _meet(c: CharacterBody3D) -> void:
	known[c] = {"stage": 0, "burning": 0.0, "smoke": null, "fire": null, "light": null}
	c.crashed.connect(_crashed.bind(c))
	c.dressed.connect(func() -> void: marks(c))
	marks(c)

func _crashed(force: float, c: CharacterBody3D) -> void:
	crumple(c, c.to_local(c.hit_at), minf(force * 0.028, 0.34))
	_glass(c.hit_at, force)
	game.city.body.shake(clampf(force / 14.0, 0.2, 1.0))
	var other: Dictionary = _traffic_car(c.hit_on)
	if not other.is_empty():
		other["v"] = 0.0
		other["dwell"] = 8.0
	if force > 7.0:
		game.city.body.hurt((force - 6.0) * 2.6 + maxf(0.0, force - 14.0) * 3.4, "the crash")
	if c.state.is_empty():
		return
	if c.two_wheels() and force > 6.0:
		game.rides.thrown_off(c.basis.z * force * 0.55 + Vector3(0, 2.6, 0))
	if (float(c.state["dents"]) >= 92.0 or force > 15.0) and not c.state.get("burnt", false) and known[c]["burning"] <= 0.0:
		ignite(c)

func _traffic_car(body: Node) -> Dictionary:
	if body == null:
		return {}
	for t: Dictionary in game.rides.traffic.cars:
		if t["node"] == body or t["node"].is_ancestor_of(body):
			return t
	return {}

## Pushes the metal in around a point. The marks stay until the garage straightens them.
func crumple(c: CharacterBody3D, at: Vector3, deep: float) -> void:
	var list: Array = c.state.get_or_add("marks", []) if not c.state.is_empty() else []
	list.append([at.x, at.y, at.z, deep])
	if list.size() > 14:
		list.pop_front()
	_press(c, at, deep)

func marks(c: CharacterBody3D) -> void:
	if c.state.is_empty():
		return
	if float(c.state["dents"]) < 1.0:
		c.state.erase("marks")
		c.state.erase("burnt")
	for m: Array in c.state.get("marks", []):
		_press(c, Vector3(m[0], m[1], m[2]), m[3])
	if c.state.get("burnt", false):
		for mesh: MeshInstance3D in c.hull.find_children("*", "MeshInstance3D", true, false):
			mesh.material_override = Kit.mat(Color("1b1918"), 0.95)

func _press(c: CharacterBody3D, at: Vector3, deep: float) -> void:
	var middle := Vector3(0, 0.7, 0)
	for mesh: MeshInstance3D in c.hull.find_children("*", "MeshInstance3D", true, false):
		var into: Transform3D = c.global_transform.affine_inverse() * mesh.global_transform
		var back := into.affine_inverse()
		if mesh.mesh == null or (into * mesh.mesh.get_aabb().get_center()).distance_to(at) > mesh.mesh.get_aabb().size.length() + 1.3:
			continue
		var out := ArrayMesh.new()
		var moved := false
		for s in mesh.mesh.get_surface_count():
			var a: Array = _finer(mesh.mesh.surface_get_arrays(s))
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			for i in v.size():
				var p := into * v[i]
				var near := 1.0 - p.distance_to(at) / 1.35
				if near > 0.0:
					# Every corner gives way a little differently, always the same for the same corner.
					var odd := 0.65 + 0.7 * fposmod(sin(p.x * 37.0 + p.y * 71.0 + p.z * 19.0) * 43.7, 1.0)
					var push := (middle - p).normalized() * deep * near * odd * 1.5
					push.y *= 0.35
					v[i] = back * (p + push)
					moved = true
			a[Mesh.ARRAY_VERTEX] = v
			var normals := PackedVector3Array()
			normals.resize(v.size())
			for i in range(0, v.size() - 2, 3):
				var flat := (v[i + 2] - v[i]).cross(v[i + 1] - v[i]).normalized()
				normals[i] = flat
				normals[i + 1] = flat
				normals[i + 2] = flat
			a[Mesh.ARRAY_NORMAL] = normals
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			out.surface_set_material(s, mesh.mesh.surface_get_material(s))
		if moved:
			mesh.mesh = out

## Splits large faces, so that metal can bend between its corners. Gives plain triangles.
func _finer(a: Array) -> Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var index: Variant = a[Mesh.ARRAY_INDEX]
	var todo := []
	var order: Array = Array(index) if index != null and index.size() > 0 else range(v.size())
	for i in range(0, order.size() - 2, 3):
		todo.append([v[order[i]], v[order[i + 1]], v[order[i + 2]]])
	var done := PackedVector3Array()
	while not todo.is_empty():
		var t: Array = todo.pop_back()
		var far := 0.0
		var k := 0
		for i in 3:
			var d: float = (t[i] as Vector3).distance_to(t[(i + 1) % 3])
			if d > far:
				far = d
				k = i
		if far > 0.42 and done.size() + todo.size() * 3 < 6000:
			var p: Vector3 = t[k]
			var q: Vector3 = t[(k + 1) % 3]
			var r: Vector3 = t[(k + 2) % 3]
			var m := (p + q) * 0.5
			todo.append([p, m, r])
			todo.append([m, q, r])
		else:
			done.append(t[0])
			done.append(t[1])
			done.append(t[2])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = done
	return out

func _glass(at: Vector3, force: float) -> void:
	var p := _puff(at, Color("dfe8ec"), int(clampf(force * 3.0, 8, 40)), 0.7, 3.5, 0.02)
	p.gravity = Vector3(0, -9, 0)

# --- Smoke and fire ----------------------------------------------------------

func _cloud(color: Color, amount: int, size: float, life: float, rise: float, glow := false) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.28
	p.direction = Vector3.UP
	p.spread = 16.0
	p.gravity = Vector3(0.35, rise * 0.4, 0.1)
	p.initial_velocity_min = rise * 0.7
	p.initial_velocity_max = rise * 1.2
	p.angular_velocity_min = -60
	p.angular_velocity_max = 60
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if glow:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = _soft()
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	q.material = m
	p.mesh = q
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.35 if not glow else 0.9))
	curve.add_point(Vector2(1, 1.8 if not glow else 0.15))
	curve.max_value = 2.0
	p.scale_amount_curve = curve
	var g := Gradient.new()
	g.set_color(0, Color(color, 0.0 if not glow else 0.9))
	g.add_point(0.15, Color(color, color.a))
	g.set_color(g.get_point_count() - 1, Color(color.lightened(0.15) if not glow else Color("7a1d05"), 0.0))
	p.color_ramp = g
	return p

static var _blur: GradientTexture2D
static func _soft() -> Texture2D:
	if _blur == null:
		_blur = GradientTexture2D.new()
		_blur.fill = GradientTexture2D.FILL_RADIAL
		_blur.fill_from = Vector2(0.5, 0.5)
		_blur.fill_to = Vector2(0.5, 0.0)
		_blur.width = 64
		_blur.height = 64
		var g := Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color(1, 1, 1, 0))
		_blur.gradient = g
	return _blur

## One cloud that goes up once and is gone.
func _puff(at: Vector3, color: Color, amount: int, life: float, speed: float, size: float) -> CPUParticles3D:
	var p := _cloud(color, amount, size, life, speed)
	p.one_shot = true
	p.preprocess = 0.0
	p.explosiveness = 0.95
	p.spread = 80.0
	game.add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(life + 0.4, false).timeout.connect(p.queue_free)
	return p

func _show(c: CharacterBody3D, k: Dictionary, s: int) -> void:
	for part: String in ["smoke", "fire", "light"]:
		if k[part] != null and is_instance_valid(k[part]):
			k[part].queue_free()
		k[part] = null
	if s == 0:
		return
	var nose := Vector3(0, 0.95, float(c.spec["half"]) * 0.68)
	var smoke := _cloud([Color(0.8, 0.8, 0.8, 0.30), Color(0.22, 0.21, 0.2, 0.5), Color(0.10, 0.09, 0.09, 0.72)][s - 1], [14, 26, 44][s - 1], [0.5, 0.75, 1.1][s - 1], [1.6, 2.2, 3.0][s - 1], [0.9, 1.3, 2.0][s - 1])
	smoke.position = nose
	c.add_child(smoke)
	k["smoke"] = smoke
	if s == 3:
		var fire := _cloud(Color(1.0, 0.55, 0.12, 0.85), 46, 0.62, 0.62, 1.9, true)
		fire.position = nose
		fire.emission_sphere_radius = 0.5
		c.add_child(fire)
		k["fire"] = fire
		var l := OmniLight3D.new()
		l.light_color = Color("ff8a2a")
		l.omni_range = 9.0
		l.position = nose + Vector3(0, 0.8, 0)
		c.add_child(l)
		k["light"] = l
	elif s == 1 and game.rides.car == c and game.rides.mode == "drive":
		game.hud.show_toast("Smoke from the bonnet. The garage should look at this.", 4.0)
	elif s == 2 and game.rides.car == c and game.rides.mode == "drive":
		game.hud.show_toast("Black smoke. One more knock and it will burn.", 4.0)

func ignite(c: CharacterBody3D) -> void:
	if not known.has(c):
		_meet(c)
	known[c]["burning"] = BURN
	var tag := Node.new()
	tag.name = "Burning"
	c.add_child(tag)
	game.sound.play("crash", c.global_position)
	game.hud.show_toast("Fire under the bonnet! Stop, press E and get away. There is an extinguisher in the boot.", 6.0)

func _burning_near() -> CharacterBody3D:
	for c: CharacterBody3D in known:
		if is_instance_valid(c) and known[c]["burning"] > 0.0 and game.rides.mode != "drive" and c.global_position.distance_to(game.player.global_position) < 6.0:
			return c
	return null

func _put_out() -> void:
	var c := _burning_near()
	if c == null:
		return
	var p: CharacterBody3D = game.player
	p.face(c.global_position)
	p.set_frozen(true)
	game.Postures.apply(p.model, "spray", 0.3, "at_ease")
	var foam := _cloud(Color(0.95, 0.97, 1.0, 0.7), 50, 0.4, 0.7, 5.0)
	foam.gravity = Vector3(0, -2, 0)
	p.model.add_child(foam)
	foam.position = Vector3(0, p.tall * 0.62, 0.55)
	foam.direction = Vector3(0, -0.05, 1)
	foam.local_coords = false
	game.sound.play("splash")
	await game.actions.wait(2.2)
	foam.emitting = false
	get_tree().create_timer(1.0).timeout.connect(foam.queue_free)
	game.Postures.release(p.model)
	p.set_frozen(false)
	if known[c]["burning"] > 0.0:
		known[c]["burning"] = 0.0
		c.state["engine"] = minf(float(c.state["engine"]), 20.0)
		GameState.practise("aid", 3.0)
		game.hud.show_toast("White foam, a hiss, and it is over. The engine is not what it was.", 5.0)

## A great fire at one place, for what is not a car.
func blast(at: Vector3, reach: float, inside := false) -> void:
	_puff(at, Color(1.0, 0.6, 0.15, 0.95), 80, 0.9, reach * 0.8, reach * 0.24)
	_puff(at, Color(0.1, 0.09, 0.09, 0.8), 80, 4.0, reach * 0.45, reach * 0.3)
	game.sound.play("crash", null, 5.0, 0.6)
	game.sound.play("thunder", null, -3.0, 1.3)
	_push(at, reach, inside)

func _push(at: Vector3, reach: float, inside: bool) -> void:
	var far: float = game.player.global_position.distance_to(at)
	if far < reach:
		var away: Vector3 = game.player.global_position - at
		away.y = 0.0
		game.city.body.throw(away.normalized() * (8.0 - 7.0 * far / reach) + Vector3(0, 3.4, 0), 1.8)
		# In the heart of it nobody lives. Farther out it burns and breaks, and at the edge it only knocks down.
		var near := 1.0 if inside else clampf(1.25 - far / reach, 0.0, 1.0)
		game.city.body.hurt(400.0 if near > 0.72 else 14.0 + near * 95.0, "the blast")
	for n: Node3D in game.crowd.around(at):
		if n.visible and not n.has_meta("down") and not n.busy and n.global_position.distance_to(at) < reach * 0.8:
			fling(n, (n.global_position - at).normalized() * 4.0 + Vector3(0, 2.6, 0), 95.0 - 68.0 / reach * n.global_position.distance_to(at), "blast")

## Throws somebody, who gets up again if they can.
func fling(n: Node3D, push: Vector3, amount: float, how: String) -> void:
	n.busy = true
	n.set_meta("down", true)
	if game.city.harm.hurt(n, amount, "chest", 0.8, true, how):
		return
	game.city.impact.Tumble.fling(n, push, 2.5).up.connect(func() -> void:
		if n.has_meta("dying") or n.has_meta("dead"):
			return
		n.remove_meta("down")
		game.fight._resume(n))

## The tank goes. People near it are thrown back.
func _burst(c: CharacterBody3D, k: Dictionary) -> void:
	var at := c.global_position + Vector3(0, 0.9, 0)
	_puff(at, Color(1.0, 0.6, 0.15, 0.95), 60, 0.7, 6.0, 1.5)
	_puff(at, Color(0.1, 0.09, 0.09, 0.8), 60, 3.0, 3.2, 1.9)
	game.sound.play("crash", null, 5.0, 0.6)
	game.sound.play("thunder", null, -3.0, 1.3)
	var inside: bool = game.rides.mode == "drive" and game.rides.car == c
	if inside:
		c.speed = 0.0
		game.rides._stop_driving()
	_push(c.global_position, 7.5, inside)
	c.state["burnt"] = true
	c.state["dents"] = 100.0
	c.state["engine"] = 10.0
	c.state["fuel"] = 0.0
	k["burning"] = 0.0
	marks(c)
	game.city.needs.add("stress", 20.0)
	game.hud.show_toast("Only a black shell is left. The garage can build it up again, for a price. A tow truck can be called on the phone.", 7.0)

func tow() -> bool:
	var list: Array = game.city.garage.list
	var i: int = await game.sheet.open("Tow truck", "\"Peace be upon you. Which one, and where did you leave it?\" You have %d coins." % GameState.coins, list.map(func(s: Dictionary) -> Dictionary:
		return {"text": game.city.garage.kinds[s["kind"]]["name"], "note": game.city.garage.about(s), "right": 35, "off": "" if GameState.coins >= 35 else "Not enough coins"}))
	if i < 0 or not GameState.spend(35):
		return false
	var c: CharacterBody3D = game.city.garage._node(list[i])
	var door: Vector3 = game.world.venues["garage"]["door"]
	var out: Vector3 = (door - game.world.venues["garage"]["at"])
	out.y = 0.0
	c.global_position = door + out.normalized() * 3.4 + out.normalized().cross(Vector3.UP) * 3.0 * (i + 1)
	c.global_position.y = 0.02
	c.reset_physics_interpolation()
	game.city.garage.left(c)
	game.hud.show_toast("The truck was already in the neighbourhood. It stands at the garage.", 5.0)
	return true
