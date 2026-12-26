// Pieces going round a world or Sol on the map, each at its distance's pace (docs/map.md "Movement").
uniform float pace = 0.0; // radians a second at `pace_r`
uniform float pace_r = 1.0;
uniform vec3 pole = vec3(0.0, 1.0, 0.0);
uniform vec3 centre = vec3(0.0); // the middle they go round

mat3 about(vec3 axis, float a) {
	float c = cos(a);
	float s = sin(a);
	vec3 t = axis * (1.0 - c);
	return mat3(t * axis.x + vec3(c, axis.z * s, -axis.y * s), t * axis.y + vec3(-axis.z * s, c, axis.x * s), t * axis.z + vec3(axis.y * s, -axis.x * s, c));
}

// How a piece at `from` (from the middle) has been carried by `now` seconds. All go round together; how far the
// inner ones run ahead swings slowly to and fro, or an hour of it would wind every clump into an even ring.
mat3 carried(vec3 from, float now) {
	float ahead = pow(pace_r / max(length(from), 0.001), 1.5) - 1.0;
	return about(pole, pace * (now + ahead * 90.0 * sin(now / 90.0)));
}
