extends Node3D
# Daybreak from his own eyes: a trunk stood under the camera, and his legs, in
# the armour of the story model (soldier.gd daybreak). Only the boots ask
# anything of the world. The camera, the capsule and the aim owe nothing to it,
# and nor does what he holds, but that looking down his supporting arm is joined
# to this shoulder (gun.gd _aim_forearm).
#
# He walks by footprints. A boot is either down, held to one spot in the world
# while he goes on over it, or in the air on its way to the next. One beat is one
# boot coming down: the right's are the even beats, the left's the odd. The step
# sounds, the camera and the gun's sway run off the same count (player.gd
# _bob_t), so it is kept whether he is looking down or not. On a slope or a stair
# the stride is short on the side where a leg would not reach: before him going
# down, behind him going up.

const Soldier = preload("res://scripts/soldier.gd")
const Bot = preload("res://scripts/bot.gd")
const Finish = preload("res://scripts/view_finish.gd")
const Armour = preload("res://scripts/player_body.gdshader")

const UNDER := 0.37         # his hips behind his eyes: a head bent to look down is forward of them
const SQUAT := 0.49         # ...crouched, bent over his knees
const WIDE := 0.13          # each boot off his middle, stood
const STAGGER := 0.03       # ...the right this far before that, the left behind it
const SPARE := 0.13         # a boot this far off its place, stood, is picked up and set right
const TWIST := 0.62         # ...or turned this far off it
const FIRST := 0.15         # how long the first step out of a stand takes
const SETTLE := 0.17        # ...and each that brings him to one
const BRAKE := 19.0         # (player.gd GROUND_ACCEL: how quickly he stops)
const LEG := Soldier.THIGH + Soldier.SHIN - 0.002

static var _mesh: ArrayMesh
static var _dark_legs: ArrayMesh          # his shadow: the legs, on the same bones...
static var _dark_top: ArrayMesh           # ...and all of him over the belt (_cast)
var _sk: Skeleton3D
var _own: MeshInstance3D                  # what of him you see, looking down
var _top: Skeleton3D
var _pool: MeshInstance3D                 # the soft dark under him, as every soldier has
var _pool_mat: StandardMaterial3D
var seen := false                         # is he looking down far enough to see himself?
var _posed := false
var _shadows: Array[MeshInstance3D] = []
var _ray := PhysicsRayQueryParameters3D.new()

# the boots, right then left, in his own space: where each is (y its lift), how
# it is turned and tipped, and for one in the air the step it is taking
var _down: Array[bool] = [true, true]
var _at: Array[Vector3] = [Vector3(WIDE, 0.0, UNDER), Vector3(-WIDE, 0.0, UNDER)]
var _yaw: Array[float] = [0.0, 0.0]
var _tip: Array[float] = [0.0, 0.0]
var _from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _from_yaw: Array[float] = [0.0, 0.0]
var _from_tip: Array[float] = [0.0, 0.0]
var _goal: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _left: Array[float] = [0.0, 0.0]        # the beat it left the floor on
var _lands: Array[float] = [0.0, 0.0]       # ...and the one it comes down on
var _far: Array[float] = [0.0, 0.0]         # how much ground the step has covered
var _gone: Array[float] = [0.0, 0.0]        # ...and how long it has been off the floor
var _floor: Array[float] = [NAN, NAN]       # the floor under each, in the world
var _up: Array[Vector3] = [Vector3.UP, Vector3.UP]

var strike_speed := 0.0     # how fast he was going as a boot came down this tick (0: none did)
var shuffled := false       # ...and whether it was only his turning on the spot that moved it
var _trod: Array[float] = [0.0, 0.0]        # how far he himself has gone since each boot last came down
var _beat := 0.0
var _rate := 0.0            # beats a second: 0 stood still
var _way := Vector3.FORWARD # the way he is going
var _facing := 0.0          # how far his hips are turned to it
var _pace := 0.0
var _drive := 0.0           # 0 a stroll, 1 a sprint
var _effort := 0.0
var _high := 0.0            # how high a boot is picked up
var _lean := 0.0            # his weight, over onto the boot that is down (+ the right)
var _aloft := false
var _loft_t := 0.0
var _last_pos := Vector3.ZERO
var _last_yaw := 0.0
var _air := 0.0
var _slide := 0.0
var _lead := 1.0
var _breath := 0.0
var _sink := 0.0            # how far his hips are let down for a boot that is lower than he is
var _climb := Vector2.ZERO       # what he has gained lately, along and up
var _fore := 1.0            # how much of his stride he takes before him: short going down,
var _aft := 1.0             # ...and behind him: short going up
var _grade := 0.0           # how steep it is, along his way

func build(player: CharacterBody3D, layer: int) -> void:
	name = "DaybreakBody"
	visible = false
	var b := Soldier.new()
	if not _mesh:
		b.daybreak_legs()
		_details(b)
		var surfaces := b.finish()
		var tx := Bot._rig_textures()
		var mats := {
			"plate": _material(tx.plate,"303237",3.1,0.52,0.34),
			"suit": _material(tx.cloth,"25262a",5.0,0.87,0.0),
			"boot": _material(tx.leather,"242528",4.0,0.67,0.0),
			"rubber": _material(tx.leather,"191a1c",6.0,0.81,0.0),
			"steel": _material(tx.gunmetal,"43464a",3.4,0.43,0.55),
		}
		_mesh = ArrayMesh.new()
		for slot in surfaces:
			var index := _mesh.get_surface_count()
			_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surfaces[slot])
			_mesh.surface_set_material(index,mats[slot])
	_sk = b.skeleton()
	add_child(_sk)
	var body := MeshInstance3D.new()
	body.mesh = _mesh
	body.layers = layer
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sk.add_child(body)
	_own = body
	_shadow_body(layer)
	_ray.collision_mask = 1
	_ray.exclude = [player.get_rid()] as Array[RID]
	# A soft contact under each sole. Only on a surface the boot can reach.
	var patch := QuadMesh.new()
	patch.size = Vector2(0.32,0.54)
	patch.orientation = PlaneMesh.FACE_Y
	var shade := StandardMaterial3D.new()
	shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.albedo_texture = Bot._blob_tex
	shade.albedo_color = Color(0,0,0,0.72)
	patch.material = shade
	_pool = MeshInstance3D.new()
	var wide := QuadMesh.new()
	wide.size = Vector2(1.3, 1.3)
	wide.orientation = PlaneMesh.FACE_Y
	_pool_mat = shade.duplicate() as StandardMaterial3D
	wide.material = _pool_mat
	_pool.mesh = wide
	_pool.layers = layer
	_pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pool)
	for i in 2:
		var shadow := MeshInstance3D.new()
		shadow.mesh = patch
		shadow.layers = layer
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_shadows.append(shadow)
		add_child(shadow)

# The shadow he throws (2026-12-28, asked for: until then only what he held threw
# one, a gun going along by itself). It is never seen but as a shadow: his whole
# body, helmet and all, but for the forearms, which are the ones on the gun. The
# trunk you see looking down leans back out of your way, so it can't be that; the
# one that throws the shadow stands as he would, over the gun, his eyes at yours.
# On what you hold's layer, so his own flashlight, at his eye, takes none of it.
func _shadow_body(layer: int) -> void:
	if _dark_legs == null:
		var legs := Soldier.new()
		legs.daybreak_legs()
		_dark_legs = _one(legs.finish())
		var top := Soldier.new()
		top._daybreak_torso(false)
		top._daybreak_head()
		_dark_top = _one(top.finish())
	_top = Soldier.new().skeleton()
	add_child(_top)
	for k in 2:
		var dark := MeshInstance3D.new()
		dark.mesh = [_dark_legs, _dark_top][k]
		dark.layers = layer
		dark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		dark.extra_cull_margin = 1.0
		(_sk if k == 0 else _top).add_child(dark)

# Every surface of it in one: a shadow has only the one stuff.
static func _one(surfaces: Dictionary) -> ArrayMesh:
	var all: Array = []
	for slot in surfaces:
		all = surfaces[slot] if all.is_empty() else Soldier._join(all, surfaces[slot])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	mesh.surface_set_material(0, StandardMaterial3D.new())
	return mesh

func _material(tx: Dictionary, tint: String, scale_uv: float, rough: float, metal: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = Armour
	mat.set_shader_parameter("grain",tx.albedo)
	mat.set_shader_parameter("relief",tx.normal)
	mat.set_shader_parameter("wear",Finish.patina())
	mat.set_shader_parameter("dye",Color(tint))
	mat.set_shader_parameter("scale_uv",scale_uv)
	mat.set_shader_parameter("rough",rough)
	mat.set_shader_parameter("metal",metal)
	return mat

# The trunk goes up out of the belt nearly straight, a little back all the way,
# so that his chest is never in the picture: a hand's breadth under the eye it
# looked enormous, and the arms laid on it a child's (2026-12-25, asked for).
# Looking straight down there is the belt, the lames of his belly and the lip of
# the cuirass going away under his chin, and his arms come in past it from where
# his shoulders are. (Before that it leant right back out of the way, with the
# legs before it, and he looked to be sat in a chair.)
static func _back(y: float) -> float:
	return 0.3 * maxf(y - 1.0, 0.0) + 0.025 * smoothstep(1.0, 1.12, y)

func _details(b: Soldier) -> void:
	var p := {Soldier.PELVIS:1.0}
	var sp := {Soldier.SPINE:1.0}
	var c := {Soldier.CHEST:1.0}
	b.body(Soldier.PELVIS)
	var line := []
	for y: float in [0.835, 0.91, 1.0, 1.08, 1.16, 1.24, 1.32, 1.4]:
		line.append(Vector3(0.0, y, 0.015 if y < 0.9 else _back(y)))
	b.tube("suit", line,
		[Vector2(0.078, 0.077), Vector2(0.163, 0.11), Vector2(0.176, 0.112), Vector2(0.158, 0.102), Vector2(0.162, 0.106),
			Vector2(0.176, 0.112), Vector2(0.186, 0.115), Vector2(0.17, 0.1)],
		Vector3.FORWARD, [p, p, p, {Soldier.PELVIS:0.5, Soldier.SPINE:0.5}, sp, {Soldier.SPINE:0.5, Soldier.CHEST:0.5}, c, c],
		2.4, true, true, 20)
	b.band("boot",Vector3(0,0.957,0),Vector3.UP,Vector2(0.19,0.128),0.06,Vector3.FORWARD,p,2.7)
	b.rbox("steel",Vector3(0.089,0.05,0.032),Vector3(0,0.954,-0.139),Vector3.ZERO,5.0)
	b.rbox("rubber",Vector3(0.053,0.021,0.009),Vector3(0,0.954,-0.156),Vector3.ZERO,5.0)
	# four lames up the belly, each lapping the one under it, rolled at the lip,
	# a rib down the middle of them and a fastener each side
	var lie := rad_to_deg(atan(0.3))
	for i in 4:
		var t := 0.046 * i
		var w: Dictionary = {Soldier.PELVIS:0.55, Soldier.SPINE:0.45} if i == 0 else sp
		var y := 1.022 + t
		var centre := Vector3(0.0, y, _back(y) - 0.002)
		var up := Vector3(0.0, 1.0, 0.3)
		var r := Vector2(0.172 + 0.04 * t, 0.118 + 0.02 * t)
		b.tube("plate", [centre - up * 0.031, centre - up * 0.026, centre - up * 0.018, centre + up * 0.022, centre + up * 0.03],
			[r * 0.93, r * 0.99, r, r * 0.95, r * 0.92], Vector3.FORWARD, [w, w, w, w, w], 3.0, false, false, 24)
		b.rbox("plate", Vector3(0.034, 0.045, 0.018), centre + Vector3(0.0, -0.002, 0.004 - r.y), Vector3(lie - 3.0, 0, 0), 3.2, w)
		for e: float in [-1.0, 1.0]:
			var pin := centre + Vector3(e * 0.113, -0.004, 0.012 - r.y)
			b.cyl("rubber", 0.011, 0.011, 0.014, pin, Vector3(lie - 90.0, -e * 22, 0), w)
			b.cyl("steel", 0.006, 0.006, 0.017, pin, Vector3(lie - 90.0, -e * 22, 0), w)
	# the cuirass over the top of them: its rolled lip, its keel, and no more of
	# it than he could ever see
	b.body(Soldier.CHEST)
	var rim := []
	for y: float in [1.166, 1.178, 1.24, 1.32, 1.4]:
		rim.append(Vector3(0.0, y, _back(y) - 0.004))
	b.tube("plate", rim, [Vector2(0.18, 0.121), Vector2(0.187, 0.128), Vector2(0.194, 0.131), Vector2(0.198, 0.13), Vector2(0.188, 0.118)],
		Vector3.FORWARD, [{Soldier.SPINE:0.5, Soldier.CHEST:0.5}, {Soldier.SPINE:0.4, Soldier.CHEST:0.6}, {Soldier.SPINE:0.2, Soldier.CHEST:0.8}, c, c],
		3.2, false, false, 26)
	b.rbox("plate", Vector3(0.018, 0.2, 0.02), Vector3(0.0, 1.29, _back(1.29) - 0.136), Vector3(lie, 0, 0), 5.0, c)
	for signum: float in [-1.0,1.0]:
		var x := 0.095*signum
		var th := Soldier.THIGH_R if signum>0 else Soldier.THIGH_L
		var sh := th+1
		var ft := th+2
		b.body(Soldier.PELVIS)
		b.rbox("boot",Vector3(0.025,0.074,0.033),Vector3(x,0.955,-0.114),Vector3(0,-signum*22,0),4.0)
		b.rbox("plate",Vector3(0.048,0.123,0.155),Vector3(signum*0.18,0.919,0),Vector3(0,0,signum*7),3.6)
		# Thigh plate binding, strap keepers, overlapping floating knee guard.
		b.body(th)
		b.band("rubber",Vector3(x,0.798,0),Vector3.UP,Vector2(0.098,0.106),0.032,Vector3.FORWARD,{th:1.0},2.6)
		b.band("boot",Vector3(x,0.64,-0.006),Vector3.UP,Vector2(0.084,0.09),0.027,Vector3.FORWARD,{th:1.0},2.6)
		b.rbox("steel",Vector3(0.039,0.048,0.027),Vector3(x+signum*0.075,0.798,-0.068),Vector3(0,-signum*42,0),4.5)
		b.rbox("rubber",Vector3(0.126,0.09,0.085),Vector3(x,0.566,-0.044),Vector3.ZERO,2.8)
		# Keep the neoprene under the knee cop round at full flexion, when
		# the weighted cloth between the two bones folds down to a crease.
		b.ball("rubber",0.069,Vector3(x,0.512,-0.014))
		# (all the thigh's: shared with the shin, its corners came out through
		# the knee as he squatted)
		b.rbox("plate",Vector3(0.119,0.064,0.052),Vector3(x,0.581,-0.071),Vector3(7,0,0),3.5)
		b.body(sh)
		for s: float in [-1.0,1.0]:
			b.cyl("rubber",0.019,0.019,0.011,Vector3(x+s*0.074,0.516,-0.027),Vector3(0,0,90))
			b.cyl("steel",0.012,0.012,0.014,Vector3(x+s*0.076,0.516,-0.027),Vector3(0,0,90))
			b.cyl("rubber",0.005,0.005,0.004,Vector3(x+s*0.037,0.533,-0.097),Vector3(90,0,0))
		b.band("boot",Vector3(x,0.29,0.008),Vector3.UP,Vector2(0.069,0.078),0.025,Vector3.FORWARD,{sh:1.0})
		b.body(ft)
		for i in 3:
			b.rbox("rubber",Vector3(0.091,0.009,0.009),Vector3(x,0.123-i*0.005,-0.085-i*0.021),Vector3(-12,0,0),3.0)
		for i in 6:
			b.rbox("rubber",Vector3(0.124,0.021,0.028),Vector3(x,0.013,0.061-i*0.048),Vector3.ZERO,5.0)

# How fast the beat goes at `speed`, in radians of the bob (PI a boot). Past a
# jog he gains ground more by the length of his stride than by its count.
static func stride_rate(speed: float, bob: float) -> float:
	var rate := 4.0 + 0.7 * minf(speed, 10.0) + 0.32 * clampf(speed - 10.0, 0.0, 10.0)
	return rate * (1.0 + 0.019 * sin(bob * 0.5) + 0.012 * cos(bob))

# Where his hips are behind his eyes: further back as he leans into a run.
func _hips(crouch: float) -> float:
	return lerpf(UNDER + 0.07 * _effort, SQUAT, crouch)

# A boot's own place, stood; going, the point its stride swings about.
func _spot(i: int, crouch: float) -> Vector3:
	var side := 1.0 if i == 0 else -1.0
	var going := minf(_effort * 1.4, 1.0)
	var off := Vector3(side * lerpf(lerpf(WIDE, 0.17, crouch), 0.085, going), 0.0,
		lerpf(lerpf(-0.02, 0.035, going), -0.25, crouch) - side * STAGGER * (1.0 - going))
	return off.rotated(Vector3.UP, _facing) + Vector3(0.0, 0.0, _hips(crouch))

# How a boot is tipped by where it is under him: the heel comes up as he leaves
# it behind, the toe is up as it meets the floor ahead.
func _tilt(off: Vector3, yaw: float) -> float:
	var along := off.dot(Vector3.BACK.rotated(Vector3.UP, yaw))
	return 0.24 * smoothstep(0.1, 0.34, -along / _fore) - lerpf(0.55, 0.95, _drive) * smoothstep(0.08, 0.46, along / _aft)

# A boot off the floor, bound for its next beat.
func _lift(i: int, goal: Vector3) -> void:
	_down[i] = false
	_left[i] = _beat
	_lands[i] = floorf(_beat + 0.001) + 1.0
	if posmod(int(_lands[i]), 2) != i:
		_lands[i] += 1.0
	_from[i] = _at[i]
	_from_yaw[i] = _yaw[i]
	_from_tip[i] = _tip[i]
	_goal[i] = goal
	_far[i] = 0.0
	_gone[i] = 0.0

# Where it is on its way. It hangs on its print a moment as it leaves the floor,
# the heel folding up behind, comes through under him with the knee before it,
# reaches out over its mark and comes straight down on it: at either end it keeps
# still in the world, or it would be seen to skate.
func _carry(i: int, u: float, crouch: float) -> void:
	var on := smoothstep(0.08, 0.88, u)
	var p := _from[i].lerp(_goal[i], on)
	p -= _way * 0.16 * (1.0 - exp(-_pace * _gone[i] / 0.16)) * (1.0 - on)
	p += _way * minf(_pace * minf((_lands[i] - _beat) / maxf(_rate, 0.1), 0.024), 0.24) * smoothstep(0.45, 0.86, u)
	p.y = _high * pow(maxf(sin(PI * u), 0.0), 0.8)
	_at[i] = p
	_yaw[i] = lerp_angle(_from_yaw[i], _facing, smoothstep(0.1, 0.85, u))
	var fold := lerpf(0.3, 0.75, _drive) * minf(_high / 0.2, 1.0) * sin(PI * minf(u / 0.64, 1.0))
	_tip[i] = lerpf(_from_tip[i] - fold, _tilt(_goal[i] - _spot(i, crouch), _facing), smoothstep(0.3, 0.92, u))

# Every tick, looked at or not. Gives back the bob.
func advance(delta: float, player: CharacterBody3D, on_ground: bool, moving: bool, crouch: float) -> float:
	var turned := angle_difference(_last_yaw, player.rotation.y)
	_last_yaw = player.rotation.y
	var went := player.basis.inverse() * (player.position - _last_pos)
	_last_pos = player.position
	var gained := went.y
	went.y = 0.0
	var speed := player.basis.inverse() * player.velocity
	speed.y = 0.0
	var pace := speed.length()
	var going := moving and on_ground and pace > 0.6
	var soft := 1.0 - exp(-17.0 * delta)
	strike_speed = 0.0
	var turn := 0.0
	if going:
		var way := atan2(-speed.x, -speed.z)
		if _rate == 0.0:
			_way = speed / pace
		else:
			_way = Vector3.FORWARD.rotated(Vector3.UP, lerp_angle(atan2(-_way.x, -_way.z), way, soft))
		_pace = lerpf(_pace, pace, soft)
		# his hips go round to the way he is going, or to the way he is backing
		turn = way if absf(way) < 1.9 else way - signf(way) * PI
	_facing = lerp_angle(_facing, clampf(turn * 0.85, -1.2, 1.2), 1.0 - exp(-12.0 * delta))
	_drive = smoothstep(3.0, 16.5, _pace)
	_effort = lerpf(_effort, 0.42 + 0.58 * _drive if going else 0.0, soft)
	if going and went.length() < 1.0:
		_climb = _climb.lerp(Vector2(went.length(), gained), 1.0 - exp(-9.0 * delta))
	else:
		_climb *= 1.0 - soft
	_grade = clampf(_climb.y / maxf(_climb.x, 0.02), -0.9, 0.9)
	_fore = 1.0 - 0.8 * maxf(-_grade, 0.0)
	_aft = 1.0 - 0.8 * maxf(_grade, 0.0)
	_loft_t = 0.0 if on_ground else _loft_t + delta
	if went.length() > 1.0 or (not on_ground and (_loft_t > 0.08 or player.velocity.y > 2.0)):
		# off the floor (or set down somewhere else): both boots drawn in under him
		_aloft = not on_ground
		_rate = 0.0
		_beat = roundf(_beat)
		for i in 2:
			_down[i] = on_ground
			_at[i] = _at[i].lerp(_spot(i, crouch), soft if _aloft else 1.0)
			_at[i].y *= 1.0 - soft if _aloft else 0.0
			_yaw[i] = lerp_angle(_yaw[i], _facing, soft)
			_tip[i] = lerpf(_tip[i], 0.0, soft)
		return fmod(_beat, 4.0) * PI
	if _aloft:
		# down: onto both, and if he is going, straight on off one of them
		_aloft = false
		_down = [true, true]
		_at[0].y = 0.0
		_at[1].y = 0.0
	var stop := Vector3.ZERO if going else speed / BRAKE     # (from here to where he will stand)
	for i in 2:
		_trod[i] += went.length()
		if _down[i]:
			_at[i] = _at[i].rotated(Vector3.UP, -turned) - went
			_yaw[i] = wrapf(_yaw[i] - turned, -PI, PI)
	if _rate == 0.0:
		var i := _lead_boot() if going else _astray(stop, crouch)
		if i < 0:
			_trod = [0.0, 0.0]          # stood square: any step from here is his turning
		if i >= 0:
			if posmod(int(_beat), 2) == i:
				_beat += 1.0
			_rate = 1.0 / (FIRST if going else SETTLE)
			_lift(i, _spot(i, crouch))
	elif going:
		_rate = lerpf(_rate, stride_rate(pace, _beat * PI) / PI, 1.0 - exp(-9.0 * delta))
	else:
		_rate = lerpf(_rate, maxf(1.0 / SETTLE, _rate), soft)
	var ahead := lerpf(lerpf(0.33, 0.3, _drive), 0.2, crouch) * _fore
	var behind := lerpf(lerpf(0.4, 0.5, _drive), 0.24, crouch) * _aft
	_high = lerpf(_high, lerpf(0.15, 0.34, _drive) * lerpf(1.0, 0.5, crouch) if going else 0.1, soft)
	_beat += _rate * delta
	for i in 2:
		var spot := _spot(i, crouch)
		var goal := spot + (_way * ahead if going else stop)
		if _down[i]:
			var off := _at[i] - spot
			_tip[i] = _tilt(off, _yaw[i])
			var due := false
			if going:
				# left behind; or its next beat is close, with the other down to stand on
				var next := floorf(_beat) + 1.0
				if posmod(int(next), 2) != i:
					next += 1.0
				due = -off.dot(_way) > behind or (_down[1 - i] and next - _beat < 0.6)
			if due or off.length() > 0.62:
				_lift(i, goal)
			continue
		_goal[i] = _goal[i].lerp(goal, 1.0 - exp(-22.0 * delta))
		var was := _at[i]
		_gone[i] += delta
		_carry(i, clampf(inverse_lerp(_left[i], _lands[i], _beat), 0.0, 1.0), crouch)
		_far[i] += Vector2(_at[i].x - was.x + went.x, _at[i].z - was.z + went.z).length()
		if _beat + 0.5 * _rate * delta >= _lands[i]:      # (to the nearest tick)
			_down[i] = true
			_at[i] = _goal[i]
			_at[i].y = 0.0
			if _far[i] > 0.12:
				strike_speed = maxf(1.0, pace)
				shuffled = _trod[i] < 0.1
			_trod[i] = 0.0
	if not going and _down[0] and _down[1]:
		_rate = 0.0
		_beat = roundf(_beat)
	var over := 0.0 if _down[0] == _down[1] else (1.0 if _down[0] else -1.0)
	_lean = lerpf(_lean, over, 1.0 - exp(-13.0 * delta))
	return fmod(_beat, 4.0) * PI

# The boot that goes first out of a stand: going sideways the one on that side,
# so his legs never cross, else the one further back.
func _lead_boot() -> int:
	if absf(_way.x) > 0.6:
		return 0 if _way.x > 0.0 else 1
	return 0 if (_at[0] - _at[1]).dot(_way) < 0.0 else 1

# Stood, or coming to a stand: the boot furthest off its place, if either is far
# enough off it to matter (-1).
func _astray(stop: Vector3, crouch: float) -> int:
	var worst := 1.0
	var which := -1
	for i in 2:
		var off := _at[i] - _spot(i, crouch) - stop
		off.y = 0.0
		var bad := maxf(off.length() / SPARE, absf(angle_difference(_yaw[i], _facing)) / TWIST)
		if bad > worst:
			worst = bad
			which = i
	return which

# Not to be seen, nor any shadow of him.
func away() -> void:
	visible = false
	seen = false
	_posed = false

# Every tick, for his shadow; `look`: he is looking down far enough to see any of
# himself. `rise`: how much of
# a stair the camera has still to climb (player.gd _step_smooth), and his hips.
func pose(delta: float, player: CharacterBody3D, grounded: bool, dip: float,
		bob: float, crouch: float, sliding: bool, rise: float, look: bool) -> void:
	var fresh := not _posed
	_posed = true
	visible = true
	seen = look
	_own.visible = look
	var soft := 1.0 if fresh else 1.0 - exp(-17.0 * delta)
	if grounded and not sliding:
		_lead = 1.0 if fmod(bob, TAU) > PI else -1.0
	_air = lerpf(_air, 0.0 if grounded else 1.0, soft)
	_slide = lerpf(_slide, 1.0 if sliding else 0.0, 1.0 - exp(-10.0 * delta) if sliding and not fresh else soft)
	_breath += delta * 2.4
	var sway := cos(bob - 0.58) * _effort
	var load := cos(2.0 * bob - 0.95) * _effort
	var still := 1.0 - _effort
	var back := _hips(crouch)
	# the boots first: his hips go where they let them
	var ankle: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var boot: Array[Basis] = [Basis.IDENTITY, Basis.IDENTITY]
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var foot := _at[i]
		var tip := _tip[i]
		if _air > 0.001:
			# one knee up before him as he goes up, the other leg left behind
			var knee := smoothstep(-4.0, 8.0, player.velocity.y)
			var hung := Vector3(side * 0.12, 0.035, back - 0.05)
			if _lead == side:
				hung += Vector3(0.0, 0.27, -0.2) * knee
			else:
				hung += Vector3(0.0, 0.08, 0.13 + 0.2 * knee)
			foot = foot.lerp(hung, _air)
			tip = lerpf(tip, -0.2 - (0.1 if _lead == side else 0.62) * knee, _air)
		foot = foot.lerp(Vector3(side * 0.16, 0.035, -0.453 + 0.05 * side), _slide)
		tip = lerpf(tip, 0.94 + 0.1 * side, _slide)
		var lift := foot.y
		# rolled over its toe with the heel up, or back on its heel with the toe up
		var a := absf(tip)
		var end := 0.2 if tip < 0.0 else 0.09
		foot += Vector3.FORWARD.rotated(Vector3.UP, _yaw[i]) * signf(-tip) * (end * (1.0 - cos(a)) + Soldier.ANKLE * sin(a)) * (1.0 - _slide)
		foot.y += end * sin(a) - Soldier.ANKLE * (1.0 - cos(a))
		var contact := _stand(i, foot, player, grounded, fresh, soft)
		var ground := Basis(Quaternion(Vector3.UP, _up[i])) * Basis(Vector3.UP, _yaw[i] * (1.0 - _slide) - side * lerpf(0.05 + 0.09 * still, 0.33, crouch))
		var under := _floor[i] - player.global_position.y
		if not _down[i] and grounded:
			# going down, the one behind him is over higher ground than he is
			foot.y -= clampf(under, 0.0, maxf(lift - 0.07, 0.0)) * (1.0 - _slide)
		ankle[i] = foot + Vector3.UP * under + ground.y * Soldier.ANKLE
		boot[i] = ground * Basis(Vector3.RIGHT, tip)
		var shadow := _shadows[i]
		shadow.visible = look and contact and lift < 0.3
		if shadow.visible:
			shadow.transform = Transform3D(ground, Vector3(foot.x, under, foot.z) + ground * Vector3(0.0, 0.012, -0.045))
			shadow.transparency = smoothstep(0.0, 0.21, lift)
	# he stands tall, gives at the knees as each boot takes him, and his weight
	# goes over onto the one that is down
	var y := lerpf(0.945, 0.47, crouch) - lerpf(0.04, -0.035, crouch) * _effort + dip * 0.6 - rise
	y -= 0.14 * absf(_grade) * _effort * (1.0 - crouch)
	y += 0.003 * sin(_breath) - 0.03 * load - 0.016 * absf(_lean) * still
	var hips := Vector3(0.033 * sway + 0.032 * _lean * still, lerpf(y, 0.235, _slide), lerpf(back, 0.3, _slide))
	var turn := _facing * 0.62 + 0.16 * cos(bob + 0.72) * _effort
	var bend := lerpf(lerpf(-0.02 - 0.12 * _effort, -0.8, crouch), 0.3, _slide)
	var belt := Basis.from_euler(Vector3(bend * 0.35, turn, -0.069 * sway - 0.045 * _lean * still))
	var low := hips.y
	for i in 2:
		if _down[i] and grounded and not sliding:
			var th := Soldier.THIGH_R if i == 0 else Soldier.THIGH_L
			var root: Vector3 = belt * (Soldier.OFFSET[th] as Vector3)
			var gap := Vector2(ankle[i].x - hips.x - root.x, ankle[i].z - hips.z - root.z).length_squared()
			low = minf(low, ankle[i].y + sqrt(maxf(LEG * LEG - gap, 0.04)) - root.y)
	_sink = lerpf(_sink, hips.y - low, 1.0 if fresh else 1.0 - exp(-26.0 * delta))
	hips.y -= _sink
	_sk.set_bone_pose_position(Soldier.PELVIS, hips)
	_sk.set_bone_pose_rotation(Soldier.PELVIS, belt.get_rotation_quaternion())
	# his chest stays to his front whatever his hips do
	_sk.set_bone_pose_rotation(Soldier.SPINE, Quaternion.from_euler(Vector3(bend * 0.35, -turn * 0.45, 0.035 * sway)))
	_sk.set_bone_pose_rotation(Soldier.CHEST, Quaternion.from_euler(Vector3(bend * 0.3, -turn * 0.5, 0.03 * sway)))
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var th := Soldier.THIGH_R if i == 0 else Soldier.THIGH_L
		var hip: Vector3 = hips + belt * (Soldier.OFFSET[th] as Vector3)
		# (never folded up closer than a leg folds)
		var near := lerpf(0.36, 0.17, maxf(crouch, _slide))
		var flat := Vector2(ankle[i].x - hip.x, ankle[i].z - hip.z).length()
		if ankle[i].distance_to(hip) < near and flat < near:
			ankle[i].y = hip.y - sqrt(near * near - flat * flat)
		var pole := Vector3(side * (0.13 + 0.095 * crouch), _slide * 0.86, -1.0).rotated(Vector3.UP, lerp_angle(turn, _yaw[i], 0.5) * (1.0 - _slide))
		var ik := Bot._two_bone(hip, ankle[i], Soldier.THIGH, Soldier.SHIN, pole, true)
		var thigh: Basis = ik[0]
		var shin: Basis = ik[1]
		_sk.set_bone_pose_rotation(th, (belt.inverse() * thigh).get_rotation_quaternion())
		_sk.set_bone_pose_rotation(th + 1, (thigh.inverse() * shin).get_rotation_quaternion())
		_sk.set_bone_pose_rotation(th + 2, (shin.inverse() * boot[i]).get_rotation_quaternion())
	_cast(player, hips, belt, turn)
	_pool_under(player, hips, grounded)

# The upper half of what throws his shadow: up from his hips to a head whose eyes
# are yours, the trunk between them as long as it has to be, and each arm from its
# shoulder to the elbow of the sleeve that is on the gun.
func _cast(player: CharacterBody3D, hips: Vector3, belt: Basis, turn: float) -> void:
	var cam: Camera3D = player._cam
	var head := Transform3D(Basis(Vector3.RIGHT, clampf(cam.rotation.x * 0.75, -0.9, 0.9)), cam.position)
	head.origin += head.basis * Vector3(0.0, -0.105, 0.115)
	var neck := head.origin + Vector3(0.0, -0.085, 0.03).rotated(Vector3.RIGHT, cam.rotation.x * 0.4)
	var up := neck - hips
	var tall := up.length()
	var lie := Basis(Quaternion(Vector3.UP, up / tall)) * Basis(Vector3.UP, turn * 0.15)
	var chest := Transform3D(lie, hips + up * 0.63)
	var at := {
		Soldier.PELVIS: Transform3D(belt, hips),
		Soldier.SPINE: Transform3D(lie, hips + up * 0.22),
		Soldier.CHEST: chest,
		Soldier.NECK: Transform3D(lie.slerp(head.basis, 0.5), neck),
		Soldier.HEAD: head,
	}
	var gun = player._weapons[player._weapon_idx] if player._weapon_idx < player._weapons.size() else null
	var held: bool = is_instance_valid(gun) and gun.visible
	for i in 2:
		var ua := Soldier.UARM_R if i == 0 else Soldier.UARM_L
		var root: Vector3 = chest * (Soldier.OFFSET[ua] as Vector3)
		var sleeve: Node3D = (gun._main_arm if i == 0 else gun._forearm) if held else null
		if sleeve != null and sleeve.has_meta("way"):
			var elbow := to_local(player.held_out(sleeve.global_transform * (sleeve.get_meta("way") as Vector3 * 0.34)))
			var way := elbow - root
			var far := maxf(way.length(), 0.05)
			var arm := Basis(Quaternion(Vector3.DOWN, way / far))
			at[ua] = Transform3D(arm * Basis.from_scale(Vector3(1.0, far / Soldier.UPPER, 1.0)), root)
			at[ua + 1] = Transform3D(arm * Basis.from_scale(Vector3.ONE * 0.01), elbow)
		else:
			# nothing in that hand: it hangs, a little bent
			var hang := Basis(Vector3.RIGHT, 0.12)
			at[ua] = Transform3D(hang, root)
			at[ua + 1] = Transform3D(hang * Basis(Vector3.RIGHT, 0.3), root - hang.y * Soldier.UPPER)
	for b: int in at:
		var over: int = Soldier.PARENT[b]
		var t: Transform3D = at[b] if over < 0 else (at[over] as Transform3D).affine_inverse() * (at[b] as Transform3D)
		_top.set_bone_pose(b, t)

# The soft dark on the floor under him, going as he leaves it.
func _pool_under(player: CharacterBody3D, hips: Vector3, grounded: bool) -> void:
	var at := Vector3(0.0, 0.0, hips.z * 0.6)
	var up := (_up[0] + _up[1]).normalized()
	var k := 1.0
	if grounded:
		at.y = (_floor[0] + _floor[1]) * 0.5 - player.global_position.y
	else:
		_ray.from = to_global(at + Vector3.UP * 0.4)
		_ray.to = to_global(at + Vector3.DOWN * 3.0)
		var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
		k = 0.0
		if not hit.is_empty() and hit.normal.y > 0.65:
			at.y = to_local(hit.position).y
			up = (global_basis.inverse() * hit.normal).normalized()
			k = 1.0 - smoothstep(0.2, 2.6, -at.y)
	_pool.visible = k > 0.01
	_pool_mat.albedo_color.a = 0.5 * k
	_pool.transform = Transform3D(Basis(Quaternion(Vector3.UP, up)), at + up * 0.035)

# The floor under a boot, kept in the world so a stair climbed doesn't take it
# along: what it stands on if it is down, eased to as it goes over it if it isn't.
func _stand(i: int, foot: Vector3, player: CharacterBody3D, grounded: bool, fresh: bool, soft: float) -> bool:
	var base := player.global_position.y
	var y := base
	var n := Vector3.UP
	var contact := false
	if grounded:
		var at := to_global(Vector3(foot.x, 0.0, foot.z) + Vector3.FORWARD.rotated(Vector3.UP, _yaw[i]) * 0.06)
		_ray.from = at + Vector3.UP * 0.56
		_ray.to = at + Vector3.DOWN * 0.55
		var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
		if not hit.is_empty() and hit.normal.y > 0.65:
			y = clampf(hit.position.y, base - 0.46, base + 0.44)
			n = global_basis.inverse() * hit.normal
			contact = true
	var k := 1.0 if fresh or not grounded or is_nan(_floor[i]) else maxf(soft, 0.55 if _down[i] else 0.4)
	_floor[i] = y if k >= 1.0 else lerpf(_floor[i], y, k)
	_up[i] = _up[i].lerp(n, k).normalized()
	return contact
