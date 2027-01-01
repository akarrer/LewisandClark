class_name Picture
extends Node
## How much the game asks of the graphics card: plainest, plain, good or full. The world
## is the same in all of them; what goes is the light bounced about in it, the
## fineness of the shadows, and how sharply it is drawn.
## Until the player has chosen, it measures itself while the title is up, and
## steps down until the card can keep up (see _process).

const NAMES := ["plainest", "plain", "good", "full"]
const FULL := 3
const LEVELS := [
	{"scale": 0.5, "msaa": Viewport.MSAA_DISABLED, "atlas": 1024, "shadows": 45.0, "filter": RenderingServer.SHADOW_QUALITY_HARD, "near": 1.0,
		"splits": DirectionalLight3D.SHADOW_ORTHOGONAL, "ssao": false, "ssil": false, "ssr": 0, "air": false, "grass_shadows": false, "far_grass": false},
	{"scale": 0.67, "msaa": Viewport.MSAA_DISABLED, "atlas": 2048, "shadows": 140.0, "filter": RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, "near": 0.16,
		"splits": DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "ssao": false, "ssil": false, "ssr": 0, "air": false, "grass_shadows": false, "far_grass": true},
	{"scale": 1.0, "msaa": Viewport.MSAA_2X, "atlas": 4096, "shadows": 260.0, "filter": RenderingServer.SHADOW_QUALITY_SOFT_LOW, "near": 0.03,
		"splits": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, "ssao": true, "ssil": false, "ssr": 32, "air": false, "grass_shadows": true, "far_grass": true},
	{"scale": 1.0, "msaa": Viewport.MSAA_4X, "atlas": 8192, "shadows": 420.0, "filter": RenderingServer.SHADOW_QUALITY_SOFT_ULTRA, "near": 0.02,
		"splits": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, "ssao": true, "ssil": true, "ssr": 96, "air": true, "grass_shadows": true, "far_grass": true},
]
## Slower than this to draw, in milliseconds, and it steps down: 45 a second.
const TOO_SLOW := 22.0

var level := FULL
var sky: SkyAndWeather
var _watching := false
var _frames := 0
var _spent := 0.0


func begin(p_sky: SkyAndWeather, played: bool) -> void:
	name = "Picture"
	process_mode = Node.PROCESS_MODE_ALWAYS   # the title stops the world, not this
	sky = p_sky
	var chosen := SaveGame.setting("picture", -1)
	_watching = played and chosen < 0
	# A tour or a line-up is always drawn in full, whatever the player has set.
	apply(FULL if not played else (chosen if chosen >= 0 else SaveGame.setting("picture_found", FULL)))
	full_screen(played and SaveGame.setting("full_screen", 0) == 1)


func choose(to: int) -> void:
	_watching = false
	SaveGame.set_setting("picture", to)
	apply(to)


func apply(to: int) -> void:
	level = clampi(to, 0, FULL)
	var l: Dictionary = LEVELS[level]
	var view := get_viewport()
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if l["scale"] < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = l["scale"]
	view.msaa_3d = l["msaa"]
	RenderingServer.directional_shadow_atlas_set_size(l["atlas"], false)
	RenderingServer.directional_soft_shadow_filter_set_quality(l["filter"])
	sky.sun.directional_shadow_mode = l["splits"]
	sky.sun.directional_shadow_split_1 = l["near"]
	sky.sun.directional_shadow_max_distance = l["shadows"]
	# What the sky sheds on the ground, worked out afresh every frame or by turns.
	sky.env.sky.process_mode = Sky.PROCESS_MODE_REALTIME if level >= 2 else Sky.PROCESS_MODE_INCREMENTAL
	sky.env.ssao_enabled = l["ssao"]
	sky.env.ssil_enabled = l["ssil"]
	sky.env.ssr_enabled = l["ssr"] > 0
	if l["ssr"] > 0:
		sky.env.ssr_max_steps = l["ssr"]
	sky.env.volumetric_fog_enabled = l["air"]
	var near := get_parent().get_node_or_null("GrassNear") as GeometryInstance3D
	if near != null:
		near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if l["grass_shadows"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var far := get_parent().get_node_or_null("GrassFar") as Node3D
	if far != null:
		far.visible = l["far_grass"]
	_frames = 0
	_spent = 0.0
	RenderingServer.viewport_set_measure_render_time(view.get_viewport_rid(), _watching)


static func full_screen(on: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var now := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	if on != now:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)


func cost() -> float:
	return RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())


func _process(_delta: float) -> void:
	if not _watching:
		return
	_frames += 1
	if _frames <= 20:   # the first frames are spent making shaders
		return
	_spent += cost()
	if _frames < 80:
		return
	var each := _spent / 60.0
	if each > TOO_SLOW and level > 0:
		apply(level - 1)
		SaveGame.set_setting("picture_found", level)
	else:
		_watching = false
		SaveGame.set_setting("picture_found", level)
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), false)
