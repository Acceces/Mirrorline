class_name WreckCutter
extends RefCounted
## Tears ship model parts along jagged break surfaces for the wreck chunks (2026-12-17, user: "the
## chunks look like somebody disassembled the ship part by part"; docs/ships.md "Destruction").
## Ship._break_apart picks break positions along the hull; each becomes a tilted, rippled surface
## (Cut). Every part mesh crossing a break is subdivided near it and split along it, so a long hull
## cylinder ends up in pieces with ragged edges. Vertex colour red = how close to a tear (1 at the
## break, 0 beyond TEAR_BAND), which the wreck shader turns into the hot glow. Presentation only
## (Fx.vrng).

## Triangles near a break are split until no edge is longer than this (m): the tear's resolution.
const MAX_EDGE := 2.0
## Distance from a break (m) within which triangles are refined, and the hot band's width.
const NEAR := 4.5
const TEAR_BAND := 1.0


## One break surface in model space: z = z0 + tilt · (x, y) + ripples. Below it (f < 0) is the
## chunk on the -z side.
class Cut:
	var z0 := 0.0
	var tilt := Vector2.ZERO
	var amp := 0.0
	var waves: Array = []  # [kx, ky, phase, weight]
	## How far the surface can stray from z0 within the hull's radius (m): beyond z0 +- reach a
	## point is on one side without evaluating f (fast path).
	var reach := 0.0

	static func random(z: float, size: float) -> Cut:
		var c := Cut.new()
		c.z0 = z
		c.tilt = Vector2(Fx.vrand_range(-0.7, 0.7), Fx.vrand_range(-0.7, 0.7))
		c.amp = Fx.vrand_range(0.8, 1.8) * clampf(size / 5.0, 0.5, 1.5)
		# |waves| <= 1 + 1/2 + 1/3, |saw| <= 0.5; the hull reaches out ~2.5x its half size (radiators).
		c.reach = (absf(c.tilt.x) + absf(c.tilt.y)) * size * 2.5 + c.amp * (0.55 * 1.84 + 0.3) + 0.5
		for i in 3:
			var f := Fx.vrand_range(0.5, 1.6) * float(i + 1)
			var a := Fx.vrandf() * TAU
			c.waves.append([cos(a) * f, sin(a) * f, Fx.vrandf() * TAU, 1.0 / float(i + 1)])
		return c

	## -1 / 1 when `p` is surely below / above (by z alone), 0 when f is needed.
	func side(p: Vector3) -> int:
		if p.z < z0 - reach:
			return -1
		if p.z > z0 + reach:
			return 1
		return 0

	## Signed distance-ish value: negative below the surface (toward -z).
	func f(p: Vector3) -> float:
		var r := 0.0
		for w: Array in waves:
			r += sin(p.x * float(w[0]) + p.y * float(w[1]) + float(w[2])) * float(w[3])
		# Sawtooth on top of the waves: torn metal, not a smooth ripple.
		var saw := fposmod(p.x * 1.3 + p.y * 0.9 + z0, 1.0) - 0.5
		return p.z - (z0 + tilt.x * p.x + tilt.y * p.y + amp * (0.55 * r + 0.6 * saw))


## A tear job (2026-12-17): started at the kill, cut on a worker thread during the crippled phase
## (Ship.CRIPPLE_TIME), finished at the blast. The triangles are copied out on the main thread;
## the thread only does arithmetic (no nodes, no meshes, no Fx RNG).
class Job:
	var cuts: Array = []        # Cut, sorted by z0
	var zcuts: Array[float] = []
	var parts: Array = []       # MeshInstance3D (main thread only)
	var inputs: Array = []      # per part: [triangles, part -> model transform]
	var results: Array = []     # per part: [] (whole) or per chunk [verts, normals, colours] / null
	var task := -1

	func _run() -> void:
		for i in inputs.size():
			results[i] = WreckCutter.split_data(inputs[i][0], inputs[i][1], cuts)

	## Waits for the thread if it is still cutting.
	func finish() -> void:
		if task >= 0:
			WorkerThreadPool.wait_for_task_completion(task)
			task = -1


## Starts tearing `parts` (children of the ship model) along breaks at model z `zcuts` (sorted),
## `size` = the hull's half size across.
static func start(parts: Array, zcuts: Array[float], size: float) -> Job:
	var j := Job.new()
	j.zcuts = zcuts
	for z in zcuts:
		j.cuts.append(Cut.random(z, size))
	for mi: MeshInstance3D in parts:
		j.parts.append(mi)
		j.inputs.append([_triangles(mi.mesh) if mi.mesh else [], mi.transform])
	j.results.resize(j.inputs.size())
	j.task = WorkerThreadPool.add_task(j._run, true, "wreck tear")
	return j


## An ArrayMesh from split_data's per-chunk arrays.
static func to_mesh(d: Array) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = d[0]
	arr[Mesh.ARRAY_NORMAL] = d[1]
	arr[Mesh.ARRAY_COLOR] = d[2]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## Splits triangles `tris` (part-local; `xf` = part -> model transform) along `cuts` (sorted by
## z0). Returns per chunk (cuts.size() + 1, chunk i below cut i) the mesh arrays or null; an empty
## array when the part doesn't come near any cut (keep it whole). Thread-safe (arithmetic only).
static func split_data(tris: Array, xf: Transform3D, cuts: Array) -> Array:
	if tris.is_empty():
		return []
	# Skip parts that no break touches (by the z span of the part in model space).
	var zlo := INF
	var zhi := -INF
	for t: Array in tris:
		for k in 3:
			var z := (xf * (t[k] as Vector3)).z
			zlo = minf(zlo, z)
			zhi = maxf(zhi, z)
	var near := false
	for c: Cut in cuts:
		if zhi >= c.z0 - c.reach - NEAR and zlo <= c.z0 + c.reach + NEAR:
			near = true
	if not near:
		return []
	tris = _refine(tris, xf, cuts)
	var out: Array = []
	var rest := tris
	for c: Cut in cuts:
		var below: Array = []
		var above: Array = []
		for t: Array in rest:
			_clip(t, xf, c, below, above)
		out.append(below)
		rest = above
	out.append(rest)
	var data: Array = []
	for piece: Array in out:
		data.append(_build(piece, xf, cuts) if not piece.is_empty() else null)
	return data


static func _triangles(mesh: Mesh) -> Array:
	var tris: Array = []
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var norms: Variant = arr[Mesh.ARRAY_NORMAL]
		var nn: PackedVector3Array = norms if norms is PackedVector3Array else PackedVector3Array()
		var idx: Variant = arr[Mesh.ARRAY_INDEX]
		var order: PackedInt32Array
		if idx is PackedInt32Array and (idx as PackedInt32Array).size() > 0:
			order = idx
		else:
			order = PackedInt32Array(range(verts.size()))
		for k in range(0, order.size() - 2, 3):
			var i0 := order[k]
			var i1 := order[k + 1]
			var i2 := order[k + 2]
			# The original facing (to orient the new flat normals), from the mesh's normals.
			var on := Vector3.ZERO
			if nn.size() == verts.size():
				on = nn[i0] + nn[i1] + nn[i2]
			tris.append([verts[i0], verts[i1], verts[i2], on])
	return tris


## Longest-edge bisection of triangles near a cut, until their edges are under MAX_EDGE.
static func _refine(tris: Array, xf: Transform3D, cuts: Array) -> Array:
	var out: Array = []
	var stack: Array = tris.duplicate()
	var guard := 0
	while not stack.is_empty() and guard < 60000:
		guard += 1
		var t: Array = stack.pop_back()
		var a: Vector3 = t[0]
		var b: Vector3 = t[1]
		var c: Vector3 = t[2]
		var la := (xf.basis * (b - c)).length()
		var lb := (xf.basis * (c - a)).length()
		var lc := (xf.basis * (a - b)).length()
		var longest := maxf(la, maxf(lb, lc))
		if longest <= MAX_EDGE or not _tri_near(t, xf, cuts, longest):
			out.append(t)
			continue
		var on: Vector3 = t[3]
		if longest == la:
			var m := (b + c) * 0.5
			stack.append([a, b, m, on])
			stack.append([a, m, c, on])
		elif longest == lb:
			var m := (c + a) * 0.5
			stack.append([b, c, m, on])
			stack.append([b, m, a, on])
		else:
			var m := (a + b) * 0.5
			stack.append([c, a, m, on])
			stack.append([c, m, b, on])
	return out + stack


static func _tri_near(t: Array, xf: Transform3D, cuts: Array, size: float) -> bool:
	var ctr := xf * (((t[0] as Vector3) + (t[1] as Vector3) + (t[2] as Vector3)) / 3.0)
	for c: Cut in cuts:
		if absf(ctr.z - c.z0) > c.reach + NEAR + size:
			continue
		if absf(c.f(ctr)) < NEAR + size:
			return true
	return false


## Splits triangle `t` by cut `c` into `below` (f < 0) and `above`.
static func _clip(t: Array, xf: Transform3D, c: Cut, below: Array, above: Array) -> void:
	var w0 := xf * (t[0] as Vector3)
	var w1 := xf * (t[1] as Vector3)
	var w2 := xf * (t[2] as Vector3)
	# Fast path: the whole triangle on one side by z alone.
	var s0 := c.side(w0)
	if s0 != 0 and s0 == c.side(w1) and s0 == c.side(w2):
		if s0 < 0:
			below.append(t)
		else:
			above.append(t)
		return
	var fv := [c.f(w0), c.f(w1), c.f(w2)]
	var neg := 0
	for v: float in fv:
		if v < 0.0:
			neg += 1
	if neg == 3:
		below.append(t)
		return
	if neg == 0:
		above.append(t)
		return
	# Rotate so vertex 0 is the one alone on its side.
	var alone_neg := neg == 1
	var i0 := 0
	for k in 3:
		if (float(fv[k]) < 0.0) == alone_neg:
			i0 = k
	var p0: Vector3 = t[i0]
	var p1: Vector3 = t[(i0 + 1) % 3]
	var p2: Vector3 = t[(i0 + 2) % 3]
	var f0: float = fv[i0]
	var f1: float = fv[(i0 + 1) % 3]
	var f2: float = fv[(i0 + 2) % 3]
	var q1 := p0.lerp(p1, f0 / (f0 - f1))
	var q2 := p0.lerp(p2, f0 / (f0 - f2))
	var on: Vector3 = t[3]
	var lone := [p0, q1, q2, on]
	var quad_a := [q1, p1, p2, on]
	var quad_b := [q1, p2, q2, on]
	if alone_neg:
		below.append(lone)
		above.append(quad_a)
		above.append(quad_b)
	else:
		above.append(lone)
		below.append(quad_a)
		below.append(quad_b)


## Mesh arrays [verts, normals, colours] from triangles (part-local), flat normals, vertex colour
## red = nearness to a tear (packed arrays: SurfaceTool's per-vertex calls were most of the cost).
static func _build(tris: Array, xf: Transform3D, cuts: Array) -> Variant:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	for t: Array in tris:
		var a: Vector3 = t[0]
		var b: Vector3 = t[1]
		var c: Vector3 = t[2]
		var n := (b - a).cross(c - a)
		if n.length_squared() < 1e-10:
			continue
		n = n.normalized()
		var on: Vector3 = t[3]
		if on != Vector3.ZERO and n.dot(on) < 0.0:
			n = -n
		for v: Vector3 in [a, b, c]:
			var w := xf * v
			var d := INF
			for cut: Cut in cuts:
				if absf(w.z - cut.z0) > cut.reach + TEAR_BAND:
					continue
				d = minf(d, absf(cut.f(w)))
			verts.append(v)
			norms.append(n)
			cols.append(Color(1.0 - clampf(d / TEAR_BAND, 0.0, 1.0), 0, 0))
	if verts.is_empty():
		return null
	return [verts, norms, cols]
