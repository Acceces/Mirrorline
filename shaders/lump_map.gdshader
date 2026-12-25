shader_type canvas_item;
render_mode unshaded, blend_disabled;
// A lumpy world's heights (map_shape) laid out by longitude and latitude, drawn once: working them out for every
// step of every line of sight cost over 20 ms with an asteroid filling the screen (LocationSky, docs/sky.md).
#include "res://shaders/map_noise.gdshaderinc"
#include "res://shaders/map_shape.gdshaderinc"

void fragment() {
	float lon = (UV.x - 0.5) * TAU;
	float down = UV.y * PI;
	COLOR = vec4(lump(vec3(sin(lon) * sin(down), cos(down), cos(lon) * sin(down))), 0.0, 0.0, 1.0);
}
