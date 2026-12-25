shader_type canvas_item;
// A region's backdrop (MapView, docs/map.md "Look"): its planet in the middle of
// its orbits, lit hard from one side, with relief, clouds or bands, a glowing edge of air and
// Saturn's rings, over faint dust in the orbital plane. Rendered once per region
// and window size into a texture, so the surface can carry real detail. Linear HDR out.
#include "res://shaders/map_noise.gdshaderinc"
#include "res://shaders/map_shape.gdshaderinc"
#include "res://shaders/map_ground.gdshaderinc"
#include "res://shaders/map_earth.gdshaderinc"
#include "res://shaders/map_towns.gdshaderinc"

uniform int kind = 0; // 0 rock, 1 Earth (map_earth), 2 cloud, 3 banded giant, 4 ice giant, 5 desert, 6 the Sun
uniform vec3 col_a : source_color = vec3(0.5);
uniform vec3 col_b : source_color = vec3(0.25);
uniform float seed = 0.0;
uniform float air = 1.0;
uniform vec2 center = vec2(0.0, -1.3); // in half screen heights from the middle, y up
uniform float radius = 1.7;
uniform float aspect = 1.78;
uniform vec2 pixel = vec2(0.0004, 0.0007); // one pixel in UV
uniform vec3 sun = vec3(0.6, 0.65, 0.25);
uniform vec3 axis_n = vec3(0.0, 0.64, 0.77); // the body's axis, likewise: its bands and rings
uniform bool rings = false;
uniform float turn = 0.0; // how far the body has turned about its axis, radians eastwards
uniform bool draft = false; // one sample a pixel, for pictures redrawn every frame while the clock runs
uniform float sunlight = 1.0; // how strongly the Sun reaches this region (Earth 1)

uniform vec3 plane_n = vec3(0.0, 0.64, 0.77); // the orbital plane's normal, seen from the camera

// The body's own frame seen from the camera: poles on its axis, turned by `turn`.
mat3 body_frame() {
	vec3 ay = normalize(axis_n);
	vec3 ax = normalize(cross(ay, vec3(0.0, 0.0, 1.0)));
	vec3 az = cross(ax, ay);
	return mat3(ax * cos(turn) - az * sin(turn), ay, ax * sin(turn) + az * cos(turn));
}

float map_lod() {
	return ground_lod(pixel.y / radius * (draft ? 2.0 : 1.0));
}

float height(vec3 p) {
	if (kind == 0) {
		return craters(p * 2.6 + seed, 0.35) * 0.030 + craters(p * 7.0 + seed, 0.5) * 0.013 + craters(p * 19.0 + seed, 0.55) * 0.0050
			+ craters(p * 47.0 + seed, 0.5) * 0.0019 + fbm(p * 5.0 + seed, 8) * 0.045;
	} else if (kind == 5) {
		float ridge = 1.0 - abs(2.0 * fbm(p * 3.2 + seed, 7) - 1.0);
		return craters(p * 6.0 + seed, 0.28) * 0.012 + craters(p * 17.0 + seed, 0.4) * 0.0045 + ridge * 0.035 + fbm(p * 14.0, 6) * 0.014;
	}
	return 0.0;
}

float cloud(vec3 p) {
	vec3 q = p * vec3(2.2, 4.2, 2.2) + seed + 20.0;
	q += (vec3(fbm(q, 4), fbm(q + 4.1, 4), fbm(q + 8.3, 4)) - 0.47) * 2.4;
	return smoothstep(0.47, 0.74, fbm(q * 1.2, 8));
}

vec3 albedo(vec3 p, float h) {
	if (real_ground && kind != 1) {
		return bare_ground(p, kind, map_lod());
	}
	if (kind == 1) {
		float lod = map_lod();
		return earth_ground(p, textureLod(relief_map, ground_uv(p), lod).b, burn(p, 1.0), col_a, lod);
	} else if (kind == 2) {
		vec3 q = vec3(p.x, p.y * 2.6, p.z) * 1.7 + seed;
		q += (vec3(fbm(q, 5), fbm(q + 3.0, 5), fbm(q + 6.0, 5)) - 0.47) * 2.2;
		return mix(col_b, col_a, smoothstep(0.25, 0.7, fbm(q, 8)));
	} else if (kind == 3) {
		// Bands sheared by turbulence, with finer streaks and the odd storm.
		float lat = p.y;
		vec3 w = p * vec3(5.0, 15.0, 5.0) + seed;
		float warp = (fbm(w + fbm(w * 1.4, 5) * 2.0, 7) - 0.47);
		lat += warp * 0.045;
		float band = noise(vec3(0.5, lat * 15.0 + seed, 0.5)) * 0.6 + noise(vec3(3.5, lat * 41.0 + seed, 0.5)) * 0.4;
		vec3 c = mix(col_b * 0.75, col_a, smoothstep(0.28, 0.66, band));
		float streak = fbm(vec3(p.x * 6.0, lat * 85.0, p.z * 6.0) + seed, 6);
		c *= 0.72 + 0.56 * streak;
		return c;
	} else if (kind == 4) {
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
	vec3 q = p * vec3(2.4, 7.0, 2.4) + 71.6;
	q += (vec3(fbm(q, 4), fbm(q + 5.0, 4), fbm(q + 9.0, 4)) - 0.47) * 1.6;
	float d = abs(asin(clamp(p.y, -1.0, 1.0)) - 0.56);
	return smoothstep(0.36, 0.66, fbm(q, 7)) * smoothstep(0.55, 0.05, d) * smoothstep(-1.2, 0.1, atan(p.x, p.z));
}

// Smog in Earth's lower air, 0 to 1: smeared along the winds, thickest round the cities, with
// a thin veil over land and less over open sea.
float smog(vec3 p) {
	vec3 q = p * vec3(1.6, 4.4, 1.6) + seed + 55.0;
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

// The Sun itself: boiling granules, spots, a darker limb, and the corona streaming into warm dust.
vec3 star(vec2 at, vec2 q, float r) {
	vec3 warm = vec3(1.0, 0.56, 0.26);
	vec2 dir = q / max(r, 0.001);
	float k = max(r - 1.0, 0.0);
	float rays = fbm(vec3(dir * 3.2, seed + k * 0.5), 6);
	float fine = fbm(vec3(dir * 11.0, seed + 5.0 + k * 0.9), 5);
	vec3 col = vec3(0.0016, 0.0026, 0.0040);
	col += warm * (0.55 * exp(-k * 9.0) + 0.42 * exp(-k * 2.6) * pow(rays * 1.5, 2.2) * (0.6 + 0.8 * fine) + 0.055 * exp(-k * 0.85));
	vec2 pl = vec2(q.x, q.y / plane_n.z) * radius;
	col += warm * 0.05 * exp(-length(pl) * 1.5) * (0.3 + 1.2 * fbm(vec3(pl * 2.4, seed), 6));
	if (r < 1.0) {
		float zs = sqrt(1.0 - r * r);
		vec3 p = vec3(q, zs) * body_frame();
		vec3 w = p * 5.0 + seed;
		w += (vec3(fbm(w, 5), fbm(w + 3.3, 5), fbm(w + 6.6, 5)) - 0.47) * 1.6;
		float big = fbm(w, 7);
		float cells = 1.0 - abs(2.0 * fbm(p * 26.0 + w * 0.6, 5) - 0.95);
		float heat = smoothstep(0.28, 0.68, big) * 0.6 + cells * 0.45;
		// Spots, in a belt either side of the equator.
		float lat = abs(p.y);
		float spot = smoothstep(0.665, 0.72, fbm(p * 6.5 + seed + 30.0, 5)) * smoothstep(0.65, 0.35, lat);
		vec3 c = mix(vec3(0.62, 0.105, 0.012), vec3(1.25, 0.50, 0.13), clamp(heat * heat * 1.25, 0.0, 1.0));
		c = mix(c, vec3(1.9, 1.20, 0.58), smoothstep(0.80, 1.08, heat));
		c *= mix(1.0, 0.12, spot) * mix(0.34, 1.0, pow(zs, 0.6));
		col = c * 0.92 + warm * 0.55 * pow(1.0 - zs, 5.0);
	}
	return col;
}

vec3 shade(vec2 at) {
	vec2 q = (at - center) / radius;
	float r = length(q);
	if (kind != 6 && axes.y < 1.0 && lumps <= 0.0) {
		// A flattened world's outline: measured as if it were a ball.
		vec2 up = normalize(axis_n.xy + vec2(0.0, 1e-5));
		float tall = sqrt(axes.y * axes.y * (1.0 - axis_n.z * axis_n.z) + axis_n.z * axis_n.z);
		r = length(vec2(dot(q, vec2(up.y, -up.x)), dot(q, up) / tall) / axes.x);
	}
	if (kind == 6) {
		return star(at, q, r);
	}
	vec3 l = normalize(sun);
	vec3 tint = mix(col_a, kind == 1 ? vec3(0.62, 0.68, 0.68) : (kind == 5 ? vec3(0.72, 0.62, 0.54) : vec3(0.55, 0.75, 0.85)), 0.55); // Earth's air is dustier, Mars's all dust

	// Space: deep blue-green, a little light from the Sun's side, sparse stars.
	vec2 pl = vec2(q.x, q.y / plane_n.z) * radius; // where the orbital plane is under this pixel
	vec3 col = vec3(0.0012, 0.0028, 0.0050) + vec3(0.0045, 0.0075, 0.0085) * sunlight * exp(-length(at - l.xy * 2.0) * 1.1);
	// Dust in the orbital plane: faint bands and drifts, brighter on the lit side.
	float pr = length(pl);
	float dust = (0.35 + 0.65 * noise(vec3(pr * 13.0, seed, 1.0))) * (0.3 + 1.1 * fbm(vec3(pl * 2.6, seed), 6));
	float side = 0.5 + 0.5 * dot(normalize(pl + 0.0001), normalize(l.xy));
	col += mix(tint, vec3(0.30, 0.50, 0.62), 0.55) * dust * (0.010 + 0.034 * side) * sunlight * smoothstep(radius * 0.9, radius * 1.5 + 0.35, pr) * exp(-pr * 1.7) * 1.8;
	col += vec3(0.010, 0.024, 0.036) * pow(fbm(vec3(at * 1.1, seed + 4.0), 7), 3.5) * 0.9;
	vec2 cell = floor(at * 46.0);
	vec3 h = hash3(vec3(cell, seed + 2.0));
	if (h.x > 0.965) {
		float sd = length(at * 46.0 - cell - 0.2 - 0.6 * h.yz);
		col += vec3(0.75, 0.88, 1.0) * smoothstep(0.055, 0.0, sd) * (0.05 + 0.7 * pow(h.y, 6.0));
	}

	// The air glowing past the edge on the lit side.
	float edge_lit = smoothstep(-0.25, 0.75, dot(vec3(q / max(r, 0.001), 0.0), l));
	{
		float k = max(r - 1.0, 0.0) * 0.24; // the glow keeps its proportion to the planet
		col += mix(tint, vec3(0.45, 0.70, 0.78), 0.4) * edge_lit * edge_lit * air * sunlight * (0.55 * exp(-k * 60.0) + 0.12 * exp(-k * 16.0) + 0.022 * exp(-k * 4.5));
	}

	bool plain = lumps <= 0.0 && axes == vec3(1.0);
	mat3 tilt = body_frame();
	vec3 u = vec3(0.0);
	float zs = -9.0; // how near the ground is here
	bool hit = r < 1.0;
	if (plain) {
		zs = hit ? sqrt(1.0 - r * r) : -9.0;
	} else {
		float t;
		hit = meets(vec3(q, 0.0) * tilt, vec3(0.0, 0.0, -1.0) * tilt, t, u);
		zs = hit ? -t : -9.0;
	}
	if (hit) {
		vec3 at_ground = vec3(q, zs);
		vec3 n = plain ? at_ground : tilt * shape_normal(u);
		// Poles near the orbits' axis, leaning a little (exactly on it with rings).
		vec3 ay = normalize(axis_n);
		vec3 p = plain ? normalize(n * tilt) : u;
		vec3 ball = tilt * p; // the same spot on a round world
		vec3 nn = n;
		float ht = 0.0;
		if (real_ground) {
			// The ground's real slope, steepened to show from orbit; on Earth with fine roughness on land.
			vec2 slope = ground_slope(p, map_lod());
			vec3 east = normalize(cross(ay, n));
			vec3 north = cross(n, east);
			if (kind == 1) {
				slope += (vec2(fbm(p * 60.0, 4), fbm(p * 60.0 + 9.0, 4)) - 0.47) * 0.35 * textureLod(relief_map, ground_uv(p), map_lod()).b;
			}
			nn = normalize(n - (east * slope.x + north * slope.y) * 1.3);
		} else if (kind == 0 || kind == 5) {
			ht = height(p);
			float e = 0.0016;
			vec3 tx = normalize(cross(vec3(0.0, 1.0, 0.0), ball));
			vec3 ty = cross(ball, tx);
			float hx = height(normalize((ball + tx * e) * tilt));
			float hy = height(normalize((ball + ty * e) * tilt));
			nn = normalize(n - (tx * (hx - ht) + ty * (hy - ht)) / e * (kind == 0 ? 1.5 : 0.85));
		}
		vec3 c = albedo(p, ht);
		float day = dot(n, l);
		vec3 glow = vec3(0.0);
		float light = clamp(dot(nn, l), 0.0, 1.0) * smoothstep(-0.05, 0.12, day);
		if (kind == 1) {
			// Clouds, and the shadows they throw.
			vec3 b = burn(p, 1.0);
			float lod = map_lod();
			float land = textureLod(relief_map, ground_uv(p), lod).b;
			float dry = 1.0 - 0.85 * b.z; // little rain over the dead land
			float sh = cloud(normalize((n + l * 0.012) * tilt)) * dry;
			float cl = cloud(p) * dry;
			light *= 1.0 - 0.55 * sh * (1.0 - cl);
			c = mix(c, vec3(0.62, 0.65, 0.66), cl * 0.92);
			c = mix(c, vec3(0.27, 0.205, 0.145), dust_haze(p) * 0.55);
			vec3 hv = normalize(l + vec3(0.0, 0.0, 1.0));
			float sea = 1.0 - land;
			c += vec3(0.5, 0.6, 0.65) * pow(max(dot(n, hv), 0.0), 60.0) * sea * (1.0 - cl) * 0.6;
			glow = vec3(1.0, 0.62, 0.28) * lights(p, b.z, lod) * smoothstep(0.02, -0.12, day) * (1.0 - cl);
			glow += burn_glow(p, b, land) * (1.0 - 0.8 * cl) * mix(1.0, 0.25, smoothstep(-0.05, 0.25, day));
		}
		else if (town_share > 0.0 && day < 0.02) {
			glow = vec3(1.0, 0.62, 0.28) * (town_lights(p) + mine_lights(p) * 0.8) * smoothstep(0.02, -0.12, day);
		}
		if (rings) {
			float k = -dot(at_ground, axis_n) / dot(l, axis_n);
			if (k > 0.0) {
				light *= 1.0 - ring(length(at_ground + l * k)).y;
			}
		}
		vec3 surf = c * (light * sunlight * vec3(0.84, 0.82, 0.78)) + glow;
		// No fill light: what the Sun doesn't reach is black (2026-12-24, user).
		// Air over the ground: thicker towards the edge, only where the Sun reaches it.
		float limb = pow(clamp(1.0 - n.z, 0.0, 1.0), 3.4);
		float reach = smoothstep(-0.12, 0.65, day);
		if (kind == 1) {
			// Thicker the more air the line of sight crosses, so the edge fades into it.
			float thick = smog(p);
			float haze = 1.0 - exp(-(0.06 + 0.56 * thick) / max(zs, 0.34));
			float fog_light = smoothstep(-0.10, 0.75, day) * sunlight;
			surf = mix(surf, mix(vec3(0.33, 0.32, 0.27), vec3(0.33, 0.255, 0.150), thick) * fog_light, haze * smoothstep(-0.16, 0.10, day));
		}
		surf += tint * sunlight * reach * (limb * air * 0.85 + 0.018 * air) * (1.0 - 0.5 * limb);
		float aa = 1.0;
		col = mix(col, surf, aa);
	}
	if (rings) {
		float z = -(axis_n.x * q.x + axis_n.y * q.y) / axis_n.z;
		vec3 rp = vec3(q, z);
		float rr = length(rp);
		vec2 g = ring(rr);
		if (rr > 1.22 && rr < 2.28 && z > zs) {
			float along = dot(rp, l);
			float off = length(rp - l * along);
			float shade = along < 0.0 ? smoothstep(0.97, 1.01, off) : 1.0;
			col *= mix(1.0, shade, smoothstep(1.22, 1.27, rr) * smoothstep(2.28, 2.25, rr)); // the planet's shadow, gaps and all
			vec3 rc = mix(col_b, col_a, g.x) * 0.95 * shade * sunlight;
			col = mix(col, rc, g.y * 0.92);
		}
	}
	return col;
}

void fragment() {
	// Four samples a pixel: relief and edges this fine would crawl otherwise.
	vec3 sum = vec3(0.0);
	int n = draft ? 1 : 4;
	for (int i = 0; i < n; i++) {
		vec2 uv = UV + (draft ? vec2(0.0) : (vec2(float(i & 1), float(i >> 1)) - 0.5) * 0.5 * pixel);
		sum += shade(vec2((uv.x * 2.0 - 1.0) * aspect, 1.0 - uv.y * 2.0));
	}
	COLOR = vec4(sum / float(n), 1.0);
}
