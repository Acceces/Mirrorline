shader_type spatial;
render_mode unshaded, shadows_disabled;
// The planet's own piece of the backdrop on a real sphere, so orbits, moons and ships pass behind it.
uniform sampler2D tex : filter_linear;

void fragment() {
	ALBEDO = texture(tex, SCREEN_UV).rgb;
}
