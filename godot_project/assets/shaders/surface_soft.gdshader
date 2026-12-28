shader_type spatial;
render_mode cull_disabled;
// The same, for things of which there is a detailed and a light version. By itself, because it is a little slower.
#define SOFT
#include "res://assets/shaders/surface.gdshaderinc"
