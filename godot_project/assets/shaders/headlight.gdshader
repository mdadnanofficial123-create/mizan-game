shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
// What two lamps throw on whatever lies ahead. The box only says where to look: the light is laid on the surface that the
// picture really shows there (road, kerb, hill, wall), so it can never lie under the road or float above it.
// The box is 11 m wide, 13 m long and begins at the bumper, at z = -6.5.
uniform float night : hint_range(0.0, 1.0) = 0.0;
instance uniform float by_hand = -1.0;  // Below zero the lamps follow the night, else 0 is off and 1 on.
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

float one(vec2 p, float x) {
	float wide = 0.35 + p.y * 1.5;
	float d = (p.x - x * (1.0 + p.y * 0.5)) / wide;
	return exp(-d * d * 2.2) * smoothstep(0.0, 0.16, p.y) * pow(max(1.0 - p.y, 0.0001), 1.6);
}

void fragment() {
	float depth = textureLod(depth_picture, SCREEN_UV, 0.0).r;
	vec4 seen = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vec3 at = (to_box * INV_VIEW_MATRIX * vec4(seen.xyz / seen.w, 1.0)).xyz;
	vec2 p = vec2(at.x, (at.z + 6.5) / 13.0);
	if (p.y < 0.0 || p.y > 1.0 || abs(p.x) > 5.5) {
		discard;
	}
	float l = one(p, -0.62) + one(p, 0.62);
	// The lamps shine a little downwards: what stands high is hardly lit, and nothing far below.
	l *= smoothstep(0.95, 0.25, at.y) * smoothstep(-2.9, -2.0, at.y);
	ALBEDO = vec3(1.0, 0.93, 0.78) * l * 0.30 * on * smoothstep(5.4, 2.0, abs(p.x));
}
