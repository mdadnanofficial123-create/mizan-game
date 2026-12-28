shader_type spatial;
render_mode cull_disabled;
// Things that are carried, thrown and kicked. As surface.gdshader, but the texture belongs to the thing and moves with it.
// The alpha of a corner is (texture * 12 + slot) / 255: slot 1 has the colour that the game gave (things.gd), slot 2 is wood with the grain lying across.
uniform sampler2DArray skins : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float metres[16];
uniform float rough = 0.6;
uniform float fine = 2.6; // Small things have a smaller grain.
global uniform vec3 wind;
global uniform float wind_way; // Strength of the wind added up over time. TIME times the strength would make everything jump whenever the wind changes.
global uniform vec4 cloth_load_a; // What lies on stretched cloth: its lowest point and how far round it the cloth goes down (canvas.gd).
global uniform vec4 cloth_load_b;
global uniform vec4 cloth_load_c;
global uniform vec4 cloth_load_d;
varying vec3 at;
varying vec3 way;
varying flat float code;
varying vec3 tint;

// How far a corner is pressed down by one load: never deeper than its slack lets it, never below the load itself.
float pressed(vec4 load, vec3 p, float slack) {
	if (load.w <= 0.0) return 0.0;
	float near = 1.0 - smoothstep(0.12, load.w, distance(load.xz, p.xz));
	return min(slack * 1.6, max(p.y - load.y + 0.004, 0.0)) * near * step(p.y - load.y, 0.5); // 1.6 is GIVE in canvas.gd.
}

global uniform vec3 walker_at;
#include "res://assets/shaders/before.gdshaderinc"

void vertex() {
	at = VERTEX;
	way = NORMAL;
	code = floor(COLOR.a * 255.0 + 0.5);
	if (INSTANCE_CUSTOM.a > 0.5 && abs(mod(code, 12.0) - 1.0) < 0.5) COLOR.rgb *= INSTANCE_CUSTOM.rgb; // One of many on a shelf, each with its own colour.
	if (UV.x + UV.y > 0.0005) { // Free cloth: so many metres to the side and up, in a strong wind.
		vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float t = TIME * 0.8 + wind_way * 1.6;
		float gust = 0.7 + 0.3 * sin(t * 0.55 + world.x * 0.06 + world.z * 0.05);
		float wave = 0.45 + 0.40 * sin(t * 2.1 + world.x * 2.2 + world.z * 1.7 - world.y * 1.5) + 0.15 * sin(t * 5.3 + world.x * 7.0 - world.y * 5.0 + world.z * 6.0);
		float down = UV.y < 0.001 ? 0.0 : max(max(pressed(cloth_load_a, world, UV.y), pressed(cloth_load_b, world, UV.y)), max(pressed(cloth_load_c, world, UV.y), pressed(cloth_load_d, world, UV.y)));
		float loose = UV.y * (1.0 - clamp(down / max(UV.y, 0.001), 0.0, 1.0)); // Tight cloth does not flap.
		vec2 dir = normalize(wind.xz + vec2(0.001));
		float push = min(wind.y, 1.5) * gust * wave;
		VERTEX += inverse(mat3(MODEL_MATRIX)) * vec3(dir.x * UV.x * push, UV.x * push * push * 0.4 + loose * min(wind.y, 1.5) * sin(t * 2.6 + world.x * 1.3 + world.z * 2.4) - down, dir.y * UV.x * push);
	}
	tint = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), COLOR.rgb));
}

void fragment() {
	if (!IN_SHADOW_PASS && before_player(VERTEX, INV_VIEW_MATRIX, FRAGCOORD.xy)) discard; // It stands between the camera and the player.
	int k = int(floor(code / 12.0 + 0.01)) - 1;
	bool across = mod(code, 12.0) > 1.5;
	ALBEDO = tint;
	ROUGHNESS = rough;
	if (k == 6) METALLIC = 0.85;
	if (k >= 0) {
		vec3 n = normalize(way);
		vec3 a = abs(n);
		vec3 t = a.x > a.z ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
		vec3 b = vec3(0.0, 1.0, 0.0);
		if (a.y > 0.7) { t = vec3(1.0, 0.0, 0.0); b = vec3(0.0, 0.0, 1.0); }
		if (k == 3 && !across) { vec3 q = t; t = b; b = q; }
		vec4 s = texture(skins, vec3(vec2(dot(at, t), dot(at, b)) * fine / metres[k], float(k)));
		ALBEDO = tint * (s.r * s.r * 2.6 + 0.35);
		ROUGHNESS = clamp(s.a * (0.4 + 0.667 * rough), 0.05, 1.0);
		vec2 slope = (s.gb - 0.5) * 1.4;
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(MODEL_NORMAL_MATRIX * (n + t * slope.x + b * slope.y)), 0.0)).xyz);
		if (!FRONT_FACING) NORMAL = -NORMAL;
	}
}
