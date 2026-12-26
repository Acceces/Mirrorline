class_name ShipModelBuilder
extends RefCounted
## Builds placeholder ship models from the primitive parts listed in HullDef.model_parts.
##
## Part dictionary keys:
##   shape  "box" | "cylinder" | "sphere", and the angular ones (HullShapes, 2026-12-26):
##          "block"   an armour block with cut edges through `rings`: [z, half width, half height, cut, y, x] each, in
##                    the ship's own coordinates (no pos)
##          "slab"    a bevelled plate: `outline` (x along the ship, y across), `thick`, `cut`, facing `out` from pos
##          "grid"    rows of boxes `size` on a face: `count`, `pitch` (along, across), `out`, pos
##          "clutter" machinery strewn over a face: `area`, `count`, `grain` (m), `seed`, `out`, pos
##   size   box: full size. cylinder: x = front radius, y = back radius, z = length (along Z).
##          sphere: radii (ellipsoid).
##   pos    local position (Vector3)          rot  local rotation in degrees (Vector3)
##   color  hull colour (Color). There is no team colouring (removed 2026-12-06).
##   emit   glow energy (> 0 makes it a light strip, e.g. bridge windows)
##   tag    "radiator" = glows with ship heat (see Ship._update_visuals)
##   segments  cylinder sides (default 16; 8 = octagonal armour section, flats need rot z 22.5)
##   scale  extra ship-frame scale (Vector3), e.g. squash an octagon into a chamfered box
##   hazard true = diagonal warning stripes (orange on near-black)
##   metal  true = smooth bare metal (drive bells, muzzles) instead of panelled plating
##   cell   panel size in metres for the plating (default 1.8)
##   open   true = cylinder without end caps, drawn double-sided (hollow drive bells)
##   shape "text": a hull marking (Label3D). text, size.x = height in metres, color, pos, rot.
## Plain parts use the panelled plating shader (shaders/hull_panels.gdshader, 2026-12-06).



static func build(hull: HullDef, _team: int) -> Node3D:
	var root := Node3D.new()
	root.name = "Model"
	var radiators: Array[MeshInstance3D] = []
	var drive_cores: Array[MeshInstance3D] = []
	for part: Dictionary in hull.model_parts:
		if String(part.get("shape", "")) == "text":
			root.add_child(_marking(part))
			continue
		var mi := MeshInstance3D.new()
		var size: Vector3 = part.get("size", Vector3.ONE)
		var extra := Basis.IDENTITY
		var middle: Vector3 = part.get("pos", Vector3.ZERO)
		var shape: String = part.get("shape", "box")
		match shape:
			"cylinder":
				var cm := CylinderMesh.new()
				cm.bottom_radius = size.x
				cm.top_radius = size.y
				cm.height = size.z
				cm.radial_segments = int(part.get("segments", 16))
				cm.rings = 1
				if part.get("open", false):
					cm.cap_top = false
					cm.cap_bottom = false
				mi.mesh = cm
				extra = Basis(Vector3.RIGHT, PI * 0.5)
			"sphere":
				var sm := SphereMesh.new()
				sm.radius = 1.0
				sm.height = 2.0
				mi.mesh = sm
				extra = Basis.from_scale(size)
			"block":
				var rings: Array = part["rings"]
				var a := HullShapes.ring(rings[0])
				var b := HullShapes.ring(rings[-1])
				middle = Vector3((a[1].x + a[4].x + b[1].x + b[4].x) * 0.25, (a[0].y + a[1].y + b[0].y + b[1].y) * 0.25, (float(rings[0][0]) + float(rings[-1][0])) * 0.5)
				mi.mesh = HullShapes.block(rings, middle)
			"slab":
				mi.mesh = HullShapes.slab(part["outline"], float(part["thick"]), float(part.get("cut", 0.0)))
				extra = HullShapes.facing(part["out"])
			"grid":
				mi.mesh = HullShapes.grid(size, part["count"], part["pitch"])
				extra = HullShapes.facing(part["out"])
			"clutter":
				mi.mesh = HullShapes.clutter(part["area"], int(part["count"]), float(part["grain"]), int(part.get("seed", 1)))
				extra = HullShapes.facing(part["out"])
			_:
				var bm := BoxMesh.new()
				bm.size = size
				mi.mesh = bm
		var rot: Vector3 = part.get("rot", Vector3.ZERO)
		var basis := Basis.from_scale(part.get("scale", Vector3.ONE)) * Basis.from_euler(rot * (PI / 180.0)) * extra
		mi.transform = Transform3D(basis, middle)
		# Hulls read near-white under the hard key light (docs/visual_style.md).
		var color: Color = part.get("color", Color(0.8, 0.8, 0.78))
		var emit: float = part.get("emit", 0.0)
		if emit > 0.0:
			mi.material_override = Fx.glow_material(color, emit)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if part.get("tag", "") == "drive_core":
				drive_cores.append(mi)
		elif part.get("tag", "") == "radiator":
			var m := StandardMaterial3D.new()
			# Dark panels so the red heat glow, not the sunlit surface, is what reads.
			m.albedo_color = color.darkened(0.6)
			m.roughness = 0.5
			m.metallic = 0.2
			m.emission_enabled = true
			m.emission = Color(1.0, 0.08, 0.04)
			m.emission_energy_multiplier = 0.0
			mi.material_override = m
			radiators.append(mi)
		elif part.get("metal", false):
			var m := StandardMaterial3D.new()
			m.albedo_color = color
			m.metallic = 0.85
			m.roughness = 0.32
			if part.get("open", false):
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
			mi.material_override = m
		else:
			mi.material_override = Fx.panel_material(color, float(part.get("cell", 1.8)), bool(part.get("hazard", false)))
		root.add_child(mi)
	root.set_meta("radiators", radiators)
	root.set_meta("drive_cores", drive_cores)
	return root


## Stencil value an enemy's visible hull writes (the silhouette pass reads it: shaders/xray_silhouette.gdshader).
const XRAY_REF := 2
static var _panel_xray_shader: Shader


## See-through silhouette (2026-12-17, user; docs/visual_style.md): every opaque hull part of
## `root` gets its own copy of its material that also writes XRAY_REF into the stencil where it is
## visible (the cached materials are shared with the player's ship, which must not write it), with
## the silhouette pass as next pass. Glowing parts (additive) are left alone. Returns the ship's
## silhouette material (one per ship, so it can be faded out on death).
static func add_xray(root: Node3D, color: Color) -> ShaderMaterial:
	var xray := ShaderMaterial.new()
	xray.shader = preload("res://shaders/xray_silhouette.gdshader")
	xray.set_shader_parameter("color", Color(color.r, color.g, color.b))
	xray.render_priority = 1
	for c in root.get_children():
		if not c is MeshInstance3D:
			continue
		var mi := c as MeshInstance3D
		var m := mi.material_override
		var copy: Material = null
		if m is ShaderMaterial and (m as ShaderMaterial).shader == preload("res://shaders/hull_panels.gdshader"):
			var sm := (m as ShaderMaterial).duplicate() as ShaderMaterial
			sm.shader = _panel_xray()
			copy = sm
		elif m is StandardMaterial3D and (m as StandardMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
			var st := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
			st.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
			st.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
			st.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
			st.stencil_reference = XRAY_REF
			copy = st
		if copy == null:
			continue
		copy.next_pass = xray
		mi.material_override = copy
	return xray


## The hull panel shader with a stencil write of XRAY_REF (built once from its code).
static func _panel_xray() -> Shader:
	if _panel_xray_shader == null:
		_panel_xray_shader = Shader.new()
		var code := preload("res://shaders/hull_panels.gdshader").code
		_panel_xray_shader.code = code.replace("shader_type spatial;", "shader_type spatial;\nstencil_mode write, compare_always, %d;" % XRAY_REF)
	return _panel_xray_shader


static func _marking(part: Dictionary) -> Label3D:
	var l := Label3D.new()
	l.text = String(part.get("text", ""))
	l.font = UiStyle.caps_font()
	l.font_size = 64
	l.outline_size = 0
	var h: float = (part.get("size", Vector3.ONE) as Vector3).x
	l.pixel_size = h / 64.0
	l.modulate = part.get("color", Color(0.95, 0.42, 0.1))
	l.shaded = true
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	var rot: Vector3 = part.get("rot", Vector3.ZERO)
	l.transform = Transform3D(Basis.from_euler(rot * (PI / 180.0)), part.get("pos", Vector3.ZERO))
	return l
