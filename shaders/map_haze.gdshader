shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Faint fog in the orbits' plane among the asteroid belt's rocks and the swarm's mirrors
// (MapModels.haze, docs/map.md "Look"), in the manner of the banks past Neptune. Always behind the
// models; it only adds light, so it never dims Sol's glow.
#include "res://shaders/map_noise.gdshaderinc"

uniform sampler2D thick : filter_linear, repeat_disable, hint_default_white; // where the rocks or mirrors are
uniform float reach = 1.0; // half the sheet's size
uniform float grain = 1.0; // banks per unit
uniform float seed = 0.0;
uniform float strength = 0.3;
uniform vec3 near_col = vec3(0.1); // linear light, near Sol and far out
uniform vec3 far_col = vec3(0.05);

uniform float pace = 0.0; // radians a second it goes round with them

varying vec2 at;

void vertex() {
	at = VERTEX.xz;
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z = 0.000002 * POSITION.w;
}

void fragment() {
	float r = length(at) / reach;
	float a = TIME * pace;
	vec2 own = vec2(at.x * cos(a) - at.y * sin(a), at.x * sin(a) + at.y * cos(a));
	vec3 q = vec3(own.x, TIME * 0.006, own.y) * grain + vec3(0.0, TIME * 0.008, 0.0) + seed;
	q += (vec3(noise(q * 1.7), 0.0, noise(q * 1.7 + 9.4)) - 0.5) * 0.9;
	float bank = 0.25 + 1.1 * smoothstep(0.28, 0.75, fbm(q, 5));
	float den = texture(thick, own / reach * 0.5 + 0.5).r * bank * smoothstep(1.0, 0.75, r);
	float n = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) - 0.5;
	ALBEDO = mix(near_col, far_col, smoothstep(0.1, 0.8, r));
	ALPHA = max((1.0 - exp(-den * strength)) * (1.0 + n * 0.06), 0.0);
}
