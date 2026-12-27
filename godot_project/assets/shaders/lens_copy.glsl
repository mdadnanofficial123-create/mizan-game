#[compute]
#version 450
// Keeps the picture as it was, for lens.glsl to read from. The engine does not let its own picture be copied directly.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform restrict readonly image2D picture;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2D kept;

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (all(lessThan(px, imageSize(picture)))) imageStore(kept, px, imageLoad(picture, px));
}
