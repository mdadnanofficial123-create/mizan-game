shader_type spatial;
// The front of a tower of the far city: rows of windows with depth, blinds and rooms, all calculated on a flat wall.
// UV counts windows and floors, UV2 says how many there are. The colour of a corner is the wall, its alpha the kind of front.
// What is finer than a dot of the screen melts into its average, so that nothing flickers from far away.
uniform float night : hint_range(0.0, 1.0) = 0.0;
varying flat vec4 house;
varying vec3 world;
varying vec3 side;

void vertex() {
	house = COLOR;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	side = normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL));
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float inside(vec2 at, vec2 lo, vec2 hi, vec2 soft) {
	vec2 a = smoothstep(lo - soft, lo + soft, at) * smoothstep(hi + soft, hi - soft, at);
	return a.x * a.y;
}

void fragment() {
	float kind = floor(house.a * 8.0 + 0.5);
	vec3 wall = pow(house.rgb, vec3(2.2));
	vec2 soft = max(fwidth(UV) * 0.7, vec2(0.0005));
	vec2 cell = floor(UV);
	vec2 at = UV - cell;
	float blur = smoothstep(0.12, 0.5, max(soft.x, soft.y)); // One window is only a few dots here.
	float is_front = step(0.0, UV.x) * step(UV.x, UV2.x) * step(0.0, UV.y) * step(UV.y, UV2.y);
	vec2 lo = vec2(0.24, 0.27);
	vec2 hi = vec2(0.76, 0.79);
	if (kind == 1.0) { lo = vec2(0.03, 0.17); hi = vec2(0.97, 0.95); } // Glass from floor to floor.
	if (kind == 2.0) { lo = vec2(-0.1, 0.27); hi = vec2(1.1, 0.80); } // Bands of windows.
	if (kind == 3.0) { lo = vec2(0.16, 0.10); hi = vec2(0.84, 0.86); } // Tall windows between pillars.
	// The opening is set back: the look goes past the edge of the wall to the glass behind it.
	vec3 look = normalize(world - CAMERA_POSITION_WORLD);
	vec3 out_ = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float into = max(-dot(look, out_), 0.15);
	vec2 slip = vec2(dot(look, side), look.y) / into * vec2(0.115, 0.097);
	slip *= 1.0 - blur;
	float hole = inside(at, lo, hi, soft);
	float pane = inside(at + slip, lo, hi, soft) * hole;
	// Rounded, not cut off: a wall that looks straight along an axis lies on the edge between two numbers, and its windows broke up into noise.
	float own = hash(cell + floor(house.rg * 97.0) + floor(out_.xz * 3.0 + 0.5) * 13.0);
	float own2 = hash(cell.yx + 5.0 + floor(house.b * 61.0));
	// Behind the glass: a dark room, blinds or curtains at another height in each window.
	float blind = step(0.45, own2) * smoothstep(hi.y - own * 0.45 - soft.y, hi.y - own * 0.45 + soft.y, at.y + slip.y);
	float cloth = step(own2, 0.3) * smoothstep(0.17 - soft.x, 0.17 + soft.x, abs(at.x + slip.x - 0.5));
	vec3 room = mix(vec3(0.028, 0.034, 0.042), vec3(0.075, 0.066, 0.055), own);
	room = mix(room, vec3(0.30, 0.285, 0.25), max(blind, cloth) * 0.75);
	float bar = 0.0;
	if (kind != 2.0) bar = inside(at + slip, vec2(0.488, lo.y), vec2(0.512, hi.y), soft) / (1.0 + soft.x * 30.0);
	room = mix(room, vec3(0.16), bar);
	float seen = is_front * mix(pane, pane, 1.0);
	// The wall: joints between the plates, a sill under each window, shade in the opening, dirt that runs down.
	float joint = 1.0 - smoothstep(0.0, 0.012 + soft.y, abs(at.y - 0.02));
	float sill = inside(at, vec2(lo.x - 0.03, lo.y - 0.05), vec2(hi.x + 0.03, lo.y - 0.01), soft);
	float under = inside(at, vec2(lo.x, lo.y - 0.22), vec2(hi.x, lo.y - 0.05), vec2(0.05, 0.12)) * own;
	vec3 stone = wall * (0.94 + 0.10 * hash(cell * 1.7));
	stone *= 1.0 - 0.30 * joint * (1.0 - blur);
	stone = mix(stone, wall * 1.18, sill * is_front * 0.7);
	stone *= 1.0 - 0.16 * under * is_front;
	if (kind == 1.0) stone = mix(vec3(0.09, 0.105, 0.12), wall, 0.25);
	stone *= mix(1.0, 0.42, (hole - pane) * is_front);
	float face = clamp(dot(-look, out_), 0.0, 1.0);
	float mirror = 0.10 + 0.62 * pow(1.0 - face, 3.0) + (kind == 1.0 ? 0.10 : 0.0);
	ALBEDO = mix(stone, room * (1.0 - mirror), seen);
	ROUGHNESS = mix(0.88, 0.09, seen * (1.0 - blur * 0.5));
	SPECULAR = mix(0.4, 0.75, seen);
	// The sky in the glass, a little different in every pane.
	float tilt = clamp(0.35 + reflect(look, out_).y * 1.4 + (own2 - 0.5) * 0.18 * (1.0 - blur), 0.0, 1.0);
	EMISSION = mix(vec3(0.34, 0.42, 0.50), vec3(0.20, 0.34, 0.54), tilt) * mirror * seen * (1.0 - night) * 0.75;
	// By night somebody is home behind one window in three.
	float home = smoothstep(own * 2.6, own * 2.6 + 0.2, night);
	vec3 lamp = mix(vec3(1.0, 0.60, 0.27), vec3(0.95, 0.88, 0.72), step(0.62, own2));
	EMISSION += lamp * home * seen * (0.35 + 0.65 * own2) * (1.0 - 0.45 * max(blind, cloth)) * 0.9;
}
