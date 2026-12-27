extends RefCounted
## What grows low and by itself: fallen leaves and twigs under the trees, flowers round some of them, weeds along walls,
## reeds in the water's edge, and wild flowers in the meadows. All of it is only looked at: nothing here stops anybody.

const Flora := preload("res://scripts/world/flora.gd")
const Outskirts := preload("res://scripts/world/outskirts.gd")

## `grows`: tells whether there is grass at a point (x, z).
static func grow(w: Node3D, parent: Node3D, grows: Callable) -> void:
	var piles := {}
	var luck := RandomNumberGenerator.new()
	luck.seed = 77
	var put := func(kind: String, at: Vector3, size: float, tall := 1.0) -> void:
		if not piles.has(kind):
			piles[kind] = [] as Array[Transform3D]
		(piles[kind] as Array[Transform3D]).append(Transform3D(Basis(Vector3.UP, luck.randf() * TAU) * Basis.from_scale(Vector3(size, size * tall, size)), at))
	var ground := func(x: float, z: float) -> Vector3:
		return Vector3(x, maxf(0.02, Outskirts.height(x, z)) if w.wide and z > 230.0 else 0.02, z)
	_under_trees(w, luck, put, ground, grows)
	_at_walls(w, luck, put, grows)
	if w.wide:
		_reeds(luck, put)
	for kind: String in piles:
		Flora.many(parent, kind, piles[kind], 20.0)

static func _under_trees(w: Node3D, luck: RandomNumberGenerator, put: Callable, ground: Callable, grows: Callable) -> void:
	for t: Vector3 in w.trees:
		var open := true
		for i in 6:
			var a := TAU * i / 6.0
			open = open and bool(grows.call(Vector2(t.x + cos(a) * 1.1, t.z + sin(a) * 1.1)))
		if not open:
			continue
		for i in 4:
			var a := luck.randf() * TAU
			var r := luck.randf_range(0.5, 2.2)
			var p: Vector3 = ground.call(t.x + cos(a) * r, t.z + sin(a) * r)
			if grows.call(Vector2(p.x, p.z)) and p.y < 1.0:
				put.call("litter", p, luck.randf_range(0.8, 1.3))
		if luck.randf() < 0.22:
			var a := luck.randf() * TAU
			put.call("branch", ground.call(t.x + cos(a) * 1.8, t.z + sin(a) * 1.8), luck.randf_range(0.6, 0.95))
		if t.z < 100.0 and luck.randf() < 0.30:  # A round bed, one kind for each tree.
			var kind: String = ["petunia", "marigold", "lavender", "tulip"][luck.randi() % 4]
			for i in 11:
				var a := TAU * i / 11.0 + luck.randf_range(-0.15, 0.15)
				put.call(kind, Vector3(t.x + cos(a) * 0.72, 0.02, t.z + sin(a) * 0.72), luck.randf_range(0.8, 1.1))
		elif luck.randf() < 0.5:
			for i in 3:
				var a := luck.randf() * TAU
				put.call("weed" if t.z < 100.0 else ("fern" if luck.randf() < 0.4 and t.z > 230.0 else "tallgrass"), ground.call(t.x + cos(a) * 0.45, t.z + sin(a) * 0.45), luck.randf_range(0.6, 0.95))

## Weeds where a wall meets grass, and a few in the cracks of the pavement.
static func _at_walls(w: Node3D, luck: RandomNumberGenerator, put: Callable, grows: Callable) -> void:
	for b: Dictionary in w.blocks:
		var c: Vector3 = b["at"]
		var half := Vector2(b["size"].x, b["size"].z) / 2.0
		for side in 4:
			var along := Vector2(1, 0) if side < 2 else Vector2(0, 1)
			var out := Vector2(along.y, along.x) * (1.0 if side % 2 == 0 else -1.0)
			var long := half.x if side < 2 else half.y
			var deep := half.y if side < 2 else half.x
			var s := -long + 0.4
			while s < long - 0.4:
				var p := Vector2(c.x, c.z) + along * s + out * (deep + 0.10)
				var green: bool = grows.call(p + out * 0.6)
				s += luck.randf_range(0.5, 1.6) if green else luck.randf_range(3.0, 9.0)
				if _in_the_way(w, p + out * 0.3):
					continue
				if green:
					put.call(["weed", "tallgrass", "weed", "daisy"][luck.randi() % 4], Vector3(p.x, 0.02, p.y), luck.randf_range(0.6, 1.0))
				else:
					put.call("weed", Vector3(p.x, 0.02, p.y), luck.randf_range(0.35, 0.6))

## In front of a door, or inside the next house.
static func _in_the_way(w: Node3D, p: Vector2) -> bool:
	for f: Dictionary in w.fronts:
		if Vector2(f["at"].x, f["at"].z).distance_squared_to(p) < 3.0:
			return true
	for b: Dictionary in w.blocks:
		if absf(b["at"].x - p.x) < b["size"].x / 2.0 and absf(b["at"].z - p.y) < b["size"].z / 2.0:
			return true
	for r: Rect2 in w.rooms:
		if r.grow(0.4).has_point(p):
			return true
	return false

## Round the lake, thick in places, and open at the jetty.
static func _reeds(luck: RandomNumberGenerator, put: Callable) -> void:
	var l: Rect2 = Outskirts.LAKE
	var round_ := 2.0 * (l.size.x + l.size.y)
	var s := 0.0
	while s < round_:
		s += luck.randf_range(0.35, 1.1)
		if sin(s * 0.13) + sin(s * 0.047 + 1.0) < 0.1:
			continue
		var d := luck.randf_range(0.3, 1.3)
		var p := l.position
		if s < l.size.x:
			p += Vector2(s, d)
		elif s < l.size.x + l.size.y:
			p += Vector2(l.size.x - d, s - l.size.x)
		elif s < 2.0 * l.size.x + l.size.y:
			p += Vector2(s - l.size.x - l.size.y, l.size.y - d)
		else:
			p += Vector2(d, round_ - s)
		if l.has_point(p) and Vector2(p.x + 134.0, p.y - 266.0).length() > 7.0:
			put.call("reed", Vector3(p.x, -0.12 if d < 0.9 else -0.5, p.y), luck.randf_range(0.75, 1.1))
