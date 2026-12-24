// Real ground for the worlds that have it (Earth, the Moon, Mars): textures in assets/map/, built by
// tools/planet_maps.py and given to a shader by MapModels.real_ground.
// Directions are in the world's own frame: +Y the north pole, +Z the prime face (SolarMap.turned 0).
uniform bool real_ground = false;
uniform sampler2D land_map : source_color, filter_linear_mipmap, repeat_enable; // ground colours
uniform sampler2D relief_map : filter_linear_mipmap, repeat_enable; // slope east, slope north, land
uniform float prime_lon = 0.0; // the longitude at +Z, degrees

const float TEXELS = 489.0; // texture pixels per radian

vec2 ground_uv(vec3 p) {
	return vec2(fract((atan(p.x, p.z) + radians(prime_lon)) / TAU + 0.5), acos(clamp(p.y, -1.0, 1.0)) / PI);
}

// The mip level for a picture this many radians of the globe per sample.
float ground_lod(float per_sample) {
	return max(log2(TEXELS * per_sample), 0.0);
}

// The ground's slope eastwards and northwards, 1 the steepest stored.
vec2 ground_slope(vec3 p, float lod) {
	return (textureLod(relief_map, ground_uv(p), lod).rg - 128.0 / 255.0) * 2.0;
}

// The colour of a world without sea; `kind` as in the shaders (0 the Moon's rock, 5 Mars).
vec3 bare_ground(vec3 p, int kind, float lod) {
	vec3 c = textureLod(land_map, ground_uv(p), lod).rgb;
	return kind == 0 ? c * c * 1.15 + c * 0.10 : c * 0.85;
}
