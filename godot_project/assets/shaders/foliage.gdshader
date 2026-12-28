shader_type spatial;
render_mode cull_disabled;
// Leaves and cloth that move with the wind. `wind` is direction in x and z, and strength in y.
// Tree crowns bend more the higher they are. Cloth hangs still at `pin` and swings below it.
global uniform vec3 wind;
global uniform float wind_way; // Strength of the wind added up over time. TIME times the strength would make everything jump whenever the wind changes.
global uniform float wet;
uniform vec3 tint : source_color = vec3(0.35, 0.5, 0.25);
uniform float pin = -1.0;
varying vec3 world;

global uniform vec3 walker_at;
#include "res://assets/shaders/before.gdshaderinc"

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 0.7 + wind_way * 1.4;
	float gust = 0.6 + 0.4 * sin(t * 0.55 + world.x * 0.06 + world.z * 0.05);
	float wave = sin(t * 1.7 + world.x * 0.35 + world.z * 0.27) * 0.6 + sin(t * 3.9 + world.x * 1.9 + world.y * 1.3) * 0.25;
	vec2 dir = normalize(vec2(wind.x, wind.z) + vec2(0.001));
	float bend = pin < 0.0 ? smoothstep(0.2, 6.5, world.y) * 0.55 : clamp(pin - world.y, 0.0, 1.5) * 0.32;
	vec2 move = dir * (wave + 0.5) * gust * wind.y * bend;
	float flutter = pin < 0.0 ? sin(t * 7.0 + world.x * 9.0 + world.y * 11.0 + world.z * 7.0) * 0.022 * wind.y : 0.0;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(move.x, -abs(wave) * bend * wind.y * 0.08 + flutter, move.y, 0.0)).xyz;
}

void fragment() {
	if (!IN_SHADOW_PASS && before_player(VERTEX, INV_VIEW_MATRIX, FRAGCOORD.xy)) discard; // It stands between the camera and the player.
	float shade = 0.92 + 0.16 * fract(sin(dot(floor(world * 2.3), vec3(12.9, 78.2, 37.7))) * 43758.5);
	ALBEDO = tint * shade * mix(1.0, 0.75, wet);
	ROUGHNESS = mix(0.9, 0.45, wet);
	if (pin < 0.0) {
		BACKLIGHT = tint * 0.25;
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
