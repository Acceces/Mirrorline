class_name FlagshipModel
extends RefCounted
## The flagship in 3D for its own screen (FlagshipView, docs/flagship.md): 1400 m of angular armour blocks,
## 23 times the length of the Harrow (user, 2026-12-26). Built from primitives and lofted blocks merged into one
## mesh per material, small things (windows, clutter) as one MultiMesh per material. Metres, nose towards -Z like
## every ship. From the front: the prow with the mirror sail stowed in it, the command block, the turning
## habitat drum, the main hull with its hangar bays, the tanks between the radiators, the drive block.
## Placeholder art like the hulls.

## The modules the screen can show: `at` where the whole ship's picture marks it, and its own shot (FlagshipView):
## the point looked at, how much of it to frame (metres), the way the camera stands and its lens (degrees).
const PARTS := {
	"sail": {"at": Vector3(0, 40, -560), "look": Vector3(0, 0, -545), "reach": 190.0, "yaw": 0.95, "pitch": 0.24, "fov": 7.0},
	"command": {"at": Vector3(0, 92, -325), "look": Vector3(0, 28, -322), "reach": 135.0, "yaw": 0.62, "pitch": 0.20, "fov": 5.5},
	"habitat": {"at": Vector3(0, 98, -205), "look": Vector3(0, 6, -205), "reach": 140.0, "yaw": 1.22, "pitch": 0.26, "fov": 6.0},
	"hangar": {"at": Vector3(86, 0, 22), "look": Vector3(75, 2, 61), "reach": 62.0, "yaw": 1.55, "pitch": 0.10, "fov": 3.5},
	"radiators": {"at": Vector3(150, 40, 385), "look": Vector3(70, 10, 385), "reach": 215.0, "yaw": 1.05, "pitch": 0.52, "fov": 7.0},
	"drive": {"at": Vector3(0, 78, 560), "look": Vector3(0, 0, 610), "reach": 185.0, "yaw": 2.42, "pitch": 0.20, "fov": 6.0},
}
const LENGTH := 1400.0
const RING_Z := -205.0
const RING_R := 82.0
## The main hull: half its width and height, its ends, and its bays along each side.
const WIDE := 86.0
const HIGH := 62.0
const HULL_Z0 := -150.0
const HULL_Z1 := 280.0
const BAYS := 5
const BAY := (HULL_Z1 - HULL_Z0) / BAYS
## Open bays, by side (1 starboard); the others have their doors shut.
const OPEN := {1: [1, 2], -1: [1, 3]}
## Where the combat ship sits: in the third bay on the starboard side.
const CRADLE := Vector3(58.0, 0.0, HULL_Z0 + BAY * 2.5)

const HULL := Color(0.64, 0.65, 0.66)
const MID := Color(0.47, 0.48, 0.50)
const DARK := Color(0.23, 0.235, 0.25)
const PIT := Color(0.10, 0.105, 0.115)
const BAND := Color(0.72, 0.40, 0.10)
const WARM := Color(1.0, 0.78, 0.48)
const COOL := Color(0.5, 0.9, 1.0)
const RED := Color(1.0, 0.25, 0.2)

var _tools: Dictionary = {}       # material -> SurfaceTool
var _bits: Dictionary = {}        # material -> Array of Transform3D, unit boxes
var _lamps: Array[Vector3] = []
var _rng := RandomNumberGenerator.new()


## A finished one to copy, held by ShaderWarmth: building it takes 0.2 s.
static var ready_made: Node3D


## The model; the meta "ring" is the node that turns about Z.
static func build(ship: HullDef) -> Node3D:
	var root: Node3D = ready_made.duplicate() if is_instance_valid(ready_made) else assemble()
	root.visible = true
	root.set_meta("ring", root.get_node("Ring"))
	if ship:
		var craft := ShipModelBuilder.build(ship, 0)
		craft.position = CRADLE
		root.add_child(craft)
	return root


## The ship without a craft in its hangar.
static func assemble() -> Node3D:
	var root := Node3D.new()
	var body := FlagshipModel.new()
	body._rng.seed = 51
	body._sail()
	body._command()
	body._hull()
	body._bays()
	body._belly()
	body._tanks()
	body._radiators()
	body._drive()
	body._fittings()
	body._commit(root)
	for side: int in OPEN:
		for i in BAYS:
			if not i in OPEN[side]:
				root.add_child(ShipModelBuilder._marking({"text": str(i + 1), "size": Vector3(13, 0, 0), "color": Color(0.80, 0.80, 0.77),
					"pos": Vector3((WIDE + 4.4) * side, 16, HULL_Z0 + BAY * (i + 0.5) + 20.0 * side), "rot": Vector3(0, 90 * side, 0)}))
	var ring := Node3D.new()
	ring.name = "Ring"
	ring.position.z = RING_Z
	var drum := FlagshipModel.new()
	drum._rng.seed = 7
	drum._habitat()
	drum._commit(ring)
	root.add_child(ring)
	return root


# ------------------------------------------------------------------ the parts

## The mirrors folded into stacks of sheets, held between four long armoured jaws.
func _sail() -> void:
	# Lying flat, so that the gaps between the jaws show their edges.
	for i in 19:
		var y := (i - 9) * 4.0
		var short := absf(i - 9.0) * 4.0 + (i % 3) * 5.0
		_box(Vector3(82 - absf(i - 9.0) * 1.5, 1.5, 236.0 - short), Vector3(0, y, -522 + short * 0.5), _mirror())
		_bit(Vector3(84 - absf(i - 9.0) * 1.5, 2.6, 5), Vector3(0, y, -516), _metal_flat(DARK))
	_block([[-690, 7, 7, 2], [-400, 12, 12, 3]], _plate(DARK, 8.0))
	for s: float in [-1.0, 1.0]:
		_block([[-688, 13, 6, 3, 17 * s], [-640, 30, 10, 5, 32 * s], [-560, 46, 13, 6, 45 * s], [-400, 56, 15, 7, 49 * s]], _plate(HULL, 15.0))
		_block([[-628, 14, 4, 2, 42 * s], [-560, 28, 6, 3, 58 * s], [-425, 32, 7, 3, 64 * s], [-412, 26, 4, 2, 62 * s]], _plate(MID, 11.0))
		# The side jaws are narrow: the sheets show above and below them.
		_block([[-650, 5, 7, 2, 0, 29 * s], [-570, 8, 13, 4, 0, 44 * s], [-400, 10, 17, 5, 0, 52 * s]], _plate(MID, 12.0))
		_block([[-560, 3, 7, 2, 0, 53 * s], [-420, 4, 10, 2, 0, 63 * s]], _plate(HULL, 9.0))
		_clutter(Transform3D(Basis(Vector3(0, 0, 1), Vector3(1, 0, 0) * s, Vector3(0, 1, 0) * s), Vector3(0, 70 * s, -490)), Vector2(110, 40), 50, 4.0)
	# Ribs over the jaws, and hatches along them.
	for z: float in [-590.0, -530.0, -468.0]:
		var k := clampf((z + 640.0) / 80.0, 0.0, 1.0)
		var j := clampf((z + 560.0) / 160.0, 0.0, 1.0)
		var w := lerpf(lerpf(30, 46, k), 56, j) + 1.6
		var h := lerpf(lerpf(10, 13, k), 15, j) + 1.4
		var y := lerpf(lerpf(32, 45, k), 49, j)
		for s: float in [-1.0, 1.0]:
			_block([[z - 4, w - 0.6, h, 7, y * s], [z + 4, w, h, 7, y * s]], _plate(DARK, 6.0))
	for s: float in [-1.0, 1.0]:
		for x: float in [-1.0, 1.0]:
			_slab([Vector2(-46, -8), Vector2(-34, -11), Vector2(40, -11), Vector2(40, 7), Vector2(32, 11), Vector2(-46, 11)], 5, 2, Transform3D(Basis(Vector3.BACK, Vector3(0, s, 0).cross(Vector3.BACK), Vector3(0, s, 0)), Vector3(41 * x, 63 * s, -434)), _plate(HULL, 9.0))
	for z: float in [-612.0, -548.0, -484.0, -424.0]:
		var w := lerpf(33.0, 55.0, clampf((z + 640.0) / 190.0, 0.0, 1.0))
		var h := lerpf(30.0, 46.0, clampf((z + 640.0) / 190.0, 0.0, 1.0))
		for s: float in [-1.0, 1.0]:
			_box(Vector3(7, h * 2.0, 9), Vector3(w * s * 0.94, 0, z), _plate(DARK, 5.0))
			_box(Vector3(w * 1.8, 6, 9), Vector3(0, h * 0.78 * s, z), _plate(DARK, 5.0))
	_block([[-402, 58, 46, 14], [-384, 58, 46, 14]], _plate(DARK, 9.0))
	_rod(Vector3(0, 0, -688), Vector3(0, 0, -704), 1.4, _metal(MID))
	_bit(Vector3(2, 2, 2), Vector3(0, 0, -705), Fx.glow_material(RED, 3.0))


## A head broader than the prow, with cheeks of armour and the bridge stepped up on top.
func _command() -> void:
	_block([[-388, 64, 48, 18], [-362, 84, 58, 22], [-290, 88, 60, 22], [-262, 72, 52, 18]], _plate(HULL, 17.0))
	_block([[-264, 60, 46, 18], [-240, 56, 44, 18]], _plate(DARK, 9.0))
	for s: float in [-1.0, 1.0]:
		var side := Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(1, 0, 0) * s)
		_slab([Vector2(-58, -10), Vector2(-40, -36), Vector2(30, -36), Vector2(46, -18), Vector2(46, 24), Vector2(24, 36), Vector2(-44, 36), Vector2(-58, 18)], 11, 5, Transform3D(side, Vector3(82 * s, 0, -326)), _plate(MID, 13.0))
		_slab([Vector2(-34, -14), Vector2(-24, -24), Vector2(22, -24), Vector2(22, 4), Vector2(12, 14), Vector2(-34, 14)], 6, 3, Transform3D(side, Vector3(92 * s, -4, -330)), _plate(HULL, 10.0))
		_box(Vector3(1.0, 3.0, 40), Vector3(98.4 * s, 4.5, -334), _solid("band", BAND, 0.1, 0.6))
		_windows(Transform3D(side, Vector3(93.4 * s, 25, -330)), Vector2(76, 11), 3, 26, 0.55)
		_windows(Transform3D(side, Vector3(93.4 * s, -30, -326)), Vector2(56, 5), 2, 18, 0.45)
		_clutter(Transform3D(side, Vector3(90 * s, 0, -276)), Vector2(18, 60), 24, 4.0)
	# The bridge.
	_block([[-372, 26, 4, 3, 61], [-350, 40, 12, 6, 68], [-284, 42, 13, 6, 69], [-272, 34, 8, 4, 66]], _plate(MID, 11.0))
	_block([[-352, 20, 4, 3, 81], [-338, 27, 9, 5, 88], [-296, 28, 10, 5, 89], [-286, 22, 7, 4, 87]], _plate(HULL, 9.0))
	_block([[-336, 13, 3, 2, 97], [-326, 17, 6, 3, 102], [-300, 17, 6, 3, 102]], _plate(MID, 6.0))
	for i in 9:
		_bit(Vector3(3.0, 1.7, 0.6), Vector3((i - 4) * 3.5, 103, -327.6), Fx.glow_material(COOL, 1.6))
	for s: float in [-1.0, 1.0]:
		var side := Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(1, 0, 0) * s)
		for i in 6:
			_bit(Vector3(0.6, 1.7, 3.0), Vector3(17.2 * s, 103, -322 + i * 3.6), Fx.glow_material(COOL, 1.2))
		_windows(Transform3D(side, Vector3(28.2 * s, 89, -316)), Vector2(34, 8), 3, 14, 0.6)
		_windows(Transform3D(side, Vector3(42.2 * s, 69, -317)), Vector2(58, 9), 3, 24, 0.6)
		# Wings of the tower, carrying the dishes.
		_box(Vector3(26, 4, 15), Vector3(40 * s, 92, -304), _plate(DARK, 6.0))
		_dish(Vector3(50 * s, 98, -304), Vector3(0.35 * s, 0.75, -0.5), 9.0)
	_whips(Vector3(0, 108, -306), 5, 30.0)
	_whips(Vector3(-20, 98, -290), 3, 20.0)
	# The chin, with the main dish under it.
	_block([[-372, 30, 4, 3, -60], [-352, 44, 10, 5, -66], [-296, 44, 10, 5, -66], [-280, 34, 5, 3, -61]], _plate(DARK, 10.0))
	_dish(Vector3(0, -86, -325), Vector3(0.15, -1.0, -0.35), 16.0)
	_rod(Vector3(0, -74, -325), Vector3(0, -86, -325), 2.2, _metal(MID))


## The drum turns for weight while the ship coasts: a belt of sixteen cabins between two collars.
func _habitat() -> void:
	_tube(54, 54, 84, Vector3.ZERO, _plate(PIT, 10.0), 32)
	var n := 16
	for i in n:
		var a := TAU * (i + 0.5) / n
		var out := Vector3(cos(a), sin(a), 0)
		var b := Basis(Vector3.BACK, a)  # x outwards
		var wide := TAU * RING_R / n - 3.0
		# Across the drum, along the ship, outwards.
		var face := Basis(b.y, Vector3.BACK, b.x)
		_box(Vector3(24, wide - 5.0, 62), out * (RING_R - 11.0), _plate(DARK, 8.0), b)
		var w := wide * 0.5
		_slab([Vector2(-w, -25), Vector2(-w + 5, -31), Vector2(w - 5, -31), Vector2(w, -25), Vector2(w, 25), Vector2(w - 5, 31), Vector2(-w + 5, 31), Vector2(-w, 25)], 9, 4, Transform3D(face, out * RING_R), _plate(HULL if i % 4 != 1 else MID, 9.0))
		if i % 2 == 0:
			_box(Vector3(3.0, wide * 0.5, 34), out * (RING_R + 10.0), _plate(MID, 6.0), b)
			_scatter(Transform3D(face, out * (RING_R + 11.6)), Vector2(wide * 0.44, 30), 7, 2.2)
		else:
			_windows(Transform3D(face, out * (RING_R + 9.2)), Vector2(wide * 0.55, 42), 14, 5, 0.6)
		for end: float in [-1.0, 1.0]:
			_box(Vector3(12, 7, 7), out * (RING_R - 6.0) + Vector3(0, 0, 34 * end), _plate(MID, 4.0), b)
			_rod(out * 54.0 + Vector3(0, 0, 36 * end), out * (RING_R - 2.0) + Vector3(0, 0, 31 * end), 1.5, _metal(MID))


## Two thick decks over a keel, the bays between them, everything outside in layered plates.
func _hull() -> void:
	var mid := (HULL_Z0 + HULL_Z1) * 0.5
	var length := HULL_Z1 - HULL_Z0
	_block([[-172, 60, 48, 18], [HULL_Z0 + 2, 60, 48, 18]], _plate(DARK, 9.0))
	_box(Vector3(46, 80, length - 4), Vector3(0, 0, mid), _plate(DARK, 10.0))
	for s: float in [-1.0, 1.0]:
		# The decks: flat towards the bays, chamfered outside.
		_deck(s, HULL_Z0, HULL_Z1)
		# Long rails over them, with a trench of machinery between.
		for x: float in [-1.0, 1.0]:
			_block([[HULL_Z0 + 8, 13, 3, 2, (HIGH + 1) * s, 31 * x], [HULL_Z0 + 26, 17, 7, 3, (HIGH + 5) * s, 31 * x], [HULL_Z1 - 30, 17, 7, 3, (HIGH + 5) * s, 31 * x], [HULL_Z1 - 10, 13, 3, 2, (HIGH + 1) * s, 31 * x]], _plate(HULL, 14.0))
			for k in 4:
				var z := HULL_Z0 + 70.0 + k * 96.0
				_box(Vector3(24, 3, 54), Vector3(31 * x, (HIGH + 13) * s, z), _plate(MID, 9.0))
		_clutter(Transform3D(Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, s, 0)), Vector3(0, HIGH * s, mid)), Vector2(length - 40, 24), 90, 5.0)
		for x: float in [-1.0, 1.0]:
			# Plates on the cut edges, leaving gaps.
			var out := Vector3(x * 18.0, s * 24.0, 0).normalized()
			var lie := Basis(Vector3.BACK, out.cross(Vector3.BACK), out)
			for k in 4:
				var half: float = [92.0, 118.0, 78.0, 84.0][k] * 0.5
				var at := Vector3(x * 73.5, s * 52.5, HULL_Z0 + [62.0, 176.0, 284.0, 376.0][k])
				_slab([Vector2(-half, -9), Vector2(-half + 9, -12), Vector2(half, -12), Vector2(half, 6), Vector2(half - 9, 12), Vector2(-half, 12)], 5, 2, Transform3D(lie, at), _plate([HULL, MID, HULL, DARK][k], 12.0))
	for z: float in [HULL_Z0 + 5, HULL_Z1 - 5]:
		_block([[z - 5, WIDE - 2, HIGH - 2, 24], [z + 5, WIDE - 2, HIGH - 2, 24]], _plate(MID, 11.0))
	for z: float in [HULL_Z0 + 14, HULL_Z1 - 14]:
		_hoop(z, 2.6)
	for i in range(1, BAYS):
		var z := HULL_Z0 + BAY * i
		_block([[z - 3, WIDE + 1.2, HIGH + 1.4, 24.5], [z + 3, WIDE + 1.2, HIGH + 1.4, 24.5]], _plate(DARK, 7.0))
	# Panels, vents and hatches along the decks' edges and roofs.
	for s: float in [-1.0, 1.0]:
		for x: float in [-1.0, 1.0]:
			_scatter(Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(x, 0, 0)), Vector3(WIDE * x, 40.5 * s, mid)), Vector2(length - 30, 5), 46, 2.4)
			_scatter(Transform3D(Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, s, 0)), Vector3(55 * x, HIGH * s, mid)), Vector2(length - 40, 11), 40, 3.2)
			_scatter(Transform3D(Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, s, 0)), Vector3(31 * x, (HIGH + 12) * s, mid)), Vector2(length - 60, 24), 40, 2.6)


## One deck: a wide block whose outer corners are cut off.
func _deck(s: float, z0: float, z1: float) -> void:
	var pts := PackedVector2Array([Vector2(WIDE, 36), Vector2(WIDE, 44), Vector2(WIDE - 24, HIGH), Vector2(-WIDE + 24, HIGH), Vector2(-WIDE, 44), Vector2(-WIDE, 36)])
	if s < 0.0:
		var under := PackedVector2Array()
		for i in range(pts.size() - 1, -1, -1):
			under.append(Vector2(pts[i].x, -pts[i].y))
		pts = under
	_loft([pts, pts], [z0, z1], _plate(HULL, 18.0))


## A painted band round the main hull, a hand off its plates.
func _hoop(z: float, wide: float) -> void:
	_block([[z - wide * 0.5, WIDE + 0.5, HIGH + 0.5, 24.3], [z + wide * 0.5, WIDE + 0.5, HIGH + 0.5, 24.3]], _solid("band", BAND, 0.1, 0.6))


func _bays() -> void:
	for i in BAYS + 1:
		var z := HULL_Z0 + BAY * i
		if i > 0 and i < BAYS:
			for s: float in [-1.0, 1.0]:
				_box(Vector3(WIDE - 22, 74, 7), Vector3((WIDE + 22) * 0.5 * s, 0, z), _plate(MID, 9.0))
				_box(Vector3(5, 74, 13), Vector3((WIDE - 1.0) * s, 0, z), _plate(HULL, 8.0))
				_box(Vector3(4, 90, 7), Vector3((WIDE + 1.5) * s, 0, z), _plate(DARK, 6.0))
	for side: int in OPEN:
		var s := float(side)
		var face := Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(1, 0, 0) * s)
		for i in BAYS:
			var z := HULL_Z0 + BAY * (i + 0.5)
			if not i in OPEN[side]:
				# Doors in two leaves, meeting on a slant.
				_box(Vector3(4, 72, BAY - 8), Vector3((WIDE - 5) * s, 0, z), _plate(DARK, 8.0))
				_slab([Vector2(-36, -33), Vector2(10, -33), Vector2(-4, 33), Vector2(-36, 33)], 7, 3, Transform3D(face, Vector3((WIDE - 3) * s, 0, z)), _plate(HULL, 12.0))
				_slab([Vector2(13, -33), Vector2(36, -33), Vector2(36, 33), Vector2(-1, 33)], 7, 3, Transform3D(face, Vector3((WIDE - 3) * s, 0, z)), _plate(MID, 12.0))
				_scatter(Transform3D(face, Vector3((WIDE + 4) * s, -20, z)), Vector2(56, 14), 9, 3.0)
				continue
			# Open: lit from strips along the roof, machinery on the back wall.
			var back := Transform3D(face, Vector3(23 * s, 0, z))
			_scatter(back, Vector2(BAY - 14, 62), 46, 5.0)
			_windows(Transform3D(face, Vector3(24.5 * s, 24, z)), Vector2(56, 7), 2, 18, 0.7)
			for e: float in [-1.0, 1.0]:
				for x: float in [40.0, 60.0, 78.0]:
					_bit(Vector3(1.4, 0.8, BAY - 20), Vector3(x * s, 35.6 * e, z), Fx.glow_material(WARM, 1.5))
				for k in 12:
					_bit(Vector3(1.2, 1.8, 2.8), Vector3((WIDE + 0.4) * s, 38.5 * e, z - 33 + k * 6), _solid("band", BAND, 0.1, 0.6))
				# The cradle's arms.
				_box(Vector3(26, 3, 4), Vector3(36 * s, -7, z + 13 * e), _plate(MID, 3.0))
				_box(Vector3(5, 5, 6), Vector3(50 * s, -7, z + 13 * e), _plate(DARK, 3.0))
			# A lamp for the ship in it: sunlight rarely reaches this far in.
			_lamps.append(Vector3(66 * s, 24, z))


## A keel pod under the hull: stores and the ventral guns.
func _belly() -> void:
	_block([[-10, 22, 6, 4, -72], [14, 34, 18, 9, -84], [150, 34, 20, 9, -86], [186, 20, 7, 4, -74]], _plate(MID, 13.0))
	_block([[30, 24, 8, 4, -106], [120, 24, 8, 4, -106]], _plate(HULL, 10.0))
	for s: float in [-1.0, 1.0]:
		var side := Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(1, 0, 0) * s)
		_slab([Vector2(-50, -8), Vector2(-40, -13), Vector2(56, -13), Vector2(56, 6), Vector2(48, 11), Vector2(-50, 11)], 6, 3, Transform3D(side, Vector3(33 * s, -84, 80)), _plate(HULL, 10.0))
		_windows(Transform3D(side, Vector3(24.2 * s, -106, 75)), Vector2(76, 6), 2, 26, 0.4)
	_whips(Vector3(0, -112, 104), 4, -34.0)
	_dish(Vector3(0, -119, 44), Vector3(0.2, -1.0, -0.2), 8.0)
	_rod(Vector3(0, -112, 44), Vector3(0, -119, 44), 1.0, _metal(MID))


## Four long tanks in armoured cases, in a waist narrower than the hull.
func _tanks() -> void:
	_block([[HULL_Z1 - 2, 48, 40, 14], [470, 48, 40, 14]], _plate(PIT, 9.0))
	for s: float in [-1.0, 1.0]:
		for u: float in [-1.0, 1.0]:
			var x := 42.0 * s
			var y := 34.0 * u
			_block([[288, 16, 13, 7, y, x], [300, 25, 21, 10, y, x], [430, 25, 21, 10, y, x], [442, 16, 13, 7, y, x]], _plate(HULL, 14.0))
			for z: float in [318.0, 365.0, 412.0]:
				_block([[z - 4, 26.5, 22.5, 10.5, y, x], [z + 4, 26.5, 22.5, 10.5, y, x]], _plate(DARK, 6.0))
			_scatter(Transform3D(Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, u, 0)), Vector3(x, 55 * u, 342)), Vector2(34, 22), 10, 3.5)
			_rod(Vector3(66 * s, y, 290), Vector3(66 * s, y, 460), 1.8, _metal(MID))
		_box(Vector3(6, 10, 188), Vector3(60 * s, 0, 372), _plate(MID, 8.0))
	_box(Vector3(14, 10, 186), Vector3(0, 52, 372), _plate(MID, 8.0))
	_box(Vector3(14, 10, 186), Vector3(0, -52, 372), _plate(MID, 8.0))


## Four broad slabs in a flat X, swept back, each a heavy frame round its panels.
func _radiators() -> void:
	for s: float in [-1.0, 1.0]:
		for u: float in [-1.0, 1.0]:
			var tilt := deg_to_rad(17.0) * u
			var out := Vector3(cos(tilt) * s, sin(tilt), 0)
			var up := Vector3(-sin(tilt) * s, cos(tilt), 0)
			# x along the ship, y outwards.
			var lie := Basis(Vector3.BACK, out, Vector3.BACK.cross(out))
			var at := Transform3D(lie, Vector3(48 * s, 14 * u, 0))
			var root := 12.0
			var tip := 184.0
			var front := func(r: float) -> float: return lerpf(292.0, 356.0, (r - root) / (tip - root))
			var rear := func(r: float) -> float: return lerpf(452.0, 470.0, (r - root) / (tip - root))
			_slab_mid([Vector2(292, root), Vector2(452, root), Vector2(470, tip - 14), Vector2(458, tip), Vector2(366, tip), Vector2(350, tip - 14)], 4.0, at, _plate(DARK, 12.0))
			for k in 7:
				var r0 := root + 8.0 + k * 23.0
				var r1 := r0 + 19.5
				_slab_mid([Vector2(front.call(r0) + 13, r0), Vector2(rear.call(r0) - 8, r0), Vector2(rear.call(r1) - 8, r1), Vector2(front.call(r1) + 13, r1)], 5.4, at, _hot())
			# The leading edge, armoured, and ribs.
			var a := at * Vector3(296, root, 0)
			var b := at * Vector3(356, tip - 8, 0)
			_beam(a, b, Vector2(9, 15), up, _plate(HULL, 10.0))
			_beam(at * Vector3(452, root, 0), at * Vector3(470, tip - 14, 0), Vector2(7, 8), up, _plate(MID, 8.0))
			_beam(at * Vector3(356, tip - 4, 0), at * Vector3(466, tip - 4, 0), Vector2(9, 11), up, _plate(HULL, 8.0))
			for r: float in [58.0, 121.0]:
				_beam(at * Vector3(front.call(r), r, 0), at * Vector3(rear.call(r), r, 0), Vector2(8, 4), up, _plate(MID, 8.0))
			_box(Vector3(30, 20, 150), at * Vector3(372, 4, 0), _plate(MID, 9.0), Basis(Vector3.BACK, tilt * s))
			_bit(Vector3(2, 2, 2), at * Vector3(472, tip - 2, 0), Fx.glow_material(Color(0.3, 1.0, 0.45) if s > 0.0 else RED, 2.5))


## A block wider than the hull, four engines in armoured shrouds behind it.
func _drive() -> void:
	_block([[446, 62, 50, 18], [474, 100, 72, 26], [548, 104, 74, 26], [572, 92, 64, 22]], _plate(HULL, 18.0))
	_block([[572, 80, 54, 18], [600, 74, 50, 18]], _plate(PIT, 9.0))
	_block([[506, 104.6, 74.6, 26.3], [510, 104.6, 74.6, 26.3]], _solid("band", BAND, 0.1, 0.6))
	for s: float in [-1.0, 1.0]:
		var side := Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(1, 0, 0) * s)
		_slab([Vector2(-30, -20), Vector2(-20, -34), Vector2(34, -34), Vector2(34, 34), Vector2(-20, 34), Vector2(-30, 20)], 9, 4, Transform3D(side, Vector3(101 * s, 0, 522)), _plate(MID, 13.0))
		_scatter(Transform3D(side, Vector3(110 * s, 0, 526)), Vector2(44, 54), 26, 4.5)
		_box(Vector3(70, 9, 60), Vector3(0, 76 * s, 520), _plate(MID, 11.0))
		_clutter(Transform3D(Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, s, 0)), Vector3(0, 80 * s, 520)), Vector2(52, 60), 40, 5.0)
		for u: float in [-1.0, 1.0]:
			var x := 55.0 * s
			var y := 37.0 * u
			_block([[560, 30, 22, 8, y, x], [584, 41, 31, 12, y, x], [640, 41, 31, 12, y, x], [664, 33, 27, 11, y, x]], _plate(HULL, 14.0))
			_block([[600, 42.5, 32.5, 12.4, y, x], [607, 42.5, 32.5, 12.4, y, x]], _plate(DARK, 7.0))
			# Shroud plates outside, standing off.
			_slab([Vector2(-46, -14), Vector2(-30, -22), Vector2(38, -22), Vector2(46, -10), Vector2(46, 12), Vector2(30, 20), Vector2(-46, 20)], 8, 4, Transform3D(side, Vector3(94 * s, y, 618)), _plate(MID, 12.0))
			_slab([Vector2(-44, -20), Vector2(-32, -28), Vector2(34, -28), Vector2(46, -16), Vector2(46, 16), Vector2(34, 28), Vector2(-44, 28)], 8, 4, Transform3D(Basis(Vector3(0, 0, 1), Vector3(1, 0, 0) * -u, Vector3(0, u, 0)), Vector3(x, 66 * u, 618)), _plate(HULL, 12.0))
			_box(Vector3(18, 3, 44), Vector3(x, 75.5 * u, 616), _plate(DARK, 6.0))
			# Vents across the shroud, and its ribs.
			for i in 9:
				_bit(Vector3(15, 1.6, 2.4), Vector3(x, 77.2 * u, 598 + i * 4.6), _metal_flat(PIT))
				_bit(Vector3(1.6, 13, 2.2), Vector3(102.2 * s, y, 604 + i * 4.2), _metal_flat(PIT))
			for z: float in [628.0, 648.0]:
				_block([[z - 1.6, 42.4 if z < 640.0 else 39.6, 32.4 if z < 640.0 else 30.8, 12.4, y, x], [z + 1.6, 42.4 if z < 640.0 else 39.0, 32.4 if z < 640.0 else 30.4, 12.4, y, x]], _plate(MID, 6.0))
			_scatter(Transform3D(Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, u, 0)), Vector3(x, 74 * u, 618)), Vector2(76, 46), 16, 3.0)
			var at := Vector3(x, y, 0)
			_tube(27, 27, 5, at + Vector3(0, 0, 664), _plate(DARK, 6.0), 24)
			_tube(13, 20, 14, at + Vector3(0, 0, 671), _bell(), 40, true)
			_tube(20, 25, 22, at + Vector3(0, 0, 689), _bell(), 40, true)
			_tube(13, 13, 1, at + Vector3(0, 0, 667), _solid("throat", PIT, 0.4, 0.6), 24)
			for z: Vector2 in [Vector2(678, 20.0), Vector2(689, 22.4), Vector2(699.5, 25.0)]:
				_torus(z.y - 0.3, z.y + 1.2, at + Vector3(0, 0, z.x), _metal(MID))
			for i in 8:
				var o := Vector3.RIGHT.rotated(Vector3.BACK, TAU * (i + 0.5) / 8.0)
				_rod(at + o * 25.0 + Vector3(0, 0, 662), at + o * 20.6 + Vector3(0, 0, 678), 1.0, _metal(MID))
	_whips(Vector3(20, 80, 548), 4, 38.0)


## Point defence turrets, thruster blocks and lights.
func _fittings() -> void:
	for spot: Array in [[Vector3(64, 60, -340), 1], [Vector3(-64, 60, -340), 1], [Vector3(31, 78, -104), 1], [Vector3(-31, 78, -104), 1], [Vector3(31, 78, 118), 1], [Vector3(-31, 78, 118), 1],
			[Vector3(31, -78, -104), -1], [Vector3(-31, -78, -104), -1], [Vector3(31, -78, 214), -1], [Vector3(-31, -78, 214), -1], [Vector3(26, 80, 498), 1], [Vector3(-26, 80, 498), 1], [Vector3(0, 65, -432), 1], [Vector3(0, -114, 70), -1]]:
		var at: Vector3 = spot[0]
		var up := Vector3.UP * float(spot[1])
		_tube(6.2, 7.4, 3, at + up * 1.0, _plate(DARK, 4.0), 12, false, Basis(Vector3.RIGHT, PI * 0.5))
		_block([[at.z - 6, 4, 2.4, 1.2, at.y + up.y * 4.6, at.x], [at.z - 2, 5.4, 3.6, 1.6, at.y + up.y * 5.4, at.x], [at.z + 6, 5.4, 3.6, 1.6, at.y + up.y * 5.4, at.x]], _plate(HULL, 3.6))
		for x: float in [-1.8, 1.8]:
			_rod(at + up * 5.4 + Vector3(x, 0, -4), at + up * 6.6 + Vector3(x, 0, -21), 0.55, _metal(DARK), 8)
	for spot: Array in [[-378.0, 66.0, 44.0], [HULL_Z0 + 24.0, 80.0, 54.0], [HULL_Z1 - 24.0, 80.0, 54.0], [486.0, 96.0, 66.0]]:
		for s: float in [-1.0, 1.0]:
			for u: float in [-1.0, 1.0]:
				var at := Vector3(spot[1] * s, spot[2] * u, spot[0])
				var b := Basis(Vector3.BACK, atan2(u, s))
				_box(Vector3(9, 9, 13), at, _plate(DARK, 4.0), b)
				for z: float in [-3.4, 3.4]:
					_tube(1.5, 2.8, 4, at + b.x * 5.0 + Vector3(0, 0, z), _metal(MID), 12, true, Basis(b.y, PI * 0.5))
	for s: float in [-1.0, 1.0]:
		for i in 12:
			_bit(Vector3(1.2, 1.2, 1.2), Vector3((WIDE + 0.6) * s, 43, HULL_Z0 + 8 + i * 37.6), Fx.glow_material(WARM, 1.6))
		_bit(Vector3(2, 2, 2), Vector3(100 * s, 0, -372), Fx.glow_material(Color(0.3, 1.0, 0.45) if s > 0.0 else RED, 2.5))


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
	var m := _solid("bell", Color(0.40, 0.37, 0.35), 0.25, 0.5)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _hot() -> Material:
	var m := _solid("hot", Color(0.075, 0.062, 0.062), 0.0, 0.9)
	m.metallic_specular = 0.15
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
	var unit := BoxMesh.new()
	unit.size = Vector3.ONE
	for mat: Material in _bits:
		var all: Array = _bits[mat]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = unit
		mm.instance_count = all.size()
		for i in all.size():
			mm.set_instance_transform(i, all[i])
		var many := MultiMeshInstance3D.new()
		many.multimesh = mm
		many.material_override = mat
		if (mat as StandardMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
			many.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(many)
	_bits.clear()
	for at in _lamps:
		var lamp := OmniLight3D.new()
		lamp.position = at
		lamp.light_color = WARM.lerp(Color.WHITE, 0.4)
		lamp.light_energy = 14.0
		lamp.omni_range = 95.0
		lamp.light_specular = 0.2
		root.add_child(lamp)
	_lamps.clear()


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


# ------------------------------------------------------------------ blocks

## A block with its four long edges cut off, through `rings` along Z: [z, half width, half height, cut, y, x].
func _block(rings: Array, mat: Material) -> void:
	_add(HullShapes.block(rings), Transform3D.IDENTITY, mat)


## A skin over outlines of as many points each (XY, anticlockwise from behind), closed at both ends, flat faces.
func _loft(outlines: Array, zs: Array, mat: Material, at := Transform3D.IDENTITY) -> void:
	_add(HullShapes.loft(outlines, zs), at, mat)


## A plate: a convex outline (local XY) `thick` high along local Z, its upper edge cut back by `cut`.
func _slab(outline: Array, thick: float, cut: float, at: Transform3D, mat: Material) -> void:
	var pts := outline
	if at.basis.determinant() < 0.0:
		# A mirrored side: turned back into a proper turn, with the outline mirrored instead.
		at.basis = Basis(-at.basis.x, at.basis.y, at.basis.z)
		pts = outline.map(func(p: Vector2) -> Vector2: return Vector2(-p.x, p.y))
	_add(HullShapes.slab(pts, thick, cut), at, mat)


## The same with square edges, `thick` through, lying in the middle of its own plane.
func _slab_mid(outline: Array, thick: float, at: Transform3D, mat: Material) -> void:
	_slab(outline, thick, 0.0, at * Transform3D(Basis.IDENTITY, Vector3(0, 0, -thick * 0.5)), mat)


## A square beam from `a` to `b`: `size` its height along `up` and its width.
func _beam(a: Vector3, b: Vector3, size: Vector2, up: Vector3, mat: Material) -> void:
	_box(Vector3(size.y, size.x, a.distance_to(b)), (a + b) * 0.5, mat, Basis.looking_at(b - a, up))


# ------------------------------------------------------------------ small things

## A small box; thousands are cheap.
func _bit(dims: Vector3, at: Vector3, mat: Material, b := Basis.IDENTITY) -> void:
	if not _bits.has(mat):
		_bits[mat] = []
	if b.determinant() < 0.0:
		b.x = -b.x  # a box looks the same mirrored, but would be inside out
	(_bits[mat] as Array).append(Transform3D(b * Basis.from_scale(dims), at))


## Rows of lit windows on a face (local Z outwards), `area` wide and high; `lit`: the share that is.
func _windows(face: Transform3D, area: Vector2, rows: int, columns: int, lit: float) -> void:
	for y in rows:
		for x in columns:
			if _rng.randf() < lit:
				var at := Vector3((x + 0.5) / columns - 0.5, (y + 0.5) / rows - 0.5, 0.0) * Vector3(area.x, area.y, 0.0)
				_bit(Vector3(1.5, 0.9, 0.5), face * at, Fx.glow_material(WARM, 1.1 if _rng.randf() < 0.7 else 0.5), face.basis)


## Boxes, ducts and hatches strewn over a face.
func _scatter(face: Transform3D, area: Vector2, count: int, size: float) -> void:
	for i in count:
		var dims := Vector3(_rng.randf_range(0.5, 2.4), _rng.randf_range(0.4, 1.3), _rng.randf_range(0.25, 0.8)) * size
		var at := Vector3((_rng.randf() - 0.5) * maxf(area.x - dims.x, 0.0), (_rng.randf() - 0.5) * maxf(area.y - dims.y, 0.0), dims.z * 0.35)
		_bit(dims, face * at, _metal_flat([MID, DARK, DARK, HULL][_rng.randi() % 4]), face.basis)


## The same with pipes running along it.
func _clutter(face: Transform3D, area: Vector2, count: int, size: float) -> void:
	_scatter(face, area, count, size)
	for i in int(area.y / 7.0):
		var y := (_rng.randf() - 0.5) * (area.y - 2.0)
		var long := area.x * _rng.randf_range(0.35, 0.95)
		_bit(Vector3(long, 1.1, 1.4), face * Vector3((_rng.randf() - 0.5) * (area.x - long), y, 0.8), _metal_flat(MID), face.basis)


## Antennas in a bunch, `high` tall (down when under 0).
func _whips(at: Vector3, count: int, high: float) -> void:
	for i in count:
		var from := at + Vector3((i - (count - 1) * 0.5) * 4.2, 0, _rng.randf_range(-5, 5))
		_rod(from, from + Vector3(0, high * _rng.randf_range(0.5, 1.0), 0), 0.45, _metal(MID), 5)


func _metal_flat(col: Color) -> Material:
	return _solid("flat" + col.to_html(), col, 0.3, 0.7)
