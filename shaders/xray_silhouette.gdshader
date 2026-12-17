// See-through silhouette of an enemy ship (2026-12-17, user; docs/visual_style.md, "Hidden
// enemy silhouette"). A next pass on the enemy's hull parts: drawn without depth test, only where
// the stencil isn't the enemy's mark (its visible hull writes XRAY_REF, ShipModelBuilder.add_xray),
// so it shows exactly where something (the player's ship, a wreck) hides the enemy. It writes the
// mark too, so overlapping parts tint once: a flat red silhouette laid over whatever is in front,
// stronger at the rim (mixed, not added: added red on the white hull read as pale pink).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_back, fog_disabled, shadows_disabled;
stencil_mode read, write, compare_not_equal, 2;

uniform vec3 color : source_color = vec3(1.0, 0.4, 0.3);
uniform float strength = 0.55;

void fragment() {
	float rim = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	ALBEDO = color;
	ALPHA = clamp(strength * (0.6 + 0.8 * rim * rim), 0.0, 1.0);
}
