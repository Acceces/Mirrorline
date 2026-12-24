shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// The Cascade's debris past Neptune (MapModels.debris), seen through the fog: flakes only add their
// light, so none shows as a dark speck, and thick fog covers them.
#include "res://shaders/map_fog_at.gdshaderinc"

void fragment() {
	float clear = 1.0 - fog_at(SCREEN_UV, PROJECTION_MATRIX, INV_VIEW_MATRIX, CAMERA_POSITION_WORLD).a;
	ALBEDO = COLOR.rgb * clear * clear;
}
