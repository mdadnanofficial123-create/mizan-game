shader_type spatial;
render_mode cull_disabled;
// Rivers and ponds: rolling waves, small ripples, rings where rain falls, and a view of the bed near the edge.
global uniform vec3 wind;
global uniform float rain_now;
uniform vec3 deep : source_color = vec3(0.06, 0.2, 0.25);
uniform vec3 shallow : source_color = vec3(0.24, 0.48, 0.5);
uniform vec2 flow = vec2(0.5, 0.0);
uniform float swell = 0.07;
uniform sampler2D ripple : repeat_enable, filter_linear_mipmap, hint_normal;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float s = swell * (0.5 + wind.y);
	float a = world.x * 0.55 - TIME * 1.1 + world.z * 0.2;
	float b = world.z * 0.9 + TIME * 0.8 + world.x * 0.13;
	VERTEX.y += (sin(a) + 0.6 * sin(b)) * s;
	NORMAL = normalize(vec3(-cos(a) * 0.55 * s, 1.0, -0.54 * cos(b) * s));
}

float ring(vec2 p) {
	vec2 cell = floor(p);
	vec2 at = fract(p) - 0.5;
	float r = fract(sin(dot(cell, vec2(12.9, 78.2))) * 43758.5);
	float t = fract(TIME * 1.3 + r);
	return smoothstep(0.05, 0.0, abs(length(at) - t * 0.45)) * (1.0 - t);
}

void fragment() {
	vec2 p = world.xz;
	vec3 n1 = texture(ripple, p * 0.11 + flow * TIME * 0.05).rgb * 2.0 - 1.0;
	vec3 n2 = texture(ripple, p * 0.27 - flow.yx * TIME * 0.04 + 0.3).rgb * 2.0 - 1.0;
	vec2 slope = (n1.xy + n2.xy) * 0.1 * (0.6 + wind.y);
	float rings = rain_now > 0.01 ? (ring(p * 2.0) + ring(p * 3.1 + 7.0)) * rain_now : 0.0;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(slope.x, 0.0, slope.y, 0.0)).xyz + vec3(rings * 0.25));
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	float raw = texture(depth_tex, SCREEN_UV).r;
	vec4 back = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float thick = clamp((-back.z / back.w + VERTEX.z) / 2.2, 0.0, 1.0);
	vec3 col = mix(shallow, deep, thick);
	float foam = (1.0 - smoothstep(0.0, 0.16, thick)) * (0.5 + 0.5 * n2.x);
	ALBEDO = mix(col, vec3(0.9), foam * 0.5) + rings * 0.12;
	ROUGHNESS = 0.06;
	METALLIC = 0.0;
	SPECULAR = 0.7;
	EMISSION = col * 0.05;
	ALPHA = clamp(mix(0.55, 0.96, thick) + fresnel * 0.4, 0.0, 1.0);
	if (!FRONT_FACING) {  // From below: a clear window above, a mirror further off. Who swims there keeps their head.
		ALPHA = mix(0.55, 0.18, smoothstep(0.35, 0.75, abs(dot(NORMAL, VIEW))));
	}
}
