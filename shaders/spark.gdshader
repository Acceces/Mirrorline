// Shared look for every small bright particle (2026-12-13, user: "most particles / PD projectiles
// look like dots"; docs/visual_style.md, "Sparks"): round heads, fragments, flares, missile motors.
// A screen-facing quad sized in PIXELS (so it never balloons near the camera), stretched along
// its motion relative to the observer like a camera's motion blur, and dimmed by the same factor
// so its total light stays the same. Modes: plain spark, shard (a tumbling sliver that glints as
// it turns) and cross (a star glint, for flares).
//
// Data: a MultiMesh passes the relative velocity in INSTANCE_CUSTOM.xyz (w = random seed) and the
// colour in its instance colour (use_instance_data = true); a single MeshInstance passes them as
// instance uniforms `vel`, `tint`, `seed`, `cross`. Size: the length of the instance's (or node's)
// basis X axis, in units of core_px.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// Effects clock (Fx.time): stops while paused, unlike TIME.
global uniform float fx_time;
uniform bool use_instance_data = false;
uniform float shutter = 0.012;      // seconds of motion blur
uniform float core_px = 2.0;        // core width in pixels (x the size factor)
uniform float max_px = 4.0;         // widest a spark may be
uniform float max_len_px = 90.0;    // longest a streak may be
uniform float shard = 0.0;          // 1 = tumbling sliver
uniform float energy = 1.0;
// Least brightness a long streak keeps (tracers: a dash should stay visible, not fade to nothing).
uniform float gain_floor = 0.04;
// Far away a spark narrows (2026-12-13, user: "far away tracers look like blobs"): full width up to
// far_full m from the camera, then shrinking with distance to far_min of it.
uniform float far_full = 3000.0;
uniform float far_min = 0.4;

instance uniform vec3 vel = vec3(0.0);
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float seed = 0.0;
instance uniform float cross = 0.0;

varying vec2 v_uv;
varying float v_aspect;
varying float v_gain;
varying vec4 v_col;
varying float v_cross;

void vertex() {
	vec3 center = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 v = use_instance_data ? INSTANCE_CUSTOM.xyz : vel;
	float sd = use_instance_data ? INSTANCE_CUSTOM.w : seed;
	v_col = use_instance_data ? COLOR : tint;
	v_cross = use_instance_data ? 0.0 : cross;
	mat4 vp = PROJECTION_MATRIX * VIEW_MATRIX;
	vec4 c0 = vp * vec4(center, 1.0);
	vec4 c1 = vp * vec4(center - v * shutter, 1.0);
	vec2 half_vp = 0.5 * VIEWPORT_SIZE;
	vec2 s0 = c0.xy / max(c0.w, 1e-4) * half_vp;
	vec2 s1 = c1.xy / max(c1.w, 1e-4) * half_vp;
	vec2 d = s0 - s1;
	float len = (c1.w > 1e-4) ? min(length(d), max_len_px) : 0.0;
	vec2 along = len > 0.01 ? normalize(d) : vec2(0.0, 1.0);
	float w = min(core_px * size, max_px) * clamp(far_full / max(c0.w, 1.0), far_min, 1.0);
	// Shard: a sliver at a random angle that turns over time; motion takes over when it is fast.
	float ang = sd * 6.2832 + fx_time * (1.5 + fract(sd * 13.7) * 4.0);
	vec2 sh_axis = vec2(cos(ang), sin(ang));
	vec2 ax = along;
	float L = len + w;
	if (shard > 0.0) {
		ax = normalize(mix(sh_axis, along, smoothstep(w * 2.0, w * 5.0, len)) + vec2(1e-5));
		L = max(L, w * 3.2);
	}
	v_gain = 1.0;
	if (v_cross > 0.0) {
		// Star glint: a bigger square quad holding the dot and two thin lines.
		ax = vec2(0.0, 1.0);
		L = w * 7.0;
		w = w * 7.0;
	} else {
		// Same total light however long the streak: the dot's area over the streak's. (Guarded: a
		// zero-size spark that isn't moving gave 0 / 0 = NaN, which the glow smeared into bright
		// purple / green "ghosts", 2026-12-13.)
		v_gain = clamp((w * 1.2) / max(L, 1e-3), gain_floor, 1.0);
	}
	if (shard > 0.0) {
		// Glint: brightest when the sliver turns edge-on to the sun (sharp, irregular).
		v_gain *= 0.3 + 0.7 * pow(abs(cos(ang * 2.0 + sd * 3.0)), 6.0);
	}
	vec2 perp = vec2(-ax.y, ax.x);
	vec2 off = ax * VERTEX.y * L + perp * VERTEX.x * w;
	POSITION = c0 + vec4(off / half_vp * c0.w, 0.0, 0.0);
	if (c0.w <= 0.0 || size < 1e-4) {
		POSITION = vec4(0.0, 0.0, -2.0, 1.0);  // behind the camera, or a dead (zero-size) spark: drop it
	}
	v_uv = VERTEX.xy * 2.0;  // -1..1 across (x) and along (y)
	v_aspect = L / max(w, 1e-3);
}

void fragment() {
	float across = abs(v_uv.x);
	float alongc = abs(v_uv.y);
	float k;
	if (v_cross > 0.0) {
		float r2 = dot(v_uv, v_uv);
		float dot_core = exp(-r2 * 60.0);
		float lines = exp(-v_uv.x * v_uv.x * 900.0) * (1.0 - alongc) + exp(-v_uv.y * v_uv.y * 900.0) * (1.0 - across);
		k = dot_core + lines * 0.6 * v_cross;
	} else {
		// Soft capsule: a bright core across, tapered ends along.
		float ends = 1.0 - smoothstep(max(0.0, 1.0 - 1.6 / v_aspect), 1.0, alongc);
		k = exp(-across * across * 3.0) * ends;
	}
	vec3 c = v_col.rgb * energy * k * v_gain;
	// Never hand the glow a NaN or a negative (it smears them into false-colour blobs).
	ALBEDO = (c.r == c.r && c.g == c.g && c.b == c.b) ? max(c, vec3(0.0)) : vec3(0.0);
}
