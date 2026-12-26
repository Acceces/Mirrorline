// How a world is turned, for the map's close-ups and the sky (map_world, map_sun).
uniform float seed = 0.0;
uniform vec3 axis_n = vec3(0.0, 0.64, 0.77); // the body's axis, in the picture's frame like `sun`: its bands and rings
uniform float turn = 0.0; // how far the body has turned about its axis, radians eastwards

// The body's own frame seen from the camera: poles on its axis, turned by `turn`.
mat3 body_frame() {
	vec3 ay = normalize(axis_n);
	vec3 ax = normalize(cross(ay, vec3(0.0, 0.0, 1.0)));
	vec3 az = cross(ax, ay);
	return mat3(ax * cos(turn) - az * sin(turn), ay, ax * sin(turn) + az * cos(turn));
}
