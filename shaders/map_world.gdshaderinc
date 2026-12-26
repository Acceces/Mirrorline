// A world's surface, air and rings, shared by the map's close-ups (map_region.gdshader) and the sky seen
// from a place (sky_world.gdshader), so both show the same world. Needs map_noise, map_shape, map_ground,
// map_earth and map_towns first.
uniform int kind = 0; // 0 rock, 1 Earth (map_earth), 2 cloud, 3 banded giant, 4 ice giant, 5 desert, 6 the Sun
uniform vec3 col_a : source_color = vec3(0.5);
uniform vec3 col_b : source_color = vec3(0.25);
uniform float air = 1.0;
uniform bool rings = false;
uniform float dusk = 0.02; // how high Sol may stand (sine) before the city lights are lost in the day
uniform float town_bright = 1.0;
uniform float weather = 0.0; // how far the clouds have moved on over the ground, radians; the map lets it run
uniform float sunlight = 1.0; // how strongly the Sun reaches this region (Earth 1)

// The colour of its air.
vec3 air_tint() {
	return mix(col_a, kind == 1 ? vec3(0.62, 0.68, 0.68) : (kind == 5 ? vec3(0.72, 0.62, 0.54) : vec3(0.55, 0.75, 0.85)), 0.55); // Earth's air is dustier, Mars's all dust
}

// The ground's roughness besides craters.
float rough_height(vec3 p) {
	if (kind == 0) {
		return fbm(p * 5.0 + seed, 8) * 0.045;
	}
	float ridge = 1.0 - abs(2.0 * fbm(p * 3.2 + seed, 7) - 1.0);
	return ridge * 0.035 + fbm(p * 14.0, 6) * 0.014;
}

// Its craters, and their slope along x, y and z.
vec4 crater_height(vec3 p) {
	if (kind == 0) {
		return crater_slopes(p * 2.6 + seed, 0.35) * vec4(0.030, vec3(0.030 * 2.6)) + crater_slopes(p * 7.0 + seed, 0.5) * vec4(0.013, vec3(0.013 * 7.0))
			+ crater_slopes(p * 19.0 + seed, 0.55) * vec4(0.0050, vec3(0.0050 * 19.0)) + crater_slopes(p * 47.0 + seed, 0.5) * vec4(0.0019, vec3(0.0019 * 47.0));
	}
	return crater_slopes(p * 6.0 + seed, 0.28) * vec4(0.012, vec3(0.012 * 6.0)) + crater_slopes(p * 17.0 + seed, 0.4) * vec4(0.0045, vec3(0.0045 * 17.0));
}

// Carried round the pole by `a` radians.
vec3 blown(vec3 p, float a) {
	return vec3(p.x * cos(a) - p.z * sin(a), p.y, p.x * sin(a) + p.z * cos(a));
}

float cloud(vec3 p) {
	vec3 q = blown(p, -weather) * vec3(2.2, 4.2, 2.2) + seed + 20.0;
	float t = weather * 1.6; // and they change shape
	q += (vec3(fbm(q + t, 4), fbm(q + 4.1 - t, 4), fbm(q + 8.3 + t, 4)) - 0.47) * 2.4;
	return smoothstep(0.47, 0.74, fbm(q * 1.2, 8));
}

vec3 albedo(vec3 p, float h, float lod) {
	if (real_ground && kind != 1) {
		return bare_ground(p, kind, lod);
	}
	if (kind == 1) {
		return earth_ground(p, textureLod(relief_map, ground_uv(p), lod).b, burn(p, 1.0), col_a, lod);
	} else if (kind == 2) {
		p = blown(p, -weather * 1.6);
		vec3 q = vec3(p.x, p.y * 2.6, p.z) * 1.7 + seed;
		float t = weather * 1.2;
		q += (vec3(fbm(q + t, 5), fbm(q + 3.0 - t, 5), fbm(q + 6.0 + t, 5)) - 0.47) * 2.2;
		return mix(col_b, col_a, smoothstep(0.25, 0.7, fbm(q, 8)));
	} else if (kind == 3) {
		// Bands sheared by turbulence, with finer streaks and the odd storm.
		float lat = p.y;
		// The winds: each band at its own speed, some against the others.
		p = blown(p, -weather - (noise(vec3(0.5, lat * 9.0 + seed, 7.5)) - 0.5) * 1.5 * sin(weather * 0.8));
		vec3 w = p * vec3(5.0, 15.0, 5.0) + seed;
		float warp = (fbm(w + fbm(w * 1.4, 5) * 2.0, 7) - 0.47);
		lat += warp * 0.045;
		float band = noise(vec3(0.5, lat * 15.0 + seed, 0.5)) * 0.6 + noise(vec3(3.5, lat * 41.0 + seed, 0.5)) * 0.4;
		vec3 c = mix(col_b * 0.75, col_a, smoothstep(0.28, 0.66, band));
		float streak = fbm(vec3(p.x * 6.0, lat * 85.0, p.z * 6.0) + seed, 6);
		c *= 0.72 + 0.56 * streak;
		return c;
	} else if (kind == 4) {
		p = blown(p, -weather);
		float lat = p.y + (fbm(p * vec3(2.0, 7.0, 2.0) + seed, 6) - 0.47) * 0.12;
		vec3 c = mix(col_b, col_a, 0.35 + 0.65 * noise(vec3(1.0, lat * 5.0 + seed, 0.0)));
		return c * (0.9 + 0.22 * fbm(vec3(p.x * 4.0, lat * 45.0, p.z * 4.0), 6));
	}
	float m = fbm(p * 2.3 + seed + 5.0, 8);
	vec3 c = mix(col_b, col_a, smoothstep(0.32, 0.62, m));
	c *= 0.62 + 0.76 * fbm(p * 21.0 + seed, 6);
	// Bright veins and fresh ground.
	float v = 1.0 - abs(2.0 * fbm(p * 5.5 + seed + 9.0, 7) - 0.95);
	return c * (1.0 + 0.55 * smoothstep(0.90, 1.0, v)) + clamp(h, 0.0, 0.03) * 1.6;
}

// Dust still blowing off the dead land, in long streaks downwind of the burn.
float dust_haze(vec3 p) {
	float d = abs(asin(clamp(p.y, -1.0, 1.0)) - 0.56);
	if (d > 0.55 || atan(p.x, p.z) < -1.2) {
		return 0.0;
	}
	vec3 q = blown(p, -weather * 0.8) * vec3(2.4, 7.0, 2.4) + 71.6;
	q += (vec3(fbm(q, 4), fbm(q + 5.0, 4), fbm(q + 9.0, 4)) - 0.47) * 1.6;
	return smoothstep(0.36, 0.66, fbm(q, 7)) * smoothstep(0.55, 0.05, d) * smoothstep(-1.2, 0.1, atan(p.x, p.z));
}

// Smog in Earth's lower air, 0 to 1: smeared along the winds, thickest round the cities, with
// a thin veil over land and less over open sea.
float smog(vec3 p) {
	vec3 q = blown(p, -weather * 0.5) * vec3(1.6, 4.4, 1.6) + seed + 55.0;
	q += (vec3(fbm(q, 4), fbm(q + 5.3, 4), fbm(q + 9.7, 4)) - 0.46) * 1.7;
	float drift = smoothstep(0.34, 0.68, fbm(q, 6));
	// The city lights blurred over hundreds of kilometres, pushed about by the same winds.
	vec3 w = normalize(p + (q - floor(q) - 0.5) * 0.05);
	float towns = textureLod(earth_lights_map, ground_uv(w), 5.0).r + textureLod(earth_lights_map, ground_uv(w), 6.0).r;
	return clamp(drift * (0.30 + 0.22 * textureLod(relief_map, ground_uv(w), 6.0).b) + smoothstep(0.01, 0.22, towns) * (0.45 + 0.55 * drift), 0.0, 1.0);
}

// What lights are left on the night side: some of today's cities, none in the dead land.
float lights(vec3 p, float dead, float lod) {
	float left = 0.12 + 0.88 * smoothstep(0.50, 0.62, fbm(p * 16.0 + 60.0, 4));
	return textureLod(earth_lights_map, ground_uv(p), lod).r * left * (1.0 - smoothstep(0.05, 0.4, dead));
}

// Ring brightness and cover at `r` planet radii.
vec2 ring(float r) {
	float on = smoothstep(1.24, 1.27, r) * smoothstep(2.27, 2.24, r) * (1.0 - smoothstep(1.94, 1.95, r) * smoothstep(2.03, 2.02, r));
	float fine = 0.55 + 0.45 * noise(vec3(r * 60.0, 1.0, 2.0)) * (0.6 + 0.8 * noise(vec3(r * 210.0, 4.0, 2.0)));
	float cover = on * fine * mix(0.35, 0.95, smoothstep(1.45, 1.6, r)) * mix(1.0, 0.7, step(1.98, r));
	return vec2(fine, cover);
}

// Clouds of a world that is all clouds, from close by: `p` carried round in eddies, big ones carrying smaller ones,
// which curls the edges of its bands. `swirl`: threads and billows drawn out by them, about -1 to 1.
vec3 eddies(vec3 p, float strong, float grain, out float swirl) {
	const vec3 FLAT = vec3(1.0, 1.9, 1.0); // wider than high
	vec3 q = p;
	float f = 9.0;
	float shear = 0.0;
	for (int i = 0; i < 5; i++) {
		float seen = 1.0 - smoothstep(0.15, 0.45, f * 1.9 * grain);
		if (seen <= 0.0) {
			break;
		}
		vec4 n = noise_slopes(q * FLAT * f + seed + float(i) * 9.7);
		// Across its slope: round and round, never in or out.
		q += cross(p, n.yzw) * (0.34 * strong * seen / f);
		shear += (n.x * 2.0 - 1.0) * seen * 0.32;
		f *= 2.6;
	}
	vec4 billow = fine_detail(q * FLAT + seed, 34.0, 0.80, grain * 2.6);
	float thread = 1.0 - abs(2.0 * noise(q * vec3(1.0, 3.2, 1.0) * 42.0 + seed) - 1.0);
	swirl = shear + billow.x * 0.42 + (thread * thread - 0.33) * 0.7;
	return normalize(q);
}

// The ground at `p` (its own frame) with its air, lit by the Sun: `n` the way up there, `ball` the same
// spot on a round world, `at_ground` its place from the middle in radii, `v` towards the eye, `l`
// towards the Sun, all four in the picture's frame, which `tilt` turns the world's own into. `grain`: the size of a
// pixel on the ground, radii; with one finer than the map's (it gives 1) the ground gets detail down to that.
vec3 lit_ground(vec3 p, vec3 n, vec3 ball, vec3 at_ground, vec3 v, vec3 l, mat3 tilt, float lod, float grain) {
	vec3 ay = normalize(axis_n);
	vec3 tint = air_tint();
	float facing = dot(n, v);
	vec3 nn = n;
	float ht = 0.0;
	bool near = grain < 0.0025;
	bool dark = near && dot(n, l) < -0.05; // no light, so no shape to work out
	if (real_ground) {
		// The ground's real slope, steepened to show from orbit; on Earth with fine roughness on land.
		vec2 slope = ground_slope(p, lod);
		vec3 east = normalize(cross(ay, n));
		vec3 north = cross(n, east);
		if (kind == 1) {
			slope += (vec2(fbm(p * 60.0, 4), fbm(p * 60.0 + 9.0, 4)) - 0.47) * 0.35 * textureLod(relief_map, ground_uv(p), lod).b;
		}
		nn = normalize(n - (east * slope.x + north * slope.y) * 1.3);
	} else if (!dark && (kind == 0 || kind == 5)) {
		vec4 pits = crater_height(p);
		float plain_ht = rough_height(p);
		ht = pits.x + plain_ht;
		float e = 0.0016;
		vec3 tx = normalize(cross(vec3(0.0, 1.0, 0.0), ball));
		vec3 ty = cross(ball, tx);
		float hx = (rough_height(normalize((ball + tx * e) * tilt)) - plain_ht) / e + dot(pits.yzw, tx * tilt);
		float hy = (rough_height(normalize((ball + ty * e) * tilt)) - plain_ht) / e + dot(pits.yzw, ty * tilt);
		nn = normalize(n - (tx * hx + ty * hy) * (kind == 0 ? 1.5 : 0.85));
	}
	vec4 more = vec4(0.0);
	if (near && !dark && (kind == 0 || kind == 5 || kind == 1)) {
		// Rough ground and small craters, as slopes and as patches of lighter and darker soil.
		more = fine_detail(p + seed, real_ground ? 150.0 : 420.0, 0.88, grain);
		vec4 slopes = more * vec4(1.0, vec3(kind == 1 ? 0.13 : 0.10));
		if (kind != 1) {
			vec4 pits = fine_craters(p + seed, real_ground ? 70.0 : 125.0, kind == 0 ? 0.5 : 0.16, grain);
			slopes.yzw += pits.yzw * (kind == 0 ? 0.17 : 0.08);
			more.x += pits.x * 1.1;
		}
		vec3 up = tilt * slopes.yzw;
		nn = normalize(nn - (up - n * dot(up, n)));
	}
	float swirl = 0.0;
	vec3 flow = near && (kind == 2 || kind == 3 || kind == 4) ? eddies(p, kind == 3 ? 1.0 : 0.6, grain, swirl) : p;
	vec3 c = albedo(flow, ht, lod);
	if (near) {
		if (kind == 2 || kind == 3 || kind == 4) {
			c *= clamp(1.0 + swirl * (kind == 3 ? 0.30 : 0.13), 0.3, 1.8);
		} else {
			c *= clamp(1.0 + more.x * (kind == 1 ? 0.16 : 0.13), 0.3, 1.8);
		}
	}
	float day = dot(n, l);
	vec3 glow = vec3(0.0);
	float light = clamp(dot(nn, l), 0.0, 1.0) * smoothstep(-0.05, 0.12, day);
	if (kind == 1) {
		// Clouds, and the shadows they throw.
		vec3 b = burn(p, 1.0);
		float land = textureLod(relief_map, ground_uv(p), lod).b;
		float dry = 1.0 - 0.85 * b.z; // little rain over the dead land
		float sh = light > 0.0 ? cloud(normalize((n + l * 0.012) * tilt)) * dry : 0.0;
		float cl = cloud(p) * dry;
		vec4 puff = vec4(0.0);
		if (near) {
			// Ragged edges and billows, lit from their side.
			vec4 bend = fine_detail(p, 40.0, 0.7, grain);
			puff = fine_detail(p * vec3(1.0, 1.7, 1.0) + bend.yzw * 0.004, 90.0, 0.85, grain * 1.7);
			cl = clamp(cl + (puff.x * 0.20 + bend.x * 0.10) * smoothstep(0.0, 0.25, cl) * (1.3 - cl), 0.0, 1.0);
		}
		light *= 1.0 - 0.55 * sh * (1.0 - cl);
		c = mix(c, vec3(0.62, 0.65, 0.66) * (near ? 1.25 * clamp(1.0 + puff.x * 0.20, 0.3, 1.5) : 1.0), cl * 0.92);
		if (near) {
			vec3 up = tilt * puff.yzw * 0.10;
			light = mix(light, clamp(dot(normalize(n - (up - n * dot(up, n))), l), 0.0, 1.0) * smoothstep(-0.05, 0.12, day), cl);
		}
		c = mix(c, vec3(0.27, 0.205, 0.145), dust_haze(p) * 0.55);
		vec3 hv = normalize(l + v);
		float sea = 1.0 - land;
		c += vec3(0.5, 0.6, 0.65) * pow(max(dot(n, hv), 0.0), 60.0) * sea * (1.0 - cl) * 0.6;
		glow = day > dusk ? vec3(0.0) : vec3(1.0, 0.62, 0.28) * lights(p, b.z, lod) * town_bright * single_lights(p, grain) * smoothstep(dusk, dusk - 0.14, day) * (1.0 - cl * (near ? 0.8 : 1.0)); // from close by they shine through
		glow += burn_glow(p, b, land) * (1.0 - 0.8 * cl) * mix(1.0, 0.25, smoothstep(-0.05, 0.25, day));
	}
	else if (town_share > 0.0 && day < dusk) {
		glow = vec3(1.0, 0.62, 0.28) * (town_lights(p, grain) + mine_lights(p) * 0.8) * town_bright * single_lights(p, grain) * smoothstep(dusk, dusk - 0.14, day);
	}
	if (rings) {
		float k = -dot(at_ground, axis_n) / dot(l, axis_n);
		if (k > 0.0) {
			light *= 1.0 - ring(length(at_ground + l * k)).y;
		}
	}
	glow *= near ? smoothstep(0.03, 0.16, facing) : 1.0; // at the very edge single towns only sparkle
	vec3 surf = c * (light * sunlight * vec3(0.84, 0.82, 0.78)) + glow;
	// No fill light: what the Sun doesn't reach is black (2026-12-24, user).
	// Air over the ground: thicker towards the edge, only where the Sun reaches it.
	float limb = pow(clamp(1.0 - facing, 0.0, 1.0), 3.4);
	float reach = smoothstep(-0.12, 0.65, day);
	if (kind == 1) {
		// Thicker the more air the line of sight crosses, so the edge fades into it.
		float thick = smog(p);
		float haze = 1.0 - exp(-(0.06 + 0.56 * thick) / max(facing, 0.34));
		float fog_light = smoothstep(-0.10, 0.75, day) * sunlight;
		surf = mix(surf, mix(vec3(0.33, 0.32, 0.27), vec3(0.33, 0.255, 0.150), thick) * fog_light, haze * smoothstep(-0.16, 0.10, day) * (near ? 0.55 : 1.0));
	}
	surf += tint * sunlight * reach * (limb * air * 0.85 + 0.018 * air) * (1.0 - 0.5 * limb);
	return surf;
}
