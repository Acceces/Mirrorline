class_name PostFx
extends RefCounted
## Post-processing grades (docs/visual_style.md "Moods"): every place on the map gives the picture its own mood, whether
## or not its world is in sight; empty space keeps BASELINE (user, 2026-12-09). Each sets the
## Environment's tonemap, colour adjustment and glow, and a colour grade: what black, middle grey and white
## turn into. Black is lifted a little towards the place's colour, so that even an empty sky has it.

const BASELINE := {"exposure": 1.1, "contrast": 1.12, "saturation": 0.85, "glow": 0.6, "bloom": 0.0, "threshold": 1.2}

## By region id, and by the name of a moon that has one of its own.
const MOODS := {
	# Hot and bleached.
	"sun": {"exposure": 1.25, "contrast": 1.16, "saturation": 0.92, "glow": 0.9, "bloom": 0.03, "threshold": 1.1,
		"grade": [Color(0.050, 0.022, 0.006), Color(0.62, 0.49, 0.35), Color(1.0, 0.95, 0.82)]},
	# Glaring light, hard shadows, colours burnt out.
	"mercury": {"exposure": 1.30, "contrast": 1.32, "saturation": 0.55, "glow": 0.8, "bloom": 0.01, "threshold": 1.0,
		"grade": [Color(0.020, 0.016, 0.012), Color(0.56, 0.52, 0.45), Color(1.0, 0.98, 0.92)]},
	# Sulphur yellow, soft.
	"venus": {"exposure": 0.92, "contrast": 1.08, "saturation": 0.75, "glow": 0.9, "bloom": 0.04, "threshold": 1.0,
		"grade": [Color(0.040, 0.030, 0.010), Color(0.59, 0.52, 0.36), Color(1.0, 0.95, 0.78)]},
	# Cold blue-grey.
	"earth": {"exposure": 1.08, "contrast": 1.12, "saturation": 0.85, "glow": 0.7, "bloom": 0.02, "threshold": 1.1,
		"grade": [Color(0.006, 0.018, 0.034), Color(0.43, 0.50, 0.57), Color(0.93, 0.98, 1.0)]},
	# No air and no colour.
	"Moon": {"exposure": 1.15, "contrast": 1.34, "saturation": 0.30, "glow": 0.5, "bloom": 0.0, "threshold": 1.2,
		"grade": [Color(0.010, 0.011, 0.013), Color(0.49, 0.50, 0.51), Color(1.0, 1.0, 1.0)]},
	# Rust and dust.
	"mars": {"exposure": 1.05, "contrast": 1.10, "saturation": 0.95, "glow": 0.7, "bloom": 0.03, "threshold": 1.1,
		"grade": [Color(0.040, 0.016, 0.009), Color(0.60, 0.46, 0.38), Color(1.0, 0.91, 0.82)]},
	# The belt: pale and dry, dirty green, dark bronze.
	"vesta": {"exposure": 1.12, "contrast": 1.20, "saturation": 0.60, "glow": 0.5, "bloom": 0.0, "threshold": 1.2,
		"grade": [Color(0.018, 0.017, 0.013), Color(0.53, 0.51, 0.46), Color(1.0, 0.98, 0.93)]},
	"belt": {"exposure": 1.02, "contrast": 1.18, "saturation": 0.60, "glow": 0.5, "bloom": 0.0, "threshold": 1.2,
		"grade": [Color(0.012, 0.018, 0.015), Color(0.46, 0.50, 0.45), Color(0.95, 0.98, 0.92)]},
	"psyche": {"exposure": 1.05, "contrast": 1.28, "saturation": 0.80, "glow": 0.6, "bloom": 0.0, "threshold": 1.1,
		"grade": [Color(0.026, 0.015, 0.008), Color(0.55, 0.47, 0.37), Color(1.0, 0.93, 0.82)]},
	# Jupiter's glow: warm orange, amber bloom (from the first experiment, 2026-12-09).
	"jupiter": {"exposure": 1.05, "contrast": 1.15, "saturation": 0.95, "glow": 0.8, "bloom": 0.04, "threshold": 1.05,
		"grade": [Color(0.034, 0.017, 0.007), Color(0.60, 0.46, 0.30), Color(1.0, 0.90, 0.76)]},
	# Sulphur over orange, stronger.
	"Io": {"exposure": 1.10, "contrast": 1.22, "saturation": 1.05, "glow": 0.8, "bloom": 0.03, "threshold": 1.05,
		"grade": [Color(0.034, 0.026, 0.004), Color(0.60, 0.53, 0.28), Color(1.0, 0.96, 0.72)]},
	# Ice under a warm planet.
	"Europa": {"exposure": 1.12, "contrast": 1.18, "saturation": 0.70, "glow": 0.7, "bloom": 0.02, "threshold": 1.1,
		"grade": [Color(0.014, 0.018, 0.024), Color(0.50, 0.51, 0.52), Color(1.0, 0.97, 0.92)]},
	# Pale gold, soft.
	"saturn": {"exposure": 1.10, "contrast": 1.05, "saturation": 0.78, "glow": 0.9, "bloom": 0.04, "threshold": 1.0,
		"grade": [Color(0.028, 0.022, 0.012), Color(0.57, 0.51, 0.39), Color(1.0, 0.96, 0.84)]},
	# Thick orange haze.
	"Titan": {"exposure": 1.05, "contrast": 0.98, "saturation": 0.90, "glow": 1.0, "bloom": 0.07, "threshold": 0.95,
		"grade": [Color(0.055, 0.030, 0.008), Color(0.61, 0.48, 0.27), Color(1.0, 0.88, 0.66)]},
	# Cold sea green, flat.
	"uranus": {"exposure": 1.05, "contrast": 1.02, "saturation": 0.70, "glow": 0.8, "bloom": 0.03, "threshold": 1.05,
		"grade": [Color(0.008, 0.028, 0.030), Color(0.40, 0.52, 0.53), Color(0.88, 1.0, 0.99)]},
	# Dark deep blue.
	"neptune": {"exposure": 0.98, "contrast": 1.24, "saturation": 0.75, "glow": 0.8, "bloom": 0.02, "threshold": 1.05,
		"grade": [Color(0.006, 0.013, 0.042), Color(0.36, 0.45, 0.60), Color(0.86, 0.93, 1.0)]},
	# The same dark with a rosy ice light.
	"Triton": {"exposure": 1.05, "contrast": 1.22, "saturation": 0.75, "glow": 0.7, "bloom": 0.02, "threshold": 1.05,
		"grade": [Color(0.020, 0.012, 0.034), Color(0.49, 0.44, 0.54), Color(0.98, 0.93, 1.0)]},
}


## The mood of a place with this sky (SolarMap.sky_at); without one, empty space.
static func mood(sky: Dictionary) -> Dictionary:
	if sky.is_empty():
		return BASELINE
	var near: String = sky["worlds"][0]["id"]
	return MOODS.get(near, MOODS.get(sky["region"], BASELINE))


static func apply(env: Environment, p: Dictionary) -> void:
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = p["exposure"]
	env.adjustment_enabled = true
	env.adjustment_contrast = p["contrast"]
	env.adjustment_saturation = p["saturation"]
	env.adjustment_color_correction = _grade_texture(p["grade"]) if p.has("grade") else null
	env.glow_enabled = true
	env.glow_intensity = p["glow"]
	env.glow_bloom = p["bloom"]
	env.glow_hdr_threshold = p["threshold"]
	for i in 7:
		env.set_glow_level(i, 1.0 if i in [2, 4] or (i == 3 and float(p["bloom"]) > 0.0) else 0.0)


## A 1D colour-correction texture: each output channel looked up by its input value, through
## the points (0, mid, 1).
static func _grade_texture(pts: Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray(pts)
	var t := GradientTexture1D.new()
	t.gradient = g
	t.width = 1024
	return t
