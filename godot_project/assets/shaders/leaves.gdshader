shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Twigs of leaves on cards. COLOR.r is how much light reaches them, COLOR.g how freely they move, COLOR.b their own tone.
#include "plants.gdshaderinc"
uniform sampler2D leaf : source_color, filter_linear_mipmap_anisotropic, repeat_disable, hint_default_white;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
varying float own;
varying vec3 paint;
varying flat vec2 share;

#include "res://assets/shaders/before.gdshaderinc"

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 root = MODEL_MATRIX[3].xyz;
	own = tone_of(root);
	paint = COLOR.rgb;
	float t = TIME * 0.7 + wind_way * 1.4;
	vec3 flutter = vec3(sin(t * 5.0 + world.x * 3.0 + world.y * 4.0), sin(t * 6.3 + world.z * 3.7 + world.x * 2.0), sin(t * 5.6 + world.y * 3.1)) * COLOR.g * (0.012 + 0.07 * wind.y) * mix(1.0, 0.35, low);
	VERTEX += (inverse(MODEL_MATRIX) * vec4(sway(world, root, own) + flutter * calm, 0.0)).xyz;
	share = seen(distance(CAMERA_POSITION_WORLD, root));
}

void fragment() {
	if (!IN_SHADOW_PASS && before_player(VERTEX, INV_VIEW_MATRIX, FRAGCOORD.xy)) discard; // It stands between the camera and the player.
	vec4 c = texture(leaf, UV);
	// Small pictures far away lose their thin parts. This keeps the crown full.
	float far = max(textureQueryLod(leaf, UV).x, 0.0);
	if (c.a * (1.0 + far * 0.35) < 0.42) {
		discard;
	}
	if (!IN_SHADOW_PASS && hidden(share, FRAGCOORD.xy)) {
		discard;
	}
	vec3 shade = mix(vec3(0.92, 1.0, 0.86), vec3(1.12, 1.02, 0.82), own) * mix(vec3(0.90, 0.95, 0.92), vec3(1.10, 1.05, 1.0), paint.b);
	ALBEDO = c.rgb * tint * shade * paint.r * mix(1.0, 0.78, wet);
	ROUGHNESS = mix(0.62, 0.3, wet);
	SPECULAR = 0.25;
	BACKLIGHT = c.rgb * tint * vec3(0.55, 0.6, 0.22) * paint.r;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	NORMAL = normalize(NORMAL);
	NORMAL_MAP = texture(bumps, UV).rgb;
	NORMAL_MAP_DEPTH = 0.8 * (1.0 - smoothstep(12.0, 40.0, -VERTEX.z));
}
