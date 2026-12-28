shader_type spatial;
// The glass of a traffic light. Rows of small lights show close by, and run together from further away.
uniform vec3 glow : source_color = vec3(1.0, 0.2, 0.1);
uniform float on = 0.0;
varying vec3 at;
varying flat float figure;

global uniform vec3 walker_at;
#include "res://assets/shaders/before.gdshaderinc"

void vertex() {
	at = VERTEX;
}

void fragment() {
	if (!IN_SHADOW_PASS && before_player(VERTEX, INV_VIEW_MATRIX, FRAGCOORD.xy)) discard; // It stands between the camera and the player.
	vec2 p = vec2(at.x + at.z, at.y) * 62.0;
	float soft = fwidth(p.x) + fwidth(p.y);
	vec2 c = fract(p) - 0.5;
	float dot_ = mix(smoothstep(0.46, 0.18, length(c)), 0.55, clamp(soft * 0.9 - 0.15, 0.0, 1.0));
	ALBEDO = mix(vec3(0.018, 0.02, 0.022) + glow * 0.035, glow * 0.6, on);
	ROUGHNESS = 0.12;
	EMISSION = glow * on * (0.5 + 5.5 * dot_);
}
