shader_type spatial;
// Trunks and branches. They bend with the wind exactly as the leaves do.
global uniform vec3 wind;
global uniform float wet;
uniform sampler2DArray skins : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float calm = 1.0;  // Close to 0 for plants in a room.
uniform vec3 tint : source_color = vec3(0.43, 0.34, 0.26);
uniform float layer = 13.0;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 root = MODEL_MATRIX[3].xyz;
	float own = fract(sin(dot(root.xz, vec2(12.9, 78.2))) * 43758.5);
	float t = TIME * (0.7 + wind.y * 1.4);
	float up = max(world.y - root.y, 0.0);
	float gust = 0.6 + 0.4 * sin(t * 0.55 + root.x * 0.06 + root.z * 0.05);
	float wave = sin(t * 1.3 + root.x * 0.35 + root.z * 0.27) * 0.6 + sin(t * 2.7 + own * 40.0) * 0.25;
	vec2 dir = normalize(vec2(wind.x, wind.z) + vec2(0.001));
	vec2 move = dir * (wave + 0.5) * gust * wind.y * up * up * 0.011;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(move.x, 0.0, move.y, 0.0) * calm).xyz;
}

void fragment() {
	vec4 s = texture(skins, vec3(UV, layer));
	ALBEDO = tint * (s.r * s.r * 3.0 + 0.25) * COLOR.r * mix(1.0, 0.65, wet);
	ROUGHNESS = s.a;
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec2 ux = dFdx(UV);
	vec2 uy = dFdy(UV);
	vec3 t = px * uy.y - py * ux.y;
	vec3 b = py * ux.x - px * uy.x;
	float k = inversesqrt(max(max(dot(t, t), dot(b, b)), 1e-12)) * sign(ux.x * uy.y - uy.x * ux.y);
	vec2 slope = (s.gb - 0.5) * 2.0;
	NORMAL = normalize(NORMAL + (t * slope.x + b * slope.y) * k * (1.0 - smoothstep(15.0, 45.0, -VERTEX.z)));
}
