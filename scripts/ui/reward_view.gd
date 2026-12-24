class_name RewardView
extends Control
## After a won duel in a run (docs/run.md): pick one of RunState.OFFERS rewards (gear for a free
## slot, a module in place of its group's, or a repair) or skip. Equal cards in a row; the full
## text in each card's tooltip. Field Console style (docs/ui_style.md).

signal picked(i: int)

const CARD_SIZE := Vector2(300, 190)
const GAP := 20.0
const GROUP_NAMES := {"engine": "Engine", "core": "Core", "damage_control": "Damage control", "charge_rack": "Charge rack"}

var run: RunState
var _cards: Array[Button] = []
var _t := 0.0


static func gear_tooltip(id: String) -> String:
	var d: Dictionary = Ability.DEFS[id]
	var n := int(d.get("cost", 1))
	return Tooltips.compose(String(d["desc"]), Array(d["pros"]), ["Costs %d charge%s" % [n, "" if n == 1 else "s"]], Array(d["cons"]))


static func offer_title(o: Dictionary) -> String:
	match String(o["kind"]):
		"gear":
			return String(Ability.DEFS[String(o["id"])]["name"])
		"module":
			var m := GameDB.get_module(String(o["id"]))
			return m.display_name if m else String(o["id"])
	return "Repair"


func _offer_kind(o: Dictionary) -> String:
	match String(o["kind"]):
		"gear":
			return "Gear"
		"module":
			var m := GameDB.get_module(String(o["id"]))
			return String(GROUP_NAMES.get(m.group, m.group)) if m else "Module"
	return "Ship"


func _offer_text(o: Dictionary) -> String:
	match String(o["kind"]):
		"gear":
			return String(Ability.DEFS[String(o["id"])]["desc"])
		"module":
			var m := GameDB.get_module(String(o["id"]))
			return m.description if m else ""
	return "Integrity +%d%%, up to 100%%." % roundi(RunState.REPAIR_REWARD * 100.0)


func _offer_tooltip(o: Dictionary) -> String:
	match String(o["kind"]):
		"gear":
			return gear_tooltip(String(o["id"]))
		"module":
			var m := GameDB.get_module(String(o["id"]))
			if m == null:
				return ""
			var now: Array = (run.ship["modules"] as Dictionary).get(m.group, [])
			var cur := GameDB.get_module(String(now[0])) if not now.is_empty() else null
			return Tooltips.compose(m.description, Array(m.pros), ["Replaces %s" % cur.display_name] if cur else [], Array(m.cons))
	return ""


func _ready() -> void:
	theme = UiStyle.theme()
	size = get_viewport_rect().size
	get_viewport().size_changed.connect(func() -> void: size = get_viewport_rect().size)
	var bg := ColorRect.new()
	bg.color = UiStyle.BACKGROUND
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var deco := Control.new()
	deco.set_anchors_preset(Control.PRESET_FULL_RECT)
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deco.draw.connect(func() -> void:
		var s := deco.size
		var top := s.y * 0.5 - CARD_SIZE.y * 0.5 - 70.0
		UiStyle.draw_title(deco, Vector2(0, top), "SALVAGE" if run.here().get("type", "") == "sight" else "VICTORY", UiStyle.GOOD, HORIZONTAL_ALIGNMENT_CENTER, s.x, 30)
		UiStyle.draw_label(deco, Vector2(0, top + 26.0), "Choose a reward  |  Integrity %d%%" % roundi(run.integrity * 100.0), UiStyle.TEXT_MUTED, HORIZONTAL_ALIGNMENT_CENTER, s.x, 11))
	add_child(deco)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(GAP))
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.set_anchors_preset(Control.PRESET_CENTER)
	var n := run.offers.size()
	var w := n * CARD_SIZE.x + maxi(n - 1, 0) * GAP
	row.offset_left = -w * 0.5
	row.offset_right = w * 0.5
	row.offset_top = -CARD_SIZE.y * 0.5
	row.offset_bottom = CARD_SIZE.y * 0.5
	add_child(row)
	for i in n:
		var o: Dictionary = run.offers[i]
		var b := Button.new()
		b.custom_minimum_size = CARD_SIZE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.draw.connect(_draw_card.bind(b, o))
		for sig: Signal in [b.mouse_entered, b.mouse_exited, b.focus_entered, b.focus_exited]:
			sig.connect(b.queue_redraw)
		b.pressed.connect(func() -> void: picked.emit(i))
		var tip := _offer_tooltip(o)
		if tip != "":
			Tooltips.attach(b, tip)
		b.modulate.a = 0.0
		row.add_child(b)
		_cards.append(b)
	if not _cards.is_empty():
		_cards[0].ready.connect(_cards[0].grab_focus)

	var skip := Button.new()
	skip.text = "SKIP"
	skip.custom_minimum_size = Vector2(160, 34)
	skip.set_anchors_preset(Control.PRESET_CENTER)
	skip.offset_left = -80
	skip.offset_right = 80
	skip.offset_top = CARD_SIZE.y * 0.5 + 30.0
	skip.offset_bottom = CARD_SIZE.y * 0.5 + 64.0
	skip.pressed.connect(func() -> void: picked.emit(-1))
	Tooltips.attach(skip, Tooltips.compose("Take no reward.", [], [], []))
	add_child(skip)


func _process(delta: float) -> void:
	if _t >= 1.0:
		return
	_t = minf(_t + delta / 0.35, 1.0)
	for k in _cards.size():
		var t := clampf(_t * 1.5 - k * 0.2, 0.0, 1.0)
		_cards[k].modulate.a = UiStyle.ease_out(t)


func _draw_card(b: Button, o: Dictionary) -> void:
	var hot := b.is_hovered() or b.has_focus()
	var stripe := UiStyle.ACCENT if hot else (UiStyle.GOOD if String(o["kind"]) == "repair" else UiStyle.FRIENDLY)
	b.draw_rect(Rect2(0, 0, 3, b.size.y), stripe, true)
	UiStyle.draw_label(b, Vector2(16, 24), _offer_kind(o).to_upper(), UiStyle.TEXT_MUTED, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
	UiStyle.draw_title(b, Vector2(16, 52), offer_title(o).to_upper(), UiStyle.ACCENT_TEXT if hot else UiStyle.TEXT_STRONG, HORIZONTAL_ALIGNMENT_LEFT, b.size.x - 24.0, 18)
	# Description, wrapped by hand into the card.
	var font := UiStyle.body_font()
	var words := _offer_text(o).split(" ")
	var line := ""
	var y := 82.0
	for wd: String in words:
		var trial := wd if line == "" else line + " " + wd
		if font.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x > b.size.x - 32.0 and line != "":
			b.draw_string(font, Vector2(16, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiStyle.TEXT)
			y += 18.0
			line = wd
		else:
			line = trial
	if line != "":
		b.draw_string(font, Vector2(16, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiStyle.TEXT)
