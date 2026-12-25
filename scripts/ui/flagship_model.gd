class_name FlagshipModel
extends RefCounted
## The flagship in 3D for its own screen (FlagshipView, docs/flagship.md): primitives merged into one mesh
## per material. Metres, nose towards -Z like every ship. From the front: the mirror sail furled along
## its mast, the command section, the turning habitat ring, the hangar with the combat ship in its
## cradle, the propellant tanks, the radiators and the drive. Placeholder art like the hulls.

## What the screen can point at: a spot on the model, and how much of it to frame (metres).
const PARTS := {
	"sail": {"at": Vector3(0, 0, -165), "reach": 80.0},
	"command": {"at": Vector3(0, 13, -74), "reach": 50.0},
	"habitat": {"at": Vector3(0, 46, -34), "reach": 72.0},
	"hangar": {"at": Vector3(24, 4, 26), "reach": 66.0},
	"radiators": {"at": Vector3(0, 58, 118), "reach": 84.0},
	"drive": {"at": Vector3(0, 12, 176), "reach": 60.0},
}
const LENGTH := 420.0
const RING_Z := -34.0
const RING_R := 44.0
## Where the combat ship sits: held on the starboard side.
const CRADLE := Vector3(25.0, 0.0, 28.0)

const HULL := Color(0.64, 0.65, 0.66)
const MID := Color(0.47, 0.48, 0.50)
const DARK := Color(0.23, 0.235, 0.25)
const WARM := Color(1.0, 0.78, 0.48)
const COOL := Color(0.5, 0.9, 1.0)

var _tools: Dictionary = {}       # material -> SurfaceTool


## The model; the meta "ring" is the node that turns about Z.
static func build(ship: HullDef) -> Node3D:
	var root := Node3D.new()
	var body := FlagshipModel.new()
	body._sail()
	body._command()
	body._spine()
	body._hangar()
	body._tanks()
	body._radiators()
	body._drive()
	body._fittings()
	body._commit(root)
	var ring := Node3D.new()
	ring.position.z = RING_Z
	var hoop := FlagshipModel.new()
	hoop._habitat()
	hoop._commit(ring)
	root.add_child(ring)
	root.set_meta("ring", ring)
	if ship:
		var craft := ShipModelBuilder.build(ship, 0)
		craft.position = CRADLE
		root.add_child(craft)
	return root


# ------------------------------------------------------------------ the parts

## Twelve mirror leaves folded round a mast like an umbrella, held by bands.
func _sail() -> void:
	_rod(Vector3(0, 0, -92), Vector3(0, 0, -224), 0.9, _metal(MID), 8)
	for i in 12:
		var a := TAU * i / 12.0
		var out := Vector3(cos(a), sin(a), 0)
		for k in 6:  # each leaf in lengths, bulging in the middle
			var z0 := -98.0 - 19.0 * k
			var r0: float = [4.4, 6.6, 7.4, 6.8, 5.2, 3.2, 1.2][k]
			var r1: float = [4.4, 6.6, 7.4, 6.8, 5.2, 3.2, 1.2][k + 1]
			var from := out * r0 + Vector3(0, 0, z0)
			var to := out * r1 + Vector3(0, 0, z0 - 19.0)
			var b := Basis.looking_at(to - from, out) * Basis(Vector3.BACK, 0.55)
			_box(Vector3((r0 + r1) * 0.30, 0.16, from.distance_to(to) + 0.1), (from + to) * 0.5, _mirror(), b)
		_rod(out * 5.2 + Vector3(0, 0, -96), out * 7.9 + Vector3(0, 0, -136), 0.16, _metal(DARK), 5)
		_rod(out * 7.9 + Vector3(0, 0, -136), out * 1.9 + Vector3(0, 0, -212), 0.16, _metal(DARK), 5)
	for band: Vector2 in [Vector2(-117, 7.3), Vector2(-136, 8.1), Vector2(-155, 7.5), Vector2(-174, 5.9), Vector2(-193, 3.9)]:
		_torus(band.y - 0.45, band.y + 0.25, Vector3(0, 0, band.x), _plate(DARK, 2.0))
	_tube(1.2, 1.9, 6, Vector3(0, 0, -215), _plate(HULL, 2.0), 12)
	_box(Vector3(0.5, 0.5, 0.5), Vector3(0, 0, -225), Fx.glow_material(Color(1.0, 0.25, 0.2), 3.0))
	_tube(6.2, 8.5, 5, Vector3(0, 0, -94), _plate(DARK, 2.5), 12)
	_tube(8.5, 8.5, 3, Vector3(0, 0, -90), _plate(MID, 2.5), 12)


func _command() -> void:
	_tube(8.6, 13.5, 13, Vector3(0, 0, -82), _plate(HULL, 3.0), 8)
	_tube(13.5, 13.5, 22, Vector3(0, 0, -64.5), _plate(HULL, 3.5), 8)
	_tube(13.5, 8.0, 7, Vector3(0, 0, -50), _plate(MID, 3.0), 8)
	for z: float in [-75.6, -53.6]:
		_tube(13.9, 13.9, 0.9, Vector3(0, 0, z), _plate(DARK, 2.0), 8)
	# The bridge on top, stepped, its windows forward.
	_box(Vector3(11, 3.2, 17), Vector3(0, 13.6, -65), _plate(MID, 2.4))
	_box(Vector3(8, 2.8, 10), Vector3(0, 16.5, -66.5), _plate(HULL, 2.0))
	_box(Vector3(6.6, 0.55, 0.3), Vector3(0, 16.9, -71.6), Fx.glow_material(COOL, 1.6))
	for s: float in [-1.0, 1.0]:
		_box(Vector3(0.3, 0.45, 5.5), Vector3(4.05 * s, 16.9, -68), Fx.glow_material(COOL, 1.2))
		_box(Vector3(1.4, 9, 18), Vector3(13.2 * s, 0, -64.5), _plate(MID, 2.6))
		_box(Vector3(0.9, 4.2, 10), Vector3(14.2 * s, 0, -65), _plate(DARK, 2.0))
		for row in 3:
			for i in 9:
				if (i * 7 + row * 5 + int(s)) % 4 != 0:
					_box(Vector3(0.2, 0.32, 0.75), Vector3(13.92 * s, 3.1 - row * 3.1, -72.6 + i * 2.0), Fx.glow_material(WARM, 0.9))
	_box(Vector3(9, 2.4, 12), Vector3(0, -13.8, -63), _plate(DARK, 2.0))
	# Dishes and whips.
	_rod(Vector3(3, 17.5, -62), Vector3(3, 27, -60), 0.16, _metal(MID), 5)
	_rod(Vector3(-2.4, 17.5, -63), Vector3(-2.4, 23, -63), 0.13, _metal(MID), 5)
	_dish(Vector3(-3, 20.4, -59), Vector3(-0.4, 0.8, -0.5), 2.6)
	_dish(Vector3(0, -18.6, -60), Vector3(0.3, -1.0, -0.3), 3.4)
	_rod(Vector3(0, -15, -60), Vector3(0, -18.6, -60), 0.35, _metal(MID), 6)


## The ring turns for weight while the ship coasts: twelve cabins on a hoop, four spokes.
func _habitat() -> void:
	_tube(6.4, 6.4, 9, Vector3.ZERO, _plate(MID, 2.2), 16)
	for z: float in [-4.8, 4.8]:
		_tube(7.0, 7.0, 1.0, Vector3(0, 0, z), _plate(DARK, 1.6), 16)
	_torus(RING_R - 1.5, RING_R + 1.5, Vector3.ZERO, _plate(DARK, 3.0))
	for i in 12:
		var a := TAU * (i + 0.5) / 12.0
		var out := Vector3(cos(a), sin(a), 0)
		var b := Basis(Vector3.BACK, a)  # x outwards
		var length := TAU * RING_R / 12.0 - 2.2
		_box(Vector3(6.2, length, 9.5), out * RING_R, _plate(HULL, 3.0), b)
		_box(Vector3(1.0, length * 0.72, 7.2), out * (RING_R + 3.4), _plate(MID, 2.2), b)
		for side: float in [-1.0, 1.0]:
			for w in 7:
				if (w * 5 + i * 3) % 7 < 5:
					_box(Vector3(0.7, 1.2, 0.2), out * (RING_R - 0.4) + b.y * (w - 3) * 2.5 + Vector3(0, 0, 4.8 * side), Fx.glow_material(WARM, 1.1), b)
	for i in 4:
		var a := TAU * i / 4.0
		var out := Vector3(cos(a), sin(a), 0)
		var b := Basis(Vector3.BACK, a)
		_box(Vector3(RING_R - 9.0, 3.0, 3.0), out * (RING_R + 2.0) * 0.5, _plate(MID, 2.4), b)
		_box(Vector3(5.0, 4.4, 5.4), out * (RING_R - 6.0), _plate(DARK, 2.0), b)
		_rod(out.rotated(Vector3.BACK, 0.16) * 6.0, out.rotated(Vector3.BACK, 0.34) * (RING_R - 1.0), 0.22, _metal(MID), 5)
		_rod(out.rotated(Vector3.BACK, -0.16) * 6.0, out.rotated(Vector3.BACK, -0.34) * (RING_R - 1.0), 0.22, _metal(MID), 5)


## The keel everything hangs on: a tube in an open square truss.
func _spine() -> void:
	_tube(4.2, 4.2, 206, Vector3(0, 0, 53), _plate(DARK, 3.0), 10)
	_truss(7.0, 64.0, 154.0, 9.0)


func _truss(half: float, z0: float, z1: float, step: float) -> void:
	var m := _metal(MID)
	var n := int((z1 - z0) / step)
	var corner := [Vector3(half, half, 0), Vector3(-half, half, 0), Vector3(-half, -half, 0), Vector3(half, -half, 0)]
	for c: Vector3 in corner:
		_rod(c + Vector3(0, 0, z0), c + Vector3(0, 0, z0 + n * step), 0.5, m, 6)
	for i in n + 1:
		var z := Vector3(0, 0, z0 + i * step)
		for k in 4:
			_rod(corner[k] + z, corner[(k + 1) % 4] + z, 0.3, m, 5)
			if i < n:
				var flip := (i + k) % 2
				_rod(corner[(k + flip) % 4] + z, corner[(k + 1 - flip) % 4] + z + Vector3(0, 0, step), 0.22, m, 5)


## A block round the spine, open at the sides: a cradle to starboard (the combat ship's) and one to port.
func _hangar() -> void:
	var z0 := -14.0
	var z1 := 64.0
	var mid := (z0 + z1) * 0.5
	var length := z1 - z0
	_box(Vector3(16, 20, length), Vector3(0, 0, mid), _plate(MID, 4.0))
	for s: float in [-1.0, 1.0]:
		# Roof and floor reaching out over the cradle, closed at both ends.
		_box(Vector3(62, 3.2, length), Vector3(0, 13.6 * s, mid), _plate(HULL, 4.5))
		_box(Vector3(40, 1.6, length * 0.8), Vector3(0, 15.8 * s, mid), _plate(MID, 3.4))
		_box(Vector3(13, 2.0, length * 0.5), Vector3(0, 17.4 * s, mid), _plate(DARK, 2.6))
		for z: float in [z0 + 1.4, z1 - 1.4]:
			_box(Vector3(62, 25, 2.8), Vector3(0, 0, z), _plate(HULL, 4.0))
		for i in 5:
			var z := lerpf(z0 + 13.0, z1 - 13.0, i / 4.0)
			_box(Vector3(1.0, 1.2, 9.0), Vector3(30.8, 11.6 * s, z), _plate(DARK, 2.0))
			for side: float in [-1.0, 1.0]:
				_box(Vector3(14, 0.35, 0.5), Vector3(20.0 * side, 11.8 * s, z), Fx.glow_material(WARM, 1.5))
		for side: float in [-1.0, 1.0]:
			_box(Vector3(0.5, 1.6, length), Vector3(31.0 * side, 13.6 * s, mid), Fx.panel_material(HULL, 2.0, true))
			for i in 7:
				_box(Vector3(0.6, 0.6, 0.3), Vector3(31.2 * side, 13.6 * s + 2.2 * s, lerpf(z0 + 4, z1 - 4, i / 6.0)), Fx.glow_material(WARM, 1.2))
		# The cradle's arms.
		for z: float in [8.0, 44.0]:
			_box(Vector3(10, 1.4, 2.2), Vector3(12.5 * s, 0, z), _plate(DARK, 1.6))
			_box(Vector3(1.4, 6.5, 2.6), Vector3(17.6 * s, 0, z), _plate(HULL, 1.6))
	_box(Vector3(9, 9, 5), Vector3(0, 0, -19), _plate(DARK, 2.4))


func _tanks() -> void:
	for i in 6:
		var a := TAU * (i + 0.5) / 6.0
		var at := Vector3(cos(a), sin(a), 0) * 16.5
		_ball(Vector3(8.0, 8.0, 8.0), at + Vector3(0, 0, 76), _plate(HULL, 4.0))
		_tube(8.0, 8.0, 14, at + Vector3(0, 0, 83), _plate(HULL, 4.0), 24)
		_ball(Vector3(8.0, 8.0, 8.0), at + Vector3(0, 0, 90), _plate(HULL, 4.0))
		for z: float in [79.0, 87.0]:
			_tube(8.25, 8.25, 1.0, at + Vector3(0, 0, z), _plate(DARK, 2.0), 24)
		_rod(at * 0.5 + Vector3(0, 0, 100), at + Vector3(0, 0, 97), 0.5, _metal(MID), 6)


## Four fins in a cross, each a row of panels on a boom.
func _radiators() -> void:
	for i in 4:
		var a := TAU * i / 4.0
		var out := Vector3(cos(a), sin(a), 0)
		var b := Basis(Vector3.BACK, a)
		for z: float in [102.0, 134.0]:
			_rod(out * 6.0 + Vector3(0, 0, z), out * 60.0 + Vector3(0, 0, z), 0.55, _metal(MID), 6)
		for k in 6:
			var r := 15.5 + k * 8.4
			_box(Vector3(7.6, 0.45, 33.0 - k * 1.6), out * r + Vector3(0, 0, 118), _hot(), b)
			for z: float in [-1.0, 1.0]:
				_box(Vector3(7.8, 0.75, 0.5), out * r + Vector3(0, 0, 118 + z * (16.6 - k * 0.8)), _metal(MID), b)
			_box(Vector3(0.35, 0.8, 33.0 - k * 1.6), out * (r + 4.0) + Vector3(0, 0, 118), _metal(DARK), b)
		_box(Vector3(0.5, 0.5, 0.5), out * 61.5 + Vector3(0, 0, 102), Fx.glow_material(Color(0.3, 1.0, 0.45) if i == 0 else Color(1.0, 0.25, 0.2), 2.5))


func _drive() -> void:
	_tube(25, 27, 2.6, Vector3(0, 0, 152), _plate(DARK, 4.0), 24)
	_tube(27, 27, 0.9, Vector3(0, 0, 153.8), _plate(MID, 3.0), 24)
	_tube(16, 12.5, 14, Vector3(0, 0, 161), _plate(MID, 3.0), 8)
	for i in 8:
		var a := TAU * i / 8.0
		var out := Vector3(cos(a), sin(a), 0)
		_rod(out * 21.0 + Vector3(0, 0, 154), out * 12.0 + Vector3(0, 0, 168), 0.6, _metal(MID), 6)
	for i in 3:
		var a := TAU * i / 3.0 + PI * 0.5
		var at := Vector3(cos(a), sin(a), 0) * 11.5
		_ball(Vector3(5.2, 5.2, 5.2), at + Vector3(0, 0, 167), _plate(HULL, 2.2))
		_tube(4.6, 4.6, 5, at + Vector3(0, 0, 171), _plate(DARK, 2.0), 20)
		# Bells in three flares.
		_tube(3.0, 5.6, 6, at + Vector3(0, 0, 176), _bell(), 32, true)
		_tube(5.6, 8.0, 8, at + Vector3(0, 0, 183), _bell(), 32, true)
		_tube(8.0, 9.2, 8, at + Vector3(0, 0, 191), _bell(), 32, true)
		for z: Vector2 in [Vector2(179, 5.7), Vector2(187, 8.1), Vector2(194.6, 9.2)]:
			_torus(z.y - 0.1, z.y + 0.5, at + Vector3(0, 0, z.x), _metal(MID))


## Point defence turrets, RCS blocks and hull lettering's lights.
func _fittings() -> void:
	for spot: Array in [[Vector3(9, 11.4, -58), Vector3.UP], [Vector3(-9, 11.4, -58), Vector3.UP], [Vector3(22, 15.4, -6), Vector3.UP], [Vector3(-22, 15.4, 56), Vector3.UP],
			[Vector3(-22, 15.4, -6), Vector3.UP], [Vector3(22, 15.4, 56), Vector3.UP], [Vector3(22, -15.4, -6), Vector3.DOWN], [Vector3(-22, -15.4, 56), Vector3.DOWN]]:
		var at: Vector3 = spot[0]
		var up: Vector3 = spot[1]
		_tube(1.9, 2.3, 1.2, at + up * 0.4, _plate(DARK, 1.4), 12, false, Basis(Vector3.RIGHT, PI * 0.5))
		_box(Vector3(2.4, 1.8, 3.2), at + up * 1.8, _plate(HULL, 1.2))
		for x: float in [-0.5, 0.5]:
			_rod(at + up * 2.0 + Vector3(x, 0, -1.2), at + up * 2.6 + Vector3(x, 0, -6.4), 0.17, _metal(DARK), 6)
	for z: float in [-46.0, 146.0]:
		var r := 8.6 if z < 0.0 else 12.0
		for i in 4:
			var out := Vector3.RIGHT.rotated(Vector3.BACK, TAU * (i + 0.5) / 4.0)
			var b := Basis(Vector3.BACK, TAU * (i + 0.5) / 4.0)
			_box(Vector3(3.6, 3.6, 4.6), out * r + Vector3(0, 0, z), _plate(DARK, 1.6), b)
			for s: float in [-1.0, 1.0]:
				_tube(0.5, 1.0, 1.6, out * (r + 0.4) + b.y * 2.4 * s + Vector3(0, 0, z), _metal(MID), 10, true, Basis(b.z, 0.0) * Basis(b.x, -PI * 0.5 * s))


# ------------------------------------------------------------------ materials

func _plate(col: Color, cell: float) -> Material:
	return Fx.panel_material(col, cell)


static var _kept: Dictionary = {}


static func _solid(key: String, col: Color, metallic: float, rough: float) -> StandardMaterial3D:
	if not _kept.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.metallic = metallic
		m.roughness = rough
		_kept[key] = m
	return _kept[key]


func _metal(col: Color) -> Material:
	return _solid("metal" + col.to_html(), col, 0.6, 0.45)


func _mirror() -> Material:
	return _solid("mirror", Color(0.86, 0.89, 0.95), 0.55, 0.42)


func _bell() -> Material:
	var m := _solid("bell", Color(0.40, 0.37, 0.35), 0.7, 0.35)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _hot() -> Material:
	var m := _solid("hot", Color(0.075, 0.062, 0.062), 0.2, 0.6)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.10, 0.05)
	m.emission_energy_multiplier = 0.035
	return m


# ------------------------------------------------------------------ shapes

func _add(mesh: Mesh, at: Transform3D, mat: Material) -> void:
	if not _tools.has(mat):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[mat] = st
	(_tools[mat] as SurfaceTool).append_from(mesh, 0, at)


func _commit(root: Node3D) -> void:
	for mat: Material in _tools:
		var mi := MeshInstance3D.new()
		mi.mesh = (_tools[mat] as SurfaceTool).commit()
		mi.material_override = mat
		if mat is StandardMaterial3D and (mat as StandardMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	_tools.clear()


func _box(dims: Vector3, at: Vector3, mat: Material, b := Basis.IDENTITY) -> void:
	var m := BoxMesh.new()
	m.size = dims
	_add(m, Transform3D(b, at), mat)


## A cylinder or cone along Z: `front` its radius towards the nose; octagons lie flat.
func _tube(front: float, back: float, length: float, at: Vector3, mat: Material, sides := 16, open := false, b := Basis.IDENTITY) -> void:
	var m := CylinderMesh.new()
	m.bottom_radius = front
	m.top_radius = back
	m.height = length
	m.radial_segments = sides
	m.rings = 1
	m.cap_top = not open
	m.cap_bottom = not open
	_add(m, Transform3D(b * Basis(Vector3.BACK, PI / sides) * Basis(Vector3.RIGHT, PI * 0.5), at), mat)


func _rod(from: Vector3, to: Vector3, r: float, mat: Material, sides := 6) -> void:
	var dir := (to - from).normalized()
	var side := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
	var m := CylinderMesh.new()
	m.bottom_radius = r
	m.top_radius = r
	m.height = from.distance_to(to)
	m.radial_segments = sides
	m.rings = 1
	_add(m, Transform3D(Basis(side, dir, side.cross(dir)), (from + to) * 0.5), mat)


func _ball(radii: Vector3, at: Vector3, mat: Material) -> void:
	var m := SphereMesh.new()
	m.radius = 1.0
	m.height = 2.0
	m.radial_segments = 24
	m.rings = 12
	_add(m, Transform3D(Basis.from_scale(radii), at), mat)


func _torus(inner: float, outer: float, at: Vector3, mat: Material) -> void:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = 72
	m.ring_segments = 10
	_add(m, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at), mat)


func _dish(at: Vector3, facing: Vector3, r: float) -> void:
	var b := Basis.looking_at(facing.normalized(), Vector3.RIGHT)
	_tube(r, 0.3, r * 0.45, at, _bell(), 20, true, b)
	_rod(at, at + facing.normalized() * r * 0.9, 0.09, _metal(MID), 5)
