extends "res://scripts/giant.gd"
# THE MANGLER. It was one of the garrison. The parasite in him has drawn his
# body out to twice a brute's height and starved it thin: grey dead skin pulled
# taut over bones too long for it, split where the wet red cords of the thing
# show through, the rags of his uniform still on him. His chest is opened down
# the front, the ribs spread like a cage round the parasite's knot, glowing a
# sick green where his heart was. His arms hang to the ground, the long fingers
# trailing; his neck is drawn out and craned forward, and on the end of it is
# his face, whole and calm, the eyes open, looking at you. (Until 2026-11-06 it
# was all bare fibre, eyeless and mandibled, on backward knees.)
#
# It walks, at a man's walking pace, and it does not stop. It takes an enormous amount of killing
# (MAX_HP); a round into the knot in its chest hurts it most (CORE), its head
# takes headshots. Get within reach and it rakes one arm through most of a
# circle in front of it (SWEEP: a long reach, a short warning); further off and
# it rears up both arms, marks the ground round where you stand, and brings
# them down into it (SLAM: a ground-pound wide enough that the answer is to get
# out of there, not to step aside or jump). Either throws you. Where the way is low (a door, a
# crypt) it folds itself down to fit.
#
# It is one body, a member of the garrison ("bots"): weapons, perks and the
# level's count treat it as one of them.

const Sfx = preload("res://scripts/sfx.gd")
const Main = preload("res://scripts/main.gd")
const Fx = preload("res://scripts/fx.gd")
const FortKit = preload("res://scripts/fortkit.gd")
const Bot = preload("res://scripts/bot.gd")
const Pickup = preload("res://scripts/pickup.gd")
const Healthkit = preload("res://scripts/healthkit.gd")
const Build = preload("res://scripts/build.gd")
const Drowned = preload("res://scripts/drowned.gd")

const MAX_HP := 3200.0
const HEADSHOT := 1.5
const CORE := 1.75                 # the parasite's knot in his opened chest
const SPEED := 4.2                 # a walk (yours is 8.4): it keeps coming, and it closes
const TURN := 2.2                  # rad/s it can turn while walking
const STRIDE := 1.3                # a foot's swing either side of the hip, walking (its gait is matched to it)
const STEP_UP := 1.0               # legs that long step over a log, a kerb, a low rock (its feet would stop dead at them)
const GRAVITY := 22.0
const SWEEP_REACH := 7.6           # from its feet: the arm's arc
const SWEEP_ARC := 1.7             # rad either side of where it faces: most of a circle
const SWEEP_WIND := 0.3             # (halved 2026-11-03: in its reach is where you must not be)
const SWEEP_HIGH := 4.5            # an arm that long reaches up over a jump
const SWEEP_TIME := 0.4
const SWEEP_DMG := 34.0
const SLAM_MIN := 4.0
const SLAM_MAX := 11.0
const SLAM_WIND := 0.55            # (halved 2026-11-03: out of a 6.5 m ring from its middle takes 0.8 s walking, 0.45 sprinting; the answer is to stay out of its range)
const SLAM_TIME := 0.35
const SLAM_RADIUS := 6.5           # the ground-pound: get out of the area
const SLAM_HIGH := 4.0             # and up off the ground: no jumping it
const SLAM_DMG := 55.0
const RECOVER := 1.0
const ATTACK_CD := 1.1
const THROW := 9.0                 # how hard a blow sends you (m/s), and up
const AMMO_DROPS := 2
const KIT_CHANCE := 0.35
# its frame (standing; STOOP folds it down to about 2.8 m)
const HIP_H := 2.9
const THIGH := 1.75
const SHIN := 1.8
const ANKLE_H := 0.32
const SPINE := 2.2
const LEAN := 22.0                 # degrees forward, standing: stooped, as a tall man stoops (40, a gorilla's hunch, until 2026-11-06)
const SHOULDER_X := 0.72
const UARM := 2.7
const FARM := 3.0
const NECK := Vector3(0.0, 0.9, 1.25)      # shoulders' centre to the head, in its chest's space: drawn out long, craned forward (his head no higher than its old one: STAND_TOP)
const STAND_TOP := 6.1
const FOLD_TOP := 2.8

var _dead := false
var _last_src := ""
# THE HOST's own (2026-12-09, QUEEN OF CORPSES, asked for: its second form's
# desperation "summons 3 infected manglers", hostqueen.gd): set before
# add_child. Pitch black where it was grey and red, its knot and cords THE
# HOST's green, INFESTED_HP of it, and it comes up out of the ground (RISE).
var infested := false
const INFESTED_HP := 4800.0
# A drowned one (ACT II, 2026-12-24; main.gd THE DROWNED): the parasite in it is
# drowned too. Blue-black, the knot in its chest gone cold, water running down
# all of it (drowned.gd), DROWNED_HP of it, and it is quicker to strike again
# (DROWNED_CD of its rests; its warnings are as long as they were).
var drowned := false
const DROWNED_HP := 5000.0
const DROWNED_CD := 0.62
var _film: ShaderMaterial
const RISE := 2.4
var _rise := 0.0
var _hp := MAX_HP
var _hp_max := MAX_HP
var _state := "hunt"
var _st := 0.0                     # time in the state
var _did := false
var _cd := 2.0
var _side := 0                     # the arm that sweeps
var _slam_at := Vector3.ZERO
var _slam_mark: MeshInstance3D
var _gait := 0.0
var _spd := 0.0
var _stoop := 0.0
var _ceil_t := 0.0
var _ceil_want := 0.0
var _t := 0.0
var _groan_t := 3.0
var _twitch := Vector3.ZERO
var _twitch_t := 1.0
var _burn_t := 0.0
var _burn_tick := 0.0
var _die_t := 0.0
var _hit_flash := 0.0
# the model
var _kit := {}
var _heart: Node3D
var _cage: Node3D
var _root: Node3D
var _torso: Node3D
var _head: Node3D
var _uarm: Array[Node3D] = []
var _farm: Array[Node3D] = []
var _hand: Array[Node3D] = []
var _knuckles: Array[Node3D] = []
var _thigh: Array[Node3D] = []
var _shin: Array[Node3D] = []
var _foot: Array[Node3D] = []
var _hand_at: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]   # where each hand is, in its own space
var _foot_at: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _glow: StandardMaterial3D
var _fibre_mats: Array[StandardMaterial3D] = []
var _tendon: StandardMaterial3D
# collision: the legs (moves it), the leaning torso, the head
var _legs_shape: CollisionShape3D
var _torso_shape: CollisionShape3D
var _head_shape: CollisionShape3D
const HITBOX_LAYER := 1 << 9      # a layer nobody's movement looks for (every round's ray does)
var _shock_t := 0.0               # SHELLSHOCK (shellshock)
const SHOCK_PACE := 0.25          # (a quarter: its pace is set outright, nothing jostles it on as it does the soldiers, Bot.SHOCK_SLOW)

func _ready() -> void:
	add_to_group("bots")
	_step_up = STEP_UP
	if infested:
		add_to_group("infested")
		_hp = INFESTED_HP
		_hp_max = INFESTED_HP
		_rise = RISE
	if drowned:
		add_to_group("drowned")
		_hp = DROWNED_HP
		_hp_max = DROWNED_HP
	_rng.randomize()
	_player = get_tree().get_first_node_in_group("player")
	floor_snap_length = STEP_UP + 0.05   # (and down off them again without a hop)
	_build_model()
	if drowned:
		_film = Drowned.veneer(0.03, 0.02, 2.2)
		Drowned.lay(_root, _film)
	_legs_shape = _shape(CapsuleShape3D.new(), 0.62, 3.2)
	_legs_shape.position.y = 1.6
	_hitbox = Hitbox.new()
	Build.props(_hitbox, {body = self, collision_layer = HITBOX_LAYER, collision_mask = 0})
	_hitbox.add_to_group("bot_part")
	add_child(_hitbox)
	_torso_shape = _shape(CapsuleShape3D.new(), 0.75, 2.6, _hitbox)
	_head_shape = _shape(SphereShape3D.new(), 1.1, 0.0, _hitbox)
	_prog_pos = global_position
	for i in 2:
		_hand_at[i] = Vector3((1.0 if i == 0 else -1.0) * 1.4, 0.3, 1.2)
		_foot_at[i] = Vector3((1.0 if i == 0 else -1.0) * 0.45, ANKLE_H, 0.0)
	_groan_t = _rng.randf_range(1.0, 5.0)
	_animate(0.016)

func _shape(s: Shape3D, r: float, h: float, on: Node = null) -> CollisionShape3D:
	if s is CapsuleShape3D:
		(s as CapsuleShape3D).radius = r
		(s as CapsuleShape3D).height = h
	elif s is SphereShape3D:
		(s as SphereShape3D).radius = r
	var cs := CollisionShape3D.new()
	cs.shape = s
	(on if on != null else self).add_child(cs)
	return cs

# ============================== THE MODEL ==============================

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

func _box(node: Node3D, mat: Material, size: Vector3, pos: Vector3, rot := Vector3.ZERO) -> void:
	var b := minf(0.05, minf(size.x, minf(size.y, size.z)) * 0.22)
	FortKit._chamfer(_put(node, mat), size * 0.5, b, _xf(pos, rot))

func _rod(node: Node3D, mat: Material, a: Vector3, b: Vector3, r0: float, r1 := -1.0, seg := 6) -> void:
	if a.distance_to(b) < 0.001:
		return
	var y := (b - a).normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT).normalized()
	FortKit._frustum(_put(node, mat), r0, r1 if r1 >= 0.0 else r0, a.distance_to(b), seg, Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5), true, true)

# A cord of muscle: `n` strands round a line from a to b, each wound partway
# round it and bellying out in the middle, in the parasite's reds.
func _fibres(node: Node3D, a: Vector3, b: Vector3, r: float, n: int, twist := 0.9, belly := 0.45) -> void:
	var axis := b - a
	if axis.length() < 0.001:
		return
	var dir := axis.normalized()
	var x := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
	var y := dir.cross(x)
	for i in n:
		var a0 := TAU * float(i) / float(n) + _rng.randf_range(-0.4, 0.4)
		var sr := r * _rng.randf_range(0.3, 0.5)
		# mostly the reds; now and then a pale tendon among them
		var mat: Material = _tendon if _rng.randf() < 0.14 else _fibre_mats[_rng.randi_range(0, _fibre_mats.size() - 1)]
		var tw := twist * _rng.randf_range(0.6, 1.4)
		var prev := Vector3.ZERO
		var prev_r := 0.0
		for k in 6:
			var t := float(k) / 5.0
			var swell := sin(PI * t)
			var rr := r * (0.35 + belly * swell) * _rng.randf_range(0.85, 1.15)
			var ang := a0 + tw * t
			var wob := (x * _rng.randf_range(-1.0, 1.0) + y * _rng.randf_range(-1.0, 1.0)) * r * 0.12 * swell
			var p := a + axis * t + (x * cos(ang) + y * sin(ang)) * rr + wob
			var pr := sr * (0.5 + 0.9 * swell)                    # a muscle's belly, thin at its ends
			if k > 0:
				_rod(node, mat, prev, p, prev_r, pr)
			prev = p
			prev_r = pr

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
	_kit.clear()

func _node(parent: Node3D) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	return n

func _wet(col: Color, rough: float) -> StandardMaterial3D:
	var m := Build.mat({albedo_color = col, roughness = rough, metallic_specular = 0.42})
	return m

# A continuous taper through each joint. Transport the section axis around
# bends so the ribs and neck don't twist when the curve passes vertical.
func _form(node: Node3D, mat: Material, path: Array, radii: Array, sides := 10) -> void:
	var t := _put(node, mat)
	var axis := Vector3.RIGHT
	var prev := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in path.size():
		var a: Vector3 = path[maxi(0, i - 1)]
		var b: Vector3 = path[mini(path.size() - 1, i + 1)]
		var dir := (b - a).normalized()
		if absf(axis.dot(dir)) > 0.96:
			axis = Vector3.UP if absf(dir.y) < 0.9 else Vector3.FORWARD
		var across := axis.cross(dir).normalized()
		axis = dir.cross(across)
		var ring := PackedVector3Array()
		var ns := PackedVector3Array()
		var r: Vector2 = radii[i]
		var delta: Vector2 = radii[mini(i + 1, path.size() - 1)] - radii[maxi(i - 1, 0)]
		var slope := delta / maxf(0.001, a.distance_to(b))
		for k in sides:
			var angle := TAU * k / sides
			var tangent := axis * cos(angle) * r.y + across * sin(angle) * r.x
			var normal := (tangent - dir * tangent.dot(axis * cos(angle) * slope.x + across * sin(angle) * slope.y)).normalized()
			ring.append(path[i] + axis * cos(angle) * r.x + across * sin(angle) * r.y)
			ns.append(normal)
		for k in sides:
			var j := (k + 1) % sides
			if i > 0:
				FortKit._tri(t, prev[k], prev[j], ring[j], normals[k], normals[j], ns[j], ns[k])
				FortKit._tri(t, prev[k], ring[j], ring[k], normals[k], ns[j], ns[k], ns[k])
			if i == 0 or i == path.size() - 1:
				var end := -dir if i == 0 else dir
				FortKit._tri(t, ring[k], ring[j], path[i], end, end, end, end)
		prev = ring
		normals = ns

func _limb(node: Node3D, mat: Material, length: float, profile: Array) -> void:
	var path := []
	var radii := []
	for p: Array in profile:
		path.append(Vector3(0, -p[0] * length, p[1]))
		radii.append(Vector2(p[2], p[3]))
	_form(node, mat, path, radii, 14)

# Shreds taper from a folded cuff, staying attached as the limb turns.
func _fray(node: Node3D, cloth: Material, base: float, radius: float, length: float, phase: float) -> void:
	for i in 13:
		var angle := TAU * i / 13 + phase
		var out := Vector3(cos(angle), 0, sin(angle))
		var across := out.cross(Vector3.UP)
		var end := length * (0.55 + 0.44 * sin(angle * 5 + phase))
		var start := Vector3.DOWN * base + out * radius
		_form(node, cloth, [start, start + Vector3.DOWN * 0.103 - out * 0.008,
			start + Vector3.DOWN * (0.114 + end * 0.5) + out * 0.003 + across * 0.021,
			start + Vector3.DOWN * (0.123 + end) + across * (0.04 * sin(angle * 4))],
			[Vector2(0.059, 0.037), Vector2(0.052, 0.024), Vector2(0.032, 0.012), Vector2(0.009, 0.004)], 7)

func _dye(mat: StandardMaterial3D, tex: Dictionary, scale_uv: float, bump: float) -> void:
	Build.props(mat, {albedo_texture = tex["albedo"], roughness_texture = tex["rough"],
		roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED, normal_enabled = true,
		normal_texture = tex["normal"], normal_scale = bump, uv1_triplanar = true, uv1_scale = Vector3.ONE * scale_uv})

func _build_model() -> void:
	_fibre_mats = [_wet(Color(0.22, 0.05, 0.05), 0.44), _wet(Color(0.32, 0.08, 0.07), 0.4), _wet(Color(0.19, 0.045, 0.05), 0.5), _wet(Color(0.43, 0.17, 0.15), 0.46)]
	_tendon = _wet(Color(0.74, 0.64, 0.56), 0.35)
	var skin := _wet(Color(0.5, 0.51, 0.47), 0.8)             # a dead man's: grey, a little green under it
	var livid := _wet(Color(0.36, 0.3, 0.32), 0.8)            # where the blood has settled in him: hands, feet
	var cloth := _wet(Color(0.2, 0.215, 0.18), 0.95)           # what is left of his uniform
	var green := Color(0.72, 1.0, 0.3)
	if infested:
		# THE HOST's: pitch black, its lacquer's wine in the cords, its green in the knot
		_fibre_mats = [_wet(Color(0.07, 0.012, 0.03), 0.25), _wet(Color(0.1, 0.02, 0.045), 0.22), _wet(Color(0.05, 0.01, 0.025), 0.3), _wet(Color(0.13, 0.03, 0.06), 0.25)]
		_tendon = _wet(Color(0.095, 0.067, 0.078), 0.3)
		skin = _wet(Color(0.03, 0.03, 0.032), 0.35)
		livid = _wet(Color(0.02, 0.018, 0.02), 0.35)
		cloth = _wet(Color(0.025, 0.026, 0.024), 0.9)
		green = Bot.INFESTED_EYE
	if drowned:
		_fibre_mats = [_wet(Color(0.05, 0.08, 0.12), 0.2), _wet(Color(0.07, 0.12, 0.17), 0.18), _wet(Color(0.04, 0.07, 0.1), 0.24), _wet(Color(0.13, 0.2, 0.26), 0.2)]
		_tendon = _wet(Color(0.42, 0.52, 0.58), 0.25)
		skin = _wet(Color(0.19, 0.25, 0.29), 0.32)
		livid = _wet(Color(0.12, 0.17, 0.22), 0.32)
		cloth = _wet(Color(0.07, 0.1, 0.13), 0.5)
		green = Color(0.5, 0.82, 1.0)
	var leather := _wet(Color(0.08, 0.07, 0.06), 0.8)
	var nail := _wet(Color(0.069, 0.061, 0.064), 0.4) if infested else _wet(Color(0.55, 0.5, 0.42), 0.4)
	var maw := _wet(Color(0.06, 0.01, 0.01), 0.5)
	var tex := Bot._rig_textures()
	_dye(skin, tex["skin"], 0.92, 1.24)
	_dye(livid, tex["skin"], 1.23, 1.15)
	_dye(cloth, tex["camo"], 0.76, 0.91)
	_dye(leather, tex["leather"], 1.6, 0.95)
	_dye(_tendon, tex["skin"], 1.72, 0.83)
	for m: StandardMaterial3D in _fibre_mats:
		_dye(m, tex["leather"], 0.76, 0.64)
	_glow = Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, emission_enabled = true,
		emission = green, emission_energy_multiplier = 2.4,
		albedo_color = green,
	})
	_root = _node(self)

	# ---- the torso: its own +Y up the spine, +Z forward ----
	_torso = _node(_root)
	# his hips in the rags of his trousers and his belt; a starved waist
	_form(_torso, cloth, [Vector3(0, -0.18, -0.03), Vector3(0, -0.032, -0.023),
		Vector3(0, 0.164, 0), Vector3(0, 0.286, -0.017), Vector3(0, 0.369, -0.042)],
		[Vector2(0.345, 0.177), Vector2(0.493, 0.298), Vector2(0.49, 0.312), Vector2(0.434, 0.275), Vector2(0.387, 0.221)], 20)
	_form(_torso, leather, [Vector3(0, 0.187, 0), Vector3(0, 0.21, 0), Vector3(0, 0.316, -0.018), Vector3(0, 0.329, -0.02)],
		[Vector2(0.474, 0.305), Vector2(0.505, 0.325), Vector2(0.466, 0.302), Vector2(0.434, 0.256)], 24)
	_box(_torso, leather, Vector3(0.194, 0.123, 0.058), Vector3(0, 0.251, 0.309))
	for s: float in [-1.0, 1.0]:
		_box(_torso, _tendon, Vector3(0.129, 0.016, 0.017), Vector3(0, 0.251 + s * 0.039, 0.341))
		_box(_torso, _tendon, Vector3(0.016, 0.089, 0.017), Vector3(s * 0.065, 0.251, 0.341))
		_box(_torso, cloth, Vector3(0.054, 0.166, 0.044), Vector3(s * 0.215, 0.256, 0.28), Vector3(0, s * 18, -s * 7))
	# The lumbar arch broadens into shoulder blades. Each ridge grows out
	# of the back so the spine remains continuous even in a full crouch.
	_form(_torso, skin, [Vector3(0, 0.238, -0.048), Vector3(0, 0.443, -0.085), Vector3(0, 0.65, -0.116),
		Vector3(0, 1.04, -0.2), Vector3(0, 1.78, -0.241), Vector3(0, 2.041, -0.226), Vector3(0, 2.23, -0.162)],
		[Vector2(0.38, 0.256), Vector2(0.325, 0.256), Vector2(0.26, 0.242), Vector2(0.289, 0.249),
			Vector2(0.426, 0.289), Vector2(0.485, 0.307), Vector2(0.221, 0.23)], 18)
	for k in 12:
		var t := k / 11.0
		var at := Vector3(0, 0.401 + t * 1.686, -0.304 - 0.224 * sin(t * 1.46))
		_form(_torso, skin, [at + Vector3(0, 0.087, 0.028), at, at + Vector3(0, -0.078, 0.029)],
			[Vector2(0.054, 0.041), Vector2(0.08, 0.069), Vector2(0.036, 0.037)])
	for sx: float in [-1.0, 1.0]:
		_form(_torso, skin, [Vector3(sx * 0.17, 2.21, -0.24), Vector3(sx * 0.29, 2.028, -0.353),
			Vector3(sx * 0.422, 1.75, -0.312), Vector3(sx * 0.397, 1.447, -0.283)],
			[Vector2(0.136, 0.086), Vector2(0.235, 0.172), Vector2(0.131, 0.149), Vector2(0.041, 0.061)], 14)
		_form(_torso, cloth, [Vector3(sx * 0.425, 1.5, -0.403), Vector3(sx * 0.494, 1.96, -0.463),
			Vector3(sx * 0.524, 2.254, -0.314), Vector3(sx * 0.561, 2.405, -0.064),
			Vector3(sx * 0.589, 2.346, 0.151), Vector3(sx * 0.575, 2.146, 0.214), Vector3(sx * 0.526, 1.971, 0.257)],
			[Vector2(0.01, 0.009), Vector2(0.122, 0.036), Vector2(0.159, 0.052), Vector2(0.172, 0.046),
				Vector2(0.142, 0.041), Vector2(0.101, 0.027), Vector2(0.041, 0.014)])
	# his ribs, every one showing, and his chest split open down the front: they
	# spread like a cage round what is in him now
	_cage = _node(_torso)
	_heart = _node(_torso)
	_heart.position = Vector3(0, 1.05, 0.543)
	_form(_heart, _glow, [Vector3(0, -0.193, 0), Vector3(0.025, -0.08, 0.035), Vector3(0, 0.042, 0.044),
		Vector3(-0.027, 0.155, 0.016), Vector3(-0.039, 0.197, 0)], [Vector2(0.022, 0.03), Vector2(0.105, 0.083),
		Vector2(0.137, 0.109), Vector2(0.096, 0.068), Vector2(0.021, 0.03)], 14)
	for s: float in [-1.0, 1.0]:
		_form(_heart, _fibre_mats[1], [Vector3(s * 0.162, 0.21, -0.076), Vector3(s * 0.124, 0.128, 0.082),
			Vector3(s * 0.094, 0.025, 0.125), Vector3(s * 0.07, -0.087, 0.091), Vector3(0, -0.212, -0.022)],
			[Vector2(0.054, 0.061), Vector2(0.042, 0.037), Vector2(0.028, 0.032), Vector2(0.023, 0.02), Vector2(0.052, 0.062)])
		_form(_torso, skin, [Vector3(s * 0.118, SPINE - 0.36, 0), Vector3(s * 0.35, SPINE - 0.054, 0),
			Vector3(s * 0.622, SPINE - 0.026, 0), Vector3(s * 0.801, SPINE - 0.11, -0.014)],
			[Vector2(0.23, 0.22), Vector2(0.21, 0.235), Vector2(0.207, 0.206), Vector2(0.126, 0.123)])
		_rod(_torso, cloth, Vector3(s * 0.31, 0.17, 0.219), Vector3(s * 0.34, 0.319, 0.222), 0.051, 0.041)
	for i in 7:
		var ry := 0.946 + i * 0.175
		var out := 0.454 + 0.203 * sin((i + 0.33) * 0.43)
		for sx: float in [-1.0, 1.0]:
			var sweep := 0.255 - i * 0.024 + 0.025 * sin(sx * 2 + i * 1.2)
			var spread := 0.161 + 0.083 * cos(i * 0.57 + sx * 0.13)
			var tip := Vector3(sx * spread, ry - sweep, 0.425 + sin(i * 0.528) * 0.132)
			var bend := Vector3(sx * (out - 0.102), ry - sweep * 0.762, 0.34)
			_form(_cage, skin, [Vector3(sx * 0.157, ry, -0.364), Vector3(sx * out * 0.61, ry + 0.038, -0.326),
				Vector3(sx * out * 0.899, ry + 0.007, -0.195), Vector3(sx * out, ry - 0.067, 0.018),
				Vector3(sx * (out - 0.024), ry - sweep * 0.61, 0.212), bend, bend.lerp(tip, 0.52) + Vector3(0, -0.032, 0.046),
				tip, tip + Vector3(-sx * 0.054, 0.036, 0.04), tip + Vector3(-sx * 0.068, 0.061, 0.051)],
				[Vector2(0.066, 0.076), Vector2(0.078, 0.082), Vector2(0.071, 0.092), Vector2(0.064, 0.084),
					Vector2(0.058, 0.076), Vector2(0.047, 0.069), Vector2(0.041, 0.057), Vector2(0.036, 0.05),
					Vector2(0.028, 0.037), Vector2(0.009, 0.014)], 12)
			if i > 0:
				_form(_cage, livid, [bend, bend + Vector3(-sx * 0.064, -0.106, 0.033),
					bend + Vector3(-sx * 0.081, -0.201, 0.043)],
					[Vector2(0.031, 0.041), Vector2(0.023, 0.015), Vector2(0.036, 0.027)], 8)
	_form(_torso, maw, [Vector3(0, 0.681, 0), Vector3(0, 1.02, -0.044), Vector3(0, 1.46, -0.012),
		Vector3(0, 1.96, -0.041), Vector3(0, 2.136, 0.017)], [Vector2(0.204, 0.147), Vector2(0.38, 0.253),
			Vector2(0.474, 0.334), Vector2(0.396, 0.34), Vector2(0.234, 0.209)], 16)
	# the parasite's knot where his heart was (CORE), glowing, and its cords
	# running out of him into the shoulders, the neck, the hips
	_fibres(_torso, Vector3(0.0, 0.62, 0.05), Vector3(0.0, 1.62, 0.154), 0.316, 10, 1.6, 0.59)
	_rod(_torso, _glow, Vector3(0.0, 0.96, 0.24), Vector3(0.0, 1.16, 0.28), 0.1, 0.08, 8)
	for sx in [-1.0, 1.0]:
		_fibres(_torso, Vector3(sx * 0.15, 1.45, 0.1), Vector3(sx * (SHOULDER_X - 0.05), SPINE - 0.05, 0.0), 0.13, 4, 0.9, 0.5)
		_fibres(_torso, Vector3(sx * 0.12, 0.7, 0.05), Vector3(sx * 0.35, 0.1, 0.0), 0.11, 3, 0.7, 0.5)
		_rod(_torso, _glow, Vector3(sx * 0.1, 1.2, 0.3), Vector3(sx * 0.4, 1.7, 0.2), 0.016)                # its veins
	# his collarbones and the round of each shoulder, over the stretched joint
	for sx in [-1.0, 1.0]:
		_rod(_torso, skin, Vector3(sx * 0.06, SPINE - 0.02, 0.12), Vector3(sx * SHOULDER_X, SPINE + 0.04, -0.02), 0.07, 0.06, 6)
		_rod(_torso, skin, Vector3(sx * (SHOULDER_X - 0.16), SPINE - 0.08, -0.04), Vector3(sx * (SHOULDER_X + 0.08), SPINE - 0.12, -0.02), 0.2, 0.17, 8)
	var inner := OmniLight3D.new()
	Build.props(inner, {
		light_color = Color(0.85, 1.0, 0.7), light_energy = 0.35, omni_range = 1.8,
		position = Vector3(0.0, 1.1, 0.65), shadow_enabled = false,
	})
	_torso.add_child(inner)
	# the neck, drawn out long: his own skin over it, split down one side where
	# the cords show
	var nt := Vector3(0.0, SPINE, 0.0) + NECK
	_form(_torso, skin, [Vector3(0, SPINE - 0.296, -0.14), Vector3(0, SPINE + 0.051, 0.031),
		Vector3(0, SPINE + 0.497, 0.441), Vector3(0, SPINE + 0.79, 0.946), nt],
		[Vector2(0.32, 0.321), Vector2(0.304, 0.271), Vector2(0.176, 0.194), Vector2(0.127, 0.148), Vector2(0.152, 0.171)], 14)
	for s: float in [-1.0, 1.0]:
		_form(_torso, livid, [Vector3(s * 0.315, SPINE - 0.08, 0.068), Vector3(s * 0.171, SPINE + 0.406, 0.401),
			Vector3(s * 0.11, SPINE + 0.718, 0.896), nt + Vector3(s * 0.105, 0, -0.043)],
			[Vector2(0.086, 0.12), Vector2(0.064, 0.084), Vector2(0.047, 0.052), Vector2(0.036, 0.051)], 8)
	_fibres(_torso, Vector3(0.1, SPINE + 0.1, 0.02), Vector3(0.0, SPINE, 0.0) + NECK * 0.7 + Vector3(0.12, 0.0, 0.0), 0.1, 3, 0.6, 0.6)

	# ---- his head: a man's, the face whole and calm (_face) ----
	_head = _node(_root)
	_head.scale = Vector3.ONE * 1.5        # (its headshot reach: is_head_point)
	_build_face(_head, skin)
	_box(_head, _glow, Vector3(0.07, 0.012, 0.01), Vector3(0.0, -0.084, 0.128))                       # behind his lips, faintly

	# ---- the arms: each bone along its own -Y, from shoulder to wrist ----
	for side in 2:
		var ua := _node(_root)
		var sx := 1.0 if side == 0 else -1.0
		_limb(ua, skin, UARM, [[-0.05, 0, 0.114, 0.12], [0.014, 0, 0.202, 0.217], [0.23, 0, 0.153, 0.163],
			[0.44, 0.037, 0.149, 0.181], [0.59, 0.04, 0.116, 0.133], [0.83, 0, 0.084, 0.101],
			[0.949, -0.026, 0.129, 0.136], [0.991, -0.029, 0.138, 0.147], [1.039, 0, 0.066, 0.074]])
		_limb(ua, cloth, UARM, [[-0.078, 0, 0.083, 0.105], [-0.042, 0, 0.218, 0.22], [0.021, 0, 0.261, 0.262],
			[0.097, 0, 0.241, 0.242], [0.117, 0, 0.216, 0.207], [0.142, 0, 0.228, 0.23],
			[0.154, 0, 0.197, 0.204], [0.181, 0, 0.207, 0.216], [0.22, 0, 0.184, 0.199]])
		_fray(ua, cloth, 0.495, 0.194, 0.295, sx)
		_form(ua, skin, [Vector3(-sx * 0.107, -0.61, -0.064), Vector3(-sx * 0.128, -1.067, -0.049),
			Vector3(-sx * 0.073, -1.685, -0.071), Vector3(-sx * 0.055, -2.314, -0.056),
			Vector3(-sx * 0.082, -2.591, -0.056)], [Vector2(0.061, 0.047), Vector2(0.082, 0.085),
				Vector2(0.054, 0.067), Vector2(0.029, 0.041), Vector2(0.048, 0.061)])
		_fibres(ua, Vector3(0.07, -0.7, 0.04), Vector3(0.06, -2.0, 0.05), 0.1, 3, 0.6, 0.6)             # split, the cords through it
		var fa := _node(_root)
		_limb(fa, skin, FARM, [[-0.03, 0, 0.066, 0.082], [0.041, 0, 0.125, 0.133], [0.16, -0.022, 0.147, 0.125],
			[0.34, 0, 0.089, 0.112], [0.766, 0, 0.059, 0.07], [0.946, 0, 0.057, 0.059], [1.023, 0, 0.086, 0.089]])
		_form(fa, skin, [Vector3(0, -0.023, -0.037), Vector3(0.078, -0.269, -0.042), Vector3(0.101, -0.542, -0.013),
			Vector3(0.068, -1.032, 0.047), Vector3(0.052, -2.087, 0.024), Vector3(0.061, -2.91, 0)],
			[Vector2(0.092, 0.102), Vector2(0.096, 0.116), Vector2(0.087, 0.094),
				Vector2(0.055, 0.076), Vector2(0.029, 0.034), Vector2(0.02, 0.047)])
		for edge: float in [-1.0, 1.0]:
			_form(fa, _tendon, [Vector3(0.045, -0.31, 0.068), Vector3(0.051, -1.061, 0.077),
				Vector3(0.042, -2.47, 0.043), Vector3(0.038, -2.941, edge * 0.049)],
				[Vector2(0.016, 0.021), Vector2(0.02, 0.024), Vector2(0.012, 0.016), Vector2(0.012, 0.014)], 8)
		_fibres(fa, Vector3(-0.05, -0.9, 0.02), Vector3(-0.04, -2.4, 0.0), 0.085, 3, 0.8, 0.6)
		# his hand, drawn out like the rest of him: long fingers, the nails on them
		var hd := _node(_root)
		_limb(hd, skin, 0.455, [[-0.082, 0, 0.068, 0.072], [0.122, 0, 0.081, 0.084], [0.33, 0.013, 0.085, 0.112],
			[0.71, 0, 0.068, 0.154], [0.93, 0, 0.06, 0.158], [1, 0, 0.042, 0.136]])
		# A shared knuckle pivot per palm lets the fingers fold as the wrist lifts.
		var fingers := _node(hd)
		fingers.position = Vector3.DOWN * 0.417
		_knuckles.append(fingers)
		for f in 4:
			var z := (f - 1.5) * 0.072
			var reach := 0.735 - 0.067 * absf(f - 1.73)
			var knuckle := Vector3(0, 0, z)
			var mid := Vector3(-0.011 * sx, -reach * 0.52, z * 1.31)
			var tip := Vector3(-sx * (0.113 - f * 0.012), -reach, z * 1.43)
			_form(hd, _tendon, [Vector3(0.047 * sx, -0.062, z * 0.33), Vector3(0.069 * sx, -0.18, z * 0.65),
				Vector3(0.054 * sx, -0.337, z), Vector3(0.035 * sx, -0.419, z)],
				[Vector2(0.01, 0.008), Vector2(0.012, 0.011), Vector2(0.014, 0.01), Vector2(0.01, 0.011)], 7)
			_form(fingers, livid, [knuckle + Vector3.UP * 0.04, knuckle, knuckle.lerp(mid, 0.45),
				mid + Vector3.UP * 0.051, mid, mid.lerp(tip, 0.51), mid.lerp(tip, 0.69), tip, tip + Vector3.DOWN * 0.017],
				[Vector2(0.033, 0.034), Vector2(0.052, 0.043), Vector2(0.037, 0.034), Vector2(0.038, 0.034),
					Vector2(0.045, 0.039), Vector2(0.029, 0.029), Vector2(0.035, 0.032), Vector2(0.026, 0.026), Vector2(0.012, 0.019)], 9)
			_form(fingers, nail, [tip + Vector3(0.045 * sx, 0.071, 0), tip + Vector3(0.026 * sx, 0.009, 0),
				tip + Vector3(0.014 * sx, -0.027, 0)], [Vector2(0.007, 0.013), Vector2(0.012, 0.021), Vector2(0.005, 0.017)], 7)
		_form(hd, skin, [Vector3(0, -0.113, 0.062), Vector3(-sx * 0.047, -0.218, 0.133),
			Vector3(-sx * 0.103, -0.336, 0.201), Vector3(-sx * 0.151, -0.511, 0.217), Vector3(-sx * 0.174, -0.562, 0.189)],
			[Vector2(0.046, 0.051), Vector2(0.067, 0.071), Vector2(0.051, 0.047), Vector2(0.039, 0.042), Vector2(0.021, 0.029)])
		_uarm.append(ua)
		_farm.append(fa)
		_hand.append(hd)

	# ---- the legs: thigh, shin, a long bare foot; a man's knees ----
	for side in 2:
		var sx := 1.0 if side == 0 else -1.0
		var th := _node(_root)
		_limb(th, skin, THIGH, [[0, 0, 0.206, 0.229], [0.354, 0.027, 0.187, 0.213], [0.603, 0.04, 0.18, 0.17],
			[0.827, 0, 0.126, 0.136], [0.95, 0, 0.159, 0.159], [1.029, 0, 0.129, 0.103]])
		_limb(th, cloth, THIGH, [[-0.104, 0, 0.185, 0.178], [0, 0, 0.251, 0.282], [0.129, 0.012, 0.263, 0.287],
			[0.218, 0.01, 0.232, 0.253], [0.267, 0, 0.239, 0.269], [0.33, 0.02, 0.23, 0.24],
			[0.411, 0, 0.22, 0.235], [0.457, 0, 0.235, 0.249], [0.507, 0, 0.215, 0.22]])
		_fray(th, cloth, 0.776, 0.217, 0.413, sx * 1.83)
		_box(th, cloth, Vector3(0.077, 0.336, 0.283), Vector3(sx * 0.211, -0.47, 0.003), Vector3(0, 0, -sx * 6))
		_box(th, cloth, Vector3(0.064, 0.129, 0.302), Vector3(sx * 0.247, -0.361, 0.003), Vector3(0, 0, -sx * 9))
		_box(th, leather, Vector3(0.03, 0.078, 0.066), Vector3(sx * 0.275, -0.411, 0.018))
		_fibres(th, Vector3(0.0, -THIGH * 0.6, 0.12), Vector3(0.0, -THIGH + 0.15, 0.1), 0.1, 3, 0.6, 0.6)
		var sh := _node(_root)
		_limb(sh, skin, SHIN, [[-0.058, 0, 0.064, 0.077], [0, 0, 0.151, 0.149], [0.099, 0, 0.136, 0.123],
			[0.263, -0.055, 0.152, 0.177], [0.514, -0.04, 0.123, 0.14], [0.828, 0, 0.075, 0.081], [1.02, 0, 0.097, 0.117]])
		_limb(sh, skin, SHIN, [[-0.075, 0.047, 0.051, 0.066], [-0.032, 0.088, 0.117, 0.104],
			[0.019, 0.116, 0.112, 0.071], [0.082, 0.113, 0.078, 0.055], [0.151, 0.078, 0.036, 0.031]])
		_form(sh, skin, [Vector3(sx * 0.075, -0.22, -0.06), Vector3(sx * 0.093, -0.426, -0.124),
			Vector3(sx * 0.084, -0.781, -0.104), Vector3(sx * 0.052, -1.146, -0.085),
			Vector3(sx * 0.026, -1.748, -0.084)], [Vector2(0.044, 0.055), Vector2(0.087, 0.088),
				Vector2(0.061, 0.066), Vector2(0.033, 0.046), Vector2(0.016, 0.023)])
		_fibres(sh, Vector3(0.0, -0.3, 0.08), Vector3(0.0, -1.2, 0.07), 0.08, 3, 0.6, 0.6)
		var ft := _node(_root)
		_form(ft, livid, [Vector3(0, -0.182, -0.201), Vector3(0, -0.169, -0.139), Vector3(0, -0.127, -0.02),
			Vector3(0, -0.151, 0.107), Vector3(0, -0.206, 0.291), Vector3(0, -0.241, 0.47), Vector3(0, -0.253, 0.553)],
			[Vector2(0.05, 0.068), Vector2(0.109, 0.139), Vector2(0.113, 0.177), Vector2(0.092, 0.129),
				Vector2(0.096, 0.079), Vector2(0.152, 0.076), Vector2(0.124, 0.052)], 14)
		for k in 5:
			var tx := (k - 2.0) * 0.057 * sx
			var reach := 0.707 - absf(k - 1.0) * 0.033
			_form(ft, livid, [Vector3(tx * 0.65, -0.223, 0.464), Vector3(tx, -0.249, 0.551),
				Vector3(tx, -0.27, reach - 0.031), Vector3(tx, -0.281, reach)],
				[Vector2(0.035, 0.042), Vector2(0.032, 0.049), Vector2(0.03, 0.04), Vector2(0.024, 0.023)], 8)
		_thigh.append(th)
		_shin.append(sh)
		_foot.append(ft)
	_bake()

# His face (_build_face): a man's head off the garrison's own builder (soldier.gd, bare,
# cropped hair), turned to face its way and made big, and left whole. Its
# eyes are dull, its mouth just open; nothing on it moves when the rest does.
const FACE_AT := Vector3(0.0, 1.66, -0.01)     # the middle of a soldier's head, in his body space
const FACE_SCALE := 2.0                       # (and the head node's 1.5 over that: a head near 0.7 m)
static var _face_mesh: ArrayMesh

func _build_face(parent: Node3D, skin: Material) -> void:
	if _face_mesh == null:
		var h = load("res://scripts/soldier.gd").new()
		h._head({"headgear": 6, "masked": false, "beard": false, "goggles": false, "ears": false, "cap": 0})
		var parts: Dictionary = h.finish()
		_face_mesh = ArrayMesh.new()
		for slot: String in parts:
			var arr: Array = parts[slot]
			arr[Mesh.ARRAY_BONES] = null           # (a plain mesh: it rides the head node, not a skeleton)
			arr[Mesh.ARRAY_WEIGHTS] = null
			_face_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			_face_mesh.surface_set_name(_face_mesh.get_surface_count() - 1, slot)
	var hair := _wet(Color(0.112, 0.105, 0.099) if not infested else Color(0.026, 0.025, 0.025), 0.94)
	_dye(hair, Bot._rig_textures()["leather"], 7.0, 0.75)
	var mats := {
		"skin": skin,
		"dark": _wet(Color(0.16, 0.12, 0.12), 0.85),     # the hollows of his eyes, his lips parted
		"strap": _wet(Color(0.125, 0.082, 0.072), 0.82),
		"web": skin,
		"eye": _glow if infested else Build.mat({albedo_texture = preload("res://scripts/line_kit.gd").eyes(), roughness = 0.24}),
		"hair": hair,
	}
	var mi := MeshInstance3D.new()
	mi.mesh = _face_mesh
	mi.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * FACE_SCALE), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -FACE_AT)
	for i in _face_mesh.get_surface_count():
		mi.set_surface_override_material(i, mats.get(_face_mesh.surface_get_name(i), skin))
	# A live Mangler can leave with the water or shock effect still active.
	# Release that pass before Godot frees the face's per-surface overrides.
	mi.tree_exiting.connect(mi.set_material_overlay.bind(null))
	parent.add_child(mi)

# ============================== THE CREATURE ==============================

func _physics_process(delta: float) -> void:
	_t += delta
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
		return
	if _dead:
		_dying(delta)
		return
	if _rise > 0.0:
		# up out of the ground, clawing, before it walks
		_rise = maxf(0.0, _rise - delta)
		var u := 1.0 - _rise / RISE
		_animate(delta)
		_root.position.y = -STAND_TOP * (1.0 - smoothstep(0.0, 1.0, u))
		_twitch = Vector3(_rng.randf_range(-0.1, 0.1), 0.0, _rng.randf_range(-0.1, 0.1)) * (1.0 - u)
		if _rng.randf() < delta * 8.0 * (1.0 - u):
			Fx.impact(get_tree().current_scene, global_position + Vector3(_rng.randf_range(-1.0, 1.0), 0.2, _rng.randf_range(-1.0, 1.0)), Vector3.UP, Color(0.06, 0.05, 0.05), 1.2)
		if _rise <= 0.0:
			_root.position.y = 0.0
		return
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = -1.0
	_burn(delta)
	if _dead:
		return
	_hit_flash = maxf(0.0, _hit_flash - delta)
	if _shock_t > 0.0:
		_shock_t -= delta
		if _shock_t <= 0.0:
			_shock_t = 0.0
			Bot.shock_overlay(_root, false, [], _film)
	_cd -= delta
	_st += delta
	_headroom(delta)
	var to := _player.global_position - global_position
	to.y = 0.0
	var dist := to.length()
	var want := Vector3.ZERO
	if Main.enemies_held():
		_state = "hunt"
	else:
		_sight(delta)
		match _state:
			"hunt":
				want = _route(to.normalized() if dist > 0.1 else Vector3.ZERO, delta) * SPEED * (1.0 - 0.45 * _stoop)
				if _side_t > 0.0:
					_side_t -= delta
					want = _side_dir * SPEED
				_face(want if want.length() > 0.1 else to, TURN, delta)
				if _cd <= 0.0 and _los:
					var ahead := _facing().angle_to(to.normalized()) if dist > 0.1 else 0.0
					if dist < SWEEP_REACH - 0.3 and ahead < 0.9:
						_go("wind_sweep")
						_side = 0 if _facing().cross(to).y < 0.0 else 1
						Sfx.play_3d(self, global_position + Vector3(0.0, 4.0, 0.0), "mangler_screech", 2.0, _rng.randf_range(0.9, 1.05))
					elif dist > SLAM_MIN and dist < SLAM_MAX and ahead < 0.7:
						_go("wind_slam")
						_mark_slam(_player.global_position)
						Sfx.play_3d(self, global_position + Vector3(0.0, 4.0, 0.0), "mangler_screech", 4.0, _rng.randf_range(0.7, 0.8))
			"wind_sweep":
				_face(to, 3.5, delta)
				if _st >= SWEEP_WIND:
					_go("sweep")
					Sfx.play_3d(self, global_position + Vector3(0.0, 2.0, 0.0), "wyn_whoosh", 4.0, 0.6)
			"sweep":
				if not _did and _st >= SWEEP_TIME * 0.45:
					_did = true
					_sweep_hit()
				if _st >= SWEEP_TIME:
					_go("recover")
			"wind_slam":
				_face(_slam_at - global_position, 2.5, delta)
				var step := _slam_at - global_position
				step.y = 0.0
				if step.length() > SLAM_MIN - 0.5:
					want = step.normalized() * SPEED * 0.6   # lurching toward the mark
			"slam":
				if not _did and _st >= SLAM_TIME * 0.6:
					_did = true
					_slam_hit()
				if _st >= SLAM_TIME:
					_go("recover")
			"recover":
				if _st >= RECOVER * (DROWNED_CD if drowned else 1.0):
					_go("hunt")
					_cd = ATTACK_CD * (DROWNED_CD if drowned else 1.0)
		if _state == "wind_slam" and _st >= SLAM_WIND:
			_go("slam")
	if _shock_t > 0.0:
		want *= SHOCK_PACE             # (SHELLSHOCK: and its gait with it, _spd)
	velocity.x = want.x
	velocity.z = want.z
	if not _step_over(Vector3(want.x, 0.0, want.z) * delta):
		move_and_slide()
	_spd = Vector2(velocity.x, velocity.z).length()
	_unstick(delta, SPEED, SWEEP_REACH, _state != "hunt" or _shock_t > 0.0)   # (shellshocked, it is meant to be slow)
	_groan_t -= delta
	if _groan_t <= 0.0:
		_groan_t = _rng.randf_range(4.5, 9.0)
		Sfx.play_3d(self, global_position + Vector3(0.0, 4.5, 0.0), "mangler_groan", 3.0, _rng.randf_range(0.85, 1.1))
	_animate(delta)

func _go(s: String) -> void:
	_state = s
	_st = 0.0
	_did = false

func _facing() -> Vector3:
	return Vector3(sin(rotation.y), 0.0, cos(rotation.y))

func _face(dir: Vector3, rate: float, delta: float) -> void:
	if Vector2(dir.x, dir.z).length() < 0.05:
		return
	var want := atan2(dir.x, dir.z)
	rotation.y += clampf(angle_difference(rotation.y, want), -rate * delta, rate * delta)

# Can it see you (from its head, to your chest), and is the way between you
# clear at its knees (it walks straight at you, not round)?
func _sight(delta: float) -> void:
	_sight_t -= delta
	if _sight_t > 0.0:
		return
	_sight_t = 0.2
	var ex: Array[RID] = [get_rid(), _hitbox.get_rid()]
	if _player is CollisionObject3D:
		ex.append((_player as CollisionObject3D).get_rid())
	var space := get_world_3d().direct_space_state
	var eye := global_position + Vector3(0.0, lerpf(4.6, 2.2, _stoop), 0.0)
	var q := PhysicsRayQueryParameters3D.create(eye, _player.global_position + Vector3(0.0, 1.2, 0.0))
	q.exclude = ex
	_los = space.intersect_ray(q).is_empty()
	var k := PhysicsRayQueryParameters3D.create(global_position + Vector3(0.0, 0.8, 0.0), _player.global_position + Vector3(0.0, 0.8, 0.0))
	k.exclude = ex
	_lane = _los and space.intersect_ray(k).is_empty()

# How much room over it (here and a step ahead): fold down to fit.
func _headroom(delta: float) -> void:
	_ceil_t -= delta
	if _ceil_t <= 0.0:
		_ceil_t = 0.15
		var space := get_world_3d().direct_space_state
		var room := STAND_TOP + 0.3
		var fwd := _facing()
		for at in [global_position, global_position + fwd * 1.6, global_position + fwd * 3.0]:
			var q := PhysicsRayQueryParameters3D.create(at + Vector3(0.0, 0.6, 0.0), at + Vector3(0.0, STAND_TOP + 0.4, 0.0))
			q.exclude = [get_rid(), _hitbox.get_rid()]
			var h := space.intersect_ray(q)
			if not h.is_empty():
				room = minf(room, (h.position as Vector3).y - global_position.y)
		_ceil_want = clampf((STAND_TOP + 0.25 - room) / (STAND_TOP - FOLD_TOP), 0.0, 1.0)
	_stoop = move_toward(_stoop, _ceil_want, delta * (1.6 if _ceil_want > _stoop else 0.6))

# ---- the blows ----
func _sweep_hit() -> void:
	var to := _player.global_position - global_position
	var dy := to.y
	to.y = 0.0
	if to.length() > SWEEP_REACH + 0.4 or dy < -2.0 or dy > SWEEP_HIGH:
		return
	if to.length() > 0.5 and _facing().angle_to(to.normalized()) > SWEEP_ARC:
		return
	_strike_player(SWEEP_DMG, to)

func _slam_hit() -> void:
	if _slam_mark != null and is_instance_valid(_slam_mark):
		_slam_mark.queue_free()
	_slam_mark = null
	var scene := get_tree().current_scene
	Fx.impact(scene, _slam_at + Vector3(0.0, 0.1, 0.0), Vector3.UP, Color(0.45, 0.4, 0.35), 3.6)
	Fx.impact(scene, _slam_at + Vector3(0.0, 0.2, 0.0), Vector3.UP, Color(0.6, 0.12, 0.1), 2.2)
	_shockwave(_slam_at + Vector3(0.0, 0.12, 0.0))
	Sfx.play_3d(self, _slam_at, "wyn_slam", 5.0, 0.75)
	var d := _player.global_position - _slam_at
	if Vector2(d.x, d.z).length() < SLAM_RADIUS and d.y > -2.0 and d.y < SLAM_HIGH:
		d.y = 0.0
		_strike_player(SLAM_DMG, d if d.length() > 0.1 else _facing())
	if _player.has_method("add_shake"):
		_player.call("add_shake", clampf(1.0 - _player.global_position.distance_to(_slam_at) / 25.0, 0.0, 1.0) * 0.3)

# The blow going out through the ground: a ring thrown out to the edge of the
# mark, so you see how far it reached.
func _shockwave(at: Vector3) -> void:
	var mat := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_color = Color(0.85, 1.0, 0.55, 0.85),
	})
	var tm := TorusMesh.new()
	Build.props(tm, {inner_radius = 0.86, outer_radius = 1.0, rings = 48, ring_segments = 6, material = mat})
	var m := MeshInstance3D.new()
	m.mesh = tm
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(m)
	m.global_position = at
	m.scale = Vector3(0.5, 0.4, 0.5)
	var tw := m.create_tween().set_parallel(true)
	tw.tween_property(m, "scale", Vector3(SLAM_RADIUS, 0.8, SLAM_RADIUS), 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.45)
	tw.chain().tween_callback(m.queue_free)

func _strike_player(dmg: float, away: Vector3) -> void:
	if not _player.has_method("take_damage"):
		return
	_player.call("take_damage", dmg, global_position + Vector3(0.0, 2.0, 0.0), self)
	if _player.has_method("launch"):
		var push := away.normalized() * THROW
		_player.call("launch", Vector3(push.x, THROW * 0.55, push.z))
	Sfx.play_3d(self, _player.global_position, "flesh", 2.0, 0.7)

func _mark_slam(at: Vector3) -> void:
	_slam_at = at
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0.0, 2.0, 0.0), at + Vector3(0.0, -6.0, 0.0))
	q.exclude = [get_rid(), _hitbox.get_rid()]
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if not h.is_empty():
		_slam_at = h.position
	var mm := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_color = Color(0.72, 1.0, 0.3, 0.25),
	})
	var cm := CylinderMesh.new()
	Build.props(cm, {
		top_radius = SLAM_RADIUS, bottom_radius = SLAM_RADIUS, height = 0.05, radial_segments = 28,
		material = mm,
	})
	_slam_mark = MeshInstance3D.new()
	_slam_mark.mesh = cm
	_slam_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(_slam_mark)
	_slam_mark.global_position = _slam_at + Vector3(0.0, 0.08, 0.0)
	_slam_mark.create_tween().tween_property(mm, "albedo_color:a", 0.55, SLAM_WIND)

# ---- the pose ----
func _animate(delta: float) -> void:
	var k := _stoop
	var moving := _spd > 0.2
	_gait += delta * (_spd / (STRIDE * 2.0)) * PI        # (a step a stride across: the planted foot keeps pace with the ground)
	# twitches: the parasite jerks the body round at odd moments
	_twitch_t -= delta
	if _twitch_t <= 0.0:
		_twitch_t = _rng.randf_range(0.6, 2.4)
		_twitch = Vector3(_rng.randf_range(-0.25, 0.25), _rng.randf_range(-0.35, 0.35), _rng.randf_range(-0.2, 0.2))
	_twitch = _twitch.lerp(Vector3.ZERO, 1.0 - exp(-6.0 * delta))
	var bob := absf(sin(_gait)) * 0.12 * (1.0 if moving else 0.0)
	var hip := Vector3(sin(_gait) * 0.12 * (1.0 if moving else 0.0), lerpf(HIP_H, 1.55, k) - bob, -0.2)
	var lean := deg_to_rad(lerpf(LEAN, 68.0, k))
	var rear := 0.0
	var turn := 0.0
	match _state:
		"wind_sweep":
			rear = -0.15 * clampf(_st / SWEEP_WIND, 0.0, 1.0)
			turn = (0.5 if _side == 0 else -0.5) * clampf(_st / SWEEP_WIND, 0.0, 1.0)
		"sweep":
			turn = lerpf(0.5, -0.6, clampf(_st / SWEEP_TIME, 0.0, 1.0)) * (1.0 if _side == 0 else -1.0)
		"wind_slam":
			rear = -0.45 * clampf(_st / SLAM_WIND, 0.0, 1.0)
		"slam":
			rear = lerpf(-0.45, 0.35, clampf(_st / SLAM_TIME, 0.0, 1.0))
	_torso.position = hip
	_torso.rotation = Vector3(lean + rear + _twitch.x * 0.3, turn + _twitch.y * 0.4, sin(_gait) * 0.06 + _twitch.z * 0.3)
	# the head, on its neck, turning to you with a jerk
	var neck_top := _torso.transform * (Vector3(0.0, SPINE, 0.0) + NECK)
	_head.position = neck_top
	var look := (to_local(_player.global_position + Vector3(0.0, 1.4, 0.0)) - neck_top) if _player != null else Vector3(0.0, 0.0, 1.0)
	var hy := clampf(atan2(look.x, look.z), -1.2, 1.2)
	var hp := clampf(atan2(-look.y, Vector2(look.x, look.z).length()), -0.3, 0.75)
	var open := 0.0
	if _state == "wind_sweep" or _state == "wind_slam":
		open = 1.0
	elif _state == "sweep" or _state == "slam":
		open = 0.6
	_head.rotation = Vector3(hp * 0.6 + _twitch.x, hy * 0.8 + _twitch.y, _twitch.z * 1.5)
	var beat := pow(maxf(0.0, sin(_t * 4.6)), 7.0) + 0.45 * pow(maxf(0.0, sin(_t * 4.6 - 1.16)), 9.0)
	_heart.scale = Vector3.ONE * (1.0 + beat * 0.16 + open * 0.12)
	var inhale := 0.027 * sin(_t * 1.96) + open * 0.053
	_cage.scale = Vector3(1.0 + inhale, 1.0, 1.0 + 1.4 * inhale)
	# the arms: hanging at its sides, too long, the fingers trailing on the ground
	# beside its feet as it walks; or in the blow
	for side in 2:
		var sx := 1.0 if side == 0 else -1.0
		var sh := _torso.transform * Vector3(sx * SHOULDER_X, SPINE - 0.05, 0.0)
		var swing := sin(_gait + (0.0 if side == 0 else PI)) * 0.6 * (1.0 if moving else 0.0)
		var rest := Vector3(sx * 1.55, 0.45, -0.2 + swing * 0.7)   # (out in front on its knuckles, a gorilla's, until 2026-11-06)
		var tgt := rest
		match _state:
			"wind_sweep":
				if side == _side:
					tgt = Vector3(sx * 3.4, 2.4, -1.2)
			"sweep":
				if side == _side:
					var u := clampf(_st / SWEEP_TIME, 0.0, 1.0)
					var ang := lerpf(1.5, -1.3, u) * sx
					tgt = Vector3(sin(ang) * 4.6, 1.3, cos(ang) * 4.6)
			"wind_slam":
				var u := clampf(_st / SLAM_WIND, 0.0, 1.0)
				tgt = rest.lerp(Vector3(sx * 0.9, 8.0, 0.4), smoothstep(0.0, 1.0, u))
			"slam":
				var u := clampf(_st / SLAM_TIME, 0.0, 1.0)
				var hit := to_local(_slam_at) + Vector3(sx * 0.6, 0.15, 0.0)
				tgt = Vector3(sx * 0.9, 8.0, 0.4).lerp(hit, smoothstep(0.0, 1.0, u * 1.4))
		_hand_at[side] = _hand_at[side].lerp(tgt, 1.0 - exp(-(14.0 if _state == "sweep" or _state == "slam" else 4.0) * delta))
		var r: Array = Bot._two_bone(sh, _hand_at[side], UARM, FARM, Vector3(sx * 0.55, -0.2, -1.0), false)   # elbows back and out, a man's
		_uarm[side].transform = Transform3D(r[0] as Basis, sh)
		_farm[side].transform = Transform3D(r[1] as Basis, r[2] as Vector3)
		var wrist := (r[2] as Vector3) + (r[1] as Basis) * Vector3(0.0, -FARM, 0.0)
		var drag := 0.14 * swing + 0.064 * sin(_t * 1.81 + sx) * (1.0 - open)
		var palm := (r[1] as Basis).rotated((r[1] as Basis).x, -0.35 + drag)
		# Lay the long fingers back along the floor as the wrist comes down.
		# Leave the reach and sweep targets untouched.
		if wrist.y < 1.22:
			var dip := clampf((wrist.y - 0.064) / 1.14, 0.0, 1.0)
			var trail := Basis(Vector3.UP, -sx * 0.25) * Basis(Vector3.RIGHT, acos(dip))
			palm = palm.slerp(trail, 1.0 - smoothstep(0.76, 1.22, wrist.y))
		_hand[side].transform = Transform3D(palm, wrist)
		var tension := 0.109 + 0.069 * sin(_t * 2.16 + sx) + 0.043 * swing
		var grip := 0.61 if _state == "wind_slam" else (0.34 if _state == "wind_sweep" and side == _side else tension)
		var fingers := _knuckles[side]
		fingers.rotation.z = lerpf(fingers.rotation.z, -sx * grip, 1.0 - exp(-9.0 * delta))
	# the legs: long strides on a man's knees, feet planted
	var stride := STRIDE * (1.0 if moving else 0.0)
	for side in 2:
		var sx := 1.0 if side == 0 else -1.0
		var ph := _gait + (0.0 if side == 0 else PI)
		var ft := Vector3(sx * 0.48, ANKLE_H, sin(ph) * stride) + Vector3(0.0, maxf(0.0, cos(ph)) * 0.35 * (1.0 if moving else 0.0), 0.0)
		if _state == "slam" or _state == "wind_slam":
			ft.z += 0.4 if side == 0 else -0.4
		_foot_at[side] = ft
		var hp3 := hip + Vector3(sx * 0.32, 0.0, 0.0)
		var r: Array = Bot._two_bone(hp3, ft, THIGH, SHIN, Vector3(0.0, 0.0, 1.0), true)
		_thigh[side].transform = Transform3D(r[0] as Basis, hp3)
		_shin[side].transform = Transform3D(r[1] as Basis, r[2] as Vector3)
		var roll := -0.33 * sin(ph) * maxf(0.0, cos(ph)) if moving else 0.0
		_foot[side].transform = Transform3D(Basis(Vector3.UP, sx * 0.082) * Basis(Vector3.RIGHT, roll), ft)
		if moving and absf(sin(ph)) < 0.08 and cos(ph) < 0.0 and fmod(_t, 0.25) < delta * 1.5:
			Sfx.play_3d(self, to_global(ft), "mangler_step", -2.0, _rng.randf_range(0.85, 1.0))
	_glow.emission_energy_multiplier = 2.0 + 1.2 * absf(sin(_t * 2.3)) + (2.0 if open > 0.5 else 0.0)
	# the collision follows the body
	(_legs_shape.shape as CapsuleShape3D).height = clampf(hip.y + 0.4, 1.4, 3.3)
	_legs_shape.position.y = (_legs_shape.shape as CapsuleShape3D).height * 0.5
	var mid := _torso.transform * Vector3(0.0, SPINE * 0.5, 0.15)
	_torso_shape.transform = Transform3D(_torso.transform.basis.orthonormalized(), mid)
	_head_shape.transform = Transform3D(Basis.IDENTITY, _head.position + Vector3(0.0, 0.1, 0.0))

# ============================ DAMAGE AND DEATH ============================

func stat_name() -> String:           # (RUN HISTORY)
	return "DROWNED MANGLER" if drowned else "MANGLER"

func is_head_point(point: Vector3) -> bool:
	if _dead or point == Vector3.ZERO:
		return false
	return _head.to_local(point).length() < 0.8           # (in its own scaled space: about 1.2 m)

func _in_core(point: Vector3) -> bool:
	return point != Vector3.ZERO and _torso.to_local(point).distance_to(Vector3(0.0, 1.05, 0.2)) < 0.85

# SHELLSHOCK (C4's second mod, 2026-12-08; bot.gd shellshock: asked for, the
# Manglers too, then "dont have manglers accuracy in slamming affected; theyre
# melee guys. just make em slow"): for `secs` it walks at SHOCK_PACE of its
# pace, its blows as they were; the static over it.
func shellshock(secs: float) -> void:
	if _dead:
		return
	_shock_t = maxf(_shock_t, secs)
	Bot.shock_overlay(_root, true)

func take_damage(amount: float, point: Vector3) -> void:
	if _dead or (_rise > RISE * 0.5 and amount < 99999.0):   # (what takes everything takes it rising too: the void, and the queen as she dies; let off, it was gone but never counted, and the wave could not end)
		return
	if Main._src != "":
		_last_src = Main._src           # (what of yours struck it, for player.gd on_kill)
	var head := is_head_point(point)
	if head:
		amount *= HEADSHOT * Main.head_mult()
		get_tree().call_group("game", "note_headshot")
	elif _in_core(point):
		amount *= CORE                     # the man in it: what it is built round
	amount *= Main.mark_mult(self)   # SUNDER: struck by the anti-tank rifle in the last 30 s (main.gd)
	amount = Main.execute(amount, _hp, _hp_max, false, head)
	Main.dealt(amount, _hp)
	_hp -= amount
	_hit_flash = 0.1
	if point != Vector3.ZERO and randf() < 0.35:
		var ex: Array[RID] = [get_rid()]
		Fx.blood(get_tree().current_scene, point, (point - _player.global_position).normalized() if _player != null else Vector3.UP, 0.8, ex, false)
	if _hp <= 0.0:
		_die()

# DRAGON'S BREATH: it burns like anything else
func ignite(t: float) -> void:
	if _dead:
		return
	_burn_t = maxf(_burn_t, t)

func _burn(delta: float) -> void:
	if _burn_t <= 0.0:
		return
	_burn_t -= delta
	_burn_tick -= delta
	if _burn_tick <= 0.0:
		_burn_tick = 0.5
		Main.dealt(5.0 * Main.mark_mult(self), _hp, "burning")
		_hp -= 5.0 * Main.mark_mult(self)   # (and SUNDER's mark)
		if _hp <= 0.0:
			_die()

func _die() -> void:
	if _dead:
		return
	_dead = true
	if _shock_t > 0.0:
		_shock_t = 0.0
		Bot.shock_overlay(_root, false)
	if drowned:
		Drowned.lay(_root, null)
		for h: float in [1.2, 3.4]:
			Drowned.let_go(get_tree().current_scene, global_position + Vector3(0.0, h, 0.0), 1.8)
		Sfx.play_3d(self, global_position + Vector3(0.0, 3.0, 0.0), "drown_drop", 4.0, 0.7)
		if not (_last_src in ["host", "garrison", "storm", "infected"]):
			get_tree().call_group("remembrance", "on_drowned")        # (what fills REMEMBRANCE: yours only, as bot.gd's)
	_die_t = 0.0
	if _slam_mark != null and is_instance_valid(_slam_mark):
		_slam_mark.queue_free()
	for cs: CollisionShape3D in [_legs_shape, _torso_shape, _head_shape]:
		cs.set_deferred("disabled", true)
	get_tree().call_group("game", "on_bot_killed")
	get_tree().call_group("game", "flash_hitmarker", true)
	Main.killed(self, _last_src)       # (RUN HISTORY)
	get_tree().call_group("player", "on_kill", _last_src)    # SKYHOOK III, LAST RESORT, RAVAGING STRIKES III, ONE DAY ARMY
	Sfx.play_3d(self, global_position + Vector3(0.0, 4.0, 0.0), "mangler_death", 6.0, 1.0)
	# WILDFIRE: burning, it passes the fire on like a man would
	if _burn_t > 0.0 and Main._upgrades.get("wu_shotgun_wildfire", false):
		for b in get_tree().get_nodes_in_group("bots"):
			if b != self and b is Node3D and is_instance_valid(b) and b.has_method("ignite") and not bool(b.get("_dead")):
				if global_position.distance_to((b as Node3D).global_position) < Bot.WILDFIRE_REACH:
					b.ignite(Bot.WILDFIRE_BURN)
	# DEAD MAN'S FUSE III: it goes up, and takes everything round it with it
	if Main.tier("fuse") >= 3:
		_nuke()
	# its leavings: ammunition, and often a medkit
	var scene := get_tree().current_scene
	for i in AMMO_DROPS:
		var pk := Pickup.new()
		scene.add_child(pk)
		pk.global_position = global_position + Vector3(_rng.randf_range(-1.5, 1.5), 0.1, _rng.randf_range(-1.5, 1.5))
	if randf() < KIT_CHANCE:
		var hk := Healthkit.new()
		scene.add_child(hk)
		hk.global_position = global_position + Vector3(0.6, 0.1, 0.6)

# DEAD MAN'S FUSE III: what is in it goes up as it dies. Everything of the
# garrison within NUKE_REACH takes enough to level it (a brute, a warden's
# plate and all, near the heart; still most of a rifleman at the edge); walls
# round it come down. You are not hurt by it, as by no fuse.
const NUKE_REACH := 16.0
const NUKE_DMG := Vector2(2400.0, 500.0)    # at the heart, at the edge
func _nuke() -> void:
	var pos := _torso.global_transform * Vector3(0.0, 1.1, 0.3)
	var outer := Main._blast_depth
	var outer_at := Main._blast_at
	Main._blast_at = pos              # (the dead are thrown away from it)
	Main._blast_depth = 1
	for b in get_tree().get_nodes_in_group("bots"):
		if b != self and b is Node3D and is_instance_valid(b) and b.has_method("take_damage") and not bool(b.get("_dead")):
			var d: float = pos.distance_to((b as Node3D).global_position)
			if d < NUKE_REACH:
				b.take_damage(lerpf(NUKE_DMG.x, NUKE_DMG.y, d / NUKE_REACH), (b as Node3D).global_position)
	for s in get_tree().get_nodes_in_group("shield"):
		if s is Node3D and is_instance_valid(s) and s.has_method("take_damage") and pos.distance_to((s as Node3D).global_position) < NUKE_REACH:
			s.take_damage(NUKE_DMG.x, (s as Node3D).global_position)
	Main._blast_depth = outer
	Main._blast_at = outer_at
	var scene := get_tree().current_scene
	Fx.explosion(scene, pos, 4.2, Color(1.0, 0.5, 0.15), Vector3.ZERO, NUKE_REACH, NUKE_DMG.y / NUKE_DMG.x)
	Fx.explosion(scene, pos + Vector3(0.0, 2.5, 0.0), 2.6, Color(1.0, 0.85, 0.5))
	Sfx.play_3d(self, pos, "explosion", 9.0, 0.55)
	Sfx.play_3d(self, pos, "wyn_quake", 6.0, 0.7)
	if _player != null and _player.has_method("add_shake"):
		_player.call("add_shake", clampf(1.0 - pos.distance_to(_player.global_position) / 60.0, 0.15, 1.0) * 0.45)

# It folds: the legs give, it pitches onto its face, the arms go loose, it
# lies a while and then the ground has it.
func _dying(delta: float) -> void:
	_die_t += delta
	var u := clampf(_die_t / 1.6, 0.0, 1.0)
	_root.rotation.x = smoothstep(0.0, 1.0, u) * 1.35
	_root.position.y = -0.4 * smoothstep(0.0, 1.0, u)
	_stoop = minf(1.0, _stoop + delta * 1.2)
	_state = "dead"
	_spd = 0.0
	_animate_limp(delta)
	if _die_t > 9.0:
		_root.position.y -= delta * 0.8
	if _die_t > 12.0:
		queue_free()

func _animate_limp(delta: float) -> void:
	for side in 2:
		_hand_at[side] = _hand_at[side].lerp(Vector3((1.0 if side == 0 else -1.0) * 2.2, 0.0, 2.5), 1.0 - exp(-3.0 * delta))
	_animate(delta)
