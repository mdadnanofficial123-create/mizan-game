// Everything that stands or lies in the street, from tools/blender/streets.py. The colour comes from the corners of the mesh, and
// its alpha says what the part is made of, in the order of MADE_OF there. Stone and concrete lie in world space, so that pieces
// next to each other differ. Metal and wood carry their wear with them, so that nothing swims when a lamp falls over.
#ifdef SOFT
#include "res://assets/shaders/soft_change.gdshaderinc"
#endif
uniform sampler2DArray skins : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D patches : filter_linear_mipmap, repeat_enable;
global uniform float wet;
varying flat float kind;
varying vec3 tint;
varying vec3 at;
varying vec3 world;
varying vec3 look;

global uniform vec3 walker_at;
#include "res://assets/shaders/before.gdshaderinc"

void vertex() {
#ifdef SOFT
	share = share_at(distance((MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz, CAMERA_POSITION_WORLD));
	if (nothing_of(share)) VERTEX = vec3(0.0); // Each thing for itself, not a whole street at once.
#endif
	kind = floor(COLOR.a * 255.0 / 16.0);
	tint = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), COLOR.rgb));
	at = VERTEX;
	look = NORMAL;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// A texture seen from the side that a face looks to. Gives brightness, slope across and along, and roughness.
vec4 skin(float layer, vec3 p, vec3 n, float metres, out vec3 t, out vec3 b) {
	vec3 a = abs(n);
	t = a.x > max(a.y, a.z) ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	b = a.y > max(a.x, a.z) ? vec3(0.0, 0.0, 1.0) : vec3(0.0, -1.0, 0.0);
	return texture(skins, vec3(vec2(dot(p, t), dot(p, b)) / metres, layer));
}

void fragment() {
	if (!IN_SHADOW_PASS && before_player(VERTEX, INV_VIEW_MATRIX, FRAGCOORD.xy)) discard; // It stands between the camera and the player.
#ifdef SOFT
	if (other_one(FRAGCOORD.xy, share)) discard;
#endif
	int k = int(kind + 0.5);
	vec3 n = normalize(look);
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec3 t;
	vec3 b;
	vec3 col = tint;
	float rough = 0.6;
	float metal = 0.0;
	float near = 1.0 - smoothstep(18.0, 45.0, -VERTEX.z);
	float round_ = atan(at.x, at.z) * 0.12;
	vec2 side = abs(n.y) > 0.7 ? at.xz : vec2(at.x + at.z + round_, at.y);
	float big = texture(patches, side * 0.31).r;
	float fine = texture(patches, side * 2.3 + 0.37).r;
	if (k == 0) { // Lacquer on metal: chalky with the years, chipped at the foot, a little rust in the chips.
		rough = 0.42 + 0.22 * big;
		col *= 0.88 + 0.26 * big;
		float low = 1.0 - smoothstep(0.05, 1.3, at.y);
		float chip = smoothstep(0.77 - 0.11 * low, 0.80 - 0.11 * low, fine * 0.7 + big * 0.3) * near;
		col = mix(col, mix(vec3(0.17, 0.075, 0.032), vec3(0.30, 0.31, 0.31), smoothstep(0.45, 0.62, big)), chip * 0.6);
		rough = mix(rough, 0.8, chip);
		metal = 0.15;
	} else if (k == 1) { // Zinc, with its cloudy crystals.
		vec2 cell = floor(side * 34.0 + fine * 2.0);
		float flake = fract(sin(dot(cell, vec2(12.9, 78.2))) * 43758.5);
		col *= 0.80 + 0.22 * big + (flake - 0.5) * 0.16 * near;
		metal = 0.65;
		rough = 0.40 + 0.18 * big + flake * 0.06;
	} else if (k == 2) { // Cast iron, polished where feet and tyres pass.
		float worn = smoothstep(0.42, 0.62, big * 0.6 + fine * 0.4) * smoothstep(0.5, 0.95, up.y);
		col = mix(mix(col * 0.75, vec3(0.115, 0.062, 0.035), 0.45 * smoothstep(0.55, 0.4, big)), col * 1.9, worn * 0.7);
		metal = 0.55 * worn + 0.15;
		rough = mix(0.82, 0.38, worn);
	} else if (k == 3 || k == 4 || k == 10) {
		vec4 s = skin(8.0, world, up, k == 3 ? 1.3 : 2.1, t, b);
		float patch_ = texture(patches, world.xz * 0.021 + world.yy * 0.1).r;
		float stone = fract(sin(dot(floor(world.xz * 1.0001), vec2(12.9, 78.2))) * 43758.5);
		col *= (s.r * s.r * 2.3 + 0.42) * (0.80 + 0.36 * patch_) * (k == 3 ? 0.93 + 0.14 * stone : 1.0);
		rough = 0.72 + 0.2 * s.a;
		vec2 slope = (s.gb - 0.5) * (k == 3 ? 1.1 : 0.7) * near;
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(up + t * slope.x + b * slope.y), 0.0)).xyz);
		// Tyre black and dust on the side towards the road.
		if (k != 10) col *= mix(1.0, 0.62 + 0.3 * texture(patches, vec2(world.x + world.z, world.y) * 0.4).r, smoothstep(0.6, 0.15, up.y));
	} else if (k == 5) { // Weathered timber with cracks along the grain.
		vec2 g = abs(n.y) > 0.7 ? at.xz : (abs(at.x) > 0.25 || at.y > 6.3 && at.z > 0.05 ? vec2(at.y + at.z, at.x) : vec2(atan(at.x, at.z) * 0.13, at.y));
		float grain = texture(patches, vec2(g.x * 9.0, g.y * 0.12)).r;
		float crack = smoothstep(0.60, 0.68, texture(patches, vec2(g.x * 5.0 + 0.2, g.y * 0.07)).r);
		col *= (0.55 + 0.9 * grain) * mix(1.0, 0.35, crack * near);
		col = mix(col, vec3(dot(col, vec3(0.4))), 0.35 * big);
		rough = 0.9;
	} else if (k == 6) { // The face of a sign. Dust, and streaks below its upper edge.
		float dust = smoothstep(0.45, 0.75, big) * 0.22 + smoothstep(0.5, 0.8, texture(patches, vec2(at.x * 1.7, at.y * 0.09)).r) * 0.18;
		col = mix(col, vec3(0.30, 0.27, 0.22), dust);
		rough = 0.38 + dust;
	} else if (k == 7) {
		rough = 0.08;
	} else if (k == 8 || k == 9) {
		col *= 0.9 + 0.25 * big;
		rough = 0.55 + 0.2 * big;
	} else if (k == 11) {
		rough = 0.7;
	} else if (k == 12) {
		vec4 s = skin(11.0, world, up, 1.5, t, b);
		col *= s.r * s.r * 2.6 + 0.35;
		rough = 0.95;
	} else if (k == 13) {
		metal = 0.8;
		rough = 0.35 + 0.3 * big;
		col = mix(col, vec3(0.09, 0.13, 0.10), smoothstep(0.55, 0.75, fine) * 0.4);
	}
	if (k != 3 && k != 4 && k != 10 && k != 12) { // The street splashes up.
		float mud = smoothstep(0.55, 0.0, at.y + 0.25 * big) * step(abs(up.y), 0.6);
		col = mix(col, vec3(0.16, 0.135, 0.105), mud * 0.5);
		rough = mix(rough, 0.9, mud * 0.6);
	}
	float open = smoothstep(-0.1, 0.5, up.y);
	col *= 1.0 - wet * 0.28 * (0.4 + 0.6 * open);
	rough = mix(rough, min(rough, 0.22 + 0.2 * big), wet * (0.35 + 0.5 * open));
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
}
