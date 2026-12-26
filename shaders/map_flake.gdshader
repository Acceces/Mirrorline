shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, skip_vertex_transform;
// The mirror swarm (MapModels.flakes, docs/map.md "Look"): flat mirrors going round Sol, one or another catching the light
// for a moment as it turns.
#include "res://shaders/map_orbit.gdshaderinc"

varying flat vec3 col;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 mid = MODEL_MATRIX[3].xyz - centre;
	VERTEX = (VIEW_MATRIX * vec4(carried(mid, TIME) * (at - centre) + centre, 1.0)).xyz;
	float own = float(INSTANCE_ID % 977);
	float glint = pow(max(sin(TIME * (0.25 + fract(own * 0.618) * 0.5) + own * 2.4), 0.0), 60.0);
	col = COLOR.rgb * (1.0 + 2.2 * glint);
}

void fragment() {
	ALBEDO = col;
}
