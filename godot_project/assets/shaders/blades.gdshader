shader_type spatial;
render_mode cull_disabled;
// Grass blades: they lean with the wind and step aside for whoever walks through.
#include "trample.gdshaderinc"
global uniform vec3 wind;
global uniform float wind_way; // Strength of the wind added up over time. TIME times the strength would make everything jump whenever the wind changes.
global uniform float wet;
global uniform vec3 walker_at;
uniform sampler2D lawns : source_color, filter_nearest, repeat_disable;
uniform vec4 area = vec4(0.0, 0.0, 1.0, 1.0);
uniform sampler2D hills : filter_linear, repeat_disable, hint_default_black;
uniform vec4 hills_at = vec4(0.0, 0.0, 1.0, 1.0);
varying vec3 tint;
varying float high;
varying float tone;
varying float own;
varying float lush;

void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec4 lawn = textureLod(lawns, (root.xz - area.xy) / area.zw, 0.0);
	bool grows = lawn.a > 0.5 && all(greaterThan(root.xz, area.xy)) && all(lessThan(root.xz, area.xy + area.zw));
	tint = lawn.rgb;
	high = UV.y;
	own = COLOR.r;
	lush = 0.5 + 0.5 * sin(root.x * 0.31 + sin(root.z * 0.23) * 2.0) * sin(root.z * 0.27 + 1.3);
	tone = fract(sin(dot(root.xz, vec2(12.9, 78.2))) * 43758.5);
	float t = TIME * 1.0 + wind_way * 1.6;
	float wave = sin(t * 1.6 + root.x * 0.45 + root.z * 0.38) + 0.4 * sin(t * 4.3 + root.x * 2.1);
	vec2 dir = normalize(vec2(wind.x, wind.z) + vec2(0.001));
	vec2 move = dir * (wave * 0.5 + 0.6) * wind.y * 0.22 * high * high;
	vec2 off = root.xz - walker_at.xz;
	float near = 1.0 - smoothstep(0.1, 0.65, length(off));
	near *= 1.0 - step(1.2, abs(walker_at.y - root.y));
	move += normalize(off + vec2(0.001)) * near * 0.26 * high;
	vec3 down = pressed(root);
	float up = max((MODEL_MATRIX * vec4(VERTEX, 1.0)).y - root.y, 0.0);
	move = mix(move, down.xy * up * 0.95, down.z);
	VERTEX += (inverse(MODEL_MATRIX) * vec4(move.x, -mix(near * 0.15 * high, up * 0.84, down.z), move.y, 0.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
	vec2 h = (root.xz - hills_at.xy) / hills_at.zw;
	float ground = 0.02;
	if (all(greaterThan(h, vec2(0.0))) && all(lessThan(h, vec2(1.0)))) {
		// The dots stand on the corners, not in the middles.
		ground = max(0.02, textureLod(hills, (h * vec2(47.0, 27.0) + 0.5) / vec2(48.0, 28.0), 0.0).r);
	}
	VERTEX.y += (ground - root.y) / max(length(MODEL_MATRIX[1].xyz), 0.01);
	if (!grows) {
		VERTEX = vec3(0.0, -50.0, 0.0);
	}
}

void fragment() {
	vec3 dry = vec3(0.62, 0.56, 0.30);
	vec3 col = mix(tint * vec3(0.92, 1.0, 0.80), tint * vec3(1.12, 1.04, 0.72), tone);
	col = mix(col, dry, smoothstep(0.86, 1.0, own) * 0.7 + (1.0 - lush) * 0.12);
	float rib = 1.0 - 0.16 * (1.0 - smoothstep(0.0, 0.14, abs(UV.x - 0.5)));
	ALBEDO = col * mix(0.38, 1.22, high) * rib * mix(1.0, 0.78, wet);
	ROUGHNESS = mix(0.7, 0.35, wet);
	SPECULAR = 0.3;
	BACKLIGHT = col * vec3(0.4, 0.45, 0.15) * high;
	NORMAL = normalize((VIEW_MATRIX * vec4((UV.x - 0.5) * 0.5, 1.0, 0.15, 0.0)).xyz);
}
