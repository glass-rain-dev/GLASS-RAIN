extends RefCounted
# A soldier going limp. When he dies his body becomes eleven rigid pieces under
# Jolt (pelvis, chest, head, the upper arms, the forearms with the hands, the
# thighs, the shins with the feet), jointed at the waist, neck, shoulders,
# elbows, hips and knees within a person's range (a knee and an elbow bend one
# way), heavily damped so he slumps rather than flops, and colliding with the
# world only (layer 1: stairs, ledges, walls; never you, the living or each
# other). Each physics tick bot.gd asks for the pose and writes it onto the
# skeleton. Once he has stopped moving (or after MAX_TIME regardless) the pieces
# are freed and the pose stays where it lies: a corpse costs nothing after that.
#
# The joints are built with the body in its rest pose, so their limits are a
# person's (a joint's zero is the pose it was built in), and only then are the
# pieces moved to the pose he died in.

const Soldier = preload("res://scripts/soldier.gd")
const Build = preload("res://scripts/build.gd")
const LAYER := 1 << 14            # it collides with the world (layer 1) only; your rounds ask for it apart (Main.shoot_dead)
const MAX_TIME := 4.0             # frozen by then however he lies, if he lies on something (_lying)
const MAX_AIR := 15.0             # ...and by then even with nothing under him (off the map)
const STILL := 0.4                # this long barely moving and he is frozen
const HUNG_MOST := 3             # hanging by a limb, let go this many times before he is left as he is
const MAX_SLIDE := 4.0            # m/s across the ground, at most
const MAX_SPIN := 12.0            # rad/s, at most
const THROW_T := 0.45             # this long after the blow it may move faster than MAX_SLIDE: the blow throwing him
# How much of the blow each piece takes, by where it struck (0 head, 1 body, 2
# legs; pieces in _spec's order: pelvis, chest, head, the arms, the legs). Shot
# high he goes over backwards round his feet; shot in the legs they are swept
# out from under him and he falls on his face.
const SHARE := [
	[0.35, 0.75, 1.0, 0.6, 0.5, 0.6, 0.5, 0.15, 0.0, 0.15, 0.0],
	[0.55, 1.0, 0.85, 0.75, 0.65, 0.75, 0.65, 0.25, 0.05, 0.25, 0.05],
	[0.6, 0.25, 0.15, 0.2, 0.2, 0.2, 0.2, 0.9, 1.0, 0.9, 1.0],
]

# the pieces: [bone, the piece it hangs from (-1 none), the bone its joint sits
# at, mass (kg at a man's size), shape]
#   shape: ["box", size, centre] / ["ball", r, centre] / ["cap", r, length, centre]
#          (centres in the bone's own space, rig units; capsules along Y)
# A brute's arms are longer: the arm lengths come from the body's own offsets.
const S := Soldier
var _spec: Array = []

var _bot: Node3D
var _sk: Skeleton3D
var _scale := 1.0
var _bodies: Array[RigidBody3D] = []
var _joints: Array[Joint3D] = []
var _shapes: Array = []           # each piece's shape and where it sits on it, for lay_out
var _lay: Array[Transform3D] = []   # where the pieces were last, in the world
var _t := 0.0
var _still_t := 0.0
var _fall_v := 0.0               # the pelvis's last downward speed, for the thud
var frozen := false
var landed := false              # set once, the moment he hits the ground hard enough to thud
var _pelvis_at := Vector3.ZERO    # where the pelvis lay when he froze
var _start_at := Vector3.ZERO     # where the pelvis was as he died
var _hung := 0                    # how many times he has been shaken loose of something he hung from by a limb
var _swing_t := 0.0               # how long he has been neither falling nor known to lie on anything
var _loose_y := INF               # ...his arms and legs going through everything until he is a body's length under this
var _skate_t := 0.0               # how long he has slid along the ground since landing
var _throw := 0.0                 # how hard the blow was (m/s)
var _chest := Transform3D.IDENTITY   # the chest's rig-space transform last step (for a step with no pieces left)

func _init(bot: Node3D, sk: Skeleton3D, scale: float, arm_len: Vector2) -> void:
	_bot = bot
	_sk = sk
	_scale = scale
	var up := arm_len.x
	var fore := arm_len.y
	_spec = [
		[S.PELVIS, -1, S.PELVIS, 14.0, ["box", Vector3(0.30, 0.20, 0.22), Vector3(0.0, 0.03, 0.0)]],
		[S.CHEST, 0, S.SPINE, 20.0, ["box", Vector3(0.36, 0.40, 0.24), Vector3(0.0, -0.02, 0.0)]],
		[S.HEAD, 1, S.NECK, 5.0, ["ball", 0.12, Vector3(0.0, 0.08, -0.01)]],
		[S.UARM_R, 1, S.UARM_R, 2.5, ["cap", 0.055, up, Vector3(0.0, -up * 0.5, 0.0)]],
		[S.FARM_R, 3, S.FARM_R, 2.0, ["cap", 0.045, fore + 0.08, Vector3(0.0, -(fore + 0.08) * 0.5, 0.0)]],
		[S.UARM_L, 1, S.UARM_L, 2.5, ["cap", 0.055, up, Vector3(0.0, -up * 0.5, 0.0)]],
		[S.FARM_L, 5, S.FARM_L, 2.0, ["cap", 0.045, fore + 0.08, Vector3(0.0, -(fore + 0.08) * 0.5, 0.0)]],
		[S.THIGH_R, 0, S.THIGH_R, 8.0, ["cap", 0.075, 0.42, Vector3(0.0, -0.21, 0.0)]],
		[S.SHIN_R, 7, S.SHIN_R, 4.5, ["cap", 0.06, 0.44, Vector3(0.0, -0.23, -0.02)]],
		[S.THIGH_L, 0, S.THIGH_L, 8.0, ["cap", 0.075, 0.42, Vector3(0.0, -0.21, 0.0)]],
		[S.SHIN_L, 9, S.SHIN_L, 4.5, ["cap", 0.06, 0.44, Vector3(0.0, -0.23, -0.02)]],
	]

# The rig's space in the world: the bot's transform and the rig's scale.
func _rig_xf() -> Transform3D:
	return _bot.global_transform * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * _scale), Vector3.ZERO)

# A bone transform in rig space -> a piece's transform in the world (unscaled).
func _to_world(m: Transform3D, b: Transform3D) -> Transform3D:
	return Transform3D(_bot.global_transform.basis.orthonormalized() * b.basis.orthonormalized(), m * b.origin)

# ... and back.
func _to_rig(m_inv: Transform3D, w: Transform3D) -> Transform3D:
	return Transform3D(_bot.global_transform.basis.orthonormalized().transposed() * w.basis, m_inv * w.origin)

# Goes limp: `push` (a velocity, m/s, world) is the blow that killed him, shared
# out over the pieces by where it struck (`part`: 0 head, 1 body, 2 legs; SHARE),
# on top of how he was moving, and turning him over the way it would.
func start(velocity: Vector3, push: Vector3, part: int) -> void:
	var m := _rig_xf()
	var s := _scale
	var mass_k := s * s * s
	# the pieces, first in the rest pose (so the joints learn a person's zero)
	for i in _spec.size():
		var sp: Array = _spec[i]
		var rb := RigidBody3D.new()
		Build.props(rb, {
			collision_layer = LAYER, collision_mask = 1, mass = float(sp[3]) * mass_k,
			linear_damp = 0.15, angular_damp = 3.0, can_sleep = true, continuous_cd = i <= 2,
		})
		var pm := PhysicsMaterial.new()
		pm.friction = 0.9
		pm.bounce = 0.0
		rb.physics_material_override = pm
		var shp: Array = sp[4]
		var cs := CollisionShape3D.new()
		match shp[0]:
			"box":
				var bs := BoxShape3D.new()
				bs.size = (shp[1] as Vector3) * s
				cs.shape = bs
				cs.position = (shp[2] as Vector3) * s
			"ball":
				var ss := SphereShape3D.new()
				ss.radius = float(shp[1]) * s
				cs.shape = ss
				cs.position = (shp[2] as Vector3) * s
			"cap":
				var cp := CapsuleShape3D.new()
				cp.radius = float(shp[1]) * s
				cp.height = maxf(float(shp[2]) * s, cp.radius * 2.0 + 0.01)
				cs.shape = cp
				cs.position = (shp[3] as Vector3) * s
		rb.add_child(cs)
		_shapes.append([cs.shape, cs.position])
		_bot.add_child(rb)
		rb.global_transform = _to_world(m, _sk.get_bone_global_rest(sp[0]))
		_bodies.append(rb)
	# the joints, at rest
	for i in range(1, _spec.size()):
		var sp: Array = _spec[i]
		var j := Generic6DOFJoint3D.new()
		_bot.add_child(j)
		j.global_transform = Transform3D(_bot.global_transform.basis.orthonormalized(), m * _sk.get_bone_global_rest(sp[2]).origin)
		_limits(j, i)
		j.node_a = j.get_path_to(_bodies[sp[1]])
		j.node_b = j.get_path_to(_bodies[i])
		_joints.append(j)
	# ...then into the pose he died in, moving as he was
	for i in _spec.size():
		var rb := _bodies[i]
		rb.global_transform = _to_world(m, _sk.get_bone_global_pose(_spec[i][0]))
		rb.linear_velocity = velocity
		rb.angular_velocity = Vector3(randf_range(-0.6, 0.6), randf_range(-0.6, 0.6), randf_range(-0.6, 0.6))
	var share: Array = SHARE[clampi(part, 0, 2)]
	for i in _spec.size():
		_bodies[i].linear_velocity += push * float(share[i])
	_throw = push.length()
	# ...and turned over by it: back round his feet, or, his legs swept, forward
	var flat := Vector3(push.x, 0.0, push.z)
	var over := Vector3.UP.cross(flat) * (0.7 if part < 2 else -0.5)
	for i in [0, 1]:
		_bodies[i].angular_velocity += over
	_start_at = _bodies[0].global_position
	_pelvis_at = _start_at
	# the knees go: the pelvis sinks a little ahead of the rest (less, the harder
	# he is thrown)
	_bodies[0].linear_velocity += Vector3(0.0, -0.8 * clampf(1.0 - _throw / 6.0, 0.3, 1.0), 0.0)

# A person's range at each joint (the joint's frame is the rig's, X right, Y up,
# Z back): a knee bends back only (-x), an elbow forward only (+x).
func _limits(j: Generic6DOFJoint3D, i: int) -> void:
	var bone: int = _spec[i][0]
	var lo := Vector3.ZERO
	var hi := Vector3.ZERO
	match bone:
		S.CHEST:                                  # the waist
			lo = Vector3(-1.0, -0.6, -0.5)
			hi = Vector3(0.6, 0.6, 0.5)
		S.HEAD:                                   # the neck
			lo = Vector3(-0.8, -1.0, -0.5)
			hi = Vector3(0.6, 1.0, 0.5)
		S.UARM_R, S.UARM_L:                       # the shoulders: wide enough that no living pose
			lo = Vector3(-1.6, -1.4, -1.6)          # (an arm across the body to a handle, a shield)
			hi = Vector3(3.0, 1.4, 1.6)             # starts outside them
		S.FARM_R, S.FARM_L:                       # the elbows
			lo = Vector3(-0.05, -0.3, -0.25)
			hi = Vector3(2.6, 0.3, 0.25)
		S.THIGH_R, S.THIGH_L:                     # the hips
			lo = Vector3(-0.6, -0.6, -0.8)
			hi = Vector3(2.0, 0.6, 0.8)
		S.SHIN_R, S.SHIN_L:                       # the knees
			lo = Vector3(-2.5, -0.3, -0.25)
			hi = Vector3(0.05, 0.3, 0.25)
	for ax in 3:
		var a: Array = [lo.x, lo.y, lo.z]
		var b: Array = [hi.x, hi.y, hi.z]
		_axis(j, ax, float(a[ax]), float(b[ax]))

func _axis(j: Generic6DOFJoint3D, ax: int, lo: float, hi: float) -> void:
	match ax:
		0:
			j.set_flag_x(Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
			j.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, lo)
			j.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, hi)
		1:
			j.set_flag_y(Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
			j.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, lo)
			j.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, hi)
		2:
			j.set_flag_z(Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
			j.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, lo)
			j.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, hi)

# One tick: the pieces' pose onto the skeleton; frozen once he has settled.
# Returns the chest's rig-space transform (the dropped gun hangs off it).
func step(delta: float) -> Transform3D:
	_t += delta
	if not intact():
		# a piece freed under him, by whatever did it (2026-12-06: a corpse on the
		# Homestead printed 7181 errors reading one): he lies as he last lay
		_freeze()
		return _chest
	var m_inv := _rig_xf().affine_inverse()
	# a safety: no piece slides or spins faster than a body could (whatever a
	# joint fighting the ground puts into it), past the moment the blow throws
	# him; falling is left alone
	var cap := MAX_SLIDE if _t > THROW_T else maxf(MAX_SLIDE, _throw * 1.15)
	for rb in _bodies:
		var v := rb.linear_velocity
		var h := Vector2(v.x, v.z)
		if h.length() > cap:
			h = h.normalized() * cap
			rb.linear_velocity = Vector3(h.x, v.y, h.y)
		if rb.angular_velocity.length() > MAX_SPIN:
			rb.angular_velocity = rb.angular_velocity.normalized() * MAX_SPIN
	var b: Array[Transform3D] = []
	_lay.clear()
	for rb in _bodies:
		_lay.append(rb.global_transform)
		b.append(_to_rig(m_inv, rb.global_transform))
	_apply(b)
	# landing: the pelvis's fall stopped short
	var vy := _bodies[0].linear_velocity.y
	if not landed and _fall_v < -1.2 and vy > _fall_v * 0.3:
		landed = true
		# down: a body on the ground drags, it doesn't skate
		for rb in _bodies:
			rb.linear_damp = 2.5
			rb.angular_damp = 5.0
	_fall_v = minf(_fall_v, vy) if vy < 0.0 else _fall_v * 0.5
	# still?
	var moving := false
	for rb in _bodies:
		if rb.linear_velocity.length_squared() > 0.04 or rb.angular_velocity.length_squared() > 0.36:
			moving = true
			break
	_still_t = 0.0 if moving else _still_t + delta
	# a body still sliding half a second after it landed is being pushed (a limb
	# caught in a wall, a joint fighting the ground), and one that has gone 3 m
	# (more, thrown hard) sideways without falling off anything has gone far enough: either way, it
	# lies where it is
	var pv := _bodies[0].linear_velocity
	if landed and pv.y < -2.5 and not _lying():
		# off the edge of what he landed on, and falling again (2026-12-28: men who
		# slid off the Causeway's deck still counted as skating along it, and half a
		# second later hung there in the air): a thrown body once more
		_airborne()
	if _loose_y < INF and _bodies[0].global_position.y < _loose_y - 1.4 * _scale:
		_loose_y = INF
		for i in range(3, _bodies.size()):
			_bodies[i].collision_mask = 1
	var skating := landed and Vector2(pv.x, pv.z).length() > 1.0 and _lying()
	_skate_t = _skate_t + delta if skating else 0.0
	var off := _bodies[0].global_position - _start_at
	var strayed := Vector2(off.x, off.z).length() > maxf(3.0, _throw * 0.8) and off.y > -1.0
	_pelvis_at = _bodies[0].global_position
	_chest = b[1]
	# never frozen in the air (asked for 2026-12-09: a body a blast threw more than
	# 3 m counted as strayed while still flying, and froze where it was): the time
	# limit and the stray only while something is under him; still, he is
	# lying on something whatever it is. (Nor on his way down past it: only once
	# his fall is over)
	var lie := (_t > MAX_TIME or (strayed and landed)) and pv.y > -1.0 and _lying()
	var still := _t > 0.6 and _still_t > STILL
	# (or swings there, never still at all: neither falling nor lying)
	_swing_t = _swing_t + delta if absf(pv.y) < 1.0 and _t > 0.6 else 0.0
	if (still or _swing_t > 1.0) and _hung < HUNG_MOST and not _lying():
		# he hangs by a foot or a hand that has gone through the edge of something
		# (a deck is a sheet: 2026-12-28, men hung by the heel off the Causeway):
		# it lets go of him
		still = false
		_still_t = 0.0
		_swing_t = 0.0
		_hung += 1
		_loose_y = _bodies[0].global_position.y
		_airborne()
		for i in range(3, _bodies.size()):
			_bodies[i].collision_mask = 0
		for rb in _bodies:
			rb.sleeping = false
	if still or _skate_t > 0.5 or _t > MAX_AIR or lie:
		_freeze()
	return b[1]

# Falling (again): nothing drags on him till he next comes down.
func _airborne() -> void:
	landed = false
	for rb in _bodies:
		rb.linear_damp = 0.15
		rb.angular_damp = 3.0

# Something solid close under his pelvis or his chest.
func _lying() -> bool:
	var space := _bot.get_world_3d().direct_space_state
	for i in [0, 1]:
		var p := _bodies[i].global_position
		var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.1, p + Vector3.DOWN * (0.6 * _scale), 1)
		if not space.intersect_ray(q).is_empty():
			return true
	return false

# What a round finds of him once he lies still (Main.shoot_dead): the pieces'
# shapes where they lay, in one area that touches nothing. Ordinary rays never
# ask for areas, so nothing else in the game knows he is there.
func lay_out() -> void:
	if _lay.size() != _spec.size():
		return
	var a := Area3D.new()
	Build.props(a, {collision_layer = LAYER, collision_mask = 0, monitoring = false, monitorable = false})
	_bot.add_child(a)
	a.global_transform = Transform3D(Basis.IDENTITY, _pelvis_at)
	var inv := a.global_transform.affine_inverse()
	for i in _shapes.size():
		var o := a.create_shape_owner(a)
		a.shape_owner_set_transform(o, inv * _lay[i] * Transform3D(Basis.IDENTITY, _shapes[i][1]))
		a.shape_owner_add_shape(o, _shapes[i][0])
	_shapes.clear()

# Are all his pieces still there?
func intact() -> bool:
	if _bodies.is_empty():
		return false
	for rb in _bodies:
		if not is_instance_valid(rb):
			return false
	return true

# The skeleton from the pieces' rig-space transforms: the simulated bones take
# theirs; the spine and the neck sit halfway between the pieces either side;
# hands and feet keep their pose on their forearm and shin.
func _apply(b: Array[Transform3D]) -> void:
	var pel: Transform3D = b[0]
	var chest: Transform3D = b[1]
	var head: Transform3D = b[2]
	var spine := Transform3D(Basis(pel.basis.get_rotation_quaternion().slerp(chest.basis.get_rotation_quaternion(), 0.5)),
		pel * (_sk.get_bone_rest(S.SPINE).origin))
	var neck := Transform3D(Basis(chest.basis.get_rotation_quaternion().slerp(head.basis.get_rotation_quaternion(), 0.5)),
		chest * (_sk.get_bone_rest(S.NECK).origin))
	_bone(S.PELVIS, pel)
	_bone(S.SPINE, pel.affine_inverse() * spine)
	_bone(S.CHEST, spine.affine_inverse() * chest)
	_bone(S.NECK, chest.affine_inverse() * neck)
	_bone(S.HEAD, neck.affine_inverse() * head)
	_bone(S.UARM_R, chest.affine_inverse() * b[3])
	_bone(S.FARM_R, (b[3] as Transform3D).affine_inverse() * b[4])
	_bone(S.UARM_L, chest.affine_inverse() * b[5])
	_bone(S.FARM_L, (b[5] as Transform3D).affine_inverse() * b[6])
	_bone(S.THIGH_R, pel.affine_inverse() * b[7])
	_bone(S.SHIN_R, (b[7] as Transform3D).affine_inverse() * b[8])
	_bone(S.THIGH_L, pel.affine_inverse() * b[9])
	_bone(S.SHIN_L, (b[9] as Transform3D).affine_inverse() * b[10])

func _bone(i: int, t: Transform3D) -> void:
	_sk.set_bone_pose_position(i, t.origin)
	_sk.set_bone_pose_rotation(i, t.basis.get_rotation_quaternion())

# Where his pelvis lies, in the world (bot.gd moves the corpse's origin there).
func pelvis_world() -> Vector3:
	return _pelvis_at if frozen or not intact() else _bodies[0].global_position

# The pose again from where the pieces lay, after bot.gd has moved the corpse's
# origin. (Never read off the pieces themselves: they hang under him and are
# moved with him, and until 2026-12-28 every corpse that had been thrown jumped
# as far again as it froze, or, having fallen, went as far under the ground.)
func reapply() -> void:
	_bodies.clear()          # (freed with this frame)
	if _lay.is_empty():
		return
	var m_inv := _rig_xf().affine_inverse()
	var b: Array[Transform3D] = []
	for w in _lay:
		b.append(_to_rig(m_inv, w))
	_apply(b)

func _freeze() -> void:
	if frozen:
		return
	frozen = true
	for j in _joints:
		if is_instance_valid(j):
			j.queue_free()
	for rb in _bodies:
		if is_instance_valid(rb):
			rb.queue_free()
	_joints.clear()

