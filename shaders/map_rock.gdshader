shader_type spatial;
render_mode unshaded, shadows_disabled;
// The asteroid belt's rocks (MapModels.belt, MapModels.rocks, docs/map.md "Look"): solid stones lit by
// Sol from one side. Unlike the worlds' their night sides are not black but dim, or the small ones would
// be dark specks in the fog and the large ones scraps without a shape.
#include "res://shaders/map_noise.gdshaderinc"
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
