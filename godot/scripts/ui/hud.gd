class_name Hud
extends CanvasLayer
## Region and time, the interaction prompt, spoken lines, journal toasts, FPS.

var place: Label
var when: Label
var supplies: Label
var weather: Label
var prompt: Label
var errands: Label
var fight: Label
var sights: FightMarks
var subtitle: Label
var news_shade: TextureRect
var toasts: VBoxContainer
var fps: Label
## The loaded Region's name, shown top left.
var place_name := ""
var _subtitle_left := 0.0


var glass: ColorRect


func show_spyglass(amount: float) -> void:
	## 0 with the glass down, 1 with it up. Nothing is drawn at 0.
	if glass == null:
		return
	glass.visible = amount > 0.001
	if not glass.visible:
		return
	var m: ShaderMaterial = glass.material
	m.set_shader_parameter("amount", amount)
	var size := glass.size
	m.set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# The spyglass field, under everything else so the Journal still reads.
	glass = ColorRect.new()
	glass.name = "Spyglass"
	glass.set_anchors_preset(Control.PRESET_FULL_RECT)
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gm := ShaderMaterial.new()
	gm.shader = load("res://scripts/ui/spyglass.gdshader")
	glass.material = gm
	root.add_child(glass)

	_shade(root, false)
	news_shade = _shade(root, true)
	news_shade.modulate.a = 0.0

	place = _label(root, 30, Color(0.98, 0.94, 0.84))
	place.position = Vector2(28, 22)
	when = _label(root, 20, Color(0.93, 0.88, 0.76))
	when.position = Vector2(30, 64)
	supplies = _label(root, 18, Color(0.88, 0.82, 0.70))
	supplies.position = Vector2(30, 92)

	weather = _label(root, 18, Color(0.86, 0.88, 0.82))
	weather.position = Vector2(30, 116)

	errands = _label(root, 18, Color(0.78, 0.90, 0.98))
	errands.position = Vector2(30, 150)

	fight = _label(root, 20, Color(1.0, 0.86, 0.5))
	fight.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_anchor(fight, 0.5, 1.0, -520, -70, 520, -36)
	sights = FightMarks.new()
	sights.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(sights)
	root.move_child(sights, glass.get_index() + 1)
	show_fight("")

	prompt = _label(root, 24, Color(1.0, 0.86, 0.5))
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_anchor(prompt, 0.5, 1.0, -450, -270, 450, -230)

	subtitle = _label(root, 26, Color(1, 1, 1))
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_anchor(subtitle, 0.5, 1.0, -480, -200, 480, -90)

	toasts = VBoxContainer.new()
	root.add_child(toasts)
	_anchor(toasts, 1.0, 0.0, -660, 24, -28, 340)

	fps = _label(root, 14, Color(0.8, 0.8, 0.8, 0.8))
	_anchor(fps, 0.0, 1.0, 20, -40, 200, -16)


func _anchor(c: Control, ax: float, ay: float, left: float, top: float, right: float, bottom: float) -> void:
	c.anchor_left = ax
	c.anchor_right = ax
	c.anchor_top = ay
	c.anchor_bottom = ay
	c.offset_left = left
	c.offset_top = top
	c.offset_right = right
	c.offset_bottom = bottom


func _label(parent: Control, size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", max(4, size / 4))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func say(speaker: String, text: String, seconds: float) -> void:
	subtitle.text = "%s:  %s" % [speaker, text]
	subtitle.modulate.a = 1.0
	_subtitle_left = seconds


func _shade(root: Control, right: bool) -> TextureRect:
	## A little dusk in a top corner, so that small print reads against a pale sky.
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color(0.03, 0.03, 0.04, 0.50))
	g.gradient.set_color(1, Color(0.03, 0.03, 0.04, 0.0))
	g.gradient.add_point(0.5, Color(0.03, 0.03, 0.04, 0.30))
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(1, 0) if right else Vector2.ZERO
	g.fill_to = Vector2(0, 0) if right else Vector2(1, 0)
	var s := TextureRect.new()
	s.texture = g
	s.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	s.stretch_mode = TextureRect.STRETCH_SCALE
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(s)
	_anchor(s, 1.0 if right else 0.0, 0.0, -760.0 if right else 0.0, 0.0, 0.0 if right else 760.0, 260.0)
	return s


func hush() -> void:
	_subtitle_left = 0.0
	subtitle.modulate.a = 0.0


func show_fight(text: String) -> void:
	fight.text = text
	sights.visible = text != ""


const WINDS := ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]


static func way_to(from: Vector3, to: Vector3) -> String:
	## How far and which way, as a man would point: north is -z.
	var d := Vector2(to.x - from.x, to.z - from.z)
	var eighth := posmod(roundi(atan2(d.x, -d.y) / (PI / 4.0)), 8)
	return "%d yards %s" % [roundi(d.length() * 1.094 / 10.0) * 10, WINDS[eighth]]


func show_errands(lines: Array[String]) -> void:
	errands.text = "\n".join(lines)


func curtain(text: String) -> void:
	## Black, and a few words, while the Corps is on the river between Regions.
	var black := ColorRect.new()
	black.color = Color(0.04, 0.035, 0.03)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	var l := _label(black, 30, Color(0.94, 0.90, 0.80))
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text = text


func toast(text: String) -> void:
	var l := _label(toasts, 18, Color(0.96, 0.92, 0.82))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(620, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.text = text
	l.set_meta("left", 9.0)
	while toasts.get_child_count() > 4:
		toasts.get_child(0).free()


func update(state: ExpeditionState, delta: float, prompt_text: String, sky: SkyAndWeather = null,
		stores: Stores = null) -> void:
	place.text = place_name
	when.text = "%s  ·  %s  ·  %s" % [state.full_date_str(), state.clock_str(), state.season()]
	supplies.text = "Fit %d of %d   Morale %d   Discoveries %d" % [state.fit, state.men, state.morale, state.discoveries.size()]
	if stores:
		var days := stores.days_of_provisions(state.men)
		supplies.text += "   Provisions %s" % ("%d days" % days if days > 0 else "none")
	if sky:
		var hour := state.hour()
		var degrees := Weather.temperature_f(state.current_month, state.current_day, hour, sky.cloud_cover, sky.storm)
		var sky_says := Weather.describe_night(sky.cloud_cover, sky.storm) if sky.night_amount > 0.6 				else Weather.describe(sky.cloud_cover, sky.storm, hour, sky.haze)
		weather.text = "%d °F   ·   %s" % [roundi(degrees), sky_says]
	prompt.text = prompt_text
	_subtitle_left -= delta
	subtitle.modulate.a = clampf(_subtitle_left / 0.6, 0.0, 1.0)
	for c in toasts.get_children():
		var left: float = c.get_meta("left") - delta
		c.set_meta("left", left)
		c.modulate.a = clampf(left / 1.0, 0.0, 1.0)
		if left <= 0.0:
			c.queue_free()
	news_shade.modulate.a = move_toward(news_shade.modulate.a, 1.0 if toasts.get_child_count() > 0 else 0.0, delta * 1.5)
	fps.visible = OS.is_debug_build() and "--fps" in OS.get_cmdline_user_args()
	fps.text = "%d fps" % Engine.get_frames_per_second()
