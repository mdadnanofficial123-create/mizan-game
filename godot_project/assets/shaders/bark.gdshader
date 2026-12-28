shader_type spatial;
// Trunks, branches and stones. They bend with the wind exactly as the leaves do. COLOR.r is light, COLOR.g is moss.
#include "plants.gdshaderinc"
uniform sampler2D bark : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float shine = 0.0;  // Skins of fruit and cactus.
varying vec3 paint;
varying flat vec2 share;

#include "res://assets/shaders/before.gdshaderinc"

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 root = MODEL_MATRIX[3].xyz;
	paint = COLOR.rgb;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(sway(world, root, tone_of(root)), 0.0)).xyz;
	share = seen(distance(CAMERA_POSITION_WORLD, root));
}

void fragment() {
	if (!IN_SHADOW_PASS && before_player(VERTEX, INV_VIEW_MATRIX, FRAGCOORD.xy)) discard; // It stands between the camera and the player.
	if (!IN_SHADOW_PASS && hidden(share, FRAGCOORD.xy)) {
		discard;
	}
	vec3 c = texture(bark, UV).rgb;
	float high = dot(c, vec3(0.333));
	float moss = smoothstep(0.35, 0.95, paint.g + (0.4 - high) * 0.9) * 0.8;
	c = mix(c, vec3(0.13, 0.17, 0.045) * (0.7 + high), moss);
	ALBEDO = c * tint * paint.r * mix(1.0, 0.62, wet);
	ROUGHNESS = mix(mix(0.92, 0.45, shine), 0.4, wet * (1.0 - moss));
	SPECULAR = mix(0.25, 0.5, shine);
	NORMAL_MAP = texture(bumps, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0 - smoothstep(15.0, 45.0, -VERTEX.z);
}
