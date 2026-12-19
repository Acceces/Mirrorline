shader_type spatial;
// Soft volumetric drive plume on an open, widening cone (CylinderMesh, height 1, +Y away
// from the nozzle). Two layers per nozzle (Ship._build_drive): the wide haze (core_layer 0) and a
// narrower, shorter, brighter hot core inside it (core_layer 1), so the plume has depth.
// Bright saturated core at the nozzle, fading into a long, wide, lavender haze; edges fall off
// with view angle so it reads as glowing gas, not geometry. See docs/visual_style.md ("Drive plumes").
//
// End-on views (2026-12-18, user: "flat when looked at from the front of the ship, and invisible
// when looked at from the back"): along the axis the cone is all edge-on. Looking down it there is
// a long column of gas on the line of sight, so an end-on term keeps it glowing, from the front
// (plume pointing away; was a constant 0.75 over the whole cone, a flat disc) as a bright centre
// fading outward, and from behind (plume pointing at the camera; was off) as a glowing disc near
// the nozzle that fades before the cone's wide end reaches the chase camera. Moving turbulent
// filaments along the length give the surface structure from every side.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

// Effects clock (Fx.time): stops while the battle is paused (2026-12-19, user), unlike TIME.
global uniform float fx_time;
uniform vec3 core_color : source_color = vec3(0.45, 0.85, 1.0);
uniform vec3 haze_color : source_color = vec3(0.55, 0.5, 1.0);
// 0..1: drive throttle (with flicker). Scales brightness.
uniform float intensity = 1.0;
uniform float energy = 4.5;  // 3.0 until 2026-12-18 (user: "more aggressive")
// 1 = the inner hot core layer.
uniform float core_layer = 0.0;

varying float along;  // 0 at the nozzle, 1 at the far end
varying float front;  // 1 when the plume points straight away from the camera
varying float back;   // 1 when the plume points straight at the camera

// Hash without sin() (2026-12-18): sin of the large inputs scrolling noise reaches lost precision
// on the GPU and turned the streaks into blocky steps.
float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	along = clamp(VERTEX.y + 0.5, 0.0, 1.0);
	vec3 axis_v = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	front = clamp(-axis_v.z, 0.0, 1.0);
	back = clamp(axis_v.z, 0.0, 1.0);
}

void fragment() {
	// Edge softness: faces seen side-on are opaque-ish, grazing faces vanish.
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	// Turbulent filaments: long thin streaks around the circumference rushing down the plume
	// (2026-12-18, user: the first version looked blocky: coarse noise cells read as patches).
	// Stretched along the length, three octaves, the second warped sideways by the first so the
	// streaks swirl a little; a fast flicker on top.
	float t = mod(fx_time, 500.0);  // keep the scroll inputs small
	float n1 = vnoise(vec2(UV.x * 36.0, along * 1.6 - t * 14.0));
	float n2 = vnoise(vec2(UV.x * 82.0 + n1 * 3.0, along * 3.2 - t * 23.0));
	float n3 = vnoise(vec2(UV.x * 170.0, along * 6.0 - t * 37.0));
	float fil = n1 * 0.5 + n2 * 0.33 + n3 * 0.17;
	float turb = mix(0.55, 1.4, smoothstep(0.1, 0.9, fil)) * (0.92 + 0.08 * sin(t * 61.0 + along * 9.0));
	// End-on: from the front a bright centre (near the nozzle) fading outward; from behind only
	// the part near the nozzle, so the wide end doesn't wash over the chase view.
	float end_front = smoothstep(0.35, 0.95, front) * 0.8 * pow(1.0 - along, 1.4);
	float end_back = smoothstep(0.35, 0.95, back) * 0.65 * exp(-along * 4.0);
	float soft = max(pow(facing, 2.0), end_front + end_back);
	// Hot core near the nozzle, broad haze down the length, everything fades at the tip.
	float core = exp(-along * 9.0) * max(pow(facing, 4.0), end_back) * 1.7;
	float haze = pow(1.0 - along, 1.6) * soft * turb;
	vec3 col = mix(core_color, haze_color, smoothstep(0.0, 0.35, along));
	if (core_layer > 0.5) {
		// Inner layer: hotter, whiter and denser, all core colour.
		col = mix(core_color, vec3(1.0), 0.55);
		haze *= 1.8;
	}
	vec3 light = (col * haze + core_color * core) * energy * intensity;
	ALBEDO = light;
	ALPHA = clamp(haze + core, 0.0, 1.0);
}
