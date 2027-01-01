extends RefCounted
## The men's bodies: heads (Faces), clothes (Clothes), the rifle, and that the
## speeds CorpsFigure.GAITS gives for the walking clips are the clips' own.
## The mannequin is a downloaded asset that CI does not have; what needs it is
## passed over there.

var t


func _library() -> Node:
	return (load(CorpsFigure.LIBRARY) as PackedScene).instantiate() if ResourceLoader.exists(CorpsFigure.LIBRARY) else null


func _outward(a: Array, from: Callable) -> float:
	## The share of a surface's normals that point away from its middle.
	var out := 0
	var all := 0
	for i in a[Mesh.ARRAY_VERTEX].size():
		var away: Vector3 = from.call(a[Mesh.ARRAY_VERTEX][i])
		if a[Mesh.ARRAY_CUSTOM0] != null and a[Mesh.ARRAY_CUSTOM0][i * 4 + 3] > 5.5:
			continue   # a robe, which is not wrapped round him
		if away == Vector3.ZERO:
			continue
		all += 1
		if away.dot(a[Mesh.ARRAY_NORMAL][i]) > 0.0:
			out += 1
	return float(out) / maxi(all, 1)


func test_a_head_is_a_mans_own():
	var lewis := Faces.build("lewis")
	t.check(Faces.build("lewis") == lewis, "the same man keeps the same head")
	var a: PackedVector3Array = lewis.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var b: PackedVector3Array = Faces.build("clark").surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	t.check(a != b, "and no two are alike")
	var box := lewis.get_aabb()
	t.check(box.size.y > 0.28 and box.size.y < 0.38, "head and neck of a man's height")
	t.check(box.size.x > 0.16 and box.size.x < 0.23, "and breadth, ears and all")


func test_a_head_faces_outward():
	var a := Faces.build("york").surface_get_arrays(0)
	var share := _outward(a, func(v: Vector3) -> Vector3: return v - Vector3(0, 0.12, 0) if v.y > 0.03 and v.y < 0.24 and absf(v.x) < 0.07 else Vector3.ZERO)
	t.check(share > 0.95, "normals point out of the head (%.2f)" % share)


func test_cloth_is_let_out_and_lit_from_outside():
	var m := _library()
	if m == null:
		return
	var body: ArrayMesh = (m.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	var chest := func(v: Vector3) -> Vector3: return Vector3(v.x, 0, v.z + 0.02) if v.y > 1.1 and v.y < 1.4 and absf(v.x) < 0.2 else Vector3.ZERO
	for cut in Clothes.CUTS:
		var dressed := Clothes.dress(body, cut)
		for s in dressed.get_surface_count():
			var a := dressed.surface_get_arrays(s)
			if a[Mesh.ARRAY_CUSTOM0][3] == 0.0 and s == 0:
				t.check(_outward(a, chest) > 0.9, "%s: the cloth's normals point outward" % cut)
			for i in range(3, a[Mesh.ARRAY_CUSTOM0].size(), 4):
				if a[Mesh.ARRAY_CUSTOM0][i] == 0.0 and a[Mesh.ARRAY_VERTEX][i / 4].is_finite() == false:
					t.check(false, "%s: a point has gone astray" % cut)
	m.free()


func _pose(sk: Skeleton3D, clip: Animation, at: float) -> void:
	## Straight from the tracks: nothing plays before the tree is running.
	for i in clip.get_track_count():
		var bone := sk.find_bone(clip.track_get_path(i).get_concatenated_subnames())
		if bone < 0:
			continue
		if clip.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			sk.set_bone_pose_rotation(bone, clip.rotation_track_interpolate(i, at))
		elif clip.track_get_type(i) == Animation.TYPE_POSITION_3D:
			sk.set_bone_pose_position(bone, clip.position_track_interpolate(i, at))


func test_gait_speeds_are_the_clips_own():
	var m := _library()
	if m == null:
		return
	var anim: AnimationPlayer = m.find_children("*", "AnimationPlayer", true, false)[0]
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	for clip in CorpsFigure.GAITS:
		# The left foot is flat, in every one of them, about a seventh of the way round.
		var length := anim.get_animation(clip).length
		var z: Array[float] = []
		for at in [0.13, 0.165]:
			_pose(sk, anim.get_animation(clip), length * at)
			var bone := sk.find_bone("DEF-toe.L")
			var toe := Transform3D.IDENTITY
			while bone >= 0:
				toe = sk.get_bone_pose(bone) * toe
				bone = sk.get_bone_parent(bone)
			z.append(toe.origin.z)
		var speed := (z[0] - z[1]) / (length * 0.035)
		var says := float(CorpsFigure.GAITS[clip]["speed"])
		t.check(absf(speed - says) < says * 0.08, "%s: planted foot at %.2f m/s, GAITS says %.2f" % [clip, speed, says])
	m.free()


func test_a_face_smiles_and_leaves_off():
	for key in ["lewis", "clark", "york", "oto_1", "private1"]:
		var smile := float(Faces.traits_for(key)["smile"])
		t.check(smile > 0.5, "%s: his mouth turns up" % key)
		t.check(Faces.mouth(0.026, smile) > Faces.mouth(0.0, smile), "%s: at the corners" % key)
	var man := CorpsFigure.new()
	man.set_cheer(-0.35)
	t.check(is_equal_approx(man.cheer, -0.35), "a sick man does not look merry")
	man.free()


func test_hands_are_whole():
	var hands := ArrayMesh.new()
	Clothes._add_hands(hands, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	t.check(hands.get_surface_count() == 12, "two palms and ten fingers")
	for s in hands.get_surface_count():
		var a := hands.surface_get_arrays(s)
		var middle := Vector3.ZERO
		for v in a[Mesh.ARRAY_VERTEX]:
			middle += v / float(a[Mesh.ARRAY_VERTEX].size())
		var share := _outward(a, func(v: Vector3) -> Vector3: return Vector3(0, v.y - middle.y, 0) if absf(v.y - middle.y) > 0.006 else Vector3.ZERO)
		t.check(share > 0.75 or s % 6 == 5, "piece %d faces outward (%.2f)" % [s, share])
		var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var good := true
		for i in range(0, w.size(), 4):
			good = good and absf(w[i] + w[i + 1] + w[i + 2] + w[i + 3] - 1.0) < 0.01
		t.check(good, "piece %d is held by its bones" % s)


func test_the_nations_wear_what_was_written_of_them():
	var robes := {"oto": 0, "yankton": 0, "teton": 0, "mandan": 0, "shoshone": 0, "nimiipuu": 0, "clatsop": 0}
	var claws := 0
	var soldiers := 0
	for who in robes:
		for i in 40:
			var f := CorpsFigure.new()
			f.setup("%s_%d" % [who, i], "", Color.WHITE, false)
			var o := f._outfit()
			t.eq(f.nation(), who, "he is of his Nation")
			t.check(not o.get("kit", true), "and carries none of the Corps' kit")
			t.check(Clothes.CUTS[o["cut"]].has("clout") or (who in ["mandan", "shoshone", "nimiipuu"] and str(o["cut"]).begins_with("skins")), "nor wears a soldier's frock")
			robes[who] += 1 if o["cut"] == "robe" else 0
			claws += 1 if o["claws"] else 0
			t.check(o["claws"] == false or who in ["yankton", "shoshone"], "the claws were seen on the Yankton, and the Shoshone prized them")
			soldiers += 1 if o["soldier"] else 0
			t.check(not (who != "teton" and o["soldier"]), "raven skins were the mark of the Teton camp's officers")
			f.free()
	t.check(soldiers > 2 and soldiers < 14, "a few officers among the Teton: %d" % soldiers)
	t.check(robes["yankton"] > robes["oto"] and robes["oto"] > 10, "robes on most, and on nearly all the Yankton: %s" % robes)
	t.check(claws > 4, "bear claws on some: %d" % claws)
	var clark := CorpsFigure.new()
	clark.setup("clark", "", Color.WHITE)
	t.eq(clark.nation(), "", "Clark is of no Nation")
	clark.free()


func test_no_two_of_the_messes_share_a_skull():
	var shapes := {}
	for m in Corps.load_corps().men:
		shapes[Faces.traits_for(str(m["id"]))["shape"]] = true
	t.eq(shapes.size(), Faces.SHAPES.size(), "every shape of head is in the Corps")


func test_a_man_in_a_crowd_does_not_walk_against_a_wall_for_ever():
	var w := Walker.new()
	var far := 10.0
	for i in 100:
		far -= 0.03
		t.check(not w.balked(far, 0.1), "walking, he keeps on")
	for i in 25:
		t.check(not w.balked(far, 0.1), "held up, he tries a while")
	t.check(w.balked(far, 0.6), "then stands where he is")
	w.free()
