shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The fine dust lying among what drifts round a place, in its sky (LocationSky, docs/sky.md): a flat ring with a soft
// top and underside, seen from within or beside, drawn before the worlds, which cover it. Distances in the radii of the world it circles.
#include "res://shaders/map_noise.gdshaderinc"

uniform vec3 at = vec3(0.0, 0.0, -3.0); // its middle, seen from here
uniform vec3 sun = vec3(0.0, 1.0, 0.0); // the way to Sol
uniform vec3 pole = vec3(0.0, 1.0, 0.0);
uniform vec3 tint = vec3(0.4, 0.3, 0.2);
uniform float inner = 1.3;
uniform float outer = 2.05;
uniform float thick = 0.05;
uniform float dense = 1.0; // light gained over one radius of it
uniform bool shaded = true; // the world throws its shadow on it
uniform float strands = 8.0; // how many times it gets thinner and thicker from the inside out

varying vec3 way;

void vertex() {
	way = (MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * way, 1.0);
	POSITION.z = 0.0; // infinitely far
}

void fragment() {
	vec3 d = normalize(way);
	float ahead = dot(at, d);
	float off = length(d * ahead - at);
	float reach = outer * outer - off * off;
	float sum = 0.0;
	if (reach > 0.0) {
		float near = max(ahead - sqrt(reach), 0.0);
		float far = ahead + sqrt(reach);
		// Only where the line of sight is within the ring's thickness.
		float h0 = -dot(at, pole);
		float climb = dot(d, pole);
		float most = thick * 2.6;
		if (abs(climb) > 1e-5) {
			float a = (-most - h0) / climb;
			float b = (most - h0) / climb;
			near = max(near, min(a, b));
			far = min(far, max(a, b));
		} else if (abs(h0) > most) {
			far = near;
		}
		if (far > near) {
			const int STEPS = 20;
			float stride = (far - near) / float(STEPS);
			for (int i = 0; i < STEPS; i++) {
				vec3 p = d * (near + (float(i) + 0.5) * stride) - at;
				float h = dot(p, pole);
				float r = length(p - pole * h);
				float k = (r - inner) / (outer - inner);
				if (k < 0.0 || k > 1.0) {
					continue;
				}
				float along = dot(p, sun);
				float open = !shaded || along > 0.0 ? 1.0 : smoothstep(0.97, 1.04, length(p - sun * along));
				float strand = 0.35 + 1.3 * noise(vec3(k * strands, p.x * 1.3, p.z * 1.3 + p.y)) * noise(vec3(k * strands * 3.1 + 7.0, p.z, p.x));
				sum += exp(-h * h / (thick * thick)) * smoothstep(0.0, 0.10, k) * smoothstep(1.0, 0.6, k) * strand * open;
			}
			sum *= stride;
		}
	}
	ALBEDO = tint * (1.0 - exp(-sum * dense));
}
