class_name MapView
extends Control
## The map (docs/map.md "Built: first step"), fixed pictures (2026-12-24, user: no moving, zooming or
## turning) at three depths: the solar system from above, its orbits to scale, in two views the mouse
## wheel zooms between (the inner system out to the belt, and the outer one); a region's overview, its planet and moons to true scale; and a close-up of
## each of those bodies with what circles it. Click to go in, Esc or right-click to go back out.
## Each picture is a backdrop rendered in detail (map_system / map_region.gdshader) with 3D models
## over it. The flagship travels between places and transfers between regions while the clock runs
## and everything orbits. Fixed to the screen there is only a ribbon (the button to
## the flagship's screen, FlagshipView; credits and standing; the pursuing fleet) and, under it, what the
## picture shows and the date (2026-12-25, user); what can be done at the selected place is `action()`, with nothing on screen to press yet.
## Field Console style (docs/ui_style.md). Reads and moves RunState; duels are Main's (fight_requested).

signal fight_requested
signal leave_requested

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
## What goes round by itself while the clock stands still (2026-12-26, user: "more movement"), radians a second: the
## swarm, the belt and Mercury's debris on the system chart, and in their own pictures.
const CHART_SWARM_PACE := 0.05
const CHART_BELT_PACE := 0.012
const CHART_RING_PACE := 0.16
const SWARM_PACE := 0.016
const RING_PACE := 0.035
const ROCKS_PACE := 0.006
## How fast clouds go round their world, radians a second, and how often a picture with moving clouds or Sol is
## drawn again (seconds).
const WEATHER := 0.012
const CLOUD_STEP := 1.0 / 12.0
const SOL_STEP := 1.0 / 20.0
## The surfaces with clouds (SolarMap "look").
const CLOUDY := [1, 2, 3, 4]
## Light of the faint fog among the belt's rocks and the swarm's mirrors (linear).
const BELT_FOG_NEAR := Color(0.110, 0.080, 0.058)
const BELT_FOG := Color(0.040, 0.050, 0.058)
const SWARM_FOG := Color(0.42, 0.26, 0.15)
## The ships' and stations' key light at Earth; SolarMap.sunlight scales it by region.
const SUN_ENERGY := 2.6
## Sunlight on the rocks of the belt's close-ups (their own shader).
const ROCK_LIGHT := 1.35
## Seconds the clock animation of a move takes: within a region, between regions, docked repair.
const TRAVEL_TIME := 1.8
## A transfer takes TRANSFER_TIME and more by its length in days, up to TRANSFER_MOST; a click hurries it.
const TRANSFER_TIME := 3.0
const TRANSFER_DAY := 0.28
const TRANSFER_MOST := 9.0
const HURRY := 5.0
## Wheel notches closer together than this (ms) are one turn.
const WHEEL_GAP := 180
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
## Top of the picture's name and the date, below the ribbon; names on the chart keep clear of them.
const CLOCK_TOP := UiStyle.HEADER_HEIGHT + 16.0
const CLOCK_SIZE := Vector2(260.0, 46.0)
## The ribbon: the flagship button's width and the pursuit bar's size.
const SHIP_BUTTON := 110.0
const PURSUIT_BAR := Vector2(340.0, 20.0)
const PURSUIT := Color(0.62, 0.17, 0.13)
const MARK_SIZE := {"station": 0.42, "derelict": 0.30, "fleet": 0.38}
const TYPE_NAMES := {"station": "Station", "moon": "Moon", "derelict": "Derelict network", "fleet": "Convoy"}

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
var _backdrops: Array = []       # [outer system, region, inner system, fog]: {"view": SubViewport, "mat": ShaderMaterial}
var _sky: ShaderMaterial         # shows the system backdrops, one fading into the other
var _foggy: Array[ShaderMaterial] = []  # what the fog covers, told how far the view is zoomed
var _bodies: Dictionary = {}     # region id -> planet node on the system chart
var _place_nodes: Dictionary = {}  # place id -> node in the region picture
var _flagship: Node3D
var _debris: Node3D              # the Cascade's drifts past Neptune (system chart)
var _ring: MultiMeshInstance3D    # Mercury's debris on the system chart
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
var _cloudy := false             # it has clouds
var _weather := 0.0              # how far they have gone round, radians
var _stirred := 0.0              # seconds since the picture was last drawn for them
var _rough := false              # drawn at one sample a pixel, to be drawn again at rest
var _centre_r := 1.0             # the drawn radius of the body in its middle
## 0 the system, 1 inside _view, and where it is heading.
var _layer := 0.0
## The system chart: 0 the outer view, 1 the inner one, and where it is heading.
var _zoom := 0.0
var _zoom_to := 0.0
var _wheeled := -10000  # when the wheel last turned, ms
var _wheel_next: Dictionary = {}  # a turn of it made during a zoom: {"in", "at"}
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

var _ribbon: Control
var _ship_button: Button
var _ship_view: FlagshipView
var _ship_open := false
var _hurry := false              # a click hurries the transfer under way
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
	_ribbon = Control.new()
	_ribbon.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_ribbon.custom_minimum_size = Vector2(0, UiStyle.HEADER_HEIGHT)
	_ribbon.mouse_filter = Control.MOUSE_FILTER_STOP
	_ribbon.draw.connect(_draw_ribbon)
	add_child(_ribbon)
	_ship_button = Button.new()
	_ship_button.text = "FLAGSHIP"
	_ship_button.toggle_mode = true
	_ship_button.add_theme_font_size_override("font_size", 11)
	_ship_button.focus_mode = Control.FOCUS_NONE
	_ship_button.size = Vector2(SHIP_BUTTON, UiStyle.HEADER_HEIGHT)
	_ship_button.toggled.connect(open_flagship)
	_ribbon.add_child(_ship_button)
	var chase := Control.new()  # only there for the bar's tooltip
	chase.set_anchors_preset(Control.PRESET_CENTER)
	chase.offset_left = -PURSUIT_BAR.x * 0.5
	chase.offset_right = PURSUIT_BAR.x * 0.5
	chase.offset_top = -PURSUIT_BAR.y * 0.5
	chase.offset_bottom = PURSUIT_BAR.y * 0.5
	chase.tooltip_text = Tooltips.compose("Time until the pursuing fleet arrives.", [], ["Starts over in every region"])
	_ribbon.add_child(chase)
	_build_ship_view()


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
	_backdrops = [_add_backdrop("map_system"), _add_world_backdrop(), _add_backdrop("map_system"), _add_backdrop("map_fog")]
	(_backdrops[3]["view"] as SubViewport).transparent_bg = true
	_sky = _add_sky(_system_root, _backdrops[0]["view"])
	_sky.set_shader_parameter("tex2", (_backdrops[2]["view"] as SubViewport).get_texture())
	_in_fog(_sky)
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
	for m: ShaderMaterial in _backdrops[1]["mats"]:
		m.set_shader_parameter("plane_n", _cam_region.basis.inverse() * Vector3.UP)
	for kc: Array in [[0, 0.0, 1.0], [2, 1.0, 6.0], [3, 0.0, 1.0]]:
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
	var mirrors := MapModels.flakes(3600, 0.34, 0.72, 0.03, Vector2(0.006, 0.02), Color(1.5, 1.1, 0.75), rng, 90)
	_system_root.add_child(mirrors)
	MapModels.circle(mirrors, CHART_SWARM_PACE, 0.5)
	var haze_at := float(run.seed % 83) * 1.9
	var glow := MapModels.haze(mirrors.multimesh, 0.95, 4.0, 0.45, SWARM_FOG, SWARM_FOG, haze_at, "chart swarm %d" % run.seed)
	MapModels.circle(glow, CHART_SWARM_PACE)
	_system_root.add_child(glow)
	for r: Dictionary in SolarMap.REGIONS:
		if r["id"] == "sun":
			_bodies["sun"] = MapModels.sun(SUN_MARK)
			_system_root.add_child(_bodies["sun"])
			continue
		_system_root.add_child(MapModels.orbit(SolarMap.ring(r["id"]), Color(0.62, 0.72, 0.78, 0.075)))
		if r["id"] == "belt":
			var belt := MapModels.belt(13000, 1.75 * SolarMap.AU_UNITS, 2.75 * SolarMap.AU_UNITS, 4.5 * SolarMap.AU_UNITS, run.seed)
			_system_root.add_child(belt)
			MapModels.circle(belt, CHART_BELT_PACE, 2.75 * SolarMap.AU_UNITS)
			var mist := MapModels.haze(belt.multimesh, 4.7 * SolarMap.AU_UNITS, 0.32, 0.5, BELT_FOG_NEAR, BELT_FOG, haze_at, "belt %d" % run.seed)
			MapModels.circle(mist, CHART_BELT_PACE)
			_system_root.add_child(mist)
		var holder := Node3D.new()
		var look := int(r["look"])
		var b := MapModels.body(0 if look == 5 else look, r["a"], r["b"], _mark(r), rng.randf() * 40.0, 0.0 if look == 0 else 0.9)
		MapModels.real_ground(b.material_override, r["id"])
		MapModels.shape(b.material_override, r["id"])
		# Seen from above, so the poles lean up the screen or every planet would show its cap.
		var pole := Vector3(-0.6, 0, 0.12)
		holder.add_child(b)
		if r["id"] == "saturn":
			pole = Vector3(-0.45, 0, 0.3)
			var rg := MapModels.rings(_mark(r))
			rg.rotation = pole
			holder.add_child(rg)
		if r["id"] == "mercury":
			_ring = MapModels.debris_ring(700, _mark(r), Vector2(0.004, 0.010), "chart ring %d" % run.seed)
			MapModels.circle(_ring, CHART_RING_PACE, _mark(r) * 1.6)
			holder.add_child(_ring)
		if r["id"] in SolarMap.BELT:
			# A faint light behind them, or they are dark specks among the rocks.
			var halo := MapModels.glow(_mark(r) * 2.6, (r["a"] as Color) * 0.55)
			halo.position = -Vector3(0, sin(PITCH), cos(PITCH)) * _mark(r) * 1.4
			holder.add_child(halo)
		elif not SolarMap.is_inner(r["id"]):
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
	_in_fog(_debris.material_override)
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


## Gives a material the system chart's fog (map_fog_at.gdshaderinc).
func _in_fog(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("fog", (_backdrops[3]["view"] as SubViewport).get_texture())
	_foggy.append(mat)


## Points the system camera: 0 the outer view, 1 the inner, in between on the way.
func _aim_system(zoom: float) -> void:
	var reach := _reach(zoom)
	for m in _foggy:
		m.set_shader_parameter("fog_scale", OUTER_VIEW / reach)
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


## The region's backdrop: a 3D quad, as only 3D shaders are compiled in the background (ShaderWarmth). Its materials are
## the worlds' (map_region) and Sol's (map_sol); "mat" is the one in use.
func _add_world_backdrop() -> Dictionary:
	var v := world_port()
	v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(v)
	var mats: Array[ShaderMaterial] = []
	for shader: String in WORLD_SHADERS:
		mats.append(ShaderMaterial.new())
		mats[-1].shader = load(shader)
	var quad := screen_quad(mats[0])
	v.add_child(quad)
	return {"view": v, "mat": mats[0], "mats": mats, "quad": quad}


const WORLD_SHADERS := ["res://shaders/map_region.gdshader", "res://shaders/map_sol.gdshader"]


## A viewport that a quad fills with linear light.
static func world_port() -> SubViewport:
	var v := SubViewport.new()
	v.own_world_3d = true
	v.use_hdr_2d = true
	v.msaa_3d = Viewport.MSAA_DISABLED
	v.positional_shadow_atlas_size = 0
	v.add_child(Camera3D.new())
	return v


static func screen_quad(mat: ShaderMaterial) -> MeshInstance3D:
	var quad := MeshInstance3D.new()
	quad.mesh = QuadMesh.new()
	quad.extra_cull_margin = 16000.0
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.material_override = mat
	return quad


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
	# The camera sees a ball this near a touch larger than its radius.
	var far := REGION_HALF / tan(deg_to_rad(FOV * 0.5))
	var disc := _centre_r / REGION_HALF / sqrt(1.0 - pow(_centre_r / far, 2.0))
	var m: ShaderMaterial = _backdrops[1]["mats"][1 if id == "sun" else 0]
	_backdrops[1]["mat"] = m
	(_backdrops[1]["quad"] as MeshInstance3D).material_override = m
	_cloudy = int(b["look"]) in CLOUDY
	for kv: Array in [["kind", b["look"]], ["col_a", b["a"]], ["col_b", b["b"]], ["seed", rng.randf() * 60.0], ["air", b["air"]],
			["center", Vector2(0, REGION_DROP / REGION_HALF)], ["radius", disc], ["rings", b["id"] == "saturn"], ["axis_n", _cam_region.basis.inverse() * (SolarMap.lean(r) * Vector3.UP)]]:
		m.set_shader_parameter(kv[0], kv[1])
	MapModels.real_ground(m, b["id"])
	MapModels.shape(m, b["id"])
	MapModels.shape(_planet.material_override, b["id"])  # what hides things behind it; _aim_sun turns it
	m.set_shader_parameter("town_share", SolarMap.town_lights(id, b["id"]))
	m.set_shader_parameter("town_seed", float(String(b["id"]).hash() % 500))
	# At the Sun the light comes from the middle; anywhere else _aim_sun sets it, below.
	_light.visible = id != "sun"
	if id == "sun":
		var swarm := MapModels.flakes(9000, _centre_r * 1.6, SolarMap.OUTER + 0.7, 0.12, Vector2(0.006, 0.019), Color(1.15, 0.78, 0.48), rng, 90)
		MapModels.circle(swarm, SWARM_PACE, _centre_r * 3.0)
		_region_root.add_child(swarm)
		_place_nodes["swarm"] = swarm
		var mist := MapModels.haze(swarm.multimesh, SolarMap.OUTER + 1.4, 0.6, 0.24, SWARM_FOG, SWARM_FOG * 0.6, rng.randf() * 90.0, "swarm %d" % run.seed)
		MapModels.circle(mist, SWARM_PACE)
		_region_root.add_child(mist)
		_place_nodes["haze"] = mist
	if id == "mercury":
		var ring := MapModels.debris_ring(9000, _centre_r, Vector2(0.006, 0.021), "ring %d" % run.seed)
		ring.basis = SolarMap.lean(r)
		MapModels.circle(ring, RING_PACE, _centre_r * 1.6, SolarMap.lean(r) * Vector3.UP)
		_region_root.add_child(ring)
		_place_nodes["ring"] = ring
	if id in SolarMap.BELT:
		var rocks := MapModels.rocks(900, 12.0, _centre_r, rng)
		MapModels.circle(rocks, ROCKS_PACE, 5.0)
		_region_root.add_child(rocks)
		_place_nodes["rocks"] = rocks
		var mist := MapModels.haze(null, 14.0, 0.22, 0.28, BELT_FOG, BELT_FOG, rng.randf() * 90.0, "")
		MapModels.circle(mist, ROCKS_PACE)
		_region_root.add_child(mist)
		_place_nodes["haze"] = mist
	for p: Dictionary in run.map.places[id]:
		if not _in_picture(p):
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
				MapModels.shape((model as MeshInstance3D).material_override, p["id"])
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
	# The solid turned as the picture has it (body_frame in map_region.gdshader), which looks straight at
	# it; the camera sits a little lower.
	var axis := _cam_region.basis.z
	var low := Basis(Quaternion(axis, (_cam_region.position - _cam_region.basis.y * REGION_DROP).normalized()))
	var pole := SolarMap.lean(SolarMap.region(_view)) * Vector3.UP
	var side := pole.cross(axis).normalized()
	_planet.basis = low * Basis(side, pole, side.cross(pole)) * Basis(Vector3.UP, turn) * Basis.from_scale(Vector3.ONE * _centre_r * 0.995)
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
	if _place_nodes.has("ring"):
		((_place_nodes["ring"] as MultiMeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("sun_dir", dir)
	if _place_nodes.has("rocks"):
		var stone := (_place_nodes["rocks"] as MultiMeshInstance3D).material_override as ShaderMaterial
		stone.set_shader_parameter("sun_dir", dir)
		stone.set_shader_parameter("bright", bright * ROCK_LIGHT)
	for p: Dictionary in run.map.places[_view]:
		if p["type"] == "moon" and _place_nodes.has(p["id"]):
			var ball := _place_nodes[p["id"]].get_child(0) as MeshInstance3D
			(ball.material_override as ShaderMaterial).set_shader_parameter("sun_dir", dir)
			(ball.material_override as ShaderMaterial).set_shader_parameter("sunlight", bright)
	# The models' light is lifted a little, or everything seen from above would be in shade.
	_light.look_at_from_position(dir + Vector3.UP * 0.55, Vector3.ZERO)


## The clouds of the world in the middle, and everything on Sol, move while the picture stands still: it is drawn again
## a few times a second, finely, which is as smooth as every frame at their pace.
func _stir(delta: float) -> void:
	if not _still() or not (_cloudy or _view == "sun"):
		return
	_stirred += delta
	_weather += delta * WEATHER
	if _stirred < (SOL_STEP if _view == "sun" else CLOUD_STEP):
		return
	_stirred = 0.0
	_backdrops[1]["mat"].set_shader_parameter("weather", _weather)
	_render_backdrop(1)


func _process(delta: float) -> void:
	_ribbon.queue_redraw()
	_ship_button.disabled = not _ship_open and (not _move.is_empty() or _transfer_to != "" or _travel_to != "" or _intro_left > 0.0)
	if _ship_open:
		return  # the map stands still behind the flagship's screen
	_step_camera(delta)
	_step_dive(delta)
	_step_move(delta)
	if not _wheel_next.is_empty() and _still():
		var turn := _wheel_next
		_wheel_next = {}
		_wheel_step(turn["in"], turn["at"])
	_labels = move_toward(_labels, 1.0, delta / LABEL_TIME) if _still() else 0.0
	_place_all(delta)
	_fit_resolution()
	_hover = _pick(get_local_mouse_position()) if _over_map() and _move.is_empty() and _confirm == null else ""
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _hover != "" else Control.CURSOR_ARROW
	_overlay.queue_redraw()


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


## Puts every body and the flagship where the clock says, and shows the right picture.
func _place_all(delta: float) -> void:
	# The inner planets grow out of nothing on the way in: in the outer view they were dark specks
	# against Sol's glow (2026-12-25, user).
	var inner := smoothstep(0.05, 0.5, _ease(_zoom))
	for id: String in _bodies:
		(_bodies[id] as Node3D).position = run.map.region_pos(id, run.hours)
		var grown := inner if id != "sun" and SolarMap.is_inner(id) else 1.0
		(_bodies[id] as Node3D).visible = grown > 0.0
		(_bodies[id] as Node3D).scale = Vector3.ONE * _mark_scale(id) * maxf(grown, 0.001)
		if id != "sun":
			var ball := (_bodies[id] as Node3D).get_child(0) as Node3D
			ball.basis = (ball.get_meta("pole") as Basis) * Basis(Vector3.UP, _turned(id, id))
	for p: Dictionary in run.map.places[_view]:
		if not _place_nodes.has(p["id"]):
			continue
		var n: Node3D = _place_nodes[p["id"]]
		n.position = _spot(p)
		if p["type"] == "station":
			(n.get_child(0) as Node3D).rotate_object_local(Vector3.UP, delta * 0.1)
		elif p["type"] == "moon":
			n.basis = (p["lean"] as Basis) * Basis(Vector3.UP, run.map.turned(_view, p["id"], run.hours))
		elif p["type"] == "fleet":
			n.rotation.y = _heading(_along(p))
	# The swarm turns with the calendar, and a little even while the clock stands still.
	_spin += delta * 0.015
	_plane.set_shader_parameter("turn", _spin + TAU * run.hours / (24.0 * 25.0))
	_debris.rotation.y = _spin * 0.12
	var ringed: Vector3 = (_bodies["mercury"] as Node3D).position
	(_ring.material_override as ShaderMaterial).set_shader_parameter("centre", ringed)
	(_ring.material_override as ShaderMaterial).set_shader_parameter("sun_dir", -ringed.normalized())
	_place_flagship()
	if _layer > 0.0:
		_aim_sun()
		_stir(delta)
	var region := _in_region()
	_system_root.visible = not region
	_region_root.visible = region
	var c := _cam_region if region else _cam_system
	var eye: Camera3D = _views[_live]["eye"]
	eye.transform = c.transform
	eye.v_offset = c.v_offset
	_compose()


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


## Whether the flagship is in the picture: always in the one its region opens on, else at that body.
func _flagship_here() -> bool:
	return run.region == _view and _move.get("kind", "") != "transfer" and (_body == _default_body(_view) or SolarMap.home(run.here()) == _body)


## A place's spot in the region picture, or `back` chart units behind it on its orbit.
func _spot(p: Dictionary, back := 0.0) -> Vector3:
	var at := SolarMap.on_orbit(p, run.hours, back / _scale)
	return (at + run.map.body_pos(_view, p["body"], run.hours) - run.map.body_pos(_view, _body, run.hours)) * _scale


func _drawn_radius(p: Dictionary) -> float:
	if p["type"] == "moon":
		# To the planet's scale, but never too small to see.
		return maxf(float(SolarMap.body(_view, p["id"])["km"]) * _scale, 0.075)
	return float(MARK_SIZE.get(p["type"], 0.0)) * 0.62 * MARK_SCALE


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
	return _alongside(run.map.berth(run.region, _move["id"]))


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
		for k in _backdrops.size():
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
	return maxf(_mark(SolarMap.region(id)) * _mark_scale(id) * _unit_px(w), 6.0) * float({"saturn": 1.6, "mercury": 1.6}.get(id, 1.0))


## What can be clicked in the system chart's view: the outer planets and the inner system as one, or
## the inner regions and any outer planet that is in sight.
func _chart_marks() -> Array:
	var clear := Rect2(60.0, 70.0, size.x - 120.0, size.y - 130.0)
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
		for p: Dictionary in _marks():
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
		return p["type"] != "fleet" or SolarMap.guarded(p) or (_view == run.region and p["id"] == run.place))


## Those of them with a mark of their own in this picture.
func _marks() -> Array:
	return _shown_places().filter(_in_picture)


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or _confirm != null:
		return
	if mb.button_index == MOUSE_BUTTON_LEFT:
		_click(mb.position)
	elif mb.button_index == MOUSE_BUTTON_RIGHT:
		go_back()
	elif mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_wheel(mb.button_index == MOUSE_BUTTON_WHEEL_UP, mb.position)


## The wheel: in from the outer system to the inner and to Sol, and from a region to the moon under
## the mouse or else its planet; out from any picture to the one round it. One turn of it goes one
## step, however many notches; a turn made while the picture zooms is kept for when it stands still.
func _wheel(inwards: bool, at: Vector2) -> void:
	var now := Time.get_ticks_msec()
	var same := now - _wheeled < WHEEL_GAP
	_wheeled = now
	if same or _confirm != null:
		return
	if not _still() and _move.is_empty():
		_wheel_next = {"in": inwards, "at": at}
	else:
		_wheel_step(inwards, at)


func _wheel_step(inwards: bool, at: Vector2) -> void:
	if busy():
		return
	if not inwards:
		go_back()
	elif not _in_region():
		if _zoom == 1.0:
			show_region("sun")
		else:
			zoom_system(true)
	elif _body == _default_body(_view):
		var id := _pick(at)
		if run.map.place(_view, id).get("type", "") != "moon":
			id = _view
		if id != _body:
			select(id)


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
	elif _ship_open:
		if not _ship_view.go_back():
			open_flagship(false)
	elif not go_back() and not busy():
		_ask_leave()


## Opens or closes the flagship's screen. The map isn't drawn behind it.
func open_flagship(on: bool) -> void:
	if on == _ship_open:
		return
	_ship_open = on
	_ship_button.set_pressed_no_signal(on)
	_ship_view.set_open(on)
	(_views[_live]["port"] as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED if on else SubViewport.UPDATE_ALWAYS


## Built with the map, closed: on the click it took a quarter of a second (2026-12-26, user: "freezes").
func _build_ship_view() -> void:
	_ship_view = FlagshipView.new()
	_ship_view.run = run
	_ship_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ship_view.offset_top = UiStyle.HEADER_HEIGHT
	_ship_view.close_requested.connect(open_flagship.bind(false))
	add_child(_ship_view)
	move_child(_ship_view, _ribbon.get_index())


## One picture out: a close-up, its region's overview, the inner system, the outer. False if there is none.
func go_back() -> bool:
	if busy():
		return false
	if not _in_region():
		if _zoom == 0.0:
			return false
		zoom_system(false)
	elif _body != _default_body(_view):
		if _selected != "" and _body != "":
			_selected = ""
		show_body("")
	else:
		show_system()
	return true


## Zooms the system chart to its inner or outer view.
func zoom_system(inner: bool) -> void:
	if not _in_region() and _layer == 0.0 and _move.is_empty():
		_zoom_to = 1.0 if inner else 0.0


func show_system() -> void:
	if _transfer_to != "" or _travel_to != "" or not _move.is_empty():
		return
	_leave_region(SolarMap.is_inner(_view))


## Out of the region to the system chart, in its inner or outer view.
func _leave_region(inner: bool) -> void:
	if not _in_region():
		return
	_zoom_to = 1.0 if inner else 0.0
	_zoom = _zoom_to
	_match_chart()
	_change_view()
	_layer_to = 0.0


## Jumps straight to a view, without the flight: "system" ("inner", "outer"), a region id, region.body or "flagship" (--run-view).
func open_at(what: String) -> void:
	if what == "flagship":
		_intro_left = 0.0
		open_flagship(true)
	elif what in ["system", "inner", "outer"]:
		show_system()
		if what != "system":
			_zoom_to = 1.0 if what == "inner" else 0.0
		_zoom = _zoom_to
	else:
		show_region(what.get_slice(".", 0))
		if what.contains("."):
			_open_region(_view, what.get_slice(".", 1))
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


## Goes to a body's close-up in the open region, or ("") to the picture the region opens on.
func show_body(id: String) -> void:
	var top := _default_body(_view)
	if id == "":
		id = top
	if id == _body or not _dive.is_empty():
		return
	var from := _body
	var r := _centre_px()
	var way := 0
	if id == top:
		way = -1
	elif from == top:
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


## Selects a place in the open region and goes to the picture it is seen in; the region's own id is
## its planet ("" none).
func select(id: String) -> void:
	_selected = "" if id == _view else id
	if id == _view:
		show_body(id)
	elif id != "":
		var p := run.map.place(_view, id)
		if p["type"] == "moon" or not _in_picture(p):
			show_body(SolarMap.home(p))


## What can be done at the selected place, or in the open region with none selected: "engage", "repair",
## "travel", "transfer", or "" (nothing). Nothing on screen offers it yet (2026-12-25).
func action() -> String:
	if not _in_region():
		return ""
	if _view != run.region:
		return "transfer"
	if _selected == "":
		return ""
	if _selected != run.place:
		return "travel"
	if SolarMap.guarded(run.here()):
		return "engage"
	return "repair" if run.can_repair() else ""


## Does it (--run-autoplay, --run-act).
func act() -> bool:
	var what := action()
	if what == "" or busy():
		return false
	match what:
		"engage": fight_requested.emit()
		"repair": _repair()
		"travel": _travel(_selected)
		"transfer": _transfer()
	return true


func busy() -> bool:
	return not _move.is_empty() or _transfer_to != "" or _travel_to != "" or _intro_left > 0.0 or not _still()


## Whether the picture stands still: not zooming, and not on the way into or out of anything.
func _still() -> bool:
	return _layer == _layer_to and _zoom == _zoom_to and _dive.is_empty()


func _begin_move(kind: String, id: String, hours: float, time: float) -> void:
	var start := run.map.region_pos(run.region, run.hours) if kind == "transfer" else _flagship_pos()
	_move = {"kind": kind, "id": id, "t": 0.0, "time": time, "from": run.hours, "hours": hours, "start": start}


## The trip is watched in the close-up of the body both ends are at, else in the overview.
func _travel(id: String) -> void:
	var from := SolarMap.home(run.here())
	_travel_to = id
	show_body(from if from == SolarMap.home(run.map.place(_view, id)) else "")


func _transfer() -> void:
	_transfer_to = _view
	_leave_region(SolarMap.is_inner(_view) and SolarMap.is_inner(run.region))


func _repair() -> void:
	_begin_move("repair", run.place, run.repair_hours(), REPAIR_TIME)


# ------------------------------------------------------------------ names and dialogs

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
	_draw_clock(c)


## What the picture shows, and the day and hour since the run began, top centre.
func _draw_clock(c: Control) -> void:
	var h := int(run.hours)
	var title := "Inner system" if _zoom_to > 0.5 else "Outer system"
	if _in_region():
		title = SolarMap.region(_view)["name"] if _body == "" or _body == _view else SolarMap.body(_view, _body)["name"]
	UiStyle.draw_title(c, Vector2(0, CLOCK_TOP + 18.0), title, UiStyle.TEXT_STRONG, HORIZONTAL_ALIGNMENT_CENTER, size.x, 20)
	UiStyle.draw_label(c, Vector2(0, CLOCK_TOP + 38.0), "Day %d  %02d:00" % [h / 24 + 1, h % 24], UiStyle.ACCENT_TEXT if not _move.is_empty() else UiStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER, size.x, 11)


## The bar across the top (2026-12-25, user's layout): the flagship button, then credits and standing; in
## the middle the pursuing fleet, red filling the bar as it nears and the time left written on it.
func _draw_ribbon() -> void:
	var h := UiStyle.HEADER_HEIGHT
	_ribbon.draw_rect(Rect2(0, 0, _ribbon.size.x, h), UiStyle.RIBBON, true)
	_ribbon.draw_rect(Rect2(0, h - 1.0, _ribbon.size.x, 1.0), UiStyle.FRAME, true)
	UiStyle.draw_readouts_left(_ribbon, SHIP_BUTTON + 14.0, 20.0, [["Beam credits", UiStyle.fmt_int(RunState.total(run.credits))],
		["Standing", UiStyle.fmt_int(RunState.total(run.standing))]])
	var bar := Rect2(((_ribbon.size - PURSUIT_BAR) * 0.5).round(), PURSUIT_BAR)
	var left := run.pursuit_left(run.hours)
	var share := 1.0 - left / RunState.PURSUIT_HOURS
	var text := "%dd %02dh" % [int(left) / 24, int(left) % 24] if left > 0.0 else "Arrived"
	if _move.get("kind", "") == "transfer":  # leaving it behind: the bar empties on the way
		share = (1.0 - run.pursuit_left(float(_move["from"])) / RunState.PURSUIT_HOURS) * (1.0 - float(_move["t"]))
		text = "In transit"
	UiStyle.draw_bar(_ribbon, bar, share, PURSUIT)
	_ribbon.draw_rect(bar.grow(-0.5), UiStyle.FRAME, false, 1.0)
	_ribbon.draw_string(UiStyle.body_font(), bar.position + Vector2(0, 14), text, HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, 12, UiStyle.TEXT_STRONG)
	Tooltips.underline(_ribbon, UiStyle.body_font(), bar.position + Vector2(0, 14), text, 12, UiStyle.TEXT_STRONG, HORIZONTAL_ALIGNMENT_CENTER, bar.size.x)


func _draw_regions(c: Control, a: float) -> void:
	if _zoom < 0.5:
		_draw_survey(c, a)
	if _move.get("kind", "") == "transfer":
		return  # alone in the dark
	var marks := _chart_marks()
	var ship_at := INNER if _zoom_to < 0.5 and SolarMap.is_inner(run.region) else run.region
	# Labels: under the planet, or the first side clear of the other planets and labels.
	var taken: Array[Rect2] = [Rect2(Vector2((size.x - CLOCK_SIZE.x) * 0.5, CLOCK_TOP), CLOCK_SIZE)]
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


func _draw_places(c: Control, a: float) -> void:
	var lit := _hover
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
		if clear.has_point(at) and at.y > CLOCK_TOP + CLOCK_SIZE.y:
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
