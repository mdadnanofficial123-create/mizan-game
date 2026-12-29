extends RefCounted
## The poses people hold: prayer, wudu, sitting and work. See rig.gd for how a pose is written.

const Moves := preload("res://scripts/world/moves.gd")
const Rig := preload("res://scripts/world/rig.gd")
const Recorded := preload("res://scripts/world/recorded.gd")
const Look := preload("res://scripts/world/character_look.gd")

const DOWN := Vector3(0, -1, 0)
const AHEAD := Vector3(0, 0, 1)

# Legs shared by several poses. Lengths are shares of the body height.
const KNEEL := {"hips": Vector3(0, 0.128, -0.03),
	"leg_l": {"thigh": Vector3(0.20, -0.35, 1), "shin": Vector3(-0.30, -0.07, -1), "knee": Vector3(0, 0.3, 1), "foot": Vector3(-0.35, -0.02, -1), "top": Vector3(0, -1, 0)},
	"leg_r": {"thigh": Vector3(-0.20, -0.35, 1), "shin": Vector3(-0.06, 0.34, -1), "knee": Vector3(0, 0.3, 1), "foot": Vector3(0, -1, -0.12), "top": Vector3(0, 0, 1), "toes": Vector3(0, -0.05, 1), "toe_top": Vector3(0, 1, 0)}}
const SEAT := {"hips": Vector3(0, 0.305, 0), "leg": {"to": Vector3(0.062, 0.045, 0.225), "knee": Vector3(0.15, 1, 1)}}
const ON_LAP := {"from": "shin", "to": Vector3(-0.012, 0.052, -0.055), "elbow": Vector3(0.7, -0.3, -0.7), "hand": Vector3(-0.05, -0.12, 1), "palm": Vector3(0, -1, -0.1), "curl": 0.16}

const STREAM := 0.595  # See tap() in masjid.gd.

const TABLE := {
	"stand": {},
	# --- Salah ---
	"takbir": {"head": Vector3(6, 0, 0), "arm": {"to": Vector3(0.128, 0.835, 0.055), "elbow": Vector3(1, -0.9, 0.1), "hand": Vector3(0.05, 1, 0.03), "palm": Vector3(-0.1, 0, 1), "curl": 0.06}},
	"qiyam": {"head": Vector3(16, 0, 0), "arm_l": {"to": Vector3(0.050, 0.715, 0.103), "elbow": Vector3(1, -0.8, -0.2), "hand": Vector3(-1, 0.10, 0.12), "palm": Vector3(0, 0, -1), "curl": 0.12},
		"arm_r": {"to": Vector3(-0.030, 0.722, 0.128), "elbow": Vector3(-1, -0.8, -0.2), "hand": Vector3(1, 0.02, 0.0), "palm": Vector3(0, 0, -1), "curl": 0.3}},
	"ruku": {"dip": Vector3(0, -0.006, -0.075), "pelvis": Vector3(78, 0, 0), "spine": Vector3(9, 0, 0), "head": Vector3(-8, 0, 0),
		"arm": {"from": "shin", "to": Vector3(0.012, 0.040, 0.043), "elbow": Vector3(1, 0.3, 0.2), "hand": Vector3(0.05, -1, 0.12), "palm": Vector3(0, -0.1, -1), "curl": 0.14}},
	"sujud": {"hips": Vector3(0, 0.268, -0.055), "pelvis": Vector3(106, 0, 0), "spine": Vector3(20, 0, 0), "head": Vector3(-14, 0, 0),
		"leg": {"to": Vector3(0.056, 0.104, -0.245), "knee": Vector3(0.05, -1, 1), "foot": Vector3(0, -1, -0.12), "top": AHEAD, "toes": Vector3(0, -0.05, 1), "toe_top": Vector3(0, 1, 0)},
		"arm": {"to": Vector3(0.135, 0.030, 0.215), "elbow": Vector3(0.9, 0.0, -0.9), "hand": Vector3(-0.06, -0.06, 1), "palm": DOWN, "curl": 0.02, "thumb": 0.0}},
	"sit": {"with": "KNEEL", "spine": Vector3(3, 0, 0), "head": Vector3(18, 0, 0), "arm": ON_LAP},
	# The right index finger points while the shahada is said.
	"tashahhud": {"with": "KNEEL", "spine": Vector3(3, 0, 0), "head": Vector3(20, 0, 0), "arm": ON_LAP, "arm_r": {"curl": 0.95, "index": 0.0, "thumb": 0.9}},
	"salam_right": {"with": "KNEEL", "spine": Vector3(3, 0, 0), "head": Vector3(4, -72, 0), "arm": ON_LAP},
	"salam_left": {"with": "KNEEL", "spine": Vector3(3, 0, 0), "head": Vector3(4, 72, 0), "arm": ON_LAP},
	"dua": {"with": "KNEEL", "spine": Vector3(3, 0, 0), "head": Vector3(14, 0, 0), "arm": {"from": "chest", "to": Vector3(0.040, 0.035, 0.150), "elbow": Vector3(0.6, -1, -0.2), "hand": Vector3(-0.10, 0.62, 0.75), "palm": Vector3(-0.1, 0.75, -0.65), "curl": 0.16}},
	"dua_stand": {"head": Vector3(8, 0, 0), "arm": {"from": "chest", "to": Vector3(0.040, 0.035, 0.150), "elbow": Vector3(0.6, -1, -0.2), "hand": Vector3(-0.10, 0.62, 0.75), "palm": Vector3(-0.1, 0.75, -0.65), "curl": 0.16}},
	# --- Sitting and riding ---
	"bench": {"with": "SEAT", "spine": Vector3(4, 0, 0), "arm": ON_LAP},
	"ground": {"hips": Vector3(0, 0.072, -0.06), "pelvis": Vector3(-6, 0, 0), "spine": Vector3(12, 0, 0), "leg_l": {"thigh": Vector3(0.75, 0.12, 0.8), "shin": Vector3(-1, -0.22, 0.10), "knee": Vector3(0.6, 0.5, 1), "foot": Vector3(-0.7, -0.1, 0.6)}, "leg_r": {"thigh": Vector3(-0.75, 0.10, 0.8), "shin": Vector3(1, -0.22, -0.30), "knee": Vector3(-0.6, 0.5, 1), "foot": Vector3(0.7, -0.1, 0.6)}, "arm": ON_LAP},
	# At a folding stand with the Qur'an, on the floor. The right hand is free for the page: quran.gd.
	"q_sit": {"like": "ground", "pelvis": Vector3(2, 0, 0), "spine": Vector3(22, 0, 0), "head": Vector3(22, 0, 0), "arm": {"from": "shin", "to": Vector3(-0.004, 0.050, -0.075), "elbow": Vector3(0.35, -0.8, -0.5), "hand": Vector3(-0.12, -0.25, 1), "palm": Vector3(0, -1, -0.2), "curl": 0.22}},
	"sofa": {"with": "SEAT", "pelvis": Vector3(-14, 0, 0), "spine": Vector3(4, 0, 0), "head": Vector3(8, 0, 0), "arm": ON_LAP, "arm_l": {"to": Vector3(0.02, 0.055, -0.09)}},
	"cycle": {"dip": Vector3(0, 0.040, 0), "pelvis": Vector3(14, 0, 0), "head": Vector3(-8, 0, 0), "leg": {"thigh": Vector3(0.1, -0.5, 0.8), "shin": Vector3(0, -1, -0.1)},
		"arm": {"up": Vector3(0.18, -0.75, 0.6), "fore": Vector3(0.0, -0.1, 1), "world": true, "hand": Vector3(0, -0.15, 1), "palm": DOWN, "curl": 0.75}},
	"drive": {"with": "SEAT", "pelvis": Vector3(-10, 0, 0), "arm": {"from": "chest", "to": Vector3(0.09, -0.05, 0.21), "hand": Vector3(-0.3, 0.6, 0.8), "palm": Vector3(-0.8, -0.2, 0.3), "curl": 0.8}},
	"cradle": {"head": Vector3(24, 0, 0), "arm_l": {"from": "chest", "to": Vector3(0.01, -0.055, 0.155), "elbow": Vector3(1, -0.8, 0), "hand": Vector3(-1, 0.05, 0.1), "palm": Vector3(0, 0.9, -0.4), "curl": 0.3},
		"arm_r": {"from": "chest", "to": Vector3(-0.055, -0.075, 0.150), "elbow": Vector3(-1, -0.8, 0), "hand": Vector3(1, 0.1, 0.15), "palm": Vector3(0, 0.9, -0.4), "curl": 0.3}},
	"carry": {"spine": Vector3(-3, 0, 0), "arm": {"from": "chest", "to": Vector3(0.095, -0.120, 0.120), "elbow": Vector3(0.8, -1, -0.5), "hand": Vector3(-0.35, -0.1, 1), "palm": Vector3(-0.75, 0.65, 0), "curl": 0.25}},
	# --- Eating, drinking and holding things, over any legs ---
	"at_ease": {"dip": Vector3(0.006, -0.010, 0), "leg_l": {"to": Vector3(0.045, 0.045, 0.012), "knee": Vector3(0.22, 0, 1)}, "leg_r": {"to": Vector3(-0.052, 0.045, -0.012), "knee": Vector3(-0.30, 0, 1)}},
	"eat_hold": {"spine": Vector3(4, 0, 0), "head": Vector3(14, -4, 0), "arm_r": {"from": "chest", "to": Vector3(-0.045, -0.055, 0.160), "elbow": Vector3(-0.8, -1, -0.2), "hand": Vector3(0.45, 0.25, 0.85), "palm": Vector3(0.75, 0.55, -0.3), "curl": 0.62}},
	"eat_bite": {"spine": Vector3(7, 0, 0), "head": Vector3(9, 0, 0), "arm_r": {"from": "head", "to": Vector3(-0.058, -0.072, 0.112), "elbow": Vector3(-0.85, -0.9, 0.15), "hand": Vector3(0.70, 0.62, -0.05), "palm": Vector3(0.45, 0.1, -0.9), "curl": 0.62}},
	"hand_out": {"spine": Vector3(5, 0, 0), "head": Vector3(10, 0, 0), "arm_r": {"from": "chest", "to": Vector3(-0.030, -0.035, 0.265), "elbow": Vector3(-0.7, -1, -0.2), "hand": Vector3(0.12, 0.05, 1), "palm": Vector3(0.15, 1, 0), "curl": 0.22}},
	"tiller": {"spine": Vector3(4, 8, 0), "arm": ON_LAP, "arm_r": {"from": "hips", "to": Vector3(-0.13, 0.11, -0.10), "elbow": Vector3(-0.9, -0.6, -0.5), "hand": Vector3(0.1, -0.1, -1), "palm": Vector3(0, -1, 0), "curl": 0.8}},
	"phone_look": {"spine": Vector3(5, 0, 0), "head": Vector3(24, -6, 0), "arm_r": {"from": "chest", "to": Vector3(-0.030, 0.015, 0.190), "elbow": Vector3(-0.6, -1, -0.2), "hand": Vector3(0.30, 0.85, 0.35), "palm": Vector3(0.25, 0.30, -0.9), "curl": 0.42, "thumb": 0.55}},
	"phone_tap": {"spine": Vector3(5, 0, 0), "head": Vector3(25, -5, 0), "arm_r": {"from": "chest", "to": Vector3(-0.030, 0.012, 0.188), "elbow": Vector3(-0.6, -1, -0.2), "hand": Vector3(0.30, 0.85, 0.35), "palm": Vector3(0.25, 0.30, -0.9), "curl": 0.42, "thumb": 0.12}},
	"phone_shoot": {"spine": Vector3(-2, 0, 0), "head": Vector3(0, 0, 0), "arm_r": {"from": "head", "to": Vector3(-0.035, -0.030, 0.215), "elbow": Vector3(-0.8, -1, 0), "hand": Vector3(0.35, 0.9, 0.05), "palm": Vector3(0.25, 0, -1), "curl": 0.4}, "arm_l": {"from": "head", "to": Vector3(0.040, -0.035, 0.205), "elbow": Vector3(0.8, -1, 0), "hand": Vector3(-0.45, 0.85, 0.05), "palm": Vector3(-0.3, 0, -1), "curl": 0.35}},
	"phone_ear": {"head": Vector3(4, -4, -7), "arm_r": {"from": "head", "to": Vector3(-0.066, 0.010, 0.030), "elbow": Vector3(-1, -0.9, 0.2), "hand": Vector3(0.05, 0.97, -0.15), "palm": Vector3(1, 0, 0.05), "curl": 0.45}},
	"drink_hold": {"spine": Vector3(3, 0, 0), "head": Vector3(10, -4, 0), "arm_r": {"from": "chest", "to": Vector3(-0.060, -0.060, 0.165), "elbow": Vector3(-0.8, -1, -0.2), "hand": Vector3(0.35, 0.05, 1), "palm": Vector3(1, 0, -0.3), "curl": 0.72}},
	"drink_up": {"spine": Vector3(-3, 0, 0), "head": Vector3(-19, 0, 0), "arm_r": {"from": "head", "to": Vector3(-0.045, -0.030, 0.150), "elbow": Vector3(-0.8, -0.7, 0.4), "hand": Vector3(0.40, 0.88, 0.10), "palm": Vector3(0.85, -0.3, 0.30), "curl": 0.72}},
	"spray": {"spine": Vector3(6, 0, 0), "head": Vector3(6, 0, 0), "arm": {"from": "chest", "to": Vector3(0.030, -0.035, 0.200), "elbow": Vector3(0.8, -0.9, -0.2), "hand": Vector3(-0.2, 0, 1), "palm": Vector3(-0.9, 0, 0), "curl": 0.8}},
	# --- Off their feet ---
	"flung_back": {"hips": Vector3(0, 0.40, 0), "pelvis": Vector3(-46, 0, 8), "spine": Vector3(18, 8, 0), "head": Vector3(26, 0, 0), "leg_l": {"thigh": Vector3(0.18, -0.10, 1), "shin": Vector3(0.05, -0.55, 0.8)}, "leg_r": {"thigh": Vector3(-0.22, -0.55, 1), "shin": Vector3(-0.05, -0.9, 0.35)},
		"arm_l": {"up": Vector3(0.9, 0.1, 0.35), "fore": Vector3(0.4, 0.5, 0.9), "curl": 0.2}, "arm_r": {"up": Vector3(-0.8, 0.3, 0.2), "fore": Vector3(-0.5, 0.2, 0.9), "curl": 0.2}},
	"flung_front": {"hips": Vector3(0, 0.38, 0), "pelvis": Vector3(58, 0, -6), "spine": Vector3(-14, 6, 0), "head": Vector3(-26, 0, 0), "leg_l": {"thigh": Vector3(0.15, -0.45, -0.9), "shin": Vector3(0.05, 0.05, -1)}, "leg_r": {"thigh": Vector3(-0.15, -0.8, -0.5), "shin": Vector3(-0.05, -0.25, -1)},
		"arm": {"up": Vector3(0.4, -0.1, 1), "fore": Vector3(0.05, 0.25, 1), "curl": 0.05}},
	# Out of a rolling vehicle: folded low, one leg still pushing off, the arms ahead for the ground. The loose body takes over from here.
	"bail": {"hips": Vector3(0, 0.36, 0), "pelvis": Vector3(38, 0, -8), "spine": Vector3(22, 8, 0), "head": Vector3(-24, 0, 0), "leg_l": {"thigh": Vector3(0.12, -0.45, 1), "shin": Vector3(0.05, -1, -0.45)}, "leg_r": {"thigh": Vector3(-0.15, -1, 0.05), "shin": Vector3(-0.05, -0.55, -1)},
		"arm": {"up": Vector3(0.45, -0.45, 1), "fore": Vector3(-0.1, -0.05, 1), "curl": 0.1}},
	"lying": {"hips": Vector3(0, 0.062, 0), "pelvis": Vector3(-86, 0, 0), "spine": Vector3(-2, 4, 0), "head": Vector3(6, 24, 0), "leg_l": {"thigh": Vector3(0.12, 0.0, 1), "shin": Vector3(0.10, -0.02, 1), "knee": Vector3(0.2, 1, 0), "foot": Vector3(0.5, 0.75, 0.3), "top": Vector3(0.2, 0.3, -1)}, "leg_r": {"thigh": Vector3(-0.18, 0.62, 0.8), "shin": Vector3(0.0, -0.72, 0.55), "knee": Vector3(-0.2, 1, 0.2)},
		"arm_l": {"up": Vector3(1, -0.05, -0.35), "fore": Vector3(0.75, -0.04, -0.6), "world": true, "palm": Vector3(0, 1, 0), "curl": 0.35}, "arm_r": {"from": "chest", "to": Vector3(-0.03, 0.105, 0.085), "elbow": Vector3(-1, 0.1, 0), "hand": Vector3(1, 0, 0.2), "palm": Vector3(0, -1, 0), "curl": 0.3}},
	"prone": {"hips": Vector3(0, 0.068, 0), "pelvis": Vector3(87, 0, 0), "spine": Vector3(-3, 0, 0), "head": Vector3(-6, 52, 0), "leg_l": {"thigh": Vector3(0.10, -0.02, -1), "shin": Vector3(0.06, 0.02, -1), "knee": Vector3(0, -1, 0), "foot": Vector3(0.3, -0.1, -1), "top": Vector3(0, -1, 0)}, "leg_r": {"thigh": Vector3(-0.55, -0.02, -0.8), "shin": Vector3(0.1, 0.0, -1), "knee": Vector3(-0.5, -1, 0), "foot": Vector3(-0.3, -0.1, -1), "top": Vector3(0, -1, 0)},
		"arm": {"up": Vector3(0.95, -0.08, 0.35), "fore": Vector3(-0.25, -0.08, 1), "world": true, "palm": Vector3(0, -1, 0), "curl": 0.1}},
	"sit_up": {"hips": Vector3(0, 0.075, -0.16), "pelvis": Vector3(-26, 0, 0), "spine": Vector3(20, 0, 0), "head": Vector3(12, 0, 0), "leg_l": {"to": Vector3(0.07, 0.045, 0.14), "knee": Vector3(0.2, 1, 0.3)}, "leg_r": {"to": Vector3(-0.08, 0.045, 0.23), "knee": Vector3(-0.3, 1, 0.2)},
		"arm": {"to": Vector3(0.15, 0.03, -0.27), "elbow": Vector3(0.6, 0.2, -1), "hand": Vector3(0.3, 0, -1), "palm": Vector3(0, -1, 0), "curl": 0.05}},
	# --- Wudu. The legs come from the base pose, on the stool at the taps. "water" puts a hand so that the stream falls on it ("water": how high, in metres);
	# "turns": "head" tells a place and the way of a hand from the face, which is where the skin was measured. ---
	"w_hands": {"spine": Vector3(26, 0, 0), "head": Vector3(8, 0, 0), "arm_l": {"to": Vector3(0.030, 0, 0), "water": 0.44, "elbow": Vector3(0.9, -0.7, -0.3), "hand": Vector3(-0.45, -0.15, 0.9), "palm": Vector3(-0.35, 0.9, 0.1), "curl": 0.34},
		"arm_r": {"to": Vector3(-0.034, 0, 0), "water": 0.485, "elbow": Vector3(-0.9, -0.7, -0.3), "hand": Vector3(0.45, -0.20, 0.9), "palm": Vector3(0.25, -0.95, -0.1), "curl": 0.40}},
	"w_cup": {"spine": Vector3(24, 0, 0), "head": Vector3(8, 0, 0), "arm": ON_LAP, "arm_r": {"from": "", "to": Vector3(-0.034, 0, 0), "water": 0.47, "elbow": Vector3(-0.8, -0.8, -0.3), "hand": Vector3(0.28, 0.12, 0.95), "palm": Vector3(0.15, 0.98, 0), "curl": 0.42}},
	"w_fill": {"spine": Vector3(8, 0, 0), "head": Vector3(14, 0, 0), "arm_r": {"to": Vector3(-0.034, 0, 0), "water": 0.47, "ahead": 0.028, "elbow": Vector3(-0.8, -0.8, -0.3), "hand": Vector3(0.35, 0.05, 1), "palm": Vector3(1, 0, -0.3), "curl": 0.72}},
	"w_cups": {"spine": Vector3(26, 0, 0), "head": Vector3(8, 0, 0), "arm": {"to": Vector3(0.036, 0, 0), "water": 0.47, "elbow": Vector3(0.8, -0.8, -0.3), "hand": Vector3(-0.22, 0.12, 0.95), "palm": Vector3(-0.35, 0.92, 0), "curl": 0.36}},
	"w_mouth": {"spine": Vector3(14, 0, 0), "head": Vector3(12, 0, 0), "arm": ON_LAP,
		"arm_r": {"from": "head", "turns": "head", "to": Vector3(-0.064, -0.053, 0.108), "elbow": Vector3(-0.7, -1, 0.0), "hand": Vector3(0.92, 0.10, -0.38), "palm": Vector3(0, 0.72, -0.69), "curl": 0.42, "thumb": 0.3}},
	"w_nose": {"spine": Vector3(13, 0, 0), "head": Vector3(8, 0, 0), "arm": ON_LAP,
		"arm_r": {"from": "head", "turns": "head", "to": Vector3(-0.058, -0.040, 0.117), "elbow": Vector3(-0.7, -1, 0.0), "hand": Vector3(0.80, 0.45, -0.38), "palm": Vector3(-0.3, 0.25, -0.92), "curl": 0.55, "thumb": 0.3}},
	"w_face": {"spine": Vector3(22, 0, 0), "head": Vector3(14, 0, 0), "arm": {"from": "head", "turns": "head", "to": Vector3(0.036, -0.038, 0.090), "elbow": Vector3(0.7, -1, 0.1), "hand": Vector3(-0.14, 1, -0.10), "palm": Vector3(-0.25, 0, -1), "curl": 0.14, "thumb": 0.0}},
	"w_face_low": {"spine": Vector3(20, 0, 0), "head": Vector3(10, 0, 0), "arm": {"from": "head", "turns": "head", "to": Vector3(0.050, -0.078, 0.070), "elbow": Vector3(0.7, -1, 0.1), "hand": Vector3(-0.10, 1, -0.12), "palm": Vector3(-0.62, 0.05, -0.8), "curl": 0.2, "thumb": 0.0}},
	"w_right": {"spine": Vector3(24, 6, 0), "head": Vector3(8, -8, 0), "arm_r": {"to": Vector3(-0.020, 0, 0), "water": 0.45, "elbow": Vector3(-0.6, -1, -0.1), "hand": Vector3(0.12, -0.05, 1), "palm": Vector3(0.75, 0.6, 0), "curl": 0.22},
		"arm_l": {"along": ["forearm!", "hand!", 1.12], "to": Vector3(0.046, 0.032, -0.018), "elbow": Vector3(0.9, -0.5, 0.1), "hand": Vector3(-0.85, -0.1, 0.32), "palm": Vector3(-0.15, -1, 0), "curl": 0.5}},
	"w_right_up": {"spine": Vector3(20, 6, 0), "head": Vector3(10, -14, 0), "arm_r": {"to": Vector3(-0.020, 0, 0), "water": 0.47, "elbow": Vector3(-0.6, -1, -0.1), "hand": Vector3(0.12, 0.10, 1), "palm": Vector3(0.75, 0.6, 0), "curl": 0.22},
		"arm_l": {"along": ["forearm!", "hand!", 0.06], "to": Vector3(0.050, 0.034, -0.004), "elbow": Vector3(0.9, -0.5, 0.1), "hand": Vector3(-0.90, -0.15, 0.10), "palm": Vector3(-0.2, -1, 0), "curl": 0.6}},
	"w_left": {"mirror": "w_right"},
	"w_left_up": {"mirror": "w_right_up"},
	"w_head": {"spine": Vector3(8, 0, 0), "head": Vector3(14, 0, 0), "arm": {"from": "head", "turns": "head", "to": Vector3(0.069, 0.092, 0.066), "elbow": Vector3(1, -0.1, 0.4), "hand": Vector3(-0.72, 0.26, -0.62), "palm": Vector3(-0.2, -1, -0.15), "curl": 0.16}},
	"w_head_back": {"spine": Vector3(8, 0, 0), "head": Vector3(18, 0, 0), "arm": {"from": "head", "turns": "head", "to": Vector3(0.080, 0.030, -0.060), "elbow": Vector3(1, 0.05, 0.5), "hand": Vector3(-0.86, -0.06, -0.42), "palm": Vector3(-0.35, -0.1, 0.9), "curl": 0.26}},
	"w_ears": {"spine": Vector3(8, 0, 0), "head": Vector3(8, 0, 0), "arm": {"from": "head", "turns": "head", "to": Vector3(0.068, -0.054, 0.056), "elbow": Vector3(1, -0.7, 0.3), "hand": Vector3(-0.10, 0.75, -0.65), "palm": Vector3(-1, 0, 0), "curl": 0.7, "index": 0.08, "thumb": 0.2}},
	"w_foot_right": {"with": "SEAT", "spine": Vector3(38, -8, 0), "pelvis": Vector3(22, 0, 0), "head": Vector3(0, 0, 0), "leg_r": {"to": Vector3(-0.045, 0.110, 0.245), "knee": Vector3(-0.45, 1, 0.8), "foot": Vector3(0, -0.15, 1)},
		"arm_l": {"from": "foot!", "to": Vector3(0.042, 0.036, 0.014), "elbow": Vector3(1, 0, -0.3), "hand": Vector3(-0.75, -0.30, 0.55), "palm": Vector3(-0.2, -1, -0.1), "curl": 0.42},
		"arm_r": {"from": "foot", "to": Vector3(-0.050, 0.046, -0.014), "elbow": Vector3(-1, 0.1, 0.2), "hand": Vector3(0.34, -0.90, 0.20), "palm": Vector3(0.95, 0.1, 0.25), "curl": 0.4}},
	"w_foot_right_toes": {"with": "SEAT", "spine": Vector3(42, -8, 0), "pelvis": Vector3(24, 0, 0), "head": Vector3(-2, 0, 0), "leg_r": {"to": Vector3(-0.045, 0.110, 0.245), "knee": Vector3(-0.45, 1, 0.8), "foot": Vector3(0, -0.15, 1)},
		"arm_l": {"from": "foot!", "to": Vector3(0.044, 0.026, 0.056), "elbow": Vector3(1, 0, -0.3), "hand": Vector3(-0.80, -0.35, 0.45), "palm": Vector3(-0.2, -1, -0.1), "curl": 0.55},
		"arm_r": {"from": "foot", "to": Vector3(-0.050, 0.040, 0.002), "elbow": Vector3(-1, 0.1, 0.2), "hand": Vector3(0.36, -0.90, 0.20), "palm": Vector3(0.95, 0.1, 0.25), "curl": 0.4}},
	"w_foot_left": {"mirror": "w_foot_right"},
	"w_foot_left_toes": {"mirror": "w_foot_right_toes"},
	"w_dua": {"head": Vector3(-14, 0, 0), "arm": {"from": "chest", "to": Vector3(0.040, 0.035, 0.150), "elbow": Vector3(0.6, -1, -0.2), "hand": Vector3(-0.10, 0.62, 0.75), "palm": Vector3(-0.1, 0.75, -0.65), "curl": 0.16}},
}

## Where the hands go on a recorded way: from when to when, as shares of it, and whether they go from one firm thing to another (knees, floor, thighs) or along with
## the chest. The recorded people had them elsewhere before and after, and bending the arms alone would fling them about.
const HANDS := {"bow": [0.12, 0.85, false], "bow_up": [0.0, 0.9, false], "kneel": [0.35, 1.0, false], "kneel_up": [0.0, 0.7, false], "sujud_down": [0.0, 0.62, true], "sujud_up": [0.22, 0.95, true],
	"raise": [0.0, 0.9, false], "lower": [0.05, 1.0, false]}

static var _ready_poses := {}

## The full pose, with its shared legs filled in.
static func pose(id: String, base := "") -> Dictionary:
	var key := id + "|" + base
	if _ready_poses.has(key):
		return _ready_poses[key]
	var p: Dictionary = TABLE[id].duplicate(true)
	if p.has("like"):
		p.merge(pose(p["like"]))
	if p.has("mirror"):
		p = mirrored(pose(p["mirror"]))
	if p.has("with"):
		p.merge({"KNEEL": KNEEL, "SEAT": SEAT}[p["with"]])
		if p.has("leg_r") and not p.has("leg_l") and p.has("leg"):
			pass
	if base != "" and not p.has("with"):
		var b := pose(base)
		for k: String in ["hips", "dip", "leg", "leg_l", "leg_r"]:
			if b.has(k) and not p.has(k):
				p[k] = b[k]
	_ready_poses[key] = p
	return p

## Any pose held while sitting on a seat of this height. The feet keep to the floor in front of it.
static func on_seat(id: String, high: float, tall: float) -> Dictionary:
	var p: Dictionary = pose(id, "bench").duplicate(true)
	p["hips"] = seated("bench", high, tall)[0]["hips"]
	for side: String in ["arm", "arm_l", "arm_r"]:  # The palm lies in the stream, which falls STREAM metres ahead of the stool. A short body has to lean more.
		if p.has(side) and p[side].has("water"):
			p[side]["to"] = Vector3(p[side]["to"].x, float(p[side]["water"]) / tall, STREAM / tall - 0.052)
			p["spine"].x = maxf(p["spine"].x, 26.0 + (1.78 - tall) * 34.0)
	return p

## The same poses for somebody who stands at a tap, a basin or the rim of a fountain. `high`: where the hands meet the water, `ahead`: how far it is, in metres.
static func at_water(id: String, high: float, ahead: float, tall: float) -> Dictionary:
	var p: Dictionary = pose(id, "at_ease").duplicate(true)
	for side: String in ["arm", "arm_l", "arm_r"]:
		if p.has(side) and p[side].has("water"):
			p[side]["to"] = Vector3(p[side]["to"].x, (high + float(p[side]["water"]) - 0.46) / tall, ahead / tall - 0.052 + float(p[side].get("ahead", 0.0)))
	if p.has("arm") and p["arm"].get("from", "") == "shin":  # Nobody rests a hand on the knee while standing.
		p["arm"] = {}
	# The lower the water, the more the back and the hips bend.
	var low := clampf(0.60 - high / tall, 0.0, 0.42)
	# And the further away it is, as over a deep worktop, the more one leans to it.
	var far := clampf(ahead - 0.63, 0.0, 0.30)
	p["pelvis"] = Vector3(low * 125.0 + far * 75.0, 0, 0)
	p["spine"] = Vector3(12.0 + low * 60.0 + far * 60.0, 0, 0)
	p["dip"] = Vector3(0, -0.02 - low * 0.16, -low * 0.16)
	return p

## A sitting pose on a seat of this height, as [pose, how far the whole body must be lifted].
## Long legs fold more on a low seat. Short legs hang from a high one.
static func seated(id: String, high: float, tall: float) -> Array:
	var p: Dictionary = pose(id).duplicate(true)
	if not p.has("hips"):
		return [p, 0.0]
	var want := high / tall + 0.050
	var hips := clampf(want, 0.17, 0.305)
	p["hips"] = Vector3(0, hips, (p["hips"] as Vector3).z)
	return [p, (want - hips) * tall]

static func mirrored(p: Dictionary) -> Dictionary:
	var out := {}
	for k: String in p:
		var v: Variant = p[k]
		var to := k
		if k.ends_with("_l"):
			to = k.trim_suffix("_l") + "_r"
		elif k.ends_with("_r"):
			to = k.trim_suffix("_r") + "_l"
		if k in ["pelvis", "spine", "head"]:
			out[k] = (v as Vector3) * Vector3(1, -1, -1)
		elif k in ["hips", "dip"]:
			out[k] = (v as Vector3) * Rig.MIRROR
		elif v is Dictionary and to != k:
			out[to] = {}
			for j: String in v:
				out[to][j] = v[j] * Rig.MIRROR if v[j] is Vector3 else v[j]
		else:
			out[to] = v
	return out

## Moves somebody into a pose. `base` gives the legs for a pose that has none, such as "bench".
static func apply(model: Node3D, id: String, seconds := 0.7, base := "") -> void:
	take(model, pose(id, base), seconds)

## `lives` keeps the body moving while the pose is held, see _hold.
## `by` names a recorded movement that leads there, such as "sit_down". Without a recording the way is worked out.
static func take(model: Node3D, p: Dictionary, seconds := 0.5, by := "", lives := {}) -> void:
	var sk := Look.skeleton_of(model)
	var anim := model.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if anim:
		anim.stop(true)
	var goal := Rig.solve(sk, p)
	var d := Rig.info(sk)
	var from: Array[Quaternion] = []
	var used: Array[int] = []
	var late: Array[float] = []
	var known := Recorded.way(model, by) if by != "" else null
	for i in sk.get_bone_count():
		from.append(sk.get_bone_pose_rotation(i))
		# On a recorded way every joint moves, also one that ends as it began.
		if not d["face"][i] and (known or not from[i].is_equal_approx(goal["turn"][i])):
			used.append(i)
			late.append(0.24 * Moves._late(sk.get_bone_name(i)))
	var hips: int = d["ix"]["hips"]
	var start := sk.get_bone_pose_position(hips)
	var old: Variant = model.get_meta("pose_tween") if model.has_meta("pose_tween") else null
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	var now := []
	for i in sk.get_bone_count():
		now.append(sk.get_bone_global_pose(i))
	var from_ends := Rig.ends(d, now)
	var path := str(model.get_path_to(sk))
	var hands: Array = HANDS.get(by, [])
	var firm: bool = not hands.is_empty() and hands[2]
	var to_ends: Array = goal["ends"]
	if firm:
		from_ends = _firm(from_ends, (now[d["ix"]["chest"]] as Transform3D).orthonormalized())
		to_ends = _firm(to_ends, goal["chest"])
	var move := func(k: float) -> void:
		if known and k < 1.0:
			var b := Recorded.bent(known, sk, path, k, from, goal["turn"], start, goal["hips"])
			if hands.is_empty():
				Rig.limbs(d, b["turn"], b["hips"], Rig.between(from_ends, to_ends, smoothstep(0.0, 1.0, k), k, d["H"]), 2)
			else:
				var ends := Rig.between(from_ends, to_ends, smoothstep(0.0, 1.0, k), smoothstep(hands[0], hands[1], k), 0.0 if firm else d["H"])
				if firm:  # From the thighs over the floor and down on it.
					for n in [2, 3]:
						ends[n].origin.y += sin(PI * smoothstep(hands[0], hands[1], k)) * 0.03 * float(d["H"])
				Rig.limbs(d, b["turn"], b["hips"], ends, 4, firm)
			for i in used:
				sk.set_bone_pose_rotation(i, b["turn"][i])
			sk.set_bone_pose_position(hips, b["hips"])
			return
		# The trunk leads. Arms, hands and head arrive a little later, as they do in life.
		var turn := from.duplicate() as Array
		for n in used.size():
			var i := used[n]
			turn[i] = from[i].slerp(goal["turn"][i], smoothstep(0.0, 1.0, k * 1.24 - late[n]))
		var x := smoothstep(0.0, 1.0, k * 1.24)
		var hips_at := start.lerp(goal["hips"], x)
		if k < 1.0:
			Rig.limbs(d, turn, hips_at, Rig.between(from_ends, goal["ends"], x, smoothstep(0.0, 1.0, k * 1.24 - 0.12), d["H"]))
		else:
			for i in used:
				turn[i] = goal["turn"][i]
		for i in used:
			sk.set_bone_pose_rotation(i, turn[i])
		sk.set_bone_pose_position(hips, hips_at)
	if seconds <= 0.02 or not model.is_inside_tree():
		move.call(1.0)
		if not lives.is_empty() and model.is_inside_tree():
			_hold(model, sk, goal, lives)
		return
	var tween := model.create_tween()
	tween.tween_method(move, 0.0, 1.0, seconds)
	if not lives.is_empty():
		tween.tween_callback(_hold.bind(model, sk, goal, lives))
	model.set_meta("pose_tween", tween)

## The places of the hands seen from the ground instead of from the chest.
static func _firm(ends: Array, chest: Transform3D) -> Array:
	return [ends[0], ends[1], chest * (ends[2] as Transform3D), chest * (ends[3] as Transform3D)]

## Nobody holds a pose like a statue. How the trunk sways and breathes comes from the recording of somebody who stands ("idle").
## lives: {hips, back, head: how much of it, firm: the hands rest on something that does not move with the chest}.
static func _hold(model: Node3D, sk: Skeleton3D, goal: Dictionary, lives: Dictionary) -> void:
	var clip: String = lives.get("clip", "idle")
	var a := Recorded.way(model, clip)
	if a == null:
		return
	var since: float = model.get_meta("lives_" + clip, 0.0)  # Goes on where it was, or every pose would begin with the same movement.
	var d := Rig.info(sk)
	var ix: Dictionary = d["ix"]
	var path := str(model.get_path_to(sk))
	var parts := []  # [bone, track, its first turn turned round, how much]
	for b: Array in [["hips", "hips"], ["spine", "back"], ["chest", "back"], ["neck", "head"], ["head", "head"]]:
		var t := a.find_track("%s:%s" % [path, b[0]], Animation.TYPE_ROTATION_3D)
		if t >= 0 and lives.get(b[1], 0.0) > 0.0:
			parts.append([ix[b[0]], t, a.rotation_track_interpolate(t, since).inverse(), float(lives[b[1]])])
	var place := a.find_track(path + ":hips", Animation.TYPE_POSITION_3D)
	var first := a.position_track_interpolate(place, since)
	var firm: bool = lives.get("firm", false)
	var ends: Array = (goal["ends"] as Array).duplicate()
	if firm:
		ends = _firm(ends, goal["chest"])
	var legs: float = lives.get("hips", 0.0)
	var arms: Array[int] = []
	for bone: String in ["thigh", "shin", "foot"] if legs > 0.0 else []:
		arms.append_array([ix[bone + ".L"], ix[bone + ".R"]])
	for bone: String in ["upper_arm", "forearm", "hand"]:
		arms.append_array([ix[bone + ".L"], ix[bone + ".R"]])
	var rub: float = lives.get("rub", 0.0)
	var rubs := []
	for side: String in [".L", ".R"] if rub > 0.0 else []:
		rubs.append(_wrist(a, sk, path, side, since))
	var ends_at := ends.duplicate()
	var move := func(gone: float) -> void:
		var t := fmod(since + gone, a.length)
		model.set_meta("lives_" + clip, t)
		var cam := model.get_viewport().get_camera_3d()
		if cam and cam.global_position.distance_squared_to(model.global_position) > 200.0:
			return
		var turn: Array = (goal["turn"] as Array).duplicate()
		for p: Array in parts:
			turn[p[0]] = (turn[p[0]] as Quaternion) * Quaternion.IDENTITY.slerp(p[2] * a.rotation_track_interpolate(p[1], t), p[3])
			sk.set_bone_pose_rotation(p[0], turn[p[0]])
		var hips: Vector3 = goal["hips"] + (a.position_track_interpolate(place, t) - first) * legs
		if rub > 0.0:  # The small work of the hands, as it was recorded, round the place where they are.
			for n in 2:
				ends_at[n + 2].origin = ends[n + 2].origin + (_wrist(a, sk, path, [".L", ".R"][n], t) - rubs[n]).limit_length(0.05) * rub
		Rig.limbs(d, turn, hips, ends_at, 4, firm)
		for i in arms:
			sk.set_bone_pose_rotation(i, turn[i])
		sk.set_bone_pose_position(ix["hips"], hips)
	var tween := model.create_tween().set_loops()
	tween.tween_method(move, 0.0, a.length, a.length)
	model.set_meta("pose_tween", tween)

## Where the wrist is on the chest at a moment of a clip.
static func _wrist(a: Animation, sk: Skeleton3D, path: String, side: String, t: float) -> Vector3:
	var at := Transform3D.IDENTITY
	for bone: String in ["shoulder", "upper_arm", "forearm"]:
		var n := a.find_track("%s:%s" % [path, bone + side], Animation.TYPE_ROTATION_3D)
		var i := sk.find_bone(bone + side)
		at = at * Transform3D(Basis(a.rotation_track_interpolate(n, t)) if n >= 0 else sk.get_bone_rest(i).basis, sk.get_bone_rest(i).origin)
	return at * sk.get_bone_rest(sk.find_bone("hand" + side)).origin

## Points one limb along a direction in model space, at once. Used for pedalling.
static func aim(sk: Skeleton3D, bone: String, dir: Vector3) -> void:
	var i := sk.find_bone(bone)
	var rest := sk.get_bone_global_rest(i).basis.orthonormalized()
	var want := Basis(Quaternion(rest.y.normalized(), dir.normalized())) * rest
	var up := sk.get_bone_global_pose(sk.get_bone_parent(i)).basis.orthonormalized()
	sk.set_bone_pose_rotation(i, (up.inverse() * want).get_rotation_quaternion())

static func stop(model: Node3D) -> void:
	var old: Variant = model.get_meta("pose_tween") if model.has_meta("pose_tween") else null
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()

static func release(model: Node3D) -> void:
	model.remove_meta("prays_in")
	model.set_meta("prays_run", int(model.get_meta("prays_run", 0)) + 1)
	var old: Variant = model.get_meta("pose_tween") if model.has_meta("pose_tween") else null
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	Look.skeleton_of(model).get_node("Alive").flow(0.4)
	Look.skeleton_of(model).reset_bone_poses()
	Look.idle(model)
