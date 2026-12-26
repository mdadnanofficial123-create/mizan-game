shader_type sky;
// Gradient sky with sun, a crescent moon and stars. Colours are driven by scripts/world/day_light.gd.
uniform vec3 top : source_color = vec3(0.2, 0.42, 0.72);
uniform vec3 horizon : source_color = vec3(0.85, 0.75, 0.6);
uniform vec3 sun_glow : source_color = vec3(1.0, 0.75, 0.45);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 moon_dir = vec3(0.4, 0.5, -0.75);
uniform float night : hint_range(0.0, 1.0) = 0.0;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	float h = max(EYEDIR.y, 0.0);
	vec3 col = mix(horizon, top, pow(smoothstep(0.0, 0.65, h), 0.6));
	float s = max(dot(EYEDIR, normalize(sun_dir)), 0.0);
	col += sun_glow * (pow(s, 7.0) * 0.28 + pow(s, 90.0) * 0.5) * (1.0 - night);
	col += vec3(1.0, 0.93, 0.8) * smoothstep(0.9994, 0.9997, s) * 5.0;
	if (night > 0.01) {
		vec3 g = EYEDIR * 150.0;
		float star = hash(floor(g));
		float point = smoothstep(0.45, 0.05, length(fract(g) - 0.5));
		col += vec3(0.85, 0.9, 1.0) * step(0.9965, star) * point * night * smoothstep(0.02, 0.25, h) * 1.4;
		vec3 m = normalize(moon_dir);
		vec3 side = normalize(cross(m, vec3(0.0, 1.0, 0.0)));
		float disc = smoothstep(0.99925, 0.99935, dot(EYEDIR, m));
		float bite = smoothstep(0.99925, 0.99935, dot(EYEDIR, normalize(m + side * 0.017 + vec3(0.0, 0.008, 0.0))));
		col += vec3(1.0, 0.95, 0.82) * max(disc - bite, 0.0) * night * 2.2;
		col += vec3(0.5, 0.55, 0.7) * pow(max(dot(EYEDIR, m), 0.0), 900.0) * night * 0.2;
	}
	COLOR = mix(col, horizon * 0.8, smoothstep(0.0, -0.15, EYEDIR.y));
}
