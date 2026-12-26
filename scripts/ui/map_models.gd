class_name MapModels
extends RefCounted
## Primitive 3D models for the map (MapView, docs/map.md): planets, the Sun and its mirror swarm,
## the asteroid belt, orbit lines, and the clusters
## of flakes that stand for ships and stations. Placeholder art
## like the hulls (docs/ships.md); looks follow docs/visual_style.md (muted, thin, no glow balls).


static func body(look: int, a: Color, b: Color, radius: float, seed: float, air := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = 1.0
	m.height = 2.0
	m.radial_segments = 96
	m.rings = 48
	mi.mesh = m
	mi.scale = Vector3.ONE * radius
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/planet.gdshader")
	mat.set_shader_parameter("kind", look)
	mat.set_shader_parameter("col_a", a)
	mat.set_shader_parameter("col_b", b)
	mat.set_shader_parameter("seed", seed)
	mat.set_shader_parameter("air", air)
	mi.material_override = mat
	return mi


## The worlds with real ground (assets/map/, built by tools/planet_maps.py): body id -> the longitude
## at their prime face. The Moon's near side has to face Earth (SolarMap.turned).
const REAL_GROUND := {"earth": -98.0, "Moon": 90.0, "mars": -70.0}


## Their maps, kept once loaded: reading the Moon's again froze every way back to Earth's overview (0.2 s).
static var _ground_maps: Dictionary = {}


static func _ground_map(path: String) -> Texture2D:
	if not _ground_maps.has(path):
		_ground_maps[path] = load(path)
	return _ground_maps[path]


## Gives a planet shader (map_ground.gdshaderinc) a world's real ground, or none.
static func real_ground(mat: ShaderMaterial, body_id: String) -> void:
	mat.set_shader_parameter("real_ground", REAL_GROUND.has(body_id))
	if not REAL_GROUND.has(body_id):
		return
	var at := "res://assets/map/" + body_id.to_lower()
	mat.set_shader_parameter("prime_lon", REAL_GROUND[body_id])
	mat.set_shader_parameter("land_map", _ground_map(at + "_land.webp"))
	mat.set_shader_parameter("relief_map", _ground_map(at + "_relief.webp"))
	if body_id == "earth":
		mat.set_shader_parameter("earth_lights_map", _ground_map(at + "_lights.webp"))


## The worlds that aren't balls (map_shape.gdshaderinc), in their own radii from their real sizes:
## "axes" half their width along x, the pole and the prime face, "lumps" how uneven they are, "dent" the
## way to their one great hollow and its size (radians), "deep", the "peak" in its middle, and the "steps"
## of a mine (Psyche, 2026-12-25). Planets are flattened by their spin (radius
## at the equator); Phobos and Deimos point their long ends at Mars, Phobos with its crater Stickney.
const SHAPES := {
	"Phobos": {"axes": Vector3(1.03, 0.82, 1.17), "lumps": 0.075, "dent": Vector4(-0.755, 0.02, 0.656, 0.42), "deep": 0.13},
	"Deimos": {"axes": Vector3(0.96, 0.81, 1.24), "lumps": 0.060, "dent": Vector4(0.25, -1.0, 0.2, 0.85), "deep": 0.10},
	"belt": {"axes": Vector3(1.02, 0.943, 1.02)},
	"vesta": {"axes": Vector3(1.09, 0.88, 1.06), "lumps": 0.030, "dent": Vector4(0.10, -1.0, 0.12, 0.92), "deep": 0.10, "peak": 0.075},
	"psyche": {"axes": Vector3(1.24, 0.80, 1.06), "lumps": 0.060, "dent": Vector4(0.20, 1.0, 0.12, 0.58), "deep": 0.17, "steps": 5.0},
	"jupiter": {"axes": Vector3(1.0, 0.935, 1.0)},
	"saturn": {"axes": Vector3(1.0, 0.902, 1.0)},
	"uranus": {"axes": Vector3(1.0, 0.977, 1.0)},
	"neptune": {"axes": Vector3(1.0, 0.983, 1.0)},
}


## Gives a planet shader a world's shape, or a ball's.
static func shape(mat: ShaderMaterial, body_id: String) -> void:
	var s: Dictionary = SHAPES.get(body_id, {})
	mat.set_shader_parameter("axes", s.get("axes", Vector3.ONE))
	mat.set_shader_parameter("lumps", s.get("lumps", 0.0))
	mat.set_shader_parameter("dent", s.get("dent", Vector4.ZERO))
	mat.set_shader_parameter("dent_deep", s.get("deep", 0.0))
	mat.set_shader_parameter("dent_peak", s.get("peak", 0.0))
	mat.set_shader_parameter("dent_steps", s.get("steps", 0.0))


static func sun(radius: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	mi.mesh = m
	mi.material_override = flat(Color(5.0, 4.6, 3.9))
	return mi


static func flat(col: Color, transparent := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	if transparent:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


## `n` small tilted flakes scattered over a flat ring: the mirror networks round the Sun.
## Networks are clumped into `arcs` patches (docs/lore.md: a patchwork swarm).
static func flakes(n: int, r0: float, r1: float, thick: float, size: Vector2, col: Color, rng: RandomNumberGenerator, arcs := 0) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	mm.mesh = q
	mm.instance_count = n
	var patches: Array = []
	for i in arcs:
		patches.append([rng.randf() * TAU, rng.randf_range(0.08, 0.5), rng.randf(), rng.randf_range(0.35, 1.0)])
	# Each patch on an orbit tilted its own way, some loosely spread and a few steep (2026-12-25, user:
	# "more disorderly across the Y axis"). Its own RNG, so the rest of the picture stays the same.
	var tip := RandomNumberGenerator.new()
	tip.seed = hash([patches, r0])
	for p: Array in patches:
		p.append(_tipped(tip, 0.20 if tip.randf() < 0.75 else 0.42))
		p.append(tip.randf_range(0.6, 3.0))
	for i in n:
		var a := rng.randf() * TAU
		var k := rng.randf()
		var bright := rng.randf_range(0.35, 1.0)
		var own := 0
		if arcs > 0:
			own = rng.randi() % arcs
			var p: Array = patches[own]
			a = float(p[0]) + rng.randf_range(-1.0, 1.0) * float(p[1])
			k = clampf(float(p[2]) + rng.randf_range(-0.05, 0.05), 0.0, 1.0)
			bright = float(p[3]) * rng.randf_range(0.7, 1.0)
		var r := lerpf(r0, r1, k)
		var b := Basis.from_euler(Vector3(rng.randf_range(-0.6, 0.6) - PI * 0.5, rng.randf() * TAU, 0.0)).scaled(Vector3.ONE * rng.randf_range(size.x, size.y))
		var at := Vector3(cos(a) * r, rng.randf_range(-thick, thick), sin(a) * r)
		if arcs > 0:
			var p: Array = patches[own]
			at.y *= float(p[5])
			at = (p[4] as Basis if tip.randf() > 0.07 else _tipped(tip, 0.30)) * at  # and some strays
		mm.set_instance_transform(i, Transform3D(b, at))
		mm.set_instance_color(i, Color(col.r * bright, col.g * bright, col.b * bright))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/map_flake.gdshader")
	mi.material_override = mat
	return mi


## Sets what circles a world or Sol going round (map_orbit.gdshaderinc): `pace` radians a second at the distance
## `at`; the haze among it goes along.
static func circle(node: GeometryInstance3D, pace: float, at := 1.0, pole := Vector3.UP) -> void:
	var mat := node.material_override as ShaderMaterial
	mat.set_shader_parameter("pace", pace)
	mat.set_shader_parameter("pace_r", at)
	mat.set_shader_parameter("pole", pole)


## An orbit's plane tipped by about `lean` radians about a random line through the middle.
static func _tipped(rng: RandomNumberGenerator, lean: float) -> Basis:
	return Basis(Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU), clampf(rng.randfn(0.0, lean), -0.7, 0.7))


## Cascade debris (docs/lore.md): broken mirrors and rejected parts the runaway factories left
## behind, thrown out past Neptune into torn drifts and streamers. `n` flakes, thicker outwards,
## lit from the Sun: warm and bright at the inner edge, cold and dim farther out, with some larger
## broken panels among them.
## Kept for the run (`key`): the map is built anew after every fight and this takes a moment.
static var _debris_key := 0
static var _debris_mesh: MultiMesh


static func debris(n: int, r0: float, r1: float, key: int) -> MultiMeshInstance3D:
	if _debris_mesh == null or _debris_key != key:
		_debris_key = key
		_debris_mesh = _scatter_debris(n, r0, r1, key)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _debris_mesh
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/map_debris.gdshader")
	mi.material_override = mat
	return mi


static func _scatter_debris(n: int, r0: float, r1: float, key: int) -> MultiMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([key, "debris"])
	var drift := FastNoiseLite.new()
	drift.seed = rng.randi() % 100000
	drift.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	drift.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	drift.fractal_octaves = 3
	drift.frequency = 0.011
	drift.domain_warp_enabled = true
	drift.domain_warp_amplitude = 26.0
	drift.domain_warp_frequency = 0.012
	var lump := FastNoiseLite.new()
	lump.seed = rng.randi() % 100000
	lump.frequency = 0.016
	var pts := PackedVector3Array()
	var cols := PackedColorArray()
	var sizes := PackedFloat32Array()
	var tries := 0
	while pts.size() < n and tries < n * 12:
		tries += 1
		var a := rng.randf() * TAU
		var k := sqrt(rng.randf())
		var r := lerpf(r0, r1, k)
		# Long in the orbits' way round and narrow across it, so the drifts read as flung-off arcs.
		var ridge := drift.get_noise_3d(cos(a) * 50.0, sin(a) * 50.0, r * 4.6)
		var mass := lump.get_noise_2d(cos(a) * r, sin(a) * r)
		var fill := smoothstep(0.0, 0.30, (r - r0) / (r1 - r0))
		if rng.randf() > pow(smoothstep(0.10, 0.80, ridge * 0.95 + mass * 0.70), 1.5) * (0.35 + 0.65 * fill) + 0.006:
			continue
		var high := (r - r0) * 0.22
		pts.append(Vector3(cos(a) * r, rng.randfn(0.0, 0.5) * high * 0.5, sin(a) * r))
		var near := exp(-(r - r0) / 30.0)
		var bright := rng.randf_range(0.22, 0.75) + (1.1 if rng.randf() < 0.06 else 0.0)  # a few catch the Sun
		# Dimmer and dimmer towards the edge of the picture: the map fades out, it doesn't end.
		var c := Color(0.42, 0.56, 0.66).lerp(Color(1.35, 0.92, 0.58), near) * bright * (0.55 + 0.75 * near) * (1.0 - 0.94 * smoothstep(88.0, 132.0, r))
		cols.append(Color(c.r, c.g, c.b))
		var big := rng.randf()
		sizes.append(rng.randf_range(0.05, 0.19) if big < 0.992 else rng.randf_range(0.35, 0.8))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = QuadMesh.new()
	(mm.mesh as QuadMesh).size = Vector2.ONE
	mm.instance_count = pts.size()
	for i in pts.size():
		var b := Basis.from_euler(Vector3(rng.randf_range(-1.0, 1.0) - PI * 0.5, rng.randf() * TAU, 0.0)).scaled(Vector3(sizes[i], sizes[i] * rng.randf_range(0.4, 1.0), sizes[i]))
		mm.set_instance_transform(i, Transform3D(b, pts[i]))
		mm.set_instance_color(i, cols[i] * (0.55 if sizes[i] > 0.3 else 1.0))
	return mm


## The asteroid belt on the system chart: like the Cascade's debris, torn drifts and thin places
## rather than an even ring, thickest at `mid` and trailing off to `r0` and `r1`. Kept per run (`key`).
static var _belt_key := 0
static var _belt_meshes: Array = []  # the small rocks, then the large ones by shape


## Rocks, not flakes like the debris elsewhere (2026-12-25, user: "asteroids rather than junk"): the small
## ones are the node's own multimesh, the large ones its children.
static func belt(n: int, r0: float, mid: float, r1: float, key: int) -> MultiMeshInstance3D:
	if _belt_meshes.is_empty() or _belt_key != key:
		_belt_key = key
		_belt_meshes = _scatter_belt(n, r0, mid, r1, key)
	var mat := _stone()
	mat.set_shader_parameter("from_middle", true)
	return _stones(_belt_meshes, mat)


static func _stone() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/map_rock.gdshader")
	return mat


static func _stones(meshes: Array, mat: ShaderMaterial) -> MultiMeshInstance3D:
	var first: MultiMeshInstance3D = null
	for mm: MultiMesh in meshes:
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		if first == null:
			first = mi
		else:
			first.add_child(mi)
	return first


## Multimeshes for rocks {"at", "size", "col"}: those under `large` across share one simple shape, the
## rest get the detailed ones.
static func _rock_meshes(list: Array, large: float, rng: RandomNumberGenerator) -> Array:
	var sorted: Array = []
	for k in ROCK_SHAPES + 1:
		sorted.append([])
	for o: Dictionary in list:
		(sorted[0 if float(o["size"]) < large else 1 + rng.randi() % ROCK_SHAPES] as Array).append(o)
	var out: Array = []
	for k in sorted.size():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _rock_mesh(k)
		mm.instance_count = (sorted[k] as Array).size()
		for i in mm.instance_count:
			var o: Dictionary = sorted[k][i]
			# Longer than wide, as most are.
			var s := Vector3(1.0, rng.randf_range(0.55, 0.85), rng.randf_range(0.65, 1.0)) * float(o["size"])
			var b := Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU) * Basis.from_scale(s)
			mm.set_instance_transform(i, Transform3D(b, o["at"]))
			mm.set_instance_color(i, o["col"])
		out.append(mm)
	return out


## Dark browns and charcoal for the most part, some rust and tan (2026-12-25, user: "more dark colors, more
## browns"; mostly grey before).
const ROCK_COLOURS := [
	[0.34, Color(0.225, 0.165, 0.120)],  # dark brown
	[0.26, Color(0.140, 0.125, 0.115)],  # charcoal
	[0.20, Color(0.330, 0.215, 0.135)],  # brown
	[0.12, Color(0.290, 0.165, 0.105)],  # rust
	[0.08, Color(0.480, 0.350, 0.230)],  # tan
]


static func _rock_colour(rng: RandomNumberGenerator) -> Color:
	var pick := rng.randf()
	var col: Color = ROCK_COLOURS[0][1]
	for c: Array in ROCK_COLOURS:
		col = c[1]
		pick -= float(c[0])
		if pick < 0.0:
			break
	return col * rng.randf_range(0.75, 1.3)


static func _scatter_belt(n: int, r0: float, mid: float, r1: float, key: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([key, "belt"])
	var drift := FastNoiseLite.new()
	drift.seed = rng.randi() % 100000
	drift.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	drift.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	drift.fractal_octaves = 3
	drift.frequency = 0.011
	drift.domain_warp_enabled = true
	drift.domain_warp_amplitude = 26.0
	drift.domain_warp_frequency = 0.012
	var lump := FastNoiseLite.new()
	lump.seed = rng.randi() % 100000
	lump.frequency = 0.016
	var list: Array = []
	var tries := 0
	while list.size() < n and tries < n * 14:
		tries += 1
		var a := rng.randf() * TAU
		var r := lerpf(r0, r1, rng.randf())
		# How far out of the middle, 0 to 1 at either edge.
		var off := (r - mid) / (r1 - mid) if r > mid else (mid - r) / (mid - r0)
		# Long round the Sun and narrow across, so the drifts read as arcs of the orbit.
		var ridge := drift.get_noise_3d(cos(a) * 50.0, sin(a) * 50.0, r * 52.0)
		var mass := lump.get_noise_2d(cos(a) * r * 13.0, sin(a) * r * 13.0)
		var fill := pow(smoothstep(0.0, 0.85, ridge * 0.95 + mass * 0.75), 1.4) + 0.035
		if rng.randf() > fill * exp(-off * off * 3.2) * (1.0 - smoothstep(0.75, 1.0, off)):
			continue
		# Many small ones for each large one.
		var s := minf(0.013 * pow(maxf(rng.randf(), 1e-4), -0.36), 0.17)
		list.append({"at": Vector3(cos(a) * r, rng.randfn(0.0, 0.16), sin(a) * r), "size": s,
			"col": _rock_colour(rng) * (1.25 if s < 0.045 else 0.8)})
	return _rock_meshes(list, 0.045, rng)


## Mercury's ring (2026-12-25, user): scrap and broken mirrors from its factories (docs/lore.md, the
## Cascade), in ragged strands and clumps with a gap, from RING_IN to RING_OUT of its radii.
const RING_IN := 1.32
const RING_OUT := 2.05
static var _ring_meshes: Dictionary = {}  # kept by `key`: scattering takes a moment


static func debris_ring(n: int, radius: float, size: Vector2, key: String) -> MultiMeshInstance3D:
	if not _ring_meshes.has(key):
		if _ring_meshes.size() > 8:  # from earlier runs
			_ring_meshes.clear()
		_ring_meshes[key] = _scatter_ring(n, radius, size, key)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/map_ring.gdshader")
	mat.set_shader_parameter("body_r", radius)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _ring_meshes[key]
	mi.material_override = mat
	return mi


static func _scatter_ring(n: int, radius: float, size: Vector2, key: String) -> MultiMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = key.hash()
	var strand := FastNoiseLite.new()
	strand.seed = rng.randi() % 100000
	strand.frequency = 0.09
	var clump := FastNoiseLite.new()
	clump.seed = rng.randi() % 100000
	clump.frequency = 0.02
	var rise := FastNoiseLite.new()
	rise.seed = rng.randi() % 100000
	rise.frequency = 0.012
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = QuadMesh.new()
	(mm.mesh as QuadMesh).size = Vector2.ONE
	mm.instance_count = n
	var made := 0
	var tries := 0
	while made < n and tries < n * 12:
		tries += 1
		var a := rng.randf() * TAU
		var k := rng.randf()
		# Strands run round the world, a little out of true; clumps are long pieces of them.
		var s := strand.get_noise_3d(k * 110.0, cos(a) * 5.0, sin(a) * 5.0)
		var c := clump.get_noise_3d(cos(a) * 60.0, sin(a) * 60.0, k * 60.0)
		var fill := smoothstep(-0.25, 0.45, s) * (0.45 + 0.55 * smoothstep(-0.3, 0.35, c)) * smoothstep(0.0, 0.08, k) * smoothstep(1.0, 0.7, k)
		if absf(k - 0.56) < 0.035:
			fill *= 0.06
		if rng.randf() > fill + 0.015:
			continue
		var big := rng.randf()
		var w := rng.randf_range(size.x, size.y) * (1.0 if big < 0.985 else rng.randf_range(2.0, 3.2))
		var bright := rng.randf_range(0.20, 0.62) + (0.9 if rng.randf() < 0.05 else 0.0)  # a few catch the Sun
		var col := Color(0.92, 0.82, 0.70) * bright * (0.7 if big >= 0.985 else 1.0)
		var b := Basis.from_euler(Vector3(rng.randf_range(-1.0, 1.0) - PI * 0.5, rng.randf() * TAU, 0.0)).scaled(Vector3(w, w * rng.randf_range(0.4, 1.0), w))
		var r := lerpf(RING_IN, RING_OUT, k) * radius
		# Out of level (2026-12-25, user): every strand leans its own way and wanders up and down, some
		# stretches are spread thick, and strays cross at steep angles.
		var lift := rise.get_noise_3d(cos(a) * 45.0, sin(a) * 45.0, k * 130.0) * 0.55 + rng.randfn(0.0, 0.012 + 0.075 * smoothstep(0.0, 0.5, clump.get_noise_3d(sin(a) * 50.0, k * 40.0, cos(a) * 50.0)))
		var at := Vector3(cos(a), lift, sin(a)).normalized() * r
		if rng.randf() < 0.08:
			at = _tipped(rng, 0.38) * at
		mm.set_instance_transform(made, Transform3D(b, at))
		mm.set_instance_color(made, Color(col.r, col.g, col.b))
		made += 1
	mm.visible_instance_count = made
	return mm


## Faint fog lying among scattered pieces (the belt, the swarm; 2026-12-25, user), thick where they are:
## map_haze.gdshader. Without `among` it lies evenly. The map of where they are is
## kept under `key`.
static var _haze_maps: Dictionary = {}


static func haze(among: MultiMesh, reach: float, grain: float, strength: float, near: Color, far: Color, seed_at: float, key: String) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/map_haze.gdshader")
	mat.render_priority = -1  # under the orbits' lines
	if among:
		if not _haze_maps.has(key):
			if _haze_maps.size() > 8:  # from earlier runs
				_haze_maps.clear()
			_haze_maps[key] = _thickness(among, reach)
		mat.set_shader_parameter("thick", _haze_maps[key])
	for kv: Array in [["reach", reach], ["grain", grain], ["strength", strength], ["seed", seed_at],
			["near_col", Vector3(near.r, near.g, near.b)], ["far_col", Vector3(far.r, far.g, far.b)]]:
		mat.set_shader_parameter(kv[0], kv[1])
	var mi := MeshInstance3D.new()
	mi.mesh = PlaneMesh.new()
	(mi.mesh as PlaneMesh).size = Vector2.ONE * reach * 2.0
	mi.material_override = mat
	return mi


## How densely the pieces lie over a square `reach` to each side, blurred; the thickest tenth is 1.
static func _thickness(mm: MultiMesh, reach: float) -> Texture2D:
	const N := 96
	var grid := PackedFloat32Array()
	grid.resize(N * N)
	for i in (mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count):
		var o := mm.get_instance_transform(i).origin
		var x := int((o.x / reach * 0.5 + 0.5) * N)
		var y := int((o.z / reach * 0.5 + 0.5) * N)
		if x > 0 and y > 0 and x < N - 1 and y < N - 1:
			grid[y * N + x] += 1.0
	for step: int in [1, N, 1, N, 1, N, 1, N, 1, N]:
		var soft := grid.duplicate()
		for i in range(N, N * N - N):
			soft[i] = grid[i] * 0.5 + (grid[i - step] + grid[i + step]) * 0.25
		grid = soft
	var filled := Array(grid).filter(func(v: float) -> bool: return v > 0.05)
	filled.sort()
	var top: float = filled[filled.size() * 9 / 10] if not filled.is_empty() else 1.0
	var img := Image.create(N, N, false, Image.FORMAT_RF)
	for i in N * N:
		img.set_pixel(i % N, i / N, Color(minf(grid[i] / top, 1.3), 0, 0))
	return ImageTexture.create_from_image(img)


## Rocks drifting over a disc of radius `r`: the belt from inside, round a world of radius `clear`.
static func rocks(n: int, r: float, clear: float, rng: RandomNumberGenerator, fine := 0.05) -> MultiMeshInstance3D:
	var list: Array = []
	for i in n:
		var a := rng.randf() * TAU
		var s := minf(0.024 * pow(maxf(rng.randf(), 1e-4), -0.50), 0.42)
		var d := lerpf(clear * 1.25 + s, r, sqrt(rng.randf()))
		list.append({"at": Vector3(cos(a) * d, rng.randf_range(-0.6, 0.2), sin(a) * d), "size": s, "col": _rock_colour(rng)})
	var mat := _stone()
	mat.set_shader_parameter("body_r", clear)
	mat.set_shader_parameter("shade", 0.13)
	return _stones(_rock_meshes(list, fine, rng), mat)


const ROCK_SHAPES := 5
static var _rock_shapes: Dictionary = {}


## A stone half a unit in radius: 0 a simple one for specks, else a lumpy one with a few craters
## dented into it.
static func _rock_mesh(kind: int) -> ArrayMesh:
	if _rock_shapes.has(kind):
		return _rock_shapes[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + kind
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 7 if kind == 0 else 40
	ball.rings = 3 if kind == 0 else 22
	var bumps := FastNoiseLite.new()
	bumps.seed = 5 + kind
	bumps.frequency = 0.5
	bumps.fractal_octaves = 3
	bumps.fractal_gain = 0.25
	var pits: Array = []
	for i in 0 if kind == 0 else 9:
		var way := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		pits.append([way, rng.randf_range(0.16, 0.30) if i > 0 else rng.randf_range(0.5, 0.75)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for v: Vector3 in ball.get_faces():
		var u := v.normalized()
		var h := 0.42 * bumps.get_noise_3dv(u * 1.5)
		for p: Array in pits:
			var d: float = u.angle_to(p[0]) / float(p[1])
			h += float(p[1]) * (0.20 * (smoothstep(0.0, 1.0, d) - 1.0) + 0.07 * exp(-pow((d - 1.0) * 4.0, 2.0)))
		st.add_vertex(v * (1.0 + h))
	st.generate_normals()
	_rock_shapes[kind] = st.commit()
	return _rock_shapes[kind]


## A soft light, brightest in the middle, always facing the camera.
static func glow(radius: float, col: Color) -> MeshInstance3D:
	var fade := Gradient.new()
	fade.set_color(0, col)
	fade.set_color(1, Color.BLACK)
	var tex := GradientTexture2D.new()
	tex.gradient = fade
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var mi := MeshInstance3D.new()
	var m := QuadMesh.new()
	m.size = Vector2.ONE * radius * 2.0
	mi.mesh = m
	var mat := flat(Color.WHITE, true)
	mat.albedo_texture = tex
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mi.material_override = mat
	return mi


## A thin circle in the chart plane.
static func orbit(radius: float, col: Color) -> MeshInstance3D:
	var pts := PackedVector3Array()
	var n := 256
	for i in n + 1:
		var a := TAU * i / n
		pts.append(Vector3(cos(a) * radius, 0, sin(a) * radius))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pts
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_LINE_STRIP, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = flat(col, true)
	return mi


## Saturn's rings: flat bands with gaps.
static func rings(radius: float) -> Node3D:
	var root := Node3D.new()
	for band: Array in [[1.28, 1.50, 0.22], [1.53, 1.92, 0.55], [2.0, 2.2, 0.35]]:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		var pts := PackedVector3Array()
		for i in 129:
			var a := TAU * i / 128.0
			pts.append(Vector3(cos(a), 0, sin(a)) * radius * float(band[0]))
			pts.append(Vector3(cos(a), 0, sin(a)) * radius * float(band[1]))
		arr[Mesh.ARRAY_VERTEX] = pts
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arr)
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = flat(Color(0.66, 0.60, 0.48, float(band[2])), true)
		root.add_child(mi)
	return root


static func _lit(col: Color, glow := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.75
	mat.metallic = 0.2
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = glow
	return mat


## What ships and stations are from this far off, made like the Sun's mirror swarm (2026-12-24,
## user): loose clusters of glinting flakes in the chart plane, each kind with its own faint shape
## round a point of light. Noses along -Z.
const GLINT := Color(1.35, 1.12, 0.86)
const COLD := Color(0.95, 1.12, 1.25)


## A patchy ring turning round its light, with a thinner one inside.
static func station(rng: RandomNumberGenerator) -> Node3D:
	var pts: Array = []
	var gap := rng.randf() * TAU
	while pts.size() < 150:
		var a := rng.randf() * TAU
		# Arcs of more and fewer mirrors, like the networks' patches.
		if rng.randf() > 0.35 + 0.65 * absf(sin(a * 1.5 + gap)):
			continue
		var r := 0.165 + rng.randf_range(-0.012, 0.012) if rng.randf() < 0.8 else 0.085 + rng.randf_range(-0.008, 0.008)
		pts.append([Vector3(cos(a) * r, rng.randf_range(-0.008, 0.008), sin(a) * r), rng.randf_range(0.35, 1.0)])
	return _cluster(pts, GLINT, rng, [Vector3.ZERO], 1.0)


## A dead network: a dim, ragged drift in a few clumps, and no light.
static func derelict(rng: RandomNumberGenerator) -> Node3D:
	var pts: Array = []
	for c in 5:
		var at := Vector3(rng.randf_range(-0.16, 0.16), 0, rng.randf_range(-0.12, 0.12))
		for i in rng.randi_range(12, 26):
			pts.append([at + Vector3(rng.randfn(0.0, 0.035), rng.randfn(0.0, 0.012), rng.randfn(0.0, 0.03)), rng.randf_range(0.18, 0.55)])
	return _cluster(pts, Color(0.95, 0.88, 0.80), rng, [], 1.0)


## A convoy: a loose file of ships, each a short dart of flakes, the escort leading.
static func fleet(rng: RandomNumberGenerator) -> Node3D:
	var pts: Array = []
	var ships: Array = []
	for i in 5:
		var at := Vector3(rng.randf_range(0.025, 0.06) * (1.0 if i % 2 else -1.0) * (0.0 if i == 0 else 1.0), 0, -0.19 + i * 0.095)
		ships.append(at)
		pts.append_array(_dart(at, 0.12 if i == 0 else 0.085, 0.012, 26 if i == 0 else 15, rng))
	return _cluster(pts, GLINT, rng, ships, 0.55, 0.65)


## The flagship: one longer, colder dart, so it stands out from everything else.
static func flagship(rng: RandomNumberGenerator) -> Node3D:
	return _cluster(_dart(Vector3.ZERO, 0.36, 0.028, 110, rng), COLD, rng, [Vector3.ZERO], 0.95, 0.65)


## Flakes packed at the nose of a dart and thinning out behind it.
static func _dart(at: Vector3, length: float, width: float, n: int, rng: RandomNumberGenerator) -> Array:
	var pts: Array = []
	for i in n:
		var k := pow(rng.randf(), 1.25)
		var w := width * (0.35 + 1.1 * k)
		pts.append([at + Vector3(rng.randf_range(-w, w), rng.randf_range(-0.006, 0.006), length * (k - 0.3)), rng.randf_range(0.5, 1.0) * (1.0 - 0.75 * k)])
	return pts


## Flakes at `pts` ([position, brightness] each), plus points of light at `lights`.
static func _cluster(pts: Array, col: Color, rng: RandomNumberGenerator, lights: Array, light_size: float, grain := 0.85) -> Node3D:
	var root := Node3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = QuadMesh.new()
	(mm.mesh as QuadMesh).size = Vector2.ONE
	mm.instance_count = pts.size()
	for i in pts.size():
		var b := Basis.from_euler(Vector3(rng.randf_range(-0.6, 0.6) - PI * 0.5, rng.randf() * TAU, 0.0)).scaled(Vector3.ONE * rng.randf_range(0.007, 0.018) * grain)
		mm.set_instance_transform(i, Transform3D(b, pts[i][0]))
		var k: float = pts[i][1]
		mm.set_instance_color(i, Color(col.r * k, col.g * k, col.b * k))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var mat := flat(Color.WHITE)
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	root.add_child(mi)
	for at: Vector3 in lights:
		var l := MeshInstance3D.new()
		var m := SphereMesh.new()
		m.radius = 0.017 * light_size
		m.height = m.radius * 2.0
		m.radial_segments = 12
		m.rings = 6
		l.mesh = m
		l.position = at
		l.material_override = flat(Color(col.r * 1.5, col.g * 1.5, col.b * 1.5))
		root.add_child(l)
	return root
