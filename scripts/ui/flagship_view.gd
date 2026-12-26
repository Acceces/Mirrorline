class_name FlagshipView
extends Control
## The flagship's own screen (docs/flagship.md), opened from the map's ribbon and covering everything
## under it (2026-12-25, user: the ship front and centre with menus at the sides, after Elite Dangerous's
## fleet carrier screen): the ship in 3D, the list of its modules on the left, the ship's state and the chosen
## module's menu on the right. Each module has a shot of its own through a long lens; the player doesn't move
## the camera (2026-12-26, user). Shows RunState.

signal close_requested

const MARGIN := 24.0
const TOP := 96.0
const RAIL := 44.0
const LIST_WIDTH := 250.0
const STATUS_WIDTH := 330.0
const STATUS_HIGH := 128.0
const FADE := 0.18
const FOV := 26.0
## Seconds the camera takes from one shot to another.
const SHOT_TIME := 0.9
const YAW := 0.70
const PITCH := 0.24
## The nearest world's edge under the middle of the first view, radians.
const SKY_LOW := 0.05
const SOL_ASIDE := 0.62
## Night begins a little before the edge of a settled world, for its city lights (LocationSky.create).
const DUSK := -0.10
const SUN_ENERGY := 2.5
const SUN_COLOUR := Color(1.0, 0.98, 0.95)
## A weak light from beside the camera, so the ship's night side can be made out.
const FILL := 0.45
## Glow beside a battle's: nothing here is as bright as weapons, and the hull shouldn't bloom.
const GLOW := 0.75
## How far from the ship's middle anything casts a shadow (metres).
const SHADOW := 760.0
const PICK := 16.0
## The middle of the ship, and how much of it a full view frames (metres).
const MIDDLE := Vector3(0, 0, -20)
const REACH := 545.0
## The whole ship's shot, like those in FlagshipModel.PARTS.
const WHOLE := {"look": MIDDLE, "reach": REACH, "yaw": YAW, "pitch": PITCH, "fov": FOV}
const PART_NAMES := {"": "Whole ship", "sail": "Sail", "command": "Command", "habitat": "Habitat", "hangar": "Hangar", "radiators": "Radiators", "drive": "Drive"}
const PART_TEXTS := {
	"sail": "Mirrors folded into the prow. Unfolded, they catch a network's beam, which moves the ship between regions at 0.5 G.",
	"command": "Bridge and flight control.",
	"habitat": "Crew quarters. The drum turns to give weight while the ship coasts.",
	"hangar": "Holds the combat ships. They launch and land through the bays in its sides.",
	"radiators": "Give off the ship's waste heat.",
	"drive": "Moves the ship inside a region.",
}

var run: RunState
## The module looked at (FlagshipModel.PARTS), "" the whole ship.
var part := ""

var _box: SubViewportContainer
var _port: SubViewport
var _cam: Camera3D
var _sun: DirectionalLight3D
var _fill: DirectionalLight3D
var _sky: ShaderMaterial
var _place_sky: LocationSky
var _env: Environment
var _sky_of := []                # region, place and hour it was made for
var _ring: Node3D
var _overlay: Control
var _panel: ConsolePanel
var _list: ConsolePanel
var _rows: Array[Button] = []
var _px := 1.0
var _pixel := 0.0                # one pixel's angle
var _now := WHOLE                # the shot as it is
var _from := WHOLE               # and as it was when the last one was chosen
var _moved := 1.0                # how much of the way from there is done
var _time := 0.0
var _hot := ""                   # part under the mouse, on the ship or in the list
var _hot_row := ""


func _ready() -> void:
	theme = UiStyle.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	var back := ColorRect.new()
	back.color = Color(0.004, 0.008, 0.012)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	_build_stage()
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	_build_list()
	var out := _close_button()
	out.anchor_top = 1.0
	out.anchor_bottom = 1.0
	out.offset_left = MARGIN
	out.offset_right = MARGIN + RAIL
	out.offset_top = -MARGIN - RAIL
	out.offset_bottom = -MARGIN
	out.pressed.connect(func() -> void: close_requested.emit())
	refresh()
	_set_sky()
	hide()
	set_process(false)


## The sky where the flagship is (docs/sky.md), made anew when it or the clock has moved. The ship's first view has
## the world below and behind it.
func _set_sky() -> void:
	var now := [run.region, run.place, run.hours]
	if now == _sky_of:
		return
	_sky_of = now
	if _place_sky:
		_place_sky.queue_free()
	var ahead := -_view_dir(YAW, PITCH)
	_place_sky = LocationSky.create(run.sky(), ahead, _view_dir(YAW - 0.75, 0.6), SKY_LOW, SOL_ASIDE, DUSK)
	PostFx.apply(_env, PostFx.mood(_place_sky.sky))
	_env.glow_intensity *= GLOW
	_port.add_child(_place_sky)
	_sun.light_energy = SUN_ENERGY
	_sun.light_color = SUN_COLOUR
	_place_sky.light_with(_sun, _sky)


## The way from the ship to a camera turned this far.
static func _view_dir(yaw: float, pitch: float) -> Vector3:
	return Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))


## Shown or hidden: a hidden one renders nothing, and starts hidden.
func set_open(on: bool) -> void:
	if on:
		visible = true
		_set_sky()
		modulate.a = 0.0
		part = ""
		_hot = ""
		_moved = 1.0
		refresh()
	set_process(on)
	mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE
	_port.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	var t := create_tween()
	t.tween_property(self, "modulate:a", 1.0 if on else 0.0, FADE)
	if not on:
		t.tween_callback(hide)


# ------------------------------------------------------------------ the ship

func _build_stage() -> void:
	_box = SubViewportContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	_port = SubViewport.new()
	_port.own_world_3d = true
	_port.msaa_3d = Viewport.MSAA_4X
	_port.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_box.add_child(_port)
	# Space as in the battles: hard sunlight, almost nothing in the shadows (docs/visual_style.md).
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	_sky = ShaderMaterial.new()
	_sky.shader = load("res://shaders/starfield.gdshader")
	env.sky = Sky.new()
	env.sky.sky_material = _sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.52, 0.60)
	env.ambient_light_energy = 0.10
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_env = env
	var we := WorldEnvironment.new()
	we.environment = env
	_port.add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.shadow_bias = 0.3
	_sun.shadow_normal_bias = 2.0
	_port.add_child(_sun)
	_fill = DirectionalLight3D.new()
	_fill.light_energy = FILL
	_fill.light_color = Color(0.80, 0.88, 1.0)
	_fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_port.add_child(_fill)
	var ship := FlagshipModel.build(GameDB.get_hull(String(run.ship["hull"])))
	_ring = ship.get_meta("ring")
	_port.add_child(ship)
	_cam = Camera3D.new()
	_cam.fov = FOV
	_cam.near = 4.0
	_cam.far = 16000.0
	_port.add_child(_cam)
	_cam.current = true


func _process(delta: float) -> void:
	_px = maxf(get_viewport().get_final_transform().get_scale().x, 0.25)
	var want := Vector2i((size * _px).round())
	if want.x > 1 and want.y > 1 and _port.size != want:
		_port.size = want
		_box.size = Vector2(want)
		_box.scale = Vector2.ONE / _px
	_time += delta
	_ring.rotation.z = fmod(_time * 0.10, TAU)
	if _moved < 1.0:
		_moved = minf(_moved + delta / SHOT_TIME, 1.0)
	_now = _between(_from, _shot(part), smoothstep(0.0, 1.0, _moved))
	var yaw: float = _now["yaw"]
	var fov: float = _now["fov"]
	var look: Vector3 = _now["look"]
	var half := tan(deg_to_rad(fov * 0.5)) * size.x / maxf(size.y, 1.0)
	_cam.fov = fov
	_cam.position = look + _view_dir(yaw, _now["pitch"]) * (float(_now["reach"]) / (half * 0.62))
	_cam.look_at(look, Vector3.UP)
	# The shadows' four slices cover the ship alone, not the empty kilometres before it.
	var away := _cam.position.distance_to(MIDDLE)
	var near := maxf(away - SHADOW, 20.0)
	var far := away + SHADOW
	_sun.directional_shadow_max_distance = far
	_sun.directional_shadow_split_1 = near / far
	_sun.directional_shadow_split_2 = lerpf(near, far, 0.3) / far
	_sun.directional_shadow_split_3 = lerpf(near, far, 0.62) / far
	_fill.rotation = Vector3(deg_to_rad(-34.0), PI - yaw + deg_to_rad(-42.0), 0.0)
	var pixel := deg_to_rad(fov) / maxf(_port.size.y, 1.0)
	if absf(pixel - _pixel) > _pixel * 0.01 or _moved >= 1.0 and pixel != _pixel:
		_pixel = pixel
		_sky.set_shader_parameter("px_angle", pixel)
	_place_sky.set_pixel(pixel)
	_hot = _hot_row
	if _hot == "" and part == "" and get_viewport().gui_get_hovered_control() == self:
		_hot = _pick_part(get_local_mouse_position())
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _hot != "" and _hot_row == "" else Control.CURSOR_ARROW
	_overlay.queue_redraw()


static func _shot(id: String) -> Dictionary:
	return FlagshipModel.PARTS.get(id, WHOLE)


## Lens and framing change by the same share every moment, or a zoom would race at its far end.
static func _between(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	return {"look": (a["look"] as Vector3).lerp(b["look"], k), "yaw": lerpf(a["yaw"], b["yaw"], k), "pitch": lerpf(a["pitch"], b["pitch"], k),
		"reach": exp(lerpf(log(a["reach"]), log(b["reach"]), k)), "fov": exp(lerpf(log(a["fov"]), log(b["fov"]), k))}


func _part_at(id: String) -> Vector2:
	return _cam.unproject_position(FlagshipModel.PARTS[id]["at"]) / _px


func _pick_part(at: Vector2) -> String:
	for id: String in FlagshipModel.PARTS:
		if _part_at(id).distance_to(at) < PICK:
			return id
	return ""


## Shows a module, or the whole ship ("").
func select_part(id: String) -> void:
	if id == part:
		return
	part = id
	_hot = ""
	_from = _now
	_moved = 0.0
	refresh()
	if _panel:
		_panel.modulate.a = 0.0
		create_tween().tween_property(_panel, "modulate:a", 1.0, FADE)


## From a module back to the whole ship; false if that is shown already.
func go_back() -> bool:
	if part == "":
		return false
	select_part("")
	return true


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null:
		return
	accept_event()
	if not mb.pressed:
		return
	if mb.button_index == MOUSE_BUTTON_LEFT and part == "":
		select_part(_pick_part(mb.position))
	elif mb.button_index == MOUSE_BUTTON_RIGHT and not go_back():
		close_requested.emit()


# ------------------------------------------------------------------ menus

func _close_button() -> Button:
	var b := Button.new()
	b.size = Vector2(RAIL, RAIL)
	b.custom_minimum_size = Vector2(RAIL, RAIL)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = "Back to the map"
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.draw.connect(func() -> void:
		var col := UiStyle.TEXT_STRONG if b.is_hovered() else UiStyle.TEXT
		for l: Array in [[Vector2(3, -10), Vector2(-10, -10), Vector2(-10, 10), Vector2(3, 10)], [Vector2(-3, 0), Vector2(12, 0)], [Vector2(7, -5), Vector2(12, 0), Vector2(7, 5)]]:
			var pts := PackedVector2Array()
			for q: Vector2 in l:
				pts.append(b.size * 0.5 + q)
			b.draw_polyline(pts, col, 1.5, true))
	add_child(b)
	return b


## The modules, always shown.
func _build_list() -> void:
	_list = ConsolePanel.new("Modules")
	_list.mouse_filter = Control.MOUSE_FILTER_STOP
	_list.position = Vector2(MARGIN, TOP)
	_list.custom_minimum_size = Vector2(LIST_WIDTH, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_list.add_child(v)
	for id: String in [""] + FlagshipModel.PARTS.keys():
		var b := _part_row(id, {"sail": "Folded", "hangar": "1 ship"}.get(id, ""))
		_rows.append(b)
		v.add_child(b)
	add_child(_list)


## Rebuilds the chosen module's menu from the run.
func refresh() -> void:
	for b in _rows:
		b.queue_redraw()
	if _panel:
		remove_child(_panel)
		_panel.queue_free()
		_panel = null
	if part == "":
		return
	_panel = ConsolePanel.new(PART_NAMES[part])
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var wide := STATUS_WIDTH + 24.0
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.offset_left = -MARGIN + 12.0 - wide
	_panel.offset_right = -MARGIN + 12.0
	_panel.offset_top = TOP - 12.0 + STATUS_HIGH + 8.0
	_panel.custom_minimum_size = Vector2(wide, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_panel.add_child(v)
	var l := UiStyle.body_label(PART_TEXTS[part], 13)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(wide - UiStyle.PADDING * 2.0, 0)
	v.add_child(l)
	add_child(_panel)
	match part:
		"hangar": _fill_hangar(v)
		"command": _fill_factions(v)


func _part_row(id: String, state: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 30)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.set_meta("part", id)
	for s: String in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	b.draw.connect(func() -> void:
		var on := id == part
		UiStyle.draw_card(b, Rect2(Vector2.ZERO, b.size), UiStyle.ACCENT if on else UiStyle.FRIENDLY, b.is_hovered())
		UiStyle.draw_text(b, Vector2(14, 20), PART_NAMES[id], UiStyle.ACCENT_TEXT if on else UiStyle.TEXT, 13)
		UiStyle.draw_label(b, Vector2(0, 19), state, UiStyle.TEXT_MUTED, HORIZONTAL_ALIGNMENT_RIGHT, b.size.x - 10.0, 9))
	b.mouse_entered.connect(func() -> void: _hot_row = id)
	b.mouse_exited.connect(func() -> void: _hot_row = "" if _hot_row == id else _hot_row)
	b.pressed.connect(select_part.bind(id))
	return b


## The combat ship: Integrity, hardpoints, modules and gear, details in tooltips.
func _fill_hangar(v: VBoxContainer) -> void:
	var hull := GameDB.get_hull(String(run.ship["hull"]))
	v.add_child(ConsoleSection.new(hull.display_name))
	v.add_child(_line("Integrity", _percent(run.integrity)))
	v.add_child(_bar(run.integrity))
	v.add_child(ConsoleSection.new("Hardpoints"))
	for hp: Dictionary in hull.hardpoints:
		var w := GameDB.get_weapon(String((run.ship["loadout"] as Dictionary).get(hp["id"], "")))
		if w:
			v.add_child(_line(w.display_name, hull.hardpoint_label(String(hp["id"])), InfoText.weapon(w)))
	v.add_child(ConsoleSection.new("Modules"))
	for group: String in ModuleDef.SLOTS:
		for id: String in (run.ship["modules"] as Dictionary).get(group, []):
			var m := GameDB.get_module(id)
			if m:
				v.add_child(_line(m.display_name, String(RewardView.GROUP_NAMES.get(group, group)), Tooltips.compose(m.description, Array(m.pros), [], Array(m.cons))))
	var gear: Array = run.ship["abilities"]
	v.add_child(ConsoleSection.new("Gear", "%d / %d" % [gear.size(), hull.gear_slots]))
	for id: String in gear:
		v.add_child(_line(String(Ability.DEFS[id]["name"]), "", RewardView.gear_tooltip(id)))
	for i in hull.gear_slots - gear.size():
		v.add_child(_line("Empty", "", "", true))


func _fill_factions(v: VBoxContainer) -> void:
	if run.credits.is_empty() and run.standing.is_empty():
		v.add_child(ConsoleSection.new("Factions"))
		v.add_child(_line("No faction met", "", "", true))
		return
	var ids: Array = run.standing.keys()
	for id: String in run.credits:
		if not ids.has(id):
			ids.append(id)
	for id: String in ids:
		v.add_child(ConsoleSection.new(id))
		v.add_child(_line("Beam credits", UiStyle.fmt_int(float(run.credits.get(id, 0)))))
		v.add_child(_line("Standing", UiStyle.fmt_int(float(run.standing.get(id, 0)))))


static func _percent(share: float) -> String:
	return "%d%%" % roundi(share * 100.0)


func _line(text: String, value: String, tooltip := "", faint := false) -> Control:
	var h := HBoxContainer.new()
	var l := UiStyle.body_label(text, 13, UiStyle.TEXT_FAINT if faint else UiStyle.TEXT)
	h.add_child(l)
	if value != "":
		var r := UiStyle.caps_label(value, 10, UiStyle.TEXT_MUTED)
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(r)
	if tooltip != "":
		Tooltips.attach(l, tooltip)
	return h


func _bar(share: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 8)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void: UiStyle.draw_bar(c, Rect2(Vector2.ZERO, c.size), share, UiStyle.health_color(share)))
	return c


# ------------------------------------------------------------------ over the ship

func _draw_overlay() -> void:
	var c := _overlay
	c.draw_rect(Rect2(size.x * 0.5 - 100.0, 24.0, 200.0, 52.0), Color(0.01, 0.016, 0.02, 0.85), true)
	UiStyle.draw_title(c, Vector2(0, 46), "Flagship", UiStyle.TEXT_STRONG, HORIZONTAL_ALIGNMENT_CENTER, size.x, 20)
	UiStyle.draw_label(c, Vector2(0, 66), PART_NAMES[part], UiStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER, size.x, 11)
	for id: String in FlagshipModel.PARTS if part == "" and _moved >= 1.0 else {}:
		var on := id == _hot
		var at := _part_at(id).round()
		var col := UiStyle.ACCENT_TEXT if on else Color(UiStyle.TEXT_STRONG, 0.55)
		c.draw_rect(Rect2(at - Vector2(3, 3), Vector2(6, 6)), col, on, -1.0 if on else 1.0)
		if on:
			var name: String = PART_NAMES[id]
			var w := UiStyle.text_width(name, 13) + 14.0
			var elbow := at + Vector2(34, -34)
			c.draw_line(at + Vector2(4, -4), elbow, col, 1.0, true)
			c.draw_line(elbow, elbow + Vector2(w, 0), col, 1.0)
			c.draw_rect(Rect2(elbow + Vector2(0, -22), Vector2(w, 22)), Color(0.01, 0.016, 0.02, 0.6), true)
			UiStyle.draw_text(c, elbow + Vector2(7, -7), name, col, 13)
	_draw_status(c)


## The ship's state, top right: a rule under each line and the Integrity bar at the foot.
func _draw_status(c: Control) -> void:
	var x := size.x - MARGIN - STATUS_WIDTH
	var y := TOP + 16.0
	c.draw_rect(Rect2(x - 12.0, TOP - 12.0, STATUS_WIDTH + 24.0, STATUS_HIGH), Color(0.01, 0.016, 0.02, 0.85), true)
	var hours := int(run.hours)
	var rows: Array = [["Location", "%s, %s" % [SolarMap.region(run.region)["name"], String(run.here()["name"]).to_lower() if run.place == "" else String(run.here()["name"])]],
		["Date", "Day %d  %02d:00" % [hours / 24 + 1, hours % 24]],
		["Ships in the hangar", "1"],
		["Integrity", _percent(run.flagship_integrity)]]
	for r: Array in rows:
		UiStyle.draw_label(c, Vector2(x, y), r[0])
		UiStyle.draw_text(c, Vector2(x, y), r[1], UiStyle.TEXT_STRONG, 13, HORIZONTAL_ALIGNMENT_RIGHT, STATUS_WIDTH)
		UiStyle.draw_rule(c, Vector2(x, y + 8.0), STATUS_WIDTH)
		y += 28.0
	UiStyle.draw_bar(c, Rect2(x, y - 19.0, STATUS_WIDTH, 4.0), run.flagship_integrity, UiStyle.health_color(run.flagship_integrity))
