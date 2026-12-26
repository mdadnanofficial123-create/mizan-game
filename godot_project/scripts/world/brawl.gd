extends RefCounted
## Clips for grappling, for things swung as weapons, and for being under arrest. See rig.gd for how a pose is written.

const LOOPS := ["clinch", "clinched", "choke", "choked", "limp", "hands_up", "cuffed", "kneel_up"]
const FEET := {"leg_l": {"to": Vector3(0.060, 0.045, 0.10)}, "leg_r": {"to": Vector3(-0.070, 0.045, -0.11)}}

static func _with(p: Dictionary, more: Dictionary) -> Dictionary:
	var out := p.duplicate(true)
	out.merge(more, true)
	return out

static func frames(guard: Dictionary, stand: Dictionary) -> Dictionary:
	# Both hands at the collar of somebody an arm's length away.
	var grip := {"from": "chest", "to": Vector3(0.045, 0.095, 0.215), "elbow": Vector3(0.9, -0.8, 0), "hand": Vector3(-0.25, 0.25, 1), "palm": Vector3(-0.55, -0.7, 0.1), "curl": 0.95}
	var clinch := _with(FEET, {"dip": Vector3(0, -0.045, 0.01), "pelvis": Vector3(11, 0, 0), "spine": Vector3(4, 0, 0), "head": Vector3(-8, 0, 0), "arm": grip})
	var clinch2 := _with(clinch, {"dip": Vector3(0.010, -0.055, 0.02), "pelvis": Vector3(13, 5, 0)})
	# The one who is held: hands on the other's wrists, leaning away.
	var wrists := {"from": "chest", "to": Vector3(0.060, -0.020, 0.150), "elbow": Vector3(1, -0.5, -0.2), "hand": Vector3(-0.35, 0.55, 0.8), "palm": Vector3(-0.8, 0, -0.4), "curl": 0.8}
	var held := {"dip": Vector3(0, -0.03, -0.03), "pelvis": Vector3(-7, 0, 0), "spine": Vector3(6, 0, 0), "head": Vector3(-10, 8, 0), "leg_l": {"to": Vector3(0.065, 0.045, 0.06)}, "leg_r": {"to": Vector3(-0.065, 0.045, -0.13)}, "arm": wrists}
	var held2 := _with(held, {"dip": Vector3(-0.018, -0.045, -0.02), "pelvis": Vector3(-3, -13, 5), "head": Vector3(-6, -16, 0)})
	# A blow while the left hand keeps its hold.
	var back := _with(clinch, {"spine": Vector3(2, -28, 0), "arm_l": grip, "arm_r": {"from": "chest", "to": Vector3(-0.120, 0.010, -0.01), "elbow": Vector3(-0.7, -0.4, -1), "hand": Vector3(0.1, 0.1, 1), "palm": Vector3(0.9, -0.3, 0), "curl": 1.0}})
	back.erase("arm")
	var blow := _with(back, {"spine": Vector3(8, 26, 0), "arm_r": {"from": "chest", "to": Vector3(0.010, 0.110, 0.250), "elbow": Vector3(-0.9, -0.3, 0), "hand": Vector3(0.15, 0.1, 1), "palm": Vector3(0.3, -1, 0), "curl": 1.0}})
	var struck := _with(held, {"dip": Vector3(0, -0.045, -0.05), "spine": Vector3(-4, 24, 0), "head": Vector3(-12, 38, -12)})
	# Turned over the hip and let go.
	var wind := _with(clinch, {"dip": Vector3(0, -0.095, 0), "pelvis": Vector3(16, 22, 0), "spine": Vector3(6, 18, 0)})
	var heave := _with(clinch, {"dip": Vector3(0, -0.03, 0.05), "pelvis": Vector3(20, -34, 0), "spine": Vector3(14, -30, 0), "arm": {"from": "chest", "to": Vector3(0.070, -0.040, 0.290), "elbow": Vector3(0.8, -0.6, 0), "hand": Vector3(-0.1, -0.1, 1), "palm": Vector3(-0.3, -0.9, 0), "curl": 0.3}})
	# An arm around the neck from behind.
	var choke := _with(FEET, {"dip": Vector3(0, -0.02, -0.02), "pelvis": Vector3(-6, 0, 0), "spine": Vector3(5, 0, 0), "head": Vector3(6, -20, 0),
		"arm_r": {"from": "chest", "to": Vector3(0.070, 0.100, 0.150), "elbow": Vector3(-0.5, -0.5, 1), "hand": Vector3(0.75, 0.2, -0.6), "palm": Vector3(-0.4, -0.2, -1), "curl": 0.8},
		"arm_l": {"from": "chest", "to": Vector3(0.090, 0.065, 0.165), "elbow": Vector3(1, -0.7, 0.1), "hand": Vector3(-0.5, 0.6, 0.4), "palm": Vector3(-0.6, 0, -0.8), "curl": 0.85}})
	var choke2 := _with(choke, {"dip": Vector3(0.012, -0.032, -0.03), "pelvis": Vector3(-9, 4, 0)})
	var gasp := {"dip": Vector3(0, -0.045, 0.01), "pelvis": Vector3(-9, 0, 0), "spine": Vector3(-3, 0, 0), "head": Vector3(-18, 0, 0), "leg_l": {"to": Vector3(0.07, 0.045, 0.13)}, "leg_r": {"to": Vector3(-0.07, 0.045, 0.02)},
		"arm": {"from": "chest", "to": Vector3(0.045, 0.080, 0.110), "elbow": Vector3(1, -0.6, 0.2), "hand": Vector3(-0.45, 0.85, 0), "palm": Vector3(-0.3, 0, -1), "curl": 0.7}}
	var gasp2 := _with(gasp, {"dip": Vector3(0.02, -0.065, 0.015), "pelvis": Vector3(-5, 12, 4), "head": Vector3(-12, 16, 6)})
	var limp := {"dip": Vector3(0, -0.13, 0.02), "pelvis": Vector3(-4, 0, 4), "spine": Vector3(16, 0, 6), "head": Vector3(30, 8, 12), "leg_l": {"to": Vector3(0.06, 0.05, 0.12)}, "leg_r": {"to": Vector3(-0.07, 0.05, 0.06)}, "arm": {"up": Vector3(0.12, -1, 0.05), "fore": Vector3(0.04, -1, 0.1), "curl": 0.3}}
	# Something long in the right hand: over the head and down, then back across.
	var high := _with(guard, {"spine": Vector3(-6, -26, 0), "arm_r": {"from": "chest", "to": Vector3(-0.110, 0.230, -0.020), "elbow": Vector3(-1, 0.1, -0.3), "hand": Vector3(0.1, 1, -0.3), "palm": Vector3(0.95, 0, 0.2), "curl": 1.0}})
	var down := _with(guard, {"dip": Vector3(0, -0.05, 0.05), "pelvis": Vector3(16, 6, 0), "spine": Vector3(14, 26, 0), "head": Vector3(-14, -6, 0), "arm_r": {"from": "chest", "to": Vector3(-0.005, 0.020, 0.300), "elbow": Vector3(-0.9, -0.5, 0), "hand": Vector3(0.1, -0.75, 0.65), "palm": Vector3(1, 0, 0.1), "curl": 1.0}})
	var past := _with(down, {"dip": Vector3(0, -0.07, 0.05), "spine": Vector3(20, 40, 0), "arm_r": {"from": "chest", "to": Vector3(0.090, -0.130, 0.200), "elbow": Vector3(-0.9, -0.3, 0.2), "hand": Vector3(0.6, -0.75, 0.2), "palm": Vector3(0.6, 0.4, -0.6), "curl": 1.0}})
	var over := _with(guard, {"spine": Vector3(0, 38, 0), "arm_r": {"from": "chest", "to": Vector3(0.110, 0.090, 0.130), "elbow": Vector3(-0.8, -0.2, 0.8), "hand": Vector3(0.9, 0.35, -0.1), "palm": Vector3(0, -0.4, -1), "curl": 1.0}})
	var across := _with(guard, {"dip": Vector3(-0.01, -0.04, 0.04), "pelvis": Vector3(8, -24, 0), "spine": Vector3(6, -20, 0), "arm_r": {"from": "chest", "to": Vector3(-0.080, 0.070, 0.270), "elbow": Vector3(-0.9, -0.6, 0), "hand": Vector3(-0.6, -0.05, 0.8), "palm": Vector3(0, -1, 0), "curl": 1.0}})
	# Surrender.
	var up := {"dip": Vector3(0, -0.015, 0), "head": Vector3(-4, 0, 0), "arm": {"to": Vector3(0.185, 0.930, 0.050), "elbow": Vector3(1, -0.6, 0.1), "hand": Vector3(0.05, 1, 0.05), "palm": Vector3(0, 0, 1), "curl": 0.04}}
	var up2 := _with(up, {"dip": Vector3(0.006, -0.022, 0), "arm": {"to": Vector3(0.180, 0.915, 0.058), "elbow": Vector3(1, -0.6, 0.1), "hand": Vector3(0.08, 1, 0.08), "palm": Vector3(0, 0, 1), "curl": 0.1}})
	var behind := {"from": "hips", "to": Vector3(0.022, 0.050, -0.115), "elbow": Vector3(1, -0.1, -0.7), "hand": Vector3(-0.45, -0.9, 0.05), "palm": Vector3(0.1, 0, -1), "curl": 0.45}
	var cuffed := _with(stand, {"pelvis": Vector3(5, 0, 0), "spine": Vector3(8, 0, 0), "head": Vector3(14, 0, 0)})
	cuffed.erase("arm_l")
	cuffed.erase("arm_r")
	cuffed["arm"] = behind
	var cuffed2 := _with(cuffed, {"dip": Vector3(-0.006, -0.012, 0), "head": Vector3(17, 5, 0)})
	# Another person's wrists are brought behind their back and locked.
	var take := _with(FEET, {"dip": Vector3(0, -0.04, 0), "pelvis": Vector3(16, 0, 0), "spine": Vector3(8, 0, 0), "head": Vector3(12, 0, 0), "arm": {"to": Vector3(0.055, 0.520, 0.230), "elbow": Vector3(0.9, -0.5, -0.4), "hand": Vector3(-0.3, -0.2, 1), "palm": Vector3(-0.9, 0, 0), "curl": 0.7}})
	var lock := _with(take, {"spine": Vector3(8, 10, 0), "arm_r": {"to": Vector3(-0.010, 0.500, 0.250), "elbow": Vector3(-0.9, -0.4, -0.4), "hand": Vector3(0.25, -0.35, 1), "palm": Vector3(0.6, -0.6, 0), "curl": 0.8}})
	return {
		"clinch": [[0.0, clinch], [0.55, clinch2], [1.1, clinch]],
		"clinched": [[0.0, held], [0.32, held2], [0.64, held]],
		"clinch_hit": [[0.0, clinch], [0.13, back], [0.25, blow], [0.32, blow], [0.55, clinch]],
		"clinched_hit": [[0.0, held], [0.08, struck], [0.24, struck], [0.55, held]],
		"heave": [[0.0, clinch], [0.18, wind], [0.36, heave], [0.50, heave], [0.85, guard]],
		"choke": [[0.0, choke], [0.6, choke2], [1.2, choke]],
		"choked": [[0.0, gasp], [0.28, gasp2], [0.56, gasp]],
		"limp": [[0.0, limp], [1.0, limp]],
		"swing_a": [[0.0, guard], [0.17, high], [0.29, down], [0.36, past], [0.64, guard]],
		"swing_b": [[0.0, guard], [0.15, over], [0.27, across], [0.34, across], [0.60, guard]],
		"hands_up": [[0.0, up], [0.7, up2], [1.4, up]],
		"cuffed": [[0.0, cuffed], [1.3, cuffed2], [2.6, cuffed]],
		"cuffing": [[0.0, stand], [0.30, take], [0.75, take], [0.95, lock], [1.25, lock], [1.60, stand]],
	}
