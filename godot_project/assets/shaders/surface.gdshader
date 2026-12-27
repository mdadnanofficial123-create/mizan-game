shader_type spatial;
render_mode cull_disabled;
// Every still surface of the city. The colour comes from the corners of the mesh, and its alpha says which texture lies on it.
// Textures lie in world space, so that pieces next to each other fit together.
uniform sampler2DArray skins : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D patches : filter_linear_mipmap, repeat_enable;
uniform float metres[16];
uniform float rough = 0.9;
global uniform float wet;
global uniform vec3 wind;
global uniform float wind_way; // Strength of the wind added up over time. TIME times the strength would make everything jump whenever the wind changes.
uniform float worn = 0.0;
uniform int part = 0;
const float NEAR = 42.0; // As in facade.gd.
varying vec3 world;
varying flat float kind;
varying vec3 tint;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (part > 0) { // Each window changes between the detailed and the light version for itself, not a whole street at once.
		float off = distance((MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz, CAMERA_POSITION_WORLD);
		if ((off < NEAR) != (part == 1)) VERTEX = vec3(0.0);
	}
	kind = floor(COLOR.a * 255.0 / 12.0 + 0.5);
	if (floor(COLOR.a * 255.0 + 0.5) == 101.0) { // The free edge of a blind of cloth.
		float t = TIME * 0.8 + wind_way * 1.6;
		vec2 way = normalize(wind.xz + vec2(0.001));
		float push = min(wind.y, 1.6) * (0.05 + 0.05 * sin(t * 2.3 + world.x * 1.9 + world.z * 1.6) + 0.02 * sin(t * 5.1 + world.x * 6.0 + world.z * 7.0));
		VERTEX += inverse(mat3(MODEL_MATRIX)) * vec3(way.x * push, abs(push) * 0.35, way.y * push);
	}
	if (kind > 14.5) { // The open wall of a wall section: colour and texture of the house it belongs to.
		COLOR.rgb *= INSTANCE_CUSTOM.rgb;
		kind = floor(INSTANCE_CUSTOM.a + 0.5);
	}
	tint = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), COLOR.rgb));
}

void fragment() {
	int k = int(kind) - 1;
	ALBEDO = tint;
	ROUGHNESS = rough;
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	if (k >= 0) {
		vec3 n = up;
		vec3 a = abs(n);
		vec3 t;
		vec3 b;
		if (k == 5) { // Roof tiles follow the slope.
			b = a.x > a.z ? vec3(sign(n.x), 0.0, 0.0) : vec3(0.0, 0.0, sign(n.z));
			t = a.x > a.z ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
			if (a.y < 0.35) b = vec3(0.0, -1.0, 0.0);
		} else if (a.y > 0.7) {
			t = vec3(1.0, 0.0, 0.0);
			b = vec3(0.0, 0.0, 1.0);
		} else {
			t = a.x > a.z ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
			b = vec3(0.0, -1.0, 0.0);
			if (k == 3) { // Boards stand upright in doors and panels.
				b = t;
				t = vec3(0.0, 1.0, 0.0);
			}
		}
		vec4 s = texture(skins, vec3(vec2(dot(world, t), dot(world, b)) / metres[k], float(k)));
		vec2 slope = (s.gb - 0.5) * 2.0;
		if (n.y < -0.7) { // Ceilings are smooth.
			slope *= 0.15;
			s.r = mix(0.5, s.r, 0.25);
		}
		float big = texture(patches, (world.xz + world.yy * vec2(0.7, 0.4)) * 0.017).r;
		ALBEDO = tint * (s.r * s.r * 2.6 + 0.35) * (0.88 + 0.24 * big);
		if (worn > 0.0 && a.y < 0.5) { // Rain runs down in streaks, and the street splashes up.
			float along = dot(world, t);
			float run = texture(patches, vec2(along * 0.19, world.y * 0.011 + 0.3)).r * 0.6 + texture(patches, vec2(along * 0.61, world.y * 0.02)).r * 0.4;
			float streak = smoothstep(0.50, 0.72, run) * smoothstep(3.5, 5.0, world.y);
			float edge = texture(patches, vec2(along * 0.07, 0.6)).r;
			float splash = smoothstep(0.25 + edge * 0.9, 0.0, world.y);
			ALBEDO *= mix(vec3(1.0), vec3(0.70, 0.665, 0.61), streak * worn);
			ALBEDO *= mix(vec3(1.0), vec3(0.62, 0.57, 0.50), splash * 0.75 * worn);
		}
		ROUGHNESS = clamp(s.a * (0.4 + 0.667 * rough), 0.05, 1.0);
		float near = 1.0 - smoothstep(25.0, 70.0, -VERTEX.z);
		if (near > 0.0) {
			NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + (t * slope.x + b * slope.y) * near), 0.0)).xyz);
		}
	}
}
