class_name Wreck
extends Node3D
## One tumbling chunk of a destroyed ship. Ship._break_apart splits the model's parts into a
## few chunks along the hull and hands each one here. Chunks keep the ship's velocity plus
## a small outward kick, spin slowly, and their torn ends glow white- to orange-hot and cool down
## (since 2026-12-17 only a band along the cut planes, shaders/wreck_part.gdshader; whole parts
## used to glow, reading as orange boxes). Hot chunks shed spark trails from their torn ends, some
## vent a jet of white glints for a few seconds, and they may cook off in 1-2 secondary blasts in
## the first seconds. They persist for the rest of the battle. See docs/ships.md "Destruction".

## Seconds for the hot glow to fall to ~37%.
const COOL_TIME := 3.0

var battle: Battle
## The ship it broke off (rewind removes the wreck when the ship is restored whole).
var ship: Ship
var velocity := Vector3.ZERO
## Axis * radians per second.
var spin := Vector3.ZERO
var _mats: Array[ShaderMaterial] = []
## Torn ends in the chunk's own z (the ship's long axis; INF = the ship's own bow or stern).
var _cuts: Array[float] = []
## Venting (2026-12-17, user): a jet of white glints along _vent_dir (chunk-local) for _vent_left s.
var _vent_dir := Vector3.ZERO
var _vent_left := 0.0
var _vent_timer := 0.0
var _heat := 1.0
## Battle-seconds until each pending secondary blast.
var _secondaries: Array[float] = []
var _spark_timer := 0.0
var _size := 10.0


## Takes over `parts` (MeshInstance3D children of a ship model), keeping their world placement.
func setup(p_battle: Battle, parts: Array, p_velocity: Vector3, p_spin: Vector3, heat: float,
		cut_lo := -INF, cut_hi := INF) -> void:
	battle = p_battle
	velocity = p_velocity
	spin = p_spin
	_heat = heat
	if cut_lo > -INF:
		_cuts.append(cut_lo)
	if cut_hi < INF:
		_cuts.append(cut_hi)
	for mi: MeshInstance3D in parts:
		mi.reparent(self)
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/wreck_part.gdshader")
		var src := mi.material_override as StandardMaterial3D
		var base := src.albedo_color if src else Color(0.7, 0.7, 0.7)
		if mi.material_override is ShaderMaterial:
			var a: Variant = (mi.material_override as ShaderMaterial).get_shader_parameter("albedo")
			if a is Color:
				base = a
		# Glowing parts (windows) and radiators go dark; everything is scorched a little.
		if src and src.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
			base = Color(0.15, 0.15, 0.15)
		var dark := base.darkened(0.35)
		m.set_shader_parameter("albedo", Color(dark.r, dark.g, dark.b))
		m.set_shader_parameter("cut_lo", cut_lo if cut_lo > -INF else -1e6)
		m.set_shader_parameter("cut_hi", cut_hi if cut_hi < INF else 1e6)
		m.set_shader_parameter("part_xform", Projection(mi.transform))
		m.set_shader_parameter("heat", 0.0)
		# Torn pieces (WreckCutter) carry their tear in the vertex colour.
		m.set_shader_parameter("torn", 1.0 if mi.has_meta("torn") else 0.0)
		mi.material_override = m
		_mats.append(m)
	var aabb := AABB()
	for mi: MeshInstance3D in parts:
		aabb = aabb.merge(AABB(mi.position - Vector3.ONE, Vector3.ONE * 2.0))
	_size = maxf(aabb.size.length() * 0.5, 4.0)
	for i in Fx.vrng.randi_range(0, 2):
		_secondaries.append(Fx.vrand_range(0.25, 2.0))
	# About half the larger chunks vent, out of a torn end when they have one.
	if parts.size() > 2 and Fx.vrandf() < 0.5:
		var z := _cuts[Fx.vrng.randi() % _cuts.size()] if not _cuts.is_empty() else 0.0
		_vent_dir = (Vector3(0, 0, signf(z) if z != 0.0 else 1.0) + Fx.vrand_unit() * 0.6).normalized()
		_vent_left = Fx.vrand_range(VENT_TIME.x, VENT_TIME.y)
	_apply_heat()


## Seconds a venting chunk sprays its jet of glints.
const VENT_TIME := Vector2(2.0, 4.0)


func _process(_delta: float) -> void:
	var delta := Fx.frame_dt  # sim time this frame (Fx.frame_dt): moves in step with the ships
	if battle and battle.paused:
		return
	global_position += velocity * delta
	if spin.length_squared() > 0.0:
		global_basis = Basis(spin.normalized(), spin.length() * delta) * global_basis
	for i in range(_secondaries.size() - 1, -1, -1):
		_secondaries[i] -= delta
		if _secondaries[i] <= 0.0:
			_secondaries.remove_at(i)
			battle.spawn_secondary(global_position, velocity, _size * 1.5)
			# The blast shoves the chunk and spins it up, and re-heats it.
			velocity += Fx.vrand_unit() * Fx.vrand_range(20.0, 60.0)
			spin += Fx.vrand_unit() * Fx.vrand_range(0.5, 1.5)
			_heat = minf(_heat + 0.6, 1.2)
	if _heat > 0.01:
		_heat *= exp(-delta / COOL_TIME)
		_apply_heat()
		# Burning chunks shed a trail of sparks while hot, from a torn end.
		_spark_timer -= delta
		if _heat > 0.25 and _spark_timer <= 0.0:
			_spark_timer = 0.08
			var at := global_position
			if not _cuts.is_empty():
				at = global_transform * Vector3(0, 0, _cuts[Fx.vrng.randi() % _cuts.size()])
			battle.spawn_debris(at, velocity, Vector3.ZERO, 3, Vector2(5, 30), 180.0, Vector2(0.4, 1.2), Color(1.0, 0.5, 0.2), 4.0 * _heat, 0.2, false)
	# Venting: a thin jet of white glints (escaping air freezing) out of the chunk.
	if _vent_left > 0.0:
		_vent_left -= delta
		_vent_timer -= delta
		if _vent_timer <= 0.0:
			_vent_timer = 0.05
			var dir := global_basis * _vent_dir
			var k := clampf(_vent_left / 1.0, 0.2, 1.0)  # thins out over its last second
			battle.spawn_debris(global_position + dir * _size * 0.5, velocity, dir, int(5 * k) + 1, Vector2(40, 140), 7.0, Vector2(0.6, 1.4), Color(0.9, 0.95, 1.0), 2.2, 0.2, true)


func _apply_heat() -> void:
	for m in _mats:
		m.set_shader_parameter("heat", _heat)
