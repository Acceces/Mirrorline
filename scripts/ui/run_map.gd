class_name RunMap
extends Control
## The run's chart (docs/run.md): the ship's state on the left, the chart of duels on the right,
## fought left to right. Reachable nodes are buttons; a fight node shows the opponent's
## personality and skill, a repair dock restores Integrity. Field Console style (docs/ui_style.md).

signal node_chosen(c: int, i: int)
signal back_requested

const SHIP_WIDTH := 330.0
const MARGIN := 16.0
const NODE_SIZE := Vector2(170, 58)
const GROUP_NAMES := {"engine": "Engine", "core": "Core", "damage_control": "Damage control", "charge_rack": "Charge rack"}

var run: RunState
var _chart: Control
var _buttons: Array = []  # [Button, c, i]
var _intro := 0.0


func _ready() -> void:
	theme = UiStyle.theme()
	size = get_viewport_rect().size
	get_viewport().size_changed.connect(func() -> void: size = get_viewport_rect().size)
	var bg := ColorRect.new()
	bg.color = UiStyle.BACKGROUND
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var ship_panel := ConsolePanel.new("Ship", "INTEGRITY %d%%" % roundi(run.integrity * 100.0), UiStyle.health_color(run.integrity))
	ship_panel.anchor_bottom = 1.0
	ship_panel.offset_left = MARGIN
	ship_panel.offset_top = MARGIN
	ship_panel.offset_right = MARGIN + SHIP_WIDTH
	ship_panel.offset_bottom = -MARGIN
	add_child(ship_panel)
	ship_panel.add_child(_ship_list())

	var chart_panel := ConsolePanel.new("Run", "FIGHTS WON %d" % run.fights_won)
	chart_panel.anchor_right = 1.0
	chart_panel.anchor_bottom = 1.0
	chart_panel.offset_left = MARGIN * 2.0 + SHIP_WIDTH
	chart_panel.offset_top = MARGIN
	chart_panel.offset_right = -MARGIN
	chart_panel.offset_bottom = -MARGIN
	add_child(chart_panel)
	_chart = Control.new()
	_chart.draw.connect(_draw_chart)
	_chart.resized.connect(_layout)
	chart_panel.add_child(_chart)
	_build_nodes()
	_layout.call_deferred()


func _process(delta: float) -> void:
	if _intro < 1.0:
		_intro = minf(_intro + delta / 0.35, 1.0)
		for k in _buttons.size():
			var b: Button = _buttons[k][0]
			var t := clampf(_intro * 1.6 - float(_buttons[k][1]) * 0.12, 0.0, 1.0)
			b.modulate.a = UiStyle.ease_out(t)
		_chart.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back_requested.emit()


## Modules, gear and weapons, one line each.
func _ship_list() -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(0, 10)
	bar.draw.connect(func() -> void: UiStyle.draw_bar(bar, Rect2(Vector2.ZERO, bar.size), run.integrity, UiStyle.health_color(run.integrity)))
	v.add_child(bar)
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
				v.add_child(_line(m.display_name, GROUP_NAMES.get(group, group), Tooltips.compose(m.description, Array(m.pros), [], Array(m.cons))))
	var gear: Array = run.ship["abilities"]
	var sec := ConsoleSection.new("Gear", "%d / %d" % [gear.size(), hull.gear_slots])
	v.add_child(sec)
	for id: String in gear:
		v.add_child(_line(String(Ability.DEFS[id]["name"]), "", RewardView.gear_tooltip(id)))
	for k in hull.gear_slots - gear.size():
		v.add_child(_line("Empty", "", "", true))
	return v


func _line(text: String, caption: String, tooltip: String, faint := false) -> Control:
	var h := HBoxContainer.new()
	var l := UiStyle.body_label(text, 13, UiStyle.TEXT_FAINT if faint else UiStyle.TEXT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	if caption != "":
		h.add_child(UiStyle.caps_label(caption, 9, UiStyle.TEXT_MUTED))
	if tooltip != "":
		Tooltips.attach(l, tooltip)
	return h


func _build_nodes() -> void:
	var reach := run.reachable()
	for c in run.columns.size():
		for i in (run.columns[c] as Array).size():
			var n := run.node(c, i)
			var open := reach.has([c, i])
			var b := Button.new()
			b.custom_minimum_size = NODE_SIZE
			b.size = NODE_SIZE
			b.disabled = not open
			b.focus_mode = Control.FOCUS_ALL if open else Control.FOCUS_NONE
			b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if open else Control.CURSOR_ARROW
			b.modulate.a = 0.0
			b.draw.connect(_draw_node.bind(b, c, i))
			for sig: Signal in [b.mouse_entered, b.mouse_exited, b.focus_entered, b.focus_exited]:
				sig.connect(b.queue_redraw)
			if open:
				b.pressed.connect(func() -> void: node_chosen.emit(c, i))
			Tooltips.attach(b, _node_tooltip(n, c))
			_chart.add_child(b)
			_buttons.append([b, c, i])
	for e: Array in _buttons:
		if reach.has([e[1], e[2]]):
			(e[0] as Button).ready.connect((e[0] as Button).grab_focus)
			break


func _node_tooltip(n: Dictionary, c: int) -> String:
	if String(n["type"]) == "repair":
		return Tooltips.compose("Repair dock.", ["Integrity back to 100%"], [], [])
	var p := GameDB.get_personality(String(n["personality"]))
	# (The skill level's description line was removed, 2026-12-23, user; the node shows the skill.)
	var notes: Array = []
	if run.is_boss(c):
		notes.append("The last fight of the run")
	return Tooltips.compose(p.description if p else "", [], notes, [])


func _node_pos(c: int, i: int) -> Vector2:
	var s := _chart.size
	var ncol := run.columns.size()
	var x := lerpf(40.0, s.x - 40.0 - NODE_SIZE.x, float(c) / float(maxi(ncol - 1, 1)))
	var n: int = (run.columns[c] as Array).size()
	var gap := 40.0
	var total := n * NODE_SIZE.y + (n - 1) * gap
	var y := s.y * 0.5 - total * 0.5 + i * (NODE_SIZE.y + gap)
	return Vector2(x, y)


func _layout() -> void:
	for e: Array in _buttons:
		(e[0] as Button).position = _node_pos(e[1], e[2])
	_chart.queue_redraw()


func _draw_chart() -> void:
	# Links (hairlines); the route travelled and the links out of the current node stand out.
	var here := [run.col, run.row]
	for c in run.columns.size() - 1:
		for i in (run.columns[c] as Array).size():
			var a := _node_pos(c, i) + Vector2(NODE_SIZE.x, NODE_SIZE.y * 0.5)
			for j: int in run.node(c, i)["links"]:
				var b := _node_pos(c + 1, j) + Vector2(0, NODE_SIZE.y * 0.5)
				var col := UiStyle.RULE
				var w := 1.0
				if run.path.has([c, i]) and run.path.has([c + 1, j]):
					col = UiStyle.GOOD
					w = 2.0
				elif [c, i] == here:
					col = Color(UiStyle.FRIENDLY, 0.8)
				_chart.draw_line(a, a.lerp(b, _intro), col, w)
	# Start marker into the first column.
	if run.col < 0:
		for i in (run.columns[0] as Array).size():
			var b := _node_pos(0, i) + Vector2(0, NODE_SIZE.y * 0.5)
			_chart.draw_line(Vector2(8, _chart.size.y * 0.5), Vector2(8, _chart.size.y * 0.5).lerp(b, _intro), Color(UiStyle.FRIENDLY, 0.8), 1.0)
	# Column headers just above the tallest column: the skill level, BOSS for the last.
	var top := _node_pos(0, 0).y - 18.0
	for c in run.columns.size():
		var x := _node_pos(c, 0).x
		var label := "Boss" if run.is_boss(c) else String(GameDB.get_skill(RunState.SKILLS[c]).display_name)
		UiStyle.draw_label(_chart, Vector2(x, top), label.to_upper(), UiStyle.ACCENT_TEXT if run.is_boss(c) else UiStyle.TEXT_MUTED, HORIZONTAL_ALIGNMENT_LEFT, NODE_SIZE.x, 10)
	UiStyle.draw_label(_chart, Vector2(0, _chart.size.y - 4.0), "%s  |  ABANDON RUN" % Controls.action_text("pause").to_upper(), UiStyle.TEXT_FAINT, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)


func _draw_node(b: Button, c: int, i: int) -> void:
	var n := run.node(c, i)
	var open := not b.disabled
	var hot := open and (b.is_hovered() or b.has_focus())
	var visited := run.path.has([c, i])
	var here := [c, i] == [run.col, run.row]
	var stripe := UiStyle.FRAME
	if hot:
		stripe = UiStyle.ACCENT
	elif open:
		stripe = UiStyle.FRIENDLY
	elif visited:
		stripe = UiStyle.GOOD
	b.draw_rect(Rect2(0, 0, 3, b.size.y), stripe, true)
	var fight := String(n["type"]) == "fight"
	var title := "Repair dock"
	var caption := "Integrity to 100%"
	if fight:
		var p := GameDB.get_personality(String(n["personality"]))
		title = p.display_name if p else String(n["personality"])
		caption = String(GameDB.get_skill(String(n["skill"])).display_name)
	var tcol := UiStyle.TEXT_STRONG if (open or here) else (UiStyle.TEXT_MUTED if visited else UiStyle.TEXT_FAINT)
	UiStyle.draw_title(b, Vector2(14, 24), title.to_upper(), UiStyle.ACCENT_TEXT if hot else tcol, HORIZONTAL_ALIGNMENT_LEFT, b.size.x - 20.0, 14)
	UiStyle.draw_text(b, Vector2(14, 44), caption, UiStyle.TEXT_MUTED if (open or here) else UiStyle.TEXT_FAINT, 12)
	if here:
		UiStyle.draw_label(b, Vector2(0, 44), "HERE", UiStyle.GOOD, HORIZONTAL_ALIGNMENT_RIGHT, b.size.x - 10.0, 9)
	elif visited:
		UiStyle.draw_label(b, Vector2(0, 44), "DONE", UiStyle.TEXT_MUTED, HORIZONTAL_ALIGNMENT_RIGHT, b.size.x - 10.0, 9)
