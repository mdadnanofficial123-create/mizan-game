shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Twigs of leaves on cards. COLOR.r is how much light reaches them, COLOR.g how freely they move.
global uniform vec3 wind;
global uniform float wet;
uniform sampler2D leaf : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float calm = 1.0;  // Close to 0 for plants in a room.
uniform vec3 tint : source_color = vec3(1.0);
varying float own;
varying float light_in;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 root = MODEL_MATRIX[3].xyz;
	own = fract(sin(dot(root.xz, vec2(12.9, 78.2))) * 43758.5);
	light_in = COLOR.r;
	float t = TIME * (0.7 + wind.y * 1.4);
	float up = max(world.y - root.y, 0.0);
	float gust = 0.6 + 0.4 * sin(t * 0.55 + root.x * 0.06 + root.z * 0.05);
	float wave = sin(t * 1.3 + root.x * 0.35 + root.z * 0.27) * 0.6 + sin(t * 2.7 + own * 40.0) * 0.25;
	vec2 dir = normalize(vec2(wind.x, wind.z) + vec2(0.001));
	vec2 move = dir * (wave + 0.5) * gust * wind.y * up * up * 0.011;
	vec3 flutter = vec3(sin(t * 5.0 + world.x * 3.0 + world.y * 4.0), sin(t * 6.3 + world.z * 3.7 + world.x * 2.0), sin(t * 5.6 + world.y * 3.1)) * COLOR.g * (0.012 + 0.07 * wind.y);
	VERTEX += (inverse(MODEL_MATRIX) * vec4((vec3(move.x, 0.0, move.y) + flutter) * calm, 0.0)).xyz;
}

void fragment() {
	vec4 c = texture(leaf, UV);
	// Small pictures far away lose their thin parts. This keeps the crown full.
	float far = max(textureQueryLod(leaf, UV).x, 0.0);
	if (c.a * (1.0 + far * 0.35) < 0.42) {
		discard;
	}
	vec3 shade = mix(vec3(0.92, 1.0, 0.86), vec3(1.12, 1.02, 0.82), own);
	ALBEDO = c.rgb * tint * shade * light_in * mix(1.0, 0.78, wet);
	ROUGHNESS = mix(0.62, 0.3, wet);
	SPECULAR = 0.25;
	BACKLIGHT = c.rgb * vec3(0.55, 0.6, 0.22) * light_in;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	NORMAL = normalize(NORMAL);
}
