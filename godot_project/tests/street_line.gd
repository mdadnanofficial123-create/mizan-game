extends SceneTree
## The street pieces on roads that bend (street_line.gd): a junction with five arms at uneven angles, a road of each kind.
## godot --headless --path godot_project -s tests/street_line.gd            checks that a road cut into stretches gets the same pieces
## godot --path godot_project --resolution 1280x720 -s tests/street_line.gd     Env: SHOT_DIR takes pictures, HOUR, ONLY, TAG

const Kit := preload("res://scripts/world/kit.gd")
const StreetKit := preload("res://scripts/world/street_kit.gd")
const Lines := preload("res://scripts/world/street_line.gd")
## Kind, the way it leaves the junction in degrees, how much it bends in degrees over its length, its length.
const ARMS := [["street", 0.0, 70.0, 130.0], ["avenue", 75.0, -40.0, 170.0], ["street", 140.0, -100.0, 120.0], ["alley", 205.0, 35.0, 70.0], ["highway", 275.0, 50.0, 190.0]]
const KINDS := {"motorway": [11.0, 0.0, 6], "highway": [5.5, 0.0, 2], "avenue": [7.0, 3.6, 4], "street": [3.5, 2.6, 2], "alley": [1.6, 0.0, 0]}
const VIEWS := {"junction": [Vector3(-13, 9, 17), Vector3(0, 0, 0)], "corner": [Vector3(6.5, 1.7, 14.5), Vector3(8, 0, 4)], "top": [Vector3(0, 42, 1), Vector3(0, 0, 0)]}

## An empty piece of world. Loaded late, because the scripts of the city need the autoloads.
func _world() -> Node3D:
	var s := GDScript.new()
	s.source_code = "extends \"res://scripts/world/city_world.gd\"\nfunc _ready() -> void:\n\tpass\n"
	s.reload()
	return s.new()

func _curve(from: Vector2, way: float, bend: float, long: float) -> PackedVector2Array:
	var out := PackedVector2Array([from])
	var many := int(long / 4.0)
	for i in many:
		var a := deg_to_rad(way + bend * i / many)
		out.append(out[-1] + Vector2(cos(a), sin(a)) * long / many)
	return out

func _road(kind: String, line: PackedVector2Array, id: int, start: float) -> Dictionary:
	var end := {"lights": true, "may": "slr", "yields": false}
	return {"id": id, "kind": kind, "line": line, "from": 0.0, "to": Lines.Line.new(line).long, "start": start, "end": Lines.Line.new(line).long - 1.0, "half": func(_s: float) -> float: return KINDS[kind][0], "walk": KINDS[kind][1], "lanes": KINDS[kind][2], "ends": [end, {"yields": kind == "street"}]}

func _strip(w: Node3D, line: PackedVector2Array, a: float, b: float, from: float, to: float, y: float, m: Material) -> void:
	var l := Lines.Line.new(line)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var many := int((to - from) / 2.0)
	for i in many:
		var p := []
		for s: float in [lerpf(from, to, i / float(many)), lerpf(from, to, (i + 1) / float(many))]:
			for x: float in [a, b]:
				p.append(Lines.up3(l.at(s) + Lines.right(l.ahead(s)) * x, y))
		for k: int in [0, 2, 1, 1, 2, 3]:
			v.append(p[k])
			n.append(Vector3.UP)
	if (v[2] - v[0]).cross(v[1] - v[0]).y < 0.0:
		v.reverse()
	Kit.put(w, Kit.shaped(v, n), m)

func _pieces(road: Dictionary, cuts: Array) -> Array:
	var w := _world()
	root.add_child(w)
	for i in cuts.size() - 1:
		road["from"] = cuts[i]
		road["to"] = cuts[i + 1]
		Lines.dress(w, road)
	var out: Array = w.street.map(func(s: Array) -> String: return "%s %s %s" % [s[0], s[1], (s[2] as Transform3D).origin.snappedf(0.001)] + str((s[2] as Transform3D).basis.x.snappedf(0.001)))
	out.sort()
	w.free()
	return out

func _initialize() -> void:
	await process_frame
	var bad := 0
	for kind: String in KINDS:
		var line := _curve(Vector2(500, 0), 20.0, 110.0, 260.0)
		var t := Time.get_ticks_usec()
		var whole := _pieces(_road(kind, line, 7, 9.0), [0.0, 260.0])
		var ms := (Time.get_ticks_usec() - t) / 1000.0
		var cut := _pieces(_road(kind, line, 7, 9.0), [0.0, 71.0, 130.0, 131.5, 200.0, 260.0])
		var same := whole == cut
		var twice := 0
		for i in range(1, whole.size()):
			twice += int(whole[i] == whole[i - 1])
		bad += int(not same or twice > 0)
		print("%s  %s: %d pieces whole, %d in stretches, %d doubled, 260 m in %.1f ms" % ["PASS" if same and twice == 0 else "FAIL", kind, whole.size(), cut.size(), twice, ms])
	if OS.get_environment("SHOT_DIR") != "":
		await _show()
	quit(bad)

func _show() -> void:
	var w := _world()
	w.wide = true
	root.add_child(w)
	Kit.building = true
	Kit.put(w, _plane(900), Kit.lawn_mat(Color("7d9a52")), Vector3(0, -0.03, 0))
	var Streets: GDScript = load("res://scripts/world/streets.gd")
	var tar := Kit.ground_mat(Streets.ASPHALT)
	var paving := Kit.ground_mat(Streets.PAVING, 0.6)
	var ways := ARMS.map(func(a: Array) -> Vector2: return Vector2.from_angle(deg_to_rad(a[1])))
	var starts := [13.0, 11.0, 12.0, 10.0, 13.0]
	var rim := PackedVector2Array()
	var lines := []
	for i in ARMS.size():
		var a: Array = ARMS[i]
		var line := _curve(Vector2.ZERO, a[1], a[2], a[3])
		lines.append(line)
		var road := _road(a[0], line, i, starts[i])
		road["ends"][0]["may"] = Lines.turns(ways, i)
		var half: float = KINDS[a[0]][0]
		var walk: float = KINDS[a[0]][1]
		_strip(w, line, -half, half, starts[i], road["end"], 0.012, tar if a[0] != "alley" else Kit.ground_mat(Color("b59c7c"), 0.35))
		if walk > 0.0:
			_strip(w, line, half, half + walk, starts[i], road["end"], 0.0, paving)
			_strip(w, line, -half - walk, -half, starts[i], road["end"], 0.0, paving)
			Lines.crossing(w, Lines.Line.new(line).at(starts[i]), Lines.Line.new(line).ahead(starts[i]), half)
		Lines.dress(w, road)
	for i in ARMS.size():
		var k := (i + 1) % ARMS.size()
		var la := Lines.Line.new(lines[i])
		var lb := Lines.Line.new(lines[k])
		var da := la.ahead(starts[i])
		var db := lb.ahead(starts[k])
		var from := la.at(starts[i]) + Lines.right(da) * float(KINDS[ARMS[i][0]][0])
		var to := lb.at(starts[k]) - Lines.right(db) * float(KINDS[ARMS[k][0]][0])
		var hit: Variant = Geometry2D.line_intersects_line(from, da, to, db)
		var line := Lines.bend(from, hit if hit != null else (from + to) / 2.0, to)
		var pa: bool = KINDS[ARMS[i][0]][1] > 0.0
		var pb: bool = KINDS[ARMS[k][0]][1] > 0.0
		Lines.edge(w, line, Lines.right(da), Lines.corner_drops(line, pa, pb))
		for q in line.size() - 1:  # Some paving behind it.
			var way := (line[q + 1] - line[q]).normalized()
			var out := -Lines.right(way) if Lines.right(way).dot(Lines.right(da)) < 0.0 or q > 0 and Lines.right(way).dot((line[0] + line[-1]) / 2.0) < 0.0 else Lines.right(way)
			_tri(w, [line[q], line[q + 1], line[q + 1] + out * 2.6, line[q], line[q + 1] + out * 2.6, line[q] + out * 2.6], paving, 0.0)
		rim.append_array(line)
	for q in rim.size():
		_tri(w, [Vector2.ZERO, rim[q], rim[(q + 1) % rim.size()]], tar, 0.012)
	var far := _curve(Vector2(330, -200), 90.0, 60.0, 260.0)
	_strip(w, far, -11.0, 11.0, 0.0, 259.0, 0.012, tar)
	Lines.dress(w, _road("motorway", far, 9, 0.0))
	Kit.finish()
	StreetKit.draw(w)
	var night := float(OS.get_environment("HOUR")) if OS.has_environment("HOUR") else 10.0
	var dark := night > 19.0
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 35, 0)
	sun.light_energy = 0.06 if dark else 1.5
	sun.shadow_enabled = true
	root.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("10151f") if dark else Color("9fb8cc")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("b9c6d8")
	env.environment.ambient_light_energy = 0.08 if dark else 0.55
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	root.add_child(env)
	if dark:
		Kit.set_night(1.0)
		for l in get_nodes_in_group("lantern"):
			l.light_energy = l.get_meta("power")
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	var views := VIEWS.duplicate()
	for i in ARMS.size():
		var l := Lines.Line.new(lines[i])
		views[ARMS[i][0] + str(i)] = [Lines.up3(l.at(20.0) + Lines.right(l.ahead(20.0)) * minf(1.5, KINDS[ARMS[i][0]][0] * 0.4), 1.9), Lines.up3(l.at(44.0), 0.8)]
	var m := Lines.Line.new(far)
	views["motorway"] = [Lines.up3(m.at(30.0) + Lines.right(m.ahead(30.0)) * 5.0, 2.4), Lines.up3(m.at(75.0), 1.0)]
	var only := OS.get_environment("ONLY").split(",", false)
	for id: String in views:
		if only.is_empty() or id in only:
			cam.position = views[id][0]
			cam.look_at(views[id][1], Vector3.FORWARD if id == "top" else Vector3.UP)
			for i in 12:
				await process_frame
			root.get_texture().get_image().save_png("%s/line_%s%s.png" % [OS.get_environment("SHOT_DIR"), id, OS.get_environment("TAG")])

func _plane(size: float) -> PlaneMesh:
	var m := PlaneMesh.new()
	m.size = Vector2(size, size)
	return m

func _tri(w: Node3D, points: Array, m: Material, y: float) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for i in range(0, points.size(), 3):
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var c: Vector2 = points[i + 2]
		if (b - a).cross(c - a) < 0.0:
			var t := b
			b = c
			c = t
		for p: Vector2 in [a, b, c]:
			v.append(Lines.up3(p, y))
			n.append(Vector3.UP)
	Kit.put(w, Kit.shaped(v, n), m)
