shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// A whole plant far away: one square that turns to the eye and shows the plant from the nearest of 8 sides and 3 heights.
// The same square turns to the sun when shadows are drawn, so far trees keep their shadows.
#include "plants.gdshaderinc"
uniform sampler2D leaf : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D bumps : filter_linear_mipmap, repeat_disable;
uniform float rows = 3.0;  // Rows in the picture: three heights for each form.
varying flat vec2 way;  // Which side and which height.
varying flat vec3 right;
varying flat vec3 over;
varying flat vec3 ahead;
varying flat float own;
varying flat vec2 share;
varying flat float tall;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 big = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	float half_size = abs(VERTEX.x);
	vec2 corner = vec2(sign(VERTEX.x), COLOR.r * 2.0 - 1.0);
	vec3 mid = root + MODEL_MATRIX[1].xyz * (VERTEX.y - corner.y * half_size);
	ahead = PROJECTION_MATRIX[3][3] > 0.5 ? normalize(INV_VIEW_MATRIX[2].xyz) : normalize(CAMERA_POSITION_WORLD - mid);
	right = normalize(cross(vec3(0.0, 1.0, 0.001), ahead));
	over = cross(ahead, right);
	vec3 own_way = vec3(dot(MODEL_MATRIX[0].xyz, ahead) / big.x, ahead.y, dot(MODEL_MATRIX[2].xyz, ahead) / big.z);
	way = vec2(mod(atan(own_way.x, own_way.z) / (PI / 4.0) + 8.0, 8.0), clamp((degrees(asin(clamp(own_way.y, -1.0, 1.0))) - 5.0) / 30.0, 0.0, 2.0));
	vec3 at = mid + (right * corner.x * big.x + over * corner.y * big.y) * half_size;
	own = tone_of(root);
	tall = half_size * big.y * 2.0;
	at += sway(at, root, own);
	share = seen(distance(CAMERA_POSITION_WORLD, root));
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	if (!IN_SHADOW_PASS && hidden(share, FRAGCOORD.xy)) {
		discard;
	}
	LIGHT_VERTEX = VERTEX + (VIEW_MATRIX * vec4(0.0, tall, 0.0, 0.0)).xyz;  // Not in the shadow of its own square.
	float g = 0.5 + (grain(floor(FRAGCOORD.xy) + vec2(17.0, 5.0)) - 0.5) * 0.4;  // Only halfway between two sides are their dots mixed.
	vec2 at = UV + vec2(mod(floor(way.x + g), 8.0) / 8.0, floor(way.y + g) / rows);
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	vec4 c = textureGrad(leaf, at, dx, dy);
	if (c.a < 0.4) {
		discard;
	}
	vec3 shade = mix(vec3(0.92, 1.0, 0.86), vec3(1.12, 1.02, 0.82), own);
	ALBEDO = c.rgb * shade * 0.84 * mix(1.0, 0.78, wet);  // A little darker: twigs do not shade each other here.
	ROUGHNESS = mix(0.7, 0.35, wet);
	SPECULAR = 0.2;
	BACKLIGHT = c.rgb * vec3(0.3, 0.34, 0.13);
	vec3 n = textureGrad(bumps, at, dx, dy).rgb * 2.0 - 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(right * n.x + over * n.y + ahead * n.z, 0.0)).xyz);
}
