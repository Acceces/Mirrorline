// Looks up the system chart's fog (map_fog.gdshader, drawn as the outer view sees it) at a screen
// pixel, laid on the orbits' plane so it moves with the map as the view zooms.
uniform sampler2D fog : filter_linear, repeat_disable;
uniform float fog_scale = 0.0; // how many times nearer the camera is than in the outer view; 0 = no fog

// Light in rgb, how much it hides in a. The camera only ever moves straight towards Sol, the origin.
vec4 fog_at(vec2 screen_uv, mat4 projection, mat4 inv_view, vec3 cam_pos) {
	if (fog_scale <= 0.0) {
		return vec4(0.0);
	}
	vec2 tan_half = vec2(1.0 / projection[0][0], 1.0 / abs(projection[1][1]));
	mat3 cam = mat3(inv_view);
	vec3 rd = cam * vec3((screen_uv * 2.0 - 1.0) * vec2(1.0, -1.0) * tan_half, -1.0);
	vec3 at = cam_pos - rd * (cam_pos.y / rd.y);
	vec3 seen = transpose(cam) * (at - cam_pos * fog_scale);
	return texture(fog, seen.xy / -seen.z / tan_half * vec2(0.5, -0.5) + 0.5);
}
