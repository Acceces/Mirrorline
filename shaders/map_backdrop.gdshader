shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Shows a rendered backdrop behind the map's models, dithered against banding in the darks.
uniform sampler2D tex : filter_linear;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 0.000001, 1.0);
}

void fragment() {
	float n = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) - 0.5;
	ALBEDO = max(texture(tex, SCREEN_UV).rgb * (1.0 + n * 0.03) + n * 0.00025, vec3(0.0));
}
