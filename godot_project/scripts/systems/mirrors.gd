extends Node
## What shines in a room mirrors that room, not the sky above the roof. One picture of the surroundings is taken when somebody comes in
## (a reflection probe, worked out once); two take turns, so that one goes softly while the other comes. Outside there is none: a picture
## of a street would have to be taken again and again, and that costs more than it shows.

const Options := preload("res://scripts/options.gd")

var game: Node3D
var two: Array[ReflectionProbe] = []
var here := Rect2()
var on := -1
var tick := 0.0

func start() -> void:
	for i in 2:
		var p := ReflectionProbe.new()
		p.update_mode = ReflectionProbe.UPDATE_ONCE
		p.interior = true
		p.box_projection = true
		p.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		p.enable_shadows = false
		p.max_distance = 14.0
		p.intensity = 0.0
		p.visible = false
		game.world.add_child(p)
		two.append(p)

func _process(delta: float) -> void:
	for i in two.size():
		var goal := 0.85 if i == on else 0.0
		if two[i].intensity != goal:
			two[i].intensity = move_toward(two[i].intensity, goal, delta * 1.6)
			two[i].visible = two[i].intensity > 0.0
	tick -= delta
	if tick > 0.0 or two.is_empty():
		return
	tick = 0.4
	var p: Vector3 = game.player.global_position
	var at := Rect2()
	if game.player.indoors and Options.on("light") and p.y < 3.0:
		for r: Rect2 in game.world.rooms:
			if r.has_point(Vector2(p.x, p.z)) and (at.size == Vector2.ZERO or r.get_area() < at.get_area()):
				at = r
	if at == here:
		return
	here = at
	if at.size == Vector2.ZERO:
		on = -1
		return
	on = 1 - maxi(on, 0) if on >= 0 else (0 if two[0].intensity <= two[1].intensity else 1)
	var high := 3.2
	var up := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.9, 0), p + Vector3(0, 12, 0), 1)
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(up)
	if not hit.is_empty():
		high = clampf(hit["position"].y - p.y, 2.2, 12.0)
	var m := two[on]
	m.intensity = 0.0
	m.size = Vector3(at.size.x, high + 0.2, at.size.y)
	m.blend_distance = 0.3
	m.global_position = Vector3(at.get_center().x, p.y + high / 2.0, at.get_center().y)
	m.origin_offset = Vector3(0, 1.4 - high / 2.0, 0)
	m.visible = true
