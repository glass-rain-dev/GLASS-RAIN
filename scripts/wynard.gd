extends CharacterBody3D
# BOSS: WYNARD, BLADE OF VICTORY — the program's one success: a soldier grown
# for close quarters, two metres of grafted muscle in a plate carrier, a stim
# rig plumbed into his spine, and a thermal greatsword whose edge runs hot. He
# fights like a Souls boss: every state is a stance you can read from across
# the arena, every attack is paid for with a tell before it and a window after
# it. Since 2026-12-07 (asked for: he was the easiest boss, "designed to be
# telegraphed and evadeable") the tells are short, he pursues, he blocks
# whenever he is not attacking (not always), and he fights in the air as well,
# as befits a weapon to rival Daybreak. What each attack still leaves you: jump
# his side cuts, change direction under a leaping one, flank the ward.
#
# The visor and the blade's edge say what he is doing:
#
#   KNEEL    on one knee, blade planted, head bowed. He gets up when you come
#            close, when you shoot him, or when you keep him waiting.
#   STALK    dull ember. A fighter's advance at you (round walls, not into
#            them), the blade dragging and sparking behind him. Shoot him, or
#            give him a moment, and the ward comes up (most times).
#   GUARD    COLD BLUE. His left gauntlet throws a ward up in front of him and
#            anything you put into it comes straight back, faster. He keeps
#            coming behind it, and attacks out of it a beat after it goes up
#            if you are in reach. He turns slowly: the flanks are the answer,
#            but not for long (SPIN).
#   WIND     the edge climbing to white heat, the blade drawn back over his
#            shoulder with a rising whine. This is your warning.
#   RUSH     white-hot. A straight lunge that steers only a little once it is
#            close, with a slab of black steel slamming up behind you. Sidestep
#            late and he overshoots, and as often as not turns on you with a
#            leaping cut; overshoot him into a wall (his own slab counts) and he
#            STAGGERS, unless he plants a foot on it and springs off at you.
#   SWING    white-hot. Two or three cuts (three or four stimmed, the last a
#            heavier overhead), each a quick raise with a step in, an instant
#            slam, a follow-through. The side cuts are level: jump them. Within
#            reach he cuts at once, no lunge. Back off out of reach and the next
#            cut comes through the air (the leaping cut, BOUND).
#   SKYWARD  jump near him and he springs up and cuts you out of the air, down.
#   SPIN     stay behind him and he plants, coils, and cuts a full circle. The
#            coil is the tell: get out of reach.
#   CLEAVE   keep away from him and he raises the blade straight up and drives
#            it into the floor: a fissure of fire runs along the ground at you.
#            Jump it, or step off its line.
#   LEAP     he crouches and jumps to where you are going, or up onto a ledge
#            you stand on, somersaulting over the top; a ring on the floor marks
#            where he comes down, blade first.
#   RECOVER  OPEN. After a combo, a whiffed lunge, a cleave or a leap: the
#            blade planted, the vents on his chest rig and his back thrown open
#            on red-hot heat sinks, steaming. He cannot turn and takes more than
#            double. The opening the fight is built around.
#   STAGGER  OPEN, and for longer: he ran into a wall.
#   RALLY    at half health he plants the blade, drives a stim into his neck and
#            roars: a blast that throws you back, his veins lit, the edge on fire
#            for good. Faster, longer combos, more leaps, three fissures at once.

const Sfx = preload("res://scripts/sfx.gd")
const Main = preload("res://scripts/main.gd")
const Cutscene = preload("res://scripts/cutscene.gd")
const Fx = preload("res://scripts/fx.gd")
const Projectile = preload("res://scripts/projectile.gd")
const Tex = preload("res://scripts/tex.gd")
const FortKit = preload("res://scripts/fortkit.gd")   # chamfered blocks, for his gear
const Bot = preload("res://scripts/bot.gd")            # the soldiers' textures and their limb solver
const Build = preload("res://scripts/build.gd")
const Hitbox = preload("res://scripts/hitbox.gd")
const Shotgun = preload("res://scripts/shotgun.gd")

const MAX_HP := 12600.0        # (tripled 2026-11-03 from 4200: he died far too fast)
const ARMOR_CAP := Shotgun.PELLETS * Shotgun.PELLET_DAMAGE * 0.4
const ARMOR_CAPACITY := MAX_HP * 0.55     # 6930: about 31 of the shotgun's shells, 11 of the anti-tank rifle's rounds (0.25 until 2026-12-24, asked for: 120% more)
const SURGE_TIME := 0.34
const GRAVITY := 26.0
const THEME := 12              # his score (music.gd)...
const THEME_HOT := 13          # ...and the harder one he rallies to

# ---- the body: the pelvis and the limbs the solver bends ----
const SIZE := 1.3              # 30% over a man's size: the model is built at 1 and scaled
const HIP_Y := 0.98
const THIGH := 0.48
const SHIN := 0.46
const ANKLE_Y := 0.085
const UARM := 0.33
const FARM := 0.35             # elbow to the grip in his fist
const SHOULDER := Vector3(0.29, 0.66, 0.02)    # off the pelvis; x mirrored for the left
const GRIP2 := 0.16            # the off hand, this far down the grip from the lead hand

# ---- timing: slow in, fast out, long after ----
const STALK_SPEED := 4.4       # a fighter's advance (2.6 until 2026-12-07; 2.3 until 2026-11-14). Never a strafe, never a backpedal.
const GUARD_SPEED := 3.2       # the guarded advance: the ward up and still coming
const GUARD_MIN := 1.0         # how long the ward stays up with nothing in reach...
const GUARD_MAX := 2.8
const GUARD_BEAT := Vector2(0.35, 0.9)   # ...and how soon he attacks out of it when there is
const GUARD_ODDS := 0.75       # walking open a while, the ward comes back up this often (not always)...
const OPEN_MIN := 0.6          # ...after this long open
const OPEN_MAX := 1.6
const GUARD_AFTER := 0.7       # back on his feet after an attack or an opening, the ward first this often
const ENGAGE := 20.0           # inside this (and in sight) he winds up: the lunge covers ~26 m
const PRESSURE_GUARD := 50.0   # damage taken walking open before the ward snaps up (140 until 2026-12-07)
const WIND_TIME := 0.62        # the tell (0.9 until 2026-12-07)
const RUSH_SPEED := 25.0       # (21.5 until 2026-12-07, 19 until 2026-11-14)
const RUSH_TURN_FAR := 5.5     # rad/s: on the way in he follows you...
const RUSH_COMMIT := 5.5       # ...until he is this close, when the line is set...
const RUSH_TURN := 0.9         # ...and bends only a little. Dodge inside this, not before.
const RUSH_MAX := 1.05
const LEAD_MAX := 0.9          # seconds ahead he aims: steady movement gets read, a juke does not
const PASS_TURN := 0.5         # run past you by a lunge, he turns on you with a leaping cut this often...
const PASS_TURN_HOT := 0.8     # ...(stimmed)
const WALL_SPRING := 0.4       # driven at a wall by a lunge, he springs off it at you this often...
const WALL_SPRING_HOT := 0.7   # ...(stimmed), rather than going into it
const REACH := 3.1 * SIZE
const CLOSE_CUT := 1.2         # within REACH and this he cuts at once, no lunge: the raise is the only tell
const SWING_RAISE := 0.27      # the blade goes up: this is the tell for each cut (0.34 until 2026-12-07)
const SWING_SLAM := 0.09       # and comes down, all at once
const SWING_FOLLOW := 0.2      # the weight carrying through
const SWING_DMG := 24.0
const SWING_ARC := 0.0         # dot(facing, toward you) needed to be hit: his whole front half
const SWING_REACH := 1.4       # past REACH the blade still finds you (a greatsword on a 2.6 m man)
const SWING_TURN := 4.5        # rad/s he turns through a raise (3 until 2026-12-07)
const SWING_OVER := 1.2        # a side cut is a level sweep: your feet this far over his, you have jumped it (not the overhead or the leaping cut)
const OVERHEAD_RAISE := 0.4    # the stimmed last cut: a bigger raise...
const OVERHEAD_DMG := 32.0     # ...for a heavier blow that reaches further and wider
const STEP_IN := 8.0           # the lunging step he takes into each cut...
const STEP_MAX := 11.0         # ...up to this, the further you have backed off: walking off does not get you clear, a sprint does
const LUNGE_CUT := 0.12        # out of a lunge the first cut comes at once: sidestep the lunge, do not wait it out
const BOUND_TIME := 0.42       # the leaping cut: in the air this long, the blade over his head...
const BOUND_APEX := 1.5        # ...this high...
const BOUND_MAX := 12.0        # ...from as far as this: back off from his combination and the next cut comes through the air
const BOUND_DMG := 28.0
const RECOVER := 1.05          # the opening after a combo (1.6 until 2026-12-07)
const WHIFF_RECOVER := 1.4     # a missed lunge leaves him further out of position
const STAGGER := 2.2           # a lunge into a wall: the longest opening he gives
# the spin: what he does about you standing behind him
const SPIN_RANGE := 4.6 * SIZE        # inside this and out of his front...
const SPIN_AFTER := 0.7        # ...for this long while he walks...
const GUARD_FLANK := 1.0       # ...or this long while he guards, and he spins
const SPIN_TELL := 0.42
const SPIN_TIME := 0.38
const SPIN_HOLD := 0.5
const SPIN_REACH := 5.5
const SPIN_DMG := 22.0
# the cleave: what he does about you keeping away
const CLEAVE_AFTER := 2.2      # seconds kept beyond ENGAGE before he answers it
const CLEAVE_CD := 6.0
const CLEAVE_TELL := 0.62
const CLEAVE_HOLD := 0.6       # the blade in the floor afterwards: open
const FISSURE_SPEED := 21.0
const FISSURE_LEN := 38.0
const FISSURE_DMG := 20.0
const FISSURE_HALF := 1.7      # how close to its line the fissure burns you
# the leap (stimmed)
const LEAP_MIN := 9.0          # the leap: from this far (both halves of the fight since 2026-12-07)...
const LEAP_MAX := 28.0
const LEAP_UP := 1.4           # ...or from any distance to you on a ledge this far over him
const LEAP_CD := 9.0           # (x0.6 stimmed)
const LEAP_TELL := 0.45
const LEAP_FLIGHT := 0.9
const LEAP_APEX := 6.0         # flattened under a roof; with no headroom he lunges instead
const LEAP_RADIUS := 5.0       # (x1.2 stimmed)
const LEAP_DMG := 26.0
const LEAP_RECOVER := 0.8      # the blade in the floor where he came down: open (x0.75 stimmed)
const FLIP_AT := 1.25          # the somersault turns him about this height

const SKY_RANGE := 7.5         # the rising cut: you in the air within this of him...
const SKY_MIN := 0.6           # ...your feet this far over his (on the way up)...
const SKY_TOP := 7.0           # ...and no higher, and he springs up and meets you there
const SKY_TELL := 0.12
const SKY_RISE := 0.26
const SKY_UNDER := 1.0         # his feet this far under yours at the top: the blade, not his body, meets you
const SKY_DMG := 22.0
const SKY_CD := 3.5            # (x0.7 stimmed)
const SKY_SETTLE := 0.3
# the rally
# What is in his way (2026-12-29, asked for: "wynard gets stuck on the stage and
# chandilier a lot, and it really caps his effectiveness"). Nothing this high or
# lower over his feet is a wall to him: he goes over it or up onto it, walking or
# in the middle of a lunge. Until then a chandelier 0.7 m high staggered him, and
# kept between you it held him off for the whole fight.
const HURDLE := 1.85           # (the stage is 1.4)
const HURDLE_STEP := 0.4       # how closely the ground ahead of him is read...
const HURDLE_FAR := 8.0        # ...and how far
const JAM_WAIT := 0.45         # walking and getting nowhere for this long, he sidesteps...
const JAM_STEP := 0.45         # ...for this long, one hand and then the other

const RALLY_TIME := 2.6
const RALLY_PUSH := 9.0
# waking
const WAKE_RANGE := 26.0
const WAKE_WAIT := 9.0         # seconds after the hatch opens before he stops waiting for you
const RISE_TIME := 1.9
# stimmed: everything a little sooner
const HOT_SPEED := 1.3
const HOT_WIND := 0.46
const HOT_RECOVER := 0.85
const HOT_CLEAVE_TELL := 0.48

# ---- what each state costs him when you hit it ----
const COMMIT_MULT := 1.15      # winding, lunging, swinging: hittable, not helpless (1.35 until 2026-12-07, when he attacked half as often)
const OPEN_MULT := 2.2         # recovering: punish him
const INTRO_GUARD := 0.1       # knelt and rising: 90% off (2026-12-15, asked for: shot from the stage's far end before he was up)
const RALLY_MULT := 0.25       # the stim going in: he shrugs most of it off
const HEADSHOT := 1.1          # a round in the helmet: his armour is "top of the line" (1.5, the soldiers', until 2026-12-09, asked for)
const PARRY_ARC := 0.22        # dot(facing, toward attacker) the ward covers
const PARRY_CD := 0.17         # sustained fire leaks between parries...
const BLOCK_SOAK := 0.35       # ...and lands on plate for a third
const REFLECT_FRAC := 0.36     # what a round he sends back does to you: this much of what it would have done to him...
const REFLECT_MIN := 5.4       # ...no less than this
const REFLECT_MAX := 20.4      # ...and no more (0.60, 9 and 34 until 2026-12-24, asked for: 40% off all of it)
const REFLECT_SPEED := 72.0

const WALL_LIFE := 3.1
const WALL_W := 8.0
const WALL_H := 4.4
const WALL_BACK := 3.7         # how far behind you the slab comes up

# the colour language, one per stance
const COL_EMBER := Color(1.0, 0.36, 0.10)
const COL_BLAZE := Color(1.0, 0.66, 0.34)
const COL_GUARD := Color(0.40, 0.72, 1.0)
const COL_SPENT := Color(0.40, 0.05, 0.03)
const COL_CORE := Color(1.0, 0.16, 0.05)     # exposed: hit it
const COL_STIM := Color(1.0, 0.42, 0.06)     # his veins, once the stim is in
const COL_FLUID := Color(1.0, 0.64, 0.16)    # the stim in its canisters

var is_boss := true
var _hp := MAX_HP
var _armor := ARMOR_CAPACITY
var _surge_left := 0.0
var _surge_origin := Vector3.ZERO
var _surge_mat: ShaderMaterial
var _plates: Array[MeshInstance3D] = []
var _dead := false
var _player: Node3D
var _shape: CollisionShape3D
var _hitbox: StaticBody3D            # the whole of him, for the rounds (he walks on a narrower capsule)
const HITBOX_LAYER := 1 << 9         # rays find it, nothing walks into it
const WALK_RADIUS := 0.42            # through any way the navmesh leaves (his height already clears the doors)
var _state := "kneel"
var _in := 0.0                 # time in the current state
var _dur := 0.0                # how long this guard or opening lasts
var _did := false              # the one moment of the current state (a slam, a cut, the roar) has happened
var _hot := false              # stimmed: the second half of the fight
var _rally_due := false
var _rallied := false           # the rally has begun: it only ever happens once
var _woken := false
var _intro_done := false        # the story: his say, once, as he stands (Cutscene.wynard_intro)
var _parry_cd := 0.0
var _pressure := 0.0           # damage taken during the current stalk
var _rush_dir := Vector3.FORWARD
var _chain := 0                # lunges thrown back to back (stimmed)
var _pvel := Vector3.ZERO      # your ground velocity, as he reads it
var _pprev := Vector3.ZERO
var _swing_n := 0
var _swing_t := 0.0
var _swing_hit := false
var _behind_t := 0.0
var _far_t := 0.0
var _cleave_cd := 2.0
var _leap_cd := 0.0
var _combo := 2                # cuts in this combination
var _bound := false            # this cut is a leaping one
var _turn_back := false        # this lunge, missed, turns on you...
var _spring := false           # ...and springs off a wall
var _beat := 0.0               # in the guard this long before he attacks out of it
var _open_t := 0.0             # walking open this long before the ward comes back up
var _sky_cd := 0.0
var _sky_phase := 0            # the rising cut: 0 coiled, 1 going up, 2 coming down, 3 landed
var _plunged := false          # this opening is the leap's: the blade in point first
var _flip_a := 0.0             # the somersault, posed
var _air := false              # in a placed flight (_fly)
var _fly_from := Vector3.ZERO
var _fly_to := Vector3.ZERO
var _fly_apex := 0.0
var _fly_time := 1.0
var _fly_t := 0.0
var _fly_rise := false
var _fly_late := 0.0           # 1: up first and then forward, for a thing right in front of him
var _hop := false              # going over something, whatever he was at: it waits till he is down
var _hop_cd := 0.0
var _jam_t := 0.0              # walking and getting nowhere...
var _jam_at := Vector3.ZERO
var _side_t := 0.0             # ...so stepping aside
var _side := 1.0
var _marker: MeshInstance3D
var _t := 0.0
var _home := Vector3.ZERO
var _los := false
var _lane := false             # a clear run along the floor to you: what a lunge needs (and you not up a ledge over him: he would only run into its face)
var _wind_cd := 0.0            # a lunge stopped dead at its start: he walks a moment before trying again
var _los_t := 0.0
var _path := PackedVector3Array()
var _path_i := 0
var _path_t := 0.0
var _walk_dir := Vector3.FORWARD
var _flinch := 0.0
var _ward_flash := 0.0

# ---- the model ----
var _lean: Node3D              # everything, pivoting at the feet: the lunge
var _torso: Node3D             # everything above the pelvis: hunch, twist, sway
var _head: Node3D
var _pack: Node3D              # the stim and cooling rig on his back
var _coat: Node3D
var _sword: Node3D             # its origin is the lead hand on the grip
var _uarm: Array[Node3D] = []  # [right, left]
var _farm: Array[Node3D] = []
var _thigh: Array[Node3D] = []
var _shin: Array[Node3D] = []
var _foot: Array[Node3D] = []
var _flaps: Array[Node3D] = [] # vent covers: the chest pair, then the pack's
var _kit := {}                 # node -> {material -> SurfaceTool}, until baked
var _visor: StandardMaterial3D
var _edge: StandardMaterial3D
var _heat: StandardMaterial3D
var _veins: StandardMaterial3D
var _fluid: StandardMaterial3D
var _emitter: StandardMaterial3D
var _edge_light: OmniLight3D
var _core_light: OmniLight3D
var _ward: MeshInstance3D
var _ward_mat: StandardMaterial3D
var _steam: CPUParticles3D
var _sparks: CPUParticles3D
var _embers: CPUParticles3D
var _col := COL_EMBER          # current glow colour, eased toward the stance's
var _glow_k := 0.1
var _guard_k := 0.0
var _core_k := 0.0
var _vein_k := 0.0
# the pose, eased toward each stance's
var _sw_pos := Vector3(0.02, 1.12, -0.52)
var _sw_q := Quaternion.IDENTITY
var _two_k := 1.0
var _hunch := 0.3
var _drop := 0.42
var _lean_a := 0.0
var _twist := 0.0
var _kneel_k := 1.0
var _tuck := 0.0
var _gait := 0.0
var _stance := Vector2(0.15, 0.0)
var _free_l := Vector3(-0.36, 1.0, 0.02)
var _head_rot := Vector2(-0.55, 0.0)
var _coat_x := 0.0

static var _mats := {}
static var _dot_tex: ImageTexture

static func _dot() -> ImageTexture:
	if _dot_tex == null:
		_dot_tex = Tex.blob()
	return _dot_tex

var still := false     # set before add_child: the title screen's Wynard, knelt and switched off (no bar, no music; with no player he never stirs)

func _ready() -> void:
	add_to_group("bots")
	_player = get_tree().get_first_node_in_group("player")
	_home = global_position
	_build_model()
	_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45 * SIZE
	cap.height = 2.05 * SIZE
	_shape.shape = cap
	_shape.position.y = 1.025 * SIZE
	add_child(_shape)
	# He is wider than the ways the navmesh leaves (made for a 0.5 m man), and
	# wedged in doorways: he walks on a narrower capsule, and the rounds find all
	# of him on a hitbox his size (as the Bad Man's, the Mangler's, a brute's).
	_hitbox = Hitbox.new()
	Build.props(_hitbox, {body = self, collision_layer = HITBOX_LAYER, collision_mask = 0})
	_hitbox.add_to_group("bot_part")
	var hs := CollisionShape3D.new()
	var hc := CapsuleShape3D.new()
	hc.radius = cap.radius
	hc.height = cap.height
	hs.shape = hc
	hs.position.y = _shape.position.y
	_hitbox.add_child(hs)
	add_child(_hitbox)
	cap.radius = WALK_RADIUS
	if not still:
		get_tree().call_group("game", "boss_bar_init", "WYNARD, BLADE OF VICTORY", 4, true)
		get_tree().call_group("game", "claim_music", THEME)
	_set_state("kneel")
	_sw_q = Quaternion(_blade(Vector3.DOWN, 0.0))
	for i in 4:
		_animate(0.5)              # settle into the kneel before the first frame shows him

# The Bad Man listens for swings on the whole group; Wynard does not care.
func melee_swung(_pos: Vector3) -> void:
	pass

# ------------------------------------------------------------------ model ----

static func _gear(key: String) -> StandardMaterial3D:
	if _mats.is_empty():
		var tx := Bot._rig_textures()
		_mats["fatigue"] = _surf(tx["cloth"], Color(0.215, 0.212, 0.195), 3.0, 0.95, 0.0)
		_mats["coat"] = _surf(tx["cloth"], Color(0.075, 0.075, 0.08), 2.2, 0.9, 0.0)
		_mats["armor"] = _surf(tx["gunmetal"], Color(0.265, 0.276, 0.285), 1.78, 0.54, 0.42)
		_mats["steel"] = _surf(tx["plate"], Color(0.49, 0.49, 0.475), 1.8, 0.39, 0.72)
		_mats["skin"] = _surf(tx["skin"], Color(0.5, 0.46, 0.45), 3.0, 0.6, 0.0)   # drained, grey-pale
		_mats["leather"] = _surf(tx["leather"], Color(0.14, 0.13, 0.12), 3.0, 0.7, 0.0)
		var k := Build.mat({albedo_color = Color(0.035, 0.035, 0.04), roughness = 0.55, metallic = 0.3})
		_mats["black"] = k
	return _mats[key]

# Textured in each part's own space, so the weave and the plate move with him.
static func _surf(t: Dictionary, tint: Color, uv: float, rough: float, metal: float) -> StandardMaterial3D:
	var m := Build.mat({
		albedo_texture = t["albedo"], albedo_color = tint, roughness = rough, metallic = metal,
		normal_enabled = true, normal_texture = t["normal"], normal_scale = 0.8, uv1_triplanar = true,
		uv1_scale = Vector3.ONE * uv,
		texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC,
	})
	return m

func _glow_mat(col: Color, e: float) -> StandardMaterial3D:
	var m := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, emission_enabled = true, emission = col,
		emission_energy_multiplier = e, albedo_color = col,
	})
	return m

func _put(node: Node3D, mat: Material) -> SurfaceTool:
	if not _kit.has(node):
		_kit[node] = {}
	var d: Dictionary = _kit[node]
	if not d.has(mat):
		var t := SurfaceTool.new()
		t.begin(Mesh.PRIMITIVE_TRIANGLES)
		d[mat] = t
	return d[mat]

static func _xf(pos: Vector3, rot: Vector3) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z))), pos)

# A block with chamfered edges (bevel -1: a share of its thinnest side).
func _box(node: Node3D, mat: Material, size: Vector3, pos: Vector3, rot := Vector3.ZERO, bevel := -1.0) -> void:
	var b := bevel if bevel >= 0.0 else minf(0.03, minf(size.x, minf(size.y, size.z)) * 0.2)
	FortKit._chamfer(_put(node, mat), size * 0.5, b, _xf(pos, rot))

# A capped cylinder, or a cone (r1 at the top), along its own Y.
func _cyl(node: Node3D, mat: Material, r0: float, r1: float, h: float, pos: Vector3, rot := Vector3.ZERO, seg := 10) -> void:
	FortKit._frustum(_put(node, mat), r0, r1, h, seg, _xf(pos, rot), true, r1 > 0.001)

# A rod from a to b: hoses, an antenna, a glowing line.
func _rod(node: Node3D, mat: Material, a: Vector3, b: Vector3, r: float, seg := 6) -> void:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT).normalized()
	FortKit._frustum(_put(node, mat), r, r, a.distance_to(b), seg, Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5), true, true)

func _face(node: Node3D, mat: Material, a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
	var n := (b - a).cross(c - a).normalized()
	if n.dot(out) < 0.0:
		n = -n
	FortKit._tri(_put(node, mat), a, b, c, n, n, n, n)

func _bake() -> void:
	for node: Node3D in _kit:
		var d: Dictionary = _kit[node]
		for mat: Material in d:
			var am: ArrayMesh = (d[mat] as SurfaceTool).commit()
			if am.get_surface_count() == 0:
				continue
			am.surface_set_material(0, mat)
			var mi := MeshInstance3D.new()
			mi.mesh = am
			node.add_child(mi)
			if node != _sword and mat in [_mats["armor"], _mats["steel"], _mats["coat"], _mats["fatigue"], _mats["black"]]:
				_plates.append(mi)
	_kit.clear()

func _node(parent: Node3D, pos := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n

const Art = preload("res://scripts/boss_art.gd")
const Strike = preload("res://scripts/boss_fx.gd")
var _cut: Strike.Sweep
var _land_k := 0.0
const DUST := Color(0.51,0.445,0.39,0.38)

func _impact(at: Vector3, weight: float) -> void:
	_land_k=weight
	Strike.ground(get_tree().current_scene,at,DUST,weight)

func _build_model() -> void:
	var fat := _gear("fatigue")
	var arm := _gear("armor")
	var steel := _gear("steel")
	var skin := _gear("skin")
	var lea := _gear("leather")
	var blk := _gear("black")
	var coat := _gear("coat")
	_visor = _glow_mat(COL_EMBER, 1.0)
	_edge = _glow_mat(COL_EMBER, 1.0)
	_heat = _glow_mat(COL_CORE, 0.0)
	_heat.albedo_color = Color(0.05, 0.02, 0.015)
	_veins = _glow_mat(COL_STIM, 0.0)
	_veins.albedo_color = Color(0.22, 0.16, 0.17)
	_fluid = _glow_mat(COL_FLUID, 1.4)
	_emitter = _glow_mat(COL_GUARD, 0.4)
	var amber := _glow_mat(Color(1.0, 0.55, 0.15), 2.5)

	_lean = _node(self)
	_lean.scale = Vector3.ONE * SIZE   # (everything posed inside it is posed at 1)
	_torso = _node(_lean, Vector3(0.0, HIP_Y, 0.0))

	# ---- pelvis and belt: a battle belt with pouches, the coat hung off it ----
	_box(_torso, fat, Vector3(0.40, 0.22, 0.27), Vector3(0.0, 0.0, 0.0), Vector3.ZERO, 0.05)
	_box(_torso, lea, Vector3(0.44, 0.07, 0.30), Vector3(0.0, 0.10, 0.0))
	_box(_torso, steel, Vector3(0.08, 0.05, 0.02), Vector3(0.0, 0.10, -0.155))
	for sx in [1.0, -1.0]:
		_box(_torso, lea, Vector3(0.09, 0.12, 0.12), Vector3(sx * 0.235, 0.03, -0.03))
	_box(_torso, fat, Vector3(0.16, 0.12, 0.08), Vector3(0.09, 0.03, 0.17))

	# ---- the trunk: grafted mass under fatigues, a plate carrier over it ----
	_box(_torso, fat, Vector3(0.36, 0.26, 0.25), Vector3(0.0, 0.27, 0.0), Vector3.ZERO, 0.05)
	_box(_torso, fat, Vector3(0.52, 0.32, 0.31), Vector3(0.0, 0.53, 0.0), Vector3.ZERO, 0.07)
	for sx in [1.0, -1.0]:
		_box(_torso, fat, Vector3(0.17, 0.19, 0.25), Vector3(sx * 0.25, 0.63, 0.0), Vector3(0, 0, sx * -15), 0.05)
		_box(_torso, arm, Vector3(0.05, 0.22, 0.30), Vector3(sx * 0.26, 0.40, 0.0))        # cummerbund
		_box(_torso, arm, Vector3(0.09, 0.05, 0.38), Vector3(sx * 0.15, 0.72, 0.0))        # shoulder straps
		# ballistic shoulder plates, two lames
		# Two dished scales ride over each other on the shoulder.
		for j in 2:
			var mount:=_xf(Vector3(sx*(.324+.051*j),.742-.075*j,0),Vector3(0,0,sx*(-20-17*j)))
			Art.shell(_put(_torso,arm),[[-.06,.116,.159,0],[-.046,.123,.166,0],
				[.003,.102,.146,0],[.033,.064,.083,0]],.68,16,mount)
			Art.shell(_put(_torso,steel),[[-.048,.124,.167,0],[-.041,.123,.166,0]],.68,16,mount)
	_box(_torso, arm, Vector3(0.41, 0.40, 0.07), Vector3(0.0, 0.49, -0.18))              # front plate
	_box(_torso, arm, Vector3(0.41, 0.42, 0.07), Vector3(0.0, 0.50, 0.18))               # back plate
	for k in 3:
		_box(_torso, lea, Vector3(0.10, 0.13, 0.055), Vector3((float(k) - 1.0) * 0.12, 0.36, -0.235))
		var x:float=(k-1)*.12
		_box(_torso,lea,Vector3(.104,.059,.024),Vector3(x,.396,-.263))
		_box(_torso,blk,Vector3(.031,.052,.014),Vector3(x,.369,-.275))
		_cyl(_torso,steel,.009,.009,.008,Vector3(x,.356,-.283),Vector3(90,0,0))
	for s in [-1,1]:
		_box(_torso,lea,Vector3(.057,.13,.035),Vector3(.142*s,.695,-.199),Vector3(0,0,10*s))
		var edge:float=.208*s
		_rod(_torso,steel,Vector3(edge,.35,-.195),Vector3(edge,.658,-.195),.007,6)
	for y in [.467,.501,.535]:
		_box(_torso,lea,Vector3(.389,.022,.016),Vector3(0,y,-.217))
	_box(_torso, lea, Vector3(0.07, 0.12, 0.06), Vector3(-0.16, 0.60, -0.235))           # radio
	_rod(_torso, blk, Vector3(-0.17, 0.66, -0.22), Vector3(-0.21, 1.02, -0.14), 0.006, 4)
	_box(_torso, amber, Vector3(0.02, 0.012, 0.01), Vector3(0.16, 0.66, -0.217))         # a status light
	# the chest vents: two heat sinks behind hinged covers
	for sx in [1.0, -1.0]:
		_box(_torso, _heat, Vector3(0.12, 0.075, 0.016), Vector3(sx * 0.09, 0.60, -0.212))
		var flap := _node(_torso, Vector3(sx * 0.09, 0.64, -0.219))
		_box(flap, arm, Vector3(0.135, 0.085, 0.02), Vector3(0.0, -0.0425, 0.0))
		_flaps.append(flap)
	# neck and collar
	_cyl(_torso, fat, 0.088, 0.08, 0.15, Vector3(0.0, 0.80, 0.01))      # a gaiter over a neck like a bull's
	_box(_torso, arm, Vector3(0.29, 0.07, 0.25), Vector3(0.0, 0.745, 0.02))

	# ---- the rig on his back: stim canisters, a heat sink, hoses into his neck ----
	_pack = _node(_torso, Vector3(0.0, 0.48, 0.245))
	_box(_pack, arm, Vector3(0.34, 0.40, 0.10), Vector3.ZERO)
	for sx in [1.0, -1.0]:
		_cyl(_pack, _fluid, 0.048, 0.048, 0.26, Vector3(sx * 0.10, 0.03, 0.075), Vector3.ZERO, 12)
		_cyl(_pack, steel, 0.057, 0.057, 0.035, Vector3(sx * 0.10, 0.175, 0.075), Vector3.ZERO, 12)
		_cyl(_pack, steel, 0.057, 0.057, 0.035, Vector3(sx * 0.10, -0.115, 0.075), Vector3.ZERO, 12)
		_rod(_torso, blk, Vector3(sx * 0.10, 0.68, 0.32), Vector3(sx * 0.06, 0.84, 0.07), 0.017)
	_box(_pack, blk, Vector3(0.30, 0.022, 0.022), Vector3(0.0, 0.10, 0.13))
	_box(_pack, blk, Vector3(0.30, 0.022, 0.022), Vector3(0.0, -0.04, 0.13))
	_box(_pack, _heat, Vector3(0.26, 0.07, 0.05), Vector3(0.0, -0.165, 0.055))
	var bflap := _node(_pack, Vector3(0.0, -0.13, 0.085))
	_box(bflap, arm, Vector3(0.28, 0.08, 0.02), Vector3(0.0, -0.04, 0.0))
	_flaps.append(bflap)

	# ---- the head: a ballistic helmet, a faceplate, one burning slit ----
	_head = _node(_torso, Vector3(0.0, 0.80, 0.0))
	Art.shell(_put(_head,arm),[[.061,.106,.122,.008],[.125,.133,.15,.006],
		[.225,.148,.154,.005],[.278,.133,.139,.012],[.32,.085,.102,.017],[.332,.032,.054,.014]],.71,24)
	Art.shell(_put(_head,blk),[[.21,.147,.158,.003],[.227,.151,.173,-.01],[.24,.149,.167,-.007]],.61,24)
	Art.shell(_put(_head,steel),[[.23,.152,.174,-.01],[.237,.15,.172,-.01]],.61,24)
	for sx in [1.0, -1.0]:
		_box(_head, blk, Vector3(0.035, 0.09, 0.12), Vector3(sx * 0.135, 0.13, 0.01))
		_box(_head, blk, Vector3(0.02, 0.035, 0.17), Vector3(sx * 0.137, 0.21, 0.0))
		_cyl(_head, steel, 0.032, 0.03, 0.06, Vector3(sx * 0.085, 0.055, -0.135), Vector3(0, 0, 90))
		Art.strand(_put(_head,steel),[Vector3(.119*sx,.19,-.11),Vector3(.107*sx,.114,-.152),
			Vector3(.064*sx,.053,-.156)],[.014,.012,.009])
		_cyl(_head,arm,.058,.055,.048,Vector3(sx*.151,.138,.021),Vector3(0,0,90),14)
		_cyl(_head,steel,.028,.028,.008,Vector3(sx*.176,.138,.021),Vector3(0,0,90),12)
	_box(_head, arm, Vector3(0.215, 0.15, 0.05), Vector3(0.0, 0.12, -0.14), Vector3(-6, 0, 0), 0.02)
	_box(_head, _visor, Vector3(0.17, 0.024, 0.012), Vector3(0.0, 0.165, -0.167))
	Art.shell(_put(_head,blk),[[.015,.054,.031,-.131],[.046,.071,.043,-.14],
		[.105,.085,.036,-.144],[.141,.061,.017,-.15]],.59,14)
	for j in 4:
		_box(_head,steel,Vector3(.095-.009*j,.005,.009),Vector3(0,.106-.016*j,-.181))
	_box(_head, blk, Vector3(0.06, 0.035, 0.05), Vector3(0.0, 0.27, -0.135))
	_box(_head, amber, Vector3(0.02, 0.014, 0.01), Vector3(0.0, 0.27, -0.162))
	_box(_head, blk, Vector3(0.08, 0.05, 0.04), Vector3(0.0, 0.20, 0.15))

	# ---- the coat: long tails off the belt, open at the front ----
	_coat = _node(_torso, Vector3(0.0, 0.08, 0.10))
	_box(_coat, coat, Vector3(0.30, 0.66, 0.025), Vector3(0.0, -0.33, 0.07), Vector3(8, 0, 0))
	for sx in [1.0, -1.0]:
		_box(_coat, coat, Vector3(0.18, 0.62, 0.025), Vector3(sx * 0.22, -0.31, 0.0), Vector3(6, sx * 28, 0))

	# ---- arms, each two segments the solver lays from shoulder to grip. A
	# segment runs down its own -Y; its +Z is the elbow's outside ----
	for side in 2:
		var u := _node(_torso)
		var f := _node(_torso)
		_uarm.append(u)
		_farm.append(f)
		Art.shell(_put(u,fat),[[-.372,.048,.056,0],[-.326,.077,.084,0],[-.275,.074,.08,0],
			[-.239,.091,.092,0],[-.199,.087,.085,0],[-.133,.105,.096,0],[-.025,.094,.098,0],[.044,.06,.057,0]],.9)
		Art.shell(_put(u,blk),[[-.13,.107,.099,0],[-.087,.106,.102,0]],.84)
		# the forearms are bare: grafted muscle, the implant lines under the skin
		Art.shell(_put(f,skin),[[-.293,.047,.046,0],[-.191,.062,.062,0],[-.108,.081,.076,0],
			[-.041,.083,.08,0],[.024,.064,.061,0]],.92)
		_box(f, _veins, Vector3(0.012, 0.2, 0.01), Vector3(0.03, -0.12, -0.069))
		_box(f, _veins, Vector3(0.012, 0.16, 0.01), Vector3(-0.035, -0.14, -0.069))
		_box(f, _veins, Vector3(0.01, 0.18, 0.012), Vector3(0.071, -0.13, 0.0))
		if side == 0:
			_box(f, lea, Vector3(0.15, 0.08, 0.145), Vector3(0.0, -0.22, 0.0))
		else:
			# the ward projector on his off forearm
			_box(f, arm, Vector3(0.155, 0.16, 0.15), Vector3(0.0, -0.17, 0.0), Vector3.ZERO, 0.025)
			_box(f, _emitter, Vector3(0.07, 0.05, 0.015), Vector3(0.0, -0.17, 0.08))
		Art.shell(_put(f,lea),[[-.391,.038,.04,-.004],[-.369,.062,.055,-.006],[-.317,.066,.051,-.005],
			[-.277,.051,.047,0],[-.245,.054,.05,0]],.73)
		for j in 4:
			var x:float=(j-1.5)*.027
			Art.strand(_put(f,arm),[Vector3(x,-.31,-.038),Vector3(x,-.351,-.052),Vector3(x,-.379,-.036),
				Vector3(x,-.375,.01)],[.012,.015,.013,.009])

	# ---- legs: thigh, shin and boot, laid by the same solver ----
	for side in 2:
		var sx := 1.0 if side == 0 else -1.0
		var th := _node(_lean)
		var sh := _node(_lean)
		var ft := _node(_lean)
		_thigh.append(th)
		_shin.append(sh)
		_foot.append(ft)
		Art.shell(_put(th,fat),[[-.483,.081,.078,0],[-.42,.105,.109,0],[-.383,.11,.105,.002],
			[-.335,.096,.106,.005],[-.295,.112,.122,0],[-.13,.128,.129,0],[-.014,.113,.115,0],[.058,.078,.077,0]],.83)
		Art.shell(_put(th,lea),[[-.256,.12,.127,0],[-.212,.124,.13,0]],.8)
		_box(th, lea, Vector3(0.07, 0.17, 0.15), Vector3(sx * 0.13, -0.22, 0.0))
		Art.shell(_put(sh,fat),[[-.428,.073,.076,0],[-.28,.081,.089,0],[-.217,.105,.112,.012],
			[-.119,.102,.108,.011],[-.04,.089,.104,0],[.038,.081,.08,0]],.9)
		Art.shell(_put(sh,arm),[[-.155,.056,.038,-.085],[-.07,.097,.061,-.096],
			[.037,.099,.059,-.098],[.083,.064,.033,-.092]],.65)
		for j in 3:
			_box(sh,blk,Vector3(.092,.009,.018),Vector3(0,.013-.022*j,-.152))
		_box(sh, lea, Vector3(0.18, 0.18, 0.20), Vector3(0.0, -0.36, 0.0))
		_box(ft, lea, Vector3(0.16, 0.10, 0.31), Vector3(0.0, -0.025, -0.07))
		_box(ft, blk, Vector3(0.17, 0.035, 0.32), Vector3(0.0, -0.068, -0.07))
		_box(ft, blk, Vector3(0.15, 0.06, 0.06), Vector3(0.0, -0.04, -0.21))

	# ---- the thermal greatsword. The origin is his lead hand; the blade runs
	# down -Z, its flat facing ±Y, the cutting edge on -X glowing with its heat ----
	_sword = _node(_lean)
	_cyl(_sword, lea, 0.024, 0.024, 0.36, Vector3(0.0, 0.0, 0.09), Vector3(90, 0, 0), 8)
	_box(_sword, steel, Vector3(0.065, 0.065, 0.07), Vector3(0.0, 0.0, 0.30), Vector3.ZERO, 0.015)
	_box(_sword, _edge, Vector3(0.07, 0.02, 0.02), Vector3(0.0, 0.0, 0.337))
	_box(_sword, steel, Vector3(0.24, 0.075, 0.12), Vector3(0.0, 0.0, -0.13), Vector3.ZERO, 0.02)
	_box(_sword, _edge, Vector3(0.14, 0.079, 0.03), Vector3(0.0, 0.0, -0.13))             # the power cell
	for sx in [1.0, -1.0]:
		_box(_sword, steel, Vector3(0.04, 0.06, 0.10), Vector3(sx * 0.13, 0.0, -0.17), Vector3(0, sx * -20, 0))
	_box(_sword, steel, Vector3(0.17, 0.034, 1.42), Vector3(0.005, 0.0, -0.90), Vector3.ZERO, 0.006)
	_box(_sword, steel, Vector3(0.03, 0.055, 1.42), Vector3(0.08, 0.0, -0.90), Vector3.ZERO, 0.008)
	_box(_sword, _edge, Vector3(0.014, 0.022, 1.40), Vector3(-0.083, 0.0, -0.90))
	_box(_sword, blk, Vector3(0.09, 0.04, 0.26), Vector3(0.02, 0.0, -0.36))
	for k in 3:
		_box(_sword, blk, Vector3(0.02, 0.058, 0.07), Vector3(0.08, 0.0, -0.62 - float(k) * 0.12))
	# the point: a tanto, the edge sweeping up to it
	var z0 := -1.61
	var th := 0.017
	var tip := Vector3(0.06, 0.0, -1.97)
	var ea := Vector3(-0.085, th, z0)
	var eb := Vector3(-0.085, -th, z0)
	var sa := Vector3(0.095, th, z0)
	var sb := Vector3(0.095, -th, z0)
	_face(_sword, steel, ea, sa, tip, Vector3.UP)
	_face(_sword, steel, eb, sb, tip, Vector3.DOWN)
	_face(_sword, steel, ea, eb, tip, Vector3.LEFT)
	_face(_sword, steel, sa, sb, tip, Vector3.RIGHT)
	_rod(_sword, _edge, Vector3(-0.085, 0.0, z0), tip, 0.009)

	for j in 11:
		_cyl(_sword,blk,.026,.026,.008,Vector3(0,0,-.057+j*.03),Vector3(90,0,0),10)
	_bake()
	_cut=Strike.Sweep.new(self,.092)

	_edge_light = OmniLight3D.new()
	Build.props(_edge_light, {
		light_color = COL_EMBER, omni_range = 6.5, light_energy = 0.0, position = Vector3(0.0, 0.0, -0.9),
	})
	_sword.add_child(_edge_light)
	# sparks off the point while he drags it
	_sparks = _particles(Color(1.0, 0.55, 0.18), 0.05, 0.4, Vector3(0.0, 1.0, 0.0), 3.0, 18, 0.5, -9.0)
	_sparks.position = Vector3(0.0, 0.0, -1.95)
	_sword.add_child(_sparks)
	# stimmed, the edge sheds embers
	_embers = _particles(Color(1.0, 0.55, 0.16), 0.05, 0.25, Vector3(0.0, 1.0, 0.0), 0.6, 26, 0.6, 2.0)
	_embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_embers.emission_box_extents = Vector3(0.09, 0.02, 0.75)
	_embers.position = Vector3(0.0, 0.0, -0.95)
	_sword.add_child(_embers)

	# ---- the ward: a sheet of cold light thrown up in front of him ----
	_ward_mat = Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		blend_mode = BaseMaterial3D.BLEND_MODE_ADD, cull_mode = BaseMaterial3D.CULL_DISABLED,
		albedo_color = Color(COL_GUARD.r, COL_GUARD.g, COL_GUARD.b, 0.0),
	})
	_ward = MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(1.4, 2.0, 0.02)
	wm.material = _ward_mat
	Build.props(_ward, {
		mesh = wm, position = Vector3(0.0, 1.28, -0.86),
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, visible = false,
	})
	_lean.add_child(_ward)

	_core_light = OmniLight3D.new()
	Build.props(_core_light, {
		light_color = COL_CORE, omni_range = 6.0, light_energy = 0.0,
		position = Vector3(0.0, 0.3, -1.1),   # out in front: it lights the floor round him more than him
	})
	_torso.add_child(_core_light)

	# steam off the vents when he is spent
	_steam = _particles(Color(0.88, 0.87, 0.85, 0.6), 0.34, 1.5, Vector3(0.0, 1.0, 0.4), 1.8, 40, 1.7, 0.7)
	(_steam.mesh.material as StandardMaterial3D).albedo_texture = Tex.puff()
	_steam.position = Vector3(0.0, -0.2, 0.12)
	_pack.add_child(_steam)

func _particles(col: Color, size: float, speed: float, dir: Vector3, spread_speed: float,
		amount: int, life: float, grav: float) -> CPUParticles3D:
	var mat := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_color = col, vertex_color_use_as_albedo = true,
		billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES, billboard_keep_scale = true,
		albedo_texture = _dot(),   # a soft spark, not a square of colour
	})
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = mat
	var p := CPUParticles3D.new()
	Build.props(p, {
		mesh = q, amount = amount, lifetime = life, local_coords = false, emitting = false, direction = dir,
		spread = 40.0, gravity = Vector3(0.0, grav, 0.0), initial_velocity_min = speed,
		initial_velocity_max = speed + spread_speed, scale_amount_min = 0.6, scale_amount_max = 1.4,
	})
	var g := Gradient.new()
	g.set_color(0, col)
	g.set_color(1, Color(col.r, col.g, col.b, 0.0))
	p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

# ------------------------------------------------------------------- brain ---

func _set_state(s: String) -> void:
	_state = s
	_in = 0.0
	_did = false

func _physics_process(delta: float) -> void:
	if _surge_left > 0.0:
		_update_surge(delta)
	_t += delta
	_in += delta
	if _dead:
		_dying(delta)
		_animate(delta)
		return
	_parry_cd = maxf(0.0, _parry_cd - delta)
	_cleave_cd -= delta
	_leap_cd -= delta
	_wind_cd -= delta
	_sky_cd -= delta
	_hop_cd -= delta
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
		if still:
			# the title's: no player ever comes, so this was all he ran, and he hung
			# where he was set down, over the stage (2026-12-09): he settles onto it
			velocity = Vector3(0.0, 0.0 if is_on_floor() else velocity.y - GRAVITY * delta, 0.0)
			move_and_slide()
		return
	var ppos: Vector3 = _player.global_position
	if _pprev == Vector3.ZERO:
		_pprev = ppos
	var pv := (ppos - _pprev) / maxf(delta, 0.001)
	pv.y = 0.0
	_pvel = _pvel.lerp(pv.limit_length(20.0), 0.25)
	_pprev = ppos
	var flat := ppos - global_position
	flat.y = 0.0
	var dist := flat.length()
	var dir: Vector3 = flat.normalized() if dist > 0.01 else -global_transform.basis.z
	_sight(delta)
	var fwd := -global_transform.basis.z
	if (_state == "stalk" or _state == "guard") and dist < SPIN_RANGE and fwd.dot(dir) < 0.25:
		_behind_t += delta
	else:
		_behind_t = 0.0
	if dist > ENGAGE + 2.0:
		_far_t += delta
	elif dist < ENGAGE:
		_far_t = 0.0
	if _rally_due and not _hop and _state in ["stalk", "guard", "recover", "stagger"]:
		_enter_rally()

	# the model faces -Z, so -Z is what gets pointed at you. How fast he can turn
	# depends on the stance: slower in the guard (so flanking works), none at all
	# when he is spent, none once a cut is coming down
	var turn := 0.0
	var face := dir
	match _state:
		"stalk":
			turn = 5.0 if _hot else 4.4
			if not _lane:
				face = _walk_dir           # going round something: he looks where he goes
		"guard":
			turn = 3.0 if _hot else 2.4
		"wind":
			turn = 7.0                 # he keeps the lunge on you through the whole tell
			face = _lead(dir, dist)
		"swing":
			if _air:
				turn = 12.0            # a leaping cut: squared up to you in the air
			elif _swing_t < _raise_time():
				turn = SWING_TURN * (1.25 if _hot else 1.0)
			face = _cut_lead(dir)
		"spin":
			turn = 2.0 if _in < SPIN_TELL else 0.0
		"cleave":
			turn = 2.5 if not _did else 0.0
			face = _lead(dir, dist)
		"leap":
			turn = 6.0 if not _air else 0.0
		"skyward":
			turn = 10.0 if _sky_phase < 2 else (4.0 if _sky_phase == 3 else 0.0)
		"rise":
			turn = 1.2
	if _state == "rush":
		rotation.y = lerp_angle(rotation.y, atan2(-_rush_dir.x, -_rush_dir.z), 1.0 - exp(-14.0 * delta))
	elif turn > 0.0:
		rotation.y = lerp_angle(rotation.y, atan2(-face.x, -face.z), 1.0 - exp(-turn * delta))

	if _air and not _hop and not _state in ["swing", "leap", "skyward"]:
		_air = false                   # (nothing else steps a flight: he would hang there)
	if _hop:
		_in -= delta                   # (what he was at waits for him)
		if _fly_step(delta) >= 1.0:
			_hop_down()
	else:
		_act(delta, dir, dist)

	if not _air:                       # (in the air his flight places him: _fly_step)
		velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
		move_and_slide()
		if _state == "rush":
			_rush_bump()
	_animate(delta)

	if global_position.y < _home.y - 30.0:
		_vanish()

func _act(delta: float, dir: Vector3, dist: float) -> void:
	match _state:
		"kneel": _kneel(delta, dist)
		"rise": _rise(delta)
		"stalk": _stalk(delta, dir, dist)
		"guard": _guard(delta, dir, dist)
		"wind": _wind(delta)
		"rush": _rush(delta, dir, dist)
		"swing": _swing(delta, dir, dist)
		"recover", "stagger": _recover(delta)
		"spin": _spin(delta, dir, dist)
		"cleave": _cleave(delta, dir, dist)
		"leap": _leap(delta)
		"skyward": _skyward(delta)
		"rally": _rally(delta, dir, dist)

# Can he see you, and is the floor between you clear? Rays from his eyes to
# your chest and from his knees to yours, a few times a second. Something low
# between you, or you up on a ledge he can jump to, is still a lane (_run_clear).
func _sight(delta: float) -> void:
	_los_t -= delta
	if _los_t > 0.0:
		return
	_los_t = 0.15
	var ex := [get_rid(), _hitbox.get_rid(), (_player as CollisionObject3D).get_rid()]
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0.0, 1.7 * SIZE, 0.0), _player.global_position + Vector3(0.0, 1.2, 0.0))
	q.exclude = ex
	var space := get_world_3d().direct_space_state
	_los = space.intersect_ray(q).is_empty()
	var k := PhysicsRayQueryParameters3D.create(global_position + Vector3(0.0, 0.6, 0.0), _player.global_position + Vector3(0.0, 0.6, 0.0))
	k.exclude = ex
	var dy := _player.global_position.y - global_position.y
	_lane = _los and (dy < 0.9 and space.intersect_ray(k).is_empty() or dy < HURDLE and _run_clear())
	# at arm's length, on his own level, nothing stands between: he cuts through it
	# (a man of his in the way, a wall at your back in a corner)
	if not _lane and absf(dy) < 0.9 and Vector2(_player.global_position.x - global_position.x, _player.global_position.z - global_position.z).length() < 4.5:
		_lane = true

# Can he get to you in a straight line, going over what is low? The ground read
# along it: no step up of more than HURDLE, no hole, nothing taller standing.
func _run_clear() -> bool:
	var top := Vector3(0.0, HURDLE + 0.3, 0.0)
	var a := global_position + top
	var b := _player.global_position + top
	if not _ray(a, b).is_empty():
		return false
	var n := clampi(ceili(a.distance_to(b) / 0.6), 1, 50)
	var was := global_position.y
	for i in range(1, n + 1):
		var p := a.lerp(b, float(i) / float(n))
		var g := _ray(p, p - Vector3(0.0, 5.0, 0.0))
		if g.is_empty() or (g.position as Vector3).y - was > HURDLE:
			return false
		was = (g.position as Vector3).y
	return true

# Which way to walk: straight at you when the way is clear, otherwise along the
# navmesh round whatever is between you. A route that never gets to you (he
# is up on something the soldiers' navmesh cannot step off, a dais, a roof's
# edge) is no route: then he just comes straight at you, and drops off it.
func _route(dir: Vector3, delta: float) -> Vector3:
	if _lane:
		_path = PackedVector3Array()
		return dir
	_path_t -= delta
	if _path_t <= 0.0 or (not _path.is_empty() and _path_i >= _path.size()):
		_path_t = 0.4
		_path = NavigationServer3D.map_get_path(get_world_3d().navigation_map, global_position, _player.global_position, true)
		_path_i = 1
		if _path.size() < 2 or _path[_path.size() - 1].distance_to(_player.global_position) > 3.0:
			_path = PackedVector3Array()
	if _path.is_empty():
		return dir
	while _path_i < _path.size():
		var to := _path[_path_i] - global_position
		to.y = 0.0
		if to.length() > 0.7:
			return to.normalized()
		_path_i += 1
	return dir

# Walking the way `d`: over whatever low thing stands in it, and round anything
# that has stopped him dead (a corner clipped, his own slab).
func _step_round(d: Vector3, delta: float, dist: float) -> Vector3:
	if Main.enemies_held() or dist <= REACH:
		_jam_t = 0.0
		_side_t = 0.0
		_jam_at = global_position
		return d
	if _hop_cd <= 0.0 and is_on_floor():
		_hop_cd = 0.12
		if _blocked(d, 0.75) and _hurdle(d, 0.0):
			return d
	if _side_t > 0.0:
		_side_t -= delta
		return d.rotated(Vector3.UP, _side * 1.25)
	if global_position.distance_to(_jam_at) > 0.35:
		_jam_at = global_position
		_jam_t = 0.0
	else:
		_jam_t += delta
		if _jam_t > JAM_WAIT:
			_jam_t = 0.0
			_side = -_side
			_side_t = JAM_STEP
	return d

# Is there anything but you (or a floor he can walk up) in the next `l` metres?
func _blocked(d: Vector3, l: float) -> bool:
	var go := d.slide(get_floor_normal()).normalized() if is_on_floor() else d
	var hit := KinematicCollision3D.new()
	if not test_move(global_transform.translated(Vector3(0.0, 0.06, 0.0)), go * l, hit):
		return false
	return hit.get_collider() != _player and hit.get_normal().y < 0.7

# Over what is ahead of him, or up onto it: the ground read out along `d`, the
# first place past the thing he fits (never past you), else a place on top of it,
# and a flight high enough for all of it. `pace` 0 is a jump from a walk. False,
# and nothing begun, if what is there is a wall.
func _hurdle(d: Vector3, pace: float) -> bool:
	var feet := global_position
	var across := Vector3(-d.z, 0.0, d.x) * 0.4
	var top := Vector3(0.0, HURDLE + 0.3, 0.0)
	var far := HURDLE_FAR
	var you := _player.global_position - feet
	var along := you.dot(d)
	if along > 0.0 and Vector2(you.x - d.x * along, you.z - d.z * along).length() < 1.4:
		far = minf(far, along - 1.1)
	for s: float in [-1.0, 0.0, 1.0]:
		var a := feet + across * s + top
		var wall := _ray(a, a + d * (far + 0.6))
		if not wall.is_empty():
			far = minf(far, a.distance_to(wall.position) - 0.6)
	var hs := PackedFloat32Array([0.0])
	var first := -1
	for i in range(1, int(far / HURDLE_STEP) + 1):
		var h := -9.0
		for s: float in [-1.0, 0.0, 1.0]:
			var p := feet + across * s + d * (HURDLE_STEP * float(i))
			var g := _ray(p + top, p - Vector3(0.0, 3.5, 0.0))
			if not g.is_empty():
				h = maxf(h, (g.position as Vector3).y - feet.y)
		if first < 0 and h - hs[i - 1] > 0.3:
			first = i
		hs.append(h)
	if first < 0 or hs[first] > HURDLE:
		return false
	var land := -1
	for i in range(first + 1, hs.size()):
		if hs[i] > -3.0 and hs[i] < hs[first - 1] + 0.3 and _fits(feet + d * (HURDLE_STEP * float(i)) + Vector3(0.0, hs[i], 0.0)):
			land = i                       # (clear over it)
			break
	if land < 0:
		for i in range(first + 1, hs.size()):
			if absf(hs[i] - hs[i - 1]) < 0.3 and _fits(feet + d * (HURDLE_STEP * float(i)) + Vector3(0.0, hs[i], 0.0)):
				land = i                   # (up onto it, a stride in from its edge)
				if i >= first + 2:
					break
	if land < 0:
		return false
	var l := HURDLE_STEP * float(land)
	_fly_late = 1.0 if HURDLE_STEP * float(first) < 1.3 else 0.0
	var near := 0.45 if HURDLE_STEP * float(first) > 1.3 else 0.0      # (right up against it his boots scrape its edge, or he would go up like a rocket)
	var apex := 0.35
	var most := 0.0
	for i in range(first, land):
		most = maxf(most, hs[i])
		for e: float in [-near, 0.45]:         # (his width, either side of each reading)
			var x := clampf((HURDLE_STEP * float(i) + e) / l, 0.02, 0.98)
			var u := sqrt(x) if _fly_late > 0.0 else x
			apex = maxf(apex, (hs[i] + 0.12 - hs[land] * u) / (4.0 * u * (1.0 - u)))
	apex = minf(apex, most + 0.7)
	var to := feet + d * l + Vector3(0.0, hs[land], 0.0)
	if not _arc_clear(feet, to, apex):
		return false
	_fly(feet, to, apex, maxf(l / pace, 0.26) if pace > 0.0 else clampf(l / 8.5, 0.36, 0.7) / (HOT_SPEED if _hot else 1.0), false)
	_hop = true
	Sfx.play_3d(self, feet, "wyn_whoosh", -1.0 if pace <= 0.0 else 1.0, 1.25)
	return true

func _hop_down() -> void:
	_hop = false
	_hop_cd = 0.1
	_jam_t = 0.0
	_jam_at = _fly_to
	_touch_down()
	Sfx.play_3d(self, global_position, "wyn_step", 3.0, 0.85)
	Fx.impact(get_tree().current_scene, global_position + Vector3(0.0, 0.1, 0.0), Vector3.UP, Color(0.4, 0.34, 0.3), 0.8, false, false)

# Room for him to stand there?
func _fits(p: Vector3) -> bool:
	var cap := CapsuleShape3D.new()
	cap.radius = WALK_RADIUS
	cap.height = 2.0 * SIZE - 0.25
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.28 + cap.height * 0.5, 0.0))
	q.exclude = [get_rid(), _hitbox.get_rid(), (_player as CollisionObject3D).get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

func _plant(delta: float, rate := 30.0) -> void:
	velocity.x = move_toward(velocity.x, 0.0, rate * delta)
	velocity.z = move_toward(velocity.z, 0.0, rate * delta)

# An opening: the blade goes into the floor and the vents blow.
func _open(secs: float) -> void:
	_set_state("recover")
	_dur = secs
	Sfx.play_3d(self, global_position, "wyn_slam", -2.0, 1.15)
	Sfx.play_3d(self, global_position + Vector3(0.0, 1.4, 0.0), "pod_hiss", -3.0, 1.4)

func _enter_stalk() -> void:
	_set_state("stalk")
	_pressure = 0.0
	_chain = 0
	_plunged = false
	_open_t = randf_range(OPEN_MIN, OPEN_MAX)

# Back on his feet after something: the ward up first, most times, if he has you.
func _resume() -> void:
	_enter_stalk()
	if _los and randf() < GUARD_AFTER:
		_enter_guard()

func _enter_guard() -> void:
	_set_state("guard")
	_dur = randf_range(GUARD_MIN, GUARD_MAX)
	_beat = randf_range(GUARD_BEAT.x, GUARD_BEAT.y) * (0.7 if _hot else 1.0)
	# the guard coming up is a sound you learn: the emitter's ring, then the ward
	Sfx.play_3d(self, global_position, "wyn_clang", 0.0, 0.7)
	Sfx.play_3d(self, global_position, "marker", 1.0, 0.7)

func _enter_wind() -> void:
	_set_state("wind")
	Sfx.play_3d(self, global_position, "wyn_charge", 3.0, 1.0)

# On one knee until you are close, or you shoot him, or you keep him waiting.
func _kneel(delta: float, dist: float) -> void:
	_plant(delta, 40.0)
	if Main.enemies_held():
		_in = 0.0                  # the wait starts when the hatch has let you out
		return
	if _woken or (dist < WAKE_RANGE and _los) or _in > WAKE_WAIT:
		_set_state("rise")
		Sfx.play_3d(self, global_position + Vector3(0.0, 1.4, 0.0), "pod_hiss", -2.0, 1.25)

func _rise(delta: float) -> void:
	_plant(delta, 40.0)
	if _in >= RISE_TIME * 0.55 and _in - delta < RISE_TIME * 0.55:
		Sfx.play_2d(self, "wyn_braam", 0.0, 1.0)          # the salute
	if _in >= RISE_TIME:
		_enter_stalk()
		# the story: on his feet, he has things to say to you first
		if Main.scenes() and not _intro_done:
			_intro_done = true
			Cutscene.play(get_tree(), Cutscene.wynard_intro())

# Walking you down, open: straight at you at a fighter's pace. He never strafes
# and never backs off. Shot as he walks, or after a little while of it, the
# ward comes up (most times: not always).
func _stalk(delta: float, dir: Vector3, dist: float) -> void:
	_walk_dir = _step_round(_route(dir, delta), delta, dist)
	if _hop:
		return
	var pace := STALK_SPEED * (HOT_SPEED if _hot else 1.0)
	if not _los and dist > 40.0:
		pace *= 1.8                    # out of sight and far off he hunts you at a jog
	var want := Vector3.ZERO if Main.enemies_held() else _walk_dir * pace
	velocity.x = move_toward(velocity.x, want.x, 12.0 * delta)
	velocity.z = move_toward(velocity.z, want.z, 12.0 * delta)
	if Main.enemies_held():
		return
	_open_t -= delta
	if _behind_t > SPIN_AFTER:
		_enter_spin()
	elif _attack(dir, dist):
		pass
	elif _pressure >= PRESSURE_GUARD:
		_enter_guard()                 # you have been shooting him: the ward snaps up
	elif _los and _open_t <= 0.0:
		if randf() < GUARD_ODDS:
			_enter_guard()
		else:
			_open_t = randf_range(OPEN_MIN, OPEN_MAX)

# The guard: the blade upright, the ward lit, and still coming at you behind
# it. Anything put into its face comes back. A beat after it goes up he
# attacks out of it; with nothing in reach it holds a while, then drops.
func _guard(delta: float, dir: Vector3, dist: float) -> void:
	_walk_dir = _step_round(_route(dir, delta), delta, dist)
	if _hop:
		return
	var pace := GUARD_SPEED * (HOT_SPEED if _hot else 1.0)
	var want := _walk_dir * pace if dist > REACH and not Main.enemies_held() else Vector3.ZERO
	velocity.x = move_toward(velocity.x, want.x, 12.0 * delta)
	velocity.z = move_toward(velocity.z, want.z, 12.0 * delta)
	if Main.enemies_held():
		return
	if _behind_t > GUARD_FLANK:
		_enter_spin()
	elif _sky_ok(dist):
		_enter_skyward()               # you jumped: the ward drops and he goes up after you
	elif _in >= _beat and _attack(dir, dist):
		pass
	elif _in >= _dur:
		_enter_stalk()

# What he does with you in sight, walking or out of his guard: the first that fits.
func _attack(dir: Vector3, dist: float) -> bool:
	var front := (-global_transform.basis.z).dot(dir) > 0.25
	if _sky_ok(dist):
		_enter_skyward()
	elif _lane and front and dist < REACH + CLOSE_CUT:
		_begin_combo(false)            # at arm's length, no lunge: the raise is the only tell
	elif _leap_ok(dist):
		_enter_leap()
	elif _lane and _wind_cd <= 0.0 and dist < ENGAGE and not (dist < SPIN_RANGE and not front):
		_enter_wind()                  # (close behind him he turns, and then spins, instead)
	elif _los and _far_t > CLEAVE_AFTER * (0.7 if _hot else 1.0) and _cleave_cd <= 0.0:
		_enter_cleave()
	else:
		return false
	return true

# The tell. He stops dead and the blade climbs back over his shoulder.
func _wind(delta: float) -> void:
	_plant(delta, 40.0)
	if _in >= (HOT_WIND if _hot else WIND_TIME):
		_begin_rush()

func _begin_rush() -> void:
	_set_state("rush")
	_rush_dir = -global_transform.basis.z
	_rush_dir.y = 0.0
	_rush_dir = _rush_dir.normalized()
	# what he does if you make him miss is settled now: turn on you, and spring off a wall
	_turn_back = randf() < (PASS_TURN_HOT if _hot else PASS_TURN)
	_spring = randf() < (WALL_SPRING_HOT if _hot else WALL_SPRING)
	if _chain == 0:
		_summon_wall()
	Sfx.play_3d(self, global_position, "wyn_whoosh", 3.0, 0.8)

# Where to aim: where you will be when he gets there. He reads your movement,
# so running in a straight line (sideways included) is not a dodge. Changing
# direction after he has committed is. He only has to get within reach of you,
# not onto you, and he times it to where you will be by then, not to where you
# are now: running away from him buys less than it looks (since 2026-11-14).
func _lead(dir: Vector3, dist: float) -> Vector3:
	var t := clampf((dist - REACH * 0.5) / RUSH_SPEED, 0.0, LEAD_MAX)
	var to := (_player.global_position + _pvel * t) - global_position
	to.y = 0.0
	t = clampf((to.length() - REACH * 0.5) / RUSH_SPEED, 0.0, LEAD_MAX)
	to = (_player.global_position + _pvel * t) - global_position
	to.y = 0.0
	return to.normalized() if to.length() > 0.01 else dir

# The lunge: track early, commit late. On the way in he follows you, so simply
# strafing does not save you. Inside RUSH_COMMIT the line is set and barely
# bends, so a sprint or slide out of it at that moment leaves him running past;
# and then, as often as not, he turns on you with a leaping cut. Driven at a
# wall he may plant a foot on it and come off it at you through the air.
func _rush(delta: float, dir: Vector3, dist: float) -> void:
	var aim := _lead(dir, dist)
	var want := atan2(aim.x, aim.z)
	var have := atan2(_rush_dir.x, _rush_dir.z)
	var rate := RUSH_TURN_FAR if dist > RUSH_COMMIT else RUSH_TURN
	var step := clampf(wrapf(want - have, -PI, PI), -rate * delta, rate * delta)
	_rush_dir = _rush_dir.rotated(Vector3.UP, step)
	if not _ground_ahead(_rush_dir):
		velocity = Vector3.ZERO            # the edge: he digs in rather than go over it
		_open(WHIFF_RECOVER)
		return
	if _hop_cd <= 0.0 and is_on_floor() and _blocked(_rush_dir, 2.6):
		_hop_cd = 0.05
		if _hurdle(_rush_dir, RUSH_SPEED * 0.9):
			return                         # (over it, and the lunge goes on)
	if _spring and _in > 0.12:
		for y: float in [1.3, 0.5]:            # a wall, or a row of seats, or a crate: anything he would run into
			var from := global_position + Vector3(0.0, y, 0.0)
			var wall := _ray(from, from + _rush_dir * (1.1 + RUSH_SPEED * delta * 1.5))
			if not wall.is_empty():
				var n: Vector3 = wall.normal
				if absf(n.y) < 0.6 and n.dot(_rush_dir) < -0.55 and _wall_spring(wall.position, n):
					return
				break
	velocity.x = _rush_dir.x * RUSH_SPEED
	velocity.z = _rush_dir.z * RUSH_SPEED
	if dist <= REACH and (-global_transform.basis.z).dot(dir) > SWING_ARC:
		_begin_combo(true)
	elif _turn_back and _in > 0.2 and _rush_dir.dot(dir) < -0.1 and dist < BOUND_MAX:
		velocity = Vector3.ZERO            # past you: he digs in and comes back at you
		_begin_combo(false)
	elif _in >= RUSH_MAX:
		if _hot and _chain < 1 and randf() < 0.55:
			_chain += 1                    # straight round and at you again, on a shorter tell
			_set_state("wind")
			_in = HOT_WIND - 0.4
			Sfx.play_3d(self, global_position, "wyn_charge", 3.0, 1.25)
		else:
			_open(WHIFF_RECOVER)           # he ran past you

# A wall coming at him mid-lunge: a foot on it, and off it at you, the blade over
# his head. Only if there is a way through the air to you; otherwise he hits it.
func _wall_spring(at: Vector3, n: Vector3) -> bool:
	var keep := global_position
	var kin := _in
	global_position = Vector3(at.x, global_position.y, at.z) + Vector3(n.x, 0.0, n.z).normalized() * 0.8
	_set_state("swing")
	_combo = randi_range(2, 3) if _hot else 2
	_swing_n = 0
	_swing_t = 0.0
	_swing_hit = false
	_bound = false
	if not _try_bound(true):
		global_position = keep
		_state = "rush"
		_in = kin
		_spring = false            # (tried once a lunge)
		return false
	Sfx.play_3d(self, at, "wyn_slam", 0.0, 1.4)
	Fx.impact(get_tree().current_scene, at, n, Color(0.4, 0.34, 0.3), 1.2)
	return true

func _ground_ahead(d: Vector3) -> bool:
	var at := global_position + d * 1.8 + Vector3(0.0, 1.0, 0.0)
	var q := PhysicsRayQueryParameters3D.create(at, at + Vector3(0.0, -3.5, 0.0))
	q.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()

# Overshoot him into a wall and he goes into it at full tilt.
func _rush_bump() -> void:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_collider() == _player:
			continue
		var n := c.get_normal()
		if absf(n.y) < 0.6 and n.dot(_rush_dir) < -0.55:
			if _ray(global_position + Vector3(0.0, HURDLE, 0.0), c.get_position() * Vector3(1.0, 0.0, 1.0) - n * 0.3 + Vector3(0.0, global_position.y + HURDLE, 0.0)).is_empty():
				_begin_combo(false)        # something low with nowhere to come down past it: no wall. He cuts from there
			elif _in < 0.15:
				_enter_stalk()             # blocked before he got going: no lunge, no opening
				_wind_cd = 0.8
			else:
				_enter_stagger(c.get_position(), n)
			return

func _enter_stagger(at: Vector3, n: Vector3) -> void:
	_set_state("stagger")
	_dur = STAGGER
	velocity = n * 3.0                     # thrown back off it
	velocity.y = 0.0
	Sfx.play_3d(self, at, "wyn_slam", 4.0, 0.85)
	Sfx.play_3d(self, at, "impact", 4.0, 0.5)
	Fx.impact(get_tree().current_scene, at + Vector3(0.0, 1.2, 0.0), n, Color(1.0, 0.6, 0.25), 2.2)
	if _player != null and _player.has_method("add_shake"):
		_player.call("add_shake", clampf(0.2 - _player.global_position.distance_to(at) * 0.008, 0.03, 0.2))

func _raise_time() -> float:
	if _bound:
		return _fly_time               # a leaping cut: the flight is the raise
	return OVERHEAD_RAISE if _overhead() else SWING_RAISE

func _overhead() -> bool:
	return _hot and _swing_n == _combo - 1

# Which way the cut coming down should be facing: at where you will be when it lands.
func _cut_lead(dir: Vector3) -> Vector3:
	var to := _player.global_position + _pvel * maxf(_raise_time() + SWING_SLAM - _swing_t, 0.0) - global_position
	to.y = 0.0
	return to.normalized() if to.length() > 0.3 else dir

# A combination of cuts: two or three (three or four stimmed, the last a heavier
# overhead). Out of a lunge the first is already coming down; anywhere else the
# raise is the tell, or, out of his reach, a leaping cut.
func _begin_combo(lunged: bool) -> void:
	_set_state("swing")
	_combo = randi_range(3, 4) if _hot else randi_range(2, 3)
	_swing_n = 0
	_swing_hit = false
	_bound = false
	_swing_t = 0.0
	if lunged:
		_swing_t = maxf(_raise_time() - LUNGE_CUT, 0.0)   # (the lunge is the raise: the blade is already coming)
	elif not _try_bound():
		Sfx.play_3d(self, global_position, "wyn_charge", -3.0, 1.8)

# The leaping cut: you are out of his reach, so the cut comes through the air,
# the blade over his head, and down as he lands in front of you. Off a wall
# (spring) it goes further and higher.
func _try_bound(spring := false) -> bool:
	var off := _player.global_position - global_position
	var dy := off.y
	off.y = 0.0
	var d := off.length()
	var far := BOUND_MAX + (3.0 if spring else 0.0)
	if (d < REACH + 0.8 and not spring) or d > far or absf(dy) > 1.6:
		return false
	var t := BOUND_TIME * (1.2 if spring else 1.0)
	var aim := _player.global_position + _pvel * t - global_position
	aim.y = 0.0
	if aim.length() < 0.1:
		aim = off
	var land := global_position + aim.normalized() * clampf(aim.length() - REACH * 0.55, 0.0, far)
	var top := maxf(global_position.y, _player.global_position.y) + 2.0
	var g := _ray(Vector3(land.x, top, land.z), Vector3(land.x, top - 6.0, land.z))
	if g.is_empty():
		return false
	land.y = (g.position as Vector3).y
	if not _fits(land):
		return false
	var apex := BOUND_APEX * (1.6 if spring else 1.0)
	if not _arc_clear(global_position, land, apex):
		return false
	_fly(global_position, land, apex, t, false)
	_bound = true
	Sfx.play_3d(self, global_position, "wyn_whoosh", 3.0, 0.95)
	return true

# The cuts. Each is a quick raise (he turns to follow you and steps in, further
# the further you have backed off), an instant slam (he does not turn), and a
# follow-through. The hit is decided the instant the blade lands, so being out of
# his reach or his front by then is what dodging is. Back off out of reach and
# the next cut comes through the air; jump them and he follows you up.
func _swing(delta: float, dir: Vector3, dist: float) -> void:
	_swing_t += delta
	var raise := _raise_time()
	if _air:
		if _fly_step(delta) >= 1.0:
			_touch_down()
			Sfx.play_3d(self, global_position, "wyn_step", 5.0, 0.8)
			Fx.impact(get_tree().current_scene, global_position + Vector3(0.0, 0.1, 0.0), Vector3.UP, Color(0.4, 0.34, 0.3), 1.0, false, false)
	elif _swing_t < raise and not _bound:
		var want := _cut_lead(dir) * clampf((dist - REACH * 0.5) / 0.3, STEP_IN, STEP_MAX)   # the lunging step into the cut
		velocity.x = move_toward(velocity.x, want.x, 90.0 * delta)
		velocity.z = move_toward(velocity.z, want.z, 90.0 * delta)
	else:
		_plant(delta, 50.0)
	if _swing_t >= raise and not _swing_hit and _swing_t - delta < raise:
		Sfx.play_3d(self, global_position, "wyn_edge", 0.0, 1.04 if not _overhead() else .8, 9.0)
	if not _swing_hit and _swing_t >= raise + SWING_SLAM:
		_swing_hit = true
		var big := _overhead() or _bound
		var fwd := -global_transform.basis.z
		var in_front := fwd.dot(dir) > (0.0 if big else SWING_ARC)
		var dy := _player.global_position.y - global_position.y
		var over := SWING_OVER if not (_player as CharacterBody3D).is_on_floor() else HURDLE     # (stood on a ledge is not jumping: it takes your legs)
		if dist <= REACH + SWING_REACH + (0.5 if big else 0.0) and dy > -3.0 and dy < (3.0 if big else over) and in_front and _player.has_method("take_damage"):
			_player.call("take_damage", BOUND_DMG if _bound else (OVERHEAD_DMG if big else SWING_DMG), global_position, self)
			Sfx.play_3d(self, _player.global_position + Vector3.UP, "wyn_cut", 0.0, .86 if big else 1.05)
		else:
			Sfx.play_3d(self, global_position + fwd * 2.3, "wyn_floor", 0.0 if big else -2.0, .92 if big else 1.09, 8.0)
		if big:
			Fx.impact(get_tree().current_scene, global_position + fwd * 2.3 + Vector3(0.0, 0.1, 0.0), Vector3.UP, Color(0.4, 0.34, 0.3), 1.6)
			_impact(global_position+fwd*2.3,.73)
		if _player.has_method("add_shake"):
			_player.call("add_shake", clampf((0.24 if big else 0.16) - dist * 0.012, 0.03, 0.24))   # the floor takes it
	if _swing_t >= raise + SWING_SLAM + SWING_FOLLOW:
		_swing_n += 1
		_swing_t = 0.0
		_swing_hit = false
		_bound = false
		if _swing_n >= _combo:
			_open(HOT_RECOVER if _hot else RECOVER)
		elif _sky_ok(dist):
			_enter_skyward()               # you jumped his cuts: he follows you up
		elif dist > BOUND_MAX:
			_open((HOT_RECOVER if _hot else RECOVER) * 0.6)   # clear of the whole combination: a shorter opening
		else:
			_try_bound()

# Spent. Blade in the floor, leaning on it, vents open and steaming. He cannot turn.
func _recover(delta: float) -> void:
	_plant(delta, 40.0 if _state == "recover" else 8.0)
	if _in >= _dur:
		_resume()

# You have been standing behind him: he plants, coils, and cuts a full circle.
func _enter_spin() -> void:
	_set_state("spin")
	_behind_t = 0.0
	velocity.x = 0.0
	velocity.z = 0.0
	Sfx.play_3d(self, global_position, "wyn_charge", 2.0, 0.8)

func _spin(delta: float, dir: Vector3, dist: float) -> void:
	_plant(delta, 40.0)
	if _in < SPIN_TELL:
		return
	if _in < SPIN_TELL + SPIN_TIME:
		if _in - delta < SPIN_TELL:
			Sfx.play_3d(self, global_position, "wyn_edge", 1.0, .67, 9.0)
		rotation.y -= TAU / SPIN_TIME * delta
		if not _did and _in >= SPIN_TELL + SPIN_TIME * 0.5:
			_did = true
			if dist <= SPIN_REACH and absf(_player.global_position.y - global_position.y) < 3.5:   # (no jumping the blade)
				_player.call("take_damage", SPIN_DMG, global_position, self)
				Sfx.play_3d(self, _player.global_position + Vector3.UP, "wyn_cut", 0.0, .91)
				if _player.has_method("launch"):
					_player.call("launch", dir * 7.0 + Vector3(0.0, 3.0, 0.0))
	elif _in >= SPIN_TELL + SPIN_TIME + SPIN_HOLD:
		_resume()

# You have been keeping away from him: the blade goes up, and into the floor.
func _enter_cleave() -> void:
	_set_state("cleave")
	_cleave_cd = CLEAVE_CD * (0.75 if _hot else 1.0)
	_far_t = 0.0
	velocity.x = 0.0
	velocity.z = 0.0
	var lift := (HOT_CLEAVE_TELL if _hot else CLEAVE_TELL) - .125
	Sfx.play_3d(self, global_position, "wyn_draw", 2.0, .5 / lift, 18.0)

func _cleave(delta: float, dir: Vector3, dist: float) -> void:
	_plant(delta, 40.0)
	var tell := HOT_CLEAVE_TELL if _hot else CLEAVE_TELL
	if _in >= tell - .125 and _in - delta < tell - .125:
		Sfx.play_3d(self, global_position + Vector3.UP * 2.0, "wyn_edge", 1.0, .65, 11.0)
	if not _did and _in >= tell:
		_did = true
		var fwd := -global_transform.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		var at := global_position + fwd * 2.1
		Sfx.play_3d(self, at, "wyn_split", 1.0, 1.0, 13.0)
		Fx.impact(get_tree().current_scene, at + Vector3(0.0, 0.1, 0.0), Vector3.UP, Color(1.0, 0.45, 0.12), 2.0)
		_impact(at,1.03)
		if _player.has_method("add_shake"):
			_player.call("add_shake", clampf(0.22 - dist * 0.006, 0.04, 0.22))
		var aim := _lead(dir, dist)
		for a: float in ([-0.38, 0.0, 0.38] if _hot else [0.0]):
			_fissure(at, aim.rotated(Vector3.UP, a))
	elif _did and _in >= tell + CLEAVE_HOLD:
		_resume()

func _fissure(at: Vector3, d: Vector3) -> void:
	var f := Fissure.new()
	Build.props(f, {
		origin = at, dir = Vector3(d.x, 0.0, d.z).normalized(), y = global_position.y, player = _player,
		boss = self, speed = FISSURE_SPEED, length = FISSURE_LEN, dmg = FISSURE_DMG, half = FISSURE_HALF,
	})
	get_tree().current_scene.add_child(f)

# ---- in the air: his flights are placed, not simulated (the leap, the leaping
# cut, the rising cut), along a clear arc checked before he leaves the ground ----

func _fly(from: Vector3, to: Vector3, apex: float, secs: float, rise: bool) -> void:
	_fly_from = from
	_fly_to = to
	_fly_apex = apex
	_fly_time = secs
	_fly_t = 0.0
	_fly_rise = rise
	_air = true
	if not _hop:
		_fly_late = 0.0
	velocity = Vector3.ZERO

# One step along the flight; how far along it he is, 0 to 1. An arc rises and
# falls `apex` over the line; a rise slows into its top, as a jump does.
func _fly_step(delta: float) -> float:
	_fly_t += delta
	var u := clampf(_fly_t / _fly_time, 0.0, 1.0)
	var p := _fly_from.lerp(_fly_to, lerpf(u, u * u, _fly_late))
	p.y = lerpf(_fly_from.y, _fly_to.y, u)
	if _fly_rise:
		p.y = lerpf(_fly_from.y, _fly_to.y, 1.0 - (1.0 - u) * (1.0 - u))
	else:
		p.y += 4.0 * _fly_apex * u * (1.0 - u)
	global_position = p
	velocity = Vector3.ZERO
	return u

func _touch_down() -> void:
	global_position = _fly_to + Vector3(0.0, 0.05, 0.0)
	_air = false
	velocity = Vector3.ZERO

# Is there room for him all along an arc: his chest clear from point to point,
# and his head clear over each?
func _arc_clear(a: Vector3, b: Vector3, apex: float) -> bool:
	var prev := a
	for i in range(1, 5):
		var u := float(i) / 4.0
		var p := a.lerp(b, u) + Vector3(0.0, 4.0 * apex * u * (1.0 - u), 0.0)
		if not _ray(prev + Vector3(0.0, 1.4, 0.0), p + Vector3(0.0, 1.4, 0.0)).is_empty():
			return false
		if not _ray(p + Vector3(0.0, 1.4, 0.0), p + Vector3(0.0, 2.9, 0.0)).is_empty():
			return false
		prev = p
	return true

# You in the air near him (a jump, a double jump, a charge's throw): he meets you there.
func _sky_ok(dist: float) -> bool:
	if _sky_cd > 0.0 or not _los or dist > SKY_RANGE:
		return false
	var pb := _player as CharacterBody3D
	if pb == null or pb.is_on_floor():
		return false
	var dy := _player.global_position.y - global_position.y
	return dy > SKY_MIN and dy < SKY_TOP

func _enter_skyward() -> void:
	_set_state("skyward")
	_sky_phase = 0
	_sky_cd = SKY_CD * (0.7 if _hot else 1.0)
	_air = false
	velocity.x = 0.0
	velocity.z = 0.0
	Sfx.play_3d(self, global_position, "wyn_charge", 1.0, 1.9)

# The rising cut: a coil, a spring up to where you will be, the blade brought up
# from under him through you at the top, and down again. You, it cuts out of
# the air and throws at the floor.
func _skyward(delta: float) -> void:
	match _sky_phase:
		0:
			_plant(delta, 60.0)
			if _in >= SKY_TELL * (0.8 if _hot else 1.0) and not _sky_launch():
				_resume()
		1:
			if _fly_step(delta) >= 1.0:
				_air = false
				_sky_cut()
				_sky_phase = 2
				_in = 0.0
				velocity = Vector3(0.0, -2.0, 0.0)
		2:
			if is_on_floor() and _in > 0.05:
				_sky_phase = 3
				_in = 0.0
				Sfx.play_3d(self, global_position, "wyn_step", 5.0, 0.75)
				Fx.impact(get_tree().current_scene, global_position + Vector3(0.0, 0.1, 0.0), Vector3.UP, Color(0.4, 0.34, 0.3), 1.0, false, false)
			elif _in > 3.0:
				_resume()
		_:
			_plant(delta, 40.0)
			if _in >= SKY_SETTLE:
				_resume()

func _sky_launch() -> bool:
	var pb := _player as CharacterBody3D
	var t := SKY_RISE
	var pv: Vector3 = pb.velocity
	var at := _player.global_position + Vector3(pv.x, 0.0, pv.z) * t
	at.y += pv.y * t - 0.5 * 26.0 * t * t     # (your fall: player.gd's gravity)
	var flat := at - global_position
	flat.y = 0.0
	var toward := flat.normalized() if flat.length() > 0.1 else -global_transform.basis.z
	var to := at - toward * 1.5 - Vector3(0.0, SKY_UNDER, 0.0)
	var run := to - global_position
	run.y = 0.0
	if run.length() > SKY_RANGE:
		run = run.normalized() * SKY_RANGE
	to = Vector3(global_position.x + run.x, clampf(to.y, global_position.y + 1.0, global_position.y + SKY_TOP), global_position.z + run.z)
	if not _ray(global_position + Vector3(0.0, 1.4, 0.0), to + Vector3(0.0, 1.4, 0.0)).is_empty():
		return false
	if not _ray(to + Vector3(0.0, 0.3, 0.0), to + Vector3(0.0, 2.9, 0.0)).is_empty():
		return false
	if _ray(to + Vector3(0.0, 0.5, 0.0), Vector3(to.x, global_position.y - 1.5, to.z)).is_empty():
		return false                   # nothing to come down on (you jumped a gap): he lets you go
	_fly(global_position, to, 0.0, t, true)
	_sky_phase = 1
	_in = 0.0
	Sfx.play_3d(self, global_position, "wyn_whoosh", 4.0, 0.7)
	return true

func _sky_cut() -> void:
	var off := _player.global_position - global_position
	var flat := Vector2(off.x, off.z).length()
	var fwd := -global_transform.basis.z
	var toward := Vector3(off.x, 0.0, off.z).normalized() if flat > 0.1 else fwd
	var chest := off.y + 1.0                   # your chest over his feet
	Sfx.play_3d(self, global_position, "wyn_edge", 1.0, 1.12, 10.0)
	if flat <= REACH + 0.6 and chest > 0.4 and chest < 4.8 and fwd.dot(toward) > -0.2:
		_player.call("take_damage", SKY_DMG, global_position + Vector3(0.0, 2.0, 0.0), self)
		Sfx.play_3d(self, _player.global_position + Vector3.UP, "wyn_cut", 0.0, 1.13)
		_player.set("velocity", toward * 8.0 + Vector3(0.0, -14.0, 0.0))   # cut out of the air, down
		if _player.has_method("add_shake"):
			_player.call("add_shake", 0.2)

# He closes from the air: from far off, or up onto a ledge you stand on. A crouch,
# a jump to where you are going with a somersault at its top, a ring on the floor
# where he comes down, and the blade driven into it point first.
func _leap_ok(dist: float) -> bool:
	if not _los or _leap_cd > 0.0 or dist > LEAP_MAX:
		return false
	var pb := _player as CharacterBody3D
	var up := _player.global_position.y - global_position.y > LEAP_UP and pb != null and pb.is_on_floor()
	return dist > LEAP_MIN or (up and dist > 3.0)

func _enter_leap() -> void:
	_set_state("leap")
	_air = false
	velocity.x = 0.0
	velocity.z = 0.0
	Sfx.play_3d(self, global_position, "wyn_charge", 3.0, 1.35)

func _leap(delta: float) -> void:
	if not _air:
		_plant(delta, 40.0)
		if _in >= LEAP_TELL * (0.8 if _hot else 1.0) and not _leap_launch():
			_leap_cd = 3.0
			_enter_wind()              # no room to jump: he lunges instead
		return
	var u := _fly_step(delta)
	if u >= 1.0:
		_leap_land()
		return
	if _marker != null:
		_marker.scale = Vector3.ONE * lerpf(1.25, 1.0, u)
		(_marker.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color.a = 0.35 + 0.35 * absf(sin(_t * 14.0))

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.exclude = [get_rid(), _hitbox.get_rid(), (_player as CollisionObject3D).get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q)

func _leap_launch() -> bool:
	var to := _player.global_position + _pvel * LEAP_FLIGHT * 0.8
	var flat := to - global_position
	flat.y = 0.0
	if flat.length() > LEAP_MAX:
		to = global_position + flat.normalized() * LEAP_MAX
	var g := _ray(Vector3(to.x, _player.global_position.y + 2.5, to.z), Vector3(to.x, _player.global_position.y - 6.0, to.z))
	if g.is_empty():
		to = _player.global_position
		g = _ray(to + Vector3(0.0, 2.5, 0.0), to + Vector3(0.0, -6.0, 0.0))
		if g.is_empty():
			return false
	to.y = (g.position as Vector3).y
	for i in 5:                            # (never half into the stage's edge or a wall: a little shorter, till he fits)
		if _fits(to):
			break
		to += (global_position - to) * Vector3(1.0, 0.0, 1.0) * 0.12
		g = _ray(to + Vector3(0.0, 2.5, 0.0), to + Vector3(0.0, -6.0, 0.0))
		if g.is_empty():
			return false
		to.y = (g.position as Vector3).y
	# headroom: the arc flattens under a roof; with no room at all, no leap
	var apex := LEAP_APEX
	for p: Vector3 in [global_position, (global_position + to) * 0.5, to]:
		var up := _ray(p + Vector3(0.0, 1.0, 0.0), p + Vector3(0.0, LEAP_APEX + 2.6, 0.0))
		if not up.is_empty():
			apex = minf(apex, (up.position as Vector3).y - p.y - 2.5)
	apex = maxf(apex, to.y - global_position.y + 1.2)    # (up onto a ledge, over its lip)
	if apex < 1.0 or not _arc_clear(global_position, to, apex):
		return false
	_fly(global_position, to, apex, LEAP_FLIGHT, false)
	_leap_cd = LEAP_CD * (0.6 if _hot else 1.0)
	_marker = MeshInstance3D.new()
	var tm := TorusMesh.new()
	var r := LEAP_RADIUS * (1.2 if _hot else 1.0)
	Build.props(tm, {inner_radius = r - 0.3, outer_radius = r, rings = 48, ring_segments = 6})
	var mm := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		blend_mode = BaseMaterial3D.BLEND_MODE_ADD, albedo_color = Color(1.0, 0.3, 0.08, 0.6),
	})
	tm.material = mm
	Build.props(_marker, {
		mesh = tm, scale = Vector3.ONE * 1.25, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
	})
	get_tree().current_scene.add_child(_marker)
	_marker.global_position = to + Vector3(0.0, 0.06, 0.0)
	Sfx.play_3d(self, global_position, "wyn_whoosh", 4.0, 0.55)
	return true

func _leap_land() -> void:
	_touch_down()
	if _marker != null:
		_marker.queue_free()
		_marker = null
	var r := LEAP_RADIUS * (1.2 if _hot else 1.0)
	var off := _player.global_position - global_position
	var d := Vector2(off.x, off.z).length()
	if d < r and absf(off.y) < 3.5:
		_player.call("take_damage", lerpf(LEAP_DMG, 10.0, d / r), global_position, self)
		if _player.has_method("launch"):
			var out := Vector3(off.x, 0.0, off.z).normalized() if d > 0.1 else -global_transform.basis.z
			_player.call("launch", out * 8.0 + Vector3(0.0, 4.0, 0.0))
	if _player.has_method("add_shake"):
		_player.call("add_shake", clampf(0.3 - d * 0.01, 0.05, 0.3))
	var scene := get_tree().current_scene
	Fx.impact(scene, global_position + Vector3(0.0, 0.1, 0.0), Vector3.UP, Color(0.4, 0.34, 0.3), 2.6)
	_impact(global_position,1.27)
	Fx.impact(scene, global_position + Vector3(0.0, 0.3, 0.0), Vector3.UP, Color(1.0, 0.45, 0.12), 1.4)
	Sfx.play_3d(self, global_position, "wyn_plunge", 2.0, 1.0, 14.0)
	_open(LEAP_RECOVER * (0.75 if _hot else 1.0))
	_plunged = true

# Half his health gone: the blade into the floor, the stim into his neck, the roar.
func _enter_rally() -> void:
	_rally_due = false
	_rallied = true
	_set_state("rally")
	velocity = Vector3.ZERO
	_ward_flash = 0.0

func _rally(delta: float, dir: Vector3, dist: float) -> void:
	_plant(delta, 40.0)
	if _in >= 0.35 and _in - delta < 0.35:
		Sfx.play_3d(self, global_position + Vector3(0.0, 1.8, 0.0), "wyn_stim", 3.0, 1.0)
	if not _did and _in >= 0.8:
		_did = true
		_hot = true
		Sfx.play_2d(self, "wyn_roar", -4.0, 1.0)
		Sfx.play_2d(self, "wyn_braam", -2.0, 0.9)
		get_tree().call_group("game", "claim_music", THEME_HOT)
		Fx.impact(get_tree().current_scene, global_position + Vector3(0.0, 1.2, 0.0), Vector3.UP, COL_STIM, 3.0)
		if dist < RALLY_PUSH and _player.has_method("launch"):
			_player.call("launch", dir * lerpf(14.0, 6.0, dist / RALLY_PUSH) + Vector3(0.0, 4.0, 0.0))
		if _player.has_method("add_shake"):
			_player.call("add_shake", clampf(0.32 - dist * 0.008, 0.06, 0.32))
	if _in >= RALLY_TIME:
		_enter_stalk()

# Fallen off the map (the rooftops' void calls this, and on the rooftops his
# spawn is over the street): he is back on your level, a fair way off, and the
# fight goes on. If he had not got up yet, he is still kneeling.
func _vanish() -> void:
	if _dead:
		return
	var at := _spot()
	global_position = at + Vector3(0.0, 0.1, 0.0)
	_home = at
	velocity = Vector3.ZERO
	_air = false
	_hop = false
	if _marker != null:
		_marker.queue_free()
		_marker = null
	if _state != "kneel" and _state != "rise":
		_enter_stalk()
		Sfx.play_2d(self, "wyn_braam", -4.0, 1.1)

# Somewhere to stand on your level, 16-28 m off, that the navmesh says
# connects to you. Before the navmesh is up there is nowhere, and he goes back
# to where he started.
func _spot() -> Vector3:
	if _player == null or not is_instance_valid(_player):
		return _home
	var map := get_world_3d().navigation_map
	var ppos: Vector3 = _player.global_position
	for i in 24:
		var a := randf() * TAU
		var p := NavigationServer3D.map_get_closest_point(map, ppos + Vector3(cos(a), 0.0, sin(a)) * randf_range(16.0, 28.0))
		if p.length_squared() < 0.01 or absf(p.y - ppos.y) > 4.0 or p.distance_to(ppos) < 12.0:
			continue
		var path := NavigationServer3D.map_get_path(map, p, ppos, true)
		if path.is_empty() or path[path.size() - 1].distance_to(ppos) > 3.0:
			continue
		return p
	return _home

# ------------------------------------------------------------------- wall ----

# The slab that comes up behind you the moment he commits. It is placed on the
# far side of you from him, so it takes away the retreat and nothing else: the
# flanks stay open, which is where the fight wants you to go anyway. And a
# lunge you sidestep goes into it.
func _summon_wall() -> void:
	if _player == null:
		return
	var away := _player.global_position - global_position
	away.y = 0.0
	if away.length() < 0.2:
		return
	away = away.normalized()
	var foot: Vector3 = _player.global_position + away * WALL_BACK
	var body := StaticBody3D.new()
	body.position = foot + Vector3(0.0, WALL_H * 0.5 - WALL_H, 0.0)   # starts sunk
	body.rotation.y = atan2(away.x, away.z)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(WALL_W, WALL_H, 0.55)
	cs.shape = bs
	body.add_child(cs)
	var slab := Build.mat({albedo_color = Color(0.045, 0.045, 0.055), metallic = 0.9, roughness = 0.34})
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(WALL_W, WALL_H, 0.55)
	bm.material = slab
	mi.mesh = bm
	body.add_child(mi)
	# a lit seam up each side and a row of teeth along the top, so it reads as his
	var lit := _glow_mat(Color(1.0, 0.28, 0.08), 3.2)
	for sx in [1.0, -1.0]:
		var seam := MeshInstance3D.new()
		var sbm := BoxMesh.new()
		sbm.size = Vector3(0.10, WALL_H * 0.88, 0.60)
		sbm.material = lit
		seam.mesh = sbm
		seam.position = Vector3(sx * WALL_W * 0.44, 0.0, 0.0)
		body.add_child(seam)
	for i in 9:
		var tooth := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		Build.props(tm, {
			top_radius = 0.0, bottom_radius = 0.17, height = 0.52, radial_segments = 5, material = slab,
		})
		tooth.mesh = tm
		tooth.position = Vector3((float(i) - 4.0) * (WALL_W / 9.0), WALL_H * 0.5 + 0.24, 0.0)
		body.add_child(tooth)
	get_tree().current_scene.add_child(body)
	Sfx.play_3d(self, foot, "impact", 4.0, 0.45)
	# slam up, hold, sink away
	var up := foot + Vector3(0.0, WALL_H * 0.5 - 0.35, 0.0)
	var tw := body.create_tween()
	tw.tween_property(body, "position", up, 0.16).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	tw.tween_interval(WALL_LIFE)
	tw.tween_property(body, "position", body.position, 0.45).set_trans(Tween.TRANS_CUBIC)
	tw.tween_callback(body.queue_free)

# ------------------------------------------------------------------ damage ---

# A short red wave runs from the impact across the moving plates. Keep
# the blue ward, sword and visor readable throughout the surge.
const SURGE_SHADER := "shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
uniform float phase;
uniform vec3 origin;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float d = distance(world, origin);
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float front = d - (0.12 + 3.0 * phase);
	float band = 1.0 - smoothstep(0.015, 0.24, abs(front));
	float wake = smoothstep(-1.25, 0.0, front) * (1.0 - smoothstep(0.0, 0.18, front));
	float heat = 0.021 + edge * edge * 0.46 + band * (0.32 + 0.61 * edge) + wake * 0.092;
	ALBEDO = vec3(1.0, 0.004 + 0.008 * band, 0.016) * heat;
	ALPHA = 1.0 - smoothstep(0.30, 1.0, phase);
}"

func _surge(point: Vector3) -> void:
	if _surge_mat == null:
		var shader := Shader.new()
		shader.code = SURGE_SHADER
		_surge_mat = ShaderMaterial.new()
		_surge_mat.shader = shader
	if _surge_left <= 0.0:
		for plate in _plates:
			plate.material_overlay = _surge_mat
	_surge_left = SURGE_TIME
	if point == Vector3.ZERO or point.distance_to(_torso.global_position) > 2.0:
		point = _torso.global_position
	_surge_origin = to_local(point)
	_update_surge(0.0)

func _update_surge(delta: float) -> void:
	_surge_left = maxf(0.0, _surge_left - delta)
	if _surge_left <= 0.0:
		for plate in _plates:
			plate.material_overlay = null
		return
	_surge_mat.set_shader_parameter("origin", to_global(_surge_origin))
	_surge_mat.set_shader_parameter("phase", 1.0 - _surge_left / SURGE_TIME)

# What a hit does depends entirely on the stance, and each one sounds and looks
# different so you learn it by shooting: a blue ring off the ward, a dull spark
# while he walks or attacks, a big red burst when he is open.
func take_pellet(amount: float, point: Vector3, shell: Projectile.Shell) -> void:
	take_damage(amount, point, null, shell)

func take_damage(amount: float, point: Vector3, attacker: Node = null, shell: Projectile.Shell = null) -> void:
	if _dead:
		return
	var src: Node3D = attacker as Node3D
	if src == null:
		src = _player
	var scene := get_tree().current_scene
	var open := _state == "recover" or _state == "stagger" or (_state == "cleave" and _did)
	if open:
		amount *= OPEN_MULT
		_flinch = 1.0
		Fx.impact(scene, point, (point - global_position).normalized(), Color(1.0, 0.22, 0.08), 1.6)
		Sfx.play_3d(self, point, "hit", 2.0, 0.6)
	else:
		match _state:
			"kneel":
				_woken = true
				amount *= INTRO_GUARD
			"guard":
				if src != null:
					var to := src.global_position - global_position
					to.y = 0.0
					if to.length() > 0.05 and (-global_transform.basis.z).dot(to.normalized()) > PARRY_ARC:
						if _parry_cd <= 0.0:
							_parry(amount, point, src)
							return
						amount *= BLOCK_SOAK      # a round that beats the parry still hits the plate
						Fx.impact(scene, point, (global_position - point).normalized(), COL_GUARD, 0.7)
						Sfx.play_3d(self, point, "impact", -2.0, 2.2)
			"stalk":
				_pressure += amount
			"wind", "rush", "swing", "spin", "cleave", "leap", "skyward":
				amount *= COMMIT_MULT
			"rise":
				amount *= INTRO_GUARD
			"rally":
				amount *= RALLY_MULT
				Fx.impact(scene, point, (point - global_position).normalized(), COL_STIM, 0.6)
	var head := is_head_point(point)
	if head:
		amount *= HEADSHOT * Main.head_mult()
		get_tree().call_group("game", "note_headshot")
	amount *= Main.mark_mult(self)   # SUNDER: struck by the anti-tank rifle in the last 30 s (main.gd)
	amount = Main.execute(amount, _hp, MAX_HP, true, head)   # EXECUTIONER
	# Count only damage that got through his stance and ward. The shot
	# that empties the armor is protected through its last pellet.
	var impression := 0.0
	var prior: float = shell.damage_by_target.get(get_instance_id(), 0.0) if shell != null else 0.0
	if _armor > 0.0 or prior > 0.0:
		var total := prior + amount
		if shell != null:
			shell.damage_by_target[get_instance_id()] = total
		if total > ARMOR_CAP:
			impression = total - ARMOR_CAP
			var allowed := maxf(ARMOR_CAP - prior, 0.0)
			_armor = maxf(0.0, _armor - (amount - allowed))
			amount = allowed
			if prior <= ARMOR_CAP:
				_surge(point)
	if amount > 0.0:
		Main.dealt(amount, _hp)
		_hp -= amount
	get_tree().call_group("game", "boss_hp", clampf(_hp / MAX_HP, 0.0, 1.0), _armor / ARMOR_CAPACITY, impression / MAX_HP)
	if not _rallied and _hp <= MAX_HP * 0.5:
		_rally_due = true
	if _hp <= 0.0:
		_die()

# Is a round landing here a headshot? Above his neck, wherever his head has
# got to (it bows, hunches and kneels with him). Not while the ward is up: what
# goes into the ward never reaches him.
func is_head_point(point: Vector3) -> bool:
	return not _dead and _state != "guard" and _head != null and point != Vector3.ZERO and point.y >= _head.global_position.y

func _parry(amount: float, point: Vector3, src: Node3D) -> void:
	_parry_cd = PARRY_CD
	_ward_flash = 1.0
	var from := global_position + Vector3(0.0, 1.3 * SIZE, 0.0)
	var back := (src.global_position + Vector3(0.0, 1.0, 0.0)) - from
	if back.length() < 0.2:
		return
	var p := Projectile.new()
	get_tree().current_scene.add_child(p)
	p.setup(from, back.normalized(), self,
		clampf(amount * REFLECT_FRAC, REFLECT_MIN, REFLECT_MAX), REFLECT_SPEED,
		PackedStringArray(["player"]), COL_GUARD)
	Sfx.play_3d(self, point, "wyn_clang", 2.0, randf_range(0.95, 1.12))
	Fx.impact(get_tree().current_scene, point, (from - point).normalized(), COL_GUARD, 1.4)

# Down: on one knee on his blade, the vents blazing as the rig overloads, then
# it goes, and what kneels there afterwards is cold armour, smoking.
func _die() -> void:
	_dead = true
	if _air or not is_on_floor():
		# killed in the air: he comes down where he was, on whatever is under him
		_air = false
		_hop = false
		var g := _ray(global_position + Vector3(0.0, 0.5, 0.0), global_position + Vector3(0.0, -30.0, 0.0))
		global_position = (g.position as Vector3) if not g.is_empty() else _fly_to
	if _marker != null:
		_marker.queue_free()
		_marker = null
	_set_state("dying")
	remove_from_group("bots")
	_shape.set_deferred("disabled", true)
	if _hitbox != null:
		_hitbox.queue_free()             # (the dead stop no rounds)
		_hitbox = null
	velocity = Vector3.ZERO
	get_tree().call_group("game", "flash_hitmarker", true)
	Sfx.play_3d(self, global_position, "hit", 4.0, 0.5)
	Sfx.play_3d(self, global_position, "wyn_slam", 2.0, 1.0)

func _dying(delta: float) -> void:
	if _in >= 0.75 and _in - delta < 0.75:
		Sfx.play_3d(self, global_position, "wyn_charge", 4.0, 0.55)
		Sfx.play_3d(self, global_position + Vector3(0.0, 1.4, 0.0), "pod_hiss", 0.0, 0.9)
	if not _did and _in >= 2.0:
		_did = true
		var scene := get_tree().current_scene
		var at := global_position + Vector3(0.0, 1.1, 0.0)
		Fx.impact(scene, at, Vector3.UP, Color(1.0, 0.45, 0.12), 3.2)
		Fx.impact(scene, at + Vector3(0.0, 0.3, 0.2), Vector3.BACK, Color(1.0, 0.25, 0.06), 2.0)
		Sfx.play_3d(self, at, "explosion", 2.0, 0.8)
		Sfx.play_2d(self, "wyn_braam", -1.0, 0.7)
		if _player != null and is_instance_valid(_player) and _player.has_method("add_shake"):
			_player.call("add_shake", clampf(0.3 - _player.global_position.distance_to(global_position) * 0.008, 0.05, 0.3))
		get_tree().call_group("game", "boss_music_end")   # (in the story it plays on into his scene)
		get_tree().call_group("game", "boss_defeat_scene", "wynard", 1.5)   # (the story: what he says as he bleeds; before the kill is reported, so the cleared card waits for it)
		get_tree().call_group("game", "on_boss_killed")
	if _in > 12.0:
		_steam.emitting = false
		set_physics_process(false)

# ---------------------------------------------------------------- animation --

# Which way the blade points, as a basis for its pivot: -Z down the blade, and
# `roll` turning the flat about it.
static func _blade(d: Vector3, roll: float) -> Basis:
	var n := d.normalized()
	var b := Basis.looking_at(n, Vector3.UP if absf(n.y) < 0.9 else Vector3.FORWARD)
	return b * Basis(Vector3(0.0, 0.0, 1.0), roll)

# One pose per stance, eased into, and exaggerated on purpose. A pose is where
# the lead hand holds the grip and which way the blade points (in his own
# space, feet at the origin, facing -Z), whether the off hand is on the grip
# too, and how the trunk hunches, sinks, twists and leans. The arms and legs
# are laid by a two-bone solver to meet the hands and feet.
func _animate(delta: float) -> void:
	if _lean == null:
		return
	var col := COL_EMBER
	var glow := 0.55 if _hot else 0.3
	var guard := 0.0
	var core := 0.0
	var hand := Vector3(0.36, 1.02, -0.05)
	var bdir := Vector3(0.30, -0.50, 0.81)
	var roll := 1.4
	var two := 0.0
	var free_l := Vector3(-0.36, 1.0, 0.02)
	var hunch := 0.14 if _hot else 0.08
	var drop := 0.02
	var lean := 0.0
	var twist := 0.0
	var stance := Vector2(0.15, 0.0)    # half the gap between the feet; the off foot forward by y
	var kneel := 0.0
	var tuck := 0.0
	var look := true
	var head_p := 0.0
	var legs := 0.0
	var flip := 0.0
	var k := 1.0 - exp(-9.0 * delta)
	var sp := Vector2(velocity.x, velocity.z).length()
	match _state:
		"kneel":
			hand = Vector3(0.02, 1.12, -0.52)
			bdir = Vector3.DOWN
			roll = 0.0
			two = 1.0
			hunch = 0.30
			drop = 0.42
			kneel = 1.0
			look = false
			head_p = -0.55
			glow = 0.1
		"rise":
			var u := clampf(_in / RISE_TIME, 0.0, 1.0)
			kneel = 1.0 - smoothstep(0.0, 0.5, u)
			drop = 0.42 * kneel + 0.02
			hunch = 0.28 * kneel + 0.04
			look = u > 0.35
			head_p = -0.55 * kneel
			if u < 0.5:
				hand = Vector3(0.02, 1.12 + 0.3 * (1.0 - kneel), -0.52)
				bdir = Vector3.DOWN
				roll = 0.0
				two = 1.0
				glow = 0.1
			else:
				# the salute: the blade up before his face, the edge lighting
				hand = Vector3(0.05, 1.50, -0.36)
				bdir = Vector3(0.0, 1.0, 0.1)
				roll = 0.0
				free_l = Vector3(-0.38, 1.02, 0.0)
				col = COL_BLAZE
				glow = lerpf(0.2, 1.0, smoothstep(0.5, 0.8, u))
			k = 1.0 - exp(-5.0 * delta)
		"stalk":
			legs = clampf(sp / STALK_SPEED, 0.0, 1.0)
			hand += Vector3(0.0, 0.0, sin(_gait) * 0.05 * legs)
			free_l += Vector3(0.0, 0.0, -sin(_gait) * 0.12 * legs)
		"guard":
			col = COL_GUARD
			glow = 1.0
			guard = 1.0
			hand = Vector3(0.24, 1.26, -0.28)
			bdir = Vector3(-0.12, 0.96, -0.22)
			roll = 0.0
			free_l = Vector3(-0.14, 1.32, -0.60)    # the emitter thrust out ahead of him
			hunch = -0.04
			drop = 0.08
			stance = Vector2(0.2, 0.18)
			legs = clampf(sp / GUARD_SPEED, 0.0, 1.0)  # (still coming)
		"wind":
			var w := smoothstep(0.0, 1.0, clampf(_in / (HOT_WIND if _hot else WIND_TIME), 0.0, 1.0))
			col = COL_EMBER.lerp(COL_BLAZE, w)
			glow = lerpf(glow, 1.0, w)
			hand = Vector3(0.30, 1.15, -0.25).lerp(Vector3(0.30, 1.62, 0.12), w)
			bdir = Vector3(0.2, -0.2, -0.95).lerp(Vector3(0.25, 0.55, 0.80), w)
			roll = 1.4
			two = 1.0
			hunch = -0.20 * w
			drop = 0.12 * w
			twist = 0.35 * w
			stance = Vector2(0.18, 0.2)
			k = 1.0 - exp(-18.0 * delta)
		"rush":
			col = COL_BLAZE
			glow = 1.0
			hand = Vector3(0.30, 1.55, 0.10)
			bdir = Vector3(0.28, 0.5, 0.82)
			roll = 1.4
			two = 1.0
			hunch = 0.25
			lean = 0.22                     # thrown forward over the front foot
			twist = 0.3
			legs = 1.0
		"swing":
			col = COL_BLAZE
			glow = 1.0
			two = 1.0
			stance = Vector2(0.18, 0.25)
			var big := _overhead() or _bound
			var raise := _raise_time()
			# alternate sides so the cuts read as a combination
			var side := 1.0 if _swing_n % 2 == 0 else -1.0
			var r_hand := Vector3(side * 0.30, 1.72, 0.02) if not big else Vector3(0.04, 1.95, 0.12)
			var r_dir := Vector3(side * 0.35, 0.72, 0.60) if not big else Vector3(0.0, 0.62, 0.78)
			var e_hand := Vector3(-side * 0.22, 0.95, -0.48) if not big else Vector3(0.04, 0.85, -0.58)
			var e_dir := Vector3(-side * 0.5, -0.55, -0.68) if not big else Vector3(0.0, -0.62, -0.78)
			var s_hand := Vector3(0.30, 1.55, 0.10)
			var s_dir := Vector3(0.28, 0.5, 0.82)
			if _swing_n > 0:
				s_hand = Vector3(side * 0.22, 0.95, -0.48)     # where the last cut ended
				s_dir = Vector3(side * 0.5, -0.55, -0.68)
			roll = side * 1.5 if not big else 1.5
			if _swing_t < raise:
				var r := smoothstep(0.0, 1.0, _swing_t / raise)
				hand = s_hand.lerp(r_hand, r)
				bdir = s_dir.lerp(r_dir, r)
				hunch = lerpf(0.30, -0.18, r)
				twist = side * 0.35 * r
			elif _swing_t < raise + SWING_SLAM:
				var u := (_swing_t - raise) / SWING_SLAM
				var s := u*(0.63+0.37*u)
				var arc := 4.0*s*(1.0-s)
				hand = r_hand.lerp(e_hand,s)+Vector3.FORWARD*arc*.27
				# Carry the point out in front through the middle of the cut.
				bdir = r_dir.lerp(e_dir,s)+Vector3(0,.12,-.82)*arc
				hunch = lerpf(-0.18, 0.34, s)
				twist = lerpf(side * 0.35, -side * 0.4, s)
			else:
				hand = e_hand
				bdir = e_dir
				hunch = 0.34
				drop = 0.08
				twist = -side * 0.4
			if _air:
				# a leaping cut: knees up under him at the top of the bound
				tuck = 0.8 * sin(PI * clampf(_fly_t / maxf(_fly_time, 0.01), 0.0, 1.0))
				lean = 0.12
			k = 1.0 - exp(-60.0 * delta)    # the cut is posed exactly, not eased
		"recover":
			col = COL_SPENT
			glow = 0.05 + 0.05 * (0.5 + 0.5 * sin(_t * 3.2))   # a coal breathing
			core = 1.0
			hand = Vector3(0.10, 1.05, -0.45)
			bdir = Vector3(0.05, -0.95, -0.25)
			roll = 0.0
			two = 1.0
			hunch = 0.55
			drop = 0.22
			stance = Vector2(0.2, 0.15)
			if _plunged:
				# where the leap came down: the blade driven in point first, him low over it
				hand = Vector3(0.02, 1.0, -0.6)
				bdir = Vector3(0.0, -1.0, -0.06)
				hunch = 0.45
				drop = 0.34
		"stagger":
			col = COL_SPENT
			glow = 0.05
			core = 1.0
			var u := smoothstep(0.0, 0.8, _in)
			hand = Vector3(0.42, 0.95, 0.05)
			bdir = Vector3(0.35, -0.9, -0.2)
			roll = 0.0
			free_l = Vector3(-0.22, 1.55, -0.30).lerp(Vector3(-0.38, 0.98, 0.0), u)
			hunch = lerpf(-0.3, 0.42, u)
			lean = -0.12 * (1.0 - u)
			drop = 0.18 * u
			look = false
			head_p = lerpf(0.4, -0.45, u)
			stance = Vector2(0.22, -0.15)
		"spin":
			col = COL_BLAZE
			if _in < SPIN_TELL:
				var w := _in / SPIN_TELL
				glow = lerpf(glow, 1.0, w)
				hand = Vector3(-0.30, 1.05, 0.22)
				bdir = Vector3(-0.55, -0.35, 0.75)
				roll = -1.5
				two = 1.0
				twist = 0.8
				drop = 0.15
				hunch = 0.2
				k = 1.0 - exp(-14.0 * delta)
			elif _in < SPIN_TELL + SPIN_TIME:
				glow = 1.0
				hand = Vector3(0.55, 1.2, -0.25)
				bdir = Vector3(0.95, 0.05, -0.3)
				roll = -1.5
				two = 1.0
				twist = -0.4
				drop = 0.1
				k = 1.0 - exp(-30.0 * delta)
			else:
				hand = Vector3(0.35, 1.0, -0.3)
				bdir = Vector3(0.6, -0.6, -0.5)
				roll = 1.4
				hunch = 0.2
			stance = Vector2(0.22, 0.1)
		"cleave":
			var tell := HOT_CLEAVE_TELL if _hot else CLEAVE_TELL
			if not _did:
				var w := smoothstep(0.0, tell - 0.125, _in)
				col = COL_EMBER.lerp(COL_BLAZE, w)
				glow = lerpf(glow, 1.0, w)
				hand = Vector3(0.20, 1.2, -0.2).lerp(Vector3(0.04, 2.0, -0.02), w)
				bdir = Vector3(0.3, 0.3, -0.9).lerp(Vector3(0.0, 0.97, 0.24), w)
				roll = 1.5
				two = 1.0
				hunch = -0.15 * w
				drop = 0.06
				k = 1.0 - exp(-14.0 * delta)
				# Begin the cut during the last eighth of a second. The
				# edge meets the ground as the fissure leaves his sword.
				if _in > tell - 0.125:
					var u := (_in - tell + 0.125) / 0.125
					var fall := u * u
					var pitch := lerpf(-0.24, 2.26, fall)
					hand = hand.lerp(Vector3(.04,.82,-.62), fall) + Vector3.FORWARD * .22 * sin(PI * fall)
					bdir = Vector3(0.0, cos(pitch), -sin(pitch))
					hunch = lerpf(hunch, .5, fall)
					drop = lerpf(drop, .2, fall)
					k = 1.0
			else:
				col = COL_SPENT
				glow = 0.15
				core = 1.0
				hand = Vector3(0.04, 0.82, -0.62)
				bdir = Vector3(0.0, -0.62, -0.78)
				roll = 1.5
				two = 1.0
				hunch = 0.5
				drop = 0.2
				k = 1.0
			stance = Vector2(0.2, 0.25)
		"leap":
			col = COL_BLAZE
			glow = 1.0
			two = 1.0
			roll = 1.5
			if not _air:
				hand = Vector3(0.32, 1.0, 0.22)
				bdir = Vector3(0.3, -0.3, 0.9)
				drop = 0.30
				hunch = 0.35
				stance = Vector2(0.2, 0.1)
			else:
				var u := clampf(_fly_t / maxf(_fly_time, 0.01), 0.0, 1.0)
				if _fly_apex > 2.5:
					flip = TAU * smoothstep(0.1, 0.7, u)    # a somersault over the top of the arc (none under a low roof)
				if u < 0.72:
					hand = Vector3(0.04, 1.55, -0.05)   # balled up, the blade laid along his back
					bdir = Vector3(0.0, 0.35, 0.94)
					hunch = 0.45
					tuck = 1.0
				else:
					hand = Vector3(0.02, 1.3, -0.5)     # coming down: point first
					bdir = Vector3(0.0, -1.0, -0.12)
					roll = 0.0
					hunch = 0.25
					tuck = 0.25
				k = 1.0 - exp(-24.0 * delta)
		"skyward":
			col = COL_BLAZE
			glow = 1.0
			two = 1.0
			roll = 1.5
			k = 1.0 - exp(-26.0 * delta)
			match _sky_phase:
				0:   # coiled low, the blade trailing low behind him
					hand = Vector3(0.36, 0.70, 0.30)
					bdir = Vector3(0.30, -0.40, 0.87)
					drop = 0.36
					hunch = 0.42
					twist = 0.4
					stance = Vector2(0.24, 0.22)
				1:   # going up, the blade brought up from under him across his front
					var r := smoothstep(0.35, 1.0, clampf(_fly_t / maxf(_fly_time, 0.01), 0.0, 1.0))
					hand = Vector3(0.36, 0.85, 0.10).lerp(Vector3(-0.22, 1.95, -0.30), r)
					bdir = Vector3(0.30, -0.55, -0.78).lerp(Vector3(-0.30, 0.86, -0.40), r)
					twist = lerpf(0.4, -0.45, r)
					hunch = lerpf(0.2, -0.25, r)
					tuck = 0.6 * (1.0 - r)
					lean = -0.08
				2:   # the cut thrown, coming down
					hand = Vector3(-0.22, 1.85, -0.25)
					bdir = Vector3(-0.32, 0.80, -0.50)
					twist = -0.45
					hunch = -0.15
					tuck = 0.3
				_:   # down again
					hand = Vector3(0.30, 1.0, -0.40)
					bdir = Vector3(0.40, -0.60, -0.70)
					drop = 0.28
					hunch = 0.3
					stance = Vector2(0.24, 0.18)
		"rally":
			col = COL_STIM if _did else COL_SPENT
			glow = 1.0 if _did else 0.2
			hand = Vector3(0.15, 1.1, -0.45)
			bdir = Vector3(0.05, -0.95, -0.25)
			roll = 0.0
			if _in < 0.8:
				free_l = Vector3(-0.10, 1.72, 0.10)    # the stim, into his neck
				hunch = 0.3
				drop = 0.12
			else:
				free_l = Vector3(-0.5, 1.45, -0.15)    # flung out in the roar
				hunch = -0.25
				look = false
				head_p = 0.4
			stance = Vector2(0.24, 0.12)
		"dying":
			var u := smoothstep(0.0, 0.7, _in)
			hand = Vector3(0.02, 1.08, -0.5)
			bdir = Vector3.DOWN
			roll = 0.0
			two = 1.0
			kneel = u
			drop = 0.42 * u
			look = false
			head_p = -0.3 - 0.4 * smoothstep(2.0, 3.5, _in)
			hunch = 0.3 + 0.25 * smoothstep(2.0, 3.5, _in)
			if not _did:
				col = COL_CORE
				glow = 0.2
				core = 0.6 + 1.0 * smoothstep(0.7, 2.0, _in)
			else:
				glow = 0.0
				core = 0.0
			k = 1.0 - exp(-6.0 * delta)
	if _hop:
		# over it: his knees up under him, thrown a little forward
		legs = 0.0
		tuck = 0.85 * sin(PI * clampf(_fly_t / maxf(_fly_time, 0.01), 0.0, 1.0))
		lean = maxf(lean, 0.14)
		k = maxf(k, 1.0 - exp(-24.0 * delta))
	# a hit while he is open jolts him
	_flinch = maxf(0.0, _flinch - delta * 5.0)
	# The knees give first, then the collar and helmet catch up.
	_land_k = move_toward(_land_k,0.0,delta*4.9)
	drop += .086*_land_k
	hunch += .097*_land_k

	# ---- glow: one colour language across the visor, the edge, the vents ----
	_col = _col.lerp(col, 1.0 - exp(-10.0 * delta))
	_glow_k = lerpf(_glow_k, glow, 1.0 - exp(-10.0 * delta))
	_guard_k = lerpf(_guard_k, guard, 1.0 - exp(-12.0 * delta))
	_core_k = lerpf(_core_k, core, 1.0 - exp(-(14.0 if core > _core_k else 3.0) * delta))
	var vein := 1.0 if _hot and not (_dead and _did) else 0.0
	_vein_k = lerpf(_vein_k, vein, 1.0 - exp(-3.0 * delta))
	var dark := _dead and _did
	_visor.emission = _col
	_visor.albedo_color = _col if not dark else Color(0.05, 0.03, 0.03)
	_visor.emission_energy_multiplier = (0.8 + _glow_k * 6.5) if not dark else 0.0
	_edge.emission = _col
	_edge.albedo_color = _col if not dark else Color(0.1, 0.1, 0.1)
	_edge.emission_energy_multiplier = (0.4 + _glow_k * 7.5) if not dark else 0.0
	_edge_light.light_color = _col
	_edge_light.light_energy = _glow_k * 4.5 if not dark else 0.0
	var pulse := 0.5 + 0.5 * sin(_t * 5.5)
	_heat.emission_energy_multiplier = _core_k * (5.0 + 4.0 * pulse)
	_core_light.light_energy = _core_k * (0.9 + 0.6 * pulse)
	for i in _flaps.size():
		_flaps[i].rotation.x = _core_k * (1.15 if i < 2 else -1.1)
	_veins.emission_energy_multiplier = _vein_k * (2.5 + 1.5 * sin(_t * 7.0 + 1.0))
	_fluid.emission = COL_FLUID.lerp(COL_CORE, _vein_k)
	_fluid.albedo_color = _fluid.emission
	_fluid.emission_energy_multiplier = 0.0 if dark else 1.2 + 0.6 * (0.5 + 0.5 * sin(_t * (2.0 + 4.0 * _vein_k)))
	_emitter.emission_energy_multiplier = 0.3 + _guard_k * 5.0 + _ward_flash * 4.0
	_ward_flash = maxf(0.0, _ward_flash - delta * 5.0)
	var wa := _guard_k * 0.09 + _ward_flash * 0.6
	_ward.visible = wa > 0.01
	_ward_mat.albedo_color = Color(COL_GUARD.r, COL_GUARD.g, COL_GUARD.b, wa)
	_ward.scale = Vector3.ONE * (0.9 + 0.1 * _guard_k + _ward_flash * 0.08)
	_sparks.emitting = _state == "stalk" and sp > 0.8
	_steam.emitting = _core_k > 0.4 or (dark and _in < 12.0)
	_embers.emitting = _hot and not _dead

	# ---- the trunk ----
	_sw_pos = _sw_pos.lerp(hand, k)
	var blade := _blade(bdir, roll)
	if _state == "cleave" and bdir.normalized().y >= 0.9:
		# Keep the edge facing forward as the point crosses vertical.
		blade = Basis.looking_at(bdir, Vector3.BACK) * Basis(Vector3.BACK, roll)
	_sw_q = _sw_q.slerp(Quaternion(blade), k)
	_sword.transform = Transform3D(Basis(_sw_q), _sw_pos)
	_two_k = lerpf(_two_k, two, k)
	_free_l = _free_l.lerp(free_l, k)
	_hunch = lerpf(_hunch, hunch + _flinch * 0.12, k)
	_drop = lerpf(_drop, drop, k)
	_lean_a = lerpf(_lean_a, lean, k)
	_twist = lerpf(_twist, twist, k)
	_kneel_k = lerpf(_kneel_k, kneel, k)
	_tuck = lerpf(_tuck, tuck, k)
	_stance = _stance.lerp(stance, k)
	var walk := Vector3(velocity.x, 0.0, velocity.z) * global_transform.basis   # in his own space
	var spd := walk.length()
	var prev := _gait
	if legs > 0.01:
		_gait += minf(spd / 0.62 * PI, 24.0) * delta
	if legs > 0.05 and int(prev / PI) != int(_gait / PI):
		Sfx.play_3d(self, global_position, "wyn_step", 2.0 if _state == "stalk" else -2.0, randf_range(0.92, 1.05))
	var bob := absf(cos(_gait)) * 0.03 * legs
	_torso.position = Vector3(0.0, HIP_Y - _drop + bob, 0.0)
	_torso.rotation = Vector3(-_hunch, _twist, sin(_gait) * 0.04 * legs)
	_flip_a = flip
	# the lean pivots at his feet; the somersault turns him about his middle
	var fb := Basis(Vector3.RIGHT, -_flip_a)
	_lean.basis = Basis(Vector3.RIGHT, -_lean_a - _flip_a).scaled(Vector3.ONE * SIZE)
	_lean.position = Vector3(0.0, FLIP_AT, 0.0) - fb * Vector3(0.0, FLIP_AT, 0.0)

	# ---- the head: on you, unless he is bowed, reeling or roaring ----
	var hy := 0.0
	var hp := head_p
	if look and _player != null and is_instance_valid(_player):
		var eye := _torso.global_transform * Vector3(0.0, 1.0, 0.0)
		var to := _torso.global_transform.basis.inverse() * (_player.global_position + Vector3(0.0, 1.5, 0.0) - eye)
		hy = clampf(atan2(-to.x, -to.z), -0.75, 0.75)
		hp = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.5, 0.45)
	_head_rot = _head_rot.lerp(Vector2(hp, hy), 1.0 - exp(-6.0 * delta))
	_head.rotation = Vector3(_head_rot.x+.072*_land_k,_head_rot.y,0.0)

	# ---- the coat: flung back by speed, swaying with the walk ----
	_coat_x = lerpf(_coat_x, -clampf(spd * 0.05, 0.0, 0.7) - 0.04 * sin(_t * 1.7) - 0.06 * legs * absf(sin(_gait)), 1.0 - exp(-5.0 * delta))
	_coat.rotation = Vector3(_coat_x-.18*_land_k,-_twist*.34,.075*sin(_gait-.42)*legs)
	var cutting := (_state=="swing" and _swing_t>=_raise_time() and _swing_t<_raise_time()+SWING_SLAM+.045)
	cutting = cutting or (_state=="spin" and _in>=SPIN_TELL and _in<SPIN_TELL+SPIN_TIME)
	cutting = cutting or (_state == "cleave" and not _did and _in >= (HOT_CLEAVE_TELL if _hot else CLEAVE_TELL) - .12)
	cutting = cutting or (_state == "cleave" and _did and _land_k > .87) or (_state == "skyward" and _sky_phase == 1)
	_cut.sample(delta,cutting,_sword.to_global(Vector3(-.08,0,-.56)),_sword.to_global(Vector3(.06,0,-1.96)),Color(_col,.38))

	# ---- the arms: the lead hand on the grip, the off hand on it below or free ----
	var tinv := _torso.transform.affine_inverse()
	var grip2 := _sword.transform * Vector3(0.0, 0.0, GRIP2)
	var targets := [_sword.transform.origin, _free_l.lerp(grip2, _two_k)]
	for side in 2:
		var sx := 1.0 if side == 0 else -1.0
		var sh := Vector3(SHOULDER.x * sx, SHOULDER.y, SHOULDER.z)
		var r: Array = Bot._two_bone(sh, tinv * (targets[side] as Vector3), UARM, FARM, Vector3(sx * 0.9, -0.5, 0.7), false)
		_uarm[side].transform = Transform3D(r[0] as Basis, sh)
		_farm[side].transform = Transform3D(r[1] as Basis, r[2] as Vector3)

	# ---- the legs: feet planted under him, stepping with the walk; on one
	# knee the right foot goes back on its toes ----
	var mdir := walk / spd if spd > 0.1 else Vector3(0.0, 0.0, -1.0)
	var stride := (0.42 if _state == "rush" else 0.26 * clampf(spd / STALK_SPEED, 1.0, 1.7)) * legs
	for side in 2:
		var sx := 1.0 if side == 0 else -1.0
		var ph := _gait + (0.0 if side == 0 else PI)
		var stand := Vector3(sx * _stance.x, ANKLE_Y, _stance.y * (0.6 if side == 0 else -1.0))
		var knelt := Vector3(0.15, ANKLE_Y + 0.03, 0.48) if side == 0 else Vector3(-0.17, ANKLE_Y, -0.30)
		var ft := stand.lerp(knelt, _kneel_k)
		ft += mdir * (sin(ph) * stride) + Vector3(0.0, maxf(0.0, cos(ph)) * 0.12 * legs, 0.0)
		ft += Vector3(0.0, 0.35, 0.2) * _tuck
		var hip := Vector3(sx * 0.12, _torso.position.y - 0.05, 0.0)
		var r: Array = Bot._two_bone(hip, ft, THIGH, SHIN, Vector3(0.0, 0.0, -1.0), true)
		_thigh[side].transform = Transform3D(r[0] as Basis, hip)
		_shin[side].transform = Transform3D(r[1] as Basis, r[2] as Vector3)
		_foot[side].transform = Transform3D(Basis(Vector3.RIGHT, (1.0 if side == 0 else 0.0) * _kneel_k), ft)

# A fissure of fire run along the floor from where his blade went in: a glowing
# split, and rock bursting up behind its front. It burns whoever it passes under
# who is not off the ground, once. It stops at a wall or a ledge.
class Fissure extends Node3D:
	const SEG := 1.0
	var origin := Vector3.ZERO
	var dir := Vector3.FORWARD
	var y := 0.0
	var player: Node3D
	var boss: Node3D
	var speed := 21.0
	var length := 38.0
	var dmg := 20.0
	var half := 1.2
	var _run := 0.0
	var _front := 0.0
	var _n := 0
	var _hit := false
	var _done := false
	var _fade := 1.4
	var _crack: BoxMesh
	var _crack_mat: StandardMaterial3D
	var _spike: CylinderMesh

	func _ready() -> void:
		_crack_mat = Build.mat({
			shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, emission_enabled = true,
			emission = Color(1.0, 0.4, 0.1), emission_energy_multiplier = 3.2,
			albedo_color = Color(1.0, 0.45, 0.12),
		})
		_crack = BoxMesh.new()
		_crack.size = Vector3(0.3, 0.04, 1.15)
		_crack.material = _crack_mat
		var rock := Build.mat({
			albedo_color = Color(0.09, 0.08, 0.075), roughness = 0.9, emission_enabled = true,
			emission = Color(0.9, 0.25, 0.05), emission_energy_multiplier = 0.6,
		})
		_spike = CylinderMesh.new()
		Build.props(_spike, {
			top_radius = 0.0, bottom_radius = 0.24, height = 1.3, radial_segments = 5, material = rock,
		})

	func _physics_process(delta: float) -> void:
		if _done:
			_fade -= delta
			_crack_mat.emission_energy_multiplier = maxf(0.0, _fade) * 2.3
			if _fade <= 0.0:
				queue_free()
			return
		_run += speed * delta
		while not _done and _front + SEG <= _run:
			_front += SEG
			_segment()
		if _front >= length:
			_done = true

	func _segment() -> void:
		var space := get_world_3d().direct_space_state
		var ex: Array[RID] = []
		for n: Node in [player, boss]:
			if n is CollisionObject3D and is_instance_valid(n):
				ex.append((n as CollisionObject3D).get_rid())
		var p := origin + dir * _front
		var last := origin + dir * (_front - SEG)
		var wall := PhysicsRayQueryParameters3D.create(Vector3(last.x, y + 0.5, last.z), Vector3(p.x, y + 0.5, p.z))
		wall.exclude = ex
		if not space.intersect_ray(wall).is_empty():
			_done = true
			return
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, y + 1.2, p.z), Vector3(p.x, y - 2.5, p.z))
		q.exclude = ex
		var h := space.intersect_ray(q)
		if h.is_empty():
			_done = true               # off a ledge
			return
		y = (h.position as Vector3).y
		var at := Vector3(p.x, y, p.z)
		var c := MeshInstance3D.new()
		c.mesh = _crack
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(c)
		c.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP).rotated(Vector3.UP, randf_range(-0.2, 0.2)), at + Vector3(0.0, 0.02, 0.0))
		c.scale = Vector3(randf_range(0.7, 1.3), 1.0, 1.0)
		# rock punching up behind the front, and sinking back
		var side := 1.0 if _n % 2 == 0 else -1.0
		var piv := Node3D.new()
		add_child(piv)
		var right := dir.cross(Vector3.UP)
		piv.global_position = at + right * side * randf_range(0.15, 0.4)
		piv.rotation = Vector3(randf_range(-0.25, 0.25), randf() * TAU, side * randf_range(0.15, 0.35))
		var s := MeshInstance3D.new()
		s.mesh = _spike
		s.position.y = 0.6
		piv.add_child(s)
		piv.scale = Vector3(1.0, 0.05, 1.0) * randf_range(0.7, 1.15)
		var sc := piv.scale.x
		var tw := piv.create_tween()
		tw.tween_property(piv, "scale", Vector3(sc, sc, sc), 0.07).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.3)
		tw.tween_property(piv, "scale", Vector3(sc, 0.02, sc), 0.5).set_trans(Tween.TRANS_CUBIC)
		tw.tween_callback(piv.queue_free)
		if _n % 2 == 0:
			Fx.impact(get_tree().current_scene, at + Vector3(0.0, 0.1, 0.0), Vector3.UP, Color(0.36, 0.3, 0.26), 1.1, false, false)
		if _n % 4 == 0:
			Sfx.play_3d(self, at, "wyn_tear", -1.0, randf_range(0.9, 1.15), 8.0)
		_n += 1
		if not _hit and player != null and is_instance_valid(player):
			var off := player.global_position - at
			if Vector2(off.x, off.z).length() < half and off.y < 1.2:   # (a full jump clears it, a hop does not)
				_hit = true
				player.call("take_damage", dmg, at, boss if is_instance_valid(boss) else null)
				if player.has_method("launch"):
					player.call("launch", Vector3(dir.x * 2.0, 6.0, dir.z * 2.0))
