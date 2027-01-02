class_name TitleMenu
extends CanvasLayer
## The title, over the first camp; and the same sheet again when the player
## stops the game with Esc. The world stands still behind it.

signal resumed
signal save_asked

const PARCHMENT := Color(0.94, 0.90, 0.80)
const DIM := Color(0.74, 0.69, 0.58)

## Once begun, a change of Region does not bring the title back.
static var passed := false

var pausing := false      # stopped in the middle, not just arrived
var can_save := true
var _column: VBoxContainer
var _saved: Dictionary


func _init(p_pausing := false, p_can_save := true) -> void:
	pausing = p_pausing
	can_save = p_can_save
	layer = 30
	name = "TitleMenu"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	get_tree().paused = pausing   # the camp behind the title goes on with its evening
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_saved = SaveGame.read()
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.04, 0.03, 0.72 if pausing else 0.22)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not pausing:   # to one side, so the fire can be seen
		middle.anchor_right = 0.64
	add_child(middle)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 12)
	middle.add_child(_column)
	_front()


func _front() -> void:
	_clear()
	_say(str(ProjectSettings.get_setting("application/config/name")), 54, PARCHMENT)
	_say("Stopped" if pausing else "1804 to 1806", 22, DIM)
	_gap(18)
	if pausing:
		_button("Go on", _resume)
		_button("Settings", _settings)
		if can_save:
			_button("Save", func():
				save_asked.emit()
				_saved = SaveGame.read()
				_front())
		_button("Start again from the beginning", _sure)
		_button("Save and leave" if can_save else "Leave", _leave)
		_gap(6)
		_say(("Saved: %s" % _saved["label"]) if not _saved.is_empty() else "Nothing saved yet", 18, DIM)
		if not can_save:
			_say("Not in the middle of this. You will come back to the last save.", 18, DIM)
	else:
		if not _saved.is_empty():
			_button("Go on: %s" % _saved["label"], _continue)
		_button("Begin the expedition", _sure if not _saved.is_empty() else _resume)
		_button("Settings", _settings)
		_button("Leave", _leave)
	_first()


func _settings(at := 0) -> void:
	## Each button says how it stands, and moves on when it is pressed.
	_clear()
	_say("Settings", 40, PARCHMENT)
	_gap(14)
	var picture := get_parent().get_node("Picture") as Picture
	var full := SaveGame.setting("full_screen", 0) == 1
	_button("Sound: %s" % ["off", "quiet", "full"][SaveGame.sound()], func():
		SaveGame.set_sound((SaveGame.sound() + 1) % 3)
		_settings(0))
	_button("Picture: %s" % Picture.NAMES[picture.level], func():
		picture.choose((picture.level + 1) % Picture.NAMES.size())
		_settings(1))
	_button("Full screen: %s" % ("yes" if full else "no"), func():
		SaveGame.set_setting("full_screen", 0 if full else 1)
		Picture.full_screen(not full)
		_settings(2))
	_say("If the game is slow, make the picture plainer.", 18, DIM)
	_gap(6)
	_button("Back", _front)
	_first(at)


func _sure() -> void:
	_clear()
	_say("There is one expedition at a time.", 28, PARCHMENT)
	_say("Beginning again replaces the one at %s." % _saved["label"] if not _saved.is_empty() else "Beginning again loses this one.", 20, DIM)
	_gap(14)
	_button("Keep it", _front)
	_button("Begin again", _begin_again)
	_first()


func _begin_again() -> void:
	if pausing:
		passed = true
		_reopen({})
	else:
		_resume()


func _continue() -> void:
	passed = true
	_reopen(_saved)


func _reopen(carried: Dictionary) -> void:
	Leg.carried = carried
	get_tree().paused = false
	get_tree().reload_current_scene()


func _resume() -> void:
	passed = true
	get_tree().paused = false
	resumed.emit()
	queue_free()


func _leave() -> void:
	if pausing and can_save:
		save_asked.emit()
	get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if pausing and event.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		_resume()


func _clear() -> void:
	for c in _column.get_children():
		_column.remove_child(c)
		c.queue_free()


func _first(at := 0) -> void:
	# So that a gamepad or the arrow keys have somewhere to start.
	for c in _column.get_children():
		if c is Button:
			if at == 0:
				c.grab_focus()
				return
			at -= 1


func _gap(height: float) -> void:
	var g := Control.new()
	g.custom_minimum_size.y = height
	_column.add_child(g)


func _say(text: String, size: int, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", preload("res://assets/fonts/EBGaramond.ttf"))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	_column.add_child(l)


func _button(text: String, does: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(460, 50)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 22)
	for look in [["normal", Color(0.14, 0.11, 0.08, 0.88), Color(0.45, 0.36, 0.24)], ["hover", Color(0.27, 0.20, 0.13, 0.95), Color(0.80, 0.66, 0.40)],
			["focus", Color(0.27, 0.20, 0.13, 0.0), Color(0.90, 0.76, 0.46)], ["pressed", Color(0.34, 0.25, 0.15, 1.0), Color(0.90, 0.76, 0.46)]]:
		var s := StyleBoxFlat.new()
		s.bg_color = look[1]
		s.border_color = look[2]
		s.set_border_width_all(2)
		s.set_corner_radius_all(4)
		b.add_theme_stylebox_override(look[0], s)
	b.pressed.connect(does)
	_column.add_child(b)
