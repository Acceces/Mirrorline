class_name MapModels
extends RefCounted
## Primitive 3D models for the map (MapView, docs/map.md): planets, the Sun and its mirror swarm,
## the asteroid belt, stations, derelict mirrors, ships, the flagship, orbit lines. Placeholder art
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


## `n` small tilted flakes scattered over a flat ring: the mirror networks round the Sun and the
## asteroid belt. Networks are clumped into `arcs` patches (docs/lore.md: a patchwork swarm).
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
	for i in n:
		var a := rng.randf() * TAU
		var k := rng.randf()
		var bright := rng.randf_range(0.35, 1.0)
		if arcs > 0:
			var p: Array = patches[rng.randi() % arcs]
			a = float(p[0]) + rng.randf_range(-1.0, 1.0) * float(p[1])
			k = clampf(float(p[2]) + rng.randf_range(-0.05, 0.05), 0.0, 1.0)
			bright = float(p[3]) * rng.randf_range(0.7, 1.0)
		var r := lerpf(r0, r1, k)
		var b := Basis.from_euler(Vector3(rng.randf_range(-0.6, 0.6) - PI * 0.5, rng.randf() * TAU, 0.0)).scaled(Vector3.ONE * rng.randf_range(size.x, size.y))
		mm.set_instance_transform(i, Transform3D(b, Vector3(cos(a) * r, rng.randf_range(-thick, thick), sin(a) * r)))
		mm.set_instance_color(i, Color(col.r * bright, col.g * bright, col.b * bright))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var mat := flat(Color.WHITE)
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	return mi


## Small lit rocks drifting over a disc: the belt from inside.
static func rocks(n: int, r: float, rng: RandomNumberGenerator) -> MultiMeshInstance3D:
	var m := SphereMesh.new()
	m.radius = 0.5
	m.height = 1.0
	m.radial_segments = 7
	m.rings = 4
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m
	mm.instance_count = n
	for i in n:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * r
		var s := 0.015 + 0.075 * pow(rng.randf(), 4.0)
		var b := Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU).scaled(Vector3(s, s * rng.randf_range(0.5, 0.9), s * rng.randf_range(0.6, 1.0)))
		mm.set_instance_transform(i, Transform3D(b, Vector3(cos(a) * d, rng.randf_range(-0.5, 0.2), sin(a) * d)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _lit(Color(0.36, 0.34, 0.32))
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


## Builds hull parts (the HullDef.model_parts format, metres) with the ships' own panelled look.
static func _hull(parts: Array, scale: float) -> Node3D:
	var h := HullDef.new()
	h.model_parts.assign(parts)
	var root := Node3D.new()
	var m := ShipModelBuilder.build(h, 0)
	m.scale = Vector3.ONE * scale
	root.add_child(m)
	return root


static func _p(shape: String, size: Vector3, pos: Vector3, col: Color, more := {}) -> Dictionary:
	var d := {"shape": shape, "size": size, "pos": pos, "color": col}
	d.merge(more)
	return d


const PALE := Color(0.60, 0.59, 0.56)
const MID := Color(0.42, 0.42, 0.42)
const DEEP := Color(0.20, 0.21, 0.22)
const SIGN := Color(0.95, 0.42, 0.1)


## A habitat ring round a docking spine, with solar wings. The ring lies in the chart plane.
static func station() -> Node3D:
	var up := Vector3(90, 0, 0)
	var parts: Array = [_p("cylinder", Vector3(5, 5, 34), Vector3.ZERO, MID, {"rot": up, "segments": 16}),
		_p("cylinder", Vector3(8, 8, 9), Vector3.ZERO, PALE, {"rot": up, "segments": 16}),
		_p("cylinder", Vector3(3, 6, 5), Vector3(0, 19, 0), DEEP, {"rot": up, "segments": 12})]
	var n := 28
	for i in n:
		var a := TAU * i / n
		var at := Vector3(cos(a), 0, sin(a)) * 30.0
		var yaw := Vector3(0, -rad_to_deg(a), 0)
		parts.append(_p("box", Vector3(6.5, 5.5, 6.9), at, PALE if i % 7 != 3 else MID, {"rot": yaw}))
		if i % 2 == 0:
			parts.append(_p("box", Vector3(3.0, 1.2, 3.6), at + Vector3(0, 3.2, 0), DEEP if i % 4 == 0 else MID, {"rot": yaw}))
		if i % 7 == 3:
			parts.append(_p("box", Vector3(6.7, 0.8, 2.0), at + Vector3(0, 2.7, 0), SIGN, {"rot": yaw}))
	for i in 4:
		var a := TAU * i / 4.0
		parts.append(_p("box", Vector3(22, 2.2, 2.6), Vector3(cos(a), 0, sin(a)) * 17.0, MID, {"rot": Vector3(0, -rad_to_deg(a), 0)}))
	for sx: float in [-1.0, 1.0]:
		parts.append(_p("box", Vector3(30, 1.0, 1.4), Vector3(sx * 48, 0, 0), DEEP))
		for k in 3:
			parts.append(_p("box", Vector3(9.4, 0.5, 26), Vector3(sx * (46.0 + k * 10.2), 0, 0), Color(0.13, 0.17, 0.24)))
	return _hull(parts, 0.0062)


## A dead network's mirrors: broken panels and bent trusses adrift.
static func derelict(rng: RandomNumberGenerator) -> Node3D:
	var parts: Array = []
	for i in 13:
		var w := rng.randf_range(8.0, 25.0)
		var turn := Vector3(rng.randf_range(-45, 45), rng.randf() * 360.0, rng.randf_range(-45, 45))
		var at := Vector3(rng.randf_range(-42, 42), rng.randf_range(-9, 9), rng.randf_range(-34, 34))
		parts.append(_p("box", Vector3(w, 0.6, w * rng.randf_range(0.5, 1.0)), at, [Color(0.56, 0.57, 0.56), Color(0.36, 0.38, 0.40), Color(0.15, 0.16, 0.17)][rng.randi() % 3], {"rot": turn}))
		if i % 2 == 0:
			parts.append(_p("box", Vector3(rng.randf_range(24, 46), 1.3, 1.3), at + Vector3(0, -1.5, 0), DEEP, {"rot": turn}))
	parts.append(_p("cylinder", Vector3(4, 4, 22), Vector3(4, 0, -3), MID, {"rot": Vector3(20, 60, 0), "segments": 10}))
	return _hull(parts, 0.0062)


## Two Harrows in line, the real hull scaled down.
static func fleet() -> Node3D:
	var root := Node3D.new()
	var hull := GameDB.get_hull("harrow")
	for i in 2:
		var s := ShipModelBuilder.build(hull, 1)
		s.scale = Vector3.ONE * 0.0075
		s.position = Vector3(i * 0.2 - 0.1, 0, i * 0.24 - 0.12)
		root.add_child(s)
	return root


## The flagship, some 320 m: two long hangar hulls bridged over a spine, tanks and radiators
## aft, four drive bells, and the stowed sail as a furled ring at the bow. Nose along -Z.
static func flagship() -> Node3D:
	var parts: Array = [
		_p("box", Vector3(12, 12, 250), Vector3(0, 0, 10), DEEP),
		_p("box", Vector3(34, 16, 46), Vector3(0, 7, 22), PALE),
		_p("box", Vector3(20, 9, 26), Vector3(0, 18, 16), MID),
		_p("box", Vector3(12, 5, 10), Vector3(0, 25, 10), PALE),
		_p("box", Vector3(10, 1.4, 1.2), Vector3(0, 26, 4.6), Color(0.5, 0.9, 1.0), {"emit": 1.6}),
		_p("cylinder", Vector3(9, 14, 24), Vector3(0, 0, -124), PALE, {"segments": 12}),
		_p("cylinder", Vector3(1.0, 1.0, 34), Vector3(0, 2, -150), MID, {"segments": 6}),
		_p("cylinder", Vector3(21, 21, 26), Vector3(0, 0, 134), MID, {"segments": 16}),
		_p("cylinder", Vector3(23, 23, 5), Vector3(0, 0, 122), DEEP, {"segments": 16})]
	for sx: float in [-1.0, 1.0]:
		parts.append_array([
			_p("box", Vector3(20, 22, 128), Vector3(sx * 27, 0, -30), PALE),
			_p("box", Vector3(15, 3, 104), Vector3(sx * 27, 12, -32), MID),
			_p("box", Vector3(9, 1.5, 40), Vector3(sx * 27, 14, -56), DEEP),
			_p("box", Vector3(16, 16, 14), Vector3(sx * 27, 0, -100), MID),
			_p("box", Vector3(12, 10, 2), Vector3(sx * 27, 0, -107.5), Color(0.05, 0.05, 0.06)),
			_p("box", Vector3(20.4, 1.2, 7), Vector3(sx * 27, 11, 20), SIGN),
			_p("box", Vector3(1.0, 6, 18), Vector3(sx * 37.2, 3, -70), SIGN, {"hazard": true}),
			_p("box", Vector3(30, 7, 10), Vector3(sx * 14, 0, -72), MID),
			_p("box", Vector3(30, 7, 10), Vector3(sx * 14, 0, 26), MID),
			_p("box", Vector3(46, 1.2, 40), Vector3(sx * 38, 0, 92), Color(0.27, 0.12, 0.10)),
			_p("box", Vector3(46, 1.8, 1.6), Vector3(sx * 38, 0, 72), DEEP),
			_p("cylinder", Vector3(7, 11, 20), Vector3(sx * 11, 9, 156), DEEP, {"segments": 20, "open": true, "metal": true}),
			_p("cylinder", Vector3(7, 11, 20), Vector3(sx * 11, -9, 156), DEEP, {"segments": 20, "open": true, "metal": true})])
		for k in 4:
			parts.append(_p("cylinder", Vector3(7, 7, 26), Vector3(sx * 13, 9, 56 + k * 0.0), Color(0.55, 0.44, 0.33), {"segments": 14}) if k == 0 else _p("box", Vector3(5, 2.4, 9), Vector3(sx * 27, 14, -20 + k * 14), PALE if k % 2 == 0 else DEEP))
		parts.append(_p("cylinder", Vector3(7, 7, 26), Vector3(sx * 13, 9, 84), Color(0.55, 0.44, 0.33), {"segments": 14}))
	for i in 24:
		var a := TAU * i / 24.0
		parts.append(_p("box", Vector3(5, 7.4, 9), Vector3(cos(a) * 25.0, sin(a) * 25.0, -121), Color(0.78, 0.76, 0.70) if i % 6 else MID, {"rot": Vector3(0, 0, rad_to_deg(a))}))
	return _hull(parts, 0.0021)
