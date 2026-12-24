// Earth after the mirrorline strike (docs/lore.md "The strike on Earth"), shared by the chart and the
// region picture so both show the same planet. The ground is real: textures built by
// tools/earth_maps.py. Needs map_noise.gdshaderinc first.
// Directions are in the planet's own frame: +Y the north pole, +Z the prime face (SolarMap.turned 0).
uniform sampler2D earth_land_map : source_color, filter_linear_mipmap, repeat_enable; // land colours
uniform sampler2D earth_relief_map : filter_linear_mipmap, repeat_enable; // slope east, slope north, land
uniform sampler2D earth_lights_map : filter_linear_mipmap, repeat_enable; // city lights

const float FACING = -98.0; // the longitude at +Z, the middle of the burn: what the map looks at when a run starts
const float TEXELS = 489.0; // texture pixels per radian

vec2 earth_uv(vec3 p) {
	return vec2(fract((atan(p.x, p.z) + radians(FACING)) / TAU + 0.5), acos(clamp(p.y, -1.0, 1.0)) / PI);
}

// The mip level for a picture this many radians of the globe per sample.
float earth_lod(float per_sample) {
	return max(log2(TEXELS * per_sample), 0.0);
}

// The burn: x the glassed line, y the ash along it, z the dead land around. The beam stood still
// while Earth turned eastwards under it, so it runs west along a line of latitude, drifting a
// little: from the Atlantic off New Jersey to the Pacific off California. `wide` thickens the line for
// small pictures.
vec3 burn(vec3 p, float wide) {
	float lon = atan(p.x, p.z);
	float lat = asin(clamp(p.y, -1.0, 1.0));
	float rough = fbm(p * 13.0 + 3.0, 5) - 0.47;
	float fine = fbm(p * 46.0, 4) - 0.47;
	float d = abs(lat - (0.665 + 0.06 * lon + 0.004 * sin(lon * 9.0)));
	float on = smoothstep(-0.50, -0.40, lon) * smoothstep(0.46, 0.44, lon);
	float line = on * smoothstep(0.0095 * wide, 0.0040 * wide, d + rough * 0.010 + fine * 0.014);
	float ash = on * smoothstep(0.075, 0.004, d + rough * 0.12 + fine * 0.08);
	float dead = smoothstep(0.30, 0.07, d + rough * 0.36) * smoothstep(-0.66, -0.42, lon) * smoothstep(0.66, 0.42, lon);
	return vec3(line, ash, dead);
}

// The burn's own light: a very faint ember red along the glass, uneven, with a trace on the ash. `b` from burn().
vec3 burn_glow(vec3 p, vec3 b, float land) {
	float uneven = 0.35 + 0.65 * smoothstep(0.36, 0.62, fbm(p * 30.0 + 17.0, 4));
	return vec3(1.0, 0.24, 0.06) * (b.x * 0.050 * uneven + b.y * b.y * 0.005) * land;
}

// Ground and sea, dried out and iced over by the years of cold that followed.
vec3 earth_ground(vec3 p, float land, vec3 b, vec3 sea, float lod) {
	float grain = fbm(p * 24.0 + 2.0, 6);
	// The source is a pale printed-map tint; deepened to what the land looks like from orbit.
	vec3 dirt = textureLod(earth_land_map, earth_uv(p), lod).rgb;
	dirt = pow(dirt, vec3(2.3, 2.1, 2.6)) * vec3(0.50, 0.46, 0.44) * (0.72 + 0.6 * grain);
	dirt = mix(vec3(dot(dirt, vec3(0.3, 0.59, 0.11))) * vec3(1.08, 1.0, 0.86), dirt, 0.52); // muted, and drier than today
	dirt = mix(dirt, vec3(0.135, 0.092, 0.062) * (0.5 + grain), b.z * 0.88);
	dirt = mix(dirt, vec3(0.52, 0.47, 0.42) * (0.45 + grain), b.y * 0.9);
	dirt = mix(dirt, vec3(0.010, 0.009, 0.010), b.x);
	// Snow further south than it used to be, and sea ice round the poles.
	float cold = abs(p.y) + (fbm(p * 7.0 + 8.0, 6) - 0.47) * 0.26;
	dirt = mix(dirt, vec3(0.60, 0.64, 0.67), smoothstep(0.86, 0.95, cold) * 0.92);
	vec3 water = mix(sea * 0.62, vec3(0.56, 0.61, 0.65), smoothstep(0.945, 0.965, cold) * 0.92);
	return mix(water, dirt, land);
}
