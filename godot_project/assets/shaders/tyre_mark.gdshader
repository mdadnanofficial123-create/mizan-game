shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
// Marks that tyres leave: rubber on the road, pressed tracks on soft ground. Each piece carries how strong it begins and ends,
// when it was laid, and what it lies on. See scripts/world/tyre_marks.gd.

uniform float now = 0.0;
uniform float life = 90.0;

varying vec4 data;
varying vec2 place;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	data = INSTANCE_CUSTOM;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz *= 0.997;  // A little closer to the eye, so that it never sinks into the road.
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	float strong = mix(data.x, data.y, UV.y);
	float age = clamp((now - data.z) / life, 0.0, 1.0);
	float across = abs(UV.x - 0.5) * 2.0;
	float rim = 1.0 - smoothstep(0.72, 1.0, across);
	float ribs = 0.62 + 0.38 * smoothstep(0.12, 0.34, abs(fract(UV.x * 4.0) - 0.5) * 2.0);
	float grain = 0.55 + 0.45 * noise(place * vec2(46.0, 46.0)) * (0.6 + 0.8 * noise(place * 7.0));
	ALBEDO = mix(vec3(0.012, 0.012, 0.013), vec3(0.085, 0.055, 0.03), data.w);
	ROUGHNESS = mix(0.62, 0.95, data.w);
	SPECULAR = 0.25;
	ALPHA = clamp(strong * rim * ribs * grain, 0.0, 0.9) * (1.0 - age * age);
}
