shader_type spatial;
render_mode unshaded, shadows_disabled, skip_vertex_transform;
// The asteroid belt's rocks (MapModels.belt, MapModels.rocks, docs/map.md "Look"): solid stones lit by
// Sol from one side. Unlike the worlds' their night sides are not black but dim, or the small ones would
// be dark specks in the fog and the large ones scraps without a shape.
#include "res://shaders/map_noise.gdshaderinc"
#include "res://shaders/map_orbit.gdshaderinc"
uniform bool from_middle = false; // Sol in the middle of the picture (the system chart)
uniform vec3 sun_dir = vec3(1.0, 0.0, 0.0); // else the direction to it
uniform float bright = 1.0;
uniform float shade = 0.20; // light on the night side
uniform float body_r = 0.0; // the world in the middle, which shades the rocks behind it (0 none)

varying vec3 ground;
varying flat vec3 to_sun;
varying flat vec3 stone;
varying flat float own;
varying flat float open; // 0 in the world's shadow

void vertex() {
	vec3 mid = MODEL_MATRIX[3].xyz;
	ground = VERTEX;
	own = float(INSTANCE_ID % 512) * 3.7;
	mat3 on = carried(mid, TIME);
	mid = on * mid;
	// Each tumbles about a line of its own, the large ones slowly.
	vec3 axis = normalize(vec3(sin(own), sin(own * 1.7 + 1.0), cos(own * 2.3)) + 0.01);
	float quick = 0.06 / (0.12 + length(MODEL_MATRIX[0].xyz));
	mat3 tumble = about(axis, TIME * quick * (0.5 + fract(own * 0.37))) * on;
	VERTEX = (VIEW_MATRIX * vec4(mid + tumble * mat3(MODEL_MATRIX) * VERTEX, 1.0)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * tumble * MODEL_NORMAL_MATRIX * NORMAL);
	// Lifted a little, or everything seen from above would be in shade.
	to_sun = normalize((from_middle ? -normalize(mid) : sun_dir) + vec3(0.0, 0.45, 0.0));
	float along = dot(mid, sun_dir);
	float off = length(mid - sun_dir * along);
	stone = COLOR.rgb;
	open = (body_r <= 0.0 || along > 0.0 ? 1.0 : smoothstep(0.97, 1.04, off / body_r));
}

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float day = max(dot(n, to_sun), 0.0);
	float rough = 0.62 + 0.76 * noise(ground * 7.0 + own); // patches of dust and bare rock
	ALBEDO = stone * rough * (bright * day * open + shade);
}
