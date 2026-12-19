class_name DustField
extends MultiMeshInstance3D
## World-fixed dust motes that wrap around the followed ship in a box. They don't move, so
## when the ship moves you see them stream past: the main cue for speed besides stars.
## Speed (2026-12-13, user: "more particles when a ship is moving fast"): each mote is drawn as a
## streak along the ship's motion, as long as the distance it covers in SHUTTER s (a camera's
## motion blur: dots when slow, hair-thin streaks when fast), and the number of motes shown rises
## from COUNT_SLOW to COUNT_FAST with speed. Without streaks, at km/s a mote crossed the box in a
## frame or two and read as flicker, not motion.
## Relative to the enemy (2026-12-13, user: the world-frame version was way too distracting when
## both ships flew fast together): the dust drifts with the followed ship's target, so the streaks
## and the extra motes show your speed relative to the enemy, not to an arbitrary world frame. The
## target's velocity is smoothed over REF_SMOOTH s so a target change or a kill doesn't jerk it.

var follow: Node3D
## Zoomed out (2026-12-19, user: "at high zoom out, the speed dust cut off is visible"): each mote
## fades toward the box's edge (a soft sphere, EDGE_FADE of the radius), and an outer layer
## (`far`: FAR_SCALE x the box and streak cap, motes FAR_WIDTH x as wide, FAR_COUNT_SCALE of the
## motes) fades in as the camera pulls back (FAR_IN distances), so the view never reaches an edge.
const EDGE_FADE := 0.4
const FAR_SCALE := 8.0
const FAR_COUNT_SCALE := 1.0
## Far motes' width x this (not x FAR_SCALE: thin at any zoom), and the near layer's opacity once
## the far one is fully in (the box would read as a denser patch).
const FAR_WIDTH := 3.0
const NEAR_ALPHA_FAR := 0.6
const FAR_IN := Vector2(900.0, 1800.0)
var layer_scale := 1.0
var far: DustField
const REF_SMOOTH := 1.0
var _ref_vel := Vector3.ZERO
var _ref_init := false
## Motes allocated; how many are shown depends on speed.
const COUNT_FAST := 1500  # lighter (2026-12-13, user): was 2500
const COUNT_SLOW := 700
## Speed (m/s) at which the extra motes start to appear, and where they are all shown.
const SPEED_LOW := 300.0
const SPEED_HIGH := 3000.0
## Streak length = speed x SHUTTER, capped at STREAK_MAX (m).
const SHUTTER := 1.0 / 70.0  # was 1/45
const STREAK_MAX := 140.0  # was 220
## Mote size when still (m) and streak width (m).
const DOT := 0.14
var extent := 160.0
var _points: PackedVector3Array = []
var _mat: StandardMaterial3D


func _ready() -> void:
	extent *= layer_scale
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.vertex_color_use_as_albedo = true  # per-mote alpha: the edge fade
	_mat.albedo_color = Color(0.7, 0.7, 0.72, 0.25)
	_mat.albedo_texture = Fx.dot_texture()  # stretched along a streak, its soft ends taper it
	quad.material = _mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = _count(COUNT_FAST)
	mm.visible_instance_count = _count(COUNT_SLOW)
	multimesh = mm
	# Frustum culling would drop the whole set when its origin leaves the view.
	custom_aabb = AABB(Vector3(-1e7, -1e7, -1e7), Vector3(2e7, 2e7, 2e7))
	for i in _count(COUNT_FAST):
		_points.append(Vector3(Fx.vrand_range(-extent, extent), Fx.vrand_range(-extent, extent), Fx.vrand_range(-extent, extent)))
	if layer_scale == 1.0:
		far = DustField.new()
		far.layer_scale = FAR_SCALE
		add_child(far)


func _count(n: int) -> int:
	return n if layer_scale == 1.0 else int(n * FAR_COUNT_SCALE)


## Floating origin (Battle._recenter_world): move the dust with the world.
func shift(off: Vector3) -> void:
	for i in _points.size():
		_points[i] -= off
	if far:
		far.shift(off)


func update_dust(layer_alpha := 1.0) -> void:
	if follow == null:
		return
	var c := follow.global_position
	var cam := get_viewport().get_camera_3d()
	if far:
		far.follow = follow
		var fk := smoothstep(FAR_IN.x, FAR_IN.y, cam.global_position.distance_to(c)) if cam else 0.0
		far.visible = fk > 0.0
		if far.visible:
			far.update_dust(fk)
		layer_alpha *= lerpf(1.0, NEAR_ALPHA_FAR, fk)
	var own: Vector3 = follow.get("velocity") if "velocity" in follow else Vector3.ZERO
	# The dust's frame: the followed ship's target (smoothed); with no target, the ship itself.
	var want := own
	var t: Variant = follow.get("target") if "target" in follow else null
	# Validity first: `is` on a freed object is an error.
	if t != null and is_instance_valid(t) and t is Ship and (t as Ship).alive:
		want = (t as Ship).velocity
	var dt := Fx.frame_dt
	if not _ref_init:
		_ref_init = true
		_ref_vel = want  # no false streaks at battle start
	_ref_vel = _ref_vel.lerp(want, clampf(dt / REF_SMOOTH, 0.0, 1.0)) if dt > 0.0 else _ref_vel
	for i in _points.size():
		_points[i] += _ref_vel * dt
	var vel := own - _ref_vel
	var speed := vel.length()
	var k := clampf((speed - SPEED_LOW) / (SPEED_HIGH - SPEED_LOW), 0.0, 1.0)
	var shown := int(lerpf(_count(COUNT_SLOW), _count(COUNT_FAST), k))
	multimesh.visible_instance_count = shown
	# A touch brighter as speed builds (still faint: visual_style.md).
	_mat.albedo_color = Color(0.7, 0.7, 0.72, (0.2 + 0.04 * k) * layer_alpha)  # was 0.25 + 0.12 k
	# Streak frame: long axis along the motion, the flat side turned toward the camera.
	var to_cam := (cam.global_position - c).normalized() if cam else Vector3.BACK
	var along := vel / speed if speed > 1.0 else Vector3.UP
	# At least one frame of motion (2026-12-17, user: "jittery / laggy" once the AI closed faster):
	# at 60 fps a mote moved farther per frame than its 1/70 s streak, so it jumped instead of
	# streaking. Consecutive frames' streaks now join up, like a camera's full-frame motion blur.
	var shutter := maxf(SHUTTER, dt * 1.05)
	var dot := DOT * (1.0 if layer_scale == 1.0 else FAR_WIDTH)
	var length := maxf(dot, minf(speed * shutter, STREAK_MAX * layer_scale))
	var side := along.cross(to_cam)
	if side.length_squared() < 1e-6:
		side = along.cross(Vector3.RIGHT if absf(along.x) < 0.9 else Vector3.UP)
	side = side.normalized()
	var normal := side.cross(along).normalized()
	var size := extent * 2.0
	for i in shown:
		var rel := _points[i] - c
		rel.x = fposmod(rel.x + extent, size) - extent
		rel.y = fposmod(rel.y + extent, size) - extent
		rel.z = fposmod(rel.z + extent, size) - extent
		var s := 0.5 + float(i % 7) * 0.15
		var b := Basis(side * dot * s, along * maxf(length, dot * s), normal)
		multimesh.set_instance_transform(i, Transform3D(b, c + rel))
		var r := rel.length() / extent
		multimesh.set_instance_color(i, Color(1, 1, 1, 1.0 - smoothstep(1.0 - EDGE_FADE, 1.0, r)))
