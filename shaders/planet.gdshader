shader_type spatial;
render_mode unshaded;
// A map body (MapView, docs/map.md): procedural surface, lit by the Sun at the world origin with a
// hard terminator and a thin lit rim. Unshaded so every body gets its own light direction.

#include "res://shaders/map_noise.gdshaderinc"
#include "res://shaders/map_shape.gdshaderinc"
#include "res://shaders/map_ground.gdshaderinc"
#include "res://shaders/map_earth.gdshaderinc"

uniform int kind = 0; // 0 rock, 1 Earth (map_earth), 2 cloud, 3 banded giant, 4 ice giant
uniform vec3 col_a : source_color = vec3(0.5);
uniform vec3 col_b : source_color = vec3(0.25);
uniform float seed = 0.0;
uniform float air = 0.0; // lit rim strength
uniform float sunlight = 1.0;
uniform vec3 sun_dir = vec3(0.0); // direction to the Sun; zero: the world origin is the Sun

varying vec3 obj;
varying vec3 wn;
varying vec3 wp;
varying flat vec3 center;

float relief(vec3 p) {
	return craters(p * 2.4, 0.4) * 0.09 + craters(p * 6.0, 0.5) * 0.035 + fbm(p * 5.0, 5) * 0.05;
}

void vertex() {
	obj = normalize(VERTEX);
	VERTEX = obj * axes * (1.0 + lump(obj, false));
	NORMAL = shape_normal(obj);
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	center = MODEL_MATRIX[3].xyz;
}

void fragment() {
	vec3 p = obj + seed;
	vec3 c;
	vec3 glow = vec3(0.0);
	if (kind == 1) {
		vec3 b = burn(obj, 4.0);
		float lod = ground_lod(length(fwidth(obj)));
		float land = textureLod(relief_map, ground_uv(obj), lod).b;
		c = earth_ground(obj, land, b, col_a, lod);
		glow = burn_glow(obj, b, land);
		c = mix(c, vec3(0.66), smoothstep(0.52, 0.72, fbm(p * vec3(2.6, 5.0, 2.6) + 4.0, 5)) * 0.75 * (1.0 - 0.9 * b.z));
	} else if (real_ground) {
		c = bare_ground(obj, col_a.r > col_a.b * 1.6 ? 5 : 0, ground_lod(length(fwidth(obj))));
	} else if (kind == 2) {
		c = mix(col_b, col_a, fbm(vec3(p.x, p.y * 3.0, p.z) * 1.6 + fbm(p * 2.0, 5) * 1.5, 5));
	} else if (kind == 3) {
		float w = fbm(p * vec3(3.0, 9.0, 3.0), 5) * 0.10;
		float b = noise(vec3(0.0, (obj.y + w) * 11.0 + seed, 0.0));
		c = mix(col_b, col_a, smoothstep(0.2, 0.8, b));
		c *= 0.9 + 0.2 * fbm(p * vec3(6.0, 26.0, 6.0), 5);
	} else if (kind == 4) {
		c = mix(col_b, col_a, smoothstep(-0.9, 0.9, obj.y + fbm(p * vec3(1.0, 6.0, 1.0), 5) * 0.4));
	} else {
		float m = fbm(p * 3.2, 5);
		c = mix(col_b, col_a, smoothstep(0.3, 0.65, m));
		c *= 0.75 + 0.5 * fbm(p * 14.0, 5);
	}
	if (kind == 1) {
		c = mix(c, vec3(0.33, 0.27, 0.17), 0.08 + 0.26 * smoothstep(0.35, 0.65, fbm(p * vec3(1.5, 2.6, 1.5) + 9.0, 3))); // smog
	}
	vec3 l = length(sun_dir) > 0.0 ? normalize(sun_dir) : normalize(-center);
	vec3 n = normalize(wn);
	if (real_ground) {
		vec2 slope = ground_slope(obj, ground_lod(length(fwidth(obj))));
		vec3 east = normalize(cross(vec3(0.0, 1.0, 0.0), obj));
		n = normalize(n - mat3(MODEL_MATRIX) * (east * slope.x + cross(obj, east) * slope.y) / length(MODEL_MATRIX[0].xyz) * 1.1);
	} else if (kind == 0) {
		// Relief: craters and rough ground tip the normal.
		float e = 0.01;
		float h0 = relief(p);
		vec3 g = vec3(relief(p + vec3(e, 0, 0)), relief(p + vec3(0, e, 0)), relief(p + vec3(0, 0, e))) - h0;
		n = normalize(n - (MODEL_NORMAL_MATRIX * (g / e)) * 0.9);
	}
	float d = dot(n, l);
	float lit = smoothstep(-0.04, 0.35, d);
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	float rim = pow(1.0 - clamp(dot(normalize(wn), v), 0.0, 1.0), 3.0);
	ALBEDO = c * lit * 1.1 * sunlight + mix(col_a, vec3(0.8, 0.88, 1.0), 0.5) * rim * air * smoothstep(-0.25, 0.4, d) + glow * mix(1.0, 0.25, lit);
}
