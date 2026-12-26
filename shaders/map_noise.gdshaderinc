// Noise shared by the map's shaders (docs/map.md "Look").
// Integer hashes: exact, so neighbouring cells always agree on their shared corners (a float hash
// left hairline seams in the terrain).
uvec3 mix3(vec3 p) {
	uvec3 v = uvec3(ivec3(floor(p)) + 100000) * 1664525u + 1013904223u;
	v.x += v.y * v.z;
	v.y += v.z * v.x;
	v.z += v.x * v.y;
	v ^= v >> 16u;
	v.x += v.y * v.z;
	v.y += v.z * v.x;
	v.z += v.x * v.y;
	return v;
}

float hash(vec3 p) {
	return float(mix3(p).x >> 8u) / 16777216.0;
}

vec3 hash3(vec3 p) {
	return vec3(mix3(p) >> 8u) / 16777216.0;
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p, int oct) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < oct; i++) {
		v += a * noise(p);
		p = vec3(0.8 * p.y + 0.6 * p.z, -0.8 * p.x + 0.36 * p.y - 0.48 * p.z, -0.6 * p.x - 0.48 * p.y + 0.64 * p.z) * 2.03 + 7.1;
		a *= 0.5;
	}
	return v;
}

// Height of one size of impact craters: bowl, raised rim, fading apron. With its slope along x, y and z.
vec4 crater_slopes(vec3 p, float density) {
	vec3 c = floor(p);
	vec4 h = vec4(0.0);
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			for (int z = -1; z <= 1; z++) {
				vec3 g = c + vec3(float(x), float(y), float(z));
				// The middles lie within 0.4 of a cell's, and no crater reaches further than 0.952.
				vec3 off = max(abs(p - g - 0.5) - 0.4, 0.0);
				float least = dot(off, off);
				if (least > 0.907) {
					continue;
				}
				vec3 r = hash3(g);
				float size = 0.18 + 0.38 * r.y * r.y;
				if (r.x > density || least > size * size * 2.89) {
					continue;
				}
				vec3 way = p - g - 0.5 - (hash3(g + 90.0) - 0.5) * 0.8;
				float far = max(length(way), 1e-5);
				float d = far / size;
				float k = clamp(d / 0.85, 0.0, 1.0);
				float bowl = (k * k * (3.0 - 2.0 * k) - 1.0) * step(d, 1.0) * 0.8;
				float bowl_up = 6.0 * k * (1.0 - k) / 0.85 * 0.8;
				float e = (d - 0.95) * 5.5;
				float rim = exp(-e * e) * 0.55;
				float rim_up = rim * -2.0 * e * 5.5;
				float a = clamp((1.7 - d) / 0.7, 0.0, 1.0);
				float apron = a * a * (3.0 - 2.0 * a);
				float apron_up = -6.0 * a * (1.0 - a) / 0.7;
				h.x += (bowl + rim) * size * apron;
				h.yzw += way / far * ((bowl_up + rim_up) * apron + (bowl + rim) * apron_up);
			}
		}
	}
	return h;
}

float craters(vec3 p, float density) {
	return crater_slopes(p, density).x;
}

// noise() with its slope along x, y and z.
vec4 noise_slopes(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	vec3 du = 30.0 * f * f * (f - 1.0) * (f - 1.0);
	float a = hash(i);
	float b = hash(i + vec3(1, 0, 0));
	float c = hash(i + vec3(0, 1, 0));
	float d = hash(i + vec3(1, 1, 0));
	float e = hash(i + vec3(0, 0, 1));
	float g = hash(i + vec3(1, 0, 1));
	float h = hash(i + vec3(0, 1, 1));
	float k = hash(i + vec3(1, 1, 1));
	float xy = a - b - c + d;
	float yz = a - c - e + h;
	float zx = a - b - e + g;
	float xyz = -a + b + c - d + e - g - h + k;
	return vec4(a + (b - a) * u.x + (c - a) * u.y + (e - a) * u.z + xy * u.x * u.y + yz * u.y * u.z + zx * u.z * u.x + xyz * u.x * u.y * u.z,
		du * vec3((b - a) + xy * u.y + zx * u.z + xyz * u.y * u.z, (c - a) + yz * u.z + xy * u.x + xyz * u.z * u.x, (e - a) + zx * u.x + yz * u.y + xyz * u.x * u.y));
}

// Detail finer than fbm's, equally strong at every size, from `from` waves a radius down to what a pixel of
// `grain` radii can show: x about -1 to 1, yzw its slope as if every size were as steep. `keep`: how much of each
// size's strength the next one has.
vec4 fine_detail(vec3 p, float from, float keep, float grain) {
	vec4 sum = vec4(0.0);
	float f = from;
	float a = 1.0;
	for (int i = 0; i < 9; i++) {
		float seen = 1.0 - smoothstep(0.22, 0.55, f * grain);
		if (seen <= 0.0) {
			break;
		}
		vec4 n = noise_slopes(p * f + float(i) * 17.3);
		sum += vec4(n.x * 2.0 - 1.0, n.yzw) * a * seen;
		a *= keep;
		f *= 2.07;
	}
	return sum;
}

// Craters smaller than the map's own, each size as steep: their slope, and how deep in one a point is.
vec4 fine_craters(vec3 p, float from, float density, float grain) {
	vec4 sum = vec4(0.0);
	float f = from;
	for (int i = 0; i < 4; i++) {
		float seen = 1.0 - smoothstep(0.08, 0.28, f * grain);
		if (seen <= 0.0) {
			break;
		}
		sum += crater_slopes(p * f + float(i) * 23.7, density) * seen;
		f *= 3.1;
	}
	return sum;
}
