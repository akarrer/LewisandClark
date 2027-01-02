class_name Gait
extends SkeletonModifier3D
## Fits the library's animations to the man and the ground, after they have
## posed him and before he is drawn:
##
## - the stride is shortened or drawn out to the speed he is really going, so a
##   planted foot stays where it was put, and a jog's bound is taken down;
## - the feet lie on the slope under him, the hips dropping to reach;
## - standing, his feet come in under him from the clip's fighting stance, his
##   weight shifts from one to the other, and to stop, or to turn where he
##   stands, he takes steps rather than sliding round;
## - he leans into a start, a turn and a hill, and turns his head to look;
## - the clips' hunch and wild twist of the chest are taken out of him, his hips
##   ride as high as his legs allow, and he breathes;
## - his coat, pouch, horn, queue and slung rifle lag and settle as he moves;
## - with the rifle in hand, his hands are on it.
##
## CorpsFigure sets the values; everything here is in the skeleton's own space
## (+Z the way he faces, +X his left).

## Stride length as a share of the clip's, and hip bounce likewise about `hip_mean`.
var warp := 1.0
var bounce := 1.0
var hip_mean := 0.89
## 1 when he is standing at ease, 0 on the move.
var stand := 0.0
## 0 for clips whose legs are not to be touched (kneeling, sitting).
var legs := 0.0
var floor_normal := Vector3.UP
var pitch := 0.0      # forward lean, radians
var roll := 0.0       # lean to his left (+)
var look_yaw := 0.0   # head turned to his left (+)
var sway := 0.0       # standing: hips over the left foot (+) or the right
## The rifle and how far it is in his hands (0 slung, 1 held).
var rifle: Node3D
var grip := 0.0
## Where it hangs when it is slung or passing to the hands, on the chest bone.
var rifle_at := Transform3D.IDENTITY
## How tall he walks: 1 with his hips as high as a planted leg will hold them.
var tall := 0.0
## How far the clips' hunch is taken out, radians, and the share of the chest's
## twist that is left in.
var upright := 0.10
## How high he picks his feet up, as a share of the clip's marching step.
var lift := 1.0
var twist := 1.0
var arms_back := 0.0
## His breathing: the clock of it, radians, and how deep.
var breath := 0.0
var breath_depth := 0.012
## Standing easy, one hand may go to his belt: which (+ left, - right), and how far.
var belt_arm := 1.0
var at_belt := 0.0
## What hangs loose on him: {node, bone (-1: its parent's own space), at, pivot, ease}.
var loose: Array[Dictionary] = []
## His clothes, whose skirt is told where it has swung to.
var cloth: ShaderMaterial

const HIPS := 1
const SPINE := 2
const CHEST := 4
const NECK := 5
const HEAD := 6
const SHOULDER_L := 7
const SHOULDER_R := 26
const ARM_L := 8
const ARM_R := 27
const LEG_L := 45
const LEG_R := 49
## Heights of the ankle and the ball of the foot when the foot is flat.
const ANKLE := 0.104
const BALL := 0.015
## The radius of CorpsFigure's capsule.
const CAPSULE := 0.3
## Beyond this he is too small for any of it to show.
const FAR := 55.0

var _drop := 0.0
## Each foot: which end was down last frame, where that was in the world, and
## how far the foot has been held back from the clip to keep it there.
var _down := [-1, -1]
var _was := [Vector3.ZERO, Vector3.ZERO]
var _held := [Vector3.ZERO, Vector3.ZERO]
## Standing, each foot in the world: where it is set down, where the step it is
## taking began, and how far through that step it is (1 when it is down).
var _set: Array[Transform3D] = [Transform3D(), Transform3D()]
var _from: Array[Transform3D] = [Transform3D(), Transform3D()]
var _step := [1.0, 1.0]
var _stood := false
const STEP_TIME := 0.24
## A weight on a spring behind his hips: what is loose on him follows it.
var _bob := Vector3.ZERO
var _bob_v := Vector3.ZERO
var _hips_was := Vector3.INF
## A fiddle against his chest, and its bow, which goes to and fro while he plays.
var fiddle: Node3D
var bow: Node3D
var playing := false
var _stroke := 0.0
var _drawn := 0.3


func _hold_fiddle(sk: Skeleton3D, delta: float) -> void:
	## Low on the chest, as country fiddlers hold it, with the neck out to his left.
	var chest := sk.get_bone_global_pose(CHEST)
	var neck := Vector3(0.80, -0.02, 0.60).normalized()
	var top := Vector3(-0.30, 0.86, 0.42)
	top = (top - neck * top.dot(neck)).normalized()
	var held := Transform3D(Basis(neck.cross(top), neck, top), Vector3(0.03, 0.055, 0.155))
	fiddle.transform = held
	# Long strokes and short ones, and a nod of the bow across the strings.
	if playing:
		_stroke += delta * (9.5 + 4.0 * sin(_stroke * 0.13))
	_drawn = lerpf(_drawn, 0.27 + 0.13 * sin(_stroke) + 0.04 * sin(_stroke * 0.31) if playing else 0.40, 1.0 - exp(-delta * 22.0))
	var across := neck.cross(top)      # toward his right hand
	if across.x > 0.0:
		across = -across
	across = (across + top * (0.16 + 0.07 * sin(_stroke * 0.47))).normalized()
	var string := held * Vector3(0, 0.205, 0.052)
	var frog := string + across * _drawn
	bow.transform = Transform3D(Basis(across.cross(neck).normalized(), -across, neck), frog)
	for h in [[ARM_L, held * Vector3(0, 0.475, 0.004), neck, top, 1.0], [ARM_R, frog, -across, -top, -1.0]]:
		var along: Vector3 = (chest.basis * (h[2] as Vector3)).normalized()
		var palm: Vector3 = (chest.basis * (h[3] as Vector3)).normalized()
		palm = (palm - along * palm.dot(along)).normalized()
		var x := palm * float(h[4])
		var basis := Basis(x, along.cross(x), along)
		var hand := Transform3D(basis, chest * (h[1] as Vector3) - palm * 0.03 - basis.y * 0.085)
		_reach(sk, int(h[0]), hand, Vector3(0.7 if int(h[0]) == ARM_L else -0.9, -1.0, -0.15))


var _swing := Vector3.ZERO
var _bent := 0.0


func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_squared_to(sk.global_position) > FAR * FAR:
		return
	if legs > 0.0:
		_legs(sk, delta)
	_trunk(sk)
	_let_swing(sk, delta)
	if rifle:
		_sling(sk)
	if fiddle:
		_hold_fiddle(sk, delta)
	elif grip > 0.0 and rifle:
		_hold_rifle(sk)
	elif at_belt > 0.0:
		_hand_to_belt(sk)


func _drape(sk: Skeleton3D) -> void:
	## Sitting or kneeling, the skirt hangs behind and lies on his lap; shared
	## out between hips and thighs, as it is for walking, it blew up like a bag.
	var bend := 0.0
	for b: int in [45, 49]:
		bend = maxf(bend, smoothstep(0.55, 0.9, sk.get_bone_global_pose(b).basis.y.normalized().z))
	bend *= 1.0 - legs
	if bend < 0.001 and _bent < 0.001:
		return
	_bent = bend
	cloth.set_shader_parameter("seated", bend)
	cloth.set_shader_parameter("by_hips", sk.get_bone_global_pose(1) * sk.get_bone_global_rest(1).affine_inverse())
	cloth.set_shader_parameter("by_thigh_l", sk.get_bone_global_pose(45) * sk.get_bone_global_rest(45).affine_inverse())
	cloth.set_shader_parameter("by_thigh_r", sk.get_bone_global_pose(49) * sk.get_bone_global_rest(49).affine_inverse())


func _let_swing(sk: Skeleton3D, delta: float) -> void:
	## The weight on its spring, and everything loose set by it.
	if delta <= 0.0:
		return
	var dt := minf(delta, 1.0 / 30.0)
	var at := sk.global_transform * sk.get_bone_global_pose(HIPS).origin
	if _hips_was == Vector3.INF or at.distance_to(_hips_was) > 1.0:
		_hips_was = at
		_bob = at
		_bob_v = Vector3.ZERO
	var going := (at - _hips_was) / delta
	_hips_was = at
	_bob_v += ((at - _bob) * 150.0 + (going - _bob_v) * 11.0) * dt
	_bob += _bob_v * dt
	var turn := sk.global_basis.orthonormalized().inverse()
	# The air holds it back a little as well.
	var off := turn * (_bob - at) * 1.3 - turn * going * 0.007
	_swing = _swing.lerp(off.limit_length(0.075), 1.0 - exp(-dt * 30.0))
	if cloth:
		cloth.set_shader_parameter("swing", _swing)
		var hip_l := sk.get_bone_global_pose(LEG_L).origin
		var knee_l := sk.get_bone_global_pose(LEG_L + 1).origin
		var hip_r := sk.get_bone_global_pose(LEG_R).origin
		var knee_r := sk.get_bone_global_pose(LEG_R + 1).origin
		cloth.set_shader_parameter("thighs", Projection(Vector4(hip_l.x, hip_l.y, hip_l.z, 1.0), Vector4(knee_l.x, knee_l.y, knee_l.z, 1.0), Vector4(hip_r.x, hip_r.y, hip_r.z, 1.0), Vector4(knee_r.x, knee_r.y, knee_r.z, 1.0)))
		cloth.set_shader_parameter("ankle_l", sk.get_bone_global_pose(LEG_L + 2).origin)
		cloth.set_shader_parameter("ankle_r", sk.get_bone_global_pose(LEG_R + 2).origin)
		_drape(sk)
	for l in loose:
		var ease: float = l["ease"]
		var tilt := Basis(Vector3.RIGHT, clampf(-(_swing.z + _swing.y * 0.6) * ease, -0.5, 0.5)) * Basis(Vector3.BACK, clampf(_swing.x * ease, -0.4, 0.4))
		var pivot: Vector3 = l["pivot"]
		var moved := Transform3D(tilt, pivot - tilt * pivot) * (l["at"] as Transform3D)
		(l["node"] as Node3D).transform = moved if int(l["bone"]) < 0 else sk.get_bone_global_rest(l["bone"]).affine_inverse() * moved


func _sling(sk: Skeleton3D) -> void:
	## A slung rifle hangs from the shoulder: it goes with the chest, but not
	## round with every twist of it.
	var chest := sk.get_bone_global_pose(CHEST)
	var rest := sk.get_bone_global_rest(CHEST).basis
	var by := (chest.basis * rest.inverse()).orthonormalized().get_euler()
	var hips_yaw := (sk.get_bone_global_pose(HIPS).basis * sk.get_bone_global_rest(HIPS).basis.inverse()).orthonormalized().get_euler().y
	# Upright it hangs; bent double, it lies along his back.
	var calm := Basis.from_euler(Vector3(by.x * lerpf(0.85, 1.0, smoothstep(0.4, 0.8, by.x)) + _swing.y * 0.8, lerpf(hips_yaw, by.y, 0.35), by.z * 0.4 + _swing.x * 0.6)) * rest
	var hung := Transform3D(calm.orthonormalized(), chest.origin)
	var loose_by := 1.0 - grip
	rifle.transform = rifle_at if loose_by <= 0.0 else rifle_at.interpolate_with(chest.affine_inverse() * hung * rifle_at, loose_by)


func _hand_to_belt(sk: Skeleton3D) -> void:
	## A hand resting at the buckle, or at his side where the belt goes round.
	var arm := ARM_L if belt_arm > 0.0 else ARM_R
	var hips := sk.get_bone_global_pose(SPINE)
	var body := Transform3D((hips.basis * sk.get_bone_global_rest(SPINE).basis.inverse()).orthonormalized(), hips.origin)
	var spot := Vector3(0.050, 0.0, 0.176) if arm == ARM_L else Vector3(-0.115, 0.0, 0.150)
	var fingers := Vector3(-0.96, -0.20, 0.12) if arm == ARM_L else Vector3(0.80, -0.45, 0.42)
	var y := (body.basis * fingers).normalized()
	var palm := (body.basis * (Vector3(0, 0, -1) if arm == ARM_L else Vector3(0.45, 0.0, -0.9))).normalized()
	palm = (palm - y * palm.dot(y)).normalized()
	var x := palm * belt_arm
	var hand := Transform3D(Basis(x, y, x.cross(y)), body * spot - y * 0.075 - palm * 0.020)
	var now := sk.get_bone_global_pose(arm + 2)
	var e := smoothstep(0.0, 1.0, at_belt)
	var to := now.interpolate_with(hand, e)
	# Up and round in front of him, not through his coat.
	to.origin += body.basis.z * 0.10 * sin(e * PI)
	_reach(sk, arm, to, body.basis * Vector3(0.9 * belt_arm, -0.7, -0.45))


func _legs(sk: Skeleton3D, delta: float) -> void:
	var up := (sk.global_basis.inverse() * floor_normal).normalized()
	var tilt := Quaternion(Vector3.UP, up)
	# On a slope the round foot of his capsule holds him this far off the ground.
	var perch := CAPSULE * (1.0 / maxf(up.y, 0.3) - 1.0) / sk.global_basis.get_scale().y
	var hips := sk.get_bone_global_pose(HIPS)
	var feet: Array[Transform3D] = []
	var planted: Array[float] = []
	var rigids: Array[Vector3] = []
	for leg in [LEG_L, LEG_R]:
		var foot := sk.get_bone_global_pose(leg + 2)
		var toe := sk.get_bone_global_pose(leg + 3).origin
		# The foot rolls from heel to ball; the stride is scaled at whichever is down.
		var on_ball := clampf(0.5 + ((foot.origin.y - ANKLE) - (toe.y - BALL)) / 0.05, 0.0, 1.0)
		var pivot := foot.origin.lerp(toe, on_ball)
		var to := pivot
		to.z = hips.origin.z + (pivot.z - hips.origin.z) * warp
		to.x *= lerpf(1.0, 0.62, stand)
		to.z = lerpf(to.z, hips.origin.z + (pivot.z - hips.origin.z) * 0.42, stand)
		# The clips drag the toe along the ground as it leaves; pick it up instead.
		to.y -= maxf(minf(foot.origin.y - ANKLE, toe.y - BALL) - 0.035, 0.0) * (1.0 - lift)
		to.y += 0.035 * smoothstep(0.064, 0.074, foot.origin.y - ANKLE) * on_ball * (1.0 - stand)
		var clear := minf(foot.origin.y - ANKLE, toe.y - BALL) + to.y - pivot.y
		var down := 1.0 - smoothstep(0.02, 0.16, clear)
		# Lay the foot to the slope about the point that is on the ground.
		var turn := Quaternion.IDENTITY.slerp(tilt, legs * lerpf(0.35, 1.0, down))
		var ankle := to + turn * (foot.origin - pivot)
		ankle.y -= ((up.x * to.x + up.z * to.z) / maxf(up.y, 0.3) + perch) * legs
		var rigid := foot.affine_inverse() * toe
		foot.origin = foot.origin.lerp(ankle, legs)
		foot.basis = Basis(turn) * foot.basis
		var hold := _plant(sk, feet.size(), foot.origin, foot * rigid, clear, on_ball, delta)
		hold.y -= (up.x * hold.x + up.z * hold.z) / maxf(up.y, 0.3)
		foot.origin += hold
		feet.append(foot)
		rigids.append(rigid)
		planted.append(down)
	if stand > 0.0:
		_stand_feet(sk, feet, rigids, delta)
		planted.fill(1.0)
	else:
		_stood = false
	# Between one clip and the next a toe can be left pointing into the ground.
	for i in 2:
		var ball := feet[i] * rigids[i]
		var under := minf(_above(feet[i].origin, up) - ANKLE, _above(ball, up) - BALL) + perch
		feet[i].origin.y += maxf(-under - 0.004, 0.0) * legs
	hips.origin.y = lerpf(hips.origin.y, hip_mean + (hips.origin.y - hip_mean) * bounce, legs)
	hips.origin.y += 0.032 * stand * legs
	hips.origin.x += sway * stand * legs
	# The weight on one leg, that hip stands higher.
	hips.basis = Basis(Vector3.BACK, sway * 1.9 * stand * legs) * hips.basis
	# Down on his hips until a planted foot can reach its ground.
	var need := 0.0
	var room := 0.07
	for i in 2:
		var leg: int = [LEG_L, LEG_R][i]
		var joint := hips * sk.get_bone_pose(leg).origin
		var reach := _length(sk, leg) * 0.995
		var off := joint - feet[i].origin
		var flat := Vector2(off.x, off.z).length()
		var most := sqrt(maxf(reach * reach - flat * flat, 0.0))
		need = maxf(need, (off.y - most) * planted[i])
		# And up, as far as the straighter of them allows with a little left in the knee.
		var easy := sqrt(maxf(reach * reach * 0.976 - flat * flat, 0.0))
		room = minf(room, lerpf(0.07, easy - off.y, clampf(planted[i] * 1.6, 0.0, 1.0)))
	if need <= 0.0:
		need = -maxf(room, 0.0) * tall * legs
	_drop = lerpf(_drop, need, 1.0 - exp(-delta * 18.0))
	hips.origin.y -= clampf(_drop, -0.07, 0.3)
	sk.set_bone_global_pose(HIPS, hips)
	for i in 2:
		var leg: int = [LEG_L, LEG_R][i]
		var knee := sk.get_bone_global_pose(leg + 1).origin
		var mid := (sk.get_bone_global_pose(leg).origin + sk.get_bone_global_pose(leg + 2).origin) * 0.5
		_reach(sk, leg, feet[i], (knee - mid) + Vector3(0.0, 0.0, 0.08))


func _above(p: Vector3, up: Vector3) -> float:
	## How high a point is over the slope he is on, straight up.
	return p.y + (up.x * p.x + up.z * p.z) / maxf(up.y, 0.3)


func _stand_feet(sk: Skeleton3D, feet: Array[Transform3D], rigids: Array[Vector3], delta: float) -> void:
	## Each foot stays where it is set down until the stance he is settling into
	## is a real step away; then he lifts it over, one foot at a time.
	var world := sk.global_transform.orthonormalized()
	var size := sk.global_basis.get_scale()
	var to_world := func(t: Transform3D) -> Transform3D: return world * Transform3D(t.basis, t.origin * size)
	var want: Array[Transform3D] = [to_world.call(feet[0]), to_world.call(feet[1])]
	if not _stood or want[0].origin.distance_to(_set[0].origin) > 1.2:
		# Down where the stride left them.
		_stood = true
		_set = want.duplicate()
		_step = [1.0, 1.0]
	var off := [0.0, 0.0]
	for i in 2:
		# The ground's rise and fall, and his own coming down on to it: a foot
		# is set where it is on the map, but always on the ground -- by whichever
		# end of it is down, for he may have stopped up on the ball of it.
		var ball := rigids[i] * size
		var low := minf(_set[i].origin.y - ANKLE * size.y, (_set[i] * ball).y - BALL * size.y)
		var ought := minf(want[i].origin.y - ANKLE * size.y, (want[i] * ball).y - BALL * size.y)
		_set[i].origin.y += (ought - low) * (1.0 - exp(-delta * 14.0))
		off[i] = want[i].origin.distance_to(_set[i].origin) + 0.22 * want[i].basis.get_rotation_quaternion().angle_to(_set[i].basis.get_rotation_quaternion())
	if _step[0] >= 1.0 and _step[1] >= 1.0:
		var worse := 0 if off[0] > off[1] else 1
		if off[worse] > 0.075:
			_step[worse] = 0.0
			_from[worse] = _set[worse]
	for i in 2:
		var now := _set[i]
		if _step[i] < 1.0:
			_step[i] = minf(_step[i] + delta / STEP_TIME, 1.0)
			# Up, over and down, not along the ground.
			var e := smoothstep(0.15, 0.85, _step[i])
			now = _from[i].interpolate_with(want[i], e)
			now.origin.y += 0.055 * pow(sin(PI * float(_step[i])), 0.6)
			_set[i] = want[i] if _step[i] >= 1.0 else _set[i]
		var back := world.affine_inverse() * now
		back.origin /= size
		var e := smoothstep(0.0, 0.35, stand)
		# Between where it stood and where the stride wants it, he picks it up.
		var gap := Vector2(back.origin.x - feet[i].origin.x, back.origin.z - feet[i].origin.z).length()
		feet[i] = feet[i].interpolate_with(back, e)
		feet[i].origin.y += 0.24 * e * (1.0 - e) * clampf((gap - 0.02) / 0.10, 0.0, 1.0)


func _plant(sk: Skeleton3D, i: int, heel: Vector3, ball: Vector3, clear: float, on_ball: float, delta: float) -> Vector3:
	## What to add to a foot so that, while it is down, it stays exactly where it
	## came down -- through a turn, a stop, or the clip dragging its toe.
	var end := -1
	if clear < 0.022:
		# Flat, it is on both: keep to whichever it was on.
		end = 1 if on_ball > (0.35 if _down[i] == 1 else 0.65) else 0
	var at := sk.global_transform * (ball if end == 1 else heel)
	if end >= 0 and end == _down[i]:
		_held[i] += _was[i] - at
		_held[i].y = 0.0
		_held[i] = (_held[i] as Vector3).limit_length(0.16)
	elif end < 0:
		_held[i] *= exp(-delta * 14.0)
	_down[i] = end
	_was[i] = at
	return sk.global_basis.inverse() * (_held[i] as Vector3)


func _trunk(sk: Skeleton3D) -> void:
	if absf(pitch) > 0.002 or absf(roll) > 0.002:
		_turn(sk, SPINE, Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, -roll))
	if stand > 0.0:
		_turn(sk, SPINE, Basis(Vector3.BACK, -sway * 2.9 * stand * legs))
	# Out of the clips' hunch, less of their twist, and the chest filling and falling.
	var chest := sk.get_bone_global_pose(CHEST)
	var round_to := (chest.basis * sk.get_bone_global_rest(CHEST).basis.inverse()).orthonormalized().get_euler().y
	var hips_to := (sk.get_bone_global_pose(HIPS).basis * sk.get_bone_global_rest(HIPS).basis.inverse()).orthonormalized().get_euler().y
	var air := sin(breath)
	var lift := upright + air * breath_depth
	_turn(sk, CHEST, Basis(Vector3.UP, -(round_to - hips_to) * (1.0 - twist)) * Basis(Vector3.RIGHT, -lift))
	# The clips hunch the shoulders and hang the head: shoulders down, chin up.
	for side in [[SHOULDER_L, -1.0], [SHOULDER_R, 1.0]]:
		var arm: int = side[0] + 1
		var was := sk.get_bone_global_pose(arm).basis
		_turn(sk, side[0], Basis(Vector3.BACK, (0.15 - air * breath_depth * 1.6) * float(side[1])) * Basis(Vector3.UP, -0.10 * float(side[1])))
		var now := sk.get_bone_global_pose(arm)
		sk.set_bone_global_pose(arm, Transform3D(was, now.origin))
	_turn(sk, HEAD, Basis(sk.get_bone_global_pose(HEAD).basis.x.normalized(), upright - 0.10 * maxf(legs, 0.3)))
	# The eyes stay on the level whatever the trunk does.
	var level := Basis(Vector3.RIGHT, -pitch * 0.4) * Basis(Vector3.BACK, roll * 0.4)
	_turn(sk, NECK, level * Basis(Vector3.UP, look_yaw * 0.4))
	_turn(sk, HEAD, level * Basis(Vector3.UP, look_yaw * 0.6))
	# The clips hold the arms out from the sides: standing, spoiling for a
	# fight; running, elbows flying.
	var tuck := lerpf(0.10 + 0.16 * (1.0 - bounce), 0.13, stand) * legs
	if tuck > 0.0:
		# And with the chest up they hang from the shoulder, not before him.
		var back := Basis(Vector3.RIGHT, arms_back)
		_turn(sk, ARM_L, back * Basis(Vector3.BACK, -tuck))
		_turn(sk, ARM_R, back * Basis(Vector3.BACK, tuck))


func _hold_rifle(sk: Skeleton3D) -> void:
	## The right hand at the wrist of the stock and the left under the fore end,
	## each with its thumb toward the muzzle.
	var at := sk.get_bone_global_pose(CHEST) * rifle.transform
	var bore := at.basis.y.normalized()
	var top := at.basis.z.normalized()
	var side := bore.cross(top)
	for h in [[ARM_R, LongRifle.WRIST, side * 0.8 - top * 0.1, -1.0], [ARM_L, LongRifle.FORE, top, 1.0]]:
		var arm: int = h[0]
		var palm: Vector3 = h[2]
		palm = (palm - bore * palm.dot(bore)).normalized()
		var x: Vector3 = palm * float(h[3])
		var basis := Basis(x, bore.cross(x), bore)
		var hand := Transform3D(basis, at * Vector3(0, float(h[1]), 0) - palm * 0.034 - basis.y * 0.085)
		var now := sk.get_bone_global_pose(arm + 2)
		var out := 1.0 if arm == ARM_L else -1.0
		_reach(sk, arm, now.interpolate_with(hand, grip), Vector3(0.55 * out, -1.0, -0.35))


func _turn(sk: Skeleton3D, bone: int, by: Basis) -> void:
	var g := sk.get_bone_global_pose(bone)
	g.basis = by * g.basis
	sk.set_bone_global_pose(bone, g)


func _length(sk: Skeleton3D, root: int) -> float:
	return sk.get_bone_pose(root + 1).origin.length() + sk.get_bone_pose(root + 2).origin.length()


func _reach(sk: Skeleton3D, root: int, to: Transform3D, pole: Vector3) -> void:
	## Two-bone reach: put the end of the limb (root + 2) at `to`, the joint
	## between bending toward `pole`.
	var a := sk.get_bone_global_pose(root)
	var b := sk.get_bone_global_pose(root + 1)
	var c := sk.get_bone_global_pose(root + 2)
	var upper := a.origin.distance_to(b.origin)
	var lower := b.origin.distance_to(c.origin)
	var line := to.origin - a.origin
	if line.length() < 0.001:
		return
	var d := clampf(line.length(), absf(upper - lower) + 0.01, (upper + lower) * 0.9995)
	line = line.normalized()
	var bend := (pole - line * pole.dot(line)).normalized()
	var along := (upper * upper + d * d - lower * lower) / (2.0 * d)
	var joint := a.origin + line * along + bend * sqrt(maxf(upper * upper - along * along, 0.0))
	var end := a.origin + line * d
	a.basis = Basis(Quaternion((b.origin - a.origin).normalized(), (joint - a.origin).normalized())) * a.basis
	sk.set_bone_global_pose(root, a)
	b = sk.get_bone_global_pose(root + 1)
	c = sk.get_bone_global_pose(root + 2)
	b.basis = Basis(Quaternion((c.origin - b.origin).normalized(), (end - b.origin).normalized())) * b.basis
	sk.set_bone_global_pose(root + 1, b)
	sk.set_bone_global_pose(root + 2, Transform3D(to.basis, end))
