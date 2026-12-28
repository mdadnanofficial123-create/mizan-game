// What stands between the camera and the player comes apart in dots: posts, lamps, trunks, leaves, awnings. Only along that one line, and by
// distance alone, so nothing blinks. Needs `global uniform vec3 walker_at;`, set by nature.gd. Not in the shadow.
bool before_player(vec3 view_at, mat4 to_world, vec2 dot_at) {
	vec3 eye = to_world[3].xyz;
	vec3 line = walker_at + vec3(0.0, 1.1, 0.0) - eye;
	float len = length(line);
	if (len > 14.0 || -view_at.z > len) return false;
	vec3 to = (to_world * vec4(view_at, 1.0)).xyz - eye;
	float along = dot(to, line) / len;
	float wide = max(1.0, len / 5.0); // Behind a lorry the view is wider.
	float off = length(to - line * (along / len));
	off = min(off, length(view_at.xy)); // The middle of the picture as well: from behind a bus the player is far below it.
	float k = (1.0 - smoothstep(0.35 * wide, 0.75 * wide, off)) * (1.0 - smoothstep(0.62, 0.80, along / len));
	return fract(52.9829189 * fract(dot(floor(dot_at), vec2(0.06711056, 0.00583715)))) < k * mix(1.0, 0.94, smoothstep(0.7, 1.5, length(to))); // Right before the lens nothing of it is left.
}
