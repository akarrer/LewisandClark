class_name Walker
extends CorpsFigure
## Someone who is not of the Corps, walking a route to a place and standing there
## facing the way he is told -- the cast of a staged Scenario.

var route: Array[Vector3] = []
var pace := 1.5
## Where to look once there.
var face_toward := Vector3.INF
var _velocity := Vector3.ZERO
## A man shouldered out of his place by a lodge, a friend or the Leader stands
## where he is after this long: a scene waits on everyone in it, and one man
## walking against a wall would hold it for ever.
const GIVE_UP := 3.0
var _nearest := INF
var _balked := 0.0


func arrived() -> bool:
	return route.is_empty()


func balked(distance: float, delta: float) -> bool:
	## Whether he has made no headway toward the next place on his route for too long.
	if distance < _nearest - 0.1:
		_nearest = distance
		_balked = 0.0
	else:
		_balked += delta
	return _balked > GIVE_UP


func _physics_process(delta: float) -> void:
	var desired := Vector3.ZERO
	while not route.is_empty():
		var to := route[0] - global_position
		to.y = 0.0
		if to.length() > 0.8 and not balked(to.length(), delta):
			desired = to.normalized() * pace
			break
		route.pop_front()
		_nearest = INF
		_balked = 0.0
	_velocity = _velocity.move_toward(desired, 4.0 * delta)
	apply_locomotion(_velocity, delta)
	if route.is_empty() and face_toward != Vector3.INF and ground_speed() < 0.2:
		var look := face_toward - global_position
		look.y = 0.0
		if look.length() > 0.1:
			turn_toward(look, delta, 3.0)
