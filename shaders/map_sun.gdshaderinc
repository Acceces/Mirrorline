// Sol's face, edge and corona (docs/map.md "Look", docs/sky.md), after solar telescope pictures in orange light:
// shared by the map's close-up (map_sol) and the sky at Sol (sky_sol). Needs map_noise, map_frame and a TIME_NOW first.
// Everything that marks its face belongs to a few active regions: two magnetic poles with spots at them, and bright
// threads along the field lines between the poles.
uniform float boiling = 0.12; // how fast everything on it moves

const int ACTIVE = 14; // active regions, all round Sol
const vec3 WARM = vec3(1.0, 0.45, 0.11);

// Boiling cells: 1 in the middle of one, 0 in the dark lane between two.
float boil(vec3 p, float t) {
	vec3 c = floor(p);
	float a = 9.0;
	float b = 9.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			for (int z = -1; z <= 1; z++) {
				vec3 g = c + vec3(float(x), float(y), float(z));
				vec3 h = hash3(g);
				vec3 way = g + 0.5 + 0.38 * sin(h * 6.283 + t * (0.6 + h.yzx)) - p;
				float d = dot(way, way);
				if (d < a) {
					b = a;
					a = d;
				} else if (d < b) {
					b = d;
				}
			}
		}
	}
	return smoothstep(0.0, 0.42, sqrt(b) - sqrt(a));
}

// One spot: x its penumbra, y its umbra, z the streaks running out through the penumbra.
vec3 one_spot(vec2 q, float size, float id) {
	float d = length(q);
	if (d > size * 1.5) {
		return vec3(0.0);
	}
	vec2 way = q / max(d, 1e-6);
	float ragged = 1.0 + 0.55 * (fbm(vec3(way * 1.7, id * 7.0), 4) - 0.47) + 0.20 * (noise(vec3(way * 11.0, id)) - 0.5);
	float r = d / (size * ragged);
	float streaks = noise(vec3(way * 19.0, id * 3.0 + r * 1.2)) * 0.55 + noise(vec3(way * 47.0, id * 5.0 + r * 2.5)) * 0.45;
	float dark = 1.0 - smoothstep(0.36, 0.50, r + (streaks - 0.5) * 0.13);
	return vec3(1.0 - smoothstep(0.80, 1.10, r + (streaks - 0.5) * 0.12), dark, streaks);
}

// The way field lines run between two poles at (-half_, 0) and (half_, 0): x tells the lines apart (0 to pi from far out to
// straight across), y runs along each.
vec2 field_line(vec2 q, float half_) {
	vec2 a = q - vec2(half_, 0.0);
	vec2 b = q + vec2(half_, 0.0);
	return vec2(atan(a.y * b.x - a.x * b.y, dot(a, b)), 0.5 * log((dot(b, b) + 1e-7) / (dot(a, a) + 1e-7)));
}

float thread(vec3 p) {
	float n = 1.0 - abs(2.0 * noise(p) - 1.0);
	return n * n * n;
}

// `p` in Sol's own frame, `mu` how squarely it is seen (1 the middle, 0 the edge), `grain` a pixel's size in radii.
vec3 star_ground(vec3 p, float mu, float grain) {
	float t = TIME_NOW * boiling;
	grain /= sqrt(max(mu, 0.04));
	// The grain: cells of several sizes, down to what a pixel can show.
	vec3 w = p + (vec3(noise(p * 19.0), noise(p * 19.0 + 40.0), noise(p * 19.0 + 80.0)) - 0.5) * 0.030;
	float light = 0.0;
	float f = 42.0;
	for (int i = 0; i < 3; i++) {
		float seen = 1.0 - smoothstep(0.16, 0.42, f * grain);
		if (seen <= 0.0) {
			break;
		}
		light += (boil(w * f + float(i) * 31.0, t) - 0.62) * seen * (i == 0 ? 0.20 : 0.30);
		f *= 3.5;
	}
	// Broad, faint unevenness: no patches.
	light += (fbm(p * 7.0 + seed, 4) - 0.47) * 0.20;
	// The network: brighter seams round cells much larger than the grain, stronger in some stretches.
	float busy = smoothstep(0.36, 0.66, fbm(p * 3.1 + seed + 15.0, 3)) * smoothstep(0.95, 0.55, abs(p.y));
	vec3 torn = w + (vec3(fbm(p * 30.0, 2), fbm(p * 30.0 + 9.0, 2), fbm(p * 30.0 + 18.0, 2)) - 0.40) * 0.085;
	float seams = thread(torn * 15.0 + seed) + 0.7 * thread(torn * 34.0 + seed);
	light += seams * (0.10 + 0.34 * busy);

	float glow = 0.0; // bright threads
	float pen = 0.0;
	float umbra = 0.0;
	float streaks = 0.0;
	for (int i = 0; i < ACTIVE; i++) {
		vec3 h = hash3(vec3(float(i), seed, 3.0));
		vec3 h2 = hash3(vec3(float(i), seed, 9.0));
		float lat = (i % 2 == 0 ? 1.0 : -1.0) * (0.13 + 0.34 * h.x);
		float lon = 6.283 * (float(i) + 0.8 * h.y) / float(ACTIVE);
		vec3 at_ = vec3(cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon));
		if (dot(p, at_) < 0.86) {
			continue;
		}
		vec3 east = normalize(cross(vec3(0.0, 1.0, 0.0), at_));
		vec3 north = cross(at_, east);
		float lean_ = (h2.x - 0.5) * 0.9;
		vec2 q = vec2(dot(p, east), dot(p, north));
		q = vec2(q.x * cos(lean_) + q.y * sin(lean_), q.y * cos(lean_) - q.x * sin(lean_));
		float size = 0.030 + 0.090 * h.z * h.z; // half way between its poles
		// Field lines, a little unruly.
		vec2 bent = q + (vec2(fbm(p * 22.0, 3), fbm(p * 22.0 + 50.0, 3)) - 0.44) * size * 0.75;
		vec2 line = field_line(bent, size);
		vec2 ring_ = vec2(cos(line.x), sin(line.x)); // goes round without a seam
		float lines = thread(vec3(ring_ * 7.0, line.y * 0.30 - t * 0.30 + float(i) * 9.0)) + 0.8 * thread(vec3(ring_ * 17.0, line.y * 0.45 + t * 0.45 + float(i) * 5.0)) + 0.6 * thread(vec3(ring_ * 41.0, line.y * 0.7 - t * 0.7 + float(i)));
		float near = exp(-dot(q, q) / (size * size * 4.6));
		glow += near * (0.03 + 0.46 * lines + 0.16 * lines * lines) * (0.55 + 0.45 * h2.y);
		// Now and then one flares: two ribbons light up between its poles, part and fade.
		float beat = t * 0.13 + h2.z * 7.0;
		if (hash(vec3(float(i), floor(beat), seed + 5.0)) > 0.62) {
			float age = fract(beat);
			float ribbon = (abs(bent.y) - size * (0.10 + 0.55 * age)) / (size * 0.13);
			glow += smoothstep(0.0, 0.03, age) * exp(-age * 5.0) * exp(-ribbon * ribbon) * exp(-pow(q.x / size, 2.0) * 1.1) * (0.6 + 1.2 * lines) * 2.6;
		}
		// Spots: one large at the leading pole, a broken-up pair at the other, pores between.
		for (int k = 0; k < 6; k++) {
			vec3 s = hash3(vec3(float(i), float(k), seed + 21.0));
			vec2 spot_at = k == 0 ? vec2(size, 0.0) : (k < 3 ? vec2(-size, 0.0) + (s.xy - 0.5) * size * 0.9 : (s.xy - 0.5) * size * vec2(2.4, 1.2));
			float big = size * (k == 0 ? 0.36 + 0.16 * s.z : (k < 3 ? 0.14 + 0.16 * s.z : 0.05 + 0.05 * s.z));
			vec3 one = one_spot(q - spot_at, big, float(i * 6 + k));
			if (one.x > pen) {
				streaks = one.z;
			}
			pen = max(pen, one.x);
			umbra = max(umbra, one.y);
		}
	}
	// Filaments: a few long dark ropes of cooler gas hanging over the face.
	vec4 rope = noise_slopes(p * 2.6 + seed * 1.7 + (vec3(noise(p * 9.0), noise(p * 9.0 + 20.0), noise(p * 9.0 + 40.0)) - 0.5) * 0.5);
	float off = abs(rope.x - 0.5) / max(length(rope.yzw) * 2.6, 0.4);
	float there = smoothstep(0.58, 0.78, noise(p * 3.4 + seed + 60.0));
	float strands = noise(p * 75.0 + rope.yzw * 3.0) * 0.65 + noise(p * 210.0) * 0.35;
	float filament = there * (1.0 - smoothstep(0.0, 0.010 + 0.034 * strands * strands, off)) * (0.5 + 0.8 * strands);

	// Small in the picture, it needs more contrast to show anything.
	light = 0.58 + light * mix(1.0, 1.9, smoothstep(0.0006, 0.002, grain));
	light = light < 0.7 ? light : 0.7 + 0.55 * (1.0 - exp((0.7 - light) / 0.55)); // no flat patches at the bright end
	light *= 1.0 - 0.72 * clamp(filament, 0.0, 1.0);
	vec3 c = mix(vec3(0.50, 0.095, 0.008), vec3(1.46, 0.54, 0.062), clamp(light, 0.0, 1.35));
	c += vec3(1.60, 0.92, 0.24) * glow * (1.0 - pen) * (0.75 + 0.5 * light);
	c = mix(c, vec3(0.62, 0.17, 0.022) * (0.35 + 1.25 * streaks), pen * 0.92);
	c = mix(c, vec3(0.035, 0.007, 0.002), umbra * 0.96);
	// Darker and redder towards the edge.
	return c * mix(vec3(0.34, 0.12, 0.05), vec3(1.0), pow(vec3(mu), vec3(0.62, 0.72, 0.85)));
}

// Past the edge: `side` the way out from Sol's middle, square to `axis` (the way to the eye), `k` the height over the
// edge in radii.
vec3 star_edge(vec3 side, vec3 axis, float k, float grain) {
	float t = TIME_NOW * boiling;
	// A thin fringe of flames, uneven all the way round.
	float high = 0.0035 + 0.010 * pow(fbm(side * 26.0 + seed + t * 0.35, 4) * 1.4, 2.0);
	float tongues = 0.45 + 0.9 * noise(side * 210.0 + k * 30.0 - t * 1.4);
	vec3 c = vec3(1.05, 0.25, 0.035) * exp(-k / max(high, grain)) * tongues;
	// Loops of gas along field lines standing on the edge. Each rises, its gas streaming along it, and sinks back or
	// breaks away; then another rises elsewhere.
	for (int i = 0; i < 9; i++) {
		vec3 own = hash3(vec3(float(i), seed, 61.0));
		float beat = t * 0.13 * (0.6 + 0.8 * own.x) + own.y * 9.0;
		float n = floor(beat);
		float age = beat - n;
		vec3 h = hash3(vec3(float(i), seed + n, 71.0));
		vec3 a = vec3(1.0) - 2.0 * hash3(vec3(float(i), seed + n, 77.0));
		a = normalize(a - axis * dot(a, axis));
		float x = atan(dot(side, cross(axis, a)), dot(side, a));
		float up = smoothstep(0.0, 0.55, age);
		bool away = h.y > 0.62;
		float size = (0.022 + 0.060 * h.x * h.x) * mix(0.5, 1.0, up);
		if (abs(x) > size * 6.0 || k > size * 9.0) {
			continue;
		}
		vec2 q = vec2(x, k);
		q += (vec2(fbm(vec3(q / size * 1.3 - vec2(0.0, t * 0.25), float(i)), 4), fbm(vec3(q / size * 1.3 + vec2(t * 0.2, 0.0), float(i) + 30.0), 4)) - 0.47) * size * smoothstep(0.0, size, k);
		vec2 line = field_line(q, size);
		line.x = abs(line.x);
		// Which line: how high it reaches, further and further out for one that breaks away.
		float mid = mix(2.3, 1.05 + 0.6 * h.y, up) - (away ? 0.62 * smoothstep(0.55, 1.0, age) : 0.0);
		float arch = exp(-pow((line.x - mid) / (0.42 * mix(1.0, 0.6, away ? smoothstep(0.55, 1.0, age) : 0.0)), 2.0));
		float lines = thread(vec3(line.x * 9.0, line.y * 0.6 - t * 0.9, float(i))) + 0.8 * thread(vec3(line.x * 23.0, line.y * 0.9 - t * 1.5, float(i) + 4.0));
		float gaps = smoothstep(0.30, 0.62, fbm(vec3(line.x * 2.0, line.y * 1.1 - t * 0.5, float(i) * 3.0), 4));
		c += vec3(1.15, 0.25, 0.035) * arch * (0.20 + 0.60 * lines) * mix(0.12, 1.0, gaps) * exp(-k / size * 0.16) * (0.6 + 0.6 * h.z) * smoothstep(0.0, 0.15, age) * smoothstep(1.0, 0.72, age);
	}
	return c;
}

// The corona: an even glow, a few long streamers, hardly any rays.
vec3 star_corona(vec3 side, vec3 axis, float k) {
	float sum = 0.20 * exp(-k * 9.0) + 0.085 * exp(-k * 2.6);
	for (int i = 0; i < 7; i++) {
		vec3 h = hash3(vec3(float(i), seed, 131.0));
		vec3 a = vec3(1.0) - 2.0 * hash3(vec3(float(i), seed, 137.0));
		a = normalize(a - axis * dot(a, axis));
		float x = atan(dot(side, cross(axis, a)), dot(side, a)) + 0.10 * sin(k * (1.0 + 2.0 * h.z) + h.y * 6.0 - TIME_NOW * boiling * 0.4);
		// Broad at its foot, drawn to a point further out.
		float wide = (0.10 + 0.22 * h.x) * (0.35 + 0.65 * exp(-k * 1.8));
		sum += 0.115 * exp(-x * x / (wide * wide)) * exp(-k * (1.3 + 1.2 * h.y));
	}
	sum *= 0.80 + 0.42 * fbm(side * 7.0 + seed + k * 0.35 - TIME_NOW * boiling * 0.25, 5);
	return WARM * sum;
}
