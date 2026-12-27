// Where wheels and feet have pressed plants down, see scripts/world/trample.gd. One dot of the picture is 25 cm, and it repeats
// every 64 m: each dot knows which square it was pressed in. Red: when. Green: which way. Blue: how hard. Alpha: the square.
global uniform sampler2D trample : filter_nearest, repeat_enable;
global uniform float trample_now;

// The way it lies (x, z), and how flat it is from 0 to 1.
vec3 pressed(vec3 root) {
	ivec2 cell = ivec2(floor(root.xz * 4.0));
	vec4 p = texelFetch(trample, cell & ivec2(255), 0);
	ivec2 square = cell >> ivec2(8);
	if (p.b <= 0.0 || abs(p.a - float(((square.x * 7 + square.y * 13) & 63) + 1)) > 0.5) return vec3(0.0);
	float age = trample_now - p.r;
	float odd = fract(sin(dot(root.xz, vec2(39.3, 11.1))) * 24634.6);
	// It stays down for a while, and what was pressed hard stands up last.
	float flat_ = p.b * smoothstep(0.0, 0.12, age) * (1.0 - smoothstep(0.25, 1.0, age / (mix(9.0, 95.0, p.b * p.b) * (0.7 + 0.6 * odd))));
	float way = p.g + (odd - 0.5) * 1.5;
	return vec3(sin(way), cos(way), flat_);
}
