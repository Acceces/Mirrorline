shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Debris circling a world (MapModels.debris_ring, docs/map.md "Look"): barely seen in the world's shadow.
// The pieces only add light, so none shows as a dark speck.
uniform vec3 sun_dir = vec3(1.0, 0.0, 0.0); // direction to Sol
uniform vec3 centre = vec3(0.0); // the world's middle
uniform float body_r = 1.0; // the world's radius

varying flat vec3 col;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - centre;
	float along = dot(at, sun_dir);
	float off = length(at - sun_dir * along);
	col = COLOR.rgb * (along > 0.0 ? 1.0 : mix(0.12, 1.0, smoothstep(0.97, 1.04, off / body_r)));
}

void fragment() {
	ALBEDO = col;
}
