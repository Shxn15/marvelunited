shader_type spatial;
// What the table mirrors lies below it.
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;
#define MIRROR
#include "res://scripts/view/gallery/wall_picture.gdshaderinc"
