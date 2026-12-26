// City lights on the settled worlds other than Earth (docs/map.md "Look"), which has a real map of
// its own: made-up cities, towns and the lit lines between them. Needs map_noise first.
uniform float town_share = 0.0; // how settled the world is: 1 as Earth, 0 empty (SolarMap.town_lights)
uniform float town_seed = 0.0; // the same for a world in every run

// Lit places of one size, `f` cells to a radius: a share `chance` of the cells holds one, `size` cells wide.
float lit_places(vec3 p, float f, float chance, float size, float fray) {
	vec3 cell = floor(p * f);
	float sum = 0.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			for (int z = -1; z <= 1; z++) {
				vec3 g = cell + vec3(float(x), float(y), float(z));
				if (abs(length(g + 0.5) - f) > 1.03) {
					continue; // its place can't be on the ground, wherever in the cell it is
				}
				vec3 h = hash3(g + town_seed);
				float there = smoothstep(0.0, 0.25, 1.0 - h.x / max(chance, 1e-5));
				if (there <= 0.0) {
					continue;
				}
				vec3 at = g + 0.2 + 0.6 * hash3(g + town_seed + 41.0);
				float high = length(at);
				if (abs(high - f) > 0.5) {
					continue; // not on the ground
				}
				float s = size * (0.35 + 1.3 * h.y * h.y);
				float d = length(p * f - at / high * f) * fray / s;
				sum += there * (0.35 + 0.65 * h.z) * (exp(-d * d * 5.0) + 0.30 * exp(-d * 2.2));
			}
		}
	}
	return sum;
}

// `grain` as in map_world: from close by, small towns fill the land between the cities.
float town_lights(vec3 p, float grain) {
	if (town_share <= 0.0) {
		return 0.0;
	}
	// Whole stretches are settled and others empty, more of them empty the fewer people there are.
	float land = fbm(p * 2.1 + town_seed, 5);
	float settled = smoothstep(0.57 - 0.07 * town_share, 0.70 - 0.07 * town_share, land);
	float share = town_share * (0.06 + 0.94 * settled);
	float fray = 0.55 + 0.9 * fbm(p * 70.0 + town_seed, 3); // ragged edges
	float light = lit_places(p, 8.0, share * 0.34, 0.24, fray) * 0.8;
	light += lit_places(p, 24.0, share * 0.42, 0.26, fray) * 0.6;
	light += lit_places(p, 66.0, share * 0.46, 0.30, 1.0) * 0.38;
	if (grain < 0.0025) {
		light += lit_places(p, 150.0, town_share * (0.30 + 0.5 * settled) * 0.55, 0.30, 1.0) * 0.55;
		light += lit_places(p, 400.0, town_share * (0.30 + 0.5 * settled) * 0.45, 0.30, 1.0) * 0.40;
	}
	// Lines of light between them, where it is crowded.
	vec3 w = p * 7.0 + town_seed + (vec3(noise(p * 19.0), noise(p * 19.0 + 5.0), noise(p * 19.0 + 9.0)) - 0.5) * 0.7;
	float line = pow(1.0 - abs(2.0 * noise(w) - 1.0), 22.0) + pow(1.0 - abs(2.0 * noise(w * 2.1 + 3.0) - 1.0), 22.0) * 0.7;
	light += line * settled * town_share * town_share * 0.10;
	// Broken into single lights.
	return min(light * (0.25 + 1.5 * smoothstep(0.35, 0.75, noise(p * 230.0 + town_seed))), 1.3);
}

// Seen from close by, a town's light breaks up into districts, streets and single lamps: what to multiply it by.
float single_lights(vec3 p, float grain) {
	float k = 1.0;
	float f = 330.0;
	for (int i = 0; i < 4; i++) {
		float seen = 1.0 - smoothstep(0.20, 0.60, f * grain);
		if (seen <= 0.0) {
			break;
		}
		float n = noise(p * f + float(i) * 11.0 + 5.0);
		// Streets: where a second noise crosses its middle.
		float street = pow(1.0 - abs(2.0 * noise(p * f * 0.6 + 31.0) - 1.0), 9.0);
		k *= mix(1.0, n * n * n * n * 5.5 + street * 1.1, seen);
		f *= 2.6;
	}
	return min(k, 12.0);
}
