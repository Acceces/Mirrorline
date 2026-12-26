class_name LocationSky
extends Node3D
## The sky at a place on the map (docs/sky.md): Sol where it really is and as large as it looks from there, the
## worlds near the place in true size, phase and turn, and what drifts round them. Shared by the battle and the
## flagship's screen. Presentation only: built from SolarMap.sky_at's data, which a battle's config carries.
##
## The place's directions are true to each other; which way the whole of it is turned is free, so `aim`
## turns it to put the nearest world where the picture wants it and Sol as near as it can to its usual side.

## Worlds smaller than this in the sky are left out, radians.
const SMALLEST := 0.0004
## Sol's radius seen from Earth's distance, radians.
const SUN_RADIUS := 0.00465
## How far the light's strength follows SolarMap.sunlight: ships have to stay readable at Neptune.
const LIGHT_FOLLOWS := 0.4
## How bright worlds are beside the ships in front of them.
const WORLD_BRIGHT := 0.8
## City lights beside the map's.
const TOWN_BRIGHT := 8.0
## The light thrown back by a world that fills half the sky, a share of Sol's.
const SHINE := 0.16
## How fast the grain of Sol's face moves: far faster than the real one, still slow.
const BOILING := 0.12
## How far beside the middle of the picture debris and asteroids pass, radians round the world.
const ASLANT := 0.05
## Parallax (set_viewpoint): the most the eye can move among the debris, a share of its height over the nearest world plus
## SWAY_LOW of that world's radii; the most a small world shifts, radians; the flight in metres that takes either half way.
const SWAY := 0.1
const SWAY_LOW := 0.3
const SWAY_WORLD := 0.03
const SWAY_HALF := 3000.0
## Worlds that look larger than SWAY_LARGEST (radius, radians), and the nearest, are the horizon: they shift less.
const SWAY_HORIZON := 0.015
const SWAY_LARGEST := 0.06
const SHINE_COLOURS := {1: Color(0.72, 0.80, 0.88), 6: Color(1.0, 0.72, 0.45)}

var sky: Dictionary
## The map's frame turned into the scene's.
var turn := Basis.IDENTITY
## The way to Sol, in the scene.
var to_sun := Vector3.UP
## The way the picture looks.
var _ahead := Vector3.FORWARD
var _bits: Array[ShaderMaterial] = []
## What the parallax moves: {mat, at, node}; for worlds also `most`, how far they shift; dust has no node.
var _movers: Array[Dictionary] = []
var _eye := Vector3.ZERO
## Sol's mirrors, kept: scattering them takes a moment.
static var _swarm: Array[MultiMesh] = []


## `ahead`: the way the picture looks; `sun_side`: where Sol would be best. `low`: how far the nearest world's
## edge is under the middle of the picture, `sol_aside` how far to the side Sol is when at Sol, radians.
## `dusk`: how high Sol stands (sine) at the edge of a settled world there.
static func create(p_sky: Dictionary, ahead: Vector3, sun_side: Vector3, low: float, sol_aside: float, dusk: float) -> LocationSky:
	var s := LocationSky.new()
	s.name = "LocationSky"
	s.sky = p_sky
	s._aim(ahead.normalized(), sun_side.normalized(), low, sol_aside, dusk)
	for w: Dictionary in p_sky["worlds"]:
		if SolarMap.seen_radius(w) > SMALLEST:
			s._add_world(w)
	s._add_bits()
	return s


func _aim(ahead: Vector3, sun_side: Vector3, low: float, sol_aside: float, dusk: float) -> void:
	_ahead = ahead
	var near: Dictionary = sky["worlds"][0]
	var from_w := (near["at"] as Vector3).normalized()
	var from_s: Vector3 = sky["sun"]
	var right := ahead.cross(Vector3.UP).normalized()
	var to_w := ahead.rotated(right, -(SolarMap.seen_radius(near) + low))
	if sky["region"] == "sun":
		# Sol to one side, or every ship would be a dark shape before it.
		to_w = ahead.rotated(Vector3.UP, signf(right.dot(sun_side)) * -sol_aside).rotated(ahead, 0.25)
		sun_side = Vector3.UP
		from_s = SolarMap.lean(SolarMap.region("sun")) * Vector3.UP
	elif sky.get("edge", Vector3.ZERO) != Vector3.ZERO and near["id"] == "saturn":
		# The stretch of the edge with its rings behind it, wherever Sol stands there: turning further would lose them.
		sun_side = right.cross(ahead)
		from_s = sky["edge"]
	elif sky.get("edge", Vector3.ZERO) != Vector3.ZERO:
		sun_side = right.cross(ahead)
		# The cities' stretch of the edge, turned a little round the world to where Sol is as high as wanted.
		var off := INF
		for i in range(-60, 61):
			var up := (sky["edge"] as Vector3).rotated(from_w, i * 0.01)
			if absf(up.dot(sky["sun"]) - dusk) < off:
				off = absf(up.dot(sky["sun"]) - dusk)
				from_s = up
	elif SolarMap.settled(sky["region"], near["id"]):
		sun_side = _dusk(to_w, right.cross(ahead), from_w.angle_to(from_s), sun_side, dusk)
	turn = _frame(to_w, sun_side) * _frame(from_w, from_s).transposed()
	if sky["region"] != "sun":
		# Flattened or lumpy, its edge is a little lower on this side than a ball's.
		turn = Basis(right, SolarMap.seen_radius(near) - _edge(near, ahead)) * turn
	to_sun = (turn * (sky["sun"] as Vector3)).normalized()


## How far a world's edge is from its middle on the side of `ahead`, radians.
func _edge(w: Dictionary, ahead: Vector3) -> float:
	var at := turn * (w["at"] as Vector3) / float(w["km"])
	var own := turn * SolarMap.lean(SolarMap.region(sky["region"])) * Basis(Vector3.UP, float(w["turn"]))
	var axes: Vector3 = MapModels.SHAPES.get(w["id"], {}).get("axes", Vector3.ONE)
	var o := (-at * own) / axes
	var mid := at.normalized()
	var side := mid.cross(ahead).normalized()
	var inside := 0.0
	var outside := PI * 0.5
	for i in 20:
		var a := (inside + outside) * 0.5
		var d := (mid.rotated(side, a) * own) / axes
		if o.dot(d) < 0.0 and pow(o.dot(d), 2.0) >= d.length_squared() * (o.length_squared() - 1.0):
			inside = a
		else:
			outside = a
	return inside


## Where Sol has to be for night to fall just short of the world's edge in the middle of the picture, with its city
## lights before the edge: `up` is the way up there, `apart` the angle between Sol and the world's middle `to_w`.
static func _dusk(to_w: Vector3, up: Vector3, apart: float, sun_side: Vector3, dusk: float) -> Vector3:
	var out := sun_side
	var best := INF
	var side := to_w.cross(up).normalized()
	for i in 180:
		var way := to_w.rotated(side.rotated(to_w, TAU * i / 180.0), apart)
		var off := absf(way.dot(up) - dusk) - way.dot(sun_side) * 0.05
		if off < best:
			best = off
			out = way
	return out


static func _frame(a: Vector3, b: Vector3) -> Basis:
	var side := a.cross(b)
	if side.length() < 0.001:
		side = a.cross(Vector3.UP if absf(a.y) < 0.9 else Vector3.RIGHT)
	side = side.normalized()
	return Basis(a, side, a.cross(side))


## Points `light` from Sol and gives it the strength it has here; tells the star sky how large Sol looks.
func light_with(light: DirectionalLight3D, stars: ShaderMaterial) -> void:
	light.basis = Basis.looking_at(-to_sun, Vector3.UP if absf(to_sun.y) < 0.99 else Vector3.RIGHT)
	var at_sol: bool = sky["region"] == "sun"
	light.light_energy *= pow(SolarMap.sunlight(sky["region"]) if not at_sol else 1.4, LIGHT_FOLLOWS)
	if at_sol:
		light.light_color = Color(1.0, 0.88, 0.74)
	# Sol itself is one of the worlds there.
	stars.set_shader_parameter("sun_radius", 0.0 if at_sol else SUN_RADIUS / float(sky["au"]))
	_add_shine(light)


## The nearest world's own light on the ships: the lit part of it that is seen, by how much of the sky it fills.
func _add_shine(light: DirectionalLight3D) -> void:
	var w: Dictionary = sky["worlds"][0]
	if sky["region"] == "sun":
		return
	var way := (turn * (w["at"] as Vector3)).normalized()
	var phase := 0.5 - 0.5 * way.dot(to_sun)
	var b := SolarMap.body(sky["region"], w["id"])
	var shine := DirectionalLight3D.new()
	shine.name = "Shine"
	shine.light_energy = light.light_energy * SHINE * pow(sin(SolarMap.seen_radius(w)), 2.0) * 2.0 * phase
	shine.light_color = SHINE_COLOURS.get(int(b["look"]), (b["a"] as Color).lerp(Color.WHITE, 0.45))
	shine.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	shine.light_specular = 0.0
	shine.shadow_enabled = false
	shine.basis = Basis.looking_at(-way, Vector3.UP if absf(way.y) < 0.99 else Vector3.RIGHT)
	add_child(shine)


## How bright the sky is towards `dir`, 0 to 1: Sol's face and the glow round it when at Sol, the lit side of a world.
func brightness(dir: Vector3) -> float:
	var out := 0.0
	for w: Dictionary in sky["worlds"]:
		var at := turn * (w["at"] as Vector3) / float(w["km"])
		var ahead := at.dot(dir)
		if ahead <= 0.0:
			continue
		var near := dir * ahead - at
		var r := near.length()
		if w["id"] == "sun":
			out = maxf(out, 1.0 - smoothstep(1.02, 1.35, r))
		elif r < 1.0:
			var up := near - dir * sqrt(1.0 - r * r)
			var b := SolarMap.body(sky["region"], w["id"])
			var pale := ((b["a"] as Color).get_luminance() + (b["b"] as Color).get_luminance()) * 0.5
			out = maxf(out, clampf(maxf(up.dot(to_sun), 0.0) * SolarMap.sunlight(sky["region"]) * (0.35 + pale) * 1.6, 0.0, 1.0))
	return out


## One pixel's angle, whenever the camera's lens changes.
func set_pixel(angle: float) -> void:
	for m in _bits:
		m.set_shader_parameter("px_angle", angle)


## The replay's free camera has flown `moved` metres: worlds and debris shift against the stars (2026-12-26,
## user). What fills the view shifts least, or the view seems to turn.
func set_viewpoint(moved: Vector3) -> void:
	var eye := moved / (moved.length() + SWAY_HALF)
	if eye.is_equal_approx(_eye):
		return
	_eye = eye
	var near: Dictionary = sky["worlds"][0]
	var high := (near["at"] as Vector3).length() / float(near["km"]) - 1.0
	for m in _movers:
		var from: Vector3 = m["at"]
		# Debris and dust go with the world they circle.
		var at := (from.normalized() - eye * float(m.get("most", SWAY_HORIZON))).normalized() * from.length()
		(m["mat"] as ShaderMaterial).set_shader_parameter("at", at)
		if m.has("most"):
			(m["node"] as Node3D).basis = Basis(Quaternion(from.normalized(), at.normalized()))
		elif m.has("node"):
			(m["node"] as Node3D).position = at - eye * SWAY * (maxf(high, 0.0) + SWAY_LOW)


## How wide a patch shows something `reach` radii large from `far`, radians.
static func _width(reach: float, far: float) -> float:
	return PI if far <= reach else asin(reach / far) + 0.01


func _add_world(w: Dictionary) -> void:
	var region: String = sky["region"]
	var id: String = w["id"]
	var b := SolarMap.body(region, id)
	var km := float(w["km"])
	var at := turn * (w["at"] as Vector3) / km
	var pole := (turn * (w["pole"] as Vector3)).normalized()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/sky_sol.gdshader" if id == "sun" else "res://shaders/sky_world.gdshader")
	var own := turn * SolarMap.lean(SolarMap.region(region)) * Basis(Vector3.UP, float(w["turn"]))
	for kv: Array in [["kind", b["look"]], ["col_a", b["a"]], ["col_b", b["b"]], ["seed", float(id.hash() % 600) * 0.1], ["air", b["air"] if int(b["look"]) != 0 else 0.0],
			["axis_n", pole], ["rings", id == "saturn"], ["sunlight", SolarMap.sunlight(region)], ["at", at], ["sun", to_sun], ["tilt", own],
			["town_share", SolarMap.town_lights(region, id)], ["town_seed", float(id.hash() % 500)], ["dusk", 0.17], ["town_bright", TOWN_BRIGHT], ["bright", 1.0 if id == "sun" else WORLD_BRIGHT], ["boiling", BOILING]]:
		mat.set_shader_parameter(kv[0], kv[1])
	MapModels.real_ground(mat, id)
	MapModels.shape(mat, id)
	if MapModels.SHAPES.get(id, {}).has("lumps"):
		_draw_lumps(mat, id)
	mat.render_priority = -120 if w == sky["worlds"][0] else -121
	# The patch of sky it can be seen in, with its air or rings.
	var reach := {"saturn": 2.3, "sun": 2.8}.get(id, 1.35) as float
	var far := at.length()
	var mi := MeshInstance3D.new()
	mi.mesh = _patch(at / far, _width(reach, far))
	mi.material_override = mat
	_show_always(mi)
	add_child(mi)
	var small: bool = w != sky["worlds"][0] and SolarMap.seen_radius(w) < SWAY_LARGEST
	_movers.append({"mat": mat, "node": mi, "at": at, "most": SWAY_WORLD if small else SWAY_HORIZON})


## Draws the picture of a lumpy world's heights that its shader reads.
func _draw_lumps(mat: ShaderMaterial, id: String) -> void:
	var port := SubViewport.new()
	port.size = Vector2i(2048, 1024)
	port.disable_3d = true
	port.use_hdr_2d = true
	port.render_target_update_mode = SubViewport.UPDATE_ONCE
	var all := ColorRect.new()
	all.size = Vector2(port.size)
	var draw := ShaderMaterial.new()
	draw.shader = load("res://shaders/lump_map.gdshader")
	MapModels.shape(draw, id)
	all.material = draw
	port.add_child(all)
	add_child(port)
	mat.set_shader_parameter("lump_map", port.get_texture())
	mat.set_shader_parameter("lump_known", true)


## Not lit, and drawn from anywhere: the shaders put it round the camera.
static func _show_always(mi: GeometryInstance3D) -> void:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3.ONE * -1e7, Vector3.ONE * 2e7)


## A round patch of the unit ball about `mid`, `wide` radians to its edge.
static func _patch(mid: Vector3, wide: float) -> ArrayMesh:
	const AROUND := 48
	var rows := clampi(ceili(wide / 0.08), 2, 40)
	var side := mid.cross(Vector3.UP if absf(mid.y) < 0.9 else Vector3.RIGHT).normalized()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rows + 1:
		# Reaching a little past, as its straight edges cut inside the circle.
		var a := minf(wide * 1.01, PI) * i / rows
		for k in AROUND + 1:
			st.add_vertex(mid * cos(a) + side.rotated(mid, TAU * k / AROUND) * sin(a))
	for i in rows:
		for k in AROUND:
			var n := i * (AROUND + 1) + k
			for j: int in [n, n + 1, n + AROUND + 1, n + 1, n + AROUND + 2, n + AROUND + 1]:
				st.add_index(j)
	return st.commit()


## What circles here besides worlds: Mercury's debris, Sol's mirrors, the belt's rocks.
func _add_bits() -> void:
	var region: String = sky["region"]
	var near: Dictionary = sky["worlds"][0]
	if near["id"] != region:
		return
	var at := turn * (near["at"] as Vector3) / float(near["km"])
	var level := turn * SolarMap.lean(SolarMap.region(region))
	if region != "sun":
		# Laid through the picture, a little aslant, whichever way the place looks: over the cities as well, and never so
		# that a fight at Mercury or in the belt sees none of it. They have no plane that anything else shows.
		var pole := at.cross(_ahead).normalized().rotated(at.normalized(), ASLANT)
		level = Basis(pole.cross(at.normalized()), pole, -at.normalized())
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["sky", region])
	if region == "mercury":
		var debris := MapModels.debris_ring(26000, 1.0, Vector2(0.0009, 0.0040), "sky")
		if not debris.multimesh.has_meta("flat"):
			# Flatter than the map's, or from within there would be a piece here and there instead of a ring.
			debris.multimesh.set_meta("flat", true)
			_flatten(debris.multimesh, 0.4)
		_bits_of(debris, at, level, false, 1.1, 9.0)
		_add_veil(at, level.y, SolarMap.RINGS[region], Color(0.50, 0.42, 0.33), 0.10, 14.0)
	elif region == "sun":
		# Whole networks of them, and loose ones between.
		if _swarm.is_empty():
			for one: Array in [[16000, 90], [12000, 0]]:
				var made := MapModels.flakes(one[0], 1.6, 7.0, 0.14, Vector2(0.003, 0.010), Color(1.15, 0.78, 0.48), rng, one[1])
				_swarm.append(made.multimesh)
				made.free()
		for mm: MultiMesh in _swarm:
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			_bits_of(mi, at, level, false, 1.1, 9.0)
		_add_veil(at, level.y, SolarMap.RINGS[region], Color(0.42, 0.25, 0.13), 0.04, 11.0)
	elif region in SolarMap.BELT:
		var rocks := MapModels.rocks(5000, 14.0, 1.0, rng, 0.12)
		# A thicker sheet than the map shows from above.
		for mi: MultiMeshInstance3D in [rocks] + rocks.get_children():
			_flatten(mi.multimesh, 2.5, 0.2)
		_bits_of(rocks, at, level, true, 1.7 * SolarMap.sunlight(region), 30.0)
		_add_veil(at, level.y, [0.0, 14.0, 0.8], Color(0.20, 0.16, 0.12), 0.03, 9.0)


## Tells a shader the shape of the nearest world, which hides what is behind it.
func _occlude(mat: ShaderMaterial) -> void:
	var w: Dictionary = sky["worlds"][0]
	mat.set_shader_parameter("axes", MapModels.SHAPES.get(w["id"], {}).get("axes", Vector3.ONE))
	mat.set_shader_parameter("tilt", turn * SolarMap.lean(SolarMap.region(sky["region"])) * Basis(Vector3.UP, float(w["turn"])))


## Moves its pieces `by` times as far out of their plane, after lifting them `lift`.
static func _flatten(mm: MultiMesh, by: float, lift := 0.0) -> void:
	for i in mm.instance_count:
		var t := mm.get_instance_transform(i)
		t.origin.y = (t.origin.y + lift) * by
		mm.set_instance_transform(i, t)


## The dust among them: `ring` from, to and how thick.
func _add_veil(at: Vector3, pole: Vector3, ring: Array, tint: Color, dense: float, strands: float) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/sky_veil.gdshader")
	mat.render_priority = -125
	for kv: Array in [["at", at], ["sun", to_sun], ["pole", pole.normalized()], ["tint", Vector3(tint.r, tint.g, tint.b)], ["inner", ring[0]], ["outer", ring[1]],
			["thick", ring[2]], ["dense", dense], ["strands", strands], ["shaded", ring[1] > 3.0 and ring[0] > 0.0]]:
		mat.set_shader_parameter(kv[0], kv[1])
	var mi := MeshInstance3D.new()
	mi.mesh = _patch(at.normalized(), PI)
	mi.material_override = mat
	_show_always(mi)
	add_child(mi)
	_movers.append({"mat": mat, "at": at})


func _bits_of(of: MultiMeshInstance3D, at: Vector3, level: Basis, solid: bool, bright: float, widest: float) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/sky_bits.gdshader")
	mat.render_priority = -110
	for kv: Array in [["sun", to_sun], ["at", at], ["solid", solid], ["bright", bright], ["shaded", at.length() > 2.0], ["widest", widest]]:
		mat.set_shader_parameter(kv[0], kv[1])
	_occlude(mat)
	_bits.append(mat)
	of.transform = Transform3D(level, at)
	var all: Array = [of]
	all.append_array(of.get_children())
	for mi: MultiMeshInstance3D in all:
		mi.material_override = mat
		_show_always(mi)
	add_child(of)
	_movers.append({"mat": mat, "node": of, "at": at})
