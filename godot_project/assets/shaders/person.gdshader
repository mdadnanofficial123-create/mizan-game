shader_type spatial;
// People. The colour of each layer is in the vertex colour, and its roughness in the alpha.
// Marks of wounds lie at points of the standing body: xyz is the point, w the strength. Above zero it is
// blood, below zero a bruise. CUSTOM0 holds where each vertex is when the body stands at rest.
render_mode cull_disabled;

instance uniform vec4 mark0 = vec4(0.0);
instance uniform vec4 mark1 = vec4(0.0);
instance uniform vec4 mark2 = vec4(0.0);
instance uniform vec4 mark3 = vec4(0.0);
instance uniform vec4 mark4 = vec4(0.0);
instance uniform vec4 mark5 = vec4(0.0);

varying vec3 rest;

void vertex() {
	rest = CUSTOM0.xyz;
}

float grain(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float s = 0.0;
	for (int k = 0; k < 8; k++) {
		vec3 c = vec3(float(k & 1), float((k >> 1) & 1), float((k >> 2) & 1));
		vec3 w = mix(1.0 - f, f, c);
		s += fract(sin(dot(i + c, vec3(12.99, 78.23, 37.72))) * 43758.5) * w.x * w.y * w.z;
	}
	return s;
}

void stain(vec4 m, float skin, float rough, inout vec3 tone, inout float shine) {
	if (abs(m.w) < 0.02) {
		return;
	}
	vec3 d = rest - m.xyz;
	float amount = abs(m.w);
	if (m.w > 0.0) {
		// Blood runs down a little from where it starts.
		d.x *= d.y < 0.0 ? 1.5 : 1.0;
		d.y *= d.y < 0.0 ? 0.34 : 1.0;
		float wide = 0.007 + 0.015 * amount;
		float edge = length(d) + (rough - 0.5) * wide * 0.9;
		float k = 1.0 - smoothstep(wide * 0.65, wide, edge);
		tone = mix(tone, vec3(0.19, 0.008, 0.006), k * 0.9);
		shine = mix(shine, 0.32, k);
	} else {
		float wide = 0.024 + 0.022 * amount;
		float r = (length(d) + (rough - 0.5) * wide * 0.5) / wide;
		float k = (1.0 - smoothstep(0.3, 1.0, r)) * skin * min(amount * 1.2, 0.8);
		tone = mix(tone, tone * mix(vec3(0.50, 0.26, 0.42), vec3(0.85, 0.72, 0.42), smoothstep(0.45, 0.95, r)), k);
	}
}

void fragment() {
	vec3 tone = COLOR.rgb;
	float shine = COLOR.a;
	if (abs(mark0.w) + abs(mark1.w) + abs(mark2.w) + abs(mark3.w) + abs(mark4.w) + abs(mark5.w) > 0.02) {
		float skin = 1.0 - step(0.05, abs(COLOR.a - 0.55));
		float rough = grain(rest * 85.0);
		stain(mark0, skin, rough, tone, shine);
		stain(mark1, skin, rough, tone, shine);
		stain(mark2, skin, rough, tone, shine);
		stain(mark3, skin, rough, tone, shine);
		stain(mark4, skin, rough, tone, shine);
		stain(mark5, skin, rough, tone, shine);
	}
	ALBEDO = tone;
	ROUGHNESS = shine;
	SPECULAR = 0.35;
	RIM = 0.12;
	RIM_TINT = 0.6;
}
