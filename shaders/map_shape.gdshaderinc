// The real shapes of worlds that aren't balls (MapModels.SHAPES, docs/map.md "Look"): flattened by
// their spin, or small and lumpy. Needs map_noise first. A direction `u` on the unit ball is a point
// of the ground at u * axes * (1 + lump(u)), in the world's own frame.
uniform vec3 axes = vec3(1.0); // half its width along its own x, y (pole) and z (prime face)
uniform float lumps = 0.0; // how uneven it is, in radii
uniform vec4 dent = vec4(0.0); // one great hollow: its direction, and its size in radians (0 none)
uniform float dent_deep = 0.0;
uniform float dent_peak = 0.0; // a mountain in its middle, in radii
uniform float dent_steps = 0.0; // dug out in this many terraces: a mine

// How far down the hollow a point `d` of its radius out is, 1 at the bottom.
float dug(float d) {
	float k = 1.0 - smoothstep(0.0, 0.95, d);
	if (dent_steps > 0.0) {
		float s = k * dent_steps;
		k = (floor(s) + smoothstep(0.62, 1.0, fract(s))) / dent_steps;
	}
	return k;
}

// The mine's lamps, strung along its terraces.
float mine_lights(vec3 u) {
	if (dent_steps <= 0.0) {
		return 0.0;
	}
	float d = acos(clamp(dot(u, normalize(dent.xyz)), -1.0, 1.0)) / dent.w;
	float s = (1.0 - smoothstep(0.0, 0.95, d)) * dent_steps;
	float edge = exp(-pow((fract(s) - 0.45) * 5.0, 2.0)) * step(0.05, s);
	return edge * smoothstep(0.62, 0.88, noise(u * 75.0)) * (0.3 + 0.9 * noise(u * 9.0 + 4.0));
}

uniform bool lump_known = false; // read from a picture of it (lump_map.gdshader) instead of worked out
uniform sampler2D lump_map : filter_linear, repeat_enable;

float lump(vec3 u) {
	if (lumps <= 0.0) {
		return 0.0;
	}
	if (lump_known) {
		return textureLod(lump_map, vec2(atan(u.x, u.z) / TAU + 0.5, acos(clamp(u.y, -1.0, 1.0)) / PI), 0.0).r;
	}
	float h = (fbm(u * 1.5 + 31.0, 3) - 0.44) * 2.4 * lumps + craters(u * 1.6 + 12.0, 0.6) * lumps * 1.5;
	if (dent.w > 0.0) {
		float d = acos(clamp(dot(u, normalize(dent.xyz)), -1.0, 1.0)) / dent.w;
		h += dent_deep * (0.22 * exp(-pow((d - 1.0) * 5.0, 2.0)) - dug(d) * step(d, 0.95));
		h += dent_peak * exp(-pow(d * 5.0, 2.0));
	}
	return h;
}

// How far a point is above the ground, in radii (below: negative); `u` gets its direction.
float above(vec3 x, out vec3 u) {
	vec3 s = x / axes;
	float len = max(length(s), 1e-4);
	u = s / len;
	return len - 1.0 - lump(u);
}

// The way out of the ground at `u`.
vec3 shape_normal(vec3 u) {
	if (lumps <= 0.0) {
		return normalize(u / axes);
	}
	vec3 x = u * axes * (1.0 + lump(u));
	vec3 v;
	float e = 0.02;
	return normalize(vec3(above(x + vec3(e, 0, 0), v) - above(x - vec3(e, 0, 0), v),
		above(x + vec3(0, e, 0), v) - above(x - vec3(0, e, 0), v),
		above(x + vec3(0, 0, e), v) - above(x - vec3(0, 0, e), v)));
}

// Where a line of sight first meets the ground: from `x` along `dir` (both in the world's frame, x
// nearest the middle). Distance along it in `t`, the ground's direction in `u`; false if it misses.
bool meets(vec3 x, vec3 dir, out float t, out vec3 u) {
	t = 0.0;
	u = vec3(0.0, 1.0, 0.0);
	// The flattened ball, widened to hold the highest lumps.
	float pad = lumps > 0.0 ? 1.0 + lumps * 1.4 + dent_deep * 0.25 : 1.0;
	vec3 o = x / (axes * pad);
	vec3 d = dir / (axes * pad);
	float a = dot(d, d);
	float b = dot(o, d);
	float c = b * b - a * (dot(o, o) - 1.0);
	if (c < 0.0) {
		return false;
	}
	t = (-b - sqrt(c)) / a;
	if (lumps <= 0.0) {
		u = normalize((x + dir * t) / axes);
		return true;
	}
	float far = (-b + sqrt(c)) / a;
	float stride = (far - t) / 26.0;
	float was = t;
	for (int i = 0; i < 27; i++) {
		if (above(x + dir * t, u) < 0.0) {
			for (int k = 0; k < 6; k++) {
				float mid = (was + t) * 0.5;
				if (above(x + dir * mid, u) < 0.0) {
					t = mid;
				} else {
					was = mid;
				}
			}
			above(x + dir * t, u);
			return true;
		}
		was = t;
		t += stride;
	}
	return false;
}
