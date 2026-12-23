shader_type canvas_item;
// The system chart's backdrop (MapView, docs/map.md "Look"): dust round the Sun, ray-marched and
// lit by it. Rendered once per window size into a texture (the map's camera never moves), so it can
// afford the steps. Linear HDR out.
#include "res://shaders/map_noise.gdshaderinc"

uniform vec3 cam_pos;
uniform mat3 cam_basis;
uniform vec2 tan_half; // half the view's size at distance 1
uniform float seed = 0.0;

const vec3 WARM = vec3(1.0, 0.62, 0.34);
const vec3 COOL = vec3(0.075, 0.20, 0.28);

float density(vec3 p, int oct) {
	float r = length(p.xz);
	vec3 q = p * vec3(0.026, 0.034, 0.026) + seed;
	q += (vec3(noise(q * 2.1), noise(q * 2.1 + 5.2), noise(q * 2.1 + 9.4)) - 0.5) * 0.55;
	float n = fbm(q, oct);
	// Open in the middle, where the regions are; closing in towards the edges, more on one side.
	float side = dot(normalize(p.xz + 0.001), normalize(vec2(-0.9, 0.35)));
	float cover = smoothstep(62.0, 135.0, r + side * 26.0);
	float d = n - mix(0.70, 0.485, cover);
	d -= 0.12 * (1.0 - smoothstep(-15.0, -5.0, p.y) * smoothstep(30.0, 12.0, p.y));
	return clamp(d * 14.0, 0.0, 1.0) * smoothstep(12.0, 24.0, r);
}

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
	col += WARM * (0.30 * exp(-pr / 7.0) + 0.060 * exp(-pr / 21.0) * mottled + 0.9 * exp(-d / 1.6));

	// The clouds.
	float t0 = (34.0 - cam_pos.y) / rd.y;
	float t1 = (-16.0 - cam_pos.y) / rd.y;
	int steps = 72;
	float dt = (t1 - t0) / float(steps);
	float t = t0 + dt * hash(vec3(FRAGCOORD.xy, 1.0));
	float through = 1.0;
	vec3 lit = vec3(0.0);
	for (int i = 0; i < steps; i++) {
		vec3 p = cam_pos + rd * t;
		float den = density(p, 6);
		if (den > 0.004) {
			float dist = length(p);
			vec3 l = -p / dist;
			float tau = 0.0;
			for (int k = 0; k < 6; k++) {
				float a = 0.7 + float(k * k) * 0.75;
				tau += density(p + l * a, 5) * (0.7 + float(k) * 1.4);
			}
			// Only thin, Sun-facing edges catch the full light; the bodies fall to a cold blue.
			float fall = 1.0 / (1.0 + dist * dist / 2600.0);
			vec3 sun = mix(WARM, vec3(1.0, 0.78, 0.58), 0.2) * (0.74 * exp(-tau * 1.5) + 0.05 * exp(-tau * 0.3)) * fall;
			vec3 sky = COOL * (0.030 + 0.52 * fall * exp(-tau * 0.16)) * (0.6 + 0.8 * fbm(p * 0.09 + seed, 4));
			float a = 1.0 - exp(-den * dt * 0.55);
			lit += through * a * (sun + sky);
			through *= 1.0 - a;
			if (through < 0.01) {
				break;
			}
		}
		t += dt;
	}
	col = col * through + lit;
	float v = length((UV - 0.5) * vec2(1.15, 1.0));
	col *= mix(1.0, 0.5, smoothstep(0.35, 0.85, v));
	COLOR = vec4(col, 1.0);
}
