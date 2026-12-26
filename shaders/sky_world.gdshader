shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A world in the sky (LocationSky, docs/sky.md): the map's close-up of it (map_world), seen in true perspective from
// a place near it. The mesh is only a patch of sky large enough to hold it: always round the camera and
// behind everything. Each pixel finds where its line of sight meets the world. Distances in its radii.
#include "res://shaders/map_noise.gdshaderinc"
#include "res://shaders/map_shape.gdshaderinc"
#include "res://shaders/map_ground.gdshaderinc"
#include "res://shaders/map_earth.gdshaderinc"
#include "res://shaders/map_towns.gdshaderinc"
#include "res://shaders/map_frame.gdshaderinc"
#include "res://shaders/map_world.gdshaderinc"

uniform vec3 at = vec3(0.0, 0.0, -3.0); // its middle, seen from here
uniform vec3 sun = vec3(0.0, 1.0, 0.0); // the way to Sol
uniform mat3 tilt; // the world's own frame (map_ground) in the sky's
uniform float bright = 1.0;

varying vec3 way;

void vertex() {
	way = (MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * way, 1.0);
	POSITION.z = 0.0; // infinitely far
}

void fragment() {
	vec3 d = normalize(way);
	float px = max(length(fwidth(d)) * 0.7, 1e-7);
	vec3 l = normalize(sun);
	float ahead = dot(at, d);
	vec3 near = d * ahead - at; // the line of sight's nearest point to the middle
	float r = length(near);
	float soft = max(ahead, 0.0) * px; // a pixel's width there
	vec3 col = vec3(0.0);
	float cover = 0.0; // of what lies behind
	float ground = 1e9;

	bool plain = lumps <= 0.0 && axes == vec3(1.0);
	// A flattened world's edge: measured as if it were a ball.
	vec3 squeezed = (near * tilt) / axes;
	vec3 squeezed_d = normalize((d * tilt) / axes);
	float edge = lumps > 0.0 ? r : length(squeezed - squeezed_d * dot(squeezed, squeezed_d));
	if (ahead > 0.0 && lumps <= 0.0) {
		// The air past the edge, on the lit side: a thin bright line and a faint haze above it.
		float k = max(edge - 1.0, 0.0);
		float lit = smoothstep(-0.25, 0.75, dot(near / max(r, 0.001), l));
		// A trace of it glows all night, or the dark edge would be lost against the sky.
		lit = max(lit, 0.16);
		col = mix(air_tint(), vec3(0.45, 0.70, 0.78), 0.4) * lit * lit * air * sunlight * (0.50 * exp(-k * 110.0) + 0.10 * exp(-k * 28.0));
	}
	bool hit = false;
	vec3 u;
	vec3 g; // where it meets the ground, from the middle
	if (ahead > 0.0 && lumps > 0.0) {
		float t;
		hit = meets(near * tilt, d * tilt, t, u);
		g = near + d * t;
		cover = hit ? 1.0 : 0.0;
	} else if (ahead > 0.0 && edge < 1.0 + soft) {
		hit = true;
		vec3 o = (near * tilt) / axes;
		vec3 e = (d * tilt) / axes;
		float b = dot(o, e) / dot(e, e);
		float c = (dot(o, o) - 1.0) / dot(e, e);
		float t = -b - sqrt(max(b * b - c, 0.0));
		g = near + d * t;
		u = normalize((g * tilt) / axes);
		cover = smoothstep(1.0 + soft, 1.0 - soft, edge);
	}
	if (hit) {
		vec3 n = tilt * (plain ? u : shape_normal(u));
		ground = length(g + at);
		// A pixel's size on the ground, between its width and its length away from the eye: by the length
		// alone everything near the edge would blur.
		float grain = ground * px / sqrt(max(dot(n, -d), 0.04));
		vec3 surf = lit_ground(u, n, tilt * u, g, -d, l, tilt, ground_lod(grain), grain);
		col = mix(col, surf, cover);
	}
	if (rings) {
		float down = dot(d, axis_n);
		float t = dot(at, axis_n) / (abs(down) < 1e-6 ? 1e-6 : down);
		vec3 rp = d * t - at;
		float rr = length(rp);
		if (t > 0.0 && t < ground && rr > 1.22 && rr < 2.28) {
			vec2 g = ring(rr);
			float grain = fwidth(rr);
			g = mix(g, vec2(0.75, 0.55 * smoothstep(1.24, 1.27, rr) * smoothstep(2.27, 2.24, rr)), smoothstep(0.004, 0.03, grain)); // too fine to tell apart
			float along = dot(rp, l);
			float shade = along < 0.0 ? smoothstep(0.97, 1.01, length(rp - l * along)) : 1.0;
			vec3 rc = mix(col_b, col_a, g.x) * 0.95 * shade * sunlight;
			col = mix(col, rc, g.y * 0.92);
			cover = 1.0 - (1.0 - cover) * (1.0 - g.y * 0.92);
		}
	}
	// `col` holds its share already: laid over the stars by its cover, its glow added.
	ALBEDO = col * bright;
	ALPHA = clamp(cover, 0.0, 1.0);
}
