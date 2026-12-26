shader_type spatial;
render_mode cull_disabled;
// Grass blades: they lean with the wind and step aside for whoever walks through.
global uniform vec3 wind;
global uniform float wet;
global uniform vec3 walker_at;
uniform vec3 tint : source_color = vec3(0.4, 0.55, 0.28);
varying float high;
varying float tone;

void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	high = clamp(VERTEX.y / 0.32, 0.0, 1.0);
	tone = fract(sin(dot(root.xz, vec2(12.9, 78.2))) * 43758.5);
	float t = TIME * (1.0 + wind.y * 1.6);
	float wave = sin(t * 1.6 + root.x * 0.45 + root.z * 0.38) + 0.4 * sin(t * 4.3 + root.x * 2.1);
	vec2 dir = normalize(vec2(wind.x, wind.z) + vec2(0.001));
	vec2 move = dir * (wave * 0.5 + 0.6) * wind.y * 0.22 * high * high;
	vec2 off = root.xz - walker_at.xz;
	float near = 1.0 - smoothstep(0.1, 0.65, length(off));
	near *= 1.0 - step(1.2, abs(walker_at.y - root.y));
	move += normalize(off + vec2(0.001)) * near * 0.26 * high;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(move.x, -near * 0.15 * high, move.y, 0.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	ALBEDO = tint * mix(0.62, 1.18, high) * (0.85 + 0.3 * tone) * mix(1.0, 0.78, wet);
	ROUGHNESS = 0.85;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
