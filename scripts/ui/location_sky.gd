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
## The light thrown back by a world that fills half the sky, a share of Sol's.
const SHINE := 0.16
const SHINE_COLOURS := {1: Color(0.72, 0.80, 0.88), 6: Color(1.0, 0.72, 0.45)}

var sky: Dictionary
## The map's frame turned into the scene's.
var turn := Basis.IDENTITY
## The way to Sol, in the scene.
var to_sun := Vector3.UP
var _bits: Array[ShaderMaterial] = []


## `ahead`: the way the picture looks; `sun_side`: where Sol would be best. `low`: how far the nearest world's
## edge is under the middle of the picture, `sol_aside` how far to the side Sol is when at Sol, radians.
static func create(p_sky: Dictionary, ahead: Vector3, sun_side: Vector3, low: float, sol_aside: float) -> LocationSky:
	var s := LocationSky.new()
	s.name = "LocationSky"
	s.sky = p_sky
	s._aim(ahead.normalized(), sun_side.normalized(), low, sol_aside)
	for w: Dictionary in p_sky["worlds"]:
		if SolarMap.seen_radius(w) > SMALLEST:
			s._add_world(w)
	s._add_bits()
	return s


func _aim(ahead: Vector3, sun_side: Vector3, low: float, sol_aside: float) -> void:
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


## One pixel's angle, whenever the camera's lens changes.
func set_pixel(angle: float) -> void:
	for m in _bits:
		m.set_shader_parameter("px_angle", angle)


func _add_world(w: Dictionary) -> void:
	var region: String = sky["region"]
	var id: String = w["id"]
	var b := SolarMap.body(region, id)
	var km := float(w["km"])
	var at := turn * (w["at"] as Vector3) / km
	var pole := (turn * (w["pole"] as Vector3)).normalized()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/sky_world.gdshader")
	var own := turn * SolarMap.lean(SolarMap.region(region)) * Basis(Vector3.UP, float(w["turn"]))
	for kv: Array in [["kind", b["look"]], ["col_a", b["a"]], ["col_b", b["b"]], ["seed", float(id.hash() % 600) * 0.1], ["air", b["air"] if int(b["look"]) != 0 else 0.0],
			["axis_n", pole], ["rings", id == "saturn"], ["sunlight", SolarMap.sunlight(region)], ["at", at], ["sun", to_sun], ["tilt", own],
			["town_share", SolarMap.town_lights(region, id)], ["town_seed", float(id.hash() % 500)], ["bright", 1.0 if id == "sun" else WORLD_BRIGHT]]:
		mat.set_shader_parameter(kv[0], kv[1])
	MapModels.real_ground(mat, id)
	MapModels.shape(mat, id)
	if MapModels.SHAPES.get(id, {}).has("lumps"):
		_draw_lumps(mat, id)
	mat.render_priority = -120 if w == sky["worlds"][0] else -121
	# The patch of sky it can be seen in, with its air or rings.
	var reach := {"saturn": 2.3, "sun": 2.8}.get(id, 1.35) as float
	var far := at.length()
	var wide := PI if far <= reach else asin(reach / far) + 0.01
	var mi := MeshInstance3D.new()
	mi.mesh = _patch(at / far, wide)
	mi.material_override = mat
	_show_always(mi)
	add_child(mi)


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
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["sky", region])
	if region == "mercury":
		_bits_of(MapModels.debris_ring(9000, 1.0, Vector2(0.0007, 0.0028), "sky"), at, level, false, 0.9, 9.0)
	elif region == "sun":
		_bits_of(MapModels.flakes(9000, 1.6, 7.0, 0.12, Vector2(0.002, 0.007), Color(1.15, 0.78, 0.48), rng, 90), at, level, false, 0.9, 9.0)
	elif region in SolarMap.BELT:
		var rocks := MapModels.rocks(1400, 40.0, 1.0, rng)
		# All round the place, not in the thin sheet the map shows from above.
		for mi: MultiMeshInstance3D in [rocks] + rocks.get_children():
			for i in mi.multimesh.instance_count:
				var t := mi.multimesh.get_instance_transform(i)
				t.origin.y = (t.origin.y + 0.2) * 30.0
				mi.multimesh.set_instance_transform(i, t)
		_bits_of(rocks, at, level, true, 1.7 * SolarMap.sunlight(region), 30.0)


func _bits_of(of: MultiMeshInstance3D, at: Vector3, level: Basis, solid: bool, bright: float, widest: float) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/sky_bits.gdshader")
	mat.render_priority = -110
	for kv: Array in [["sun", to_sun], ["at", at], ["solid", solid], ["bright", bright], ["widest", widest]]:
		mat.set_shader_parameter(kv[0], kv[1])
	_bits.append(mat)
	of.transform = Transform3D(level, at)
	var all: Array = [of]
	all.append_array(of.get_children())
	for mi: MultiMeshInstance3D in all:
		mi.material_override = mat
		_show_always(mi)
	add_child(of)
