shader_type spatial;
// Paving and asphalt in world space: soft grain, and slab joints when `slab` is above zero.
uniform vec3 tint : source_color = vec3(0.6);
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float slab = 0.0;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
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
	ALBEDO = col;
	ROUGHNESS = 0.95;
}
