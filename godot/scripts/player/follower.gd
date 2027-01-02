class_name Follower
extends CorpsFigure
## A member of the Corps walking the Leader's trail, a few metres apart.

var leader: Leader
var place := 1  # position in the line
## In a Skirmish: where the trouble is. He faces it with his rifle in his hands.
var engage := Vector3.INF
const SPACING := 2.6

# Pace personality, drawn from gait_rng (seeded per person in CorpsFigure):
# how far back they like to be, how much that drifts, how far they stray off
# the trail, how quickly they respond, and how hard they accelerate.
var _gap := 0.0
var _gap_drift := 0.0
var _wander := 0.0
var _gain := 1.6
var _accel := 4.0
var _slack := 0.6
var _seed := 0.0
var _velocity := Vector3.ZERO
# Stepping off: after a halt, each man takes a moment of his own to notice the
# Leader has moved on before he follows (freshly rolled every time).
var _react := 0.6
var _leader_moving := false
var _hold := 0.0


func _ready() -> void:
	super._ready()
	_gap = gait_rng.randf_range(-0.7, 1.3)
	_gap_drift = gait_rng.randf_range(0.6, 1.8)
	_wander = gait_rng.randf_range(0.2, 1.1)
	_gain = gait_rng.randf_range(1.1, 2.1)
	_accel = gait_rng.randf_range(2.5, 6.0)
	_slack = gait_rng.randf_range(0.4, 1.1)
	_seed = gait_rng.randf() * 100.0
	_react = gait_rng.randf_range(0.25, 0.65)


## Game time, not the wall clock: under Movie Maker (and any slow frame) the
## wall clock runs ahead of the game, and everything timed by it raced.
var _clock := 0.0


func _physics_process(delta: float) -> void:
	_clock += delta
	if leader == null:
		return
	var t := _clock
	var moving := leader.ground_speed() > 0.3
	if moving and not _leader_moving and _velocity.length() < 0.3:
		# Those further back react later (they see the man in front move first).
		_hold = _react * gait_rng.randf_range(0.6, 1.5) + place * 0.07
	_leader_moving = moving
	_hold = maxf(_hold - delta, 0.0)
	# The line stretches and bunches: each keeps a gap of their own that drifts.
	var gap := place * SPACING + _gap + sin(t * 0.11 + _seed) * _gap_drift + sin(t * 0.37 + _seed * 2.0) * 0.3 * _gap_drift
	var target := _trail_point(maxf(gap, 1.2))
	# And they don't all tread exactly in the Leader's footprints.
	var ahead := _trail_point(maxf(gap - 1.0, 0.2)) - target
	ahead.y = 0.0
	if ahead.length() > 0.05:
		target += ahead.normalized().cross(Vector3.UP) * sin(t * 0.07 + _seed * 3.0) * _wander
	# When the Leader stands still, the Corps spreads out to either side of the
	# trail instead of queueing up between the Leader and the camera.
	if leader.ground_speed() < 0.3:
		var back := (target - leader.global_position)
		back.y = 0.0
		if back.length() > 0.1:
			var side := back.normalized().cross(Vector3.UP) * (1.0 if place % 2 else -1.0)
			target = leader.global_position + side * (1.6 + 1.2 * ceili(place / 2.0)) + back.normalized() * 0.8
	var to := target - global_position
	to.y = 0.0
	var dist := to.length()
	var desired := Vector3.ZERO
	if dist > _slack and _hold <= 0.0:
		desired = to.normalized() * clampf(dist * _gain, 0.0, Leader.SPRINT * 1.05)
	# Ease into and out of pace rather than matching the Leader instantly.
	_velocity = _velocity.move_toward(desired, _accel * delta)
	apply_locomotion(_velocity, delta)
	# No man's back fills the picture when the camera comes up against him.
	model.visible = not leader.camera.current or leader.camera.global_position.distance_to(global_position + Vector3(0, 1.5, 0)) > 1.1
	if engage != Vector3.INF or rifle_out > 0.0:
		set_rifle_out(1.0 if engage != Vector3.INF else 0.0, delta)
	if engage != Vector3.INF and ground_speed() < 0.4:
		turn_toward((engage - global_position) * Vector3(1, 0, 1), delta, 5.0)


func _trail_point(back: float) -> Vector3:
	## The point ``back`` metres behind the Leader along their trail.
	var trail := leader.trail
	var remaining := back
	var prev := leader.global_position
	for i in range(trail.size() - 1, -1, -1):
		var seg := prev.distance_to(trail[i])
		if seg >= remaining:
			return prev.lerp(trail[i], remaining / max(seg, 0.001))
		remaining -= seg
		prev = trail[i]
	return prev
