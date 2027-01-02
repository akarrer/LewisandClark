class_name CorpsFigure
extends CharacterBody3D
## A walking member of the Corps: the Quaternius mannequin (placeholder until the
## commissioned characters), tinted per person, with locomotion animations that
## follow the body's ground speed.

const LIBRARY := "res://assets/third_party/animation/universal_animation_library_standard/Animation Library[Standard]/Godot/AnimationLibrary_Godot_Standard.glb"
const GRAVITY := 18.0

var key := ""
var display_name := ""
var coat := Color(0.3, 0.35, 0.5)
var hat := true
var model: Node3D
var anim: AnimationPlayer
var _current_anim := ""
var _face_dir := Vector3.FORWARD

## Each person's own way of moving, fixed per key (see _init_gait): stride length
## sets cadence (long legs step slower), height scales the body, phase keeps
## their walk cycle out of step with everyone else's.
var stride := 1.0
var height := 1.0
var girth := 1.0   # spare or thickset
var phase := 0.0
var gait_rng := RandomNumberGenerator.new()
## Fits the animation to his speed and the ground (see Gait).
var gait: Gait
var hands: RelaxedHands
## Build overrides: York was described as a tall, strongly built man.
const BUILDS := {"york": {"height": 1.07, "stride": 1.1, "girth": 1.06}, "lewis": {"height": 1.02, "girth": 0.98}, "clark": {"girth": 1.03}}

## Period dress per person for outfit.gdshader (placeholder until commissioned models).
## Unlisted keys get the enlisted man's kit in their own coat colour.
const OUTFITS := {
	"lewis": {"cut": "coat", "cocked": true, "hair": Color(0.36, 0.25, 0.15), "coat": Color(0.13, 0.17, 0.30), "facing": Color(0.55, 0.13, 0.11), "breeches": Color(0.72, 0.64, 0.46), "legs": Color(0.10, 0.08, 0.07)},
	"clark": {"hair": Color(0.55, 0.26, 0.12), "facing": Color(0.30, 0.22, 0.14), "waistcoat": Color(0.70, 0.62, 0.48), "legs": Color(0.36, 0.27, 0.18), "skin": Color(0.84, 0.64, 0.52)},
	"york": {"queue": false, "hair": Color(0.08, 0.06, 0.05), "facing": Color(0.22, 0.17, 0.13), "breeches": Color(0.34, 0.30, 0.24), "legs": Color(0.24, 0.18, 0.13), "skin": Color(0.36, 0.24, 0.175)},
	"drouillard": {"hair": Color(0.07, 0.06, 0.05), "facing": Color(0.52, 0.40, 0.27), "waistcoat": null, "breeches": Color(0.50, 0.40, 0.27), "legs": Color(0.46, 0.36, 0.24), "skin": Color(0.62, 0.45, 0.33)},
	# A French trader living among the Oto: a trade coat gone brown, leggings.
	"trader": {"cut": "coat", "queue": false, "hair": Color(0.20, 0.14, 0.09), "coat": Color(0.36, 0.27, 0.18), "facing": Color(0.30, 0.22, 0.15), "waistcoat": null, "breeches": Color(0.46, 0.37, 0.25), "legs": Color(0.42, 0.33, 0.22), "skin": Color(0.78, 0.58, 0.45)},
	# The Nations, each from what was written of them (docs/research/dress-of-the-nations.md).
	# A key like "oto_3" is the third of the Oto; see _nation_dress for what varies.
	"oto": {"cut": "clout", "kit": false, "queue": false, "waistcoat": null, "stock": null, "hair": Color(0.045, 0.040, 0.040), "skin": Color(0.60, 0.42, 0.30)},
	"yankton": {"cut": "clout", "kit": false, "queue": false, "waistcoat": null, "stock": null, "hair": Color(0.045, 0.040, 0.040), "skin": Color(0.58, 0.40, 0.29)},
	"teton": {"cut": "clout", "kit": false, "queue": false, "waistcoat": null, "stock": null, "hair": Color(0.045, 0.040, 0.040), "skin": Color(0.57, 0.39, 0.28)},
	"mandan": {"cut": "skins", "kit": false, "queue": false, "waistcoat": null, "stock": null, "hair": Color(0.045, 0.040, 0.040), "skin": Color(0.63, 0.45, 0.33)},
	"shoshone": {"cut": "skins", "kit": false, "queue": false, "waistcoat": null, "stock": null, "hair": Color(0.045, 0.040, 0.040), "skin": Color(0.60, 0.43, 0.31)},
	"nimiipuu": {"cut": "skins", "kit": false, "queue": false, "waistcoat": null, "stock": null, "hair": Color(0.045, 0.040, 0.040), "skin": Color(0.62, 0.44, 0.32)},
	"clatsop": {"cut": "robe", "kit": false, "queue": false, "waistcoat": null, "stock": null, "hair": Color(0.055, 0.045, 0.040), "skin": Color(0.66, 0.48, 0.36)},
	# Hired at the fort in November 1804: a trader of the Hidatsa towns, in a blanket coat.
	"charbonneau": {"cut": "capote", "queue": false, "hair": Color(0.25, 0.20, 0.16), "coat": Color(0.62, 0.56, 0.45), "facing": Color(0.17, 0.20, 0.30), "waistcoat": null, "breeches": Color(0.46, 0.37, 0.25), "legs": Color(0.42, 0.33, 0.22), "skin": Color(0.74, 0.54, 0.41)},
}


## The Nations whose dress is known here: a key "<nation>_<n>" is a man of one.
## The Nez Perce go by their own name for themselves.
const NATIONS := ["oto", "yankton", "teton", "mandan", "shoshone", "nimiipuu", "clatsop"]

## Winter: the men in blanket coats, caps and mittens (main.gd, from the Region's snow).
static var winter := false
## The country they walk on, for the water in it. Nobody here could swim it.
static var country: Terrain
const CHEST := 1.1       # metres of water he will go no deeper than
var in_water := 0.0      # how deep he stands
const BLANKETS := [Color(0.74, 0.70, 0.60), Color(0.62, 0.58, 0.50), Color(0.19, 0.23, 0.32), Color(0.36, 0.35, 0.34), Color(0.50, 0.44, 0.34), Color(0.36, 0.17, 0.13)]


func woman() -> bool:
	return key == "sacagawea" or key.contains("_woman")


func _wintry() -> bool:
	return winter and nation() == "" and not OUTFITS.get(key, {}).has("cut")


func nation() -> String:
	## One of NATIONS, or "" for anyone who is not of a Nation.
	var who := "mandan" if key == "sacagawea" else key.get_slice("_", 0)
	return who if who in NATIONS else ""


func _pick(what: String, choices: Array) -> Variant:
	return choices[absi(hash(key + what)) % choices.size()]


func _of(what: String, choices: Array) -> Variant:
	## As _pick, but with the number last in the hash: a string hash taken by threes sees nothing else.
	return choices[absi(hash(what + key)) % choices.size()]


func _nation_dress() -> Dictionary:
	## Breechcloth, leggings and moccasins for all; for most a buffalo robe. The
	## Oto wore their hair long and uncut and all used paint; the Yankton came in
	## robes of different colours, with quills, feathers and bear claws.
	var of := nation()
	var d: Dictionary = OUTFITS[of].duplicate()
	var skin: Color = d["skin"]
	d["skin"] = skin.lightened(0.07) if _pick("skin", [0, 1]) == 1 else skin
	d["coat"] = _pick("clout", [Color(0.46, 0.13, 0.10), Color(0.16, 0.21, 0.33), Color(0.60, 0.48, 0.33)])
	d["breeches"] = _pick("leggings", [Color(0.66, 0.53, 0.37), Color(0.58, 0.45, 0.30), Color(0.72, 0.61, 0.45)])
	d["legs"] = d["breeches"]
	d["cut"] = "robe" if absi(hash(key + "robe")) % 10 < (6 if of == "oto" else 9) else "clout"
	d["robe"] = _pick("robe colour", [Color(0.70, 0.58, 0.42), Color(0.78, 0.70, 0.56), Color(0.52, 0.34, 0.22), Color(0.60, 0.30, 0.20)])
	d["paint"] = _pick("paint", [0, 1, 1]) if of == "oto" else _pick("paint", [0, 0, 1, 2])
	d["claws"] = of == "yankton" and absi(hash(key + "claws")) % 3 == 0
	d["feathers"] = (absi(hash(key + "feathers")) % 3) if of == "yankton" else 0
	d["soldier"] = false
	if of == "teton":
		# Shaven but for a tuft worn in plaits, painted with grease and coal, in
		# robes dressed white. The camp's officers wore the skins of ravens.
		d["cut"] = "robe" if absi(hash(key + "robe")) % 10 < 7 else "clout"
		d["robe"] = _pick("robe colour", [Color(0.88, 0.83, 0.72), Color(0.84, 0.78, 0.66), Color(0.80, 0.74, 0.63)])
		d["paint"] = _pick("paint", [0, 3, 3])
		d["soldier"] = absi(hash(key + "soldier")) % 6 == 0
		d["feathers"] = 0 if d["soldier"] else absi(hash(key + "feathers")) % 2
		d["polecat"] = not d["soldier"] and absi(hash(key + "polecat")) % 3 == 0
		if d["soldier"]:
			d["cut"] = "clout"
	if winter and not of in ["mandan", "shoshone", "nimiipuu", "clatsop"]:
		# Nobody goes bare to the waist in February.
		d["coat"] = (d["breeches"] as Color).darkened(0.06)
		d["facing"] = (d["coat"] as Color).darkened(0.15)
		d["cut"] = "skins" if d["soldier"] else "skins_robe"
	if woman() and of in ["oto", "yankton", "teton"]:
		# A long dress of skins, leggings to the knee, and for some the robe.
		var hide: Color = _of("tan", [Color(0.72, 0.61, 0.45), Color(0.64, 0.51, 0.36), Color(0.79, 0.70, 0.55)])
		d["coat"] = hide
		d["facing"] = hide.darkened(0.15)
		d["breeches"] = hide.darkened(0.10)
		d["legs"] = hide.darkened(0.16)
		d["cut"] = "dress_robe" if winter or absi(hash("robe" + key)) % 3 == 0 else "dress"
		d["paint"] = 0
		d["feathers"] = 0
		for what in ["claws", "soldier", "polecat"]:
			d[what] = false
	if of == "mandan":
		# A skin shirt and leggings, and in winter a robe over them. Women in a
		# long dress of two skins, the top of it turned down and fringed.
		var tan: Color = _pick("tan", [Color(0.62, 0.49, 0.33), Color(0.55, 0.42, 0.28), Color(0.70, 0.59, 0.43)])
		d["coat"] = tan
		d["facing"] = tan.darkened(0.15)
		d["breeches"] = tan.darkened(0.10)
		d["legs"] = tan.darkened(0.16)
		d["cut"] = "skins_robe" if winter or _pick("robe", [0, 1]) == 1 else "skins"
		d["robe"] = _pick("robe colour", [Color(0.78, 0.70, 0.56), Color(0.70, 0.58, 0.42), Color(0.52, 0.34, 0.22), Color(0.84, 0.78, 0.66)])
		d["paint"] = _pick("paint", [0, 0, 1])
		d["feathers"] = absi(hash(key + "feathers")) % 2
		d["claws"] = false
		# One in ten or twelve has hair of a silver grey from childhood (Catlin).
		if absi(hash("silver" + key)) % 11 == 0:
			d["hair"] = Color(0.50, 0.49, 0.48)
		if woman():
			d["cut"] = "dress_robe" if absi(hash(key + "robe")) % 3 > 0 and key != "sacagawea" else "dress"
			d["feathers"] = 0
			d["claws"] = false
			d["paint"] = 0
		if key == "sacagawea":
			d["coat"] = Color(0.72, 0.60, 0.43)
			d["hair"] = Color(0.05, 0.04, 0.04)
			d["skin"] = Color(0.66, 0.47, 0.35)
	if of == "clatsop":
		# A small robe of fur tied across the breast, a hat of cedar bark and
		# beargrass, and bare legs in any weather. Women the robe and a skirt of
		# shredded cedar bark to the knee. What the game covers that they did not
		# is its own choice, and noted in the research.
		var bare: Color = OUTFITS["clatsop"]["skin"]
		var mat_brown: Color = _of("tan", [Color(0.42, 0.31, 0.21), Color(0.50, 0.38, 0.25), Color(0.36, 0.27, 0.20)])
		d["coat"] = mat_brown
		d["facing"] = mat_brown.darkened(0.2)
		d["breeches"] = bare
		d["legs"] = bare.darkened(0.03)
		d["cut"] = "robe"
		d["robe"] = _of("robe colour", [Color(0.24, 0.17, 0.12), Color(0.36, 0.27, 0.19), Color(0.50, 0.40, 0.28), Color(0.30, 0.25, 0.22)])
		d["paint"] = 0
		d["feathers"] = 0
		d["claws"] = false
		d["cone hat"] = absi(hash("hat" + key)) % 4 > 0
		d["beads"] = absi(hash("beads" + key)) % 2 == 0
		if woman():
			d["cut"] = "bark_robe"
			d["coat"] = Color(0.47, 0.33, 0.21) if absi(hash("bark" + key)) % 2 == 0 else Color(0.40, 0.27, 0.18)
			d["beads"] = true
			d["cone hat"] = absi(hash("hat" + key)) % 2 == 0
	if of == "nimiipuu":
		# "Dressy in their way": robes of white buffalo or elk skin sewn with white
		# beads, otter and mother-of-pearl at the neck, the hair in two parcels
		# forward over the shoulders, paint of white, green and light blue. The
		# skin shirt was for winter, and it was a cold September.
		var hide: Color = _of("tan", [Color(0.74, 0.66, 0.51), Color(0.68, 0.57, 0.40), Color(0.79, 0.73, 0.60)])
		d["coat"] = hide
		d["facing"] = hide.darkened(0.12)
		d["breeches"] = hide.darkened(0.08)
		d["legs"] = hide.darkened(0.14)
		d["cut"] = ["robe", "robe", "skins_robe", "skins", "skins"][absi(hash("robe" + key)) % 5]
		d["robe"] = _of("robe colour", [Color(0.90, 0.86, 0.77), Color(0.85, 0.79, 0.67), Color(0.80, 0.71, 0.55)])
		d["paint"] = _of("paint", [0, 0, 1, 1])
		d["paint colour"] = _of("paint colour", [Color(0.86, 0.85, 0.80), Color(0.24, 0.42, 0.27), Color(0.45, 0.64, 0.74)])
		d["feathers"] = absi(hash("feathers" + key)) % 3
		d["otter"] = absi(hash("otter" + key)) % 3 > 0
		d["claws"] = false
		if woman():
			d["cut"] = "dress"
			d["paint"] = 0
			d["feathers"] = 0
			d["otter"] = false
			d["beads"] = true
	if of == "shoshone":
		# A quilled shirt halfway down the thigh, long leggings, a robe with the
		# hair on, and for some the ermine tippet that Lewis thought the most
		# elegant piece of dress he had seen. Women in the same skins, longer.
		var hide: Color = _of("tan", [Color(0.74, 0.64, 0.47), Color(0.66, 0.54, 0.38), Color(0.80, 0.71, 0.55)])
		d["coat"] = hide
		d["facing"] = hide.darkened(0.15)
		d["breeches"] = hide.darkened(0.08)
		d["legs"] = hide.darkened(0.14)
		d["cut"] = "skins_robe" if _of("robe", [0, 0, 1]) == 1 else "skins"
		d["robe"] = _of("robe colour", [Color(0.66, 0.50, 0.33), Color(0.52, 0.36, 0.24), Color(0.74, 0.63, 0.47), Color(0.38, 0.26, 0.18)])
		d["paint"] = _of("paint", [0, 0, 0, 1])
		d["feathers"] = absi(hash("feathers" + key)) % 3
		d["claws"] = absi(hash("claws" + key)) % 7 == 0
		d["tippet"] = not d["claws"] and (key == "shoshone_0" or absi(hash("tippet" + key)) % 4 == 0)
		# Cut at the neck for the dead of that spring; the chief's shorter still.
		d["mourning"] = key == "shoshone_0" or absi(hash("mourning" + key)) % 10 < 6
		d["shield"] = not d["cut"].ends_with("robe") and absi(hash("shield" + key)) % 4 == 0
		if woman():
			d["cut"] = "dress_robe" if absi(hash("robe" + key)) % 3 == 0 else "dress"
			for what in ["feathers", "paint"]:
				d[what] = 0
			for what in ["claws", "tippet", "shield"]:
				d[what] = false
	return d


var _dress := {}


func setup(p_key: String, p_name: String, p_coat: Color, p_hat := true) -> void:
	key = p_key
	display_name = p_name
	coat = p_coat
	hat = p_hat


func _ready() -> void:
	add_to_group("figures")
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	add_child(shape)
	# The Corps walk through one another rather than shoving (layer 2, colliding
	# only with the world on layer 1), so a man standing still never blocks the Leader.
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.6
	floor_max_angle = deg_to_rad(52.0)

	model = (load(LIBRARY) as PackedScene).instantiate()
	add_child(model)
	_init_gait()
	model.rotation.y = PI  # the mannequin faces +Z; start facing north (-Z)
	if woman():
		height *= 0.925
		girth *= 0.93
	model.scale = Vector3(girth, 1.0, girth) * height
	anim = model.find_children("*", "AnimationPlayer", true, false)[0]
	var mesh: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]
	# Cloth over the mannequin's muscles, and the skirt of his frock or coat.
	mesh.mesh = Clothes.dress(mesh.mesh, _cut())
	var outfit := _outfit_material()
	for s in mesh.mesh.get_surface_count():
		mesh.set_surface_override_material(s, outfit)
	var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	hands = RelaxedHands.new()
	skeleton.add_child(hands)
	gait = Gait.new()
	skeleton.add_child(gait)
	gait.cloth = outfit
	_add_head(skeleton)
	if _armed():
		_add_rifle(skeleton)
	if _outfit().get("kit", true):
		_add_accoutrements(skeleton)
	if nation() != "":
		Adornments.add(self, skeleton)
	play("Idle")


## How he feels, for his face to show: 1 in good heart, 0 grave, below that ill.
var cheer := 1.0
var _face: ShaderMaterial


func set_cheer(to: float) -> void:
	## Come round to it over a moment or two; nobody's face changes in a frame.
	if is_equal_approx(to, cheer):
		return
	var was := cheer
	cheer = to
	if _face == null:
		return
	if not is_inside_tree():
		_face.set_shader_parameter("cheer", to)
		return
	create_tween().tween_method(func(v: float): _face.set_shader_parameter("cheer", v), was, to, 1.5)


func _outfit() -> Dictionary:
	if _wintry():
		if _dress.is_empty():
			_dress = OUTFITS.get(key, {}).duplicate()
			_dress["cut"] = "capote"
			_dress["waistcoat"] = null
			coat = BLANKETS[absi(hash(key + "blanket")) % BLANKETS.size()]
			_dress["facing"] = coat.darkened(0.45)
		return _dress
	if nation() == "":
		return OUTFITS.get(key, {})
	if _dress.is_empty():
		_dress = _nation_dress()
	return _dress


## Set before he enters the tree: a man at his work has put his rifle down.
var unarmed := false


func _armed() -> bool:
	if unarmed:
		return false
	# The Oto came in firing a salute. Of the Yankton Clark saw "some few" guns.
	var of := nation()
	if of in ["mandan", "shoshone", "nimiipuu", "clatsop"]:   # three guns among sixty of the Shoshone
		return false
	return of == "" or absi(hash(key)) % (3 if of == "oto" else 7) == 0 and of != "teton"


func _worn(what: String, choices: Array) -> Color:
	## His own if it is on record, else one of the Corps' common ones, always the same.
	return _outfit().get(what, choices[absi(hash(key + what)) % choices.size()])


func _cut() -> String:
	## A hunting frock unless the outfit says otherwise (see Clothes.CUTS).
	return str(_outfit().get("cut", "frock"))


func _outfit_material() -> ShaderMaterial:
	var o: Dictionary = _outfit()
	var skin: Color = o.get("skin", Color(0.82, 0.63, 0.51))
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/player/outfit.gdshader")
	m.set_shader_parameter("coat", o.get("coat", coat))
	m.set_shader_parameter("facing", o.get("facing", coat.darkened(0.35)))
	m.set_shader_parameter("breeches", _worn("breeches", [Color(0.52, 0.43, 0.30), Color(0.60, 0.54, 0.42), Color(0.38, 0.32, 0.25), Color(0.44, 0.42, 0.38)]))
	m.set_shader_parameter("legs", _worn("legs", [Color(0.32, 0.25, 0.17), Color(0.42, 0.33, 0.22), Color(0.24, 0.20, 0.16), Color(0.36, 0.30, 0.24)]))
	m.set_shader_parameter("skin", skin)
	# null means "none": no waistcoat under a hunting shirt, bare throat instead of a stock.
	var vest = o.get("waistcoat", Color(0.80, 0.76, 0.66))
	m.set_shader_parameter("has_waistcoat", 0.0 if vest == null or float(Clothes.CUTS[_cut()]["open"]) <= 0.0 else 1.0)
	if vest != null:
		m.set_shader_parameter("waistcoat", vest)
	var stock = o.get("stock", Color(0.88, 0.86, 0.80))
	m.set_shader_parameter("stock", skin if stock == null else stock)
	var kit := bool(o.get("kit", true))
	m.set_shader_parameter("has_kit", 1.0 if kit else 0.0)
	m.set_shader_parameter("has_cuffs", 1.0 if kit else 0.0)
	m.set_shader_parameter("mittens", 1.0 if winter and nation() == "" else 0.0)
	m.set_shader_parameter("quilled", 1.0 if nation() in ["mandan", "shoshone", "nimiipuu"] else 0.0)
	m.set_shader_parameter("linen", 0.0 if stock == null else 1.0)
	var cut: Dictionary = Clothes.CUTS.get(_cut(), Clothes.CUTS["frock"])
	m.set_shader_parameter("hem", float(cut["hem"]))
	m.set_shader_parameter("strands", 1.0 if _cut() == "bark_robe" else 0.0)
	m.set_shader_parameter("caped", 1.0 if cut.get("cape", false) else 0.0)
	m.set_shader_parameter("hide", 1.0 if cut.has("clout") else 0.0)
	m.set_shader_parameter("robe", o.get("robe", Color(0.70, 0.58, 0.42)))
	m.set_shader_parameter("open_front", 1.0 if float(cut["open"]) > 0.0 else 0.0)
	return m


func _hang(skeleton: Skeleton3D, bone: String, at: Transform3D, part: Node3D, pivot := Vector3.INF, ease := 4.0) -> void:
	## Hang ``part`` on ``bone``, placed where ``at`` puts it in the body's rest
	## pose (the mannequin's own space: +Z forward, +X its left), so the offsets
	## below read as positions on the body and not in each bone's own axes.
	var attach := BoneAttachment3D.new()
	attach.bone_name = bone
	skeleton.add_child(attach)
	var b := skeleton.find_bone(bone)
	part.transform = skeleton.get_bone_global_rest(b).affine_inverse() * at
	attach.add_child(part)
	if pivot != Vector3.INF:
		gait.loose.append({"node": part, "bone": b, "at": at, "pivot": pivot, "ease": ease})
	for c in part.find_children("*", "GeometryInstance3D", true, false):
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _add_accoutrements(skeleton: Skeleton3D) -> void:
	## What every man of the Corps carried with his rifle: the shot pouch on its
	## belt over the left shoulder, riding his right hip, and the powder horn
	## slung under his left arm.
	var leather := Color(0.33, 0.22, 0.13)
	var pouch := Node3D.new()
	pouch.name = "ShotPouch"
	pouch.add_child(Props.box(Vector3(0.15, 0.17, 0.05), leather, Vector3.ZERO))
	# The flap, a shade darker, over the top half.
	pouch.add_child(Props.box(Vector3(0.155, 0.09, 0.012), leather.darkened(0.25), Vector3(0, 0.045, 0.03)))
	_hang(skeleton, "DEF-hips", Transform3D(Basis(Vector3.UP, deg_to_rad(-82.0)), Vector3(-0.215, 0.885, -0.02)), pouch, Vector3(-0.20, 1.02, -0.02), 3.4)
	var horn := Node3D.new()
	horn.name = "PowderHorn"
	var body := Props.cylinder(0.034, 0.26, Color(0.62, 0.52, 0.36), Vector3.ZERO, 0.010)
	body.rotation_degrees.z = 90.0
	horn.add_child(body)
	horn.add_child(_plug())
	var tip := Props.cylinder(0.008, 0.04, Color(0.18, 0.14, 0.10), Vector3(-0.145, 0, 0))
	tip.rotation_degrees.z = 90.0
	horn.add_child(tip)
	# Lying along his side, butt up and back, tip down and forward.
	var lie := Basis(Vector3.UP, deg_to_rad(88.0)) * Basis(Vector3.FORWARD, deg_to_rad(-24.0)).scaled(Vector3.ONE * 0.82)
	_hang(skeleton, "DEF-spine.001", Transform3D(lie, Vector3(0.196, 0.985, -0.03)), horn, Vector3(0.18, 1.06, -0.03), 3.0)


func _plug() -> MeshInstance3D:
	## The horn's wooden butt plug.
	var p := Props.cylinder(0.037, 0.022, Color(0.36, 0.26, 0.16), Vector3(0.13, 0, 0))
	p.rotation_degrees.z = 90.0
	return p


func _add_rifle(skeleton: Skeleton3D) -> void:
	## A long rifle slung muzzle-up across the back, riding with the upper spine.
	var attach := BoneAttachment3D.new()
	attach.bone_name = "DEF-spine.003"
	skeleton.add_child(attach)
	var rifle := MeshInstance3D.new()
	rifle.name = "Rifle"
	rifle.mesh = LongRifle.build()
	attach.add_child(rifle)
	rifle.transform = RIFLE_SLUNG
	gait.rifle = rifle
	gait.rifle_at = RIFLE_SLUNG


func give_fiddle() -> void:
	## For Cruzatte. It is spruce and maple, and has been in the river.
	var attach := BoneAttachment3D.new()
	attach.bone_name = "DEF-spine.003"
	hands.get_parent().add_child(attach)
	var maple := Color(0.42, 0.20, 0.09)
	var spruce := Color(0.62, 0.36, 0.15)
	var dark := Color(0.07, 0.06, 0.05)
	var box := Node3D.new()
	for b in [[0.088, 0.085, 1.16], [0.177, 0.060, 1.0], [0.268, 0.071, 1.0]]:   # lower bout, waist, upper bout
		for side in 2:
			var r := Props.cylinder(float(b[1]), 0.030 if side == 0 else 0.006, maple if side == 0 else spruce, Vector3(0, float(b[0]), 0.0 if side == 0 else 0.018))
			(r.mesh as CylinderMesh).radial_segments = 28
			r.rotation_degrees.x = 90.0
			r.scale = Vector3(1.0, 1.0, float(b[2]))
			box.add_child(r)
	box.add_child(Props.box(Vector3(0.024, 0.27, 0.018), maple, Vector3(0, 0.45, 0.012)))
	box.add_child(Props.box(Vector3(0.026, 0.30, 0.006), dark, Vector3(0, 0.42, 0.027)))
	box.add_child(Props.box(Vector3(0.030, 0.10, 0.006), dark, Vector3(0, 0.055, 0.027)))
	box.add_child(Props.box(Vector3(0.040, 0.005, 0.028), spruce.lightened(0.3), Vector3(0, 0.175, 0.034)))
	box.add_child(Props.box(Vector3(0.022, 0.07, 0.022), maple.darkened(0.3), Vector3(0, 0.615, 0.004)))
	for i in 4:
		box.add_child(Props.box(Vector3(0.0012, 0.50, 0.0012), Color(0.85, 0.80, 0.66), Vector3(-0.009 + i * 0.006, 0.33, 0.042)))
	for side in [-1.0, 1.0]:
		box.add_child(Props.box(Vector3(0.004, 0.045, 0.001), dark, Vector3(side * 0.034, 0.165, 0.0215)))
	attach.add_child(box)
	var stick := Node3D.new()
	stick.add_child(Props.cylinder(0.0042, 0.70, Color(0.25, 0.12, 0.06), Vector3(0, 0.31, 0.022)))
	stick.add_child(Props.box(Vector3(0.007, 0.64, 0.0015), Color(0.90, 0.88, 0.80), Vector3(0, 0.32, 0.0)))
	stick.add_child(Props.box(Vector3(0.010, 0.040, 0.022), dark, Vector3(0, 0.0, 0.011)))
	attach.add_child(stick)
	gait.fiddle = box
	gait.bow = stick
	hands.open = 0.25


## Places on the chest bone. Slung: across the back, lock outward, muzzle over
## the right shoulder. Ready: across the body, butt by the right hip, muzzle up
## and to the left, where both hands can reach it (Gait puts them there).
static var RIFLE_SLUNG := Transform3D(Basis.from_euler(Vector3(0, 0, deg_to_rad(19.0))), Vector3(0.05, -0.42, -0.19))
static var RIFLE_READY := _aimed(Vector3(-0.23, -0.31, 0.10), Vector3(0.70, 0.46, 0.50))


static func _aimed(butt: Vector3, bore: Vector3) -> Transform3D:
	## A rifle with its butt at ``butt``, pointed along ``bore``, sights up.
	var y := bore.normalized()
	var z := (Vector3.UP - y * y.y).normalized()
	return Transform3D(Basis(y.cross(z), y, z), butt)


## 0 slung, 1 in the hands. Lerped rather than switched, so it comes off the
## shoulder rather than teleporting there.
var rifle_out := 0.0


func set_rifle_out(t: float, delta: float) -> void:
	rifle_out = move_toward(rifle_out, clampf(t, 0.0, 1.0), delta * 2.6)
	if gait == null or gait.rifle == null:
		return
	var e := smoothstep(0.0, 1.0, rifle_out)
	var at := RIFLE_SLUNG.interpolate_with(RIFLE_READY, e)
	# Off the shoulder and round his right side, not through his chest.
	at.origin += Vector3(-0.34, 0.10, 0.0) * sin(e * PI)
	gait.rifle_at = at
	# The hands go to it once it is round in front, and close on it.
	gait.grip = smoothstep(0.55, 1.0, rifle_out)
	hands.open = lerpf(0.6, 0.15, gait.grip)


func _hair() -> Color:
	## His own if it is on record; otherwise one of the common browns.
	var browns := [Color(0.28, 0.19, 0.12), Color(0.17, 0.11, 0.07), Color(0.42, 0.30, 0.17), Color(0.34, 0.20, 0.11), Color(0.10, 0.07, 0.05)]
	return _outfit().get("hair", browns[hash(key) % browns.size()])


func _add_head(skeleton: Skeleton3D) -> void:
	var attach := BoneAttachment3D.new()
	attach.bone_name = "DEF-head"
	skeleton.add_child(attach)
	var on := Node3D.new()
	on.position.y = -0.013   # down into the collar: the mannequin is long in the neck
	on.scale = Vector3.ONE * 1.24   # and small in the head, for a face to be read across a camp
	attach.add_child(on)
	var head := MeshInstance3D.new()
	head.name = "Head"
	head.mesh = Faces.build(key)
	head.material_override = Faces.material(_outfit().get("skin", Color(0.82, 0.63, 0.51)), _hair(), key)
	on.add_child(head)
	_face = head.material_override
	_face.set_shader_parameter("painted", float(_outfit().get("paint", 0)))
	if _outfit().has("paint colour"):
		_face.set_shader_parameter("paint", _outfit()["paint colour"])
	elif int(_outfit().get("paint", 0)) == 2:
		_face.set_shader_parameter("paint", Color(0.88, 0.86, 0.80))
	elif int(_outfit().get("paint", 0)) == 3:
		_face.set_shader_parameter("painted", 1.0)
		_face.set_shader_parameter("paint", Color(0.11, 0.095, 0.09))
	if nation() != "":
		_face.set_shader_parameter("shaven" if nation() == "teton" and not woman() else "parted", 1.0)
		Adornments.hair(self, on)
	if nation() == "mandan":
		_face.set_shader_parameter("parting", Color(0.52, 0.12, 0.08))
	_face.set_shader_parameter("lashes", 1.0 if woman() else 0.0)
	_face.set_shader_parameter("cheer", cheer)
	if hat:
		var hat_mesh := MeshInstance3D.new()
		hat_mesh.mesh = Hats.build(Hats.style_for(key, bool(_outfit().get("cocked", false))))
		on.add_child(hat_mesh)
	if nation() == "" and _outfit().get("queue", true):
		_add_queue(on)


func _add_queue(head: Node3D) -> void:
	## The hair drawn back and tied in a queue at the nape with a black ribbon,
	## as the Army still wore it in 1804.
	var tail := MeshInstance3D.new()
	tail.mesh = _queue_mesh(_hair())
	tail.position = Vector3(0, 0.030, -0.084)
	tail.rotation_degrees.x = 8.0
	head.add_child(tail)
	gait.loose.append({"node": tail, "bone": -1, "at": tail.transform, "pivot": Vector3(0, 0.030, -0.084), "ease": 7.0})


static func _queue_mesh(hair: Color) -> ArrayMesh:
	## A lock swelling below its ribbon and turned up a little at the end, and
	## the ribbon's bow. Hung from its own origin.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var black := Color(0.05, 0.05, 0.05)
	var lathe := func(rings: Array, basis: Basis, at: Vector3, colour: Color) -> void:
		for r in rings.size() - 1:
			for k in 10:
				var q: Array[Vector3] = []
				for c in [[r, k], [r + 1, k], [r + 1, k + 1], [r, k + 1]]:
					var a := TAU * float(c[1]) / 10.0
					var ring: Array = rings[c[0]]
					q.append(at + basis * Vector3(cos(a) * float(ring[0]), float(ring[1]), sin(a) * float(ring[0]) + float(ring[2])))
				for i in [0, 1, 2, 0, 2, 3]:
					st.set_color(colour)
					st.set_smooth_group(0)
					st.add_vertex(q[i])
	lathe.call([[0.010, 0.016, 0.012], [0.0125, 0.0, 0.0], [0.0105, -0.012, -0.003], [0.0150, -0.030, -0.007], [0.0150, -0.050, -0.010],
			[0.0115, -0.070, -0.013], [0.0065, -0.086, -0.018], [0.0, -0.097, -0.025]], Basis.IDENTITY, Vector3.ZERO, hair)
	lathe.call([[0.0, 0.001, -0.002], [0.0142, 0.0, -0.002], [0.0142, -0.013, -0.003], [0.0, -0.014, -0.003]], Basis.IDENTITY, Vector3.ZERO, black)
	for side in [1.0, -1.0]:
		# The loops of the bow, flat and drooping, and its two ends.
		var out := Basis(Vector3.BACK, side * 1.25)
		lathe.call([[0.002, 0.0, 0.0], [0.0085, -0.010, 0.0], [0.0095, -0.020, 0.0], [0.0, -0.027, 0.0]], out * Basis.from_scale(Vector3(1.0, 1.0, 0.45)), Vector3(0, -0.006, -0.016), black)
		lathe.call([[0.002, 0.0, 0.0], [0.0045, -0.014, 0.0], [0.0050, -0.034, -0.004], [0.0, -0.036, -0.004]], Basis(Vector3.BACK, side * 0.35) * Basis.from_scale(Vector3(1.0, 1.0, 0.3)), Vector3(0, -0.006, -0.020), black)
	st.index()
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.85
	st.set_material(m)
	return st.commit()


func _init_gait() -> void:
	gait_rng.seed = hash(key)
	var build: Dictionary = BUILDS.get(key, {})
	height = build.get("height", gait_rng.randf_range(0.95, 1.04))
	girth = build.get("girth", 0.95 + 0.11 * fposmod(hash(key + "girth") * 0.001, 1.0))
	stride = build.get("stride", gait_rng.randf_range(0.86, 1.14) * lerpf(1.0, height, 0.8))
	phase = gait_rng.randf()


## The walking clips: the speed each was animated at (its planted foot's own
## speed under the body, metres per second), the mean height of its hips, and
## how fast he steps in it, steps per second = cadence.x + cadence.y * speed.
## Every one of them starts with the left heel coming down.
const GAITS := {
	"Walk": {"speed": 1.05, "hips": 0.892, "cadence": Vector2(1.15, 0.50)},
	"Jog_Fwd": {"speed": 5.80, "hips": 0.842, "cadence": Vector2(2.35, 0.11)},
	"Sprint": {"speed": 8.50, "hips": 0.876, "cadence": Vector2(2.35, 0.11)},
}


func play(name: String, blend := 0.25) -> void:
	if name == _current_anim or not anim.has_animation(name):
		return
	# From one gait to another he keeps his step; otherwise each cycle starts at
	# this person's own point, so no two stride in time.
	var at := fposmod(phase + Time.get_ticks_msec() * 0.0007, 1.0)
	if GAITS.has(name) and GAITS.has(_current_anim) and anim.current_animation_length > 0.0:
		at = fposmod(anim.current_animation_position / anim.current_animation_length, 1.0)
	anim.play(name, blend)
	anim.seek(at * anim.current_animation_length, false)
	_current_anim = name
	if not _carried:
		gait.stand = 1.0 if name.begins_with("Idle") else 0.0
	gait.legs = 1.0 if GAITS.has(name) or name.begins_with("Idle") else 0.0


## How quickly he gets under way and pulls up, in metres per second per second.
const ACCEL := 12.0
const BRAKE := 14.0
## How fast he can turn on his feet, radians per second, standing and running.
const TURN := Vector2(9.0, 6.5)

var _lean_clock := 0.0
var _covers := 1.0      # ground he covers as a share of the pace he sets: less uphill, more down
var _carried := false   # he walks, and _carry sets his stance; a posted man's is set once
var _glance := 0.0
var _glance_in := 0.0
var _effort := 0.0      # how hard he has been going: he breathes for it after
var _still := 0.0       # how long he has stood
var _easy_until := 0.0  # standing easy with a hand at his belt, till then


func turn_toward(dir: Vector3, delta: float, ease := 10.0) -> float:
	## Come round to face ``dir``, no faster than a man can; returns the rate (left +).
	var from := atan2(_face_dir.x, _face_dir.z)
	var off := angle_difference(from, atan2(dir.x, dir.z))
	var most := lerpf(TURN.x, TURN.y, clampf(ground_speed() / 6.0, 0.0, 1.0)) * delta
	var by := clampf(off * clampf(delta * ease, 0.0, 1.0), -most, most)
	_face_dir = Vector3(sin(from + by), 0.0, cos(from + by))
	model.look_at(model.global_position - _face_dir, Vector3.UP)
	return by / maxf(delta, 0.0001)


func apply_locomotion(move_velocity: Vector3, delta: float) -> void:
	## Move with gravity, face the direction of travel, and pick the animation.
	##
	## Eased into and out of rather than set outright. A man does not reach a jog
	## in one frame or stop dead in the next, and driving the velocity straight
	## off the keys made the whole thing feel like a cursor.
	var going := Vector3(velocity.x, 0.0, velocity.z)
	var want := Vector3(move_velocity.x, 0.0, move_velocity.z)
	var rate := ACCEL if want.length() > going.length() else BRAKE
	var eased := going.move_toward(want, rate * delta)
	eased = _wading(eased)
	velocity.x = eased.x
	velocity.z = eased.z
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = -1.0
	move_and_slide()

	var flat := Vector3(velocity.x, 0, velocity.z)
	var speed := flat.length()
	var turning := 0.0
	if speed > 0.2:
		turning = turn_toward(flat, delta)
	# A little slack between the gaits, or a pace on the line flickers between two.
	var clip := "Idle"
	if speed >= 0.25:
		var up := _current_anim == "Jog_Fwd" or _current_anim == "Sprint"
		if speed < (2.0 if up else 2.4) * stride:
			clip = "Walk"
		elif speed < (4.9 if _current_anim == "Sprint" else 5.3) * stride:
			clip = "Jog_Fwd"
		else:
			clip = "Sprint"
	play(clip)
	# On a hill he covers less of the map than he asked to going up, and more
	# coming down; step to what he did cover. Evened out, since the ground
	# catches him one tick and lets him go the next.
	var gone := get_real_velocity()
	var share := clampf(Vector2(gone.x, gone.z).length() / speed, 0.0, 1.3) if speed > 0.25 and is_on_floor() else 1.0
	_covers = lerpf(_covers, share, 1.0 - exp(-delta * 10.0))
	_carry(speed * _covers, (eased - going).dot(_face_dir) / maxf(delta, 0.0001), turning, delta)


func _wading(going: Vector3) -> Vector3:
	## Water holds him back as it deepens, and at the chest it turns him along the bank.
	in_water = 0.0
	if not is_instance_valid(country):
		return going
	var at := global_position
	in_water = country.depth_at(at.x, at.z)
	if going.length() < 0.05:
		return going
	var ahead := at + going.normalized() * 0.7
	var deep := country.depth_at(ahead.x, ahead.z)
	if deep > CHEST and deep > in_water:
		var shore := Vector3(in_water - country.depth_at(at.x + 1.0, at.z), 0, in_water - country.depth_at(at.x, at.z + 1.0))
		if shore.length() < 0.001:
			return Vector3.ZERO
		shore = shore.normalized()
		going -= shore * minf(going.dot(shore), 0.0)
	# What he means to do is eased toward from what he is doing, so this is a
	# pace he may not go over and not a drag laid on every frame.
	return going.limit_length(lerpf(Leader.SPRINT * 1.05, 1.3, smoothstep(0.1, 0.9, in_water))) if in_water > 0.1 else going


func _carry(speed: float, push: float, turning: float, delta: float) -> void:
	## Set the stride and the way he carries himself for this pace and ground.
	_carried = true
	var ease := 1.0 - exp(-delta * 9.0)
	var bounce := 1.0
	if GAITS.has(_current_anim):
		var g: Dictionary = GAITS[_current_anim]
		var cadence: Vector2 = g["cadence"]
		var rate: float = (cadence.x + cadence.y * speed) * 0.5 * anim.current_animation_length / stride
		# The step he takes makes up whatever the cadence leaves, so the foot on
		# the ground stays put; past what his legs can do, he steps quicker.
		var share := speed / (float(g["speed"]) * height)
		var warp := clampf(share / rate, 0.25, 1.35)
		anim.speed_scale = share / warp
		gait.warp = lerpf(gait.warp, warp, 1.0 - exp(-delta * 16.0))
		gait.hip_mean = lerpf(gait.hip_mean, float(g["hips"]), ease)
		bounce = clampf(warp, 0.4, 1.0)
	else:
		anim.speed_scale = 1.0
	gait.bounce = lerpf(gait.bounce, bounce, ease)
	gait.stand = move_toward(gait.stand, 0.0 if speed >= 0.25 else 1.0, delta * 4.0)
	var normal := get_floor_normal() if is_on_floor() else Vector3.UP
	gait.floor_normal = gait.floor_normal.lerp(normal, 1.0 - exp(-delta * 10.0)).normalized()
	# Into the start and back from the stop, into the hill, into the turn.
	var climb := -normal.dot(_face_dir) * clampf(speed, 0.0, 1.5)
	gait.pitch = lerpf(gait.pitch, clampf(push * 0.012 + climb * 0.35, -0.16, 0.24), ease * 0.7)
	gait.roll = lerpf(gait.roll, clampf(turning * speed * 0.011, -0.20, 0.20), ease * 0.7)
	_lean_clock += delta
	# His weight goes over to one leg, stays there a while, and goes back.
	gait.sway = tanh(3.2 * sin(_lean_clock * 0.42 + phase * TAU)) * 0.030 + sin(_lean_clock * 0.9 + phase * 17.0) * 0.004
	var running := _current_anim == "Jog_Fwd" or _current_anim == "Sprint"
	var walking := _current_anim == "Walk"
	gait.tall = lerpf(gait.tall, 1.0 if walking else (0.55 if running else 0.0), ease * 0.6)
	gait.upright = lerpf(gait.upright, 0.20 if running else 0.19, ease * 0.6)
	gait.lift = lerpf(gait.lift, 0.55 if walking else (0.62 if running else 1.0), ease * 0.6)
	gait.twist = lerpf(gait.twist, 0.55 if running else 1.0, ease * 0.6)
	gait.arms_back = lerpf(gait.arms_back, 0.14 if running else (0.27 if walking else 0.17), ease * 0.6)
	_effort = move_toward(_effort, clampf((speed - 1.5) / 4.5, 0.0, 1.0), delta * (0.10 if speed > 2.0 else 0.06))
	gait.breath += delta * lerpf(1.5, 4.6, _effort)
	gait.breath_depth = lerpf(0.014, 0.040, _effort)
	_stand_easy(speed, delta)
	gait.look_yaw = lerpf(gait.look_yaw, clampf(_look_toward(delta) + turning * 0.09, -1.0, 1.0), 1.0 - exp(-delta * 4.0))


func _stand_easy(speed: float, delta: float) -> void:
	## When he has stood a while, a hand goes to his belt, and by and by comes away.
	_still = _still + delta if speed < 0.25 and rifle_out < 0.05 else 0.0
	if _still <= 0.0:
		_easy_until = 0.0
	elif _still > 2.5 and _still > _easy_until + 5.0 and gait.at_belt <= 0.0:
		gait.belt_arm = 1.0 if gait_rng.randf() < 0.6 else -1.0
		_easy_until = _still + gait_rng.randf_range(5.0, 11.0)
	var want := 1.0 if _still > 0.0 and _still < _easy_until else 0.0
	gait.at_belt = move_toward(gait.at_belt, want, delta * (1.3 if speed < 0.25 else 4.0))


func _look_toward(delta: float) -> float:
	## Where his head is turned (left +): now and then he looks about him.
	_glance_in -= delta
	if _glance_in <= 0.0:
		_glance_in = gait_rng.randf_range(1.2, 4.5)
		_glance = 0.0 if gait_rng.randf() < 0.45 else gait_rng.randf_range(-0.75, 0.75)
	return _glance


func ground_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()
