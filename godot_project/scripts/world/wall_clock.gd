extends Node3D
## A round clock whose hands show the time of the game. The wall is behind it, at z = 0.

const Joinery := preload("res://scripts/world/joinery.gd")

var hour_hand: Node3D
var minute_hand: Node3D

func _ready() -> void:
	Joinery.stamp(self, "home clock", Vector3.ZERO, 0.0, func(q: Node3D) -> void: Joinery.Indoor.model(q, "wall_clock", [Joinery.WALNUT]))
	hour_hand = _hand("clock_hour", 0.034)
	minute_hand = _hand("clock_minute", 0.040)

func _hand(id: String, out: float) -> Node3D:
	return Joinery.stamp(self, "home " + id, Vector3(0, 0, out), 0.0, func(q: Node3D) -> void: Joinery.Indoor.model(q, id, []))

func _process(_delta: float) -> void:
	hour_hand.rotation.z = -TAU * fmod(PrayerClock.hour, 12.0) / 12.0
	minute_hand.rotation.z = -TAU * fmod(PrayerClock.hour, 1.0)
