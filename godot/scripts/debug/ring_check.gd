extends Node
## Can a man get to where each Errand is taken up, with everything solid in its
## place? Walks a body in from sixteen sides and counts those that come near:
##   godot --headless --path . -- --ring-check --region=weippe


func begin(main: Node) -> void:
	for i in 5:
		await get_tree().physics_frame
	var space := (main as Node3D).get_world_3d().direct_space_state
	var terrain: Terrain = main.terrain
	var q := PhysicsShapeQueryParameters3D.new()
	var body := CylinderShape3D.new()
	body.radius = 0.32
	body.height = 1.2
	q.shape = body
	q.exclude = [main.leader.get_rid()]
	for f in main.corps.values():
		q.exclude += [f.get_rid()]
	var bad := 0
	for id in main._offers:
		var ring: Vector3 = main._offers[id].position
		var ways := 0
		for k in 16:
			var a := TAU * k / 16.0
			var clear := true
			for step in 24:   # from 14 m out to 3.5: the ring is taken up from 5
				var r := 14.0 - step * 0.46
				var p := terrain.on_ground(ring.x + sin(a) * r, ring.z + cos(a) * r)
				q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, 1.1, 0))
				if not space.intersect_shape(q, 1).is_empty():
					clear = false
					break
			ways += int(clear)
		if ways < (1 if terrain.region.has_feature("fort") else 2):   # straight in at the gate of a fort is way enough
			bad += 1
			print("ring-check: %s can be come at from %d sides of 16, at (%d, %d)" % [id, ways, ring.x, ring.z])
	print("ring-check: %s, %d rings, %d hard to reach" % [terrain.region.id, main._offers.size(), bad])
	get_tree().quit(1 if bad > 0 else 0)
