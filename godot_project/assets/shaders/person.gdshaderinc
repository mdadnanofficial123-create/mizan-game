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

// Pictures in sets, see tools/people_textures.py. UV2.x tells the set (0 none, 1 skin, 2 cloth), UV2.y the place in it.
uniform sampler2DArray skin_set : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray cloth_set : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 rest;
varying flat vec2 pic;

void vertex() {
	rest = CUSTOM0.xyz;
	pic = vec2(UV2.x, floor(UV2.y));
	// What is worn under something else is drawn so many metres further off, straight along the line of sight: it keeps its place on the
	// screen, but a thigh in full stride no longer comes through the apron over it. See _give_way in character_look.gd. Not from the sun.
	float back = UV2.y - pic.y;
	if (back > 0.002 && PROJECTION_MATRIX[3][3] < 0.5) {
		VERTEX += normalize(VERTEX - (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz) * back;
	}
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

#include "res://assets/shaders/dots.gdshaderinc"

void fragment() {
	DOTS
	vec3 tone = COLOR.rgb;
	float hidden = 1.0;
	float greasy = -1.0;  // The roughness from the picture of the skin.
	bool eye = false;
	if (pic.x > 1.5) {
		vec4 t = texture(cloth_set, vec3(UV, pic.y));
		tone *= t.r * t.r * 2.5;
		hidden = t.a;
		// No cloth is pure white; it would burn out in the sun.
		tone *= 0.66 / max(0.66, max(tone.r, max(tone.g, tone.b)));
		// The folds. The directions of the picture come from how the place changes over the screen.
		vec3 dp1 = dFdx(VERTEX);
		vec3 dp2 = dFdy(VERTEX);
		vec2 du1 = dFdx(UV);
		vec2 du2 = dFdy(UV);
		vec3 p2 = cross(dp2, NORMAL);
		vec3 p1 = cross(NORMAL, dp1);
		vec3 tangent = p2 * du1.x + p1 * du2.x;
		vec3 binormal = p2 * du1.y + p1 * du2.y;
		float big = max(dot(tangent, tangent), dot(binormal, binormal));
		if (big > 1e-20) {
			vec2 n = t.gb * 2.0 - 1.0;
			float k = inversesqrt(big);
			NORMAL = normalize(NORMAL * sqrt(max(0.05, 1.0 - dot(n, n))) + tangent * k * n.x - binormal * k * n.y);
		}
	} else if (pic.x > 0.5) {
		vec4 t = texture(skin_set, vec3(UV, pic.y));
		vec3 seen = t.rgb * t.rgb * 2.5;
		greasy = t.a;
		if (pic.y > 17.5) {  // The painted eyes are brighter than real ones.
			eye = true;
			seen = mix(vec3(dot(seen, vec3(0.3, 0.6, 0.1))), seen, 0.5) * 0.72;
		}
		tone *= seen;
	}
	float shine = COLOR.a;
	if (greasy > 0.0 && !eye) {
		shine = greasy;
	}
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
	// Close by: pores on skin, the weave of cloth. Both fade out before they could shimmer.
	float skin_part = 1.0 - step(0.05, abs(COLOR.a - 0.55));
	float cloth_part = step(0.80, COLOR.a);
	float size = length(fwidth(rest));
	float near = 1.0 - smoothstep(0.0006, 0.0018, size);
	if (near > 0.01 && skin_part + cloth_part > 0.5) {
		float fine = mix(sin(rest.x * 2600.0) * sin(rest.y * 2600.0) * 0.5 + 0.5, grain(rest * 900.0), skin_part);
		tone *= 1.0 + (fine - 0.5) * near * mix(0.16, 0.10, skin_part);
		shine = clamp(shine + (fine - 0.5) * 0.16 * near, 0.05, 1.0);
		// The same pores and threads as tiny bumps in the light.
		vec3 dx = dFdx(VERTEX);
		vec3 dy = dFdy(VERTEX);
		vec3 ax = cross(dy, NORMAL);
		vec3 ay = cross(NORMAL, dx);
		float whole = dot(dx, ax);
		float high = fine * near * mix(0.00010, 0.00009, skin_part);
		vec3 slope = sign(whole) * (dFdx(high) * ax + dFdy(high) * ay);
		NORMAL = normalize(abs(whole) * NORMAL - slope);
	}
	AO = hidden;
	ALBEDO = tone;
	ROUGHNESS = shine;
	if (eye) {  // Wet.
		ROUGHNESS = 0.06;
	}
	SPECULAR = eye ? 0.6 : mix(0.3, 0.45, skin_part);
	RIM = eye ? 0.0 : 0.12;
	RIM_TINT = 0.6;
}
