// Hair and beards. UV.x above 0: a lock, the whole number is which one and the rest is the place across it; UV.y runs
// from 0 at the root to 1 at the tip. UV.x below 0: a skin of short hair, -1 is bare and -2 is dense.
// Its soft edges put it among the see-through things, so it is drawn before all of them (render_priority in character_look.gd), and its solid part keeps its depth:
// glass in front lies over it, glass behind stays behind.
render_mode cull_disabled, alpha_to_coverage, depth_prepass_alpha;

// UV2.x is 3 for hair with a picture of its own; UV2.y is its place in the set.
uniform sampler2DArray hair_set : filter_linear_mipmap_anisotropic, repeat_disable;

varying vec3 rest;
varying flat vec2 pic;
varying vec2 lock;

void vertex() {
	rest = CUSTOM0.xyz;
	lock = UV;
	pic = UV2;
}

float dice(vec2 p) {
	return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5);
}

float dice3(vec3 p) {
	return fract(sin(dot(p, vec3(12.99, 78.23, 37.72))) * 43758.5);
}

#include "res://assets/shaders/dots.gdshaderinc"

void fragment() {
	DOTS
	// Far away single hairs would shimmer, so there the hair is whole.
	float far = smoothstep(0.0009, 0.0030, length(fwidth(rest)));
	float show = 1.0;
	float tone = 1.0;
	if (pic.x > 2.5) {
		vec4 t = texture(hair_set, vec3(UV, pic.y));
		tone = t.r * t.r * 2.5;
		// Fine tips get lost in the smaller pictures; this keeps the hair as full from far away as close by.
		float level = max(0.0, log2(length(fwidth(UV)) * 1024.0));
		show = t.a * (1.0 + level * 0.1);
		tone = min(tone, 1.5);
		far = 0.0;
	} else if (lock.x > 0.0) {
		float across = fract(lock.x) * 9.0;
		float hair = dice(vec2(floor(across), floor(lock.x)));
		float ends = 0.55 + 0.6 * hair;
		float side = abs(fract(across) - 0.5) * 2.0;
		show = step(lock.y, ends) * step(side, 1.0 - lock.y * 0.55);
		tone = 0.75 + 0.5 * hair;
	} else {
		float dense = clamp(-lock.x - 1.0, 0.0, 1.0);
		float hair = dice3(floor(rest * vec3(1700.0, 520.0, 1700.0)));
		show = step(hair, mix(dense * 2.6 + 0.05, 1.0, far));  // The colour thins out towards the edge, see character_look.gd.
		tone = 0.72 + 0.56 * hair;
	}
	ALBEDO = COLOR.rgb * mix(tone, 1.0, far);
	ALPHA = show;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	// Soft edges, by the same samples that smooth the edges of everything else.
	ALPHA_ANTIALIASING_EDGE = 0.1;
	ALPHA_TEXTURE_COORDINATE = UV * 1024.0;
	ROUGHNESS = 0.74;
	SPECULAR = 0.18;
}
