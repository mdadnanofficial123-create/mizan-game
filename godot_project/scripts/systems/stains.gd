extends Node
## What stays on the ground after something has happened: oil under a wreck, soot where something blew up, scratches where a machine slid.
## Laid on by the engine as a decal, so it follows kerb and slope and never flickers in the road. Never more than MOST, oldest first.

const PICTURES := {"oil": preload("res://assets/textures/fx/stain_oil.png"), "soot": preload("res://assets/textures/fx/stain_soot.png"), "scuff": preload("res://assets/textures/fx/stain_scuff.png")}
const MOST := 24
const STAYS := 420.0  # Seconds, then it goes softly. Rain takes oil and soot sooner.

var game: Node3D
var all: Array[Decal] = []

## `at` near the ground, `wide` across, `long` along `yaw`. `grows`: seconds until it has run out to its size.
func put(kind: String, at: Vector3, wide: float, long := 0.0, yaw := randf() * TAU, grows := 0.0) -> Decal:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.4, 0), at - Vector3(0, 2.0, 0), 1)
	var not_these: Array[RID] = [game.player.get_rid()]
	for c: CollisionObject3D in game.rides.fleet:
		not_these.append(c.get_rid())
	q.exclude = not_these
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.8 or not game.world.water_at(hit["position"]).is_empty() and hit["position"].y < float(game.world.water_at(hit["position"])["level"]):
		return null
	var d := Decal.new()
	d.texture_albedo = PICTURES[kind]
	d.size = Vector3(wide, 0.5, long if long > 0.0 else wide)
	d.normal_fade = 0.6  # Only on what lies, not up the walls.
	d.upper_fade = 0.05
	d.lower_fade = 0.05
	d.distance_fade_enabled = true
	d.distance_fade_begin = 45.0
	d.distance_fade_length = 20.0
	game.world.add_child(d)
	d.global_position = hit["position"]
	d.rotation.y = yaw
	d.modulate.a = 0.0
	all.append(d)
	var t := d.create_tween()
	if grows > 0.0:
		var full := d.size
		d.size = Vector3(full.x * 0.15, full.y, full.z * 0.15)
		t.tween_property(d, "size", full, grows).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		t.parallel().tween_property(d, "modulate:a", 1.0, 0.6)
	else:
		t.tween_property(d, "modulate:a", 1.0, 0.25)
	t.tween_interval(STAYS if game.nature.wet < 0.4 or kind == "scuff" else STAYS * 0.3)
	t.tween_property(d, "modulate:a", 0.0, 12.0)
	t.tween_callback(_gone.bind(d))
	while all.size() > MOST:
		var old: Decal = all.pop_front()
		if is_instance_valid(old):
			var away := old.create_tween()
			away.tween_property(old, "modulate:a", 0.0, 2.0)
			away.tween_callback(old.queue_free)
	return d

func _gone(d: Decal) -> void:
	all.erase(d)
	d.queue_free()
