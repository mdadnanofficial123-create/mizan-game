// What all plants share: how they lean in the wind, step aside, and change from one level of detail to the next.
#include "trample.gdshaderinc"
global uniform vec3 wind;
global uniform float wind_way; // Strength of the wind added up over time. TIME times the strength would make everything jump whenever the wind changes.
global uniform float wet;
global uniform vec3 walker_at;
uniform float calm = 1.0;  // Close to 0 for plants in a room.
uniform float low = 0.0;  // 1 for what grows at your feet: it bends more, and steps aside for whoever walks through.
uniform vec2 span = vec2(0.0);  // Shown from here to there, in metres from the eye. 0 means no limit.
uniform float band = 3.0;  // Half of the stretch in which one level gives way to the next.

float tone_of(vec3 root) {
	return fract(sin(dot(root.xz, vec2(12.9, 78.2))) * 43758.5);
}

vec3 sway(vec3 world, vec3 root, float own) {
	float t = TIME * 0.7 + wind_way * 1.4;
	float up = max(world.y - root.y, 0.0);
	float gust = 0.6 + 0.4 * sin(t * 0.55 + root.x * 0.06 + root.z * 0.05);
	float wave = sin(t * 1.3 + root.x * 0.35 + root.z * 0.27) * 0.6 + sin(t * 2.7 + own * 40.0) * 0.25;
	vec2 dir = normalize(vec2(wind.x, wind.z) + vec2(0.001));
	vec2 move = dir * (wave + 0.5) * gust * wind.y * mix(up * up * 0.011, up * up / (1.0 + up) * 0.22, low);
	float sink = 0.0;
	if (low > 0.5) {
		vec2 off = root.xz - walker_at.xz;
		float near = (1.0 - smoothstep(0.15, 0.8, length(off))) * (1.0 - step(1.2, abs(walker_at.y - root.y)));
		move += normalize(off + vec2(0.001)) * near * 0.5 * min(up, 1.2);
		sink = near * 0.25 * min(up, 1.2);
		vec3 down = pressed(root);
		move = mix(move, down.xy * up * 0.92, down.z);
		sink = mix(sink, up * 0.86, down.z);
	}
	return vec3(move.x, -sink, move.y) * calm;
}

// How much of this level is seen: x at its near end, y at its far end.
vec2 seen(float far) {
	return vec2(span.x > 0.0 ? 1.0 - smoothstep(span.x - band, span.x + band, far) : 0.0, span.y > 0.0 ? 1.0 - smoothstep(span.y - band, span.y + band, far) : 1.0);
}

float grain(vec2 at) {
	return fract(52.9829189 * fract(dot(at, vec2(0.06711056, 0.00583715))));
}

// Two levels share the dots of the picture between them, so that no plant jumps and none is seen twice.
bool hidden(vec2 share, vec2 at) {
	float g = grain(floor(at));
	return g < share.x || g >= share.y;
}
