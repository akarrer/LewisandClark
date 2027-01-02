class_name Camp
extends Node3D
## The Corps' camp above the landing: a fire ring with a kettle on its tripod,
## canvas tents, bedrolls, the cargo put ashore in kegs and crates, a drying rack
## and a woodpile. Built procedurally until the commissioned props (ADR-0008);
## the live night camp of the title screen is this scene at dusk.

const CANVAS := Color(0.80, 0.76, 0.66)
const WOOD := Color(0.48, 0.34, 0.20)
const ROPE := Color(0.42, 0.35, 0.24)
const IRON := Color(0.17, 0.16, 0.15)

## Who is about the camp, and what they are doing (animation names are the
## Universal Animation Library's). Applied in _ready, once they are in the tree.
const CAMP_WORK := [
	{"key": "camp_fire", "name": "Pvt. Bratton", "coat": Color(0.38, 0.34, 0.28), "hat": false,
		"anim": "Fixing_Kneeling", "pos": Vector3(0.0, 0.0, 1.45), "face": Vector3.ZERO},
	{"key": "camp_sit1", "name": "Pvt. Gibson", "coat": Color(0.33, 0.33, 0.36), "hat": true,
		"anim": "Sitting_Talking", "pos": Vector3(-2.7, 0.0, 1.5), "face": Vector3(0, 0, 0.2)},
	{"key": "camp_sit2", "name": "Pvt. Whitehouse", "coat": Color(0.44, 0.38, 0.30), "hat": true,
		"anim": "Sitting_Idle", "pos": Vector3(2.7, 0.0, 1.5), "face": Vector3(0, 0, 0.2)},
	{"key": "camp_rack", "name": "Pvt. Werner", "coat": Color(0.36, 0.30, 0.24), "hat": false,
		"anim": "Idle_Talking", "pos": Vector3(4.0, 0.0, 3.4), "face": Vector3(5.2, 0, 2.4)},
	{"key": "camp_watch", "name": "Pvt. Colter", "coat": Color(0.30, 0.34, 0.42), "hat": true,
		"anim": "Idle", "pos": Vector3(6.4, 0.0, -3.4), "face": Vector3(14.0, 0, -12.0)},
]

var fire_light: OmniLight3D
## Set from main each frame: 0 by day, 1 in the dark.
var night := 0.0
## Log walls close round a fire throw it back.
var within := 1.0
var _moths: GPUParticles3D
var _flames: GPUParticles3D
var _rng := RandomNumberGenerator.new()
var _men: Array[Dictionary] = []
var fiddler: CorpsFigure


static func pitch(terrain: Terrain) -> Camp:
	## On dry ground a little back from the water, facing the river.
	var c := Camp.new()
	c.name = "Camp"
	c._rng.seed = 1804
	var here: Vector3 = terrain.points["camp"]
	var to_water := terrain.toward_river(here.x, here.z)
	c.position = here
	c.rotation.y = atan2(-to_water.x, -to_water.z)  # the fire faces the river
	c._build(terrain, here)
	return c


static func hearth(terrain: Terrain, spec: Dictionary) -> Camp:
	## The fire on a fort's parade: no tents, one log to sit on, one man sitting
	## on it and one feeding it. "at", "log" and "fiddler" are metres from the
	## camp, and from the fire.
	var c := Camp.new()
	c.name = "Camp"
	c._rng.seed = 1805
	c.within = 0.7
	var at: Array = spec["at"]
	var camp: Vector3 = terrain.points["camp"]
	c.position = terrain.on_ground(camp.x + float(at[0]), camp.z + float(at[1]))
	c._build_fire()
	var seat: Array = spec["log"]
	var place := Vector3(float(seat[0]), 0.0, float(seat[1]))
	var bench := Props.cylinder(0.26, 2.2, WOOD.darkened(0.22), place + Vector3(0, 0.26, 0))
	bench.rotation = Vector3(0, atan2(place.x, place.z), PI / 2.0)
	c.add_child(bench)
	c._post_man(CAMP_WORK.filter(func(w): return w["key"] == "camp_sit1")[0], place * 1.03)
	c._post_man(CAMP_WORK.filter(func(w): return w["anim"] == "Fixing_Kneeling")[0], Vector3(-place.z, 0, place.x).normalized() * 1.25)
	var by: Array = spec["fiddler"]
	c._post_fiddler(Vector3(float(by[0]), 0.0, float(by[1])))
	return c


func _build(terrain: Terrain, here: Vector3) -> void:
	_build_fire()
	# Two tents set back from the fire, and bedrolls closer in.
	for i in 2:
		var tent := _tent()
		tent.position = Vector3(-4.5 + i * 9.0, 0, -5.0 - i * 1.2)
		tent.rotation.y = deg_to_rad(_rng.randf_range(-14.0, 14.0)) + (0.25 if i == 0 else -0.25)
		add_child(tent)
		_solid(tent, Vector3(2.9, 1.4, 1.7), Vector3(0, 0.7, 0))
	# Bedrolls laid out under the tents, two or three to a tent.
	for i in 5:
		var roll := Props.cylinder(0.2, 1.7, CANVAS.darkened(0.15), Vector3.ZERO)
		roll.rotation_degrees = Vector3(0, _rng.randf_range(-6, 6), 90)
		var tent_x := -4.5 if i < 3 else 4.5
		var slot := i if i < 3 else i - 3
		roll.position = Vector3(tent_x + (slot - 1) * 0.62, 0.2, (-5.0 if i < 3 else -6.2) + _rng.randf_range(-0.2, 0.2))
		add_child(roll)
	# Two logs drawn up to the fire to sit on.
	for side in [-1.0, 1.0]:
		var bench := Props.cylinder(0.26, 2.6, WOOD.darkened(0.22), Vector3(side * 2.7, 0.26, 1.1))
		bench.rotation_degrees = Vector3(0, 12.0 * side, 90)
		add_child(bench)
	# Cargo ashore: kegs and crates stacked clear of the tide line.
	for i in 6:
		var keg := Props.cylinder(0.32, 0.72, WOOD.darkened(0.1), Vector3.ZERO)
		keg.position = Vector3(3.2 + (i % 3) * 0.75, 0.36 + (0.72 if i >= 3 else 0.0), -2.6 + floor(i / 3.0) * 0.1)
		add_child(keg)
		for band in [-0.2, 0.2]:
			var hoop := Props.cylinder(0.335, 0.07, IRON, keg.position + Vector3(0, band, 0))
			add_child(hoop)
	for i in 4:
		var crate := Props.box(Vector3(0.8, 0.55, 0.6), WOOD.lightened(0.05), Vector3(-3.4 - (i % 2) * 0.9, 0.28 + (0.55 if i >= 2 else 0.0), -2.2))
		crate.rotation_degrees.y = _rng.randf_range(-12, 12)
		add_child(crate)
	_solid(self, Vector3(2.2, 1.4, 0.8), Vector3(3.95, 0.7, -2.55))
	_solid(self, Vector3(1.8, 1.1, 0.8), Vector3(-3.85, 0.55, -2.2))
	_post_men(terrain)
	add_child(_stacked_arms())
	# A rack of drying meat, and the woodpile.
	add_child(_rack())
	for i in 9:
		var log_ := Props.cylinder(0.09, _rng.randf_range(0.9, 1.3), WOOD.darkened(0.25), Vector3(-1.6 + (i % 3) * 0.2, 0.09 + floor(i / 3.0) * 0.18, 3.6 + (i % 3) * 0.05))
		log_.rotation_degrees = Vector3(0, 90 + _rng.randf_range(-6, 6), 90)
		add_child(log_)


func _post_men(terrain: Terrain) -> void:
	## The men not walking with the Leader: feeding the fire, sitting at it,
	## working the rack, standing watch over the boats.
	for w in CAMP_WORK:
		_post_man(w, w["pos"])
	_post_fiddler(Vector3(2.35, 0.0, -1.45))


func _post_man(w: Dictionary, at: Vector3) -> void:
	var man := CorpsFigure.new()
	man.name = str(w["key"])
	man.setup(str(w["key"]), str(w["name"]), w["coat"], bool(w["hat"]))
	man.position = at
	# Only the sentry has his rifle on him; the rest are stacked by the fire.
	man.unarmed = str(w["key"]) != "camp_watch"
	var face: Vector3 = w["face"] if at == w["pos"] else Vector3.ZERO
	man.rotation.y = atan2(face.x - man.position.x, face.z - man.position.z)
	add_child(man)
	_men.append({"node": man, "anim": str(w["anim"])})


func _post_fiddler(at: Vector3) -> void:
	# Cruzatte comes to the fire when the work is done, and brings it with him.
	fiddler = CorpsFigure.new()
	fiddler.name = "cruzatte"
	fiddler.setup("cruzatte", "Pvt. Cruzatte", Color(0.34, 0.22, 0.18), true)
	fiddler.unarmed = true
	fiddler.position = at
	fiddler.rotation.y = atan2(at.x, at.z)   # the model looks back along its own z
	fiddler.visible = false
	add_child(fiddler)
	_men.append({"node": fiddler, "anim": "Idle"})


func _stacked_arms() -> Node3D:
	## Four rifles leaned together, muzzles up, as men stack them off duty.
	var stack := Node3D.new()
	stack.name = "StackedArms"
	stack.position = Vector3(-4.4, 0.0, 0.2)
	for i in 4:
		var rifle := MeshInstance3D.new()
		rifle.mesh = LongRifle.build()
		var a := TAU * i / 4.0 + 0.3
		var foot := Vector3(cos(a), 0.0, sin(a)) * 0.40
		var along := (Vector3(cos(a + 0.5), 0.0, sin(a + 0.5)) * 0.03 + Vector3(0, 1.22, 0) - foot).normalized()
		var side := along.cross(foot.normalized()).normalized()
		rifle.transform = Transform3D(Basis(side, along, side.cross(along)), foot)
		stack.add_child(rifle)
	return stack


static func _solid(on: Node3D, size: Vector3, at: Vector3) -> void:
	## Nobody walks through the canvas, the kegs or the fire.
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	body.add_child(shape)
	on.add_child(body)


func beside_the_fire() -> Vector3:
	## Where he comes to sit: this side of it, clear of the men who are there.
	return to_global(Vector3(1.5, 0, 4.4))


func _build_fire() -> void:
	_solid(self, Vector3(1.1, 1.0, 1.1), Vector3(0, 0.5, 0))
	## A ring of stones, burnt logs, flame and ember particles, and the light they throw.
	for i in 9:
		var a := TAU * i / 9.0
		var stone := Props.box(Vector3(0.26, 0.2, 0.22), Color(0.34, 0.32, 0.30), Vector3(cos(a) * 0.72, 0.08, sin(a) * 0.72))
		stone.rotation_degrees.y = rad_to_deg(a)
		add_child(stone)
	for i in 3:
		var a := TAU * i / 3.0 + 0.4
		var burnt := Props.cylinder(0.075, 1.0, Color(0.16, 0.13, 0.11), Vector3(cos(a) * 0.2, 0.12, sin(a) * 0.2))
		burnt.rotation_degrees = Vector3(72, rad_to_deg(a), 0)
		add_child(burnt)
	# The kettle on its tripod.
	for i in 3:
		var a := TAU * i / 3.0 + 0.9
		var pole := Props.cylinder(0.035, 2.0, WOOD.darkened(0.3), Vector3(cos(a) * 0.62, 0.95, sin(a) * 0.62))
		pole.rotation_degrees = Vector3(rad_to_deg(atan2(0.62, 1.9)) * cos(a), 0, -rad_to_deg(atan2(0.62, 1.9)) * sin(a))
		add_child(pole)
	var kettle := Props.cylinder(0.26, 0.34, IRON.lightened(0.08), Vector3(0, 0.95, 0), 0.22)
	add_child(kettle)
	add_child(Props.cylinder(0.01, 0.75, IRON, Vector3(0, 1.5, 0)))  # the chain

	_flames = GPUParticles3D.new()
	_flames.name = "Flames"
	_flames.amount = 90
	_flames.lifetime = 1.1
	_flames.position = Vector3(0, 0.1, 0)
	_flames.visibility_aabb = AABB(Vector3(-1.5, 0, -1.5), Vector3(3, 4, 3))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.26
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 12.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 1.6
	pm.gravity = Vector3(0, 0.7, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.2
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	ramp.colors = PackedColorArray([Color(1.0, 0.85, 0.35, 1.0), Color(1.0, 0.42, 0.10, 0.8), Color(0.25, 0.12, 0.08, 0.0)])
	var ramp_tex := GradientTexture1D.new()
	ramp_tex.gradient = ramp
	pm.color_ramp = ramp_tex
	_flames.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.26, 0.4)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fm.vertex_color_use_as_albedo = true
	fm.albedo_color = Color(1.15, 0.8, 0.45)
	fm.disable_receive_shadows = true
	fm.albedo_texture = Props.puff_texture()
	quad.material = fm
	_flames.draw_pass_1 = quad
	add_child(_flames)

	# Smoke drifting up off the fire.
	var smoke := GPUParticles3D.new()
	smoke.name = "Smoke"
	smoke.amount = 26
	smoke.lifetime = 5.0
	smoke.preprocess = 5.0
	smoke.position = Vector3(0, 1.1, 0)
	smoke.visibility_aabb = AABB(Vector3(-3, 0, -3), Vector3(6, 10, 6))
	var sp := ParticleProcessMaterial.new()
	sp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	sp.emission_sphere_radius = 0.2
	sp.direction = Vector3(0.35, 1, 0.1)
	sp.spread = 14.0
	sp.initial_velocity_min = 0.7
	sp.initial_velocity_max = 1.2
	sp.gravity = Vector3(0.4, 0.25, 0.1)
	sp.scale_min = 0.5
	sp.scale_max = 1.3
	var sramp := Gradient.new()
	sramp.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	sramp.colors = PackedColorArray([Color(0.45, 0.42, 0.40, 0.0), Color(0.5, 0.48, 0.46, 0.16), Color(0.6, 0.6, 0.6, 0.0)])
	var stex := GradientTexture1D.new()
	stex.gradient = sramp
	sp.color_ramp = stex
	smoke.process_material = sp
	var squad := QuadMesh.new()
	squad.size = Vector2(1.1, 1.1)
	var sm := StandardMaterial3D.new()
	# Lit, not unshaded: smoke should be dark at night and glow by the fire.
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	sm.disable_receive_shadows = true
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.vertex_color_use_as_albedo = true
	sm.albedo_texture = Props.puff_texture()
	squad.material = sm
	smoke.draw_pass_1 = squad
	add_child(smoke)

	# Moths and midges, drawn to the fire once it is dark.
	_moths = GPUParticles3D.new()
	_moths.name = "Moths"
	_moths.amount = 22
	_moths.lifetime = 6.0
	_moths.preprocess = 3.0
	_moths.position = Vector3(0, 1.1, 0)
	_moths.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 5, 6))
	_moths.emitting = false
	var mp := ParticleProcessMaterial.new()
	mp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	mp.emission_sphere_radius = 1.6
	mp.direction = Vector3(0, 0.2, 0)
	mp.spread = 180.0
	mp.initial_velocity_min = 0.3
	mp.initial_velocity_max = 0.9
	mp.gravity = Vector3.ZERO
	mp.damping_min = 0.4
	mp.damping_max = 1.0
	mp.turbulence_enabled = true
	mp.turbulence_noise_strength = 2.4
	mp.turbulence_noise_scale = 3.0
	mp.scale_min = 0.5
	mp.scale_max = 1.1
	_moths.process_material = mp
	var moth := QuadMesh.new()
	moth.size = Vector2(0.034, 0.030)
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mm.albedo_color = Color(0.72, 0.66, 0.52)
	mm.albedo_texture = Props.puff_texture()
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mm.disable_receive_shadows = true
	moth.material = mm
	_moths.draw_pass_1 = moth
	add_child(_moths)

	fire_light = OmniLight3D.new()
	fire_light.name = "FireLight"
	fire_light.position = Vector3(0, 0.8, 0)
	fire_light.light_color = Color(1.0, 0.62, 0.28)
	# A fire for forty-five men lights the tents and the faces round it and
	# throws a glow well out into the grass. At 16 m with the default falloff it
	# lit a ring a few paces wide and left the camp a black field at night.
	fire_light.omni_range = 26.0
	# A gentle falloff: as far into the grass as before, and a man two paces off
	# is lit by it and not bleached.
	fire_light.omni_attenuation = 0.35
	fire_light.light_energy = 4.4
	fire_light.shadow_enabled = true
	add_child(fire_light)


func _ready() -> void:
	# Their animations can only start once they are in the tree, and each man
	# starts at his own point in the cycle so they are not in time with each other.
	fiddler.give_fiddle()
	for m in _men:
		var man: CorpsFigure = m["node"]
		var clip := str(m["anim"])
		# Work clips are one-shots in the library; at camp they go round and round.
		var a: Animation = man.anim.get_animation(clip)
		if a:
			a.loop_mode = Animation.LOOP_LINEAR
		man.play(clip, 0.0)
		if man.anim.has_animation(str(m["anim"])):
			man.anim.seek(man.phase * man.anim.current_animation_length, true)
			man.anim.speed_scale = randf_range(0.85, 1.1)


## Game time, not the wall clock: under Movie Maker (and any slow frame) the
## wall clock runs ahead of the game, and everything timed by it raced.
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta
	# The fire breathes: the light flickers with the flames.
	var t := _clock
	# Strong enough to carry across the camp after dark; by day it is a fire in
	# the sun, and at full strength it stained the noon grass orange.
	var strength := lerpf(0.65, 4.4, clampf(night, 0.0, 1.0)) * within
	fire_light.light_energy = strength * (1.0 + sin(t * 7.3) * 0.13 + sin(t * 2.1) * 0.09)
	_moths.emitting = night > 0.4


static var _canvas: ShaderMaterial


static func _canvas_mat() -> ShaderMaterial:
	## One material for every tent panel (canvas.gdshader).
	if _canvas == null:
		_canvas = ShaderMaterial.new()
		_canvas.shader = load("res://scripts/world/canvas.gdshader")
	return _canvas


func _tent() -> Node3D:
	## A canvas A-frame over a ridge pole, pegged down.
	var tent := Node3D.new()
	var length := 2.9
	var half := 1.15
	var height := 1.5
	var slant := sqrt(half * half + height * height)
	# Each panel runs from the ridge down to its eave: rotate about X so the
	# panel's +Z lies along (0, -height, ±half).
	var pitch_deg := rad_to_deg(atan2(height, half))
	for side in [-1.0, 1.0]:
		var panel := Props.box(Vector3(length, 0.04, slant), CANVAS, Vector3(0, height * 0.5, side * half * 0.5))
		panel.material_override = _canvas_mat()
		panel.rotation_degrees.x = pitch_deg if side > 0.0 else 180.0 - pitch_deg
		tent.add_child(panel)
	# The ridge pole lies along the tent (cylinders are built along Y).
	var ridge := Props.cylinder(0.045, length + 0.5, WOOD.darkened(0.2), Vector3(0, height, 0))
	ridge.rotation_degrees.z = 90.0
	tent.add_child(ridge)
	for x in [-1.0, 1.0]:
		tent.add_child(Props.cylinder(0.04, height, WOOD.darkened(0.2), Vector3(x * length * 0.5, height * 0.5, 0)))
		for side in [-1.0, 1.0]:
			var peg := Vector3(x * (length * 0.5 + 0.5), 0.0, side * (half + 0.55))
			tent.add_child(Props.cylinder(0.025, 0.3, WOOD.darkened(0.35), peg + Vector3(0, 0.15, 0)))
			tent.add_child(Camp._guy(Vector3(x * length * 0.5, height + 0.02, 0), peg + Vector3(0, 0.22, 0)))
	return tent


func _rack() -> Node3D:
	## Two forked uprights and a cross pole hung with strips of meat.
	var rack := Node3D.new()
	rack.position = Vector3(5.2, 0, 2.4)
	for x in [-1.0, 1.0]:
		rack.add_child(Props.cylinder(0.05, 1.6, WOOD.darkened(0.2), Vector3(x * 1.1, 0.8, 0)))
	var bar := Props.cylinder(0.04, 2.4, WOOD.darkened(0.2), Vector3(0, 1.55, 0))
	bar.rotation_degrees.z = 90.0
	rack.add_child(bar)
	for i in 7:
		var strip := Props.box(Vector3(0.1, 0.44, 0.02), Color(0.45, 0.19, 0.14), Vector3(-0.9 + i * 0.3, 1.3, 0))
		strip.rotation_degrees.y = _rng.randf_range(-16, 16)
		rack.add_child(strip)
	return rack


static func _guy(a: Vector3, b: Vector3) -> MeshInstance3D:
	var mi := Props.cylinder(0.008, a.distance_to(b), ROPE)
	var dir := (b - a).normalized()
	var up := Vector3.FORWARD if absf(dir.y) > 0.99 else Vector3.UP
	mi.transform = Transform3D(Basis.looking_at(dir, up) * Basis(Vector3.RIGHT, -PI / 2.0), (a + b) / 2.0)
	return mi
