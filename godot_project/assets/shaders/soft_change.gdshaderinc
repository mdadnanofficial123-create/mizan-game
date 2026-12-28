// The soft change between the detailed and the light version of a thing. Each thing changes for itself, by how far away it is.
// Over `soft` metres both are drawn, and every dot of the screen shows exactly one of them: no hole, no jump, and nothing see-through to sort.
uniform int part = 0; // 1 is the detailed version, 2 the light one, 0 is always there.
uniform float reach = 42.0; // Up to here all of the detail.
uniform float soft = 14.0;
uniform float last = 0.0; // Where the light version ends, over its last fifth. 0: it is always there.
varying flat vec2 share; // How much of the detailed one is seen here, and how much of either.

vec2 share_at(float off) {
	return vec2(1.0 - clamp((off - reach) / soft, 0.0, 1.0), last > 0.0 ? 1.0 - clamp((off - last * 0.8) / (last * 0.2), 0.0, 1.0) : 1.0);
}

bool nothing_of(vec2 s) {
	return part == 1 ? s.x <= 0.0 : (s.x >= 1.0 || s.y <= 0.0);
}

float dots(vec2 at) {
	return fract(52.9829189 * fract(dot(floor(at), vec2(0.06711056, 0.00583715))));
}

bool other_one(vec2 at, vec2 s) { // Whether this dot belongs to the other version, or to what is behind.
	float d = dots(at);
	return ((d < s.x) != (part == 1)) || dots(at.yx + 17.0) >= s.y;
}
