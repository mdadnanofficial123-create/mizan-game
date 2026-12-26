shader_type sky;
// City sky: haze near the horizon, thin cloud, sun, crescent moon, and only the brighter stars.
// Colours are driven by scripts/world/day_light.gd.
uniform vec3 top : source_color = vec3(0.2, 0.42, 0.72);
uniform vec3 horizon : source_color = vec3(0.78, 0.83, 0.87);
uniform vec3 sun_glow : source_color = vec3(1.0, 0.85, 0.65);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 moon_dir = vec3(0.4, 0.5, -0.75);
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform float gloom : hint_range(0.0, 1.0) = 0.0; // Clouds and rain.
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	float h = max(EYEDIR.y, 0.0);
	vec3 col = mix(horizon, top, pow(smoothstep(0.0, 0.7, h), 0.55));
	float s = max(dot(EYEDIR, normalize(sun_dir)), 0.0);
	col += sun_glow * (pow(s, 6.0) * 0.16 + pow(s, 90.0) * 0.4) * (1.0 - night);
	if (h > 0.02) {
		vec2 at = EYEDIR.xz / (h + 0.18) * 0.09 + TIME * 0.0006;
		float c = texture(cloud, at).r * 0.65 + texture(cloud, at * 2.7 + 0.3).r * 0.35;
		c = smoothstep(mix(0.52, 0.18, gloom), mix(0.8, 0.6, gloom), c) * smoothstep(0.02, 0.25, h);
		vec3 lit = mix(horizon, vec3(1.0), 0.45 * (1.0 - night)) + sun_glow * pow(s, 4.0) * 0.12 * (1.0 - night);
		lit = mix(lit, mix(vec3(0.5, 0.53, 0.57), vec3(0.72), texture(cloud, at * 1.7).r) * (1.0 - night * 0.85), gloom);
		col = mix(col, lit, c * mix(mix(0.6, 0.97, gloom), mix(0.12, 0.9, gloom), night));
	}
	col += vec3(1.0, 0.95, 0.85) * smoothstep(0.9994, 0.9997, s) * 5.0 * (1.0 - night) * (1.0 - gloom);
	if (night > 0.01) {
		vec3 g = EYEDIR * 150.0;
		float point = smoothstep(0.45, 0.05, length(fract(g) - 0.5));
		col += vec3(0.85, 0.9, 1.0) * step(0.9984, hash(floor(g))) * point * night * smoothstep(0.15, 0.5, h);
		vec3 m = normalize(moon_dir);
		vec3 side = normalize(cross(m, vec3(0.0, 1.0, 0.0)));
		float disc = smoothstep(0.99925, 0.99935, dot(EYEDIR, m));
		float bite = smoothstep(0.99925, 0.99935, dot(EYEDIR, normalize(m + side * 0.017 + vec3(0.0, 0.008, 0.0))));
		col += vec3(1.0, 0.95, 0.82) * max(disc - bite, 0.0) * night * 2.2;
		// The glow of the city itself.
		col += vec3(0.55, 0.36, 0.2) * pow(1.0 - h, 9.0) * night * 0.4;
	}
	COLOR = mix(col, horizon * 0.8, smoothstep(0.0, -0.15, EYEDIR.y));
}
