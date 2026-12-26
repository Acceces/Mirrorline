shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;
// Debris circling a world (MapModels.debris_ring, docs/map.md "Look"): barely seen in the world's shadow.
// The pieces only add light, so none shows as a dark speck.
uniform vec3 sun_dir = vec3(1.0, 0.0, 0.0); // direction to Sol
uniform float body_r = 1.0; // the world's radius

#include "res://shaders/map_orbit.gdshaderinc"

varying flat vec3 col;

void vertex() {
	mat3 on = carried(MODEL_MATRIX[3].xyz - centre, TIME);
	vec3 at = on * ((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - centre);
	VERTEX = (VIEW_MATRIX * vec4(at + centre, 1.0)).xyz;
	float own = float(INSTANCE_ID % 977);
	float glint = pow(max(sin(TIME * (0.2 + fract(own * 0.618) * 0.5) + own * 2.4), 0.0), 60.0);
	float along = dot(at, sun_dir);
	float off = length(at - sun_dir * along);
	col = COLOR.rgb * (1.0 + 1.5 * glint) * (along > 0.0 ? 1.0 : mix(0.12, 1.0, smoothstep(0.97, 1.04, off / body_r)));
}

void fragment() {
	ALBEDO = col;
}
