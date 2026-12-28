extends Node3D
## Keeps the tiles round a point in the world and lets go of the others. A tile is built on a second thread, then handed over
## piece by piece, a few pieces in each frame, so that no frame waits for it.

const Kit := preload("res://scripts/world/kit.gd")
const Ribbons := preload("res://scripts/bigger/ribbons.gd")
const Tile := preload("res://scripts/bigger/tile.gd")
const Far := preload("res://scripts/bigger/far.gd")
const NEAR := 190.0  # A tile closer than this is wanted.
const LET_GO := 270.0  # And one farther than this may go. The gap stops tiles that come and go at a border.
const BUDGET := 2000  # Microseconds for each frame.
const FEW := 8  # Pieces for each frame: physics and the picture have work with each of them later in the frame.
const SOON := 60.0  # Nearer than this there is no time for that.
const CLOSE := 110.0  # After a jump the picture stays dark until everything up to here stands.
const TURN := 1.2  # Seconds in which a finished tile appears over its light version, or goes again.
const RUSH := 12000  # The same when somebody stands where nothing is yet.

var ribbons: Ribbons
var plots := {}  # tile: [plot]
var kinds: Array = []
var far := {}
var here := {}  # tile: its Node3D
var going: Array[Node3D] = []
var coming: Node3D  # Handed over at the moment.
var coming_key := Vector2i.ZERO
var coming_root: Node3D
var work := -1
var making := Vector2i.ZERO
var made: Node3D
var log_ := []  # {key, houses, ms, spent, nodes, pieces}
var at := Vector3.ZERO
var ahead := Vector3.ZERO
var start_ms := {}
var hurry := false
var turning := []  # Tiles that appear or go just now: {root, key, parts, share, out}

## Which buildings belong to this world.
func wanted(_p: Array) -> bool:
	return true

## A tile stands: `tile` still knows what is in it. And one goes.
func _came(_k: Vector2i, _tile: Node3D) -> void:
	pass

func _left(_k: Vector2i) -> void:
	pass

func setup() -> void:
	var t := Time.get_ticks_msec()
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/layout.json"))
	var streets: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/streets.json"))
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/plots.json"))
	start_ms["reading"] = Time.get_ticks_msec() - t
	t = Time.get_ticks_msec()
	ribbons = Ribbons.new(layout, streets)
	start_ms["road curves"] = Time.get_ticks_msec() - t
	t = Time.get_ticks_msec()
	var of := {"farm": "village"}
	for d: Dictionary in layout["districts"]:
		of[d["id"]] = d["kind"]
	kinds = (all["districts"] as Array).map(func(id: String) -> String: return of[id])
	for p: Array in all["plots"]:
		if not wanted(p):
			continue
		(plots.get_or_add(ribbons.key(Vector2(p[0], p[1])), []) as Array).append(p)
	for k: Vector2i in plots:
		var mi := MeshInstance3D.new()
		mi.mesh = Far.mesh(plots[k])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		add_child(mi)
		far[k] = mi
	start_ms["far city"] = Time.get_ticks_msec() - t

## Builds one tile and throws it away while the loading picture is up, so that the first real one has nothing left to read from disk.
func warm() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for k: Vector2i in plots:
		if _mine(k) and ribbons.runs.has(k) and ribbons.spots.has(k) and Vector2(k).length() < 4.0:
			var tile := Tile.new()
			tile.make(ribbons, k, plots[k], kinds)
			tile.free()
			return

func gap(k: Vector2i, p: Vector3) -> float:
	var box := Rect2(Vector2(k) * ribbons.tile, Vector2.ONE * ribbons.tile)
	var q := Vector2(p.x, p.z)
	return q.distance_to(q.clamp(box.position, box.end))

## Tiles that are drawn at all.
func _mine(_k: Vector2i) -> bool:
	return true

## Nothing missing close by. What is farther off comes softly by itself.
func near_ready() -> bool:
	for k: Vector2i in plots:
		if _mine(k) and gap(k, at) < CLOSE and not here.has(k):
			return false
	return true

## Nothing missing within reach.
func ready_here() -> bool:
	return _next() == Vector2i(99999, 0) and work < 0 and made == null and coming == null

func _next() -> Vector2i:
	var best := Vector2i(99999, 0)
	var score := INF
	var mid := ribbons.key(Vector2(at.x, at.z))
	for x in range(-2, 3):
		for z in range(-2, 3):
			var k := mid + Vector2i(x, z)
			if not _mine(k) or here.has(k) or (coming and coming_key == k) or ((work >= 0 or made) and making == k) or not (ribbons.runs.has(k) or plots.has(k)) or gap(k, at) > NEAR:
				continue
			var s := gap(k, at + ahead * 1.5)  # What lies in front comes first.
			if s < score:
				score = s
				best = k
	return best

## The real houses do not pop up in place of the painted ones: they come through softly, and those are taken away when nothing of them shows any more.
func _turn(root: Node3D, k: Vector2i, out: bool) -> void:
	var share := 1.0 if out else 0.0
	for i in range(turning.size() - 1, -1, -1):
		if turning[i]["root"] == root:
			share = turning[i]["share"]
			turning.remove_at(i)
	var parts := root.find_children("*", "GeometryInstance3D", true, false)
	turning.append({"root": root, "key": k, "parts": parts, "share": share, "out": out})
	if out and far.has(k):
		far[k].visible = true
	if hurry or DisplayServer.get_name() == "headless" or gap(k, at) < SOON:  # Nobody has seen the painted ones, or there is no time.
		turning[-1]["share"] = 0.0 if out else 1.0
	_turning(0.0)

func _turning(delta: float) -> void:
	for i in range(turning.size() - 1, -1, -1):
		var q: Dictionary = turning[i]
		q["share"] = clampf(q["share"] + (-delta if q["out"] else delta) / TURN, 0.0, 1.0)
		for n: Variant in q["parts"]:
			if is_instance_valid(n):
				n.transparency = 1.0 - q["share"]
		if q["share"] >= 1.0 and not q["out"]:
			if far.has(q["key"]):
				far[q["key"]].visible = false
			turning.remove_at(i)
		elif q["share"] <= 0.0 and q["out"]:
			q["root"].visible = false
			going.append(q["root"])
			turning.remove_at(i)

func _process(delta: float) -> void:
	_turning(delta)
	Kit.rush = hurry
	var stop := Time.get_ticks_usec() + (RUSH if hurry else BUDGET)
	if work >= 0 and WorkerThreadPool.is_task_completed(work):
		WorkerThreadPool.wait_for_task_completion(work)
		work = -1
	if work < 0 and made and coming == null:
		coming = made
		made = null
		coming_key = making
		coming_root = Node3D.new()
		coming_root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		coming_root.visible = false
		add_child(coming_root)
	# See-through houses are dear to draw. So one tile comes through at a time, and the next is put together after that, if it can wait.
	if coming and (turning.is_empty() or hurry or gap(coming_key, at + ahead * TURN) < SOON):
		var few := FEW if gap(coming_key, at) > SOON else 60
		while coming.get_child_count() > 0 and (few > 0 or hurry) and Time.get_ticks_usec() < stop:
			few -= 1
			var c := coming.get_child(coming.get_child_count() - 1)
			coming.remove_child(c)
			coming_root.add_child(c)
		if coming.get_child_count() == 0:
			coming_root.visible = true
			_turn(coming_root, coming_key, false)
			here[coming_key] = coming_root
			_came(coming_key, coming)
			coming.free()
			coming = null
	if work < 0 and made == null:
		var k := _next()
		if k.x != 99999:
			making = k
			# Without a window Godot keeps meshes in lists that only one thread may touch (its real renderers lock theirs).
			if DisplayServer.get_name() == "headless":
				_make(k)
			else:
				work = WorkerThreadPool.add_task(_make.bind(k), false, "tile")
	for k: Vector2i in here.keys():
		if gap(k, at) > LET_GO:
			_left(k)
			_turn(here[k], k, true)
			here.erase(k)
	var gone := FEW if going.size() < 2 else 60 * going.size()  # Whoever moves fast must not leave a queue of old tiles behind.
	while going.size() > 0 and gone > 0 and Time.get_ticks_usec() < stop:
		gone -= 1
		var g := going[-1]
		if g.get_child_count() > 0:
			g.get_child(g.get_child_count() - 1).free()
		else:
			g.free()
			going.pop_back()

func _make(k: Vector2i) -> void:
	var t := Time.get_ticks_usec()
	var tile := Tile.new()
	tile.make(ribbons, k, plots.get(k, []), kinds)
	log_.append({"key": k, "houses": plots.get(k, []).size(), "ms": (Time.get_ticks_usec() - t) / 1000.0, "spent": tile.spent, "pieces": tile.get_child_count()})
	made = tile

func _exit_tree() -> void:
	if work >= 0:
		Kit.rush = true
		while not WorkerThreadPool.is_task_completed(work):  # See Kit.take(): only waiting would freeze the game for ever.
			RenderingServer.force_sync()
			OS.delay_usec(200)
		WorkerThreadPool.wait_for_task_completion(work)
		Kit.rush = false
	for n: Variant in [made, coming]:
		if n:
			n.free()
