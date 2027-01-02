class_name SkyAndWeather
extends Node3D
## Sun, sky, fog and storms, driven by the Day Clock hour and a storm amount.

var sun := DirectionalLight3D.new()
var env := Environment.new()
var sky_mat := ShaderMaterial.new()
var storm := 0.0  # 0 clear .. 1 full storm
var _storm_target := 0.0
var _storm_hold := 0.0
var _flash := 0.0
var rain: GPUParticles3D
var rain_mat: ShaderMaterial
var _wet := 0.0
## What the sky is doing now, for the HUD and the Journal (see rules/weather.gd).
var cloud_cover := 0.42
var haze := 0.0
var river_mist := 0.0
var night_amount := 0.0
## Set from the Day Clock's date (see moon_phase_for / meteors_for).
## The weather this day was given (rules/weather.gd day_pattern).
## The date, for where the sun and moon stand (set with the day's weather).
var month_now := 8
var day_now := 1
var cover_today := 0.42
var storm_today := false
var storm_hour := 99.0
var storm_seconds := 40.0
var _storm_done := false
var _bolt: MeshInstance3D
var _bolt_left := 0.0
var _eye := Vector3.ZERO
var moon_phase := 0.6
var meteor_rate := 0.02
var follow: Node3D  # rain follows this (the camera)
var _rng := RandomNumberGenerator.new()

## Time-of-day palette: hour, zenith, horizon, glow, light colour, light energy, ambient.
const KEYS := [
	[0.0, Color(0.02, 0.03, 0.08), Color(0.07, 0.09, 0.17), Color(0.10, 0.12, 0.20), Color(0.55, 0.62, 0.85), 0.32, 0.35],
	[4.6, Color(0.02, 0.03, 0.08), Color(0.07, 0.09, 0.17), Color(0.10, 0.12, 0.20), Color(0.55, 0.62, 0.85), 0.32, 0.35],
	[5.6, Color(0.12, 0.16, 0.32), Color(0.86, 0.52, 0.40), Color(1.00, 0.55, 0.30), Color(1.00, 0.56, 0.32), 0.40, 0.45],
	[7.0, Color(0.28, 0.46, 0.74), Color(0.95, 0.80, 0.66), Color(1.00, 0.75, 0.50), Color(1.00, 0.82, 0.62), 0.95, 0.75],
	[10.0, Color(0.20, 0.42, 0.80), Color(0.68, 0.79, 0.90), Color(1.00, 0.90, 0.75), Color(1.00, 0.97, 0.92), 1.25, 1.00],
	[16.0, Color(0.20, 0.42, 0.80), Color(0.68, 0.79, 0.90), Color(1.00, 0.90, 0.75), Color(1.00, 0.97, 0.92), 1.25, 1.00],
	[18.3, Color(0.25, 0.41, 0.70), Color(0.98, 0.78, 0.55), Color(1.00, 0.62, 0.30), Color(1.00, 0.72, 0.45), 1.00, 0.85],
	[19.5, Color(0.17, 0.21, 0.45), Color(0.98, 0.50, 0.30), Color(1.00, 0.45, 0.20), Color(1.00, 0.50, 0.30), 0.45, 0.55],
	[20.6, Color(0.05, 0.06, 0.16), Color(0.30, 0.20, 0.30), Color(0.50, 0.25, 0.30), Color(0.55, 0.62, 0.85), 0.25, 0.38],
	[24.0, Color(0.02, 0.03, 0.08), Color(0.07, 0.09, 0.17), Color(0.10, 0.12, 0.20), Color(0.55, 0.62, 0.85), 0.32, 0.35],
]


var air := {}   # the Region's "look"."air"


static func _c(a: Array) -> Color:
	return Color(float(a[0]), float(a[1]), float(a[2]))


func build() -> void:
	sun.name = "Sun"
	sun.shadow_enabled = true
	# Four cascades out to the far treeline, blended, softened by a fixed PCF
	# kernel. Not PCSS (light_angular_distance): its penumbra grows with the
	# gap between caster and ground, and a grass blade stands on the ground, so
	# its shadow got no filtering at all and came out stair-stepped, the blade
	# a texel or two wide. The first cascade is held to 8 m, where the blades
	# throw their shadows, so they are drawn at under a centimetre a texel.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 420.0
	sun.directional_shadow_split_1 = 0.02
	sun.directional_shadow_split_2 = 0.12
	sun.directional_shadow_split_3 = 0.35
	sun.directional_shadow_blend_splits = true
	sun.light_angular_distance = 0.0
	sun.shadow_blur = 1.0
	add_child(sun)

	sky_mat.shader = load("res://scripts/world/sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_REALTIME
	sky.radiance_size = Sky.RADIANCE_SIZE_256  # realtime skies only support 256
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.4
	env.fog_enabled = true
	env.fog_density = 0.0006
	env.fog_sky_affect = 0.15
	env.fog_aerial_perspective = 0.6
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6
	env.ssao_power = 1.4
	# Screen-space reflections: the banks, trees and boats mirrored in the river.
	env.ssr_enabled = true
	env.ssr_max_steps = 96
	env.ssr_fade_in = 0.1
	env.ssr_fade_out = 1.5
	env.ssr_depth_tolerance = 0.4
	# Bounce light: sunlit grass warming the undersides of canopies and bodies.
	env.ssil_enabled = true
	env.ssil_radius = 6.0
	env.ssil_intensity = 1.0
	# Volumetric fog for light shafts through the cottonwoods and morning mist
	# pooling in the bottomland (density driven by the hour in update()).
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.004
	env.volumetric_fog_albedo = Color(0.92, 0.9, 0.86)
	env.volumetric_fog_anisotropy = 0.65
	env.volumetric_fog_length = 180.0
	env.volumetric_fog_detail_spread = 2.0
	env.volumetric_fog_ambient_inject = 0.35
	env.volumetric_fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.04
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_build_rain()


func _strike() -> void:
	## A bolt out of the cloud, away over the country: a jagged fall with a branch
	## or two, bright for a moment. Rebuilt each time, so no two are the same.
	if _bolt == null:
		_bolt = MeshInstance3D.new()
		_bolt.name = "Lightning"
		_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = Color(3.4, 3.2, 3.6)
		m.disable_receive_shadows = true
		_bolt.material_override = m
		add_child(_bolt)
	# Thrown out ahead of whoever is watching: a bolt behind your back is no bolt.
	var bearing := _rng.randf() * TAU
	if follow:
		var forward := -follow.global_transform.basis.z
		bearing = atan2(forward.x, forward.z) + _rng.randf_range(-0.7, 0.7)
	var far := _rng.randf_range(300.0, 700.0)
	var foot := Vector3(sin(bearing) * far, 0.0, cos(bearing) * far)
	var head := foot + Vector3(_rng.randf_range(-60, 60), _rng.randf_range(260, 420), _rng.randf_range(-60, 60))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_eye = follow.global_position if follow else Vector3.ZERO
	_fork(st, head, foot, _rng.randf_range(6.0, 11.0), 7, true)
	_bolt.mesh = st.commit()
	_bolt.position = Vector3(follow.global_position.x, 0.0, follow.global_position.z) if follow else Vector3.ZERO
	_bolt.visible = true
	_bolt_left = _rng.randf_range(0.08, 0.18)


func _fork(st: SurfaceTool, from: Vector3, to: Vector3, width: float, steps: int, main_bolt: bool) -> void:
	## Walk down in jagged steps, laying a ribbon as we go, and throw off a branch.
	var previous := from
	for i in range(1, steps + 1):
		var t := float(i) / steps
		var along := from.lerp(to, t)
		var wander := 1.0 - t
		var next := along + Vector3(_rng.randf_range(-40, 40), 0, _rng.randf_range(-40, 40)) * wander * 0.6
		if i == steps:
			next = to
		# Lay the ribbon across the line of sight, so it reads as a bolt from here.
		var to_eye := (_eye - previous).normalized()
		var side := (next - previous).normalized().cross(to_eye).normalized() * width * (1.0 - t * 0.6)
		for v in [previous - side, previous + side, next + side, previous - side, next + side, next - side]:
			st.add_vertex(v)
		if main_bolt and i == int(steps * 0.45):
			var branch := next + Vector3(_rng.randf_range(-120, 120), -_rng.randf_range(60, 160), _rng.randf_range(-120, 120))
			_fork(st, next, branch, width * 0.5, 3, false)
		previous = next


func set_day(pattern: Dictionary, month: int = -1, day: int = -1) -> void:
	## Give the sky the weather this day was dealt, and the date it belongs to.
	if month > 0:
		month_now = month
		day_now = day
	cover_today = clampf(float(pattern.get("cover", 0.42)), 0.0, 1.0)
	storm_today = bool(pattern.get("storm", false))
	storm_hour = float(pattern.get("storm_hour", 99.0))
	storm_seconds = float(pattern.get("storm_seconds", 40.0))
	_storm_done = false


func start_storm(seconds: float) -> void:
	_storm_target = 1.0
	_storm_hold = seconds


func _build_rain() -> void:
	rain = GPUParticles3D.new()
	rain.name = "Rain"
	# Dense round the camera, where rain is seen at all: past thirty metres a
	# drop is less than a pixel, and the sky's rain curtains carry the distance.
	rain.amount = 26000
	rain.lifetime = 1.0
	rain.visibility_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 60, 60))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(26, 1, 26)
	pm.direction = Vector3(0.5, -1, 0.18)  # driven aslant by the storm wind
	pm.spread = 4.0
	pm.initial_velocity_min = 28.0
	pm.initial_velocity_max = 36.0
	pm.gravity = Vector3(0, -9.8, 0)
	pm.particle_flag_align_y = true        # each streak lies along its own fall
	rain.process_material = pm
	var streak := QuadMesh.new()
	streak.size = Vector2(1.0, 1.0)        # sized in rain.gdshader
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/world/rain.gdshader")
	rain_mat = m
	streak.material = m
	rain.draw_pass_1 = streak
	rain.emitting = false
	add_child(rain)
	if winter:
		_build_snowfall()


## Set before build() in a Region with snow on the ground: what falls is snow.
var winter := false
var snowfall: GPUParticles3D


func _build_snowfall() -> void:
	snowfall = GPUParticles3D.new()
	snowfall.name = "Snowfall"
	snowfall.amount = 9000
	snowfall.lifetime = 9.0
	snowfall.preprocess = 9.0
	snowfall.visibility_aabb = AABB(Vector3(-34, -24, -34), Vector3(68, 40, 68))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(26, 7, 26)
	pm.direction = Vector3(0.45, -1, 0.15)
	pm.spread = 14.0
	pm.initial_velocity_min = 1.1
	pm.initial_velocity_max = 1.9
	pm.gravity = Vector3.ZERO
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.35
	pm.turbulence_noise_scale = 3.0
	snowfall.process_material = pm
	var flake := QuadMesh.new()
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/world/snowfall.gdshader")
	flake.material = m
	snowfall.draw_pass_1 = flake
	snowfall.emitting = false
	add_child(snowfall)


## Where the Corps stood: Council Bluff, on the Missouri.
const LATITUDE := 41.52
const LONGITUDE := -95.92


static func day_of_year(month: int, day: int) -> int:
	const BEFORE := [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334]
	return BEFORE[clampi(month - 1, 0, 11)] + day


static func solar_position(month: int, day: int, hour: float) -> Vector2:
	## The sun's elevation and azimuth in degrees (azimuth 0 = north, 90 = east),
	## by the usual declination-and-hour-angle reckoning. Good to a fraction of a
	## degree, which is far closer than the eye can tell.
	var n := float(day_of_year(month, day))
	var decl := deg_to_rad(23.44 * sin(deg_to_rad(360.0 / 365.0 * (n + 284.0))))
	# Local solar time: the sun is not obliging enough to keep clock time.
	var b := deg_to_rad(360.0 / 365.0 * (n - 81.0))
	var equation := 9.87 * sin(2.0 * b) - 7.53 * cos(b) - 1.5 * sin(b)  # minutes
	var meridian := -90.0  # the centre of this longitude's zone
	var solar_hour := hour + (4.0 * (LONGITUDE - meridian) + equation) / 60.0
	var hour_angle := deg_to_rad(15.0 * (solar_hour - 12.0))
	var lat := deg_to_rad(LATITUDE)
	var sin_el := sin(lat) * sin(decl) + cos(lat) * cos(decl) * cos(hour_angle)
	var elevation := asin(clampf(sin_el, -1.0, 1.0))
	var cos_az := (sin(decl) - sin(elevation) * sin(lat)) / maxf(cos(elevation) * cos(lat), 0.0001)
	var azimuth := acos(clampf(cos_az, -1.0, 1.0))
	if hour_angle > 0.0:
		azimuth = TAU - azimuth  # afternoon: west of south
	return Vector2(rad_to_deg(elevation), rad_to_deg(azimuth))


static func moon_position(month: int, day: int, hour: float, phase: float) -> Vector2:
	## The moon's elevation and azimuth in degrees, taken as the sun's position
	## ``phase`` of a day earlier. That ignores the five degrees its orbit is
	## tipped to the sun's, which nobody standing on a sandbar would notice.
	return solar_position(month, day, fposmod(hour - phase * 24.0, 24.0))


static func moon_direction(position: Vector2) -> Vector3:
	## A unit vector toward the moon, built the way the sun's light is aimed so
	## the two agree.
	return Basis.from_euler(Vector3(deg_to_rad(-position.x), deg_to_rad(180.0 - position.y), 0.0)).z


static func light_hour(month: int, day: int, hour: float) -> float:
	## The hour of the sky's own day (sun up at 5.75, down at 19.5, which its
	## colours are tuned to) that this hour of this date looks like.
	const UP := 5.75
	const DOWN := 19.5
	var half := day_length(month, day) * 0.5
	var b := deg_to_rad(360.0 / 365.0 * (day_of_year(month, day) - 81.0))
	var noon := 12.0 - (4.0 * (LONGITUDE + 90.0) + 9.87 * sin(2.0 * b) - 7.53 * cos(b) - 1.5 * sin(b)) / 60.0
	var rise := noon - half
	var fall := noon + half
	if hour < rise:
		return hour / rise * UP
	if hour > fall:
		return DOWN + (hour - fall) / (24.0 - fall) * (24.0 - DOWN)
	return UP + (hour - rise) / (fall - rise) * (DOWN - UP)


static func day_length(month: int, day: int) -> float:
	## Hours between sunrise and sunset, which is what a season feels like.
	var n := float(day_of_year(month, day))
	var decl := deg_to_rad(23.44 * sin(deg_to_rad(360.0 / 365.0 * (n + 284.0))))
	var lat := deg_to_rad(LATITUDE)
	var cos_h := -tan(lat) * tan(decl)
	if cos_h <= -1.0:
		return 24.0
	if cos_h >= 1.0:
		return 0.0
	return 2.0 * rad_to_deg(acos(cos_h)) / 15.0


static func julian_day(year: int, month: int, day: int) -> float:
	## Julian Day at noon, by the standard civil-calendar formula.
	var y := year
	var m := month
	if m <= 2:
		y -= 1
		m += 12
	var a := int(floor(y / 100.0))
	var b := 2 - a + int(floor(a / 4.0))
	return floor(365.25 * (y + 4716)) + floor(30.6001 * (m + 1)) + day + b - 1524.5


static func moon_phase_for(year: int, month: int, day: int) -> float:
	## 0 and 1 new, 0.5 full. Counted from the new moon of 2000-01-06, which is
	## as true for 1804 as for now: the Corps navigated by these.
	return fposmod((julian_day(year, month, day) - 2451550.1) / 29.530588853, 1.0)


static func meteors_for(month: int, day: int) -> float:
	## Sporadics most nights; the Perseids swell around 12 August.
	var perseid := exp(-pow(float(day) - 12.0, 2.0) / 60.0) if month == 8 else 0.0
	return 0.02 + 0.5 * perseid


static func palette(hour: float) -> Array:
	## Interpolated [zenith, horizon, glow, light colour, light energy, ambient] for ``hour``.
	var h := fposmod(hour, 24.0)
	for i in range(KEYS.size() - 1):
		var a: Array = KEYS[i]
		var b: Array = KEYS[i + 1]
		if h >= a[0] and h <= b[0]:
			var k := smoothstep(0.0, 1.0, (h - a[0]) / max(b[0] - a[0], 0.001))
			return [a[1].lerp(b[1], k), a[2].lerp(b[2], k), a[3].lerp(b[3], k), a[4].lerp(b[4], k), lerpf(a[5], b[5], k), lerpf(a[6], b[6], k)]
	return [KEYS[0][1], KEYS[0][2], KEYS[0][3], KEYS[0][4], KEYS[0][5], KEYS[0][6]]


## Game time, not the wall clock: under Movie Maker (and any slow frame) the
## wall clock runs ahead of the game, and everything timed by it raced.
var _clock := 0.0


func update(hour: float, delta: float) -> void:
	_clock += delta
	# The afternoon storm, if this day was given one, breaks when its hour comes.
	if storm_today and not _storm_done and hour >= storm_hour and hour < storm_hour + 3.0:
		_storm_done = true
		start_storm(storm_seconds)
	# Storm envelope.
	if _storm_hold > 0.0:
		_storm_hold -= delta
		if _storm_hold <= 0.0:
			_storm_target = 0.0
	storm = move_toward(storm, _storm_target, delta / (10.0 if _storm_target > storm else 18.0))
	rain.emitting = storm > 0.25 and not winter
	if snowfall != null:
		# On a heavy grey day it snows a little the whole day through.
		var falling := maxf(storm, clampf((cloud_cover - 0.58) * 2.2, 0.0, 0.5))
		snowfall.emitting = falling > 0.05
		snowfall.amount_ratio = clampf(falling, 0.05, 1.0)
		if follow:
			snowfall.global_position = follow.global_position + Vector3(0, 7, 0)
	rain.amount_ratio = clampf(storm * 1.3, 0.0, 1.0)
	if follow:
		rain.global_position = follow.global_position + Vector3(0, 18, 0)
	_flash = max(0.0, _flash - delta * 3.0)
	if storm > 0.7 and not winter and Weather.own.is_empty() and _rng.randf() < delta * 0.18:
		_flash = 1.0
		_strike()
	_bolt_left = maxf(_bolt_left - delta, 0.0)
	if _bolt:
		_bolt.visible = _bolt_left > 0.0

	# The light is tuned to one day's clock, and the day is as long as the date
	# makes it: fifteen hours in June, nine at Fort Mandan and Fort Clatsop.
	var by_the_clock := hour
	hour = light_hour(month_now, day_now, hour)
	# The sun's bearing is the almanac's: it rises north of east in August and
	# south of east in December, so shadows fall differently by season. Its height
	# keeps to the Day Clock's own arc, which the palette below is tuned to.
	var day_t := clampf((hour - 5.75) / (19.5 - 5.75), -0.15, 1.15)
	var elevation := sin(day_t * PI)
	var is_day := elevation > 0.02
	var pitch := -rad_to_deg(asin(clampf(elevation, -1.0, 1.0))) * 0.95
	var bearing := solar_position(month_now, day_now, by_the_clock).y
	# The moon runs the sun's own path, lagging it by its phase: with the sun at
	# new, opposite it at full, so a full moon rises as the sun goes down. It
	# used to be pinned in one place all night, which was the plainest thing
	# wrong with the night sky.
	var moon := moon_position(month_now, day_now, by_the_clock, moon_phase)
	if is_day:
		sun.rotation_degrees = Vector3(min(pitch, -1.5), 180.0 - bearing, 0.0)
	elif moon.x > 2.0:
		# Moonlight comes from the moon.
		sun.rotation_degrees = Vector3(-maxf(moon.x, 10.0), 180.0 - moon.y, 0.0)
	else:
		# With the moon down, a token light from high in the north-west, so the
		# night is dark rather than black.
		sun.rotation_degrees = Vector3(-40.0, 35.0, 0.0)

	var p := palette(hour)
	var zenith: Color = p[0]
	var horizon: Color = p[1]
	var glow: Color = p[2]
	var light_col: Color = p[3]
	# The air of the place: a dry blue in the mountains, white haze on the prairie.
	var by_day := smoothstep(0.36, 0.8, p[5])
	if air.has("zenith"):
		zenith = zenith.lerp(_c(air["zenith"]), by_day * 0.75)
	if air.has("horizon"):
		horizon = horizon.lerp(_c(air["horizon"]), by_day * 0.75)
	if air.has("sun"):
		light_col = light_col * Color.WHITE.lerp(_c(air["sun"]), by_day)
	var grey := Color(0.36, 0.38, 0.42)
	zenith = zenith.lerp(grey * 0.8 * (0.3 + 0.7 * p[5]), storm * 0.85)
	horizon = horizon.lerp(grey * (0.3 + 0.7 * p[5]), storm * 0.85)
	var night := 1.0 - smoothstep(0.36, 0.8, p[5])  # full night when ambient is at its floor
	# The day's own cloud, thinning a little after dark, and full over in a storm.
	# Worked out once here: the sky, the shadows and the HUD all read this.
	cloud_cover = lerpf(lerpf(cover_today, cover_today * 0.7, night), 1.0, storm)

	sun.light_color = light_col.lerp(Color(0.6, 0.65, 0.75), storm * 0.6)
	sun.light_energy = p[4] * (1.0 - storm * 0.55) + _flash * 1.8
	sun.shadow_opacity = 1.0 - storm * 0.6
	# The highlight the night light lays on the river is the moon's road, and it
	# should be as bright as the moon: a sliver of a crescent laid a white slab
	# down the reach as broad as a full one's. With the moon down the light is
	# only a token fill, which has no business glinting off anything.
	var illum := 0.5 - 0.5 * cos(TAU * moon_phase)
	var moon_spec := illum * 0.7 if moon.x > 2.0 else 0.0
	sun.light_specular = lerpf(1.0, moon_spec, night)
	# Likewise its scatter in the air. The volumetric fog reaches only so far and
	# the sky behind it is not fogged, so at full strength the moonlit air in
	# front of the far bank glowed brighter than the sky, and the cottonwoods
	# stood against it white as if in snow.
	sun.light_volumetric_fog_energy = lerpf(1.0, moon_spec * 0.35, night) * (1.0 - 0.85 * storm)   # and no sun lights a storm from inside

	sky_mat.set_shader_parameter("zenith_color", zenith)
	sky_mat.set_shader_parameter("horizon_color", horizon.lerp(Color.WHITE, _flash * 0.5))
	sky_mat.set_shader_parameter("ground_color", horizon.darkened(0.55))
	sky_mat.set_shader_parameter("glow_color", glow)
	sky_mat.set_shader_parameter("glow_amount", 0.55 if is_day else 0.0)
	sky_mat.set_shader_parameter("sun_color", light_col if is_day else Color.BLACK)
	sky_mat.set_shader_parameter("cloud_darkness", storm)
	sky_mat.set_shader_parameter("cloud_light", Color(1.0, 0.98, 0.95).lerp(glow, 0.35).lerp(Color(0.16, 0.18, 0.26), night))
	sky_mat.set_shader_parameter("cloud_shadow", horizon.lerp(zenith, 0.5).darkened(0.25).lerp(Color(0.04, 0.05, 0.09), night))
	sky_mat.set_shader_parameter("cloud_coverage", cloud_cover)
	sky_mat.set_shader_parameter("star_amount", night * (1.0 - storm))
	# Drawn only while it is above the horizon, and faded in as it clears it.
	sky_mat.set_shader_parameter("moon_amount", night * (1.0 - storm) * smoothstep(-2.0, 4.0, moon.x))
	sky_mat.set_shader_parameter("moon_dir", moon_direction(moon))
	# For the river's moon road: how bright the moon is (its phase, whether it is
	# up, whether it is night at all) and where it stands.
	RenderingServer.global_shader_parameter_set("moon_dir", moon_direction(moon))
	RenderingServer.global_shader_parameter_set("moon_light", night * (1.0 - storm) * smoothstep(-2.0, 4.0, moon.x) * illum)
	sky_mat.set_shader_parameter("moon_phase", moon_phase)
	sky_mat.set_shader_parameter("meteor_rate", meteor_rate * night * (1.0 - storm))

	# Rain takes the colour of the sky behind it rather than glowing white.
	var rc := horizon.lerp(Color(0.8, 0.84, 0.9), 0.35).lerp(Color.WHITE, _flash * 0.6)
	rain_mat.set_shader_parameter("tint", Color(rc, 0.12 + storm * 0.22))
	# Sky colour for materials that fake reflections (the river's sheen); see [shader_globals].
	# Cloud shadows on the land (cloud_shadow.gdshaderinc): gone at night, and under
	# a full overcast the whole land is already in shade.
	var coverage := cloud_cover
	night_amount = night
	# Wind the plants lean into: a breathing prairie breeze, half a gale in a storm.
	var gust := 1.0 + 0.35 * sin(_clock * 0.11) + storm * 2.6
	RenderingServer.global_shader_parameter_set("night_amount", night)
	RenderingServer.global_shader_parameter_set("wind_strength", gust)
	# Ground and plants darken and gleam as the rain soaks in, drying slowly after.
	_wet = move_toward(_wet, clampf(storm * 1.4, 0.0, 1.0), delta / (4.0 if storm > 0.3 else 90.0))
	RenderingServer.global_shader_parameter_set("wetness", _wet)
	RenderingServer.global_shader_parameter_set("cloud_cover", coverage)
	RenderingServer.global_shader_parameter_set("sun_dir", sun.global_transform.basis.z)
	RenderingServer.global_shader_parameter_set("cloud_shadow_strength", 0.55 * smoothstep(0.02, 0.2, elevation) * (1.0 - smoothstep(0.3, 0.8, storm)))
	RenderingServer.global_shader_parameter_set("sky_horizon", horizon.lerp(zenith, 0.3))
	RenderingServer.global_shader_parameter_set("sky_zenith", zenith)  # the river's reflections, looking up
	# A storm drains the colour out of the land and flattens it.
	# It is gloom, not night: faces can still be read across a council.
	env.tonemap_exposure = 1.05 + storm * 0.95 * (1.0 - night)
	# Moonlight drains colour (scotopic vision), so warm grass doesn't glow olive at night.
	env.adjustment_saturation = lerpf(lerpf(1.08 * float(air.get("colour", 1.0)), 0.72, storm), 0.5, night)
	# With the sun on the horizon nothing falls on the ground but the sky, and a
	# pink sky over black ground is not what anybody sees at that hour.
	var low := smoothstep(3.9, 4.8, hour) * (1.0 - smoothstep(6.0, 7.2, hour)) + smoothstep(18.9, 19.6, hour) * (1.0 - smoothstep(20.1, 21.0, hour))
	env.ambient_light_energy = (p[5] + 1.5 * low + 0.2 * night) * (1.0 - storm * 0.1)
	# A night sky lights nothing, so some of the light then is a plain blue of its
	# own: enough to tell who is speaking.
	env.ambient_light_color = Color(0.36, 0.43, 0.62)
	env.ambient_light_sky_contribution = 1.0 - 0.45 * night
	# Haze by day is grey with a little warmth from the dust, not the sky's blue:
	# blue laid over a cured, straw-gold prairie mixes to mint, and every hill
	# past the near field went a cool green. Low suns keep the horizon's colour,
	# which is what puts the gold into a sunset haze.
	var haze_grey := Color(horizon.get_luminance(), horizon.get_luminance(), horizon.get_luminance()) * Color(1.04, 1.0, 0.94)
	env.fog_light_color = horizon.lerp(haze_grey, 0.6 * smoothstep(0.15, 0.4, elevation))
	# Air you can see across the plains: hills two kilometres off sit half in the
	# sky's colour. Thinner, and the far country stood as sharp and green as the
	# near, flattening every vista into one plane.
	env.fog_density = 0.0010 * float(air.get("haze", 1.0)) + storm * 0.006
	# Morning haze pooling in the bottomland.
	haze = clampf(1.0 - absf(hour - 6.8) / 2.2, 0.0, 1.0)
	# Mist on the river itself: the water is warmer than the air over it at first
	# light, so it steams. A wind tears it apart and rain never lets it form.
	river_mist = haze * haze * (1.0 - storm) * (1.0 - smoothstep(1.4, 3.0, gust))
	RenderingServer.global_shader_parameter_set("river_mist", river_mist)
	env.fog_height = 3.0
	env.fog_height_density = 0.04 * haze
	# Air thick enough to show shafts at the low sun, clearing through the day.
	var low_sun := 1.0 - smoothstep(0.1, 0.45, elevation) if is_day else 0.3 * (1.0 - night)
	env.volumetric_fog_density = 0.0012 + 0.004 * low_sun + 0.006 * haze + storm * 0.012
