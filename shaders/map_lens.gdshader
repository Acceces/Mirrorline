shader_type canvas_item;
// One of the map's two pictures while it zooms into or out of the other (MapView._compose): the
// near one dissolves in over the whole way, a little sooner round its planet than far from it. Past its
// edges a picture melts into its own margin, so no frame shows while it is smaller than the screen.
uniform float alpha = 1.0;
uniform vec2 center = vec2(0.5, 0.55);
uniform float dissolve = 1.0; // how far the picture has come in, 0 to 1
uniform float spread = 1.0; // how many pictures wide it is drawn

const float MARGIN = 0.10;

void vertex() {
	VERTEX += (UV - 0.5) * (spread - 1.0) / TEXTURE_PIXEL_SIZE;
	UV = (UV - 0.5) * spread + 0.5;
}

void fragment() {
	// Reflected at the edge, but never deeper than MARGIN, or the planets would show again.
	vec2 past = max(max(-UV, UV - 1.0), 0.0);
	vec2 back = MARGIN * (1.0 - exp(-past / MARGIN));
	vec2 at = clamp(UV, 0.0, 1.0) + back * sign(0.5 - UV);
	COLOR = texture(TEXTURE, at);
	float late = 0.05 + 0.28 * (1.0 - exp(-length((UV - center) * 2.0)));
	COLOR.a = alpha * smoothstep(late, late + 0.65, dissolve);
}
