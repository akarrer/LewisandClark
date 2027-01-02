class_name EpilogueView
extends CanvasLayer
## The Epilogue on the screen: a page at a time, turned by the player.

signal closed

var pages: Array[Dictionary] = []
var at := -1
var _title: Label
var _date: Label
var _body: Label
var _foot: Label


func _init(p_pages: Array[Dictionary]) -> void:
	pages = p_pages
	layer = 20


func _ready() -> void:
	var black := ColorRect.new()
	black.color = Color(0.045, 0.038, 0.032)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_top", 60)
	margin.add_theme_constant_override("margin_bottom", 40)
	add_child(margin)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 1100
	column.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	_title = _line(column, 46, Color(0.95, 0.88, 0.70))
	_date = _line(column, 20, Color(0.70, 0.64, 0.52))
	_body = _line(column, 22, Color(0.92, 0.89, 0.82))
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_body.add_theme_constant_override("line_spacing", 6)
	_foot = _line(column, 18, Color(0.62, 0.57, 0.47))
	_foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	turn(1)


func _line(parent: Control, size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", preload("res://assets/fonts/EBGaramond.ttf"))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l


func turn(by: int) -> void:
	if at + by >= pages.size():
		closed.emit()
		return
	at = maxi(at + by, 0)
	var page := pages[at]
	_title.text = str(page["title"])
	_date.text = str(page["date"])
	_date.visible = _date.text != ""
	_body.text = "\n\n".join(page["told"])
	# Whatever the window, the page is all on it.
	var size := 27
	while size > 13:
		_body.add_theme_font_size_override("font_size", size)
		var room := get_viewport().get_visible_rect().size.y - 285.0
		if _body.get_theme_font("font").get_multiline_string_size(_body.text, HORIZONTAL_ALIGNMENT_LEFT, 1100.0, size).y + _body.text.split("\n").size() * 6.0 < room:
			break
		size -= 1
	_foot.text = "%d of %d   ·   %s" % [at + 1, pages.size(), "Space to turn the page, Backspace to go back" if at + 1 < pages.size() else "Space to close the book"]


func _input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	var back: bool = event is InputEventKey and event.keycode == KEY_BACKSPACE or event is InputEventJoypadButton and event.button_index == JOY_BUTTON_B
	var on: bool = event is InputEventKey and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_E] \
			or event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
			or event is InputEventJoypadButton and event.button_index == JOY_BUTTON_A
	if back or on:
		get_viewport().set_input_as_handled()
		turn(-1 if back else 1)
