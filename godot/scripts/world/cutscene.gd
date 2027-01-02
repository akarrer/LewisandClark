class_name Cutscene
extends Node
## Plays a shot list (data/cutscenes/*.json): where the camera stands and looks,
## at what hour, what is said and when, and the cards that name people. The
## title and the Opening are two of them (ADR-0008).

signal over

const HOLD := 0.9   # seconds a key is held to pass over it
const INK := Color(0.95, 0.91, 0.82)

var main: Node
var def: Dictionary
var t := 0.0
var hour := 12.0
var playing := false
var talking := false      # the last lines, while he already walks
var _shot := -1
var _camera: Camera3D
var _boat: Node3D
var _oars: Array[Node3D] = []
var _course := PackedVector3Array()
var _sheet: CanvasLayer
var _black: ColorRect
var _map: Control
var _caption: Label
var _card: Label
var _under: Label
var _hint: Label
var _voice: AudioStreamPlayer
var _said := {}
var _held := 0.0
var _hidden: Array[Node3D] = []


static func load_def(id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/cutscenes/%s.json" % id))


func play(p_main: Node, id: String) -> void:
	main = p_main
	def = load_def(id)
	name = "Cutscene"
	if _camera == null:
		_build()
	_map.route = def.get("route", [])
	_sheet.visible = true
	_hint.text = str(def.get("hint", "Hold any key to go ashore"))
	_bars(bool(def.get("bars", false)))
	_weather(def.get("sky", {}))
	_stand_all(def.get("stand", {}))
	t = 0.0
	_shot = -1
	_said.clear()
	# No rings on the ground: nothing here is to be taken up.
	for n in main.get_children():
		if n is Interactable and n.visible and not n in _hidden:
			_hidden.append(n)
			n.visible = false
	playing = true
	talking = false
	_camera.current = true
	main.hud.visible = false
	main.leader.input_enabled = false
	main.leader.look_enabled = false
	_show(0.0)


func skip() -> void:
	_caption.text = ""
	_voice.stop()
	if def.has("music"):
		main.fiddle.leave_off()
	_finish()
	talking = false
	_sheet.visible = false


var _was_sky := {}
var _put := {}       # who was stood somewhere for this, and whom he was following
var _edges: Array[ColorRect] = []


func _bars(on: bool) -> void:
	## The picture goes wide and the world waits.
	if _edges.is_empty():
		for i in 2:
			var c := ColorRect.new()
			c.color = Color.BLACK
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
			c.anchor_right = 1.0
			c.anchor_top = 0.0 if i == 0 else 0.905
			c.anchor_bottom = 0.095 if i == 0 else 1.0
			_sheet.add_child(c)
			_sheet.move_child(c, _black.get_index())
			_edges.append(c)
	for c in _edges:
		c.visible = on
	_caption.anchor_top = 0.77 if on else 0.80
	_caption.anchor_bottom = 0.89 if on else 0.94


func _weather(want: Dictionary) -> void:
	## The sky this was seen under, whatever the day was doing.
	var sky: SkyAndWeather = main.sky
	_was_sky = {}
	if def.has("light"):   # the hour it is, so long as the sun is on it
		hour = clampf(main.state.minute_of_day / 60.0, float(def["light"][0]), float(def["light"][1]))
	if want.is_empty():
		return
	_was_sky = {"cover": sky.cover_today, "storm_today": sky.storm_today, "storm": sky.storm}
	sky.cover_today = float(want.get("cover", sky.cover_today))
	sky.storm_today = false
	sky.storm = 0.0


func _stand_all(where: Dictionary) -> void:
	## Everybody to his place: [x, z, and which way he looks, x and z].
	_put = {}
	for who: String in where:
		if not main.corps.has(who):
			continue
		var f: CorpsFigure = main.corps[who]
		var w: Array = where[who]
		_put[who] = f.leader if f is Follower else null
		if f is Follower:
			f.leader = null
		f.velocity = Vector3.ZERO
		f.global_position = main.terrain.on_ground(float(w[0]), float(w[1]))
		f.model.global_rotation.y = atan2(float(w[2]) - float(w[0]), float(w[3]) - float(w[1]))


func _physics_process(delta: float) -> void:
	if not playing:
		return
	for who: String in _put:   # he was walking when he was stood here: let him come to rest
		if main.corps[who] is Follower:
			main.corps[who].apply_locomotion(Vector3.ZERO, delta)


func _release() -> void:
	for who: String in _put:
		if main.corps[who] is Follower:
			main.corps[who].leader = _put[who]
	_put = {}
	if not _was_sky.is_empty():
		main.sky.cover_today = lerpf(_was_sky["cover"], main.sky.cover_today, float(def.get("clears", 0.0)))
		main.sky.storm_today = _was_sky["storm_today"] and not def.has("clears")
		_was_sky = {}
	# The light went while they stood there.
	if def.has("until_hour"):
		var late := int(float(def["until_hour"]) * 60.0) - int(main.state.minute_of_day)
		if late > 0:
			main.state.advance_minutes(late)
	if def.has("gaze"):
		main.leader.look_toward(_place(def["gaze"]))
	_bars(false)


func _build() -> void:
	_camera = Camera3D.new()
	_camera.far = main.leader.camera.far
	_camera.attributes = main.leader.camera.attributes
	add_child(_camera)
	_voice = AudioStreamPlayer.new()
	add_child(_voice)
	_sheet = CanvasLayer.new()
	_sheet.layer = 20
	add_child(_sheet)
	_map = MapSheet.new()
	_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet.add_child(_map)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet.add_child(_black)
	_caption = _line(36, "res://assets/fonts/EBGaramond-Italic.ttf", 0.80, 0.94)
	_card = _line(70, "res://assets/fonts/EBGaramond-Italic.ttf", 0.56, 0.68)
	_under = _line(30, "res://assets/fonts/EBGaramond.ttf", 0.675, 0.73)
	_hint = _line(20, "res://assets/fonts/EBGaramond.ttf", 0.945, 0.985)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.text = "Hold any key to go ashore"
	_hint.modulate.a = 0.0


func _line(size: int, font: String, top: float, bottom: float) -> Label:
	var l := Label.new()
	l.anchor_left = 0.10
	l.anchor_right = 0.90
	l.anchor_top = top
	l.anchor_bottom = bottom
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", load(font))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", INK)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.03, 0.85))
	l.add_theme_constant_override("outline_size", 12)
	_sheet.add_child(l)
	return l


func _process(delta: float) -> void:
	if not playing and not talking:
		return
	t += delta
	_show(delta)
	if playing and def["cues"].size() > 0:
		var any := Input.is_anything_pressed()
		_held = _held + delta if any else 0.0
		_hint.modulate.a = move_toward(_hint.modulate.a, 1.0 if any else 0.0, delta * (4.0 if any else 0.5))
		if _held > HOLD:
			skip()


func _show(delta: float) -> void:
	_say()
	if not playing:
		return
	var shots: Array = def["shots"]
	var i := 0
	while i + 1 < shots.size() and t >= float(shots[i + 1]["at"]):
		i += 1
	var s: Dictionary = shots[i]
	if s.get("end", false):
		_finish()
		return
	if s.get("hold", false):
		i -= 1
		s = shots[i]
	var begins := float(s["at"])
	var ends := float(shots[i + 1]["at"]) if i + 1 < shots.size() else begins + 10.0
	var k := clampf((t - begins) / (ends - begins), 0.0, 1.0)
	var eased := smoothstep(0.0, 1.0, k)
	if i != _shot:
		_shot = i
		_back_from_trees()
		if s.get("among_trees", false):
			_into_trees(main.corps.get(s["face"]))
		_camera.fov = float(s.get("fov", 45.0))
		# Nobody stands across the man being named.
		for who in main.corps:
			main.corps[who].visible = not s.has("face") and not s.get("alone", false) or who == s.get("face", "")
		main.leader.visible = s.get("face", "") == "lewis" or not s.has("face") and not s.get("alone", false)
		for n in ["Fleet"]:
			if main.has_node(n):
				main.get_node(n).visible = not n in s.get("hide", [])
	hour = lerpf(float(s["hour"]), float(s.get("to_hour", s["hour"])), k) if s.has("hour") else hour
	var dark := 1.0 if s.get("black", false) else 0.0
	if s.has("fade_in"):
		dark = maxf(dark, 1.0 - (t - begins) / float(s["fade_in"]))
	if s.has("fade_out"):
		dark = maxf(dark, 1.0 - (ends - t) / float(s["fade_out"]))
	_black.color = Color(_black.color, clampf(dark, 0.0, 1.0))
	if def.has("veil"):
		for v in main.find_children("FallsVeil", "", true, false):
			v.bow = float(s.get("bow", 0.0)) * smoothstep(0.0, 1.6, t - begins) * smoothstep(0.0, 1.2, ends - t)
	if s.has("part"):
		for v in main.find_children("FallsVeil", "", true, false):
			v.part(remap(t, float(s["part"][0]), float(s["part"][1]), 0.0, 1.0))
	_map.visible = s.get("map", false)
	if _map.visible:
		_map.modulate.a = smoothstep(0.0, 1.4, t - begins) * smoothstep(0.0, 1.2, ends - t)
		_black.color.a = 1.0 - _map.modulate.a
		_map.at = k
		_map.queue_redraw()
	if s.has("boat"):
		_row(s, k, delta)
	elif _boat:
		_boat.visible = false
	_frame(s, k, eased)
	var card: Array = s.get("card", ["", ""])
	if s.has("roll"):
		# One after another, each for its share of the shot: the way they came.
		var names: Array = s["roll"]
		var n := mini(int(k * names.size()), names.size() - 1)
		var part := k * names.size() - n
		_card.text = str(names[n][0])
		_under.text = str(names[n][1])
		# And what he did there, if it was a thing he would think of now.
		for did: Array in (names[n][2] if names[n].size() > 2 else []):
			if main.state.flags.get(str(did[0]), false):
				_under.text = str(did[1])
				break
		_card.visible_ratio = 1.0
		_card.modulate.a = smoothstep(0.0, 0.25, part) * smoothstep(1.0, 0.75, part)
		_under.modulate.a = _card.modulate.a
		_rim(_card.modulate.a)
		return
	_rim(1.0)
	_card.text = str(card[0])
	_under.text = str(card[1])
	_card.visible_ratio = clampf((t - begins - 0.4) / 1.3, 0.0, 1.0)
	_card.modulate.a = smoothstep(0.0, 0.5, ends - t)
	_under.modulate.a = smoothstep(1.5, 2.1, t - begins) * _card.modulate.a


func _rim(a: float) -> void:
	## The dark edge of the letters goes before they do, or it is left standing alone.
	for l: Label in [_card, _under]:
		l.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.03, 0.85 * a * a * a))


func _say() -> void:
	var music: Dictionary = def.get("music", {})
	if playing and not music.is_empty() and not _said.has("music") and t >= float(music["at"]):
		_said["music"] = true
		main.fiddle.ask(str(music["tune"]), float(music.get("loud", -11.0)))
	_caption.text = ""
	var left := false
	for c: Dictionary in def["cues"]:
		if c.has("when") and not main.state.flags.get(str(c["when"]["flag"]), false):
			continue
		left = left or t < float(c["until"])
		if t >= float(c["at"]) and t < float(c["until"]):
			_caption.text = str(c["text"]) if c["speaker"] == "Lewis" else "%s:  %s" % [c["speaker"], c["text"]]
			_caption.modulate.a = smoothstep(0.0, 0.5, t - float(c["at"])) * smoothstep(0.0, 0.5, float(c["until"]) - t)
			if not _said.has(c["id"]):
				_said[c["id"]] = true
				for kind in ["ogg", "wav"]:
					var file := "res://audio/vo/%s.%s" % [c["id"], kind]
					if ResourceLoader.exists(file):
						_voice.stream = load(file)
						_voice.play()
	if talking and not left:
		talking = false
		_sheet.visible = false


func _place(spec: Array) -> Vector3:
	## A Region's point, and so far toward the water, upriver, and up from it.
	var p: Vector3
	if spec[0] is float or spec[0] is int:   # or just so: x, height above the water, z
		return Vector3(float(spec[0]), Terrain.WATER_Y + float(spec[1]), float(spec[2]))
	if spec[0] == "boat":
		p = _boat.position
	else:
		p = main.terrain.points[str(spec[0])]
	var start: Vector3 = main.terrain.points["start"]
	var wet: Vector3 = main.terrain.toward_river(start.x, start.z)
	var up := -main.terrain.align_downstream(Vector3(-wet.z, 0, wet.x)) as Vector3
	return p + wet * float(spec[1]) + up * float(spec[2]) + Vector3(0, float(spec[3]), 0)


func _frame(s: Dictionary, k: float, eased: float) -> void:
	if s.has("face") and main.corps.has(s["face"]):
		var f: CorpsFigure = main.corps[s["face"]]
		var ahead := f.model.global_basis.z.normalized()
		var side := ahead.cross(Vector3.UP)
		var eye := f.global_position + Vector3(0, 1.48, 0)
		_stand(eye + ahead * lerpf(3.3, 3.0, k) + side * lerpf(1.1, 0.8, k) + Vector3(0, 0.05, 0), eye - Vector3(0, 0.22, 0))
	elif s.get("home", false):
		# Down to where the player will be looking from.
		if not s.has("_was"):
			s["_was"] = [_camera.global_transform, _camera.fov]
		var to: Camera3D = main.leader.camera
		_camera.global_transform = (s["_was"][0] as Transform3D).interpolate_with(to.global_transform, eased)
		_camera.fov = lerpf(s["_was"][1], to.fov, eased)
	elif s.has("from"):
		var from := _place(s["from"])
		var look := _place(s["look"])
		if s.has("to"):
			from = from.lerp(_place(s["to"]), eased)
		if s.has("to_look"):
			look = look.lerp(_place(s["to_look"]), eased)
		from.y = maxf(from.y, maxf(main.terrain.height_at(from.x, from.z), Terrain.WATER_Y) + 1.1)
		_stand(from, look)


func _stand(from: Vector3, look: Vector3) -> void:
	_camera.look_at_from_position(from, look)


func _row(s: Dictionary, k: float, _delta: float) -> void:
	## The keelboat under oars, upriver; at "lurch" she finds a snag.
	if _boat == null:
		_launch()
	_boat.visible = true
	var span: Array = s["boat"]
	var go := k
	var shock := 0.0
	if s.has("lurch"):
		var begins := float(s["at"])
		var since := t - float(s["lurch"])
		go = minf(t - begins, float(s["lurch"]) - begins) / maxf(float(s["lurch"]) - begins, 0.1)
		if since > 0.0:
			shock = exp(-since * 1.3) * cos(since * 5.0)
	var along := lerpf(float(span[0]), float(span[1]), go) + 80.0
	var at := clampi(int(along), 0, _course.size() - 2)
	var p := _course[at].lerp(_course[at + 1], along - at)
	var ahead := (_course[mini(at + 6, _course.size() - 1)] - _course[maxi(at - 6, 0)]).normalized()
	_boat.transform = Transform3D(Basis.looking_at(ahead, Vector3.UP) * Basis(Vector3.UP, PI / 2.0), Vector3(p.x, Terrain.WATER_Y - 0.35, p.z))
	_boat.rotate_object_local(Vector3.BACK, sin(t * 1.4) * 0.008 + shock * 0.075)
	_boat.rotate_object_local(Vector3.RIGHT, sin(t * 1.1) * 0.012 + shock * 0.05)
	var pull := t * 2.3
	for i in _oars.size():
		var side := 1.0 if i % 2 else -1.0
		var still := 1.0 if not s.has("lurch") or t < float(s["lurch"]) else 0.15
		_oars[i].rotation = Vector3(side * (0.20 + 0.13 * sin(pull) * still), side * 0.42 * cos(pull) * still, 0)


func _launch() -> void:
	_boat = Boats.keelboat()
	add_child(_boat)
	for c in _boat.get_children():   # his oars are out, not shipped
		if c is MeshInstance3D and c.mesh is BoxMesh and absf((c.mesh as BoxMesh).size.x - 4.2) < 0.01:
			c.visible = false
	for i in 8:
		var side := 1.0 if i % 2 else -1.0
		var pivot := Node3D.new()
		pivot.position = Vector3(-1.6 + (i / 2) * 1.5, 1.05, side * 1.2)
		pivot.add_child(Props.box(Vector3(0.07, 0.07, 4.6), Boats.WOOD.lightened(0.15), Vector3(0, 0, side * 1.5)))
		pivot.add_child(Props.box(Vector3(0.20, 0.04, 0.9), Boats.WOOD.lightened(0.15), Vector3(0, 0, side * 3.9)))
		_boat.add_child(pivot)
		_oars.append(pivot)
		var man := CorpsFigure.new()
		man.unarmed = true
		man.setup("boatman_%d" % i, "", [Color(0.46, 0.20, 0.16), Color(0.30, 0.36, 0.46), Color(0.55, 0.49, 0.38), Color(0.28, 0.32, 0.26)][(i * 3) % 4], i % 3 > 0)
		man.position = Vector3(-1.9 + (i / 2) * 1.5, 0.48, side * 0.42)
		man.process_mode = Node.PROCESS_MODE_PAUSABLE
		_boat.add_child(man)
		man.set_physics_process(false)
		man.model.rotation.y = -PI / 2.0   # they face aft to pull
	# Her course: up the channel, a metre at a time, past where she will moor.
	var terrain: Terrain = main.terrain
	var p: Vector3 = terrain.points["mooring_0"]
	p += terrain.toward_river(p.x, p.z) * 11.0
	var down := p
	for i in 80:
		down += terrain.downriver(down.x, down.z)
		_course.append(down)
	_course.reverse()
	for i in 60:
		_course.append(p)
		p -= terrain.downriver(p.x, p.z)


var _away := {}   # {who, at, leader}: a man put somewhere else for one shot


func _into_trees(f: Follower) -> void:
	## To the nearest stand of timber that is out of the camp, looking back at it.
	var timber: Array[Vector3] = []
	for n in main.get_children():
		if n is Foliage:
			timber.append_array(n.timber)
	if f == null:
		return
	var camp: Vector3 = main.terrain.points.get("camp", main.terrain.points["start"])
	var best := Vector3.INF
	var worth := INF
	for a in timber:
		var far := a.distance_to(camp)
		if far < 16.0 or far > 140.0:
			continue
		var beside := timber.filter(func(b): return b != a and b.distance_to(a) < 14.0).size()
		var w := far - 14.0 * mini(beside, 4)
		if w < worth:
			worth = w
			best = a
	if best == Vector3.INF:
		return
	_away = {"who": f, "at": f.global_position, "leader": f.leader}
	f.leader = null   # he stays where he is put
	var back := (camp - best) * Vector3(1, 0, 1)
	back = back.normalized()
	var p := best + back * 1.5 + back.cross(Vector3.UP) * -1.0
	f.global_position = main.terrain.on_ground(p.x, p.z)
	f.model.global_rotation.y = atan2(back.x, back.z)


func _back_from_trees() -> void:
	if _away.is_empty():
		return
	_away["who"].global_position = _away["at"]
	_away["who"].leader = _away["leader"]
	_away = {}


func _finish() -> void:
	## His own eyes again, and his own feet; what is being said goes on being said.
	if not playing:
		return
	for v in main.find_children("FallsVeil", "", true, false):
		v.bow = 0.0
	_back_from_trees()
	_release()
	playing = false
	talking = true
	if _boat:
		_boat.queue_free()
		_boat = null
		_oars.clear()
	if main.has_node("Fleet"):
		main.get_node("Fleet").visible = true
	for n in _hidden:
		n.visible = true
	_hidden.clear()
	for who in main.corps:
		main.corps[who].visible = true
	main.leader.visible = true
	_black.color.a = 0.0
	_map.visible = false
	_card.text = ""
	_under.text = ""
	_hint.modulate.a = 0.0
	main.leader.camera.current = true
	main.leader.input_enabled = true
	main.leader.look_enabled = true
	main.hud.visible = true
	over.emit()


class MapSheet extends Control:
	## The map of 1804, the way they have come inked on it, and the rest going pale.
	var at := 0.0
	var route: Array = []
	var _paper: Texture2D = load("res://assets/opening/missouri_1804.jpg")

	func _draw() -> void:
		# Closing in on the bend as the line reaches it.
		var near := smoothstep(0.0, 1.0, at)
		var zoom := lerpf(1.02, 1.75, near)
		var wide := maxf(size.x, size.y * 16.0 / 9.0) * zoom
		var sheet := Vector2(wide, wide * 9.0 / 16.0)
		var centre := Vector2(0.5, 0.5).lerp(Vector2(0.66, 0.42), near)
		var corner := size * 0.5 - sheet * centre
		corner.x = clampf(corner.x, size.x - sheet.x, 0.0)
		corner.y = clampf(corner.y, size.y - sheet.y, 0.0)
		draw_texture_rect(_paper, Rect2(corner, sheet), false)
		if route.is_empty():
			return
		# What nobody has written down: it fades west of the bend.
		var pale := smoothstep(0.62, 0.92, at)
		var end: Vector2 = corner + Vector2(route[-1][0], route[-1][1]) * sheet
		var paper := Color(0.93, 0.89, 0.78)
		var clear_ := Color(paper, 0.0)
		var full := Color(paper, 0.93 * pale)
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(end.x - sheet.x * 0.16, 0), Vector2(end.x - sheet.x * 0.16, size.y), Vector2(0, size.y)]), PackedColorArray([full, full, full, full]))
		draw_polygon(PackedVector2Array([Vector2(end.x - sheet.x * 0.16, 0), Vector2(end.x - 6, 0), Vector2(end.x - 6, size.y), Vector2(end.x - sheet.x * 0.16, size.y)]), PackedColorArray([full, clear_, clear_, full]))
		var line := PackedVector2Array()
		var length := 0.0
		for p in route:
			line.append(corner + Vector2(p[0], p[1]) * sheet)
		for i in line.size() - 1:
			length += line[i].distance_to(line[i + 1])
		var left := length * smoothstep(0.08, 0.72, at)
		var ink := Color(0.42, 0.10, 0.07)
		for i in line.size() - 1:
			var step := line[i].distance_to(line[i + 1])
			var to := line[i].lerp(line[i + 1], clampf(left / step, 0.0, 1.0))
			draw_line(line[i], to, ink, 6.0, true)
			draw_circle(to, 3.0, ink)
			left -= step
			if left <= 0.0:
				break
		# Shade along the foot of it, for the words.
		var dark := Color(0.10, 0.07, 0.04, 0.78)
		var none := Color(dark, 0.0)
		draw_polygon(PackedVector2Array([Vector2(0, size.y * 0.72), Vector2(size.x, size.y * 0.72), Vector2(size.x, size.y * 0.84), Vector2(0, size.y * 0.84)]), PackedColorArray([none, none, dark, dark]))
		draw_rect(Rect2(0, size.y * 0.84, size.x, size.y * 0.16), dark)
