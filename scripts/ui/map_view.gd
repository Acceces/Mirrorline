class_name MapView
extends Control
## The map (docs/map.md "Built: first step"), two fixed pictures (2026-12-24, user: no moving, zooming
## or turning): the solar system from above, dust and all, and, by clicking a region, its planet with
## moons, stations, derelicts and convoys on their orbits. Each picture is a backdrop rendered once in
## detail (map_system / map_region.gdshader) with 3D models over it. The flagship travels between
## places and transfers between regions while the clock runs and the planets orbit. Panels: the
## ship (left), the region or the selected place with what can be done there (right). Field Console
## style (docs/ui_style.md). Reads and moves RunState; duels are Main's (fight_requested).

signal fight_requested
signal leave_requested

const MARGIN := 16.0
const SHIP_WIDTH := 300.0
const INFO_WIDTH := 330.0
const FOV := 30.0
## The system camera's angle above the orbits' plane, and what it frames.
const PITCH := deg_to_rad(50.0)
const SYSTEM_RADIUS := 73.0
## Seconds between the system and a region: into the dark and out again.
const FLY_TIME := 0.8
## Half the region picture's height at the planet (chart units), and the camera's shift down so the
## orbits' near half fits.
const REGION_HALF := 5.0
const REGION_DROP := 0.5
## The belt's rocks' key light at Earth; SolarMap.sunlight scales it by region.
const SUN_ENERGY := 2.6
## Seconds the clock animation of a move takes: within a region, between regions, docked repair.
const TRAVEL_TIME := 1.8
const TRANSFER_TIME := 3.0
const REPAIR_TIME := 1.0
const PICK_RADIUS := 24.0
const TYPE_NAMES := {"station": "Station", "moon": "Moon", "derelict": "Derelict network", "fleet": "Convoy"}

var run: RunState
## Start on the system chart and fly down (a new run), instead of in the flagship's region.
var intro := false

var _container: SubViewportContainer
var _viewport: SubViewport
var _cam_system: Camera3D
var _cam_region: Camera3D
var _shade: ColorRect            # the dark between the two pictures
var _overlay: Control
var _px := 1.0
var _system_root: Node3D
var _region_root: Node3D
var _backdrops: Array = []       # [system, region]: {"view": SubViewport, "mat": ShaderMaterial}
var _bodies: Dictionary = {}     # region id -> planet node on the system chart
var _place_nodes: Dictionary = {}  # place id -> node in the region picture
var _flagship: Node3D
var _debris: Node3D              # the Cascade's drifts past Neptune (system chart)
var _plane: ShaderMaterial       # swarm shadows and survey lines (system chart)
var _spin := 0.0                 # how far the swarm has turned, radians
var _planet: MeshInstance3D       # the region picture's planet
var _light: DirectionalLight3D
var _sun_dir := Vector3.ZERO     # what the region picture was last lit from

## The region looked at (always set; kept while the camera is on the system chart).
var _view := ""
## 0 the system, 1 inside _view, and where it is heading (the picture changes at 0.5).
var _layer := 0.0
var _layer_to := 1.0
var _hover := ""                 # region or place id under the mouse
var _selected := ""              # place id
## The move being animated: {"kind", "id", "t", "time", "from" (hours), "hours", "start" (position)}.
var _move: Dictionary = {}
## A transfer waiting for the camera to reach the system chart.
var _transfer_to := ""

var _info_box: VBoxContainer
var _action: Button
var _action_fn := Callable()
var _ship_panel: ConsolePanel
var _ship_bar: Control
var _integrity_shown := 0.0
var _confirm: Control


func _ready() -> void:
	theme = UiStyle.theme()
	size = get_viewport_rect().size
	get_viewport().size_changed.connect(func() -> void: size = get_viewport_rect().size)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_view = run.region
	_layer = 0.0 if intro else 1.0
	_selected = run.place
	_build_world()
	_open_region(_view)
	_shade = ColorRect.new()
	_shade.color = Color(0.004, 0.008, 0.012)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	_build_ship_panel()
	_info_box = VBoxContainer.new()
	_info_box.anchor_left = 1.0
	_info_box.anchor_right = 1.0
	_info_box.offset_left = -MARGIN - INFO_WIDTH
	_info_box.offset_right = -MARGIN
	_info_box.offset_top = MARGIN
	_info_box.add_theme_constant_override("separation", 10)
	add_child(_info_box)
	_refresh_info()


# ------------------------------------------------------------------ the 3D scene

func _build_world() -> void:
	_container = SubViewportContainer.new()
	_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_container.stretch = false
	clip_contents = true
	add_child(_container)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.use_debanding = true
	_viewport.positional_shadow_atlas_size = 0
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_container.add_child(_viewport)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED  # night sides are black (user)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 3.0
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_hdr_threshold = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	_viewport.add_child(we)

	_system_root = Node3D.new()
	_viewport.add_child(_system_root)
	_region_root = Node3D.new()
	_viewport.add_child(_region_root)
	var half := tan(deg_to_rad(FOV * 0.5))
	_cam_system = Camera3D.new()
	_cam_region = Camera3D.new()
	for c: Camera3D in [_cam_system, _cam_region]:
		c.fov = FOV
		c.near = 0.5
		c.far = 1000.0
		_viewport.add_child(c)
	# The near half of the chart takes more of the screen, so the camera aims a little nearer.
	var aim := Vector3(0, 0, SYSTEM_RADIUS * 0.13)
	_cam_system.look_at_from_position(aim + Vector3(0, sin(PITCH), cos(PITCH)) * SYSTEM_RADIUS * sin(PITCH) / half * 1.3, aim)
	_cam_region.look_at_from_position(Vector3(0, sin(PITCH), cos(PITCH)) * REGION_HALF / half, Vector3.ZERO)
	_cam_region.v_offset = -REGION_DROP
	_backdrops = [_add_backdrop(_system_root, "map_system"), _add_backdrop(_region_root, "map_region")]
	# The region's planet as a solid body wearing its piece of the backdrop.
	_planet = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radial_segments = 96
	ball.rings = 48
	ball.radius = 1.0
	ball.height = 2.0
	_planet.mesh = ball
	var cut := ShaderMaterial.new()
	cut.shader = load("res://shaders/map_cutout.gdshader")
	cut.set_shader_parameter("tex", (_backdrops[1]["view"] as SubViewport).get_texture())
	_planet.material_override = cut
	_planet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_region_root.add_child(_planet)
	_backdrops[1]["mat"].set_shader_parameter("plane_n", _cam_region.basis.inverse() * Vector3.UP)
	_backdrops[0]["mat"].set_shader_parameter("cam_pos", _cam_system.position)
	_backdrops[0]["mat"].set_shader_parameter("cam_basis", _cam_system.basis)
	_backdrops[0]["mat"].set_shader_parameter("seed", float(run.seed % 97) * 1.7)
	_light = DirectionalLight3D.new()
	_light.light_color = Color(1.0, 0.96, 0.9)
	_light.shadow_enabled = true
	_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_light.directional_shadow_max_distance = 40.0
	_region_root.add_child(_light)

	# Looks come from the run seed (a generator of their own), so the chart is the same every visit.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run.seed, "look"])
	# The swarm: hundreds of mirror networks round the Sun, in uneven patches (docs/lore.md).
	_system_root.add_child(MapModels.flakes(5200, 4.2, 8.0, 0.3, Vector2(0.03, 0.09), Color(1.5, 1.1, 0.75), rng, 90))
	for r: Dictionary in SolarMap.REGIONS:
		if r["id"] == "sun":
			_bodies["sun"] = MapModels.sun(0.55)
			_system_root.add_child(_bodies["sun"])
			continue
		_system_root.add_child(MapModels.orbit(float(r["ring"]), Color(0.62, 0.72, 0.78, 0.055)))
		if r["id"] == "belt":
			_system_root.add_child(MapModels.flakes(9000, float(r["ring"]) - 2.4, float(r["ring"]) + 2.4, 0.5, Vector2(0.025, 0.085), Color(0.42, 0.42, 0.42), rng))
		var holder := Node3D.new()
		var look := int(r["look"])
		var b := MapModels.body(0 if look == 5 else look, r["a"], r["b"], float(r["radius"]) * 0.85, rng.randf() * 40.0, 0.0 if look == 0 else 0.9)
		# Seen from above, so the poles lean up the screen or every planet would show its cap.
		b.rotation = Vector3(-0.6, 0, 0.12)
		holder.add_child(b)
		if r["id"] == "saturn":
			b.rotation = Vector3(-0.45, 0, 0.3)
			var rg := MapModels.rings(float(r["radius"]) * 0.85)
			rg.rotation = b.rotation
			holder.add_child(rg)
		_system_root.add_child(holder)
		_bodies[r["id"]] = holder
	_debris = MapModels.debris(30000, 75.0, 158.0, run.seed)
	_system_root.add_child(_debris)
	var sheet := MeshInstance3D.new()
	sheet.mesh = PlaneMesh.new()
	(sheet.mesh as PlaneMesh).size = Vector2(400, 400)
	_plane = ShaderMaterial.new()
	_plane.shader = load("res://shaders/map_plane.gdshader")
	_plane.set_shader_parameter("seed", float(run.seed % 89) * 1.3)
	sheet.material_override = _plane
	_system_root.add_child(sheet)
	_flagship = MapModels.flagship(rng)
	_region_root.add_child(_flagship)


## A backdrop: `shader` drawn once into a texture (again when the window's size changes), shown
## behind everything under `root`.
func _add_backdrop(root: Node3D, shader: String) -> Dictionary:
	var v := SubViewport.new()
	v.disable_3d = true
	v.use_hdr_2d = true
	v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(v)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/%s.gdshader" % shader)
	rect.material = mat
	v.add_child(rect)
	var quad := MeshInstance3D.new()
	quad.mesh = QuadMesh.new()
	quad.extra_cull_margin = 16000.0
	var show := ShaderMaterial.new()
	show.shader = load("res://shaders/map_backdrop.gdshader")
	show.set_shader_parameter("tex", v.get_texture())
	quad.material_override = show
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(quad)
	return {"view": v, "mat": mat}


func _render_backdrop(k: int) -> void:
	var v: SubViewport = _backdrops[k]["view"]
	if v.size != _viewport.size:
		v.size = _viewport.size
	var half := tan(deg_to_rad(FOV * 0.5))
	var aspect := float(v.size.x) / float(v.size.y)
	if k == 0:
		_backdrops[0]["mat"].set_shader_parameter("tan_half", Vector2(half * aspect, half))
	else:
		_backdrops[1]["mat"].set_shader_parameter("aspect", aspect)
		_backdrops[1]["mat"].set_shader_parameter("pixel", Vector2.ONE / Vector2(v.size))
	v.render_target_update_mode = SubViewport.UPDATE_ONCE


## Sets up region `id`'s picture: its planet and its places (the previous region's go away).
func _open_region(id: String) -> void:
	_view = id
	for n: Node3D in _place_nodes.values():
		n.queue_free()
	_place_nodes.clear()
	var r := SolarMap.region(id)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run.seed, "look", id])
	var big := SolarMap.near_radius(r)
	_planet.scale = Vector3.ONE * big * 0.99
	# The camera sees a ball this near a touch larger than its radius.
	var far := REGION_HALF / tan(deg_to_rad(FOV * 0.5))
	var drawn := big / REGION_HALF / sqrt(1.0 - pow(big / far, 2.0))
	var m: ShaderMaterial = _backdrops[1]["mat"]
	for kv: Array in [["kind", r["look"]], ["col_a", r["a"]], ["col_b", r["b"]], ["seed", rng.randf() * 60.0],
			["center", Vector2(0, REGION_DROP / REGION_HALF)], ["radius", drawn], ["rings", id == "saturn"],
			["air", 0.12 if int(r["look"]) == 0 else (0.45 if int(r["look"]) == 5 else 1.0)]]:
		m.set_shader_parameter(kv[0], kv[1])
	# At the Sun the light comes from the middle; anywhere else _aim_sun sets it, below.
	_light.visible = id != "sun"
	if id == "sun":
		var swarm := MapModels.flakes(9000, big + 0.5, SolarMap.OUTER + 0.7, 0.12, Vector2(0.006, 0.019), Color(1.15, 0.78, 0.48), rng, 90)
		_region_root.add_child(swarm)
		_place_nodes["swarm"] = swarm
	if id == "belt":
		var rocks := MapModels.rocks(1500, 12.0, rng)
		_region_root.add_child(rocks)
		_place_nodes["rocks"] = rocks
	for p: Dictionary in run.map.places[id]:
		var line := MapModels.orbit(float(p["orbit"]), Color(0.62, 0.74, 0.80, 0.075))
		_region_root.add_child(line)
		_place_nodes["orbit " + String(p["id"])] = line
		var n := Node3D.new()
		var model: Node3D
		match String(p["type"]):
			"moon":
				model = MapModels.body(0, Color("#a19d95"), Color("#5a5752"), _drawn_radius(p), rng.randf() * 40.0)
			"station":
				model = MapModels.station(rng)
			"derelict":
				model = MapModels.derelict(rng)
			_:
				model = MapModels.fleet(rng)
				n.visible = SolarMap.guarded(p)  # a beaten convoy is gone
		n.add_child(model)
		_region_root.add_child(n)
		_place_nodes[p["id"]] = n
	_sun_dir = Vector3.ZERO
	_aim_sun()


## Lights the region picture from where the Sun really is, seen from its planet (2026-12-24, user;
## it was always the top right). The planet's lit face is part of the backdrop, so that is drawn
## again once the planet has moved far enough round the Sun to show.
func _aim_sun() -> void:
	var dir := run.map.sunward(_view, run.hours)
	if _sun_dir != Vector3.ZERO and dir.angle_to(_sun_dir) < deg_to_rad(1.5):
		return
	if _view == "sun":
		if _sun_dir == Vector3.ZERO:
			_sun_dir = Vector3.UP
			_render_backdrop(1)
		return
	_sun_dir = dir
	# Saturn's axis leans, so its rings catch light on the side we see.
	var lit := (dir + Vector3.UP * (0.35 if _view == "saturn" else 0.0)).normalized()
	var bright := SolarMap.sunlight(_view)
	_backdrops[1]["mat"].set_shader_parameter("sunlight", bright)
	_light.light_energy = SUN_ENERGY * bright
	_backdrops[1]["mat"].set_shader_parameter("sun", _cam_region.basis.inverse() * lit)
	_render_backdrop(1)
	for p: Dictionary in run.map.places[_view]:
		if p["type"] == "moon":
			var ball := _place_nodes[p["id"]].get_child(0) as MeshInstance3D
			(ball.material_override as ShaderMaterial).set_shader_parameter("sun_dir", dir)
			(ball.material_override as ShaderMaterial).set_shader_parameter("sunlight", bright)
	# The models' light is lifted a little, or everything seen from above would be in shade.
	_light.look_at_from_position(dir + Vector3.UP * 0.55, Vector3.ZERO)


func _process(delta: float) -> void:
	_step_camera(delta)
	_step_move(delta)
	_place_all(delta)
	_fit_resolution()
	_hover = _pick(get_local_mouse_position()) if _over_map() and _move.is_empty() and _confirm == null else ""
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _hover != "" else Control.CURSOR_ARROW
	_overlay.queue_redraw()
	if _integrity_shown != run.integrity:  # a repair changes it while the panel is up
		_integrity_shown = run.integrity
		_ship_panel.tag = "INTEGRITY %d%%" % roundi(run.integrity * 100.0)
		_ship_panel.tag_color = UiStyle.health_color(run.integrity)
		_ship_panel.queue_redraw()
		_ship_bar.queue_redraw()


func _step_camera(delta: float) -> void:
	_layer = move_toward(_layer, _layer_to, delta / FLY_TIME)
	if _layer == 0.0 and _transfer_to != "":
		var id := _transfer_to
		_transfer_to = ""
		_begin_move("transfer", id, run.hours_to_region(id), TRANSFER_TIME)


func _step_move(delta: float) -> void:
	if _move.is_empty():
		return
	_move["t"] = minf(float(_move["t"]) + delta / float(_move["time"]), 1.0)
	var end := float(_move["from"]) + float(_move["hours"])
	run.hours = lerpf(float(_move["from"]), end, smoothstep(0.0, 1.0, float(_move["t"])))
	if float(_move["t"]) < 1.0:
		return
	var m := _move
	_move = {}
	match String(m["kind"]):
		"travel":
			run.arrive_place(m["id"], end)
		"transfer":
			run.arrive_region(m["id"], end)
			_open_region(run.region)
			_selected = run.place
			_layer_to = 1.0
		"repair":
			run.finish_repair(end)
	_refresh_info()


## Puts every body and the flagship where the clock says, and shows the right picture.
func _place_all(delta: float) -> void:
	for id: String in _bodies:
		(_bodies[id] as Node3D).position = run.map.region_pos(id, run.hours)
	for p: Dictionary in run.map.places[_view]:
		var n: Node3D = _place_nodes[p["id"]]
		n.position = _spot(p)
		if p["type"] == "station":
			(n.get_child(0) as Node3D).rotate_object_local(Vector3.UP, delta * 0.1)
		elif p["type"] == "fleet":
			n.rotation.y = _heading(_along(p))
	# The swarm turns with the calendar, and a little even while the clock stands still.
	_spin += delta * 0.006
	_plane.set_shader_parameter("turn", _spin + TAU * run.hours / (24.0 * 25.0))
	_debris.rotation.y = _spin * 0.12
	_place_flagship()
	if _layer > 0.0:
		_aim_sun()
	var region := _layer >= 0.5
	_system_root.visible = not region
	_region_root.visible = region
	(_cam_region if region else _cam_system).current = true
	# The dive: the system swells towards the region going under, the region settles out of it.
	_shade.modulate.a = smoothstep(0.0, 1.0, 1.0 - absf(_layer - 0.5) * 2.0)
	var grow := 1.0 + 0.05 * (1.0 - UiStyle.ease_out((_layer - 0.5) * 2.0)) if region else 1.0 + 1.1 * pow(_layer * 2.0, 2.0)
	var pivot := size * 0.5 if region else _screen((_bodies[_view] as Node3D).position)
	_container.scale = Vector2.ONE * grow / _px
	_container.position = pivot * (1.0 - grow)


func _place_flagship() -> void:
	_flagship.visible = run.region == _view and _move.get("kind", "") != "transfer"
	if not _flagship.visible:
		return
	var here := _flagship_pos()
	var ahead := _along(run.here())  # berthed: nose along the orbit
	if _move.get("kind", "") == "travel":
		ahead = _move_target() - here
	_flagship.position = here
	if ahead.length() > 0.05:
		_flagship.rotation.y = lerp_angle(_flagship.rotation.y, _heading(ahead), 0.12) if _flagship.has_meta("set") else _heading(ahead)
		_flagship.set_meta("set", true)


## The yaw that points a model's nose (-Z) along `dir`; the way a place moves on its orbit.
static func _heading(dir: Vector3) -> float:
	return atan2(-dir.x, -dir.z)


func _along(p: Dictionary) -> Vector3:
	return Vector3.UP.cross(_spot(p))


## A place's spot in the region picture.
func _spot(p: Dictionary) -> Vector3:
	return SolarMap.place_pos(p, run.hours)


func _drawn_radius(p: Dictionary) -> float:
	return float(p["radius"]) * (0.95 if p["type"] == "moon" else 0.62)


## The flagship's position: alongside its place, on its way there, or on the system chart.
func _flagship_pos() -> Vector3:
	if _move.is_empty() or _move["kind"] == "repair":
		return _alongside(run.here())
	var at := (_move["start"] as Vector3).lerp(_move_target(), smoothstep(0.0, 1.0, float(_move["t"])))
	# Around the planet, not through it.
	var clear := SolarMap.near_radius(SolarMap.region(run.region)) + 0.5
	if _move["kind"] == "travel" and at.length() < clear:
		at = (at if at.length() > 0.01 else Vector3.RIGHT).normalized() * clear
	return at


func _move_target() -> Vector3:
	if _move["kind"] == "transfer":
		return run.map.region_pos(_move["id"], run.hours)
	return _alongside(run.map.place(run.region, _move["id"]))


## Just behind a place on its orbit, clear of its model.
func _alongside(p: Dictionary) -> Vector3:
	return SolarMap.on_orbit(p, run.hours, _drawn_radius(p) + 0.16)


func _fit_resolution() -> void:
	_px = maxf(get_viewport().get_final_transform().get_scale().x, 0.25)
	var want := Vector2i((size * _px).round())
	if want.x > 1 and want.y > 1 and _viewport.size != want:
		_viewport.size = want
		_container.size = Vector2(want)
		for k in 2:
			_render_backdrop(k)


## Where a point of the system chart or of the region picture is on the screen.
func _screen(world: Vector3, region := false) -> Vector2:
	return (_cam_region if region else _cam_system).unproject_position(world) / _px


## Pixels one unit covers at `world`.
func _unit_px(world: Vector3, region := false) -> float:
	var c := _cam_region if region else _cam_system
	return size.y * 0.5 / (tan(deg_to_rad(FOV * 0.5)) * maxf(-(c.global_transform.affine_inverse() * world).z, 0.01))


# ------------------------------------------------------------------ input

func _in_region() -> bool:
	return _layer_to > 0.5


func _over_map() -> bool:
	var h := get_viewport().gui_get_hovered_control()
	return h == null or h == self


## The region (system chart) or place (inside a region) under `at`, or "".
func _pick(at: Vector2) -> String:
	if _layer != _layer_to:
		return ""
	var best := ""
	var best_d := INF
	if _in_region():
		for p: Dictionary in _shown_places():
			var d := _screen(_spot(p), true).distance_to(at)
			if d < maxf(PICK_RADIUS, _drawn_radius(p) * _unit_px(_spot(p), true) + 6.0) and d < best_d:
				best_d = d
				best = p["id"]
	else:
		for r: Dictionary in SolarMap.REGIONS:
			var w: Vector3 = (_bodies[r["id"]] as Node3D).position
			var d := _screen(w).distance_to(at)
			# The Sun is picked by its swarm, but a planet in front of it wins.
			var reach := 7.0 * _unit_px(w) if r["id"] == "sun" else maxf(PICK_RADIUS, float(r["radius"]) * 0.85 * _unit_px(w) + 8.0)
			if d < reach and (d < best_d or best == "sun") and not (r["id"] == "sun" and best != ""):
				best_d = d
				best = r["id"]
	return best


## The open region's places that exist (a beaten convoy is gone unless the flagship is still there).
func _shown_places() -> Array:
	return (run.map.places[_view] as Array).filter(func(p: Dictionary) -> bool:
		return p["type"] != "fleet" or SolarMap.guarded(p) or (_view == run.region and p["id"] == run.place))


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or _confirm != null:
		return
	if mb.button_index == MOUSE_BUTTON_LEFT:
		_click(mb.position)
	elif mb.button_index == MOUSE_BUTTON_RIGHT and _in_region():
		show_system()


func _click(at: Vector2) -> void:
	if not _move.is_empty() or _transfer_to != "":
		return
	var id := _pick(at)
	if _in_region():
		select(id)
	elif id != "":
		show_region(id)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if _confirm != null:
		_close_confirm()
	elif _in_region():
		show_system()
	elif _move.is_empty() and _transfer_to == "":
		_ask_leave()


func show_system() -> void:
	if _transfer_to != "" or not _move.is_empty():
		return
	_layer_to = 0.0
	_refresh_info()


## Jumps straight to a view, without the flight: "system" or a region id (--run-view).
func open_at(what: String) -> void:
	if what == "system":
		show_system()
	else:
		show_region(what)
	_layer = _layer_to


func show_region(id: String) -> void:
	if id != _view:
		_open_region(id)
	_selected = run.place if id == run.region else ""
	_layer_to = 1.0
	_refresh_info()


## Selects a place in the open region ("" none: the panel shows the region).
func select(id: String) -> void:
	_selected = id
	_refresh_info()


## Presses the panel's action, if it has one (also used by --run-autoplay).
func act() -> bool:
	if not _action_fn.is_valid() or busy():
		return false
	_action_fn.call()
	return true


func busy() -> bool:
	return not _move.is_empty() or _transfer_to != "" or _layer != _layer_to


func _begin_move(kind: String, id: String, hours: float, time: float) -> void:
	var start := run.map.region_pos(run.region, run.hours) if kind == "transfer" else _flagship_pos()
	_move = {"kind": kind, "id": id, "t": 0.0, "time": time, "from": run.hours, "hours": hours, "start": start}
	_refresh_info()


func _travel(id: String) -> void:
	_begin_move("travel", id, run.hours_to_place(id), TRAVEL_TIME)


func _transfer() -> void:
	_transfer_to = _view
	_layer_to = 0.0
	_refresh_info()


func _repair() -> void:
	_begin_move("repair", run.place, run.repair_hours(), REPAIR_TIME)


# ------------------------------------------------------------------ panels

func _build_ship_panel() -> void:
	var panel := ConsolePanel.new("Ship", "INTEGRITY %d%%" % roundi(run.integrity * 100.0), UiStyle.health_color(run.integrity))
	panel.position = Vector2(MARGIN, MARGIN)
	panel.custom_minimum_size = Vector2(SHIP_WIDTH, 0)
	panel.add_child(_ship_list())
	add_child(panel)
	_ship_panel = panel


## Modules, gear and weapons, one line each.
func _ship_list() -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(0, 10)
	bar.draw.connect(func() -> void: UiStyle.draw_bar(bar, Rect2(Vector2.ZERO, bar.size), run.integrity, UiStyle.health_color(run.integrity)))
	v.add_child(bar)
	_ship_bar = bar
	var hull := GameDB.get_hull(String(run.ship["hull"]))
	v.add_child(ConsoleSection.new("Hardpoints"))
	for hp: Dictionary in hull.hardpoints:
		var w := GameDB.get_weapon(String((run.ship["loadout"] as Dictionary).get(hp["id"], "")))
		if w:
			v.add_child(_line(w.display_name, String(hp["id"]).capitalize(), InfoText.weapon(w)))
	v.add_child(ConsoleSection.new("Modules"))
	var mods: Dictionary = run.ship["modules"]
	for group: String in ModuleDef.SLOTS:
		for mid: String in mods.get(group, []):
			var m := GameDB.get_module(mid)
			if m:
				v.add_child(_line(m.display_name, String(RewardView.GROUP_NAMES.get(group, group)), Tooltips.compose(m.description, Array(m.pros), [], Array(m.cons))))
	var gear: Array = run.ship["abilities"]
	v.add_child(ConsoleSection.new("Gear", "%d / %d" % [gear.size(), hull.gear_slots]))
	for id: String in gear:
		v.add_child(_line(String(Ability.DEFS[id]["name"]), "", RewardView.gear_tooltip(id)))
	for k in hull.gear_slots - gear.size():
		v.add_child(_line("Empty", "", "", true))
	return v


func _line(text: String, caption: String, tooltip := "", faint := false) -> Control:
	var h := HBoxContainer.new()
	var l := UiStyle.body_label(text, 13, UiStyle.TEXT_FAINT if faint else UiStyle.TEXT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	if caption != "":
		h.add_child(UiStyle.caps_label(caption, 9, UiStyle.TEXT_MUTED))
	if tooltip != "":
		Tooltips.attach(l, tooltip)
	return h


## Rebuilds the right panel: the selected place, the open region, or nothing on the system chart.
func _refresh_info() -> void:
	for c in _info_box.get_children():
		c.queue_free()
	_action = null
	_action_fn = Callable()
	if not _move.is_empty() or _transfer_to != "" or not _in_region():
		return
	# The region's list stays put on top; the selected place and what can be done there under it.
	var p := run.map.place(_view, _selected) if _selected != "" else {}
	_info_box.add_child(_region_panel(p.is_empty()))
	if p.is_empty():
		return
	var panel := _place_panel(p)
	_info_box.add_child(panel)
	panel.modulate.a = 0.0
	panel.create_tween().tween_property(panel, "modulate:a", 1.0, 0.15)


func _region_panel(with_action: bool) -> ConsolePanel:
	var r := SolarMap.region(_view)
	var here := _view == run.region
	var panel := ConsolePanel.new(r["name"], "FLAGSHIP HERE" if here else "", UiStyle.GOOD)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	for p: Dictionary in _shown_places():
		v.add_child(_place_row(p))
	if with_action and not here:
		_add_action(v, "Transfer", SolarMap.fmt_hours(run.hours_to_region(_view)), _transfer)
	return panel


## A place in the region's list: its name and what it is; hovering marks it on the map.
func _place_row(p: Dictionary) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 34)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.set_meta("place", p["id"])
	b.draw.connect(func() -> void:
		var on: bool = b.is_hovered() or p["id"] == _selected
		b.draw_rect(Rect2(0, 0, 3, b.size.y), UiStyle.ACCENT if on else _place_color(p), true)
		UiStyle.draw_text(b, Vector2(14, 22), p["name"], UiStyle.ACCENT_TEXT if on else UiStyle.TEXT, 13)
		UiStyle.draw_label(b, Vector2(0, 21), _place_tag(p), _place_color(p) if SolarMap.guarded(p) else UiStyle.TEXT_MUTED, HORIZONTAL_ALIGNMENT_RIGHT, b.size.x - 10.0, 9))
	b.pressed.connect(select.bind(String(p["id"])))
	return b


func _place_panel(p: Dictionary) -> ConsolePanel:
	var here: bool = _view == run.region and p["id"] == run.place
	var panel := ConsolePanel.new(p["name"], "FLAGSHIP HERE" if here else "", UiStyle.GOOD)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	v.add_child(_line(TYPE_NAMES[p["type"]], String(SolarMap.region(_view)["name"])))
	if SolarMap.guarded(p):
		# Examining an enemy (docs/map.md): the ship's type and who flies it, never its gear.
		var pers := GameDB.get_personality(String(p["personality"]))
		var skill := GameDB.get_skill(String(p["skill"]))
		v.add_child(ConsoleSection.new("Guarded by" if p["type"] == "derelict" else "Escort"))
		v.add_child(_line(GameDB.get_hull("harrow").display_name, "Ship"))
		v.add_child(_line(pers.display_name, "Style", pers.description))
		v.add_child(_line(skill.display_name, "Skill"))
	elif p.has("skill"):
		v.add_child(_line("Cleared", "", "", true))
	if here:
		if SolarMap.guarded(p):
			_add_action(v, "Engage", "", func() -> void: fight_requested.emit())
			UiStyle.make_red(_action, self)
		elif run.can_repair():
			_add_action(v, "Repair to 100%", SolarMap.fmt_hours(run.repair_hours()), _repair)
	elif _view == run.region:
		_add_action(v, "Travel", SolarMap.fmt_hours(run.hours_to_place(p["id"])), _travel.bind(String(p["id"])))
	else:
		_add_action(v, "Transfer to %s" % SolarMap.region(_view)["name"], SolarMap.fmt_hours(run.hours_to_region(_view)), _transfer)
	return panel


func _add_action(v: VBoxContainer, text: String, cost: String, fn: Callable) -> void:
	_action = Button.new()
	_action.custom_minimum_size = Vector2(0, 38)
	_action.text = text.to_upper() + ("   %s" % cost if cost != "" else "")
	_action.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_action.pressed.connect(func() -> void: act())
	_action_fn = fn
	v.add_child(_action)


func _place_color(p: Dictionary) -> Color:
	if SolarMap.guarded(p):
		return UiStyle.HOSTILE
	return UiStyle.FRIENDLY if p["type"] == "station" else UiStyle.TEXT_MUTED


func _place_tag(p: Dictionary) -> String:
	if p["type"] == "moon":
		return ""  # its name says it
	if SolarMap.guarded(p):
		return "Guarded" if p["type"] == "derelict" else "Convoy"
	if p.has("skill"):
		return "Cleared"
	return TYPE_NAMES[p["type"]]


## Runs aren't saved yet, so leaving asks first.
func _ask_leave() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_confirm = shade
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.add_child(c)
	var panel := ConsolePanel.new("Abandon run")
	panel.opaque = true
	panel.custom_minimum_size = Vector2(380, 0)
	c.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	v.add_child(UiStyle.body_label("The run is not saved and will be lost."))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)
	var stay := Button.new()
	stay.text = "STAY"
	var go := Button.new()
	go.text = "ABANDON RUN"
	for b: Button in [stay, go]:
		b.custom_minimum_size = Vector2(0, 36)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)
	UiStyle.make_red(go, self)
	stay.pressed.connect(_close_confirm)
	go.pressed.connect(func() -> void: leave_requested.emit())
	stay.grab_focus()
	shade.modulate.a = 0.0
	shade.create_tween().tween_property(shade, "modulate:a", 1.0, 0.12)


func _close_confirm() -> void:
	if _confirm:
		_confirm.queue_free()
		_confirm = null


# ------------------------------------------------------------------ overlay

func _draw_overlay() -> void:
	var c := _overlay
	var sys := clampf(1.0 - _layer * 3.0, 0.0, 1.0)
	var reg := clampf((_layer - 0.6) / 0.4, 0.0, 1.0)
	if sys > 0.0:
		_draw_regions(c, sys)
	if reg > 0.0:
		_draw_places(c, reg)
	if _move.get("kind", "") == "transfer":
		_draw_transfer(c)
	_draw_clock(c)
	# Where we are and how to go back, bottom left.
	if busy():
		return
	var keys := Controls.action_text("pause").to_upper()
	UiStyle.draw_label(c, Vector2(MARGIN, size.y - MARGIN), ("%s  |  SYSTEM" if _in_region() else "%s  |  ABANDON RUN") % keys, UiStyle.TEXT_FAINT)


## Day and hour since the run began, top centre.
func _draw_clock(c: Control) -> void:
	var h := int(run.hours)
	var title := "Solar system" if not _in_region() else String(SolarMap.region(_view)["name"])
	UiStyle.draw_title(c, Vector2(0, MARGIN + 18.0), title, UiStyle.TEXT_STRONG, HORIZONTAL_ALIGNMENT_CENTER, size.x, 20)
	UiStyle.draw_label(c, Vector2(0, MARGIN + 38.0), "Day %d  %02d:00" % [h / 24 + 1, h % 24], UiStyle.ACCENT_TEXT if not _move.is_empty() else UiStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER, size.x, 11)


func _draw_regions(c: Control, a: float) -> void:
	_draw_survey(c, a)
	for r: Dictionary in SolarMap.REGIONS:
		var id: String = r["id"]
		var w: Vector3 = (_bodies[id] as Node3D).position
		var at := _screen(w)
		var rad := maxf(float(r["radius"]) * 0.85 * _unit_px(w), 5.0)
		if id == "saturn":
			rad *= 1.6
		elif id == "sun":
			rad = 6.4 * _unit_px(w)  # its label clears the swarm
		var here: bool = id == run.region and _move.get("kind", "") != "transfer"
		var hot := id == _hover
		var col := UiStyle.ACCENT_TEXT if hot else UiStyle.TEXT
		# Mercury and Venus above the Sun's line are labelled above, clear of the swarm.
		var up: bool = float(r["ring"]) < 20.0 and at.y < _screen(Vector3.ZERO).y
		var y := at.y - rad - 24.0 if up else at.y + rad + 20.0
		UiStyle.draw_title(c, Vector2(at.x - 100.0, y), r["name"], Color(col, a), HORIZONTAL_ALIGNMENT_CENTER, 200.0, 12)
		if here:
			UiStyle.draw_label(c, Vector2(at.x - 100.0, y + 15.0), "Flagship", Color(UiStyle.GOOD, a), HORIZONTAL_ALIGNMENT_CENTER, 200.0, 9)
			_draw_flag_mark(c, at + Vector2(0, -rad - (50.0 if up else 11.0)), a)
		elif _move.is_empty():
			UiStyle.draw_label(c, Vector2(at.x - 100.0, y + 15.0), SolarMap.fmt_hours(run.hours_to_region(id)), Color(UiStyle.TEXT, 0.8 * a), HORIZONTAL_ALIGNMENT_CENTER, 200.0, 9)
		if hot:
			_draw_bracket(c, at, rad + 8.0, Color(UiStyle.ACCENT, a))


func _draw_places(c: Control, a: float) -> void:
	var lit := _hover
	var hov := get_viewport().gui_get_hovered_control()
	if hov and hov.has_meta("place"):
		lit = hov.get_meta("place")
	var hub := _screen(Vector3.ZERO, true)
	for p: Dictionary in _shown_places():
		_draw_trail(c, p, a)
	var taken: Array[Rect2] = []
	if _flagship.visible:
		var fr := 0.12 * _unit_px(_flagship.position, true)
		taken.append(Rect2(_screen(_flagship.position, true) - Vector2.ONE * fr, Vector2.ONE * fr * 2.0))
	for p: Dictionary in _shown_places():
		var at := _screen(_spot(p), true)
		var rad := maxf(_drawn_radius(p) * _unit_px(_spot(p), true), 8.0)
		var hot: bool = p["id"] == lit
		var chosen: bool = p["id"] == _selected
		var col := UiStyle.ACCENT_TEXT if hot or chosen else (UiStyle.HOSTILE.lightened(0.15) if SolarMap.guarded(p) else UiStyle.TEXT)
		# Label on the side away from the planet, or the first side clear of the others.
		var w := UiStyle.text_width(p["name"], 13)
		var right := Rect2(at.x + rad + 10.0, at.y - 12.0, w, 28.0)
		var left := Rect2(at.x - rad - 10.0 - w, at.y - 12.0, w, 28.0)
		var below := Rect2(at.x - w * 0.5, at.y + rad + 6.0, w, 28.0)
		var above := Rect2(at.x - w * 0.5, at.y - rad - 36.0, w, 28.0)
		var spots: Array = [right, left, below, above] if at.x >= hub.x else [left, right, below, above]
		var box: Rect2 = spots[0]
		for s: Rect2 in spots:
			if not taken.any(func(t: Rect2) -> bool: return t.intersects(s)):
				box = s
				break
		taken.append(box)
		taken.append(Rect2(at - Vector2.ONE * rad, Vector2.ONE * rad * 2.0))
		var align := HORIZONTAL_ALIGNMENT_LEFT if box == right else (HORIZONTAL_ALIGNMENT_RIGHT if box == left else HORIZONTAL_ALIGNMENT_CENTER)
		var tx := box.position.x - (60.0 if align == HORIZONTAL_ALIGNMENT_RIGHT else (30.0 if align == HORIZONTAL_ALIGNMENT_CENTER else 0.0))
		var tw := w + 60.0
		c.draw_rect(box.grow_individual(6.0, 3.0, 6.0, 3.0 if _place_tag(p) != "" else -9.0), Color(0.01, 0.016, 0.02, 0.45 * a), true)
		UiStyle.draw_text(c, Vector2(tx, box.position.y + 13.0), p["name"], Color(col, a), 13, align, tw)
		UiStyle.draw_label(c, Vector2(tx, box.position.y + 26.0), _place_tag(p), Color(UiStyle.TEXT_MUTED, a), align, tw, 9)
		if hot or chosen:
			_draw_bracket(c, at, rad + 7.0, Color(UiStyle.ACCENT if hot else UiStyle.ACCENT_TEXT, a))
	if _flagship.visible:
		var f := _screen(_flagship.position, true)
		_draw_flag_mark(c, f + Vector2(0, -13.0), a)
		if _move.get("kind", "") == "travel":
			c.draw_dashed_line(f, _screen(_move_target(), true), Color(UiStyle.GOOD, 0.7 * a), 1.0, 5.0)


## Bearings and distances on the survey rings past Neptune.
func _draw_survey(c: Control, a: float) -> void:
	var col := Color(0.45, 0.60, 0.66, 0.36 * a)
	var clear := Rect2(0, 0, size.x, size.y).grow(-14.0)
	for deg in range(0, 360, 30):
		var dir := Vector3(cos(deg_to_rad(deg)), 0, -sin(deg_to_rad(deg)))
		var at := _screen(dir * 84.5)
		if clear.has_point(at) and not (at.x < SHIP_WIDTH + 60.0 and at.y < 480.0) and at.y > 66.0:
			UiStyle.draw_label(c, at + Vector2(5, -4), "%03d" % deg, col, HORIZONTAL_ALIGNMENT_LEFT, -1, 8)
	for i in 2:
		var at := _screen(Vector3(cos(0.17), 0, -sin(0.17)) * (82.0 + 22.0 * i))
		if clear.has_point(at + Vector2(40, 0)):
			UiStyle.draw_label(c, at + Vector2(5, -4), "%d AU" % (40 + 20 * i), col, HORIZONTAL_ALIGNMENT_LEFT, -1, 8)


## The stretch of orbit a place has just flown, dashed and fading behind it.
func _draw_trail(c: Control, p: Dictionary, a: float) -> void:
	var col := _place_color(p).lerp(UiStyle.TEXT, 0.25)
	var orbit := float(p["orbit"])
	var from := _drawn_radius(p) + 0.12
	var length := minf(orbit * 1.5, 5.2)
	var hub := _screen(Vector3.ZERO, true)
	var disc := SolarMap.near_radius(SolarMap.region(_view)) * _unit_px(Vector3.ZERO, true)
	var step := 0.17
	for i in int((length - from) / step):
		var back := from + i * step
		var w := SolarMap.on_orbit(p, run.hours, back)
		var at := _screen(w, true)
		if w.z < 0.0 and at.distance_to(hub) < disc:
			continue  # behind the planet
		c.draw_line(at, _screen(SolarMap.on_orbit(p, run.hours, back + step * 0.55), true), Color(col, 0.75 * a * pow(1.0 - back / length, 1.3)), 1.5, true)


## The transfer: the flagship and the course ahead.
func _draw_transfer(c: Control) -> void:
	var at := _screen(_flagship_pos())
	var to := _screen(_move_target())
	c.draw_dashed_line(at, to, Color(UiStyle.GOOD, 0.8), 1.0, 6.0)
	_draw_flag_mark(c, at, 1.0)


func _draw_flag_mark(c: Control, at: Vector2, a: float) -> void:
	c.draw_colored_polygon(PackedVector2Array([at + Vector2(0, 5), at + Vector2(-5, -4), at + Vector2(5, -4)]), Color(UiStyle.GOOD, a))


## Four corner ticks round a point.
func _draw_bracket(c: Control, at: Vector2, r: float, col: Color) -> void:
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var p := at + Vector2(sx, sy) * r
			c.draw_line(p, p - Vector2(sx * 7.0, 0), col, 1.0)
			c.draw_line(p, p - Vector2(0, sy * 7.0), col, 1.0)
