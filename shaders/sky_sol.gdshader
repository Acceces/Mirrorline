shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Sol in the sky at Sol (LocationSky, docs/sky.md): the map's Sol (map_sun), drawn like the worlds in sky_world.gdshader. A
// shader of its own because the driver takes seconds to compile either.
#include "res://shaders/map_noise.gdshaderinc"
#include "res://shaders/map_frame.gdshaderinc"
#define TIME_NOW now
varying flat float now;
#include "res://shaders/map_sun.gdshaderinc"

uniform vec3 at = vec3(0.0, 0.0, -3.0); // its middle, seen from here
uniform mat3 tilt; // its own frame in the sky's

varying vec3 way;

void vertex() {
	now = TIME;
	way = (MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * way, 1.0);
	POSITION.z = 0.0; // infinitely far
}

void fragment() {
	vec3 d = normalize(way);
	float px = max(length(fwidth(d)) * 0.7, 1e-7);
	float ahead = dot(at, d);
	vec3 near = d * ahead - at; // the line of sight's nearest point to the middle
	float r = length(near);
	float soft = max(ahead, 0.0) * px; // a pixel's width there
	vec3 col = vec3(0.0);
	float cover = 0.0;
	// Sol: its face, and the corona.
	if (ahead > 0.0) {
		vec3 side = near / max(r, 0.001);
		float k = max(r - 1.0, 0.0);
		if (r > 1.0 - soft * 2.0) {
			vec3 axis = normalize(at);
			vec3 across = normalize(side - axis * dot(side, axis));
			col = star_corona(across, axis, k) * smoothstep(2.75, 1.6, r) + star_edge(across, axis, k, soft); // gone by the patch's edge
		}
		float disc = smoothstep(1.0 + soft, 1.0 - soft, r);
		if (disc > 0.0) {
			float half_way = sqrt(max(1.0 - r * r, 0.0));
			vec3 n = near - d * half_way;
			col = mix(col, star_ground(normalize(n) * tilt, clamp(-dot(n, d), 0.0, 1.0), length(n + at) * px), disc);
		}
		cover = disc;
	}
	ALBEDO = col;
	ALPHA = clamp(cover, 0.0, 1.0);
}
