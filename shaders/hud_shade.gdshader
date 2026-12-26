shader_type canvas_item;
render_mode unshaded;
// The soft dark ground behind the range row and warnings above the ring (BattleHUD._draw_backing, docs/hud.md): a
// shadow without an edge anywhere, clear in the middle of the ring. Pixels from the ring's middle.
uniform vec4 tone : source_color = vec4(0.012, 0.016, 0.018, 0.78);
uniform float strong = 0.0;
uniform float ring_r = 118.0;
uniform vec2 rows = vec2(-132.0, 8.0); // their middle and half height

varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	// Full inside a box, falling softly outside it, like a blur: slow to start, with a long thin end.
	vec2 off = max(abs(at - vec2(0.0, rows.x)) - vec2(30.0, rows.y - 8.0), 0.0) / vec2(85.0, 26.0);
	float a = pow(max(1.0 - dot(off, off) / 6.0, 0.0), 6.0) * strong * tone.a * 0.85;
	a *= smoothstep(ring_r - 75.0, ring_r + 4.0, length(at));
	// A little noise, or so slow a fade shows steps.
	a += (fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453) - 0.5) / 255.0 * step(0.004, a);
	COLOR = vec4(tone.rgb, clamp(a, 0.0, 1.0));
}
