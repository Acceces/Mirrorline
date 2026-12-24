shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Shows a rendered backdrop behind the map's models, dithered against banding in the darks.
uniform sampler2D tex : filter_linear;
uniform sampler2D tex2 : filter_linear; // the system chart's inner view, faded in as it zooms
uniform float blend = 0.0;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 0.000001, 1.0);
}

void fragment() {
	float n = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) - 0.5;
	ALBEDO = max(mix(texture(tex, SCREEN_UV).rgb, texture(tex2, SCREEN_UV).rgb, blend) * (1.0 + n * 0.03) + n * 0.00025, vec3(0.0));
}
