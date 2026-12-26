shader_type sky;
// City sky: haze near the horizon, two layers of drifting cloud, sun, crescent moon and stars.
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

float heap(vec2 p) {
	return texture(cloud, p).r * 0.58 + texture(cloud, p * 2.3 + 0.37).r * 0.27 + texture(cloud, p * 5.9 + 0.71).r * 0.15;
}

vec3 stars(vec3 dir, float many, float grain) {
	vec3 g = dir * grain;
	vec3 cell = floor(g);
	float r = hash(cell);
	float point = smoothstep(0.42, 0.04, length(fract(g) - 0.5));
	float own = hash(cell + 7.0);
	float twinkle = 0.72 + 0.28 * sin(TIME * (1.5 + own * 4.0) + own * 40.0);
	return mix(vec3(0.72, 0.82, 1.0), vec3(1.0, 0.86, 0.7), own) * step(1.0 - many, r) * point * twinkle * (0.4 + 0.9 * own * own);
}

void sky() {
	float h = max(EYEDIR.y, 0.0);
	vec3 sun = normalize(sun_dir);
	float day = 1.0 - night;
	vec3 col = mix(horizon, top, pow(smoothstep(0.0, 0.7, h), 0.55));
	float s = max(dot(EYEDIR, sun), 0.0);
	// The sun low over the city: a warm band along the horizon, strongest on its side.
	float low = smoothstep(0.42, 0.0, abs(sun.y)) * (1.0 - gloom);
	float side_ = 0.5 + 0.5 * dot(normalize(EYEDIR.xz + 1e-4), normalize(sun.xz + 1e-4));
	col = mix(col, vec3(1.0, 0.50, 0.24), low * exp(-h * 7.0) * pow(side_, 3.0) * 0.62 * smoothstep(1.0, 0.55, night));
	col = mix(col, vec3(0.86, 0.48, 0.56), low * exp(-pow((h - 0.24) * 5.0, 2.0)) * side_ * 0.26 * smoothstep(1.0, 0.55, night));
	col += sun_glow * (pow(s, 6.0) * 0.16 + pow(s, 90.0) * 0.4) * day;
	col += sun_glow * smoothstep(0.9993, 0.9998, s) * 5.0 * day * (1.0 - gloom);
	if (night > 0.01) {
		float seen = night * smoothstep(0.04, 0.4, h) * (1.0 - gloom);
		if (!AT_CUBEMAP_PASS) {
			// The Milky Way: a pale band right across, with more small stars in it.
			vec3 axis = normalize(vec3(0.55, 0.5, 0.67));
			float band = exp(-pow(dot(EYEDIR, axis) * 4.2, 2.0));
			float dust = heap(EYEDIR.xz * 0.4 + EYEDIR.y * 0.3);
			col += vec3(0.34, 0.38, 0.52) * band * smoothstep(0.35, 0.75, dust) * seen * 0.16;
			col += (stars(EYEDIR, 0.0022, 150.0) * 1.3 + stars(EYEDIR.zxy, 0.004 + band * 0.012, 260.0) * 0.55) * seen;
			// Now and then a shooting star.
			float turn = floor(TIME / 19.0);
			float t = fract(TIME / 19.0) * 19.0;
			vec3 from = normalize(vec3(hash(vec3(turn, 1.0, 2.0)) - 0.5, 0.45, hash(vec3(turn, 5.0, 3.0)) - 0.5));
			vec3 way = normalize(cross(from, vec3(hash(vec3(turn, 8.0, 1.0)) - 0.5, 0.2, 0.6)));
			vec3 rel = EYEDIR - from;
			float along = dot(rel, way);
			float off = length(rel - way * along);
			float head = t * 0.55;
			col += vec3(0.9, 0.95, 1.0) * smoothstep(0.0022, 0.0, off) * smoothstep(head - 0.13, head, along) * step(along, head) * step(t, 0.8) * seen;
		}
		vec3 m = normalize(moon_dir);
		float near = max(dot(EYEDIR, m), 0.0);
		vec3 side = normalize(cross(m, vec3(0.0, 1.0, 0.0)));
		float disc = smoothstep(0.99925, 0.99935, near);
		float bite = smoothstep(0.99925, 0.99935, dot(EYEDIR, normalize(m + side * 0.017 + vec3(0.0, 0.008, 0.0))));
		col += vec3(1.0, 0.95, 0.82) * max(disc - bite, 0.0) * night * 2.2;
		col += vec3(0.5, 0.58, 0.75) * (pow(near, 220.0) * 0.16 + pow(near, 14.0) * 0.05) * night * (1.0 - gloom);
		// The glow of the city itself.
		col += vec3(0.55, 0.36, 0.2) * pow(1.0 - h, 9.0) * night * 0.4;
	}
	if (h > 0.015) {
		vec3 light = mix(mix(vec3(1.0), sun_glow, 0.35 + 0.65 * low), vec3(0.085, 0.105, 0.155), night);
		vec3 dark = mix(mix(horizon, top, 0.45) * 0.86, vec3(0.022, 0.028, 0.045), night);
		// High up: thin streaks of ice.
		vec2 high = EYEDIR.xz / (h + 0.32) * vec2(0.05, 0.13) + TIME * vec2(0.0005, 0.0002);
		float veil = texture(cloud, high).r * 0.6 + texture(cloud, high * vec2(2.1, 3.7)).r * 0.4;
		col = mix(col, light, smoothstep(0.5, 0.85, veil) * smoothstep(0.05, 0.35, h) * 0.32 * (1.0 - night * 0.6));
		// Below them the heaps, that drift with the wind. The side away from the sun is grey.
		vec2 at = EYEDIR.xz / (h + 0.16) * 0.10 + TIME * vec2(0.0016, 0.0007);
		float c = heap(at);
		float edge = mix(0.535, 0.24, gloom);
		float body = smoothstep(edge, edge + mix(0.10, 0.22, gloom), c) * smoothstep(0.015, 0.16, h);
		vec2 to_light = normalize(sun.xz * day - moon_dir.xz * night * 0.001 + 1e-4) * 0.016;
		float lit = clamp(0.62 + (c - heap(at + to_light)) * 5.5 - smoothstep(edge + 0.06, edge + 0.3, c) * 0.38, 0.0, 1.0);
		vec3 white = mix(dark, light, lit) + sun_glow * pow(s, 10.0) * (1.0 - body * 0.8) * 0.5 * day;
		vec3 rain = mix(vec3(0.40, 0.43, 0.47), vec3(0.70), texture(cloud, at * 1.7).r) * (1.0 - night * 0.85);
		white = mix(white, rain, gloom);
		// Distance takes the contrast out of the clouds low over the city.
		white = mix(mix(horizon, white, 0.45), white, smoothstep(0.03, 0.3, h));
		col = mix(col, white, body * mix(0.93, 0.97, gloom));
	}
	COLOR = mix(col, horizon * 0.8, smoothstep(0.0, -0.15, EYEDIR.y));
}
