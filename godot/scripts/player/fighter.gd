class_name Fighter
extends CorpsFigure
## One of those in a Skirmish, theirs or ours: he goes from cover to cover, rises
## to fire, and runs when the rest do. What becomes of him is decided by
## Skirmish; this only shows it.

var ours := false
var goal := Vector3.INF
var foe: Node3D
var fleeing := false
var fallen := false
var _velocity := Vector3.ZERO
var _up := 0.0


func rise_to_fire() -> void:
	_up = 1.4


func fall(ground_up := Vector3.UP) -> void:
	## He lies along the ground, whatever its slope.
	fallen = true
	var lie := Quaternion(Vector3.UP, ground_up)
	create_tween().tween_property(model, "quaternion", (lie * model.quaternion).normalized(), 0.7)
	gait.stand = 0.0
	gait.legs = 0.0
	anim.play("Death01", 0.12)
	_current_anim = "Death01"


func low() -> bool:
	return _current_anim == "Crouch_Idle"


func _physics_process(delta: float) -> void:
	if fallen:
		return
	_up -= delta
	var to := goal - global_position if goal != Vector3.INF else Vector3.ZERO
	to.y = 0.0
	var going := to.length() > 1.0
	_velocity = _velocity.move_toward(to.normalized() * (6.0 if fleeing else 4.2) if going else Vector3.ZERO, 9.0 * delta)
	set_rifle_out(0.0 if fleeing else 1.0, delta)
	if going or _up > 0.0 or ground_speed() > 0.3:
		apply_locomotion(_velocity, delta)
	else:
		play("Crouch_Idle", 0.3)
	if not going and foe != null:
		turn_toward((foe.global_position - global_position) * Vector3(1, 0, 1), delta, 6.0)
