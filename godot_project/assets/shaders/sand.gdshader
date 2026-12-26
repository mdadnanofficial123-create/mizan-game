shader_type spatial;
// Wind-rippled desert sand in world space. Ripples fade out on steep faces and with distance.
uniform vec3 light_sand : source_color = vec3(0.86, 0.69, 0.47);
uniform vec3 dark_sand : source_color = vec3(0.70, 0.50, 0.31);
uniform float ripple = 0.55;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float height(vec2 p) {
	float bend = texture(grain, p * 0.018).r * 9.0;
	float wave = sin(p.x * 5.5 + p.y * 2.2 + bend * 2.5);
	return wave * 0.5 + texture(grain, p * 0.35).r * 0.9;
}

void fragment() {
	vec2 p = wpos.xz;
	float broad = texture(grain, p * 0.012).r;
	float fine = texture(grain, p * 0.9).r;
	float flatness = smoothstep(0.75, 0.97, wnorm.y);
	float near = 1.0 - smoothstep(14.0, 55.0, length(VERTEX));
	float amount = ripple * flatness * near;
	float e = 0.03;
	float h = height(p);
	vec3 bump = vec3(h - height(p + vec2(e, 0.0)), 0.0, h - height(p + vec2(0.0, e))) * amount;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(wnorm + bump * 1.6), 0.0)).xyz);
	vec3 col = mix(dark_sand, light_sand, clamp(broad * 0.9 + 0.25 + h * 0.10 * amount, 0.0, 1.0));
	ALBEDO = col * (0.88 + fine * 0.22);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
