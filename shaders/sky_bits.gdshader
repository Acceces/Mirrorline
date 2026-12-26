shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// What drifts round a place, in its sky (LocationSky, docs/sky.md): Mercury's debris, Sol's mirrors, the belt's
// rocks. Placed round the camera and behind everything, in the radii of the world they circle. They
// only add light, so none shows as a dark speck; none is drawn smaller than a pixel, only fainter.
#include "res://shaders/map_noise.gdshaderinc"

uniform vec3 sun = vec3(0.0, 1.0, 0.0);
uniform vec3 at = vec3(0.0); // the middle of the world they circle
uniform vec3 axes = vec3(1.0); // the world's shape (map_shape) in its own frame, which `tilt` turns into the sky's
uniform mat3 tilt = mat3(1.0);
uniform bool shaded = true; // the world throws its shadow on them
uniform bool solid = false; // rocks, lit from one side; else flakes, evenly bright
uniform float bright = 1.0;
uniform float widest = 9.0; // the largest any looks, pixels: small through any lens
uniform float px_angle = 0.0005;

varying flat vec3 col;
varying vec3 out_way;
varying vec3 ground;

void vertex() {
	vec3 mid = MODEL_MATRIX[3].xyz;
	float far = length(mid);
	float size = length(MODEL_MATRIX[0].xyz) / far;
	float shown = clamp(size, px_angle * 1.6, px_angle * widest);
	vec3 v = mid + mat3(MODEL_MATRIX) * VERTEX * shown / size;
	float fade = min(size * size / (shown * shown), 1.0);
	// Behind the world, or in its shadow.
	vec3 d = mid / far;
	vec3 o = (-at * tilt) / axes;
	vec3 e = (d * tilt) / axes;
	float b0 = dot(o, e) / dot(e, e);
	float c0 = (dot(o, o) - 1.0) / dot(e, e);
	bool hidden = b0 < 0.0 && b0 * b0 > c0 && -b0 - sqrt(b0 * b0 - c0) < far;
	vec3 from = mid - at;
	float along = dot(from, sun);
	float open = !shaded || along > 0.0 ? 1.0 : smoothstep(0.97, 1.04, length(from - sun * along));
	col = COLOR.rgb * bright * fade * open;
	if (!solid) {
		// Each turns, and catches Sol for a moment now and then.
		float own = fract(float(INSTANCE_ID) * 0.61803);
		col *= 0.8 + 3.0 * pow(max(sin(TIME * (0.25 + own * 0.5) + own * 300.0), 0.0), 60.0);
	}
	out_way = mat3(MODEL_MATRIX) * NORMAL;
	ground = VERTEX + vec3(float(INSTANCE_ID % 512) * 3.7);
	POSITION = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * v, 1.0);
	POSITION.z = 0.0;
	if (hidden) {
		POSITION = vec4(2.0, 2.0, 2.0, 0.0);
	}
}

void fragment() {
	ALBEDO = col;
	if (solid) {
		ALBEDO *= (0.62 + 0.76 * noise(ground * 7.0)) * (max(dot(normalize(out_way), sun), 0.0) + 0.02);
	}
}
