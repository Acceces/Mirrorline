class_name SkirmishMenu
extends Control
## Temporary combat test bench (until the map layer exists): pick the loadout for each
## hardpoint, PD modes, and the enemy group, then launch a battle. Layout (re-designed
## 2026-12-06): the ship viewer is the centrepiece stage; specification + hardpoints on the
## left, opposition + launch on the right (the weapon-groups strip under the stage was removed
## 2026-12-07 with fire groups).
## Field Console style (docs/ui_style.md). See docs/skirmish.md.

signal launch_requested(config: Dictionary)
## MAIN MENU button or Esc: back to the title screen, keeping this configuration.
signal back_requested(config: Dictionary)

const SHIP_WIDTH := 400.0
const OPPOSITION_WIDTH := 380.0
const MARGIN := 16.0
const MOUNT_INFO := {
	"spinal": "Spinal mount. Fires along the nose only.",
	"turret": "Turret mount. Covers a wide arc around its axis.",
	"launcher": "Launch cells for missiles.",
}

var config: Dictionary = {}
var _hull: HullDef
var _weapon_opts: Dictionary = {}  # hardpoint id -> OptionButton
var _weapon_ids: Dictionary = {}   # hardpoint id -> Array of weapon ids, index = option index
var _pd_buttons: Dictionary = {}   # hardpoint id -> Button (toggle)
## The duel opponent (2026-12-17, user; docs/ai.md "Skill and personality"): a skill level and a
## personality, each an id or "random".
var _skill := "veteran"
var _personality := "random"
var _skill_cards: Dictionary = {}  # skill id / "random" -> [ConsoleCard, tag Label]
var _pers_cards: Dictionary = {}   # personality id / "random" -> [ConsoleCard, tag Label]
## Where the duel is fought (2026-12-26, user; docs/sky.md): "" empty space, "random", or one of SolarMap.locations.
var _location_opt: OptionButton
var _location_ids: Array = []
var _hardpoint_section: ConsoleSection
var _launch: Button
var _viewer: ShipViewer
var _picker: PopupMenu
var _picker_hid := ""
var _cards: Dictionary = {}        # hardpoint id -> ConsoleCard
var _hp_sizes: Dictionary = {}     # hardpoint id -> WeaponDef.Size index
## Module slots (docs/modules.md): group -> [OptionButton per slot]; group -> option ids.
var _module_opts: Dictionary = {}
## Armour thickness step -2..2 (2026-12-18, docs/modules.md) and its slider row.
var _armour_step := 0
var _thick_ctrl: Control
var _thick_label: Label
const THICK_PAD := 8.0
var _module_ids: Dictionary = {}
## Profile values that modules change: caption -> value Label.
var _profile_vals: Dictionary = {}
## Profile caption -> [description, notes] of its tooltip; _update_profile adds the module causes.
var _profile_tips: Dictionary = {}
## Profile caption -> [HullDef field, unit] (the unit is shown on each module's change).
## Accelerations show in G (2026-12-20, user: g over m/s²; capital G on screen, 2026-12-22, user;
## `UiStyle.fmt_g`), turning in degrees.
const PROFILE_STATS := {"Integrity": ["max_integrity", " Integrity"], "Main drive": ["main_accel", " G"],
	"RCS": ["rcs_accel", " G"], "Turn accel": ["turn_accel", "°/s²"], "Turn rate": ["max_turn_rate", "°/s"]}
## Gear slots (docs/abilities.md), in key order: the picker and its option ids (every gear).
var _ability_opts: Array[OptionButton] = []
var _ability_ids: Array = []
## Gear key buttons (index = key slot) and the key slot waiting for a new binding (-1 = none).
var _key_buttons: Array[Button] = []
## The GEAR heading over the gear slots (2026-12-22).
var _gear_section: ConsoleSection
var _capturing := -1


## Blank slate: nothing fitted, a Veteran of random personality (the starting menu state).
## Since 2026-12-23 (user) the hull's default weapons are fitted (railgun, two autocannons,
## missiles; the mounts started empty before).
static func default_config() -> Dictionary:
	var hull := GameDB.get_hull("harrow")
	return {"hull": "harrow", "loadout": hull.default_loadout.duplicate(), "pd_modes": default_pd(hull, hull.default_loadout),
		"opponents": [{"skill": "veteran", "personality": "random"}], "abilities": []}


## The hull's default loadout in a duel against an Ace of random personality, for --autostart tests.
static func test_config() -> Dictionary:
	var hull := GameDB.get_hull("harrow")
	return {"hull": "harrow", "loadout": hull.default_loadout.duplicate(), "pd_modes": default_pd(hull, hull.default_loadout),
		"opponents": [{"skill": "ace", "personality": "random"}], "abilities": []}


static func default_pd(hull: HullDef, loadout: Dictionary) -> Dictionary:
	var pd := {}
	for hp: Dictionary in hull.hardpoints:
		var w := GameDB.get_weapon(String(loadout.get(hp["id"], "")))
		if w and w.pd_capable:
			pd[hp["id"]] = bool(hull.default_pd_modes.get(hp["id"], w.pd_default))
	return pd


func _ready() -> void:
	Controls.bindings_changed.connect(_refresh_keys)
	theme = UiStyle.theme()
	# Parent is a plain Node, so anchors have nothing to stretch against: size to the viewport.
	size = get_viewport_rect().size
	get_viewport().size_changed.connect(func() -> void: size = get_viewport_rect().size)
	_hull = GameDB.get_hull(String(config.get("hull", "harrow")))
	var opps: Array = config.get("opponents", [])
	if not opps.is_empty():
		_skill = String((opps[0] as Dictionary).get("skill", "random"))
		_personality = String((opps[0] as Dictionary).get("personality", "random"))

	var bg := ColorRect.new()
	bg.color = UiStyle.BACKGROUND
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	# No top ribbon (removed 2026-12-08, user); Esc still goes back to the main menu.
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, int(MARGIN))
	add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UiStyle.GAP))
	margin.add_child(row)
	var left := _build_ship_panel()
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation", int(UiStyle.GAP))
	row.add_child(middle)
	middle.add_child(_build_stage())
	var right := _build_opposition_panel()
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(right)
	_refresh_all()


# ------------------------------------------------------------------ ship panel

func _build_ship_panel() -> ConsolePanel:
	var panel := ConsolePanel.new("Specification", "", UiStyle.FRIENDLY.lerp(UiStyle.TEXT, 0.4))
	panel.custom_minimum_size = Vector2(SHIP_WIDTH, 0)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)

	var desc := UiStyle.body_label(_hull.description, 12, UiStyle.TEXT_MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(desc)

	vb.add_child(ConsoleSection.new("Profile"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(grid)
	var h := _hull
	_profile_tips = {"Integrity": ["Hull strength.", []], "Main drive": ["Main thrust.", []],
		"RCS": ["Translation thrusters in any direction.", []],
		"Turn accel": ["How fast the hull starts and stops a turn.", []], "Turn rate": ["Fastest rotation of the hull.", []]}
	for cap: String in PROFILE_STATS:
		_field(grid, cap, "", "")

	# Modules (docs/modules.md): one picker per fixed slot; the profile above follows them.
	var mod_section := ConsoleSection.new("Modules")
	vb.add_child(mod_section)
	# Each section's rows sit in a group with a hairline down its left in the section's card colour
	# (gear 2026-12-22; modules and hardpoints 2026-12-23, user).
	var mod_vb := _group_box(vb, UiStyle.GOOD)
	var fitted_mods: Dictionary = config.get("modules", {})
	for group: String in ModuleDef.SLOTS:
		var ids: Array = fitted_mods.get(group, ModuleDef.DEFAULTS.get(group, []))
		for i in int(ModuleDef.SLOTS[group]):
			mod_vb.add_child(_module_row(group, i, String(ids[i]) if i < ids.size() else ""))
		if group == "engine":
			# Armour: the thickness setting only since armour types were removed (2026-12-19).
			_armour_step = clampi(int(config.get("armour_thickness", 0)), -2, 2)
			mod_vb.add_child(_thickness_row())
	_update_profile()

	_hardpoint_section = ConsoleSection.new("Hardpoints")
	vb.add_child(_hardpoint_section)
	var loadout: Dictionary = config.get("loadout", {})
	var pd_modes: Dictionary = config.get("pd_modes", {})
	var hp_vb := _group_box(vb, UiStyle.FRIENDLY)
	for hp: Dictionary in h.hardpoints:
		hp_vb.add_child(_hardpoint_row(hp, String(loadout.get(hp["id"], "")), bool(pd_modes.get(hp["id"], false))))

	# Gear slots (2026-12-09; open slots since 2026-12-23, user: categories merged into one GEAR
	# list, each gear once). Under the GEAR heading, in a group marked by an orange hairline down
	# its left (2026-12-22, user: make it clear orange = gear).
	_gear_section = ConsoleSection.new("Gear")
	Tooltips.attach(_gear_section, Tooltips.compose("Activated with the number keys. All gear draws from one pool of charges.", [], ["%d charges, one back every %s s" % [Ability.POOL_MAX, InfoText._num(Ability.POOL_RECHARGE)], "Any gear in any slot, each gear once"]))
	vb.add_child(_gear_section)
	var gear_vb := _group_box(vb, UiStyle.ACCENT)
	var fitted := Ability.gear_ids(h, config.get("abilities", []))
	var n := mini(h.gear_slots, Ability.KEYS)
	# Fill empty slots with unused gear in DEFS order (a config with fewer gear than slots).
	for aid in Ability.all_ids():
		if fitted.size() >= n:
			break
		if not fitted.has(aid):
			fitted.append(aid)
	for i in n:
		gear_vb.add_child(_ability_row(i, fitted[i] if i < fitted.size() else ""))
	_refresh_keys()
	return panel


## A group of rows under a section heading: indented, with a hairline down its left in `col`
## (the section's card colour). Returns the box to add the rows to.
func _group_box(parent: VBoxContainer, col: Color) -> VBoxContainer:
	var box := MarginContainer.new()
	box.add_theme_constant_override("margin_left", 10)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", parent.get_theme_constant("separation"))
	box.add_child(inner)
	box.draw.connect(func() -> void:
		box.draw_line(Vector2(2.5, 2.0), Vector2(2.5, box.size.y - 2.0), Color(col, 0.7), 1.0))
	parent.add_child(box)
	return inner


## One module slot: the group's name and a picker of its modules. docs/modules.md.
func _module_row(group: String, slot: int, module_id: String) -> ConsoleCard:
	# Module cards are green (2026-12-15, user).
	var card := ConsoleCard.new(UiStyle.GOOD)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	var key := UiStyle.caps_label(group.replace("_", " ") + ("  %d" % (slot + 1) if int(ModuleDef.SLOTS[group]) > 1 else ""), 11, UiStyle.TEXT_STRONG, false)
	key.custom_minimum_size = Vector2(124, 0)  # fits "DAMAGE CONTROL"
	key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(key)
	var opt := OptionButton.new()
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt.fit_to_longest_item = false
	UiStyle.style_dropdown(opt)
	var ids: Array = []
	for m: ModuleDef in GameDB.modules_in_group(group):
		ids.append(m.id)
		opt.add_item(m.display_name)
	_module_ids[group] = ids
	# Unknown id (a removed module in saved settings): the group's default.
	var pick := ids.find(module_id)
	if pick < 0:
		var defaults: Array = ModuleDef.DEFAULTS.get(group, [])
		pick = maxi(ids.find(String(defaults[slot])) if slot < defaults.size() else 0, 0)
	opt.select(pick)
	opt.item_selected.connect(func(_i: int) -> void:
		_update_profile()
		_refresh_all())
	row.add_child(opt)
	if not _module_opts.has(group):
		_module_opts[group] = []
	(_module_opts[group] as Array).append(opt)
	return card


## Armour thickness (2026-12-18): a 5-step slider (under the armour picker until armour types were
## removed, 2026-12-19; now the ARMOUR row under the engine), drawn in the console
## style (hairline track, tick per step, a square marker); click or drag snaps to a step.
func _thickness_row() -> ConsoleCard:
	var card := ConsoleCard.new(UiStyle.GOOD)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	var key := UiStyle.caps_label("armour", 11, UiStyle.TEXT_STRONG, false)
	key.custom_minimum_size = Vector2(124, 0)
	key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(key)
	_thick_ctrl = Control.new()
	_thick_ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_thick_ctrl.custom_minimum_size = Vector2(0, 28)
	_thick_ctrl.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_thick_ctrl.draw.connect(_draw_thickness)
	_thick_ctrl.gui_input.connect(_on_thickness_input)
	row.add_child(_thick_ctrl)
	_thick_label = UiStyle.body_label("", 14, UiStyle.TEXT)
	_thick_label.custom_minimum_size = Vector2(84, 0)
	_thick_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_thick_label)
	return card


func _thick_x(i: int) -> float:
	return THICK_PAD + (_thick_ctrl.size.x - THICK_PAD * 2.0) * float(i) / 4.0


func _draw_thickness() -> void:
	var c := _thick_ctrl
	var y := roundf(c.size.y * 0.5) + 0.5
	c.draw_line(Vector2(THICK_PAD, y), Vector2(c.size.x - THICK_PAD, y), UiStyle.TEXT_FAINT, 1.0)
	for i in 5:
		var x := roundf(_thick_x(i)) + 0.5
		c.draw_line(Vector2(x, y - (5.0 if i == 2 else 3.0)), Vector2(x, y + (5.0 if i == 2 else 3.0)), UiStyle.TEXT_MUTED, 1.0)
	var cur := ModuleDef.thickness_index(_armour_step)
	c.draw_line(Vector2(_thick_x(2), y), Vector2(_thick_x(cur), y), UiStyle.GOOD, 2.0)
	var tx := roundf(_thick_x(cur))
	c.draw_rect(Rect2(tx - 5.0, y - 5.5, 10.0, 10.0), UiStyle.GOOD)


func _on_thickness_input(ev: InputEvent) -> void:
	var press := ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	var drag := ev is InputEventMouseMotion and ((ev as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT) != 0
	if not (press or drag):
		return
	var x: float = (ev as InputEventMouse).position.x
	var i := clampi(roundi((x - THICK_PAD) / maxf(_thick_ctrl.size.x - THICK_PAD * 2.0, 1.0) * 4.0), 0, 4)
	if i - 2 != _armour_step:
		_armour_step = i - 2
		_update_profile()
		_refresh_all()


func _current_modules() -> Dictionary:
	var out := {}
	for group: String in _module_opts:
		var ids: Array = []
		for opt: OptionButton in _module_opts[group]:
			ids.append(String(_module_ids[group][opt.selected]))
		out[group] = ids
	return out


## The profile values with the chosen modules applied, and each picker's tooltip.
func _update_profile() -> void:
	var h: HullDef = _hull.duplicate()
	# Each module's change per stat (field -> [[module name, delta]]), for the stat tooltips.
	var causes := {}
	var fitted: Array[ModuleDef] = []
	for group: String in _module_opts:
		for opt: OptionButton in _module_opts[group]:
			var m := GameDB.get_module(String(_module_ids[group][opt.selected]))
			if m != null:
				fitted.append(m)
				Tooltips.attach(opt, Tooltips.compose(m.description, Array(m.pros), [], Array(m.cons)))
	# Same order as Ship: every override, then every multiplier, then the armour thickness.
	for pass_i in 2:
		for m in fitted:
			var d: Dictionary = m.hull_overrides if pass_i == 0 else m.hull_multipliers
			for k: Variant in d:
				var f := String(k)
				var before: Variant = h.get(f)
				h.set(f, d[k] if pass_i == 0 else float(before) * float(d[k]))
				if before is float or before is int:
					var delta := float(h.get(f)) - float(before)
					if absf(delta) >= 0.5:
						if not causes.has(f):
							causes[f] = []
						(causes[f] as Array).append([m.display_name, delta])
	var tm := ModuleDef.thickness_multipliers(_armour_step)
	var tname: String = ModuleDef.THICKNESS_NAMES[ModuleDef.thickness_index(_armour_step)]
	for k: Variant in tm:
		var f := String(k)
		var before := float(h.get(f))
		h.set(f, before * float(tm[k]))
		var delta := float(h.get(f)) - before
		if absf(delta) >= 0.5:
			if not causes.has(f):
				causes[f] = []
			(causes[f] as Array).append(["%s armour" % tname, delta])
	if _thick_ctrl:
		_thick_label.text = tname
		_thick_ctrl.queue_redraw()
		var lines := [[], []]
		# Multipliers, not percentages (2026-12-20, user).
		var integ := float(tm["max_integrity"])
		if integ != 1.0:
			var iside: Array = lines[0] if integ > 1.0 else lines[1]
			iside.insert(0, "%s Integrity" % UiStyle.fmt_x(integ))
		var a := float(tm["main_accel"])
		var tr := float(tm["max_turn_rate"])
		if a != 1.0:
			var side: Array = lines[0] if a > 1.0 else lines[1]
			side.append("%s thrust and turn acceleration" % UiStyle.fmt_x(a))
			side.append("%s turn rate" % UiStyle.fmt_x(tr))
		Tooltips.attach(_thick_ctrl, Tooltips.compose("How thick the armour is.", lines[0], [], lines[1]))
	var drive := "%s G" % UiStyle.fmt_g(h.main_accel)
	var drive_notes: Array = []
	for group: String in _module_opts:
		for opt: OptionButton in _module_opts[group]:
			var em := GameDB.get_module(String(_module_ids[group][opt.selected]))
			# Engine rules (2026-12-22): Torch's spool range, Cold-gas's RCS-only drive.
			if em != null and em.spool_time > 0.0:
				drive = "%s-%s G" % [UiStyle.fmt_g(h.main_accel * em.spool_min), UiStyle.fmt_g(h.main_accel * em.spool_max)]
				drive_notes.append("Builds over %s s of burning" % InfoText._num(em.spool_time))
			if em != null and em.rcs_only:
				drive = "RCS only"
				drive_notes.append("Forward thrust %s G, the same as RCS" % UiStyle.fmt_g(h.main_accel))
			if em != null and em.pulse_interval > 0.0:
				# Pulse drive (Orion): a dash of main_accel x interval every interval. In g like every
				# drive (its average, 2026-12-22, user: it read "800 m/s dash / 1 s"); the dash is a note.
				drive = "%s G pulsed" % UiStyle.fmt_g(h.main_accel)
				drive_notes.append("%s m/s dash every %s s" % [UiStyle.fmt_int(h.main_accel * em.pulse_interval), InfoText._num(em.pulse_interval)])
	var vals := {"Integrity": UiStyle.fmt_int(h.max_integrity), "Main drive": drive, "RCS": "%s G" % UiStyle.fmt_g(h.rcs_accel),
		"Turn accel": "%s°/s²" % UiStyle.fmt_int(h.turn_accel), "Turn rate": "%s°/s" % UiStyle.fmt_int(h.max_turn_rate)}
	for cap: String in vals:
		if _profile_vals.has(cap):
			(_profile_vals[cap] as Label).text = vals[cap]
			# Tooltip: the stat's description, then what each fitted module changes
			# (gains green, losses red; user, 2026-12-15).
			var st: Array = PROFILE_STATS[cap]
			var up: Array = []
			var down: Array = []
			for c: Array in causes.get(st[0], []):
				var amount := UiStyle.fmt_g(absf(float(c[1]))) if st[1] == " G" else UiStyle.fmt_int(absf(float(c[1])))
				var line := "%s%s%s from %s" % ["+" if float(c[1]) > 0.0 else "-", amount, st[1], c[0]]
				(up if float(c[1]) > 0.0 else down).append(line)
			var notes: Array = (["Unmodified"] if up.is_empty() and down.is_empty() else []) + Array(_profile_tips[cap][1]) + (drive_notes if cap == "Main drive" else [])
			Tooltips.attach(_profile_vals[cap], Tooltips.compose(_profile_tips[cap][0], up, notes, down))


## One gear slot: its key and a picker of every gear (one already in another slot is greyed out,
## _refresh_all). docs/abilities.md.
func _ability_row(key_i: int, ability_id: String) -> ConsoleCard:
	var card := ConsoleCard.new(UiStyle.ACCENT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	# Key button (2026-12-09, user): click, then press the new key; Esc cancels; right-click resets.
	var kb := Button.new()
	kb.custom_minimum_size = Vector2(56, 0)
	kb.focus_mode = Control.FOCUS_NONE
	kb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	kb.pressed.connect(func() -> void: _start_capture(key_i))
	kb.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
			_capturing = -1
			Controls.reset("ability_%d" % (key_i + 1)))
	Tooltips.attach(kb, Tooltips.compose("The key that fires this slot.", [], ["Click, then press a key or mouse button (Esc cancels)", "Right-click resets to the default", "Slots may share a key and fire together"]))
	row.add_child(kb)
	_key_buttons.append(kb)
	var key := UiStyle.caps_label("GEAR  %d" % (key_i + 1), 11, UiStyle.TEXT_STRONG, false)
	key.custom_minimum_size = Vector2(130, 0)
	key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Tooltips.attach(key, _slot_tooltip())
	row.add_child(key)
	var opt := OptionButton.new()
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt.fit_to_longest_item = false
	UiStyle.style_dropdown(opt)
	var ids := Ability.all_ids()
	for aid in ids:
		opt.add_item(String(Ability.DEFS[aid]["name"]))
	opt.select(maxi(ids.find(ability_id), 0))
	opt.item_selected.connect(func(_i: int) -> void: _refresh_all())
	row.add_child(opt)
	_ability_opts.append(opt)
	_ability_ids.append(ids)
	return card


func _start_capture(key_i: int) -> void:
	_capturing = key_i
	_refresh_keys()


## Key texts on the gear key buttons, and the GEAR header ("FILLED 4 / 4"; a rebind refusal
## shows there for 2 s).
func _refresh_keys(note := "") -> void:
	for i in _key_buttons.size():
		var b: Button = _key_buttons[i]
		if i == _capturing:
			b.text = "..."
		else:
			b.text = Controls.action_text("ability_%d" % (i + 1))
	var gear_filled := 0
	for k in _ability_opts.size():
		if _ability_id(k) != "":
			gear_filled += 1
	if _gear_section:
		_gear_section.set_count(note if note != "" else "FILLED %d / %d" % [gear_filled, _ability_opts.size()])


## While a key button waits for input: the next key or mouse button becomes its binding.
func _input(event: InputEvent) -> void:
	if _capturing < 0 or not Controls.capturable(event):
		return
	get_viewport().set_input_as_handled()
	var key_i := _capturing
	_capturing = -1
	if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		_refresh_keys()
		return
	var clash: String = Controls.bind("ability_%d" % (key_i + 1), event)
	if clash != "":
		_refresh_keys(clash.to_upper() + " IN USE")
		get_tree().create_timer(2.0).timeout.connect(func() -> void:
			if is_instance_valid(self):
				_refresh_keys())


func _ability_id(i: int) -> String:
	var ids: Array = _ability_ids[i]
	return String(ids[_ability_opts[i].selected]) if not ids.is_empty() else ""


## The fitted gear ids in slot order (config["abilities"]; a Dictionary by category until 2026-12-23).
func _current_abilities() -> Array:
	var out: Array = []
	for i in _ability_opts.size():
		out.append(_ability_id(i))
	return out


func _field(grid: GridContainer, caption: String, value: String, tooltip: String) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(UiStyle.caps_label(caption))
	var v := UiStyle.body_label(value, 12, UiStyle.TEXT_STRONG)
	if tooltip != "":
		Tooltips.attach(v, tooltip)
	v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_child(v)
	grid.add_child(box)
	_profile_vals[caption] = v


func _hardpoint_row(hp: Dictionary, weapon_id: String, pd_on: bool) -> ConsoleCard:
	var hid: String = hp["id"]
	var card := ConsoleCard.new(UiStyle.FRIENDLY)
	_cards[hid] = card
	card.mouse_entered.connect(func() -> void: if _viewer: _viewer.set_highlight(hid))
	card.mouse_exited.connect(func() -> void: if _viewer and _viewer.hovered == hid: _viewer.set_highlight(""))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)

	var hsize := WeaponDef.hp_size(hp)
	_hp_sizes[hid] = hsize
	var name_label := UiStyle.caps_label(_hull.hardpoint_label(hid), 11, UiStyle.TEXT_STRONG, false)
	name_label.custom_minimum_size = Vector2(96, 0)
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var mount_type := String(hp["type"])
	var takes: Array = []
	for w in GameDB.weapons_for_hardpoint(hp):
		takes.append(w.display_name)
	Tooltips.attach(name_label, Tooltips.compose(MOUNT_INFO.get(mount_type, ""), [], ["Fits " + ", ".join(takes)]))
	row.add_child(name_label)

	var opt := OptionButton.new()
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt.fit_to_longest_item = false
	UiStyle.style_dropdown(opt)
	var ids: Array = [""]
	opt.add_item("Empty slot")
	for w in GameDB.weapons_for_hardpoint(hp):
		opt.add_item(w.display_name)
		ids.append(w.id)
	opt.select(maxi(ids.find(weapon_id), 0))
	opt.item_selected.connect(func(_i: int) -> void: _on_weapon_changed(hid))
	row.add_child(opt)
	_weapon_opts[hid] = opt
	_weapon_ids[hid] = ids

	var pd := Button.new()
	pd.text = "PD"
	pd.toggle_mode = true
	pd.button_pressed = pd_on
	pd.custom_minimum_size = Vector2(48, 0)
	pd.toggled.connect(func(_on: bool) -> void: _refresh_all())
	row.add_child(pd)
	_pd_buttons[hid] = pd
	return card


## Weapon picker for a mount, opened from the 3D viewer. Same choices as the card's dropdown.
func _open_picker(hid: String, at: Vector2) -> void:
	_picker_hid = hid
	_picker.clear()
	var opt: OptionButton = _weapon_opts[hid]
	for i in opt.item_count:
		_picker.add_radio_check_item(opt.get_item_text(i), i)
		_picker.set_item_checked(i, i == opt.selected)
	_picker.reset_size()
	_picker.popup(Rect2i(Vector2i(at), Vector2i.ZERO))


func _on_picker(idx: int) -> void:
	if _picker_hid == "" or not _weapon_opts.has(_picker_hid):
		return
	(_weapon_opts[_picker_hid] as OptionButton).select(idx)
	_on_weapon_changed(_picker_hid)


## Hovering a mount in the viewer lights up its card.
func _highlight_card(hid: String) -> void:
	for k: String in _cards:
		(_cards[k] as ConsoleCard).modulate = Color(1.25, 1.2, 1.15) if k == hid else Color.WHITE


func _current_loadout() -> Dictionary:
	var lo := {}
	for hid: String in _weapon_opts:
		var wid := _selected_weapon(hid)
		if wid != "":
			lo[hid] = wid
	return lo


# ------------------------------------------------------------------ stage

## The centrepiece: the hull in 3D with clickable hardpoint callouts (docs/skirmish.md).
func _build_stage() -> ShipViewer:
	_viewer = ShipViewer.new()
	_viewer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_viewer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_viewer.setup(_hull, config.get("loadout", {}))
	_viewer.pd_modes = config.get("pd_modes", {})
	_viewer.hardpoint_clicked.connect(_open_picker)
	_viewer.hardpoint_hovered.connect(_highlight_card)
	_picker = PopupMenu.new()
	UiStyle.style_popup(_picker)
	_picker.min_size = Vector2i(200, 0)
	_picker.id_pressed.connect(_on_picker)
	add_child(_picker)
	return _viewer


# ------------------------------------------------------------------ opposition panel

func _build_opposition_panel() -> ConsolePanel:
	var panel := ConsolePanel.new("Opponent", "", UiStyle.HOSTILE.lerp(UiStyle.TEXT, 0.4))
	panel.custom_minimum_size = Vector2(OPPOSITION_WIDTH, 0)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	vb.add_child(scroll)
	list.add_child(ConsoleSection.new("Skill"))
	for sk: SkillLevel in GameDB.skills_sorted():
		list.add_child(_choice_card(_skill_cards, sk.id, sk.display_name, _select_skill))
	list.add_child(_choice_card(_skill_cards, "random", "Random", _select_skill))
	list.add_child(ConsoleSection.new("Personality"))
	for pe: Personality in GameDB.personalities_sorted():
		list.add_child(_choice_card(_pers_cards, pe.id, pe.display_name, _select_personality))
	list.add_child(_choice_card(_pers_cards, "random", "Random", _select_personality))
	list.add_child(ConsoleSection.new("Location"))
	list.add_child(_location_row())

	var rule := ConsoleSection.new("")
	rule.custom_minimum_size = Vector2(0, 6)
	vb.add_child(rule)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	vb.add_child(grid)
	var reset := Button.new()
	reset.text = "CLEAR LOADOUT"
	reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset.custom_minimum_size = Vector2(0, 30)
	reset.pressed.connect(_on_reset)
	grid.add_child(reset)
	_launch = Button.new()
	_launch.text = "LAUNCH"
	_launch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_launch.custom_minimum_size = Vector2(0, 30)
	_launch.pressed.connect(_on_launch)
	grid.add_child(_launch)
	return panel



## Where the duel is fought: empty space, anywhere, or a world of the map with its moons indented under it.
func _location_row() -> ConsoleCard:
	var card := ConsoleCard.new(UiStyle.HOSTILE)
	_location_opt = OptionButton.new()
	_location_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_location_opt.fit_to_longest_item = false
	UiStyle.style_dropdown(_location_opt)
	_location_ids = ["", "random"]
	_location_ids.append_array(SolarMap.locations())
	for id: String in _location_ids:
		match id:
			"": _location_opt.add_item("Empty space")
			"random": _location_opt.add_item("Random")
			_: _location_opt.add_item("    " + id.get_slice(".", 1) if id.contains(".") else String(SolarMap.region(id)["name"]))
	_location_opt.select(maxi(_location_ids.find(String(config.get("location", ""))), 0))
	# A moon's indent is only for the list.
	var plain := func(_i: int) -> void: _location_opt.text = _location_opt.text.strip_edges()
	_location_opt.item_selected.connect(plain)
	plain.call(0)
	card.add_child(_location_opt)
	return card


## A gear slot's tooltip (2026-12-18, user; open slots since 2026-12-23): what fits (every gear,
## from Ability.DEFS, so new gear shows up by itself).
static func _slot_tooltip() -> String:
	var names: Array = []
	for aid: String in Ability.all_ids():
		names.append(String(Ability.DEFS[aid]["name"]))
	var fits: String = ", ".join(names.slice(0, names.size() - 1)) + " or " + String(names[-1])
	return Tooltips.compose("Gear activated with this slot's key.", [], [fits, "Each gear fits only once"], [])

## One selectable card in a picker (skill or personality): just its name (descriptions and
## tooltips removed 2026-12-17, user).
func _choice_card(cards: Dictionary, id: String, title: String, on_pick: Callable) -> ConsoleCard:
	var card := ConsoleCard.new(UiStyle.HOSTILE)
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			on_pick.call(id))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 1)
	card.add_child(vb)
	var top := HBoxContainer.new()
	vb.add_child(top)
	var n := UiStyle.body_label(title, 15, UiStyle.TEXT_STRONG)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(n)
	var tag := UiStyle.caps_label("", 10, UiStyle.ACCENT_TEXT)
	top.add_child(tag)
	for c in vb.find_children("*", "Control", true, false):
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cards[id] = [card, tag]
	return card


func _select_skill(id: String) -> void:
	_skill = id
	_refresh_all()


func _select_personality(id: String) -> void:
	_personality = id
	_refresh_all()


func _opponent_name() -> String:
	var sk := GameDB.get_skill(_skill)
	var pe := GameDB.get_personality(_personality)
	return "%s, %s" % [sk.display_name if sk else "random skill", pe.display_name if pe else "random personality"]


# ------------------------------------------------------------------ state

func _selected_weapon(hid: String) -> String:
	var opt: OptionButton = _weapon_opts[hid]
	return String(_weapon_ids[hid][opt.selected])


func _on_weapon_changed(hid: String) -> void:
	var w := GameDB.get_weapon(_selected_weapon(hid))
	(_pd_buttons[hid] as Button).set_pressed_no_signal(w != null and w.pd_capable and w.pd_default)
	_refresh_all()


## Back to the blank slate: every mount empty.
func _on_reset() -> void:
	for hid: String in _weapon_opts:
		(_weapon_opts[hid] as OptionButton).select(0)
		(_pd_buttons[hid] as Button).set_pressed_no_signal(false)
	_refresh_all()


func _refresh_pd(hid: String) -> void:
	var w := GameDB.get_weapon(_selected_weapon(hid))
	var b: Button = _pd_buttons[hid]
	b.disabled = w == null or not w.pd_capable
	if b.disabled:
		b.set_pressed_no_signal(false)
		Tooltips.attach(b, Tooltips.compose("Point-defense mode.", [], [], ["This weapon cannot engage missiles" if w else "No weapon in this mount"]))
	else:
		Tooltips.attach(b, Tooltips.compose("Point-defense mode.", ["Engages incoming missiles first"], ["Fires on targeted ship when no missile is in reach", "Off: fires on the targeted ship when it can, on missiles otherwise"]))


func _refresh_all() -> void:
	var filled := 0
	for hid: String in _weapon_opts:
		var opt: OptionButton = _weapon_opts[hid]
		var w := GameDB.get_weapon(_selected_weapon(hid))
		if w:
			filled += 1
			opt.add_theme_color_override("font_color", UiStyle.TEXT)
			Tooltips.attach(opt, InfoText.weapon(w, int(_hp_sizes.get(hid, -1))))
		else:
			opt.add_theme_color_override("font_color", UiStyle.TEXT_FAINT)
			opt.tooltip_text = ""
		_refresh_pd(hid)
	# Each gear fits only once (2026-12-23, user): a gear in another slot is greyed out here.
	for ai in _ability_opts.size():
		var others: Array = []
		for k in _ability_opts.size():
			if k != ai:
				others.append(_ability_id(k))
		var ids: Array = _ability_ids[ai]
		for item in ids.size():
			_ability_opts[ai].set_item_disabled(item, others.has(String(ids[item])))
	for ai in _ability_opts.size():
		var opt := _ability_opts[ai]
		var aid := _ability_id(ai)
		if aid == "":
			opt.add_theme_color_override("font_color", UiStyle.TEXT_FAINT)
			opt.tooltip_text = ""
		else:
			opt.add_theme_color_override("font_color", UiStyle.TEXT)
			var d: Dictionary = Ability.DEFS[aid]
			# Every gear costs charges from the ship's pool (2026-12-23, user; docs/abilities.md).
			var n := int(d.get("cost", 1))
			var cd_notes: Array = ["Costs %d charge%s" % [n, "" if n == 1 else "s"], Ability.category_label(aid)]
			var pros: Array = Array(d["pros"]).duplicate()
			var cons: Array = Array(d["cons"]).duplicate()
			if aid == "swarm":
				var sw := GameDB.get_weapon("swarm_missile")
				cd_notes.append("%d missiles, damage %s each" % [Ability.SWARM_COUNT, InfoText._num(sw.damage if sw else 0.0)])
			Tooltips.attach(opt, Tooltips.compose(String(d["desc"]), pros, cd_notes, cons))
	_hardpoint_section.set_count("FILLED %d / %d" % [filled, _weapon_opts.size()])
	for pair: Array in [[_skill_cards, _skill], [_pers_cards, _personality]]:
		var cards: Dictionary = pair[0]
		for id: String in cards:
			var on: bool = id == pair[1]
			var card: ConsoleCard = cards[id][0]
			card.stripe = UiStyle.ACCENT if on else UiStyle.HOSTILE
			card.queue_redraw()
			(cards[id][1] as Label).text = "SELECTED" if on else ""
	if _viewer:
		var pd := {}
		for hid: String in _pd_buttons:
			pd[hid] = (_pd_buttons[hid] as Button).button_pressed
		_viewer.pd_modes = pd
		_viewer.set_loadout(_current_loadout())
	var cons: Array = []
	if filled == 0:
		cons.append("No weapons fitted")
	Tooltips.attach(_launch, Tooltips.compose("Start the duel.", [], ["Opponent: %s" % _opponent_name(), "%d of %d mounts filled" % [filled, _weapon_opts.size()]], cons))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		back_requested.emit(_current_config())


func _on_launch() -> void:
	var cfg := _current_config()
	var at := String(cfg["location"])
	if at == "random":
		at = SolarMap.locations().pick_random()
	if at != "":
		# On a day of its own each time, so the planets and the light differ.
		cfg["sky"] = SolarMap.location_sky(at, randi() % 1000000, randf() * 20000.0)
	launch_requested.emit(cfg)


func _current_config() -> Dictionary:
	var loadout := {}
	var pd := {}
	for hid: String in _weapon_opts:
		var wid := _selected_weapon(hid)
		if wid != "":
			loadout[hid] = wid
		var b: Button = _pd_buttons[hid]
		if not b.disabled:
			pd[hid] = b.button_pressed
	return {"hull": config.get("hull", "harrow"), "loadout": loadout, "pd_modes": pd,
		"opponents": [{"skill": _skill, "personality": _personality}], "abilities": _current_abilities(), "modules": _current_modules(),
		"armour_thickness": _armour_step, "location": _location_ids[_location_opt.selected]}
