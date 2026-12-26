class_name HullShapes
extends RefCounted
## Angular armour shapes shared by the ship models (ShipModelBuilder) and the flagship (FlagshipModel):
## blocks with their edges cut off, bevelled plates, and small things strewn over a face as one mesh. Flat faces.


## The outline of a block's cross-section [z, half width, half height, cut, y, x], anticlockwise from behind.
static func ring(r: Array) -> PackedVector2Array:
	var w := float(r[1])
	var h := float(r[2])
	var c := float(r[3])
	var at := Vector2(float(r[5]) if r.size() > 5 else 0.0, float(r[4]) if r.size() > 4 else 0.0)
	var pts := PackedVector2Array()
	for p: Vector2 in [Vector2(w, -h + c), Vector2(w, h - c), Vector2(w - c, h), Vector2(-w + c, h), Vector2(-w, h - c), Vector2(-w, -h + c), Vector2(-w + c, -h), Vector2(w - c, -h)]:
		pts.append(p + at)
	return pts


## A block with its four long edges cut off, through `rings` along Z, its vertices relative to `centre`.
static func block(rings: Array, centre := Vector3.ZERO) -> ArrayMesh:
	var outlines := []
	var zs := []
	for r: Array in rings:
		outlines.append(ring(r))
		zs.append(float(r[0]))
	return loft(outlines, zs, centre)


## A skin over outlines of as many points each (XY, anticlockwise from behind), closed at both ends.
static func loft(outlines: Array, zs: Array, centre := Vector3.ZERO) -> ArrayMesh:
	var faces := []
	var n: int = outlines[0].size()
	for k in outlines.size() - 1:
		for i in n:
			var j := (i + 1) % n
			var a: Vector2 = outlines[k][i]
			var b: Vector2 = outlines[k][j]
			var c: Vector2 = outlines[k + 1][j]
			var d: Vector2 = outlines[k + 1][i]
			faces.append([Vector3(a.x, a.y, zs[k]) - centre, Vector3(b.x, b.y, zs[k]) - centre, Vector3(c.x, c.y, zs[k + 1]) - centre, Vector3(d.x, d.y, zs[k + 1]) - centre])
	var front := []
	var back := []
	for i in n:
		var p: Vector2 = outlines[0][n - 1 - i]
		front.append(Vector3(p.x, p.y, zs[0]) - centre)
		var q: Vector2 = outlines[-1][i]
		back.append(Vector3(q.x, q.y, zs[-1]) - centre)
	faces.append(front)
	faces.append(back)
	return skin(faces)


## A plate: a convex outline (local XY) `thick` high along local Z, its upper edge cut back by `cut`.
static func slab(outline: Array, thick: float, cut: float) -> ArrayMesh:
	var pts := PackedVector2Array(outline)
	var area := 0.0
	for i in pts.size():
		area += pts[i].cross(pts[(i + 1) % pts.size()])
	if area < 0.0:
		pts.reverse()
	var mid := Vector2.ZERO
	for p in pts:
		mid += p / pts.size()
	var top := PackedVector2Array()
	for p in pts:
		top.append(p - (p - mid).normalized() * cut)
	return loft([pts, pts, top], [0.0, thick - cut * 0.7, thick])


## Flat faces (convex, anticlockwise seen from outside) as one mesh.
static func skin(faces: Array) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for f: Array in faces:
		var normal := Vector3.ZERO
		for i in f.size():
			normal += (f[i] as Vector3).cross(f[(i + 1) % f.size()])
		if normal.length() < 0.0001:
			continue
		normal = normal.normalized()
		var along := normal.cross(Vector3.UP if absf(normal.y) < 0.9 else Vector3.RIGHT).normalized()
		var first := v.size()
		for p: Vector3 in f:
			v.append(p)
			n.append(normal)
			t.append_array([along.x, along.y, along.z, 1.0])
			uv.append(Vector2.ZERO)
		for i in range(1, f.size() - 1):
			idx.append_array([first, first + i + 1, first + i])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TANGENT] = t
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


## The frame of a face looking `out` of the hull: x along the ship, y across, z outwards.
static func facing(out: Vector3) -> Basis:
	var z := out.normalized()
	var x := (Vector3.BACK - z * z.z).normalized() if absf(z.z) < 0.9 else Vector3.RIGHT
	return Basis(x, z.cross(x), z)


## Boxes as one mesh: [middle, size] each.
static func boxes(list: Array) -> ArrayMesh:
	var faces := []
	for b: Array in list:
		var at: Vector3 = b[0]
		var h: Vector3 = (b[1] as Vector3) * 0.5
		for k in 6:
			var n := Vector3.ZERO
			n[k / 2] = 1.0 if k % 2 == 0 else -1.0
			var a := Vector3.ZERO
			a[(k / 2 + 1) % 3] = 1.0
			var c := n.cross(a)
			faces.append([at + (n + a + c) * h, at + (n - a + c) * h, at + (n - a - c) * h, at + (n + a - c) * h])
	return skin(faces)


## Rows of equal boxes lying on a face: `count` along the ship and across it, `pitch` apart.
static func grid(size: Vector3, count: Vector2, pitch: Vector2) -> ArrayMesh:
	var list := []
	for x in int(count.x):
		for y in int(count.y):
			list.append([Vector3((x - (count.x - 1.0) * 0.5) * pitch.x, (y - (count.y - 1.0) * 0.5) * pitch.y, 0.0), size])
	return boxes(list)


## Machinery strewn over a face `area` long and wide: hatches, boxes and ducts up to about `grain` metres.
static func clutter(area: Vector2, count: int, grain: float, seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var list := []
	for i in count:
		var dims := Vector3(rng.randf_range(0.5, 2.4), rng.randf_range(0.4, 1.3), rng.randf_range(0.25, 0.8)) * grain
		if i % 5 == 0:
			dims = Vector3(area.x * rng.randf_range(0.3, 0.8), grain * 0.22, grain * 0.28)  # a duct
		list.append([Vector3((rng.randf() - 0.5) * maxf(area.x - dims.x, 0.0), (rng.randf() - 0.5) * maxf(area.y - dims.y, 0.0), dims.z * 0.35), dims])
	return boxes(list)
