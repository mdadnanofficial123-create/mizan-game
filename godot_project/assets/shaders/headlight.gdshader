shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
// What two lamps throw on whatever lies ahead. The box only says where to look: the light is laid on the surface that the
// picture really shows there (road, kerb, hill, wall), so it can never lie under the road or float above it.
// The box is 13 m wide, 24 m long and begins at the bumper, at z = -12. Dipped beams: little light right before the bumper, most at 5 to
// 12 m, and a sharp upper edge that sinks slowly, so walls and people far ahead are lit only up to the knee.
uniform float night : hint_range(0.0, 1.0) = 0.0;
instance uniform float by_hand = -1.0;  // Below zero the lamps follow the night, else 0 is off and 1 on.
uniform sampler2D seen_picture : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D depth_picture : hint_depth_texture, repeat_disable, filter_nearest;
varying flat mat4 to_box;
varying flat float on;

void vertex() {
	to_box = inverse(MODEL_MATRIX);
	on = by_hand < 0.0 ? night : by_hand;
	if (on < 0.01) {
		VERTEX = vec3(0.0);  // By day there is nothing to draw.
	}
}

float one(float x, float d, float side) {
	float wide = 0.55 + d * 0.16;
	float off = (x - side * (1.0 + d * 0.02)) / wide;
	return exp(-off * off * 1.5) * (0.15 * smoothstep(0.0, 1.0, d) + smoothstep(1.0, 6.5, d)) * (1.0 - smoothstep(9.0, 23.0, d)) / (1.0 + d * 0.035);
}

void fragment() {
	float depth = textureLod(depth_picture, SCREEN_UV, 0.0).r;
	vec4 seen = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vec3 at = (to_box * INV_VIEW_MATRIX * vec4(seen.xyz / seen.w, 1.0)).xyz;
	float d = at.z + 12.0;
	if (d < 0.0 || d > 24.0 || abs(at.x) > 6.5) {
		discard;
	}
	float l = one(at.x, d, -0.62) + one(at.x, d, 0.62);
	float edge = 0.72 - d * 0.014 + 0.05 * smoothstep(0.0, -3.0, at.x);
	l *= mix(1.0, 0.07, smoothstep(edge - 0.10, edge + 0.12, at.y)) * smoothstep(1.7, 1.0, at.y) * smoothstep(-2.9, -2.0, at.y);
	l *= on * smoothstep(6.4, 3.0, abs(at.x));
	// What is lit keeps its own colour and pattern: the picture of it is made brighter, and only a little is laid over it.
	vec3 there = min(textureLod(seen_picture, SCREEN_UV, 0.0).rgb, vec3(0.5));
	ALBEDO = vec3(1.0, 0.93, 0.78) * (there * 5.0 + 0.035) * l;
}
