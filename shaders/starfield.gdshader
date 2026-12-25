shader_type sky;
// Procedural starfield computed per pixel from view direction, so it stays crisp even
// through the battle camera's very narrow (telephoto) field of view.

uniform vec3 tint = vec3(0.85, 0.9, 1.0);
uniform float band_strength = 0.02;
// Sun disc: angular radius in radians (~0.12 deg, about right for the asteroid belt).
// 0: no disc (at Sol itself, which LocationSky draws).
uniform float sun_radius = 0.0021;
uniform float sun_energy = 40.0;
// Angular size of one screen pixel (radians), set every frame by the battle from the camera's
// field of view. Stars are never drawn smaller than about a pixel (2026-12-09, user: stars
// flickered: the far layers were sub-pixel, so they blinked as the view moved); a widened star is
// dimmed by the same factor, so it keeps its total light.
uniform float px_angle = 0.0001;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

vec3 hash33(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453123);
}

vec3 star_layer(vec3 dir, float scale, float density, float size) {
	vec3 p = dir * scale;
	vec3 cell = floor(p);
	float h = hash13(cell);
	if (h > density) {
		return vec3(0.0);
	}
	vec3 off = hash33(cell + 17.0) * 0.6 + 0.2;
	vec3 star_dir = normalize(cell + off);
	float d = length(dir - star_dir);           // angular distance (radians)
	float r0 = size / scale;                    // the star's own angular radius
	float r = max(r0, px_angle * 0.9);          // never under about a pixel across
	float b = hash13(cell + 3.7);
	float temp = hash13(cell + 9.1);
	vec3 col = mix(vec3(1.0, 0.92, 0.85), vec3(0.88, 0.92, 1.0), temp);
	// A layer whose cells are only a few pixels across is too dense to resolve (and a widened star
	// would be clipped at its cell's edge): fade it out instead (wide cameras).
	float cell_px = (1.0 / scale) / max(px_angle, 1e-7);
	float layer_fade = smoothstep(1.5, 4.0, cell_px);
	return col * smoothstep(r, 0.0, d) * (r0 * r0) / (r * r) * (0.15 + b * b * 1.1) * layer_fade;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 s = star_layer(d, 220.0, 0.012, 0.06);
	s += star_layer(d, 700.0, 0.006, 0.09);
	s += star_layer(d, 2000.0, 0.004, 0.14);
	// faint galactic band for large-scale orientation
	float band = exp(-pow(dot(d, normalize(vec3(0.3, 1.0, 0.2))) * 3.5, 2.0));
	vec3 neb = vec3(0.4, 0.4, 0.42) * band * band_strength;
	vec3 col = s * tint + neb;
	if (LIGHT0_ENABLED && sun_radius > 0.0) {
		// A hard disc with a thin limb falloff, bright enough to bloom; LensFlares adds the rest.
		float ang = acos(clamp(dot(d, LIGHT0_DIRECTION), -1.0, 1.0));
		// Never under about a pixel, however far out.
		float wide = max(sun_radius, px_angle * 1.3);
		float disc = 1.0 - smoothstep(wide * 0.85, wide, ang);
		float halo = exp(-ang / (wide * 3.0)) * 0.15;
		col += LIGHT0_COLOR * (disc * sun_energy + halo * sun_energy * 0.1);
	}
	COLOR = col;
}
