shader_type spatial;
// Paving and asphalt in world space: soft grain, and slab joints when `slab` is above zero.
uniform vec3 tint : source_color = vec3(0.6);
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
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
	float fine = texture(grain, w * 0.23).r;
	vec3 col = tint * (0.8 + 0.24 * coarse + 0.16 * fine);
	if (slab > 0.0) {
		vec2 g = abs(fract(w / slab) - 0.5) * slab;
		float edge = slab * 0.5 - max(g.x, g.y);
		float soft = max(fwidth(w.x), fwidth(w.y));
		float joint = 1.0 - smoothstep(0.012, 0.028 + soft, edge);
		col *= 1.0 - 0.3 * joint * clamp(1.0 - soft * 4.0, 0.0, 1.0);
		vec2 id = floor(w / slab);
		col *= 0.96 + 0.08 * fract(sin(dot(id, vec2(12.9, 78.2))) * 43758.5);
	}
	float rough = 0.95;
	if (wet > 0.01) {
		// Rain darkens the ground and gathers in the low places.
		float pool = smoothstep(0.62 - wet * 0.16, 0.7 - wet * 0.14, texture(grain, w * 0.035 + 0.4).r) * wet;
		col *= mix(1.0, 0.68, wet * (0.6 + 0.4 * pool));
		rough = mix(rough, mix(0.55, 0.13, pool), wet);
		if (rain_now > 0.01 && pool > 0.1) {
			col += (ring(w * 3.0) + ring(w * 4.3 + 3.0)) * 0.12 * pool * rain_now;
		}
	}
	ALBEDO = col;
	ROUGHNESS = rough;
}
