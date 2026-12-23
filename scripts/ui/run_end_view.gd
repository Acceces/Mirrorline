class_name RunEndView
extends Control
## The end of a run (docs/run.md): won (the boss beaten) or lost, the fights won, back to the main
## menu. Field Console style (docs/ui_style.md).

signal done

var run: RunState
var _t := 0.0
var _deco: Control


func _ready() -> void:
	theme = UiStyle.theme()
	size = get_viewport_rect().size
	get_viewport().size_changed.connect(func() -> void: size = get_viewport_rect().size)
	var bg := ColorRect.new()
	bg.color = UiStyle.BACKGROUND
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_deco = Control.new()
	_deco.set_anchors_preset(Control.PRESET_FULL_RECT)
	_deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_deco.draw.connect(_draw_deco)
	add_child(_deco)
	var b := Button.new()
	b.text = "MAIN MENU"
	b.custom_minimum_size = Vector2(200, 36)
	b.set_anchors_preset(Control.PRESET_CENTER)
	b.offset_left = -100
	b.offset_right = 100
	b.offset_top = 60
	b.offset_bottom = 96
	b.pressed.connect(func() -> void: done.emit())
	b.ready.connect(b.grab_focus)
	add_child(b)


func _process(delta: float) -> void:
	if _t < 1.0:
		_t = minf(_t + delta / 0.3, 1.0)
		_deco.queue_redraw()


func _draw_deco() -> void:
	var s := _deco.size
	var won := run.outcome == "won"
	var a := UiStyle.ease_out(_t)
	var col := UiStyle.GOOD if won else UiStyle.HOSTILE
	UiStyle.draw_title(_deco, Vector2(0, s.y * 0.5 - 30.0), "RUN COMPLETE" if won else "RUN LOST", Color(col, a), HORIZONTAL_ALIGNMENT_CENTER, s.x, 34)
	UiStyle.draw_label(_deco, Vector2(0, s.y * 0.5 + 4.0), "Fights won %d" % run.fights_won, Color(UiStyle.TEXT_MUTED, a), HORIZONTAL_ALIGNMENT_CENTER, s.x, 12)
	var w := s.x * 0.3 * a
	_deco.draw_line(Vector2(s.x * 0.5 - w, s.y * 0.5 + 20.0), Vector2(s.x * 0.5 + w, s.y * 0.5 + 20.0), Color(col, 0.5), 1.0)
