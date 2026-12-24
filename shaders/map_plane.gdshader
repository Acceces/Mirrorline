shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Light and lines in the orbits' plane on the system chart (MapView, docs/map.md "Look"): the
// swarm's mirrors cut the sunlight into slow turning bands of light and shadow, and the outskirts
// fade into a navigator's survey grid.
#include "res://shaders/map_noise.gdshaderinc"

uniform float seed = 0.0;
uniform float turn = 0.0; // radians the swarm has turned
uniform float gain = 1.0; // the bands' strength, less in the inner view, which they fill

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float line(float v, float width) {
	float d = abs(fract(v - 0.5) - 0.5) / max(fwidth(v), 1e-5);
	return clamp(width + 0.5 - d, 0.0, 1.0);
}

void fragment() {
	vec2 p = wp.xz;
	float r = length(p);
	float a = atan(p.y, p.x);

	// Bands: wide ones from whole networks, fine ones from their gaps; softer with distance.
	vec2 d = vec2(cos(a + turn), sin(a + turn));
	vec2 e = vec2(cos(a - turn * 0.6), sin(a - turn * 0.6));
	float wide = smoothstep(0.32, 0.68, noise(vec3(d * 4.0, seed)));
	float fine = noise(vec3(e * 15.0, seed + 4.0)) * 0.65 + noise(vec3(d * 38.0, seed + 9.0)) * 0.35;
	float band = wide * mix(0.35 + 1.3 * smoothstep(0.30, 0.70, fine), 1.0, smoothstep(30.0, 130.0, r));
	vec3 light = mix(vec3(1.0, 0.62, 0.36), vec3(0.42, 0.58, 0.72), smoothstep(12.0, 75.0, r));
	vec3 col = light * band * (0.070 * exp(-r / 25.0) + 0.013 * exp(-r / 80.0)) * smoothstep(0.0, 17.0, r) * gain;

	// Survey lines, only beyond the planets.
	float out_k = smoothstep(72.0, 92.0, r) * smoothstep(190.0, 120.0, r);
	if (out_k > 0.0) {
		float grid = max(line(p.x / 12.5, 0.4), line(p.y / 12.5, 0.4));
		float deg = degrees(a);
		float ring = line((r - 82.0) / 22.0, 0.6) * step(78.0, r);
		float spoke = line(deg / 30.0, 0.6);
		// Ticks along the rings, a longer one each ten degrees.
		float off = abs(r - 82.0 - 22.0 * floor((r - 82.0) / 22.0 + 0.5));
		float tick = max(line(deg / 2.0, 0.6) * step(off, 0.5), line(deg / 10.0, 0.6) * step(off, 1.1)) * step(78.0, r);
		col += vec3(0.30, 0.46, 0.54) * out_k * (grid * 0.022 + max(max(ring, spoke) * 0.050, tick * 0.075));
	}
	ALBEDO = col;
}
