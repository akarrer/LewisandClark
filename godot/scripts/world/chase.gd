class_name Chase
extends Node3D
## The hunt on horseback, seen from off: antelope going round the valley, and
## riders behind them who do not gain. Lewis watched it two hours, 14 August 1805.

const ROUND := 25.0      # metres from the middle of it
const PACE := 10.5       # metres a second

var terrain: Terrain
var _runners: Array[Node3D] = []
var _places: Array[Vector2] = []    # how far behind the first, and how far out
var _gone := 0.0


func setup(p_terrain: Terrain, middle: Vector3) -> void:
	terrain = p_terrain
	position = middle
	for i in 7:
		var a := Wildlife.pronghorn(i % 3 == 0)
		a.scale *= 0.68
		_add(a, Vector2(i * 2.1, 2.4 * sin(i * 2.3)))
	for i in 4:
		var h := Wildlife.horse(i * 3 + 1, true)
		h.add_child(_rider(i))
		_add(h, Vector2(32.0 + i * 5.5, 3.2 * sin(i * 1.9 + 1.0)))
	_process(0.0)


func _add(beast: Node3D, place: Vector2) -> void:
	add_child(beast)
	_runners.append(beast)
	_places.append(place)


func _process(delta: float) -> void:
	_gone += delta * PACE
	for i in _runners.size():
		var a := (_gone - _places[i].x) / ROUND
		var r := ROUND + _places[i].y
		var g := terrain.on_ground(position.x + sin(a) * r, position.z + cos(a) * r)
		var gait := _gone * 0.95 + i * 1.3
		_runners[i].position = g - position + Vector3(0, absf(sin(gait)) * 0.14, 0)
		_runners[i].rotation.y = a + PI * 0.5
		Wildlife._step_legs(_runners[i], gait, PACE, true)


static func _rider(which: int) -> Node3D:
	## Low over the neck. Never nearer than a stone's throw, so no face.
	var hide := Color(0.66, 0.52, 0.35).darkened(0.10 * (which % 3))
	var skin := Color(0.50, 0.32, 0.22)
	var n := Node3D.new()
	n.position = Vector3(0, 1.50, 0.02)
	var back := Props.sphere(0.30, hide, Vector3(0, 0.36, 0.14), Vector3(0.80, 1.35, 0.72))
	back.rotation.x = 0.55
	n.add_child(back)
	n.add_child(Props.sphere(0.155, skin, Vector3(0, 0.84, 0.40)))
	n.add_child(Props.sphere(0.165, Color(0.07, 0.06, 0.06), Vector3(0, 0.88, 0.36)))
	for side in [-1.0, 1.0]:
		var leg := Props.cylinder(0.085, 0.72, hide.darkened(0.12), Vector3(side * 0.34, -0.16, 0.10), 0.065)
		leg.rotation = Vector3(-0.30, 0, side * 0.16)
		n.add_child(leg)
		var arm := Props.cylinder(0.055, 0.56, skin, Vector3(side * 0.24, 0.40, 0.42), 0.045)
		arm.rotation.x = 1.05
		n.add_child(arm)
	return n
