shader_type spatial;
// Paving and asphalt in world space: a stone or tar texture, and slab joints when `slab` is above zero.
uniform vec3 tint : source_color = vec3(0.6);
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2DArray skins : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float kind = 8.0;
uniform float metres = 3.0;
uniform float slab = 0.0;
global uniform float wet;
global uniform float rain_now;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float ring(vec2 p) {
	vec2 cell = floor(p);
	float r = fract(sin(dot(cell, vec2(12.9, 78.2))) * 43758.5);
	float t = fract(TIME * 1.6 + r);
	return smoothstep(0.06, 0.0, abs(length(fract(p) - 0.5) - t * 0.42)) * (1.0 - t);
}

void fragment() {
	vec2 w = world.xz;
	float coarse = texture(grain, w * 0.021).r;
	vec2 at = w / metres;
	float shade = 1.0;
	vec2 slope = vec2(0.0);
	float near = 1.0 - smoothstep(25.0, 70.0, -VERTEX.z);
	if (slab > 0.0) {
		vec2 g = fract(w / slab) - 0.5;
		vec2 far = abs(g) * slab;
		float edge = slab * 0.5 - max(far.x, far.y);
		float soft = max(fwidth(w.x), fwidth(w.y));
		float seen = clamp(1.0 - soft * 4.0, 0.0, 1.0);
		float joint = 1.0 - smoothstep(0.008, 0.022 + soft, edge);
		shade *= 1.0 - 0.42 * joint * seen;
		vec2 id = floor(w / slab);
		float own = fract(sin(dot(id, vec2(12.9, 78.2))) * 43758.5);
		shade *= 0.92 + 0.16 * own;
		at += own * vec2(7.3, 3.1); // Every slab is cut from another part of the stone.
		// Worn edges, and slabs that do not lie quite level.
		vec2 out_ = far.x > far.y ? vec2(sign(g.x), 0.0) : vec2(0.0, sign(g.y));
		slope += out_ * (1.0 - smoothstep(0.0, 0.035, edge)) * 0.35;
		slope += (vec2(own, fract(own * 17.0)) - 0.5) * 0.035;
	}
	vec4 s = texture(skins, vec3(at, kind));
	if (slab == 0.0) { // A second layer, turned and larger, so that nobody sees the picture repeat.
		vec4 other = texture(skins, vec3(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * at * 0.37, kind));
		s = mix(s, other, 0.5);
	}
	slope += (s.gb - 0.5) * 2.0;
	vec3 col = tint * (s.r * s.r * 2.6 + 0.35) * (0.84 + 0.32 * coarse) * shade;
	float rough = s.a;
	if (wet > 0.01) {
		// Rain darkens the ground and gathers in the low places.
		float pool = smoothstep(0.62 - wet * 0.16, 0.7 - wet * 0.14, texture(grain, w * 0.035 + 0.4).r) * wet;
		col *= mix(1.0, 0.68, wet * (0.6 + 0.4 * pool));
		rough = mix(rough, mix(0.55, 0.13, pool), wet);
		slope *= 1.0 - pool;
		if (rain_now > 0.01 && pool > 0.1) {
			col += (ring(w * 3.0) + ring(w * 4.3 + 3.0)) * 0.12 * pool * rain_now;
		}
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	if (near > 0.0) {
		vec3 n = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		NORMAL = normalize((VIEW_MATRIX * vec4(n + vec3(slope.x, 0.0, slope.y) * near, 0.0)).xyz);
	}
}
