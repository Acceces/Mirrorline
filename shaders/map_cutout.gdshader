shader_type spatial;
render_mode unshaded, shadows_disabled;
// The planet's own piece of the backdrop on a solid of its real shape, so orbits, moons, ships and fog
// pass behind it.
#include "res://shaders/map_noise.gdshaderinc"
#include "res://shaders/map_shape.gdshaderinc"
uniform sampler2D tex : filter_linear;

void vertex() {
	vec3 u = normalize(VERTEX);
	VERTEX = u * axes * (1.0 + lump(u, false));
}

void fragment() {
	ALBEDO = texture(tex, SCREEN_UV).rgb;
}
