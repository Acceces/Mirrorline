class_name Fx
extends RefCounted
## Shared materials and short-lived visual effects (flashes, beams, fragment clouds).
## Look reference: docs/visual_style.md.

static var _mat_cache: Dictionary = {}
## Randomness for purely visual things (debris, wrecks, shake, flicker, puffs). Gameplay uses the
## global RNG, seeded per battle so replays re-simulate exactly; visuals must not touch it, or a
## replay watched at another speed / camera would drift (docs/replay.md).
static var vrng := RandomNumberGenerator.new()


static func vrandf() -> float:
	return vrng.randf()


static func vrand_range(a: float, b: float) -> float:
	return vrng.randf_range(a, b)


## Random unit vector from the visual RNG.
static func vrand_unit() -> Vector3:
	var v := Vector3(vrng.randf_range(-1, 1), vrng.randf_range(-1, 1), vrng.randf_range(-1, 1))
	while v.length_squared() < 0.01 or v.length_squared() > 1.0:
		v = Vector3(vrng.randf_range(-1, 1), vrng.randf_range(-1, 1), vrng.randf_range(-1, 1))
	return v.normalized()


## FireControl.spread with the visual RNG.
static func vspread(dir: Vector3, deg: float) -> Vector3:
	if deg <= 0.0:
		return dir
	var perp := FireControl.perpendicular(dir).rotated(dir, vrng.randf() * TAU)
	return dir.rotated(perp, deg_to_rad(deg) * sqrt(vrng.randf()))
## Render layer for effects the telescope camera must not draw: its camera sits on the
## player->target line, so beams and the player's own tracers would pass right by its lens.
const LAYER_NO_TELESCOPE := 2
## The main battle camera; set by Battle. Used to keep thin effects >= ~1 px on screen.
static var camera: Camera3D
## Velocity of the observer (the player ship the camera rides with); set by Battle each frame.
## Tracer tails point along motion relative to this, i.e. how rounds actually move on screen.
static var observer_velocity := Vector3.ZERO
## Simulation time stepped this frame (Battle._process sets it, before any effect runs). Effects
## advance by it instead of the frame delta, so they move exactly with the ships: a replay plays
## recorded steps that don't line up with frames (some frames 0 steps, some 2), and effects
## moving by delta drifted against the km/s ships and snapped back ("particle effects jitter",
## fixed 2026-12-08). 0 while paused, so effects freeze with the battle.
static var frame_dt := 0.0
## Effects clock for shaders (global shader uniform `fx_time`, project.godot [shader_globals]):
## sums frame_dt, so plume turbulence and tumbling shards stop while the battle is paused
## (2026-12-19, user: plumes kept moving; shaders used TIME). Wraps at 500 s like the plume's scroll.
static var time := 0.0


static func advance_time() -> void:
	if frame_dt > 0.0:
		time = fposmod(time + frame_dt, 500.0)
		RenderingServer.global_shader_parameter_set("fx_time", time)


static var _dot: Texture2D


## A small soft round dot (white, alpha falloff) for billboarded particles.
static func dot_texture() -> Texture2D:
	if _dot == null:
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		grad.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.6), Color(1, 1, 1, 0)])
		var tex := GradientTexture2D.new()
		tex.gradient = grad
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 32
		tex.height = 32
		_dot = tex
	return _dot


static var _flash_tex: Texture2D
static var _flash_quad: QuadMesh


## A flash's soft glow (2026-12-15, user: flashes read as big orange spheres): a hot centre
## falling off smoothly to nothing, so a flash has no hard edge. 2x2 units, drawn as a billboard.
static func flash_texture() -> Texture2D:
	if _flash_tex == null:
		var grad := Gradient.new()
		# Glare profile: a small hot core and a soft tail (1 / (1 + (r / 0.1)^2)^2), windowed to 0
		# at the quad's edge. Flashes are 3-16x over white and AgX shows even dim tails, so a
		# flatter profile still read as a disc; with this one only a small core is hot.
		var offs := PackedFloat32Array()
		var cols := PackedColorArray()
		for i in 33:
			var r := i / 32.0
			var win := (1.0 - r * r) * (1.0 - r * r)
			offs.append(r)
			var q := 1.0 + (r / 0.1) * (r / 0.1)
			cols.append(Color(1, 1, 1, win / (q * q)))
		grad.offsets = offs
		grad.colors = cols
		var tex := GradientTexture2D.new()
		tex.gradient = grad
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 128
		tex.height = 128
		# Float texture: at 3-16x energy, 8-bit alpha steps showed as rings and a hard outer edge.
		tex.use_hdr = true
		_flash_tex = tex
	return _flash_tex


static func flash_quad() -> QuadMesh:
	if _flash_quad == null:
		_flash_quad = QuadMesh.new()
		_flash_quad.size = Vector2(2, 2)
	return _flash_quad


## Material for one flash: additive, unshaded, camera-facing, the soft flash texture.
static func new_flash_material(color: Color, energy := 3.0) -> StandardMaterial3D:
	var m := new_glow_material(color, energy)
	m.albedo_texture = flash_texture()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	return m


## Spark material (shaders/spark.gdshader, the shared look for small bright particles). Cached per
## colour / mode. `batched`: a MultiMesh (velocity and seed in custom data, colour in instance
## colours); otherwise one MeshInstance per spark, with the instance uniforms `vel`, `tint`, `seed`,
## `cross`. Size factor = the instance basis scale, in units of the shader's core width.
## `tracer`: a gun round's look (2026-12-13, user: each tracer had a small white dot in it): a longer
## dash (0.03 s of motion, up to 70 px) that keeps at least 35% brightness however long it is.
static func spark_material(batched: bool, shard := false, energy := 1.0, tracer := false) -> ShaderMaterial:
	var key := "spark|%s|%s|%.2f|%s" % [batched, shard, energy, tracer]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/spark.gdshader")
	m.set_shader_parameter("use_instance_data", batched)
	m.set_shader_parameter("shard", 1.0 if shard else 0.0)
	m.set_shader_parameter("energy", energy)
	if tracer:
		m.set_shader_parameter("shutter", 0.03)
		m.set_shader_parameter("max_len_px", 70.0)
		m.set_shader_parameter("gain_floor", 0.35)
	_mat_cache[key] = m
	return m


static var _spark_quad: QuadMesh


## Battle._exit_tree: drop the cached spark quad (a static reference would show as a leak at exit).
static func clear_shared() -> void:
	_spark_quad = null


## The unit quad every spark is drawn on (its material set per instance).
static func spark_quad() -> QuadMesh:
	if _spark_quad == null:
		_spark_quad = QuadMesh.new()
		_spark_quad.size = Vector2.ONE
	return _spark_quad


## World size of one screen pixel at `pos` for the main camera (1080-line reference).
static func pixel_world(pos: Vector3) -> float:
	if camera == null or not is_instance_valid(camera):
		return 0.0
	var d := camera.global_position.distance_to(pos)
	return d * 2.0 * tan(deg_to_rad(camera.fov) * 0.5) / 1080.0


## A thin effect's width on screen: at least ~1.3 px far away (but never more than 4x its
## real width), and at most ~3 px when it passes close to the camera.
static func screen_width(base: float, pos: Vector3) -> float:
	var px := pixel_world(pos)
	if px <= 0.0:
		return base
	return minf(minf(maxf(base, px * 1.3), base * 4.0), px * 3.0)


## Additive emissive material. Cached; do not modify the returned instance.
static func glow_material(color: Color, energy := 3.0) -> StandardMaterial3D:
	var key := "%s|%.2f" % [color.to_html(), energy]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := new_glow_material(color, energy)
	_mat_cache[key] = m
	return m


## Fresh (uncached) additive emissive material, for effects that animate it.
static func new_glow_material(color: Color, energy := 3.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(color.r * energy, color.g * energy, color.b * energy, 1.0)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	return m


## Panelled hull plating (shaders/hull_panels.gdshader), cached per colour/cell/hazard.
static func panel_material(color: Color, cell := 1.8, hazard := false) -> ShaderMaterial:
	var key := "panel|%s|%.2f|%s" % [color.to_html(), cell, hazard]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/hull_panels.gdshader")
	m.set_shader_parameter("albedo", Color(color.r, color.g, color.b))
	m.set_shader_parameter("cell", cell)
	m.set_shader_parameter("hazard", 1.0 if hazard else 0.0)
	_mat_cache[key] = m
	return m


static func hull_material(color: Color) -> StandardMaterial3D:
	var key := "hull|%s" % color.to_html()
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.75
	m.metallic = 0.35
	_mat_cache[key] = m
	return m


## Places a Y-axis unit cylinder mesh so it spans from a to b.
static func beam_transform(a: Vector3, b: Vector3, width: float) -> Transform3D:
	var d := b - a
	var length := maxf(d.length(), 0.01)
	var y := d / length
	var x := FireControl.perpendicular(y)
	var z := x.cross(y)
	var basis := Basis(x * width, y * length, z * width)
	return Transform3D(basis, (a + b) * 0.5)


static func make_beam_mesh() -> CylinderMesh:
	var cm := CylinderMesh.new()
	cm.top_radius = 0.5
	cm.bottom_radius = 0.5
	cm.height = 1.0
	cm.radial_segments = 6
	cm.rings = 1
	return cm


static func make_sphere_mesh() -> SphereMesh:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 32
	sm.rings = 16
	return sm


## A glowing object that grows and fades, then frees itself.
class FxFade extends MeshInstance3D:
	var life := 0.3
	var age := 0.0
	var grow := 1.0
	var base_scale := Vector3.ONE
	var base_color := Color.WHITE
	var mat: StandardMaterial3D
	var light: OmniLight3D
	var light_energy := 0.0
	## Moves with what spawned it (a ship's muzzle), so flashes aren't left behind at speed.
	var velocity := Vector3.ZERO

	func _process(_delta: float) -> void:
		var delta := Fx.frame_dt
		age += delta
		global_position += velocity * delta
		var k := clampf(age / life, 0.0, 1.0)
		var fade := (1.0 - k) * (1.0 - k)
		if mat:
			mat.albedo_color = Color(base_color.r * fade, base_color.g * fade, base_color.b * fade, 1.0)
		var b := transform.basis.orthonormalized()
		transform.basis = Basis(b.x * base_scale.x * (1.0 + grow * k), b.y * base_scale.y * (1.0 + grow * k), b.z * base_scale.z * (1.0 + grow * k))
		if light:
			light.light_energy = light_energy * fade
		if age >= life:
			queue_free()


## A cloud of tiny glints or sparks (one MultiMesh). Particles stream from `center` along
## `dir` inside a cone (dir = ZERO: all directions), inherit `base_vel`, and fade out. Used for
## impact fragments, intercepts, muzzle sparks and wrecks. Drawn with the spark shader
## (2026-12-13): glints (`twinkle`) are tumbling shards that flash as they turn; hot sparks are
## motion-stretched points that cool over their life (white, orange, dull red, dark).
class Debris extends MultiMeshInstance3D:
	var twinkle := true
	## Ring mode (2026-12-17, ship death blasts): set before setup(); particles fly out in the
	## plane perpendicular to this axis (a flat expanding ring) instead of a sphere or a cone.
	var ring_normal := Vector3.ZERO
	var _pos := PackedVector3Array()
	var _vel := PackedVector3Array()
	var _life := PackedFloat32Array()
	var _seed := PackedFloat32Array()
	var _age := 0.0
	var _max_life := 0.0
	var _color := Color.WHITE
	var _size := 1.0

	func setup(center: Vector3, base_vel: Vector3, dir: Vector3, n: int, speed: Vector2, cone_deg: float,
			life: Vector2, color: Color, energy: float, size: float) -> void:
		_color = Color(color.r * energy, color.g * energy, color.b * energy)
		# Size factor in spark core widths (was a world size in metres: 0.2-0.35).
		_size = clampf(size / 0.25, 0.8, 1.4)
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = Fx.spark_quad()
		mm.instance_count = n
		multimesh = mm
		material_override = Fx.spark_material(true, twinkle)
		# Sparks are placed in the shader (screen space): don't let culling drop the batch.
		custom_aabb = AABB(Vector3(-1e7, -1e7, -1e7), Vector3(2e7, 2e7, 2e7))
		var d := dir.normalized() if dir.length_squared() > 0.0001 else Vector3.ZERO
		for i in n:
			var v: Vector3
			if ring_normal != Vector3.ZERO:
				v = ring_normal.cross(Fx.vrand_unit()).normalized()
			elif d == Vector3.ZERO:
				v = Fx.vrand_unit()
			else:
				v = Fx.vspread(d, cone_deg)
			_pos.append(center)
			_vel.append(base_vel + v * Fx.vrand_range(speed.x, speed.y))
			var l := Fx.vrand_range(life.x, life.y)
			_life.append(l)
			_max_life = maxf(_max_life, l)
			_seed.append(Fx.vrandf())
		# Fill every instance now: the batch can be drawn before its first _process, and the
		# GPU buffer's unset instances held garbage (random positions, velocities and colours:
		# bright "tracer ghosts" in random colours, 2026-12-13).
		var obs := Fx.observer_velocity
		for i in n:
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * _size), _pos[i]))
			var rv := _vel[i] - obs
			mm.set_instance_custom_data(i, Color(rv.x, rv.y, rv.z, _seed[i]))
			mm.set_instance_color(i, _color if twinkle else _cool(1.0))

	## Hot spark colour over its life (k = 1 new, 0 gone): white-hot, orange, dull red, dark.
	func _cool(k: float) -> Color:
		var hot := Color(1.0, 0.95, 0.85)
		var orange := Color(1.0, 0.55, 0.2)
		var red := Color(0.6, 0.12, 0.05)
		var c: Color
		if k > 0.75:
			c = hot.lerp(orange, (1.0 - k) / 0.25)
		elif k > 0.35:
			c = orange.lerp(red, (0.75 - k) / 0.4)
		else:
			c = red * (k / 0.35)
		var e := maxf(maxf(_color.r, _color.g), _color.b)
		return Color(c.r * e, c.g * e, c.b * e)

	func _process(_delta: float) -> void:
		var delta := Fx.frame_dt
		_age += delta
		if _age >= _max_life:
			queue_free()
			return
		var mm := multimesh
		var obs := Fx.observer_velocity
		for i in _pos.size():
			_pos[i] += _vel[i] * delta
			var k := 1.0 - _age / _life[i]
			if k <= 0.0:
				mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), _pos[i]))
				continue
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * _size), _pos[i]))
			var rv := _vel[i] - obs
			mm.set_instance_custom_data(i, Color(rv.x, rv.y, rv.z, _seed[i]))
			if twinkle:
				mm.set_instance_color(i, Color(_color.r * k, _color.g * k, _color.b * k, 1.0))
			else:
				mm.set_instance_color(i, _cool(k))


## A shared pool of short-lived sparks (one MultiMesh, ring buffer): flares shed into it
## (Decoy, 2026-12-13). Drawn with the spark shader as hot sparks that cool and fade. Lives under
## Battle._fx_root, so the floating origin moves it like other effects.
class SparkPool extends MultiMeshInstance3D:
	const CAPACITY := 512
	var _pos := PackedVector3Array()
	var _vel := PackedVector3Array()
	var _age := PackedFloat32Array()
	var _life := PackedFloat32Array()
	var _col := PackedColorArray()
	var _next := 0

	func _ready() -> void:
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = Fx.spark_quad()
		mm.instance_count = CAPACITY
		multimesh = mm
		material_override = Fx.spark_material(true)
		custom_aabb = AABB(Vector3(-1e7, -1e7, -1e7), Vector3(2e7, 2e7, 2e7))
		_pos.resize(CAPACITY)
		_vel.resize(CAPACITY)
		_age.resize(CAPACITY)
		_life.resize(CAPACITY)
		_col.resize(CAPACITY)
		clear()

	## Drop every spark (rewind: they belong to the moment just left).
	func clear() -> void:
		for i in CAPACITY:
			_life[i] = 0.0
			if multimesh:
				# Every field, not just the transform (unset data was garbage on the GPU).
				multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
				multimesh.set_instance_color(i, Color(0, 0, 0, 0))
				multimesh.set_instance_custom_data(i, Color(0, 0, 0, 0))

	func emit(pos: Vector3, vel: Vector3, color: Color, life: float) -> void:
		var i := _next
		_next = (_next + 1) % CAPACITY
		# Stored in this node's space (it is moved by the floating origin).
		_pos[i] = to_local(pos)
		_vel[i] = vel
		_age[i] = 0.0
		_life[i] = life
		_col[i] = color

	func _process(_delta: float) -> void:
		var dt := Fx.frame_dt
		var mm := multimesh
		var obs := Fx.observer_velocity
		for i in CAPACITY:
			if _life[i] <= 0.0:
				continue
			_age[i] += dt
			var k := 1.0 - _age[i] / _life[i]
			if k <= 0.0:
				_life[i] = 0.0
				mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), _pos[i]))
				continue
			_pos[i] += _vel[i] * dt
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.8), _pos[i]))
			var rv := _vel[i] - obs
			mm.set_instance_custom_data(i, Color(rv.x, rv.y, rv.z, float(i) * 0.137))
			var c := _col[i]
			# Cools: orange to dull red as it fades.
			var cool := Color(c.r * k, c.g * k * k, c.b * k * k * k)
			mm.set_instance_color(i, cool)

