shader_type canvas_item;
render_mode blend_disabled;
// The fog past Neptune on the system chart (MapView, docs/map.md "Look"), as the outer view sees it.
// Rendered once per window size into a texture of its own: map_backdrop.gdshader lays it on the
// orbits' plane, so it moves with the map as the view zooms. Linear HDR light, alpha = how much it hides.
#include "res://shaders/map_noise.gdshaderinc"

uniform vec3 cam_pos;
uniform mat3 cam_basis;
uniform vec2 tan_half; // half the view's size at distance 1
uniform float seed = 0.0;

const vec3 WARM = vec3(1.0, 0.62, 0.34);
const vec3 COOL = vec3(0.25, 0.33, 0.38);
// The fog lies in the orbits' plane, this far above and below it, and starts past Neptune.
const float FOG_TOP = 15.0;
const float FOG_FROM = 64.0;

// Wide, soft banks drawn out round Sol, thinning to nothing without an edge.
float fog(vec3 p, int oct) {
	float r = length(p.xz);
	vec3 q = p * vec3(0.019, 0.050, 0.019) + seed;
	q += (vec3(noise(q * 1.7), noise(q * 1.7 + 5.2), noise(q * 1.7 + 9.4)) - 0.5) * 0.8;
	float bank = smoothstep(0.30, 0.80, fbm(q, oct));
	// The banks reach in towards Neptune unevenly, so they never close into a ring.
	float reach = r + (noise(vec3(p.xz * 0.022, seed + 21.0)) - 0.62) * 62.0;
	return (0.03 + bank) * smoothstep(FOG_FROM - 6.0, 126.0, reach) * smoothstep(FOG_FROM - 2.0, 84.0, r) * exp(-p.y * p.y / 60.0);
}

void fragment() {
	vec2 s = (UV * 2.0 - 1.0) * vec2(1.0, -1.0) * tan_half;
	vec3 rd = normalize(cam_basis * vec3(s, -1.0));
	// The fog, marched through its layer; nothing to march where the view only meets the planets.
	float t0 = (FOG_TOP - cam_pos.y) / rd.y;
	float t1 = (-FOG_TOP - cam_pos.y) / rd.y;
	float through = 1.0;
	vec3 lit = vec3(0.0);
	if (max(length((cam_pos + rd * t0).xz), length((cam_pos + rd * t1).xz)) > FOG_FROM) {
		const int STEPS = 40;
		float dt = (t1 - t0) / float(STEPS);
		float t = t0 + dt * hash(vec3(FRAGCOORD.xy, 1.0));
		for (int i = 0; i < STEPS; i++) {
			vec3 p = cam_pos + rd * t;
			float den = fog(p, 5);
			if (den > 0.001) {
				float dist = length(p);
				// Sunlight soaks in and scatters: no lit rims, only a slow fall into the banks.
				float tau = (fog(p * (1.0 - 5.0 / dist), 3) + fog(p * (1.0 - 13.0 / dist), 3)) * 0.5;
				float fall = 1.0 / (1.0 + dist * dist / 5000.0);
				vec3 light = mix(COOL, WARM * 0.25, exp(-(dist - FOG_FROM) / 26.0)) * fall * (0.35 + 0.65 * exp(-tau * 1.6));
				float a = 1.0 - exp(-den * dt * 0.10);
				lit += through * a * light;
				through *= 1.0 - a;
			}
			t += dt;
		}
	}
	COLOR = vec4(lit, 1.0 - through);
}
