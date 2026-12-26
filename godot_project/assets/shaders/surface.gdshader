shader_type spatial;
render_mode cull_disabled;
// Every still surface of the city. The colour comes from the corners of the mesh, and its alpha says which texture lies on it.
// Textures lie in world space, so that pieces next to each other fit together.
uniform sampler2DArray skins : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D patches : filter_linear_mipmap, repeat_enable;
uniform float metres[16];
uniform float rough = 0.9;
global uniform float wet;
varying vec3 world;
varying flat float kind;
varying vec3 tint;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	kind = floor(COLOR.a * 255.0 / 12.0 + 0.5);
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
		ROUGHNESS = clamp(s.a * (0.4 + 0.667 * rough), 0.05, 1.0);
		float near = 1.0 - smoothstep(25.0, 70.0, -VERTEX.z);
		if (near > 0.0) {
			NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + (t * slope.x + b * slope.y) * near), 0.0)).xyz);
		}
	}
}
