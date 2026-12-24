shader_type canvas_item;
// The system chart's backdrop (MapView, docs/map.md "Look"): dark space, the warm glow of dust
// round the Sun, sparse stars, and a trace of haze on the outskirts behind the debris. Rendered
// once per window size into a texture (the map's camera never moves). Linear HDR out.
#include "res://shaders/map_noise.gdshaderinc"

uniform vec3 cam_pos;
uniform mat3 cam_basis;
uniform vec2 tan_half; // half the view's size at distance 1
uniform float seed = 0.0;
uniform float zoom = 1.0; // the inner view sees the same dust from nearer

const vec3 WARM = vec3(1.0, 0.62, 0.34);

void fragment() {
	vec2 s = (UV * 2.0 - 1.0) * vec2(1.0, -1.0) * tan_half;
	vec3 rd = normalize(cam_basis * vec3(s, -1.0));
	vec3 col = mix(vec3(0.0016, 0.0050, 0.0085), vec3(0.0030, 0.0060, 0.0120), UV.x);

	// The glow of fine dust round the Sun: closed form along the ray, broken up by noise.
	float b = -dot(cam_pos, rd);
	vec3 near = cam_pos + rd * b;
	float d = length(near);
	vec3 plane = cam_pos + rd * (-cam_pos.y / rd.y);
	float mottled = 0.45 + 1.1 * fbm(plane * 0.055 + seed + 3.0, 5);
	float pr = length(plane.xz);
	col += WARM * (0.30 * exp(-pr * zoom / 7.0) + 0.060 * exp(-pr * zoom / 21.0) * mottled + 0.9 * exp(-d * zoom / 1.6));

	// Haze: ground-up mirrors, warm on the side the Sun reaches.
	float out_k = smoothstep(72.0, 125.0, pr);
	float drift = fbm(vec3(plane.xz * 0.020, seed + 8.0) + fbm(vec3(plane.xz * 0.045, seed + 2.0), 5) * 0.8, 7);
	col += mix(vec3(0.010, 0.020, 0.028), WARM * 0.030, exp(-(pr - 72.0) / 34.0)) * out_k * pow(drift * 1.45, 4.0) * 0.6;
	vec2 cell = floor(FRAGCOORD.xy / 26.0);
	vec3 h = hash3(vec3(cell, seed + 2.0));
	if (h.x > 0.955) {
		float sd = length(FRAGCOORD.xy / 26.0 - cell - 0.2 - 0.6 * h.yz);
		col += vec3(0.75, 0.86, 1.0) * smoothstep(0.055, 0.0, sd) * (0.04 + 0.6 * pow(h.y, 7.0));
	}
	float v = length((UV - 0.5) * vec2(1.15, 1.0));
	col *= mix(1.0, 0.5, smoothstep(0.35, 0.85, v));
	COLOR = vec4(col, 1.0);
}
