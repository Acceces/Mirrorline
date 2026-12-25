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
#include "res://shaders/map_world.gdshaderinc"

uniform vec2 center = vec2(0.0, -1.3); // in half screen heights from the middle, y up
uniform float radius = 1.7;
uniform float aspect = 1.78;
uniform vec2 pixel = vec2(0.0004, 0.0007); // one pixel in UV
uniform vec3 sun = vec3(0.6, 0.65, 0.25);
uniform bool draft = false; // one sample a pixel, for pictures redrawn every frame while the clock runs

uniform vec3 plane_n = vec3(0.0, 0.64, 0.77); // the orbital plane's normal, seen from the camera

float map_lod() {
	return ground_lod(pixel.y / radius * (draft ? 2.0 : 1.0));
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
		col = star_ground(vec3(q, zs) * body_frame(), zs);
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
	vec3 tint = air_tint();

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
		vec3 p = plain ? normalize(n * tilt) : u;
		vec3 ball = tilt * p; // the same spot on a round world
		vec3 surf = lit_ground(p, n, ball, at_ground, vec3(0.0, 0.0, 1.0), l, tilt, map_lod());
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
