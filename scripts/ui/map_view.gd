class_name MapView
extends Control
## The map (docs/map.md "Built: first step"), fixed pictures (2026-12-24, user: no moving, zooming or
## turning) at three depths: the solar system from above, its orbits to scale, in two views the mouse
## wheel zooms between (the inner system out to the belt, and the outer one); a region's overview, its planet and moons to true scale; and a close-up of
## each of those bodies with what circles it. Click to go in, Esc or right-click to go back out.
## Each picture is a backdrop rendered once in detail (map_system / map_region.gdshader) with 3D models
## over it. The flagship travels between places and transfers between regions while the clock runs
## and everything orbits. Panels: the ship (left), the region or the selected place with what can be
## done there (right). Field Console style (docs/ui_style.md). Reads and moves RunState; duels are
## Main's (fight_requested).

signal fight_requested
signal leave_requested
## An unexplained light had something to salvage (RunState.offers).
signal salvage_found

const MARGIN := 16.0
const SHIP_WIDTH := 300.0
const INFO_WIDTH := 330.0
const FOV := 30.0
## The cameras' angle above the orbits' plane.
const PITCH := SolarMap.VIEW_PITCH
## Seconds between the system and a region.
const FLY_TIME := 0.6
## Half the region picture's height at the planet (chart units), and the camera's shift down so the
## orbits' near half fits.
const REGION_HALF := 5.0
const REGION_DROP := 0.5
## Ships and stations (MapModels) next to orbits drawn to scale: marks, far larger than life.
const MARK_SCALE := 0.55
## The belt's rocks' key light at Earth; SolarMap.sunlight scales it by region.
const SUN_ENERGY := 2.6
## Seconds the clock animation of a move takes: within a region, between regions, docked repair.
const TRAVEL_TIME := 1.8
## A transfer takes TRANSFER_TIME and more by its length in days, up to TRANSFER_MOST; a click hurries it.
const TRANSFER_TIME := 3.0
const TRANSFER_DAY := 0.4
const TRANSFER_MOST := 9.0
const HURRY := 5.0
const REPAIR_TIME := 1.0
const PICK_RADIUS := 24.0
## The corner ticks round everything that can be clicked, until the mouse is over it.
const BRACKET := Color(0.56, 0.59, 0.60, 0.7)
## Seconds between a region's overview and a body's close-up.
const DIVE_TIME := 0.6
## Seconds a cross-fade from one close-up to another takes.
const CROSS_TIME := 0.35
## The least a picture grows on the way in: a region's overview draws its planet no larger than the
## system chart does.
const LEAST_ZOOM := 7.0
## Seconds a new run shows the system before flying to the flagship.
const INTRO_WAIT := 0.6
## The system chart's two views: what each frames (chart units), and seconds to zoom between them.
const OUTER_VIEW := 84.0
const INNER_VIEW := 8.2
const ZOOM_TIME := 0.45
## Seconds the labels take to appear once the picture stands still.
const LABEL_TIME := 0.1
## What stands for the whole inner system in the outer view (picked and labelled like a region).
const INNER := "inner"
## The inner planets' marks are smaller, or at true distances they would run into each other.
const INNER_MARK := 0.30
const SUN_MARK := 0.16
## The outer planets are little more than points of light.
const OUTER_MARK := 0.30
## Names and marks are for what the mouse is near (pixels): whole within FOCUS_NEAR of it, gone at
## FOCUS_FAR, where the corner ticks keep only REST of their strength.
const FOCUS_NEAR := 70.0
const FOCUS_FAR := 260.0
const REST := 0.55
## Past Neptune: a few outposts no beam goes to, as distance (AU) and angle (degrees).
const OUTPOSTS := [[43.0, 12.0], [50.0, 166.0], [47.0, 203.0]]
const MARK_SIZE := {"sight": 0.10, "station": 0.42, "derelict": 0.30, "fleet": 0.38}
const TYPE_NAMES := {"station": "Station", "moon": "Moon", "derelict": "Derelict network", "fleet": "Convoy", "sight": "Unidentified"}

var run: RunState
## Start on the system chart and fly down (a new run), instead of in the flagship's region.
var intro := false

var _viewport: SubViewport       # the first of _views; its world is everyone's
## Two pictures of the same scene, {"box", "port", "eye", "lens"}: the live one, and the one being left,
## frozen on its last frame while the live one takes over.
var _views: Array = []
var _live := 0
## How the two are laid over each other on the way: {"mark" (the body in the wide picture, on the
## screen), "zoom" (how much larger the near one shows it)}; empty for a plain cross-fade.
var _match: Dictionary = {}
var _intro_left := 0.0
var _opened := -10              # the frame the last picture was opened in
var _cam_system: Camera3D
var _cam_region: Camera3D
var _shade: ColorRect            # space behind the pictures
var _overlay: Control
var _px := 1.0
var _system_root: Node3D
var _region_root: Node3D
var _backdrops: Array = []       # [outer system, region, inner system]: {"view": SubViewport, "mat": ShaderMaterial}
var _sky: ShaderMaterial         # shows the system backdrops, one fading into the other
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
## The body whose close-up is shown (SolarMap.bodies), "" the region's overview.
var _body := ""
## Going between the overview and a close-up: {"way": 1 in, -1 out, 0 across, "t": 0-1}.
var _dive: Dictionary = {}
var _scale := 1.0                # chart units per km in the picture shown
var _shown_turn := 0.0           # how far that body had turned when last drawn
var _rough := false              # drawn at one sample a pixel, to be drawn again at rest
var _centre_r := 1.0             # the drawn radius of the body in its middle
## 0 the system, 1 inside _view, and where it is heading.
var _layer := 0.0
## The system chart: 0 the outer view, 1 the inner one, and where it is heading.
var _zoom := 0.0
var _zoom_to := 0.0
## How visible the labels and marks over the map are: none while the picture moves, or they would
## drift across the screen with it; they come back once it stands still.
var _labels := 0.0
var _layer_to := 1.0
var _hover := ""                 # region or place id under the mouse
var _selected := ""              # place id
## The move being animated: {"kind", "id", "t", "time", "from" (hours), "hours", "start" (position)}.
var _move: Dictionary = {}
## A transfer waiting for the camera to reach the system chart, a trip waiting for its picture.
var _transfer_to := ""
var _travel_to := ""

var _info_box: VBoxContainer
var _action: Button
var _action_fn := Callable()
var _ship_panel: ConsolePanel
var _ship_bar: Control
var _ship_details: Control       # the ship panel's lists, shown under the mouse
var _integrity_shown := 0.0
var _outposts: Array = []        # {"name", "au", "at" (chart units)}
var _wanderer: Node3D            # something moving past Neptune
var _hurry := false              # a click hurries the transfer under way
var _clock := 0.0                # seconds, for blinking lights
var _confirm: Control


func _ready() -> void:
	theme = UiStyle.theme()
	size = get_viewport_rect().size
	get_viewport().size_changed.connect(func() -> void: size = get_viewport_rect().size)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_view = run.region
	_layer = 0.0 if intro else 1.0
	_layer_to = _layer
	_intro_left = INTRO_WAIT if intro else 0.0
	_selected = run.place
	_zoom_to = 1.0 if SolarMap.is_inner(_view) else 0.0
	_zoom = _zoom_to
	_build_world()
	_open_region(_view, _default_body(_view) if intro else SolarMap.home(run.here()))
	_shade = ColorRect.new()
	_shade.color = Color(0.004, 0.008, 0.012)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)
	move_child(_shade, 0)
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
	clip_contents = true
	for i in 2:
		# Not a SubViewportContainer: that starts its viewport again whenever it is shown.
		var box := TextureRect.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		var lens := ShaderMaterial.new()
		lens.shader = load("res://shaders/map_lens.gdshader")
		box.material = lens
		add_child(box)
		var port := SubViewport.new()
		if i == 0:
			port.own_world_3d = true
			_viewport = port
		else:
			port.world_3d = _viewport.find_world_3d()
		port.msaa_3d = Viewport.MSAA_4X
		port.use_debanding = true
		port.positional_shadow_atlas_size = 0
		port.render_target_update_mode = SubViewport.UPDATE_ALWAYS if i == _live else SubViewport.UPDATE_DISABLED
		add_child(port)
		box.texture = port.get_texture()
		var eye := Camera3D.new()
		eye.fov = FOV
		eye.near = 0.5
		eye.far = 1000.0
		port.add_child(eye)
		eye.current = true
		_views.append({"box": box, "port": port, "eye": eye, "lens": lens})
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
	_cam_region.look_at_from_position(Vector3(0, sin(PITCH), cos(PITCH)) * REGION_HALF / half, Vector3.ZERO)
	_cam_region.v_offset = -REGION_DROP
	_backdrops = [_add_backdrop("map_system"), _add_backdrop("map_region"), _add_backdrop("map_system")]
	_sky = _add_sky(_system_root, _backdrops[0]["view"])
	_sky.set_shader_parameter("tex2", (_backdrops[2]["view"] as SubViewport).get_texture())
	_add_sky(_region_root, _backdrops[1]["view"])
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
	for kc: Array in [[0, 0.0, 1.0], [2, 1.0, 6.0]]:
		_aim_system(kc[1])
		var m: ShaderMaterial = _backdrops[kc[0]]["mat"]
		m.set_shader_parameter("cam_pos", _cam_system.position)
		m.set_shader_parameter("cam_basis", _cam_system.basis)
		m.set_shader_parameter("zoom", kc[2])
		m.set_shader_parameter("seed", float(run.seed % 97) * 1.7)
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
	_system_root.add_child(MapModels.flakes(3600, 0.34, 0.72, 0.03, Vector2(0.006, 0.02), Color(1.5, 1.1, 0.75), rng, 90))
	for r: Dictionary in SolarMap.REGIONS:
		if r["id"] == "sun":
			_bodies["sun"] = MapModels.sun(SUN_MARK)
			_system_root.add_child(_bodies["sun"])
			continue
		_system_root.add_child(MapModels.orbit(SolarMap.ring(r["id"]), Color(0.62, 0.72, 0.78, 0.075)))
		if r["id"] == "belt":
			_system_root.add_child(MapModels.belt(13000, 1.75 * SolarMap.AU_UNITS, 2.75 * SolarMap.AU_UNITS, 4.5 * SolarMap.AU_UNITS, run.seed))
		var holder := Node3D.new()
		var look := int(r["look"])
		var b := MapModels.body(0 if look == 5 else look, r["a"], r["b"], _mark(r), rng.randf() * 40.0, 0.0 if look == 0 else 0.9)
		MapModels.real_ground(b.material_override, r["id"])
		# Seen from above, so the poles lean up the screen or every planet would show its cap.
		var pole := Vector3(-0.6, 0, 0.12)
		holder.add_child(b)
		if r["id"] == "saturn":
			pole = Vector3(-0.45, 0, 0.3)
			var rg := MapModels.rings(_mark(r))
			rg.rotation = pole
			holder.add_child(rg)
		if not SolarMap.is_inner(r["id"]):
			# Small enough to be a light more than a ball.
			var spark := MapModels.sun(_mark(r) * 0.62)
			spark.material_override = MapModels.flat((r["a"] as Color).lightened(0.25) * 1.5)
			spark.position = Vector3(0, sin(PITCH), cos(PITCH)) * _mark(r)
			holder.add_child(spark)
		b.rotation = pole
		b.set_meta("pole", b.basis)
		_system_root.add_child(holder)
		_bodies[r["id"]] = holder
	_debris = MapModels.debris(30000, 75.0, 158.0, run.seed)
	_system_root.add_child(_debris)
	var names := SolarMap.STATION_NAMES.duplicate()
	for o: Array in OUTPOSTS:
		var au := float(o[0]) + rng.randf_range(-2.0, 2.0)
		var way := deg_to_rad(float(o[1]) + rng.randf_range(-7.0, 7.0))
		var dot := MapModels.sun(0.16)
		dot.material_override = MapModels.flat(Color(0.75, 0.62, 0.45))
		dot.position = Vector3(cos(way), 0, -sin(way)) * au * SolarMap.AU_UNITS
		_system_root.add_child(dot)
		_outposts.append({"name": "%s Outpost" % names.pop_at(rng.randi() % names.size()), "au": au, "at": dot.position})
	_wanderer = MapModels.sun(0.15)
	_wanderer.material_override = MapModels.flat(Color.BLACK)
	_system_root.add_child(_wanderer)
	var sheet := MeshInstance3D.new()
	sheet.mesh = PlaneMesh.new()
	(sheet.mesh as PlaneMesh).size = Vector2(400, 400)
	_plane = ShaderMaterial.new()
	_plane.shader = load("res://shaders/map_plane.gdshader")
	_plane.set_shader_parameter("seed", float(run.seed % 89) * 1.3)
	sheet.material_override = _plane
	_system_root.add_child(sheet)
	_flagship = MapModels.flagship(rng)
	_flagship.scale = Vector3.ONE * MARK_SCALE
	_region_root.add_child(_flagship)


## A planet's drawn radius on the system chart.
static func _mark(r: Dictionary) -> float:
	return float(r["radius"]) * 0.85 * (INNER_MARK if SolarMap.is_inner(r["id"]) else 1.0)


## Points the system camera: 0 the outer view, 1 the inner, in between on the way.
func _aim_system(zoom: float) -> void:
	var reach := _reach(zoom)
	# The near half of the chart takes more of the screen, so the camera aims a little nearer.
	var aim := Vector3(0, 0, reach * 0.13)
	_cam_system.look_at_from_position(aim + Vector3(0, sin(PITCH), cos(PITCH)) * reach * sin(PITCH) / tan(deg_to_rad(FOV * 0.5)) * 1.3, aim)


## What the system chart frames at `zoom` (chart units); in equal ratios, so it zooms evenly.
static func _reach(zoom: float) -> float:
	return OUTER_VIEW * pow(INNER_VIEW / OUTER_VIEW, zoom)


## A backdrop: `shader` drawn once into a texture (again when the window's size changes).
func _add_backdrop(shader: String) -> Dictionary:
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
	return {"view": v, "mat": mat}


## Shows a backdrop's texture behind everything under `root`.
func _add_sky(root: Node3D, view: SubViewport) -> ShaderMaterial:
	var quad := MeshInstance3D.new()
	quad.mesh = QuadMesh.new()
	quad.extra_cull_margin = 16000.0
	var show := ShaderMaterial.new()
	show.shader = load("res://shaders/map_backdrop.gdshader")
	show.set_shader_parameter("tex", view.get_texture())
	quad.material_override = show
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(quad)
	return show


func _render_backdrop(k: int) -> void:
	var v: SubViewport = _backdrops[k]["view"]
	if v.size != _viewport.size:
		v.size = _viewport.size
	var half := tan(deg_to_rad(FOV * 0.5))
	var aspect := float(v.size.x) / float(v.size.y)
	if k != 1:
		_backdrops[k]["mat"].set_shader_parameter("tan_half", Vector2(half * aspect, half))
	else:
		_backdrops[1]["mat"].set_shader_parameter("aspect", aspect)
		_backdrops[1]["mat"].set_shader_parameter("pixel", Vector2.ONE / Vector2(v.size))
	v.render_target_update_mode = SubViewport.UPDATE_ONCE


## What a region opens on: its overview, or the close-up of its only world.
static func _default_body(id: String) -> String:
	return "" if SolarMap.has_overview(id) else id


## Sets up region `id`'s picture, the overview or `body`'s close-up: the planet or moon in its middle
## and what is seen round it (the previous picture's go away).
func _open_region(id: String, body := "") -> void:
	_view = id
	_body = body
	for n: Node3D in _place_nodes.values():
		n.queue_free()
	_place_nodes.clear()
	var r := SolarMap.region(id)
	var b := SolarMap.body(id, body if body != "" else id)
	_scale = SolarMap.picture_scale(id, body)
	_centre_r = float(b["km"]) * _scale
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run.seed, "look", id, b["id"]])
	_planet.scale = Vector3.ONE * _centre_r * 0.99
	# The camera sees a ball this near a touch larger than its radius.
	var far := REGION_HALF / tan(deg_to_rad(FOV * 0.5))
	var disc := _centre_r / REGION_HALF / sqrt(1.0 - pow(_centre_r / far, 2.0))
	var m: ShaderMaterial = _backdrops[1]["mat"]
	for kv: Array in [["kind", b["look"]], ["col_a", b["a"]], ["col_b", b["b"]], ["seed", rng.randf() * 60.0], ["air", b["air"]],
			["center", Vector2(0, REGION_DROP / REGION_HALF)], ["radius", disc], ["rings", b["id"] == "saturn"], ["axis_n", _cam_region.basis.inverse() * (SolarMap.lean(r) * Vector3.UP)]]:
		m.set_shader_parameter(kv[0], kv[1])
	MapModels.real_ground(m, b["id"])
	# At the Sun the light comes from the middle; anywhere else _aim_sun sets it, below.
	_light.visible = id != "sun"
	if id == "sun":
		var swarm := MapModels.flakes(9000, _centre_r * 1.6, SolarMap.OUTER + 0.7, 0.12, Vector2(0.006, 0.019), Color(1.15, 0.78, 0.48), rng, 90)
		_region_root.add_child(swarm)
		_place_nodes["swarm"] = swarm
	if id == "belt":
		var rocks := MapModels.rocks(260, 12.0, rng)
		_region_root.add_child(rocks)
		_place_nodes["rocks"] = rocks
	for p: Dictionary in run.map.places[id]:
		if not _in_picture(p):
			continue
		if p["type"] == "sight":
			_place_nodes[p["id"]] = MapModels.sight()  # no orbit drawn, no label: only the light
			_region_root.add_child(_place_nodes[p["id"]])
			continue
		var line := MapModels.orbit(float(p["orbit"]) * _scale, Color(0.62, 0.74, 0.80, 0.075))
		line.basis = p["lean"]
		_region_root.add_child(line)
		_place_nodes["orbit " + String(p["id"])] = line
		var n := Node3D.new()
		var model: Node3D
		match String(p["type"]):
			"moon":
				var w := SolarMap.body(id, p["id"])
				model = MapModels.body(0 if int(w["look"]) == 5 else int(w["look"]), w["a"], w["b"], _drawn_radius(p), rng.randf() * 40.0)
				MapModels.real_ground((model as MeshInstance3D).material_override, p["id"])
			"station":
				model = MapModels.station(rng)
			"derelict":
				model = MapModels.derelict(rng)
			_:
				model = MapModels.fleet(rng)
				n.visible = SolarMap.guarded(p)  # a beaten convoy is gone
		if p["type"] != "moon":
			model.scale = Vector3.ONE * MARK_SCALE
		n.add_child(model)
		_region_root.add_child(n)
		_place_nodes[p["id"]] = n
	_flagship.remove_meta("set")
	_sun_dir = Vector3.ZERO
	_aim_sun()


## Whether a place has a mark of its own in the picture shown: in the overview the moons and what is
## far out, in a close-up what circles that body.
func _in_picture(p: Dictionary) -> bool:
	return p["body"] == _body


## Lights the region picture from where the Sun really is, seen from its planet (2026-12-24, user;
## it was always the top right). The planet's lit face is part of the backdrop, so that is drawn
## again once the planet has moved far enough round the Sun to show.
func _aim_sun() -> void:
	var dir := run.map.sunward(_view, run.hours)
	var turn := _turned(_view, _body if _body != "" else _view)
	# While the clock runs the picture is redrawn as it turns, at one sample a pixel; at rest once, finely.
	var rough := not _move.is_empty()
	var fresh := _sun_dir == Vector3.ZERO
	var turned := absf(angle_difference(turn, _shown_turn)) * _centre_px() * _px > 0.25
	if not fresh and not turned and (rough or not _rough) and dir.angle_to(_sun_dir) < deg_to_rad(1.5):
		return
	_rough = rough
	_shown_turn = turn
	_backdrops[1]["mat"].set_shader_parameter("turn", turn)
	_backdrops[1]["mat"].set_shader_parameter("draft", rough)
	if _view == "sun":
		_sun_dir = Vector3.UP
		_render_backdrop(1)
		return
	_sun_dir = dir
	var bright := SolarMap.sunlight(_view)
	_backdrops[1]["mat"].set_shader_parameter("sunlight", bright)
	_light.light_energy = SUN_ENERGY * bright
	_backdrops[1]["mat"].set_shader_parameter("sun", _cam_region.basis.inverse() * dir)
	_render_backdrop(1)
	for p: Dictionary in run.map.places[_view]:
		if p["type"] == "moon" and _place_nodes.has(p["id"]):
			var ball := _place_nodes[p["id"]].get_child(0) as MeshInstance3D
			(ball.material_override as ShaderMaterial).set_shader_parameter("sun_dir", dir)
			(ball.material_override as ShaderMaterial).set_shader_parameter("sunlight", bright)
	# The models' light is lifted a little, or everything seen from above would be in shade.
	_light.look_at_from_position(dir + Vector3.UP * 0.55, Vector3.ZERO)


func _process(delta: float) -> void:
	_clock += delta
	_step_camera(delta)
	_step_dive(delta)
	_step_move(delta)
	_labels = move_toward(_labels, 1.0, delta / LABEL_TIME) if _still() else 0.0
	_place_all(delta)
	_fit_resolution()
	_hover = _pick(get_local_mouse_position()) if _over_map() and _move.is_empty() and _confirm == null else ""
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _hover != "" else Control.CURSOR_ARROW
	_step_panels(delta)
	_overlay.queue_redraw()
	if _integrity_shown != run.integrity:  # a repair changes it while the panel is up
		_integrity_shown = run.integrity
		_ship_panel.tag = "INTEGRITY %d%%" % roundi(run.integrity * 100.0)
		_ship_panel.tag_color = UiStyle.health_color(run.integrity)
		_ship_panel.queue_redraw()
		_ship_bar.queue_redraw()


## The ship panel is its header and Integrity until the mouse is over it; a transfer has the screen to
## itself.
func _step_panels(delta: float) -> void:
	var alone: bool = _move.get("kind", "") == "transfer" or _transfer_to != ""
	_ship_panel.modulate.a = move_toward(_ship_panel.modulate.a, 0.0 if alone else 1.0, delta / 0.25)
	_ship_panel.visible = _ship_panel.modulate.a > 0.0
	var open: bool = _ship_panel.visible and not alone and _confirm == null and _ship_panel.get_global_rect().has_point(get_global_mouse_position())
	if open != _ship_details.visible:
		_ship_details.visible = open
		_ship_details.modulate.a = 0.0
		_ship_panel.update_minimum_size()
		_ship_panel.reset_size.call_deferred()
	_ship_details.modulate.a = move_toward(_ship_details.modulate.a, 1.0, delta / 0.15)


func _step_camera(delta: float) -> void:
	delta = _steady(delta)
	if _intro_left > 0.0:
		_intro_left -= delta
		if _intro_left <= 0.0:
			show_region(run.region)
	_zoom = move_toward(_zoom, _zoom_to, delta / ZOOM_TIME)
	var eased := _ease(_zoom)
	_aim_system(eased)
	_sky.set_shader_parameter("blend", eased)
	_plane.set_shader_parameter("gain", lerpf(1.0, 0.45, eased))
	_layer = move_toward(_layer, _layer_to, delta / FLY_TIME)
	if _layer == 0.0 and _transfer_to != "":
		var id := _transfer_to
		_transfer_to = ""
		var hours := run.hours_to_region(id)
		_begin_move("transfer", id, hours, minf(TRANSFER_TIME + hours / 24.0 * TRANSFER_DAY, TRANSFER_MOST))


## Opening a picture takes a moment: the motion waits for it and never skips ahead.
func _steady(delta: float) -> float:
	return 0.0 if Engine.get_process_frames() < _opened + 3 else minf(delta, 0.034)


func _step_dive(delta: float) -> void:
	if not _dive.is_empty():
		_dive["t"] = minf(float(_dive["t"]) + _steady(delta) / (DIVE_TIME if int(_dive["way"]) != 0 else CROSS_TIME), 1.0)
		if float(_dive["t"]) < 1.0:
			return
		_dive = {}
	if _travel_to != "" and _layer == _layer_to:
		var id := _travel_to
		_travel_to = ""
		_begin_move("travel", id, run.hours_to_place(id), TRAVEL_TIME)


func _step_move(delta: float) -> void:
	if _move.is_empty():
		return
	_move["t"] = minf(float(_move["t"]) + delta * (HURRY if _hurry else 1.0) / float(_move["time"]), 1.0)
	var end := float(_move["from"]) + float(_move["hours"])
	run.hours = lerpf(float(_move["from"]), end, smoothstep(0.0, 1.0, float(_move["t"])))
	if float(_move["t"]) < 1.0:
		return
	var m := _move
	_move = {}
	_hurry = false
	match String(m["kind"]):
		"travel":
			run.arrive_place(m["id"], end)
			show_body(SolarMap.home(run.here()))
		"transfer":
			run.arrive_region(m["id"], end)
			show_region(run.region)
		"repair":
			run.finish_repair(end)
	_refresh_info()


## Puts every body and the flagship where the clock says, and shows the right picture.
func _place_all(delta: float) -> void:
	for id: String in _bodies:
		(_bodies[id] as Node3D).position = run.map.region_pos(id, run.hours)
		(_bodies[id] as Node3D).scale = Vector3.ONE * _mark_scale(id)
		if id != "sun":
			var ball := (_bodies[id] as Node3D).get_child(0) as Node3D
			ball.basis = (ball.get_meta("pole") as Basis) * Basis(Vector3.UP, _turned(id, id))
	for p: Dictionary in run.map.places[_view]:
		if not _place_nodes.has(p["id"]):
			continue
		var n: Node3D = _place_nodes[p["id"]]
		n.position = _spot(p)
		if p["type"] == "sight":
			_glimmer(n, p)
		elif p["type"] == "station":
			(n.get_child(0) as Node3D).rotate_object_local(Vector3.UP, delta * 0.1)
		elif p["type"] == "moon":
			n.basis = (p["lean"] as Basis) * Basis(Vector3.UP, run.map.turned(_view, p["id"], run.hours))
		elif p["type"] == "fleet":
			n.rotation.y = _heading(_along(p))
	# The swarm turns with the calendar, and a little even while the clock stands still.
	_spin += delta * 0.006
	_plane.set_shader_parameter("turn", _spin + TAU * run.hours / (24.0 * 25.0))
	_debris.rotation.y = _spin * 0.12
	# Something crosses the dark past Neptune against the way everything turns, fading in and out.
	var far := 2.0 + float(run.seed % 61) * 0.1 - _spin * 0.35 - run.hours * 0.0007
	_wanderer.position = Vector3(cos(far) * 112.0, 0, -sin(far) * 92.0)
	((_wanderer as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = Color(0.5, 0.75, 0.8) * maxf(sin(_clock * 0.19 + run.seed), 0.0) * 1.2
	_place_flagship()
	if _layer > 0.0:
		_aim_sun()
	var region := _in_region()
	_system_root.visible = not region
	_region_root.visible = region
	var c := _cam_region if region else _cam_system
	var eye: Camera3D = _views[_live]["eye"]
	eye.transform = c.transform
	eye.v_offset = c.v_offset
	_compose()


## An unexplained light: some burn steadily, some blink in no rhythm; one that was searched is out.
func _glimmer(n: Node3D, p: Dictionary) -> void:
	var k := 0.8 + 0.2 * sin(_clock * 0.7)
	if bool(p["blink"]):
		var beat := int(_clock * 3.0)
		k = 1.0 if hash([beat, run.seed]) % 5 == 0 or hash([beat / 7, run.seed]) % 6 == 0 else 0.12
	n.visible = not bool(p["searched"])
	((n as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = Color(1.5, 1.7, 1.6) * k


## How far a world has turned. While a move runs the clock, whole turns are left out: Jupiter would
## turn 14 times in a two-second transfer and flicker. It ends exactly where the real clock has it.
func _turned(region_id: String, body_id: String) -> float:
	if _move.is_empty() or float(_move["hours"]) <= 0.0:
		return run.map.turned(region_id, body_id, run.hours)
	var from := float(_move["from"])
	var period := 0.0 if body_id == region_id else float(run.map.place(region_id, body_id)["period"])
	return run.map.turned(region_id, body_id, from) + SolarMap.turn_in(region_id, period, float(_move["hours"])) * (run.hours - from) / float(_move["hours"])


## Starts and stops without a jolt: speed and acceleration are both nothing at the ends.
static func _ease(t: float) -> float:
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)


## Lays the pictures over each other (2026-12-24, user: a transition, not a black screen). Going in, the
## wide picture grows round the body gone to while the near one, the body the same size on top of
## it, opens out of it; going out is the same backwards. Across (one close-up to another) they
## cross-fade.
func _compose() -> void:
	var live: Dictionary = _views[_live]
	var old: Dictionary = _views[1 - _live]
	var moving := _layer != _layer_to or not _dive.is_empty()
	(live["box"] as Control).visible = true
	(old["box"] as Control).visible = moving
	if not moving:
		_lay(live, Vector2.ZERO, 1.0)
		_look(live, 1.0, 1.0)
		return
	var way := (1 if _in_region() else -1) if _layer != _layer_to else int(_dive["way"])
	var t := absf(_layer - 1.0 + _layer_to) if _layer != _layer_to else float(_dive["t"])
	var even := t  # the dissolve keeps an even pace, slower than the motion's middle
	t = _ease(t)
	var wide := live if way < 0 else old
	var near := old if way < 0 else live
	move_child(wide["box"], 1)
	move_child(near["box"], 2)
	if way == 0:
		_lay(wide, Vector2.ZERO, 1.0)
		_look(wide, 1.0, 1.0)
		_lay(near, Vector2.ZERO, 1.0)
		_look(near, t, 1.0)
		return
	var u := t if way > 0 else 1.0 - t  # 0 the wide picture, 1 the near one
	var zoom: float = _match["zoom"]
	var mark: Vector2 = _match["mark"]
	var hub := _screen(Vector3.ZERO, true)
	var grow := pow(zoom, u)
	# The body glides to the middle at an even pace; a zoom about a fixed point would leave nearly
	# all of the way to the last moment.
	var at := mark.lerp(hub, u)
	_lay(wide, at - mark * grow, grow)
	_look(wide, 1.0, 1.0)
	_lay(near, at - hub * grow / zoom, grow / zoom)
	_look(near, 1.0, even if way > 0 else 1.0 - even)


func _lay(view: Dictionary, at: Vector2, grow: float) -> void:
	(view["box"] as Control).scale = Vector2.ONE * grow / _px
	(view["box"] as Control).position = at


## `dissolve`: how far the picture has come in, 0 to 1.
func _look(view: Dictionary, alpha: float, dissolve: float) -> void:
	var m: ShaderMaterial = view["lens"]
	m.set_shader_parameter("alpha", alpha)
	m.set_shader_parameter("center", _screen(Vector3.ZERO, true) / size)
	m.set_shader_parameter("dissolve", dissolve)
	m.set_shader_parameter("spread", 5.0)


## Freezes the picture shown and lets the other take over; the scene can change right after.
func _change_view() -> void:
	_opened = Engine.get_process_frames()
	(_views[_live]["port"] as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	_live = 1 - _live
	(_views[_live]["port"] as SubViewport).render_target_update_mode = SubViewport.UPDATE_ALWAYS


## Notes where the wide picture has the body (`at`) and how large (`r`), against the near one's `r_near`.
func _set_match(at: Vector2, r: float, r_near: float) -> void:
	_match = {"mark": at, "zoom": maxf(r_near / maxf(r, 1.0), LEAST_ZOOM)}


## The drawn radius on the screen of the body in the middle of the region picture, and of another
## body's mark in it.
func _centre_px() -> float:
	return _centre_r * _unit_px(Vector3.ZERO, true)


func _mark_px(id: String) -> float:
	var p := run.map.place(_view, id)
	return _centre_px() if p.is_empty() else _drawn_radius(p) * _unit_px(_spot(p), true)


## The open region's planet on the system chart, for _set_match.
func _match_chart() -> void:
	_aim_system(_ease(_zoom))
	var r := SUN_MARK * _unit_px(Vector3.ZERO) if _view == "sun" else _mark(SolarMap.region(_view)) * _mark_scale(_view) * _unit_px((_bodies[_view] as Node3D).position)
	_set_match(_chart_at(_view), r, _centre_px())


func _place_flagship() -> void:
	_flagship.visible = _flagship_here()
	if not _flagship.visible:
		return
	var here := _flagship_pos()
	var ahead := _along(run.here())  # berthed: nose along the orbit
	if _move.get("kind", "") == "travel":
		ahead = _move_target() - here
	_flagship.position = here
	if ahead.length() > 0.001:
		_flagship.rotation.y = lerp_angle(_flagship.rotation.y, _heading(ahead), 0.12) if _flagship.has_meta("set") else _heading(ahead)
		_flagship.set_meta("set", true)


## The yaw that points a model's nose (-Z) along `dir`; the way a place moves on its orbit.
static func _heading(dir: Vector3) -> float:
	return atan2(-dir.x, -dir.z)


func _along(p: Dictionary) -> Vector3:
	return _spot(p) - _spot(p, 0.02)


## Whether the flagship is in the picture: always in its region's overview, else at that body.
func _flagship_here() -> bool:
	return run.region == _view and _move.get("kind", "") != "transfer" and (_body == "" or SolarMap.home(run.here()) == _body)


## A place's spot in the region picture, or `back` chart units behind it on its orbit.
func _spot(p: Dictionary, back := 0.0) -> Vector3:
	var at := SolarMap.on_orbit(p, run.hours, back / _scale)
	return (at + run.map.body_pos(_view, p["body"], run.hours) - run.map.body_pos(_view, _body, run.hours)) * _scale


func _drawn_radius(p: Dictionary) -> float:
	if p["type"] == "moon":
		# To the planet's scale, but never too small to see.
		return maxf(float(SolarMap.body(_view, p["id"])["km"]) * _scale, 0.075)
	return float(MARK_SIZE[p["type"]]) * 0.62 * MARK_SCALE


## The flagship's position: alongside its place, on its way there, or on the system chart.
func _flagship_pos() -> Vector3:
	if _move.is_empty() or _move["kind"] == "repair":
		return _alongside(run.here())
	var at := (_move["start"] as Vector3).lerp(_move_target(), smoothstep(0.0, 1.0, float(_move["t"])))
	# Around the planet, not through it.
	var clear := _centre_r + 0.12
	if _move["kind"] == "travel" and at.length() < clear:
		at = (at if at.length() > 0.01 else Vector3.RIGHT).normalized() * clear
	return at


func _move_target() -> Vector3:
	if _move["kind"] == "transfer":
		return run.map.region_pos(_move["id"], run.hours)
	return _alongside(run.map.place(run.region, _move["id"]))


## Just behind a place on its orbit, clear of its model; beside the body where the place itself is
## too close in to be seen; in low orbit in a moon's own close-up.
func _alongside(p: Dictionary) -> Vector3:
	if SolarMap.home(p) == _body and p["type"] == "moon":
		return (p["lean"] as Basis) * Vector3(cos(2.4), 0, -sin(2.4)) * _centre_r * 1.35
	if _in_picture(p):
		return _spot(p, _drawn_radius(p) + 0.14)
	if p["body"] == _view:
		return (p["lean"] as Basis) * Vector3(cos(0.6), 0, -sin(0.6)) * (_centre_r + 0.2)
	return _alongside(run.map.place(_view, p["body"]))


func _fit_resolution() -> void:
	_px = maxf(get_viewport().get_final_transform().get_scale().x, 0.25)
	var want := Vector2i((size * _px).round())
	if want.x > 1 and want.y > 1 and _viewport.size != want:
		for v: Dictionary in _views:
			(v["port"] as SubViewport).size = want
			(v["box"] as Control).size = Vector2(want)
		for k in 3:
			_render_backdrop(k)


## Where a point of the system chart or of the region picture is on the screen.
func _screen(world: Vector3, region := false) -> Vector2:
	return (_cam_region if region else _cam_system).unproject_position(world) / _px


## Pixels one unit covers at `world`.
func _unit_px(world: Vector3, region := false) -> float:
	var c := _cam_region if region else _cam_system
	return size.y * 0.5 / (tan(deg_to_rad(FOV * 0.5)) * maxf(-(c.global_transform.affine_inverse() * world).z, 0.01))


## The outer planets' marks keep their size on the screen while the chart zooms in.
func _mark_scale(id: String) -> float:
	return 1.0 if SolarMap.is_inner(id) else OUTER_MARK * _reach(_ease(_zoom)) / OUTER_VIEW


## Where a region is on the system chart, on the screen, and its mark's radius there. INNER is the
## inner system as a whole.
func _chart_at(id: String) -> Vector2:
	return _screen(Vector3.ZERO if id == INNER else (_bodies[id] as Node3D).position)


func _chart_radius(id: String) -> float:
	if id == INNER:
		return 3.3 * SolarMap.AU_UNITS * _unit_px(Vector3.ZERO)  # out to the belt's edge
	var w: Vector3 = (_bodies[id] as Node3D).position
	if id == "sun":
		return 0.72 * _unit_px(w)  # its swarm
	return maxf(_mark(SolarMap.region(id)) * _mark_scale(id) * _unit_px(w), 6.0) * (1.6 if id == "saturn" else 1.0)


## What can be clicked in the system chart's view: the outer planets and the inner system as one, or
## the inner regions and any outer planet that is in sight.
func _chart_marks() -> Array:
	var clear := Rect2(SHIP_WIDTH + 60.0, 70.0, size.x - SHIP_WIDTH - 120.0, size.y - 130.0)
	var out: Array = []
	for r: Dictionary in SolarMap.REGIONS:
		var id: String = r["id"]
		if _zoom_to < 0.5:
			if not SolarMap.is_inner(id):
				out.append(id)
		elif SolarMap.is_inner(id) or (not _cam_system.is_position_behind((_bodies[id] as Node3D).position) and clear.has_point(_chart_at(id))):
			out.append(id)
	if _zoom_to < 0.5:
		out.append(INNER)
	return out


## Where a body of the open region is on the screen, in the picture shown.
func _body_at(id: String) -> Vector2:
	var p := run.map.place(_view, id)
	return _screen(Vector3.ZERO if p.is_empty() else _spot(p), true)


# ------------------------------------------------------------------ input

func _in_region() -> bool:
	return _layer_to > 0.5


func _over_map() -> bool:
	var h := get_viewport().gui_get_hovered_control()
	return h == null or h == self


## The region (system chart), or the body or place (inside a region) under `at`, or "".
func _pick(at: Vector2) -> String:
	if _layer != _layer_to or _zoom != _zoom_to or not _dive.is_empty():
		return ""
	var best := ""
	var best_d := INF
	if _in_region():
		for p: Dictionary in _marks() + _lights():
			var d := _screen(_spot(p), true).distance_to(at)
			if d < maxf(PICK_RADIUS, _drawn_radius(p) * _unit_px(_spot(p), true) + 6.0) and d < best_d:
				best_d = d
				best = p["id"]
		var hub := _screen(Vector3.ZERO, true).distance_to(at)
		if _body == "" and hub < maxf(PICK_RADIUS, _centre_r * _unit_px(Vector3.ZERO, true) + 8.0) and hub < best_d:
			best = _view
	else:
		for id: String in _chart_marks():
			var d := _chart_at(id).distance_to(at)
			if d < maxf(PICK_RADIUS, _chart_radius(id) + 8.0) and d < best_d and not (id == INNER and best != ""):
				best_d = d
				best = id
	return best


## The open region's places that exist (a beaten convoy is gone unless the flagship is still there).
func _shown_places() -> Array:
	return (run.map.places[_view] as Array).filter(func(p: Dictionary) -> bool:
		return p["type"] != "sight" and (p["type"] != "fleet" or SolarMap.guarded(p) or (_view == run.region and p["id"] == run.place)))


## Unexplained lights in this picture: they can be clicked, but nothing points them out.
func _lights() -> Array:
	return (run.map.places[_view] as Array).filter(func(p: Dictionary) -> bool: return p["type"] == "sight" and _in_picture(p) and not bool(p["searched"]))


## Those of them with a mark of their own in this picture.
func _marks() -> Array:
	return _shown_places().filter(_in_picture)


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or _confirm != null:
		return
	if mb.button_index == MOUSE_BUTTON_LEFT:
		_click(mb.position)
	elif mb.button_index == MOUSE_BUTTON_RIGHT and _in_region():
		go_back()
	elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
		zoom_system(true)
	elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		zoom_system(false)


func _click(at: Vector2) -> void:
	_hurry = _hurry or _move.get("kind", "") == "transfer"
	if busy():
		return
	var id := _pick(at)
	if _in_region():
		select(id)
	elif id == INNER:
		zoom_system(true)
	elif id != "":
		show_region(id)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if _confirm != null:
		_close_confirm()
	elif _in_region():
		go_back()
	elif _move.is_empty() and _transfer_to == "":
		_ask_leave()


## One picture out: a close-up, its region's overview, the system.
func go_back() -> void:
	if busy():
		return
	if _body != _default_body(_view):
		if _selected != "" and _body != "":
			_selected = ""
		show_body("")
	else:
		show_system()


## Zooms the system chart to its inner or outer view.
func zoom_system(inner: bool) -> void:
	if not _in_region() and _layer == 0.0 and _move.is_empty():
		_zoom_to = 1.0 if inner else 0.0


func show_system() -> void:
	if _transfer_to != "" or _travel_to != "" or not _move.is_empty():
		return
	_leave_region(SolarMap.is_inner(_view))
	_refresh_info()


## Out of the region to the system chart, in its inner or outer view.
func _leave_region(inner: bool) -> void:
	if not _in_region():
		return
	_zoom_to = 1.0 if inner else 0.0
	_zoom = _zoom_to
	_match_chart()
	_change_view()
	_layer_to = 0.0


## Jumps straight to a view, without the flight: "system" ("inner", "outer"), a region id or region.body (--run-view).
func open_at(what: String) -> void:
	if what in ["system", "inner", "outer"]:
		show_system()
		if what != "system":
			_zoom_to = 1.0 if what == "inner" else 0.0
		_zoom = _zoom_to
	else:
		show_region(what.get_slice(".", 0))
		if what.contains("."):
			_open_region(_view, what.get_slice(".", 1))
			_refresh_info()
	_layer = _layer_to
	_intro_left = 0.0


func show_region(id: String) -> void:
	_dive = {}
	var from_chart := not _in_region()
	if from_chart:
		_change_view()
	if id != _view or _body != _default_body(id):
		_open_region(id, _default_body(id))
	_selected = run.place if id == run.region else ""
	if from_chart:
		_match_chart()
	_layer_to = 1.0
	_refresh_info()


## Goes to a body's close-up in the open region, or its overview ("").
func show_body(id: String) -> void:
	if id == _body or not _dive.is_empty():
		return
	var from := _body
	var r := _centre_px()
	var way := 0
	if id == "":
		way = -1
	elif from == "":
		way = 1
	if way > 0:
		_match = {"mark": _body_at(id)}
		r = _mark_px(id)
	_change_view()
	_open_region(_view, id)
	if way > 0:
		_set_match(_match["mark"], r, _centre_px())
	elif way < 0:
		_set_match(_body_at(from), _mark_px(from), r)
	_dive = {"way": way, "t": 0.0}
	_refresh_info()


## Selects a place in the open region and goes to the picture it is seen in; the region's own id is
## its planet ("" none: the panel shows the region).
func select(id: String) -> void:
	_selected = "" if id == _view else id
	if id == _view:
		show_body(id)
	elif id != "":
		var p := run.map.place(_view, id)
		if p["type"] == "moon" or not _in_picture(p):
			show_body(SolarMap.home(p))
	_refresh_info()


## Presses the panel's action, if it has one (also used by --run-autoplay).
func act() -> bool:
	if not _action_fn.is_valid() or busy():
		return false
	_action_fn.call()
	return true


func busy() -> bool:
	return not _move.is_empty() or _transfer_to != "" or _travel_to != "" or _intro_left > 0.0 or not _still()


## Whether the picture stands still: not zooming, and not on the way into or out of anything.
func _still() -> bool:
	return _layer == _layer_to and _zoom == _zoom_to and _dive.is_empty()


func _begin_move(kind: String, id: String, hours: float, time: float) -> void:
	var start := run.map.region_pos(run.region, run.hours) if kind == "transfer" else _flagship_pos()
	_move = {"kind": kind, "id": id, "t": 0.0, "time": time, "from": run.hours, "hours": hours, "start": start}
	_refresh_info()


## The trip is watched in the close-up of the body both ends are at, else in the overview.
func _travel(id: String) -> void:
	var from := SolarMap.home(run.here())
	_travel_to = id
	show_body(from if from == SolarMap.home(run.map.place(_view, id)) else "")
	_refresh_info()


func _transfer() -> void:
	_transfer_to = _view
	_leave_region(SolarMap.is_inner(_view) and SolarMap.is_inner(run.region))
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
	var all := v
	v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.visible = false
	all.add_child(v)
	_ship_details = v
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
	return all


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
	if not _move.is_empty() or _transfer_to != "" or _travel_to != "" or not _in_region():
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
	v.add_theme_constant_override("separation", 3)
	panel.add_child(v)
	# Each world with what circles it, then what is far out.
	var all := _shown_places()
	if SolarMap.has_overview(_view):
		for b: Dictionary in SolarMap.bodies(_view):
			v.add_child(_place_row({"id": b["id"], "name": b["name"], "type": "moon"}))
			for p: Dictionary in all:
				if p["body"] == b["id"]:
					v.add_child(_place_row(p, 14.0))
	for p: Dictionary in all:
		if p["type"] != "moon" and (p["body"] == "" or not SolarMap.has_overview(_view)):
			v.add_child(_place_row(p))
	if with_action and not here:
		_add_action(v, "Transfer", SolarMap.fmt_hours(run.hours_to_region(_view)), _transfer)
	return panel


## A body or place in the region's list: its name and what it is; hovering marks it on the map.
func _place_row(p: Dictionary, indent := 0.0) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 30)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.set_meta("place", p["id"])
	b.draw.connect(func() -> void:
		var on: bool = b.is_hovered() or p["id"] == _selected or (p["type"] == "moon" and p["id"] == _body)
		b.draw_rect(Rect2(indent, 0, 3, b.size.y), UiStyle.ACCENT if on else _place_color(p), true)
		UiStyle.draw_text(b, Vector2(14 + indent, 20), p["name"], UiStyle.ACCENT_TEXT if on else UiStyle.TEXT, 13)
		UiStyle.draw_label(b, Vector2(0, 19), _place_tag(p), _place_color(p) if SolarMap.guarded(p) else UiStyle.TEXT_MUTED, HORIZONTAL_ALIGNMENT_RIGHT, b.size.x - 10.0, 9))
	b.pressed.connect(select.bind(String(p["id"])))
	return b


func _place_panel(p: Dictionary) -> ConsolePanel:
	var here: bool = _view == run.region and p["id"] == run.place
	var panel := ConsolePanel.new(p["name"], "FLAGSHIP HERE" if here else "", UiStyle.GOOD)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	v.add_child(_line(TYPE_NAMES[p["type"]], String(p["where"])))
	v.add_child(_line("%s km" % UiStyle.fmt_int(snappedf(float(p["orbit"]), 100.0)), "Orbit"))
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
	elif p["type"] == "sight" and bool(p["searched"]):
		v.add_child(_line("Salvaged" if bool(p["salvage"]) else "Nothing there", "", "", true))
	if here:
		if SolarMap.guarded(p):
			_add_action(v, "Engage", "", func() -> void: fight_requested.emit())
			UiStyle.make_red(_action, self)
		elif p["type"] == "sight" and not bool(p["searched"]):
			_add_action(v, "Search", "", _search)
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


func _search() -> void:
	if run.search():
		salvage_found.emit()
		return
	_refresh_info()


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
	if _labels > 0.0:
		if _layer < 0.5:
			_draw_regions(c, _labels)
		else:
			_draw_places(c, _labels)
	if _move.get("kind", "") == "transfer":
		_draw_transfer(c)
		UiStyle.draw_label(c, Vector2(MARGIN, size.y - MARGIN), "Click  |  Hurry", UiStyle.TEXT_FAINT)
	_draw_clock(c)
	# Where we are and how to go back, bottom left.
	if busy():
		return
	var keys := Controls.action_text("pause").to_upper()
	var back := "Abandon run"
	if _in_region():
		back = "System" if _body == _default_body(_view) else String(SolarMap.region(_view)["name"])
	UiStyle.draw_label(c, Vector2(MARGIN, size.y - MARGIN), "%s  |  %s" % [keys, back], UiStyle.TEXT_FAINT)
	if not _in_region():
		UiStyle.draw_label(c, Vector2(MARGIN, size.y - MARGIN - 18.0), "Scroll  |  %s" % ("Outer system" if _zoom_to > 0.5 else "Inner system"), UiStyle.TEXT_MUTED)


## Day and hour since the run began, top centre.
func _draw_clock(c: Control) -> void:
	var h := int(run.hours)
	var title := "Inner system" if _zoom_to > 0.5 else "Outer system"
	if _in_region():
		title = SolarMap.region(_view)["name"] if _body == "" or _body == _view else SolarMap.body(_view, _body)["name"]
	UiStyle.draw_title(c, Vector2(0, MARGIN + 18.0), title, UiStyle.TEXT_STRONG, HORIZONTAL_ALIGNMENT_CENTER, size.x, 20)
	UiStyle.draw_label(c, Vector2(0, MARGIN + 38.0), "Day %d  %02d:00" % [h / 24 + 1, h % 24], UiStyle.ACCENT_TEXT if not _move.is_empty() else UiStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER, size.x, 11)


func _draw_regions(c: Control, a: float) -> void:
	if _zoom < 0.5:
		_draw_survey(c, a)
		_draw_far(c, a)
	if _move.get("kind", "") == "transfer":
		return  # alone in the dark
	var marks := _chart_marks()
	var ship_at := INNER if _zoom_to < 0.5 and SolarMap.is_inner(run.region) else run.region
	# Labels: under the planet, or the first side clear of the other planets and labels.
	var taken: Array[Rect2] = []
	for id: String in marks:
		var rad := _chart_radius(id)
		taken.append(Rect2(_chart_at(id) - Vector2.ONE * rad, Vector2.ONE * rad * 2.0))
	if marks.has(ship_at):
		taken.append(Rect2(_chart_at(ship_at) - Vector2(7, _chart_radius(ship_at) + 16.0), Vector2(14, 14)))
	for id: String in marks:
		var name: String = "Inner system" if id == INNER else SolarMap.region(id)["name"]
		var at := _chart_at(id)
		var rad := _chart_radius(id)
		var here: bool = id == ship_at and _move.get("kind", "") != "transfer"
		var hot := id == _hover
		var near := 1.0 if hot else _focus(at, rad)
		var w := maxf(UiStyle.text_width(name, 12) * 1.25 + 6.0, 60.0)
		var gap := 6.0 + (12.0 if here else 0.0)
		var spots: Array = [Rect2(at.x - w * 0.5, at.y + rad + 12.0, w, 30.0), Rect2(at.x - w * 0.5, at.y - rad - gap - 36.0, w, 30.0),
			Rect2(at.x + rad + 14.0, at.y - 15.0, w, 30.0), Rect2(at.x - rad - 14.0 - w, at.y - 15.0, w, 30.0),
			Rect2(at.x + rad, at.y + rad, w, 30.0), Rect2(at.x - rad - w, at.y + rad, w, 30.0), Rect2(at.x + rad, at.y - rad - 30.0, w, 30.0), Rect2(at.x - rad - w, at.y - rad - 30.0, w, 30.0)]
		var box: Rect2 = spots[0]
		for s: Rect2 in spots:
			if not taken.any(func(t: Rect2) -> bool: return t.intersects(s)):
				box = s
				break
		taken.append(box)
		UiStyle.draw_title(c, box.position + Vector2(-40, 13), name, Color(UiStyle.ACCENT_TEXT if hot else UiStyle.TEXT, a * (1.0 if here else near)), HORIZONTAL_ALIGNMENT_CENTER, w + 80.0, 12)
		if here:
			UiStyle.draw_label(c, box.position + Vector2(-40, 27), "Flagship", Color(UiStyle.GOOD, a), HORIZONTAL_ALIGNMENT_CENTER, w + 80.0, 9)
			_draw_flag_mark(c, at + Vector2(0, -rad - 9.0), a)
		elif _move.is_empty() and id != INNER:
			UiStyle.draw_label(c, box.position + Vector2(-40, 27), SolarMap.fmt_hours(run.hours_to_region(id)), Color(UiStyle.TEXT, 0.8 * a * near * near), HORIZONTAL_ALIGNMENT_CENTER, w + 80.0, 9)
		_draw_bracket(c, at, rad + 8.0, Color(UiStyle.ACCENT if hot else BRACKET, a * (1.0 if hot else BRACKET.a * lerpf(REST, 1.0, near))))


## How near the mouse is to something `rad` wide on the screen: 1 at it, 0 far off.
func _focus(at: Vector2, rad := 0.0) -> float:
	return smoothstep(FOCUS_FAR, FOCUS_NEAR, get_local_mouse_position().distance_to(at) - rad)


## Past Neptune: the outposts, named only near the mouse.
func _draw_far(c: Control, a: float) -> void:
	for o: Dictionary in _outposts:
		var at := _screen(o["at"])
		var k := _focus(at) * a
		UiStyle.draw_text(c, at + Vector2(12, -2), o["name"], Color(UiStyle.TEXT_MUTED, k), 12)
		UiStyle.draw_label(c, at + Vector2(12, 11), "%d AU  |  No beam service" % roundi(o["au"]), Color(UiStyle.TEXT_MUTED, 0.8 * k), HORIZONTAL_ALIGNMENT_LEFT, -1, 8)



func _draw_places(c: Control, a: float) -> void:
	var lit := _hover
	var hov := get_viewport().gui_get_hovered_control()
	if hov and hov.has_meta("place"):
		lit = hov.get_meta("place")
	var hub := _screen(Vector3.ZERO, true)
	for p: Dictionary in _marks():
		_draw_trail(c, p, a * lerpf(0.4, 1.0, 1.0 if p["id"] == lit else _focus(_screen(_spot(p), true))))
	var taken: Array[Rect2] = []
	if _flagship.visible:
		var fr := 0.12 * _unit_px(_flagship.position, true)
		taken.append(Rect2(_screen(_flagship.position, true) - Vector2.ONE * fr, Vector2.ONE * fr * 2.0))
	# In the overview what circles a body closely is a row of ticks under its name.
	var chosen_id := _selected
	var labels := _marks()
	if _body == "":
		for id: String in [lit, _selected]:
			var q := run.map.place(_view, id)
			if not q.is_empty() and not _in_picture(q):
				if id == lit:
					lit = q["body"]
				if id == _selected:
					chosen_id = q["body"]
		labels.push_front({"id": _view, "name": SolarMap.body(_view, _view)["name"], "type": "moon"})
	for p: Dictionary in labels:
		var centre: bool = p["id"] == _view
		var at := hub if centre else _screen(_spot(p), true)
		var rad := maxf(_centre_r * _unit_px(Vector3.ZERO, true) if centre else _drawn_radius(p) * _unit_px(_spot(p), true), 8.0)
		var hot: bool = p["id"] == lit
		var chosen: bool = p["id"] == chosen_id
		var ticks: Array = _shown_places().filter(func(o: Dictionary) -> bool: return o["body"] == p["id"]) if _body == "" else []
		var near := 1.0 if hot or chosen else _focus(at, rad)
		var words := a * near
		var col := UiStyle.ACCENT_TEXT if hot or chosen else (UiStyle.HOSTILE.lightened(0.15) if SolarMap.guarded(p) else UiStyle.TEXT)
		# Label on the side away from the planet, or the first side clear of the others.
		var w := UiStyle.text_width(p["name"], 13)
		var right := Rect2(at.x + rad + 16.0, at.y - 12.0, w, 28.0)
		var left := Rect2(at.x - rad - 16.0 - w, at.y - 12.0, w, 28.0)
		var below := Rect2(at.x - w * 0.5, at.y + rad + 13.0, w, 28.0)
		var above := Rect2(at.x - w * 0.5, at.y - rad - 42.0, w, 28.0)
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
		c.draw_rect(box.grow_individual(6.0, 3.0, 6.0, 3.0 if _place_tag(p) != "" or not ticks.is_empty() else -9.0), Color(0.01, 0.016, 0.02, 0.45 * words), true)
		UiStyle.draw_text(c, Vector2(tx, box.position.y + 13.0), p["name"], Color(col, words), 13, align, tw)
		UiStyle.draw_label(c, Vector2(tx, box.position.y + 26.0), _place_tag(p), Color(UiStyle.TEXT_MUTED, words), align, tw, 9)
		var row := ticks.size() * 9.0 - 4.0
		var x := box.position.x + (0.0 if align == HORIZONTAL_ALIGNMENT_LEFT else (w - row if align == HORIZONTAL_ALIGNMENT_RIGHT else (w - row) * 0.5))
		for i in ticks.size():
			c.draw_rect(Rect2(x + i * 9.0, box.position.y + 20.0, 5, 5), Color(_place_color(ticks[i]), words), true)
		_draw_bracket(c, at, rad + 7.0, Color(UiStyle.ACCENT if hot else (UiStyle.ACCENT_TEXT if chosen else BRACKET), a if hot or chosen else a * BRACKET.a * lerpf(REST, 1.0, near)))
	for p: Dictionary in _lights():
		if p["id"] == _selected:
			_draw_bracket(c, _screen(_spot(p), true), 15.0, Color(UiStyle.ACCENT_TEXT, a))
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
	var orbit := float(p["orbit"]) * _scale
	var from := _drawn_radius(p) + 0.08
	var length := minf(orbit * 1.9, 5.2)
	var hub := _screen(Vector3.ZERO, true)
	var disc := _centre_r * _unit_px(Vector3.ZERO, true)
	var step := minf(0.17, orbit * 0.12)
	for i in int((length - from) / step):
		var back := from + i * step
		var w := _spot(p, back)
		var at := _screen(w, true)
		if w.dot(_cam_region.position) < 0.0 and at.distance_to(hub) < disc:
			continue  # behind the planet
		c.draw_line(at, _screen(_spot(p, back + step * 0.55), true), Color(col, 0.75 * a * pow(1.0 - back / length, 1.3)), 1.5, true)


## The transfer: the flagship and the course ahead.
func _draw_transfer(c: Control) -> void:
	var at := _screen(_flagship_pos())
	var to := _screen(_move_target())
	var from := _screen(_move["start"])
	c.draw_line(at, to, Color(UiStyle.GOOD, 0.13), 1.0, true)
	# A spark, with a short wake as long as it is fast.
	var fast := sin(PI * float(_move["t"]))
	var wake := (from - at).limit_length(70.0 * fast)
	for i in 14:
		c.draw_line(at + wake * i / 14.0, at + wake * (i + 1) / 14.0, Color(MapModels.COLD, 0.55 * pow(1.0 - i / 14.0, 2.0)), 1.5, true)
	c.draw_circle(at, 5.0, Color(MapModels.COLD, 0.10), true, -1.0, true)
	c.draw_circle(at, 1.7, Color(0.92, 0.97, 1.0), true, -1.0, true)


func _draw_flag_mark(c: Control, at: Vector2, a: float) -> void:
	c.draw_colored_polygon(PackedVector2Array([at + Vector2(0, 5), at + Vector2(-5, -4), at + Vector2(5, -4)]), Color(UiStyle.GOOD, a))


## Four corner ticks round a point.
func _draw_bracket(c: Control, at: Vector2, r: float, col: Color) -> void:
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var p := at + Vector2(sx, sy) * r
			c.draw_line(p, p - Vector2(sx * 7.0, 0), col, 1.0)
			c.draw_line(p, p - Vector2(0, sy * 7.0), col, 1.0)
