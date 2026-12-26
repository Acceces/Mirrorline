shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Shows a rendered backdrop behind the map's models, dithered against banding in the darks.
uniform sampler2D tex : filter_linear;
uniform sampler2D tex2 : filter_linear; // the system chart's inner view, faded in as it zooms
uniform float blend = 0.0;
#include "res://shaders/map_noise.gdshaderinc"
#include "res://shaders/map_fog_at.gdshaderinc"

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 0.000001, 1.0);
}

void fragment() {
	float n = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) - 0.5;
	vec3 col = mix(texture(tex, SCREEN_UV).rgb, texture(tex2, SCREEN_UV).rgb, blend);
	// The banks churn slowly.
	vec2 stir = vec2(noise(vec3(SCREEN_UV * 7.0, TIME * 0.05)), noise(vec3(SCREEN_UV * 7.0 + 30.0, TIME * 0.05))) - 0.5;
	vec4 f = fog_at(SCREEN_UV + stir * 0.035, PROJECTION_MATRIX, INV_VIEW_MATRIX, CAMERA_POSITION_WORLD);
	float edge = length((SCREEN_UV - 0.5) * vec2(1.15, 1.0));
	col = col * (1.0 - f.a) + f.rgb * mix(1.0, 0.5, smoothstep(0.35, 0.85, edge));
	ALBEDO = max(col * (1.0 + n * 0.03) + n * 0.00025, vec3(0.0));
}
