// A part of a wreck chunk (Wreck, docs/ships.md "Destruction"; 2026-12-17, user: chunks read as
// plain orange boxes). Scorched hull, lit normally; only a band along the chunk's torn ends glows,
// white-hot at the cut and orange behind it, cooling with `heat`. The torn ends are the cut planes
// across the ship's length (Ship._break_apart; jagged since the same day, WreckCutter): `cut_lo` /
// `cut_hi` in the chunk's own z (the ship's
// long axis); an end that was the ship's own bow or stern has none (a large value). `part_xform`
// takes this part's vertices into the chunk's frame.
shader_type spatial;
render_mode cull_disabled;

uniform vec3 albedo : source_color = vec3(0.5);
uniform float heat = 1.0;
uniform float cut_lo = -1e6;
uniform float cut_hi = 1e6;
uniform float band = 2.5;
uniform mat4 part_xform;
// 1 = a torn piece (WreckCutter): the glow comes from its vertex colour (red = nearness to the
// tear), which follows the jagged edge; 0 = a whole part: the band along the planar cut.
uniform float torn = 0.0;

varying float chunk_z;

void vertex() {
	chunk_z = (part_xform * vec4(VERTEX, 1.0)).z;
}

void fragment() {
	ALBEDO = albedo;
	ROUGHNESS = 0.8;
	METALLIC = 0.3;
	// Distance to the nearest torn end, on either side (a long part can stick out past its cut).
	float d = min(abs(chunk_z - cut_lo), abs(cut_hi - chunk_z));
	float glow = torn > 0.5 ? COLOR.r : (1.0 - smoothstep(0.0, band, d)) * 0.6;
	// Inside of an open, torn shell: dark, hotter near the tear.
	if (!FRONT_FACING) {
		ALBEDO *= 0.15;
		glow = min(glow * 1.3, 1.0);
	}
	// Ragged edge: a little noise along the band so the cut isn't a clean line.
	float n = fract(sin(floor(chunk_z * 3.0) * 12.9898) * 43758.5453);
	glow *= 0.8 + 0.2 * n;
	// White-hot only right at the tear, orange behind it.
	float core = pow(glow, 4.0);
	vec3 hot = mix(vec3(1.0, 0.3, 0.06), vec3(1.0, 0.85, 0.6), core * heat);
	EMISSION = hot * glow * glow * heat * 2.2;
}
