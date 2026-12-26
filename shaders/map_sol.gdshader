shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_test_disabled, fog_disabled;
// Sol's close-up on the map (MapView, docs/map.md "Look"), drawn like the worlds' (map_region.gdshader).
#include "res://shaders/map_noise.gdshaderinc"
#include "res://shaders/map_frame.gdshaderinc"
#define TIME_NOW now
varying flat float now;
#include "res://shaders/map_sun.gdshaderinc"

uniform vec2 center = vec2(0.0, -1.3); // in half screen heights from the middle, y up
uniform float radius = 1.7;
uniform float aspect = 1.78;
uniform vec2 pixel = vec2(0.0004, 0.0007); // one pixel in UV
uniform vec3 plane_n = vec3(0.0, 0.64, 0.77); // the orbital plane's normal, seen from the camera

// Sol itself (map_sun), over faint warm dust in the orbital plane.
vec3 star(vec2 q, float r) {
	const vec3 AXIS = vec3(0.0, 0.0, -1.0);
	vec3 side = vec3(q / max(r, 0.001), 0.0);
	float k = max(r - 1.0, 0.0);
	float grain = pixel.y * 2.0 / radius;
	vec2 pl = vec2(q.x, q.y / plane_n.z) * radius;
	vec3 col = vec3(0.0016, 0.0026, 0.0040);
	col += WARM * 0.035 * exp(-length(pl) * 1.5) * (0.3 + 1.2 * fbm(vec3(pl * 2.4, seed), 6));
	col += star_corona(side, AXIS, k) + star_edge(side, AXIS, k, grain);
	if (r < 1.0) {
		float zs = sqrt(1.0 - r * r);
		col = star_ground(vec3(q, zs) * body_frame(), zs, grain) * vec3(1.0, 0.80, 0.9); // as orange as in the sky
	}
	return col;
}

void vertex() {
	now = TIME;
	POSITION = vec4(VERTEX.xy * 2.0, 0.5, 1.0);
}

void fragment() {
	vec2 at = vec2((SCREEN_UV.x * 2.0 - 1.0) * aspect, 1.0 - SCREEN_UV.y * 2.0);
	vec2 q = (at - center) / radius;
	ALBEDO = star(q, length(q));
}
