extends CharacterBody3D
# BOSS: THE BEHEMOTH — a flying fortress. A riveted armoured hull nearly forty
# metres long, held up by four ducted lift fans on stub wings, a command tower
# with a lit bridge and a turning radar over its back, ball turrets and a bomb
# bay under its keel, two artillery pieces on its forward deck, and slung under
# its prow on a swivel mount the thing that makes it a monster and not a
# machine: a great iron head, heavy-browed, slit-eyed, its jaw a furnace.
#
# It comes in over the map while the pod is still letting you out and wheels
# over the fight, always drifting to stay over you. It has three lives, the
# first two a fifth lighter than the last (LIFE_HP), and each is worse than the
# one before:
#   I    THE BEHEMOTH  the four ball turrets hose you in bursts (each can be shot
#        out), the deck guns rain telegraphed artillery round you, and the hangar
#        under its tail lets out hunter-killer drones.
#   II   BROADSIDE     the flank armour blows away and an engine burns. Lower and
#        faster; missile salvos from the wing racks alternate with the shells,
#        and now and then it breaks off its circle for a bombing run straight
#        over where you stand, the bay open, a line of bombs walked across you.
#   III  LAST STAND    an engine tears off and falls, the hull burns end to end.
#        Lower still and listing; burning wreckage rains off it, and the head
#        opens its jaw and sweeps a beam across the ground through you.
# Between lives it is untouchable for a few seconds while it burns, refills,
# and comes on again. When the last life is gone it dies in pieces: the fires
# chain along the hull, it noses over, falls out of the sky and hits the ground
# in one great blast at the edge of the fight.
#
# Shots land anywhere on it; the head takes headshots, and a round into a ball
# turret also wears that turret down (it counts against the stage either way).
# EXECUTIONER works on each life against that life's bar, so at III a headshot
# under 25% destroys the bar it is on.

const Sfx = preload("res://scripts/sfx.gd")
const Projectile = preload("res://scripts/projectile.gd")
const Main = preload("res://scripts/main.gd")
const Cutscene = preload("res://scripts/cutscene.gd")
const Fx = preload("res://scripts/fx.gd")
const Tex = preload("res://scripts/tex.gd")
const FortKit = preload("res://scripts/fortkit.gd")
const Build = preload("res://scripts/build.gd")

# ---- the fight ----
const STAGE_HP := 18000.0       # (its last life; tripled 2026-11-03 from 6000: it died far too fast)
const LIFE_HP := [14400.0, 14400.0, 18000.0]   # each life's bar: the first two 20% under the last (2026-11-13)
const MAX_HP := STAGE_HP
const HEADSHOT := 1.5
const NAMES := ["THE BEHEMOTH", "THE BEHEMOTH  ·  BROADSIDE", "THE BEHEMOTH  ·  LAST STAND"]
const TRANSITION := 4.2            # untouchable between lives
const THEME := 14                  # its own score, IRON SKY (music.gd)
const THEME_HOT := 15              # ...burning, at its last stand
# flight, by stage
const ALT_UP := [13.0, 9.0, 5.5]   # over the map's boss anchor
const ORBIT_R := [30.0, 26.0, 22.0]
const ORBIT_W := [0.085, 0.1, 0.12]        # rad/s round the circle
const CRUISE := 13.0               # top speed chasing its place on the circle
const RUN_SPEED := 12.0            # a bombing run
const LIST := [0.0, 4.0, 8.0]      # degrees of roll toward its wounds
const DRIFT := 1.6                 # m/s its circle's centre follows you
const LEASH := 45.0                # ...never further than this from the anchor
# weapons, by stage
const TURRET_HP := 450.0
const TURRET_CD := [4.2, 2.8, 2.3]
const TURRET_BURST := [3, 4, 5]
const TURRET_DMG := [7.0, 8.5, 10.0]
const TURRET_SPEED := 48.0
const VOLLEY_CD := [6.0, 5.6, 4.4]         # shells, or (from II) missiles, in turn
const SHELLS := [4, 5, 6]
const SHELL_SCALE := [1.0, 1.1, 1.3]
const SHELL_WARN := 1.25
const MISSILES := [0, 6, 8]
const MISSILE_SCALE := 0.75
const MISSILE_REACH := 3.8
const MISSILE_TIME := 1.9
const RUN_CD := [0.0, 17.0, 14.0]
const BOMB_GAP := 0.3
const BOMB_FALL := 1.35
const BOMB_REACH := 4.4
const DRONE_CD := [14.0, 12.5, 11.0]
const DRONE_WAVE := [3, 4, 4]
const DRONE_CAP := 8
# Minelayers (bot.gd is_minelayer, 2026-12-09, asked for: "added to the behemoth
# fight, but as their own spawns in addition to the existing spawns so that it
# doesnt diminish the drone spam"): out of the hangar on their own clock, to
# their own cap, and not counted against the hunters' DRONE_CAP.
const MINELAYER_FIRST := 18.0
const MINELAYER_CD := [36.0, 30.0, 26.0]
const MINELAYER_WAVE := [1, 2, 2]
const MINELAYER_CAP := 3
const BEAM_CD := 9.5
const BEAM_CHARGE := 1.5
const BEAM_FIRE := 4.0             # how long it burns, running after you all the while
const BEAM_HIT := 5.35             # each tenth of a second in it (4.55 past player.gd's BASE_GUARD)...
const BEAM_HITS := 33              # ...and the most one beam lands: 150 in all, stood in it throughout (2026-12-22, asked for; 75 a second, about 210, before)
const BEAM_HALF := 1.7             # how near the burning point you can stand
# The beam is a hunter: it lights a little way to one side of you (held there,
# riding beside you, while it charges), then runs straight at wherever you are
# now, gathering speed to a little short of your sprint. Walk and it has you;
# keep sprinting and it stays a step behind; stop, or turn back on it, and it
# burns you.
const BEAM_START := 4.0            # how far off you it lights
const BEAM_CHASE0 := 9.0           # m/s as it lights...
const BEAM_ACCEL := 10.0           # ...gathering this a second...
const BEAM_CHASE := 14.5           # ...to this: past your walk (9.1), short of your sprint (16.4)
const WAKE_N := 16                 # the patches of its wake, cooling behind it
const WAKE_LIFE := 0.9
const WAKE_GAP := 1.0              # how far it runs before it leaves another
const DEBRIS_CD := 2.4
# where it burns, in its own space (II lights the first three, III all of them)
const FIRE_SPOTS := [Vector3(-4.0, 2.5, 5.0), Vector3(3.6, 1.0, -3.0), Vector3(0.0, 2.7, -11.5),
	Vector3(-3.2, -2.8, 2.0), Vector3(4.7, 0.4, 10.5), Vector3(-1.6, 5.6, -6.0)]
const TURRET_AT := [Vector3(-3.4, -3.95, 9.5), Vector3(3.4, -3.95, 9.5), Vector3(-3.4, -3.95, -6.0), Vector3(3.4, -3.95, -6.0)]
const ENGINE_AT := [Vector3(-12.6, 0.6, 7.0), Vector3(12.6, 0.6, 7.0), Vector3(-12.6, 0.6, -9.0), Vector3(12.6, 0.6, -9.0)]

var is_boss := true
var _dead := false                 # (the bots group reads this)
var _hp: float = LIFE_HP[0]
var _stage := 0
var _state := "fight"              # fight | trans | dying | beaten (the story: Egret's scene, below)
var _mode := "orbit"               # orbit | run
var _t := 0.0
var _player: Node3D
var _anchor := Vector3.ZERO
var _center := Vector3.ZERO
var _ang := 0.0
var _vel := Vector3.ZERO
var _yaw := 0.0
var _yaw_rate := 0.0
var _volley_t := 4.0
var _missile_next := false
var _run_t := 0.0
var _drone_t := 6.0
var _ml_t := MINELAYER_FIRST
var _beam_t := 5.0
var _debris_t := 1.0
var _trans_t := 0.0
var _die_t := 0.0
var _spark_t := 0.0
# the bombing run
var _run_dir := Vector3.FORWARD
var _run_over := Vector3.ZERO
var _run_left := 0.0
var _run_drop := 0.0
# the beam
var _beam := "idle"                # idle | charge | fire
var _beam_k := 0.0
var _beam_off := Vector3.ZERO      # where it lights, off you
var _beam_aim := Vector3.ZERO      # the point it runs after you with, on your level
var _beam_v := 0.0                 # how fast that point is going
var _beam_floor := 0.0             # your level (held through a jump)
var _beam_at := Vector3.ZERO       # where it burns: the first solid thing on the line to that point
var _beam_n := Vector3.UP          # (the face it burns on)
var _beam_hit := 0.0
var _beam_hits := 0           # how many this one has landed (BEAM_HITS)
var _beam_mesh: MeshInstance3D
var _beam_glow: OmniLight3D
var _beam_mark: MeshInstance3D     # the disc on the ground: the warning, then the burn
var _beam_snd: AudioStreamPlayer3D
var _wake: MultiMesh               # what it has just burnt, cooling behind it
var _wake_age := PackedFloat32Array()
var _wake_xf: Array[Transform3D] = []
var _wake_i := 0
var _wake_last := Vector3.INF
var _wake_live := false
# the model
var _kit := {}
var _head: Node3D
var _jaw: Node3D
var _head_shape: CollisionShape3D
var _eye_mat: StandardMaterial3D
var _mouth_mat: StandardMaterial3D
var _window_mat: StandardMaterial3D
var _thrust_mat: StandardMaterial3D
var _turrets: Array = []           # {yaw, pitch, muzzles, flash, hp, alive, cd, left, gap, shape, at, side}
var _cannons: Array = []           # {yaw, barrel, flash}
var _engines: Array = []           # {pivot, rotor, glow, spin, fx, alive}
var _racks: Array[Vector3] = []    # missile tubes, in its own space
var _plates: Array[Node3D] = []
var _bay: Array[Node3D] = []
var _hangar: Node3D
var _radar: Node3D
var _navs: Array[MeshInstance3D] = []
var _searchlights: Array[SpotLight3D] = []
var _keel_light: OmniLight3D
var _fires: Array = []             # [fire, smoke] pairs at FIRE_SPOTS
var _drone_snd: AudioStreamPlayer3D

func _ready() -> void:
	add_to_group("bots")
	_anchor = global_position
	_center = _anchor
	_ang = randf() * TAU
	_player = get_tree().get_first_node_in_group("player")
	_build_model()
	_build_collision()
	# it comes in from far off, high, while the pod is still letting you out
	var from := Vector3(cos(_ang + 2.4), 0.0, sin(_ang + 2.4)) * 110.0
	global_position = _anchor + from + Vector3(0.0, ALT_UP[0] + 18.0, 0.0)
	_yaw = atan2(-from.x, -from.z)
	rotation.y = _yaw
	_drone_snd = AudioStreamPlayer3D.new()
	Build.props(_drone_snd, {
		stream = Sfx._stream("fortress_drone"), unit_size = 34.0, max_distance = 600.0, volume_db = 3.0,
	})
	add_child(_drone_snd)
	_drone_snd.play()
	get_tree().call_group("game", "boss_bar_init", NAMES[0])
	get_tree().call_group("game", "claim_music", THEME)
	get_tree().create_timer(1.2, false).timeout.connect(func() -> void:
		if is_instance_valid(self) and is_inside_tree():
			Sfx.play_3d(self, global_position, "fortress_horn", 8.0, 1.0))

# The story: once it has come in over you (its first pass within INTRO_NEAR, but
# not before INTRO_AFTER; or INTRO_LATE after it showed), Egret has things to say to you first
# (Cutscene.behemoth_intro). The tree is paused while it talks.
const INTRO_NEAR := 45.0          # (its circle is ORBIT_R round a centre drifting over you: this is it overhead)
const INTRO_LATE := 8.0           # (or as it arrives over the map: its circle round you does not always bring it so near)
const INTRO_AFTER := 3.0          # (and never before its horn has sounded)
var _intro_done := false

func _intro(_delta: float) -> void:
	if _intro_done or not Main.scenes() or _state != "fight":
		return
	var flat := Vector2(global_position.x - _player.global_position.x, global_position.z - _player.global_position.z).length()
	if _t < INTRO_AFTER or (flat > INTRO_NEAR and _t < INTRO_LATE):
		return
	_intro_done = true
	Cutscene.play(get_tree(), Cutscene.behemoth_intro())

# Required "bots"-group interface (squad chatter is beneath a fortress's notice).
func alert(_pos: Vector3) -> void:
	pass

func melee_swung(_pos: Vector3) -> void:
	pass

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

# A block with chamfered edges (bevel -1: a share of its thinnest side).
func _box(node: Node3D, mat: Material, size: Vector3, pos: Vector3, rot := Vector3.ZERO, bevel := -1.0) -> void:
	var b := bevel if bevel >= 0.0 else minf(0.16, minf(size.x, minf(size.y, size.z)) * 0.18)
	FortKit._chamfer(_put(node, mat), size * 0.5, b, _xf(pos, rot))

# A capped cylinder, or a cone (r1 at the top), along its own Y.
func _cyl(node: Node3D, mat: Material, r0: float, r1: float, h: float, pos: Vector3, rot := Vector3.ZERO, seg := 14) -> void:
	FortKit._frustum(_put(node, mat), r0, r1, h, seg, _xf(pos, rot), true, r1 > 0.001)

# An open tube (a fan's duct), along its own Y.
func _tube(node: Node3D, mat: Material, r0: float, r1: float, h: float, pos: Vector3, rot := Vector3.ZERO, seg := 30) -> void:
	FortKit._frustum(_put(node, mat), r0, r1, h, seg, _xf(pos, rot), false, false)

func _rod(node: Node3D, mat: Material, a: Vector3, b: Vector3, r: float, seg := 6) -> void:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT).normalized()
	FortKit._frustum(_put(node, mat), r, r, a.distance_to(b), seg, Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5), true, true)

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

func _node(parent: Node3D, pos := Vector3.ZERO, rot := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation = Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z))
	parent.add_child(n)
	return n

func _glow_mat(col: Color, e: float, add := false) -> StandardMaterial3D:
	var m := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, emission_enabled = true, emission = col,
		emission_energy_multiplier = e, albedo_color = col,
	})
	if add:
		Build.props(m, {
			transparency = BaseMaterial3D.TRANSPARENCY_ALPHA, blend_mode = BaseMaterial3D.BLEND_MODE_ADD,
			cull_mode = BaseMaterial3D.CULL_DISABLED,
		})
	return m

# Riveted plate, mapped in its own space (it flies: the plating rides with it).
func _plate_mat(sd: int, base: Color, rows: int, cols: int, stain: float, uv: float, metal: float) -> StandardMaterial3D:
	var t: Dictionary = Tex.panels(sd, base, rows, cols, stain)
	var m := Build.mat({
		albedo_texture = t["albedo"], roughness = 1.0, roughness_texture = t["rough"],
		roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED, metallic = metal, normal_enabled = true,
		normal_texture = t["normal"], normal_scale = 1.2, uv1_triplanar = true, uv1_scale = Vector3(uv, uv, uv),
		texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC,
	})
	return m

func _plain(col: Color, rough: float, metal: float, cull_off := false) -> StandardMaterial3D:
	var m := Build.mat({albedo_color = col, roughness = rough, metallic = metal})
	if cull_off:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

const Art = preload("res://scripts/boss_art.gd")
const Strike = preload("res://scripts/boss_fx.gd")
var _louvers: Array[Node3D] = []
var _boil := 0.0

func _build_model() -> void:
	var hull := _plate_mat(301, Color(0.34, 0.35, 0.37), 4, 3, 0.75, 0.2, 0.5)
	var armor := _plate_mat(302, Color(0.25, 0.26, 0.28), 3, 2, 0.9, 0.26, 0.55)
	var steel := _plain(Color(0.14, 0.14, 0.15), 0.5, 0.75)
	var duct := _plain(Color(0.16, 0.16, 0.17), 0.55, 0.7, true)
	# Salt-stained iron on the engine housings and ribs. It is the same
	# surface on every fan, projected in the turning part's own space.
	var oxide:=Tex.rusted(311,Color("4f5355"),.22)
	for plate: StandardMaterial3D in [steel,duct]:
		plate.albedo_color=Color("b7b9bc")
		plate.albedo_texture=oxide["albedo"]
		plate.normal_enabled=true
		plate.normal_texture=oxide["normal"]
		plate.normal_scale=.54
		plate.uv1_triplanar=true
		plate.uv1_scale=Vector3.ONE*.34
		plate.roughness=.55
	var dark := _plain(Color(0.035, 0.035, 0.04), 0.8, 0.3)
	var rust := _plain(Color(0.33, 0.17, 0.09), 0.9, 0.2)
	var hazard := _plain(Color(0.78, 0.55, 0.08), 0.6, 0.2)
	_eye_mat = _glow_mat(Color(1.0, 0.16, 0.06), 4.0)
	_mouth_mat = _glow_mat(Color(1.0, 0.3, 0.08), 0.6)
	_window_mat = _glow_mat(Color(1.0, 0.72, 0.38), 2.2)
	_thrust_mat = _glow_mat(Color(1.0, 0.48, 0.16), 0.7, true)
	_thrust_mat.albedo_color = Color(1.0, 0.48, 0.16, 0.3)
	var red := _glow_mat(Color(1.0, 0.08, 0.05), 4.0)
	var green := _glow_mat(Color(0.2, 1.0, 0.3), 4.0)
	var white := _glow_mat(Color(1.0, 0.95, 0.9), 5.0)

	# ---- the hull: a long armoured box, a stepped prow and a ram ----
	_box(self, hull, Vector3(9.0, 4.4, 26.0), Vector3(0.0, 0.0, 0.0), Vector3.ZERO, 0.4)
	_box(self, hull, Vector3(7.6, 3.8, 5.2), Vector3(0.0, -0.2, 15.2), Vector3.ZERO, 0.35)
	_box(self, armor, Vector3(5.8, 3.1, 3.8), Vector3(0.0, -0.4, 18.9), Vector3(-6.0, 0.0, 0.0), 0.3)
	_box(self, armor, Vector3(3.4, 2.2, 2.6), Vector3(0.0, -0.9, 21.4), Vector3(-12.0, 0.0, 0.0), 0.25)
	_box(self, steel, Vector3(1.0, 0.8, 3.2), Vector3(0.0, -1.4, 23.2), Vector3(-14.0, 0.0, 0.0))    # the ram's beak
	for sx in [-1.0, 1.0]:
		_box(self, armor, Vector3(0.6, 3.0, 5.6), Vector3(sx * 3.6, -0.2, 15.6), Vector3(0.0, sx * -9.0, 0.0))   # cheek armour at the bow
	# the keel, and the belt and ribs down the flanks
	_box(self, steel, Vector3(5.2, 1.6, 24.0), Vector3(0.0, -2.9, -0.5), Vector3.ZERO, 0.2)
	_box(self, steel, Vector3(9.35, 0.45, 26.2), Vector3(0.0, 1.55, 0.0), Vector3.ZERO, 0.1)
	_box(self, steel, Vector3(9.3, 0.35, 26.1), Vector3(0.0, -1.6, 0.0), Vector3.ZERO, 0.08)
	for i in 9:
		var z := -12.0 + float(i) * 3.0
		_box(self, steel, Vector3(9.25, 4.0, 0.32), Vector3(0.0, 0.0, z), Vector3.ZERO, 0.06)
	# portholes, lit, down both sides
	for sx in [-1.0, 1.0]:
		for i in 8:
			var z := -10.5 + float(i) * 3.0
			_box(self, _window_mat, Vector3(0.1, 0.32, 0.7), Vector3(sx * 4.56, 0.6, z), Vector3.ZERO, 0.0)
	# the stern: an engine block and three exhaust bells, glowing inside
	_box(self, hull, Vector3(10.4, 5.2, 4.0), Vector3(0.0, 0.2, -14.6), Vector3.ZERO, 0.35)
	for x in [-3.2, 0.0, 3.2]:
		_cyl(self, steel, 1.05, 1.55, 2.6, Vector3(x, 0.2, -17.7), Vector3(-90.0, 0.0, 0.0))
		_cyl(self, _thrust_mat, 1.25, 1.25, 0.12, Vector3(x, 0.2, -18.95), Vector3(-90.0, 0.0, 0.0))
	# the deck, and the hazard-striped edge of the gun platform
	_box(self, steel, Vector3(8.2, 0.3, 22.0), Vector3(0.0, 2.35, 1.0), Vector3.ZERO, 0.08)
	for i in 6:
		_box(self, hazard if i % 2 == 0 else dark, Vector3(1.3, 0.06, 0.4), Vector3(-3.25 + float(i) * 1.3, 2.53, 4.8), Vector3.ZERO, 0.0)
	# the command tower: a bridge with lit windows, a mast, antennas, a radar
	_box(self, hull, Vector3(5.4, 3.6, 7.0), Vector3(0.0, 4.3, -7.0), Vector3.ZERO, 0.3)
	_box(self, armor, Vector3(6.4, 1.7, 4.2), Vector3(0.0, 6.75, -5.4), Vector3.ZERO, 0.25)
	_box(self, _window_mat, Vector3(6.45, 0.34, 0.1), Vector3(0.0, 6.9, -3.28), Vector3.ZERO, 0.0)
	for sx in [-1.0, 1.0]:
		_box(self, _window_mat, Vector3(0.1, 0.34, 3.6), Vector3(sx * 3.22, 6.9, -5.4), Vector3.ZERO, 0.0)
	_box(self, steel, Vector3(1.1, 4.6, 1.1), Vector3(0.0, 9.6, -8.2))
	_rod(self, steel, Vector3(0.4, 11.6, -8.2), Vector3(0.6, 15.4, -8.6), 0.06)
	_rod(self, steel, Vector3(-0.4, 11.6, -8.2), Vector3(-0.9, 14.2, -8.0), 0.05)
	_box(self, steel, Vector3(2.6, 0.18, 0.18), Vector3(0.0, 13.0, -8.2))
	_radar = _node(self, Vector3(0.0, 12.2, -8.2))
	_box(_radar, steel, Vector3(2.8, 1.3, 0.22), Vector3(0.0, 0.5, 0.3), Vector3(-14.0, 0.0, 0.0), 0.06)
	_rod(_radar, steel, Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.5, 0.2), 0.12)
	# the battlements: a crenellated parapet down both deck edges
	for sx in [-1.0, 1.0]:
		_box(self, armor, Vector3(0.5, 0.55, 21.0), Vector3(sx * 4.2, 2.75, 0.5), Vector3.ZERO, 0.08)
		for i in 11:
			_box(self, armor, Vector3(0.55, 0.7, 1.0), Vector3(sx * 4.2, 3.35, -9.5 + float(i) * 2.0), Vector3.ZERO, 0.08)
	# two stacks aft of the tower, smoking
	for sx in [-1.0, 1.0]:
		_cyl(self, steel, 0.95, 0.85, 4.6, Vector3(sx * 1.7, 4.8, -12.6))
		_cyl(self, dark, 0.9, 0.9, 0.3, Vector3(sx * 1.7, 7.2, -12.6))
		_box(self, hazard, Vector3(2.0, 0.25, 0.25), Vector3(sx * 1.7, 6.5, -11.65), Vector3.ZERO, 0.0)
	# ---- the wings: armoured platforms on two spars a side, an outer beam carrying the fans ----
	for sx in [-1.0, 1.0]:
		_box(self, hull, Vector3(8.6, 1.3, 2.6), Vector3(sx * 8.6, 0.6, 7.0), Vector3.ZERO, 0.2)
		_box(self, hull, Vector3(8.6, 1.3, 2.6), Vector3(sx * 8.6, 0.6, -9.0), Vector3.ZERO, 0.2)
		_box(self, armor, Vector3(1.8, 1.6, 19.4), Vector3(sx * 12.6, 0.6, -1.0), Vector3.ZERO, 0.22)
		_box(self, hull, Vector3(7.2, 0.9, 13.6), Vector3(sx * 8.3, 0.5, -1.0), Vector3.ZERO, 0.15)       # the platform
		_box(self, armor, Vector3(6.6, 0.25, 12.6), Vector3(sx * 8.3, 1.05, -1.0), Vector3.ZERO, 0.06)    # its deck plate
		for j in 5:
			var z:float=-6.88+j*2.91
			_box(self,steel,Vector3(6.93,.24,.21),Vector3(sx*8.31,-.077,z))
			for x in [6.2,9.9]:
				_rod(self,duct,Vector3(sx*x,-.18,z-.42),Vector3(sx*x,-.18,z+.42),.14)
				_cyl(self,steel,.115,.115,.13,Vector3(sx*x,-.33,z),Vector3.ZERO,8)
		for x in [6.2,9.9]:
			_rod(self,steel,Vector3(sx*x,-.18,-7.3),Vector3(sx*x,-.18,5.2),.092,10)
		for j in 7:
			_box(self,duct,Vector3(.45,.21,1.45),Vector3(sx*12.61,-.24,-8.6+j*2.58),Vector3(0,0,0),.052)
		for i in 3:
			_box(self, steel, Vector3(1.6, 0.5, 1.2), Vector3(sx * (6.6 + float(i % 2) * 2.6), 1.4, -6.0 + float(i) * 3.6), Vector3.ZERO, 0.08)   # vents, lockers
		_cyl(self, steel, 0.7, 0.5, 0.7, Vector3(sx * 9.6, 1.45, 3.2))                                      # a sensor dome
		_box(self, hazard, Vector3(0.3, 0.12, 13.0), Vector3(sx * 11.7, 1.2, -1.0), Vector3.ZERO, 0.0)
		# a missile rack on each front spar, its tubes facing forward
		_box(self, steel, Vector3(3.0, 1.5, 2.4), Vector3(sx * 6.6, 2.0, 7.0), Vector3.ZERO, 0.12)
		for r in 2:
			for c in 3:
				var tube := Vector3(sx * 6.6 + (float(c) - 1.0) * 0.85, 1.65 + float(r) * 0.7, 8.22)
				_box(self, dark, Vector3(0.5, 0.5, 0.06), tube, Vector3.ZERO, 0.0)
				_racks.append(tube + Vector3(0.0, 0.0, 0.3))
		# the navigation lights at the beam ends: red to port, green to starboard
		var nav := MeshInstance3D.new()
		var nb := BoxMesh.new()
		nb.size = Vector3(0.5, 0.5, 0.5)
		nb.material = red if sx < 0.0 else green
		nav.mesh = nb
		nav.position = Vector3(sx * 12.6, 1.6, 8.9)
		add_child(nav)
		_navs.append(nav)
	var strobe := MeshInstance3D.new()
	var stb := BoxMesh.new()
	stb.size = Vector3(0.45, 0.45, 0.45)
	stb.material = white
	strobe.mesh = stb
	strobe.position = Vector3(0.0, 15.5, -8.6)
	add_child(strobe)
	_navs.append(strobe)

	# the glow under a fan: a soft round wash of heat, brightest at the hub
	var wash := Gradient.new()
	wash.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	wash.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	wash.add_point(0.45, Color(1.0, 1.0, 1.0, 0.45))
	var wt := GradientTexture2D.new()
	Build.props(wt, {
		gradient = wash, fill = GradientTexture2D.FILL_RADIAL, fill_from = Vector2(0.5, 0.5),
		fill_to = Vector2(1.0, 0.5), width = 64, height = 64,
	})
	var fan_glow := _glow_mat(Color(1.0, 0.5, 0.18), 0.48, true)
	fan_glow.albedo_texture = wt
	fan_glow.albedo_color = Color(1.0, 0.5, 0.18, 0.29)
	# ---- the lift fans: a duct, struts, a spinning rotor, a glow beneath ----
	for i in 4:
		var at: Vector3 = ENGINE_AT[i]
		var pivot := _node(self, at)
		_tube(pivot, duct, 3.35, 3.35, 1.9, Vector3.ZERO)
		_tube(pivot, steel, 3.55, 3.45, 0.35, Vector3(0.0, 0.85, 0.0))
		_tube(pivot, steel, 3.45, 3.55, 0.35, Vector3(0.0, -0.85, 0.0))
		for j in 16:
			var a:=TAU*j/16.0
			var rad:=Vector3(cos(a),0,sin(a))
			_box(pivot,armor,Vector3(.21,1.56,.26),rad*3.39,Vector3(0,-rad_to_deg(a),0),.062)
			_cyl(pivot,steel,.093,.093,.12,rad*3.42-Vector3.UP*1.04,Vector3.ZERO,8)
			if j%2==0:
				_rod(pivot,duct,rad*.53-Vector3.UP*1.11,rad*3.39-Vector3.UP*.94,.072)
		_cyl(pivot,duct,.43,.78,.48,Vector3(0,-1.05,0),Vector3.ZERO,24)
		_cyl(pivot,steel,.29,.34,.17,Vector3(0,-1.34,0),Vector3.ZERO,16)
		for k in 2:
			_box(pivot, steel, Vector3(6.7, 0.28, 0.4), Vector3(0.0, 0.3, 0.0), Vector3(0.0, 45.0 + float(k) * 90.0, 0.0), 0.04)
		_cyl(pivot, armor, 0.9, 0.7, 1.4, Vector3(0.0, 0.2, 0.0))
		var rotor := _node(pivot, Vector3(0.0, -0.3, 0.0))
		_cyl(rotor, steel, 0.55, 0.55, 0.5, Vector3.ZERO)
		for k in 9:
			var a := float(k) * TAU / 9.0
			_box(rotor, steel, Vector3(2.57, 0.145, 0.65), Vector3(cos(a) * 1.75, 0.0, sin(a) * 1.75), Vector3(0.0, -rad_to_deg(a), 20.0), 0.04)
		var glow := MeshInstance3D.new()
		var gm := QuadMesh.new()
		gm.size = Vector2(6.6, 6.6)
		gm.material = fan_glow
		glow.mesh = gm
		glow.position = Vector3(0.0, -0.95, 0.0)
		glow.rotation.x = PI * 0.5
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(glow)
		_engines.append({"pivot": pivot, "rotor": rotor, "glow": glow, "spin": 9.0, "alive": true,
			"fx": _fire_fx(pivot, Vector3(0.0, 0.6, 0.0), 1.6)})

	# ---- the flank armour (it comes away at BROADSIDE) ----
	for sx in [-1.0, 1.0]:
		var pl := _node(self)
		_box(pl, armor, Vector3(0.5, 3.5, 20.0), Vector3(sx * 4.85, 0.1, 0.5), Vector3(0.0, 0.0, sx * -5.0), 0.15)
		for i in 5:
			_box(pl, steel, Vector3(0.12, 3.3, 0.25), Vector3(sx * 5.13, 0.1, -8.0 + float(i) * 4.2), Vector3(0.0, 0.0, sx * -5.0), 0.02)
		_box(pl, rust, Vector3(0.1, 0.5, 8.0), Vector3(sx * 5.12, -1.0, 3.0), Vector3(0.0, 0.0, sx * -5.0), 0.0)
		_plates.append(pl)

	# ---- under the keel: the bomb bay, the hangar, the ball turrets ----
	_box(self, dark, Vector3(4.6, 0.2, 8.4), Vector3(0.0, -3.62, 0.5), Vector3.ZERO, 0.0)   # the bay, inside
	for sx in [-1.0, 1.0]:
		var door := _node(self, Vector3(sx * 2.4, -3.75, 0.5))
		_box(door, steel, Vector3(2.35, 0.22, 8.2), Vector3(-sx * 1.18, 0.0, 0.0), Vector3.ZERO, 0.05)
		_box(door, hazard, Vector3(0.3, 0.24, 8.0), Vector3(-sx * 2.2, 0.0, 0.0), Vector3.ZERO, 0.0)
		_bay.append(door)
	_box(self, dark, Vector3(3.8, 0.2, 3.8), Vector3(0.0, -3.62, -10.0), Vector3.ZERO, 0.0)
	var hangar_light := MeshInstance3D.new()
	var hlb := BoxMesh.new()
	hlb.size = Vector3(3.0, 0.05, 3.0)
	hlb.material = _glow_mat(Color(1.0, 0.12, 0.06), 1.4)
	hangar_light.mesh = hlb
	hangar_light.position = Vector3(0.0, -3.55, -10.0)
	add_child(hangar_light)
	_hangar = _node(self, Vector3(0.0, -3.75, -11.9))
	_box(_hangar, steel, Vector3(3.8, 0.22, 3.8), Vector3(0.0, 0.0, 1.9), Vector3.ZERO, 0.05)
	for i in 4:
		var z := -9.5 + float(i) * 6.2
		_box(self, steel, Vector3(1.4, 0.5, 0.9), Vector3(0.0, -3.9, z), Vector3.ZERO, 0.05)   # vents along the keel
	var ball := SphereMesh.new()
	Build.props(ball, {radius = 1.05, height = 2.1, radial_segments = 16, rings = 8, material = steel})
	for i in 4:
		var at: Vector3 = TURRET_AT[i]
		_cyl(self, armor, 1.25, 1.05, 0.6, at + Vector3(0.0, 0.85, 0.0))    # the mount
		var yaw := _node(self, at)
		var pitch := _node(yaw)
		var orb := MeshInstance3D.new()
		orb.mesh = ball
		pitch.add_child(orb)
		var muzzles: Array[Vector3] = []
		for sx in [-0.3, 0.3]:
			_cyl(pitch, dark, 0.12, 0.1, 2.0, Vector3(sx, -0.05, 1.6), Vector3(90.0, 0.0, 0.0), 8)
			muzzles.append(Vector3(sx, -0.05, 2.65))
		_box(pitch, _window_mat, Vector3(0.5, 0.18, 0.06), Vector3(0.0, 0.42, 0.95), Vector3.ZERO, 0.0)   # the gunner's slit
		var flash := MeshInstance3D.new()
		var fq := QuadMesh.new()
		fq.size = Vector2(1.3, 1.3)
		fq.material = _flash_mat()
		Build.props(flash, {
			mesh = fq, position = Vector3(0.0, -0.05, 2.9), visible = false,
			cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		})
		pitch.add_child(flash)
		_turrets.append({"yaw": yaw, "pitch": pitch, "muzzles": muzzles, "flash": flash, "hp": TURRET_HP, "alive": true,
			"cd": 1.0 + float(i) * 0.9, "left": 0, "gap": 0.0, "shape": null, "at": at, "fx": null, "side": 0})

	# ---- the deck guns: two heavy pieces on the forward deck and one aft, cocked up ----
	for base_at: Vector3 in [Vector3(-2.3, 2.5, 9.0), Vector3(2.3, 2.5, 9.0), Vector3(0.0, 2.5, 1.0)]:
		_cyl(self, steel, 1.5, 1.4, 0.5, base_at + Vector3(0.0, 0.2, 0.0))
		var yaw := _node(self, base_at + Vector3(0.0, 0.5, 0.0))
		_box(yaw, armor, Vector3(2.5, 1.4, 3.0), Vector3(0.0, 0.7, -0.2), Vector3.ZERO, 0.15)
		var barrel := _node(yaw, Vector3(0.0, 0.9, 0.9), Vector3(-48.0, 0.0, 0.0))
		for bx in [-0.4, 0.4]:
			_cyl(barrel, steel, 0.24, 0.2, 5.2, Vector3(bx, 0.0, 2.6), Vector3(90.0, 0.0, 0.0), 10)
			_cyl(barrel, dark, 0.3, 0.3, 0.5, Vector3(bx, 0.0, 5.0), Vector3(90.0, 0.0, 0.0), 10)
		var flash := MeshInstance3D.new()
		var fq := QuadMesh.new()
		fq.size = Vector2(3.2, 3.2)
		fq.material = _flash_mat()
		Build.props(flash, {
			mesh = fq, position = Vector3(0.0, 0.0, 5.8), visible = false,
			cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		})
		barrel.add_child(flash)
		_cannons.append({"yaw": yaw, "barrel": barrel, "flash": flash, "kick": 0.0})

	# the searchlight housings, under the bow
	for sx in [-1.0, 1.0]:
		_cyl(self, steel, 0.75, 0.6, 0.9, Vector3(sx * 2.6, -2.7, 16.4))
		_cyl(self, white, 0.52, 0.52, 0.06, Vector3(sx * 2.6, -3.18, 16.4))
	# ---- the head, slung under the prow on a swivel ----
	_cyl(self, steel, 1.7, 1.7, 0.9, Vector3(0.0, -2.6, 18.6))            # the swivel collar
	_cyl(self, dark, 1.2, 1.2, 0.5, Vector3(0.0, -3.2, 18.6))
	_head = _node(self, Vector3(0.0, -6.4, 20.8))
	_head.scale = Vector3.ONE * 1.3       # a head to match the hull: the monster in the machine
	Art.shell(_put(_head,armor),[[-1.43,1.69,1.53,-.43],[-1.13,2.2,1.95,-.36],
		[-.3,2.57,2.18,-.33],[1.28,2.59,2.21,-.32],[1.97,2.26,1.99,-.42],[2.43,1.7,1.74,-.43]],.52,24)
	_box(_head, hull, Vector3(5.6, 1.0, 2.2), Vector3(0.0, 1.95, 1.0), Vector3(16.0, 0.0, 0.0), 0.25)  # the brow
	_box(_head, steel, Vector3(0.8, 1.1, 4.6), Vector3(0.0, 2.45, -0.6), Vector3.ZERO, 0.15)         # its crest
	_box(_head, hull, Vector3(4.6, 1.7, 0.6), Vector3(0.0, 0.35, 2.0), Vector3.ZERO, 0.15)          # the face
	for sx in [-1.0, 1.0]:
		_box(_head, dark, Vector3(1.55, 0.8, 0.45), Vector3(sx * 1.2, 0.8, 2.22), Vector3(0.0, 0.0, -sx * 9.0), 0.05)   # sockets
		_box(_head, _eye_mat, Vector3(1.25, 0.42, 0.12), Vector3(sx * 1.2, 0.8, 2.45), Vector3(0.0, 0.0, -sx * 9.0), 0.0)   # the eyes, slanted
		_box(_head, armor, Vector3(0.65, 2.5, 3.8), Vector3(sx * 2.72, 0.0, 0.2), Vector3(0.0, sx * 8.0, 0.0), 0.12)  # cheek plates
		_box(_head, steel, Vector3(0.3, 2.8, 1.7), Vector3(sx * 3.15, 1.0, -0.9), Vector3(0.0, 0.0, sx * -12.0), 0.05)  # ear fins
		_box(_head, red, Vector3(0.34, 0.32, 0.32), Vector3(sx * 3.3, 2.25, -1.0), Vector3.ZERO, 0.0)
		_rod(_head, steel, Vector3(sx * 1.0, 1.6, -1.9), Vector3(sx * 0.8, 3.4, -1.4), 0.22)        # the neck's rams
		_rod(_head, dark, Vector3(sx * 1.6, 1.0, -2.2), Vector3(sx * 1.1, 3.2, -1.6), 0.14)
		# The cheek bearings enclose the jaw hinge. Heat shutters on each
		# side stand proud of the casing as the throat opens.
		var shaft:=Vector3(0,0,90)
		_cyl(_head,duct,1.04,.98,.39,Vector3(3.06*sx,-.015,.59),shaft,24)
		_cyl(_head,steel,.76,.76,.47,Vector3(3.11*sx,-.015,.59),shaft,24)
		_cyl(_head,dark,.52,.52,.52,Vector3(3.11*sx,-.015,.59),shaft,24)
		for j in 8:
			var a:=TAU*j/8.0
			_cyl(_head,armor,.092,.092,.14,Vector3(3.34*sx,cos(a)*.65,sin(a)*.65+.59),shaft,8)
		for j in 4:
			var vane:=_node(_head,Vector3(2.2*sx,.04-j*.31,2.01))
			_louvers.append(vane)
			_box(vane,steel,Vector3(.85,.23,.32),Vector3(-.25*sx,0,.115),Vector3.ZERO,.057)
		for j in 3:
			_box(_head,duct,Vector3(.052,.48,.09),Vector3(sx*(.87+.33*j),.85-j*.052,2.52),Vector3(0,0,-sx*9))
		_rod(_head,steel,Vector3(sx*.48,1.19,2.54),Vector3(sx*2.03,.94,2.54),.113,8)
		_rod(_head,duct,Vector3(sx*.45,.33,2.39),Vector3(sx*2.02,.09,2.38),.089,8)
	_box(_head, steel, Vector3(0.6, 1.3, 0.5), Vector3(0.0, -0.05, 2.32), Vector3.ZERO, 0.08)       # the nose vent
	for k in 7:
		_box(_head, steel, Vector3(0.3, 0.55, 0.32), Vector3(-1.8 + float(k) * 0.6, -0.85, 2.0), Vector3.ZERO, 0.03)   # upper teeth
	_cyl(_head,duct,.88,.84,.45,Vector3(0,-1,1.85),Vector3(90,0,0),24)
	_cyl(_head,_mouth_mat,.66,.66,.13,Vector3(0,-1,2.05),Vector3(90,0,0),24)
	_jaw = _node(_head, Vector3(0.0, -0.9, -1.2))
	Art.shell(_put(_jaw,armor),[[-1.25,1.36,1.21,1.8],[-1.02,1.99,1.79,1.58],
		[-.6,2.21,1.96,1.55],[.025,2.19,1.94,1.55],[.14,2.03,1.76,1.55]],.48,24)
	for k in 7:
		_box(_jaw, steel, Vector3(0.3, 0.55, 0.32), Vector3(-1.8 + float(k) * 0.6, 0.25, 3.25), Vector3.ZERO, 0.03)
	_box(_jaw, dark, Vector3(3.6, 0.5, 0.2), Vector3(0.0, -0.6, 3.52), Vector3.ZERO, 0.0)          # a vent grille under the chin
	for j in 15:
		_box(_jaw,steel,Vector3(.088,.46,.19),Vector3(-1.61+.23*j,-.6,3.623),Vector3(9,0,0),.018)
	for s in [-1,1]:
		_rod(_jaw,steel,Vector3(s*2.08,-.39,.07),Vector3(s*1.62,-.81,3.46),.18,10)

	_bake()

	# ---- lights: under the keel, the searchlights, the beam ----
	_keel_light = OmniLight3D.new()
	Build.props(_keel_light, {
		light_color = Color(1.0, 0.62, 0.36), light_energy = 1.4, omni_range = 36.0, omni_attenuation = 1.3,
		position = Vector3(0.0, -5.0, 0.0),
	})
	add_child(_keel_light)
	for sx in [-1.0, 1.0]:
		var s := SpotLight3D.new()
		Build.props(s, {
			light_color = Color(1.0, 0.94, 0.82), light_energy = 7.0, spot_range = 110.0, spot_angle = 9.0,
			spot_attenuation = 0.6, position = Vector3(sx * 2.6, -3.0, 16.4),
		})
		add_child(s)
		_searchlights.append(s)
	_beam_mesh = MeshInstance3D.new()
	var bc := CylinderMesh.new()
	Build.props(bc, {top_radius = 1.18, bottom_radius = 1.18, height = 1.0, radial_segments = 20, rings = 1,
		cap_top = false, cap_bottom = false})
	var bm := ShaderMaterial.new()
	bm.shader = preload("res://scripts/furnace_beam.gdshader")
	bc.material = bm
	Build.props(_beam_mesh, {
		mesh = bc, visible = false, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		top_level = true,
	})
	add_child(_beam_mesh)
	var core := MeshInstance3D.new()                  # its white-hot heart
	var cc := CylinderMesh.new()
	Build.props(cc, {top_radius = 0.22, bottom_radius = 0.22, height = 1.0, radial_segments = 12, rings = 1})
	var cm2 := _glow_mat(Color(1.0, 0.9, 0.7), 8.0, true)
	cm2.albedo_color = Color(1.0, 0.92, 0.75, 1.0)
	cc.material = cm2
	core.mesh = cc
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam_mesh.add_child(core)
	_beam_glow = OmniLight3D.new()
	Build.props(_beam_glow, {
		light_color = Color(1.0, 0.4, 0.12), omni_range = 9.0, light_energy = 0.0, top_level = true,
	})
	add_child(_beam_glow)
	# its wake: soft patches of hot ground left where it ran, overlapping into a
	# streak and fading as they cool (one draw, the patches in the world's own space)
	var soft := Gradient.new()
	Build.props(soft, {
		offsets = PackedFloat32Array([0.0, 0.4, 1.0]),
		colors = PackedColorArray([Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0, 0.55), Color(1.0, 1.0, 1.0, 0.0)]),
	})
	var spot := GradientTexture2D.new()
	Build.props(spot, {
		gradient = soft, width = 64, height = 64, fill = GradientTexture2D.FILL_RADIAL,
		fill_from = Vector2(0.5, 0.5), fill_to = Vector2(1.0, 0.5),
	})
	var wd := PlaneMesh.new()
	Build.props(wd, {
		size = Vector2.ONE * BEAM_HALF * 2.4,
		material = Build.mat({
			shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
			blend_mode = BaseMaterial3D.BLEND_MODE_ADD, vertex_color_use_as_albedo = true, albedo_texture = spot,
			albedo_color = Color(0.8, 0.2, 0.05), cull_mode = BaseMaterial3D.CULL_DISABLED,
		}),
	})
	_wake = MultiMesh.new()
	Build.props(_wake, {transform_format = MultiMesh.TRANSFORM_3D, use_colors = true, mesh = wd})
	_wake.instance_count = WAKE_N
	_wake_age.resize(WAKE_N)
	_wake_xf.resize(WAKE_N)
	for i in WAKE_N:
		_wake_age[i] = -1.0
		_wake.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	var wi := MultiMeshInstance3D.new()
	Build.props(wi, {multimesh = _wake, top_level = true, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	add_child(wi)

	# ---- where it burns ----
	for p: Vector3 in FIRE_SPOTS:
		_fires.append(_fire_fx(self, p, 1.0))
	# the stacks smoke from the start
	for sx in [-1.0, 1.0]:
		((_fire_fx(self, Vector3(sx * 1.7, 7.6, -12.6), 0.8))[1] as CPUParticles3D).emitting = true

func _flash_mat() -> StandardMaterial3D:
	var m := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		blend_mode = BaseMaterial3D.BLEND_MODE_ADD, billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED,
		albedo_texture = Fx._tex("fire"), albedo_color = Color(1.0, 0.75, 0.4, 1.0),
		cull_mode = BaseMaterial3D.CULL_DISABLED,
	})
	return m

# A fire and its smoke at `pos` on `parent`, both out until lit: the flames
# ride with it, the smoke is left behind in the air as it flies.
func _fire_fx(parent: Node3D, pos: Vector3, big: float) -> Array:
	var fire := CPUParticles3D.new()
	fire.mesh = Fx._sprite("bh_fire", "fire", true)
	Build.props(fire, {
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, amount = 22, lifetime = 0.6,
		emitting = false, emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE,
		emission_sphere_radius = 0.7 * big, direction = Vector3.UP, spread = 25.0,
		gravity = Vector3(0.0, 3.0, 0.0), initial_velocity_min = 1.0, initial_velocity_max = 2.6,
		scale_amount_min = 0.9 * big, scale_amount_max = 1.8 * big,
		scale_amount_curve = Fx._curve([Vector2(0.0, 0.6), Vector2(0.3, 1.0), Vector2(1.0, 0.2)]),
		color_ramp = Fx._ramp([[0.0, Color(1.0, 0.85, 0.5, 0.95)], [0.4, Color(1.0, 0.42, 0.1, 0.7)], [1.0, Color(0.35, 0.06, 0.0, 0.0)]]),
		position = pos,
	})
	parent.add_child(fire)
	var smoke := CPUParticles3D.new()
	smoke.mesh = Fx._sprite("bh_smoke", "smoke", false, true)
	Build.props(smoke, {
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, amount = 26, lifetime = 3.6,
		local_coords = false, emitting = false, emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE,
		emission_sphere_radius = 0.6 * big, direction = Vector3.UP, spread = 30.0,
		gravity = Vector3(0.0, 1.3, 0.0), initial_velocity_min = 1.0, initial_velocity_max = 2.2,
		scale_amount_min = 1.6 * big, scale_amount_max = 2.6 * big,
		scale_amount_curve = Fx._curve([Vector2(0.0, 0.5), Vector2(1.0, 2.6)]), angle_max = 360.0,
		color_ramp = Fx._ramp([[0.0, Color(0.1, 0.09, 0.08, 0.8)], [0.5, Color(0.17, 0.16, 0.15, 0.5)], [1.0, Color(0.3, 0.29, 0.28, 0.0)]]),
		position = pos,
	})
	parent.add_child(smoke)
	return [fire, smoke]

func _light_fire(pair: Array) -> void:
	(pair[0] as CPUParticles3D).emitting = true
	(pair[1] as CPUParticles3D).emitting = true

# Its collision: the hull, the bow, the wings, the fan ducts, the ball turrets
# and the head (which moves: its shape is set to the head every tick).
func _build_collision() -> void:
	_shape(BoxShape3D.new(), Vector3(10.0, 5.2, 30.0), Vector3(0.0, -0.4, -1.0))
	_shape(BoxShape3D.new(), Vector3(6.0, 3.6, 8.0), Vector3(0.0, -0.4, 17.5))
	_shape(BoxShape3D.new(), Vector3(5.6, 4.0, 7.2), Vector3(0.0, 4.5, -6.4))
	for sx in [-1.0, 1.0]:
		_shape(BoxShape3D.new(), Vector3(8.6, 1.4, 18.0), Vector3(sx * 9.0, 0.6, -1.0))
	for at: Vector3 in ENGINE_AT:
		var cs := _shape(CylinderShape3D.new(), Vector3(3.5, 2.0, 0.0), at)
		cs.set_meta("engine", true)
	for tu: Dictionary in _turrets:
		tu["shape"] = _shape(SphereShape3D.new(), Vector3(1.25, 0.0, 0.0), tu["at"])
	_head_shape = _shape(BoxShape3D.new(), Vector3(5.8, 4.6, 5.0) * _head.scale.x, _head.position)

func _shape(s: Shape3D, size: Vector3, at: Vector3) -> CollisionShape3D:
	if s is BoxShape3D:
		(s as BoxShape3D).size = size
	elif s is CylinderShape3D:
		(s as CylinderShape3D).radius = size.x
		(s as CylinderShape3D).height = size.y
	elif s is SphereShape3D:
		(s as SphereShape3D).radius = size.x
	var cs := CollisionShape3D.new()
	cs.shape = s
	cs.position = at
	add_child(cs)
	return cs

# =============================== THE FIGHT ===============================

func _physics_process(delta: float) -> void:
	_t += delta
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
		return
	_intro(delta)
	_spark_t = maxf(0.0, _spark_t - delta)
	match _state:
		"fight":
			_fly(delta)
			if not Main.enemies_held():
				_weapons(delta)
		"trans":
			_fly(delta)
			_trans_t += delta
			if _trans_t >= TRANSITION:
				_state = "fight"
				_hp = LIFE_HP[_stage]
				_volley_t = 2.0
				_drone_t = 4.0
				_run_t = RUN_CD[_stage] * 0.55
				_beam_t = 3.0
				for tu: Dictionary in _turrets:
					tu["cd"] = randf_range(0.5, 2.0)
		"dying":
			_death(delta)
		"beaten":
			_hang(delta)
	if _headless and not _head_down:
		_head_tick(delta)
	_wake_tick(delta)
	_animate(delta)

# Where it flies: round its circle (the circle's centre following you, on a
# leash to the map's anchor), or straight over you on a bombing run.
func _fly(delta: float) -> void:
	var want_c := Vector3(_player.global_position.x, _anchor.y, _player.global_position.z)
	var off := want_c - _anchor
	if off.length() > LEASH:
		want_c = _anchor + off.normalized() * LEASH
	_center = _center.move_toward(want_c, DRIFT * delta)
	var alt := _anchor.y + float(ALT_UP[_stage]) + sin(_t * 0.37) * 1.1
	var desired := Vector3.ZERO
	if _mode == "run":
		desired = _run_dir * RUN_SPEED
		desired.y = (alt - 2.0 - global_position.y) * 0.8
		_run_left -= RUN_SPEED * delta
		_bombs(delta)
		if _run_left <= 0.0:
			_end_run()
	else:
		_ang += float(ORBIT_W[_stage]) * delta
		var r := float(ORBIT_R[_stage])
		var target := _center + Vector3(cos(_ang) * r, 0.0, sin(_ang) * r)
		target.y = alt
		var to := target - global_position
		var lead := Vector3(-sin(_ang), 0.0, cos(_ang)) * r * float(ORBIT_W[_stage])   # the circle's own motion
		desired = lead + to * 0.45
		if desired.length() > CRUISE:
			desired = desired.normalized() * CRUISE
	_vel = _vel.lerp(desired, 1.0 - exp(-0.9 * delta))
	global_position += _vel * delta
	# its heading follows where it is going, turned ponderously; it banks into
	# the turn and lists toward its wounds
	var flat := Vector2(_vel.x, _vel.z)
	if flat.length() > 0.8:
		var want := atan2(_vel.x, _vel.z)
		var step := clampf(angle_difference(_yaw, want), -0.45 * delta, 0.45 * delta)
		_yaw += step
		_yaw_rate = lerpf(_yaw_rate, step / maxf(delta, 0.001), 1.0 - exp(-3.0 * delta))
	var roll := clampf(-_yaw_rate * 18.0, -9.0, 9.0) + float(LIST[_stage]) + sin(_t * 0.6) * (0.4 + float(_stage) * 0.5)
	var pitch := sin(_t * 0.45) * 0.8 + (-2.0 if _stage == 2 else 0.0)
	rotation = Vector3(deg_to_rad(pitch), _yaw, deg_to_rad(roll))

func _weapons(delta: float) -> void:
	for tu: Dictionary in _turrets:
		_turret(tu, delta)
	_volley_t -= delta
	if _volley_t <= 0.0:
		_volley_t = VOLLEY_CD[_stage]
		if _stage >= 1 and _missile_next:
			_fire_missiles()
		else:
			_fire_artillery()
		_missile_next = not _missile_next
	_drone_t -= delta
	if _drone_t <= 0.0:
		_drone_t = DRONE_CD[_stage] / Main.BOSS_ADD_RATE
		_launch_drones()
	_ml_t -= delta
	if _ml_t <= 0.0:
		_ml_t = MINELAYER_CD[_stage]
		_launch_minelayers()
	if _stage >= 1 and _mode == "orbit" and _beam == "idle":
		_run_t -= delta
		if _run_t <= 0.0:
			_run_t = RUN_CD[_stage]
			_start_run()
	if _stage >= 2:
		if _mode == "orbit" and _beam == "idle":
			_beam_t -= delta
			if _beam_t <= 0.0:
				_beam_t = BEAM_CD
				_start_beam()
		_debris_t -= delta
		if _debris_t <= 0.0:
			_debris_t = DEBRIS_CD * randf_range(0.7, 1.3)
			_drop_debris()
	_beam_tick(delta)

# ---- the ball turrets ----
func _turret(tu: Dictionary, delta: float) -> void:
	if not tu["alive"]:
		return
	var yaw: Node3D = tu["yaw"]
	var pitch: Node3D = tu["pitch"]
	var tgt := _player.global_position + Vector3(0.0, 1.1, 0.0)
	var d := yaw.global_transform.basis.inverse() * (tgt - yaw.global_position)
	yaw.rotation.y = lerp_angle(yaw.rotation.y, yaw.rotation.y + atan2(d.x, d.z), 1.0 - exp(-6.0 * delta))
	var dp := pitch.global_transform.basis.inverse() * (tgt - pitch.global_position)
	pitch.rotation.x = clampf(pitch.rotation.x + atan2(-dp.y, maxf(dp.z, 0.01)) * (1.0 - exp(-6.0 * delta)), -0.4, 1.55)
	tu["cd"] = float(tu["cd"]) - delta
	if int(tu["left"]) > 0:
		tu["gap"] = float(tu["gap"]) - delta
		if float(tu["gap"]) <= 0.0:
			tu["gap"] = 0.13
			tu["left"] = int(tu["left"]) - 1
			_turret_shot(tu)
	elif float(tu["cd"]) <= 0.0:
		tu["cd"] = float(TURRET_CD[_stage]) * randf_range(0.85, 1.2)
		var from: Vector3 = pitch.to_global(tu["muzzles"][0])
		if _clear(from, tgt):
			tu["left"] = TURRET_BURST[_stage]

func _turret_shot(tu: Dictionary) -> void:
	var pitch: Node3D = tu["pitch"]
	tu["side"] = 1 - int(tu["side"])
	var from: Vector3 = pitch.to_global(tu["muzzles"][int(tu["side"])])
	var tgt := _player.global_position + Vector3(0.0, 1.0, 0.0)
	if _player is CharacterBody3D:
		var v := (_player as CharacterBody3D).velocity
		tgt += Vector3(v.x, 0.0, v.z) * (from.distance_to(tgt) / TURRET_SPEED) * 0.5   # a half lead: keep moving
	var aim := (tgt - from).normalized() + Vector3(randf_range(-0.03, 0.03), randf_range(-0.02, 0.02), randf_range(-0.03, 0.03))
	var p := Projectile.new()
	get_tree().current_scene.add_child(p)
	p.setup(from, aim.normalized(), self, TURRET_DMG[_stage], TURRET_SPEED, PackedStringArray(["player"]), Color(1.0, 0.42, 0.12))
	p.scale = Vector3.ONE * 1.6
	var flash: MeshInstance3D = tu["flash"]
	flash.visible = true
	get_tree().create_timer(0.05, false).timeout.connect(func() -> void:
		if is_instance_valid(flash):
			flash.visible = false)
	Sfx.play_3d(self, from, "fortress_turret", -1.0, randf_range(.92, 1.04), 22.0)

# Nothing solid between a gun and you (a roof, a wall): it holds its fire.
func _clear(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [get_rid(), (_player as CollisionObject3D).get_rid()] if _player is CollisionObject3D else [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

# ---- the deck guns: a salvo up, and shells down round you a beat later ----
func _fire_artillery() -> void:
	for c: Dictionary in _cannons:
		c["kick"] = 1.0
		var fl: MeshInstance3D = c["flash"]
		fl.visible = true
		get_tree().create_timer(0.09, false).timeout.connect(func() -> void:
			if is_instance_valid(fl):
				fl.visible = false)
		Strike.plume(get_tree().current_scene,fl.global_position,fl.global_basis.z,Color(.58,.53,.47,.47),2.4,10.0,.58,8)
	Sfx.play_3d(self, global_position, "fortress_guns", 4.0, 1.0, 52.0)
	var n: int = SHELLS[_stage]
	for i in n:
		var r := 0.0 if i == 0 else randf_range(3.5, 9.5)     # one dead on you, the rest bracket
		var a := randf() * TAU
		var tpos := _ground(_player.global_position + Vector3(cos(a) * r, 0.0, sin(a) * r))
		_strike(tpos, "shell", SHELL_WARN + float(i) * 0.12, SHELL_SCALE[_stage], 5.2, Vector3.ZERO)

# ---- the wing racks: a salvo of missiles arcing over onto you ----
func _fire_missiles() -> void:
	var n: int = MISSILES[_stage]
	var v := Vector3.ZERO
	if _player is CharacterBody3D:
		v = (_player as CharacterBody3D).velocity
		v.y = 0.0
	for i in n:
		# the first three go where you will be, the rest bracket round it
		var r := randf_range(0.0, 1.5) if i < 3 else randf_range(2.5, 8.5)
		var a := randf() * TAU
		var aim := _player.global_position + v * MISSILE_TIME * (1.0 if i < 3 else 0.5)
		var tpos := _ground(aim + Vector3(cos(a) * r, 0.0, sin(a) * r))
		var from := to_global(_racks[(i * 5) % _racks.size()])
		get_tree().create_timer(float(i) * 0.14, false).timeout.connect(func() -> void:
			if is_instance_valid(self) and not _dead:
				_strike(tpos, "missile", MISSILE_TIME, MISSILE_SCALE, MISSILE_REACH, from))

# ---- the hangar: hunter-killers dropped out under its tail ----
func _launch_drones() -> void:
	var alive := 0
	for b in get_tree().get_nodes_in_group("bots"):
		if b != self and not bool(b.get("_dead")) and b.get("is_minelayer") != true:
			alive += 1                      # (its minelayers are counted apart: _launch_minelayers)
	var room := DRONE_CAP - alive
	if room <= 0:
		return
	var tw := create_tween()
	tw.tween_property(_hangar, "rotation:x", deg_to_rad(70.0), 0.5)
	tw.tween_interval(2.2)
	tw.tween_property(_hangar, "rotation:x", 0.0, 0.8)
	Sfx.play_3d(self, to_global(Vector3(0.0, -4.0, -10.0)), "pod_hiss", 2.0, 0.7)
	for k in mini(DRONE_WAVE[_stage], room):
		get_tree().create_timer(0.6 + float(k) * 0.45, false).timeout.connect(func() -> void:
			if is_instance_valid(self) and not _dead:
				var at := to_global(Vector3(randf_range(-1.0, 1.0), -5.5, -10.0))
				get_tree().call_group("game", "spawn_add", at, "gargoyle"))

# Its minelayers, let go from under its tail a beat apart.
func _launch_minelayers() -> void:
	var have := 0
	for b in get_tree().get_nodes_in_group("bots"):
		if b.get("is_minelayer") == true and not bool(b.get("_dead")):
			have += 1
	var n := mini(MINELAYER_WAVE[_stage], MINELAYER_CAP - have)
	if n <= 0:
		return
	Sfx.play_3d(self, to_global(Vector3(0.0, -4.0, -10.0)), "pod_hiss", 0.0, 0.85)
	for k in n:
		get_tree().create_timer(0.4 + float(k) * 0.6, false).timeout.connect(func() -> void:
			if is_instance_valid(self) and not _dead:
				var at := to_global(Vector3(randf_range(-1.0, 1.0), -5.5, -8.0))
				get_tree().call_group("game", "spawn_add", at, "minelayer"))

# ---- the bombing run: it breaks off its circle and comes straight over ----
func _start_run() -> void:
	var to := _player.global_position - global_position
	to.y = 0.0
	if to.length() < 1.0:
		to = Vector3(sin(_yaw), 0.0, cos(_yaw))
	_run_dir = to.normalized()
	_run_over = _player.global_position
	_run_left = to.length() + 36.0
	_run_drop = 0.0
	_mode = "run"
	for i in _bay.size():
		var door: Node3D = _bay[i]
		create_tween().tween_property(door, "rotation:z", deg_to_rad(80.0) * (-1.0 if i == 0 else 1.0), 0.9)
	Sfx.play_3d(self, global_position, "fortress_horn", 4.0, 1.25)

func _bombs(delta: float) -> void:
	var bay := to_global(Vector3(0.0, -4.0, 0.5))
	var along := Vector2(bay.x - _run_over.x, bay.z - _run_over.z).dot(Vector2(_run_dir.x, _run_dir.z))
	if along < -24.0 or along > 24.0:
		return
	_run_drop -= delta
	if _run_drop > 0.0:
		return
	_run_drop = BOMB_GAP
	var lead := Vector3(_vel.x, 0.0, _vel.z) * BOMB_FALL * 0.7
	var tpos := _ground(bay + lead + Vector3(randf_range(-1.2, 1.2), 0.0, randf_range(-1.2, 1.2)))
	_strike(tpos, "bomb", BOMB_FALL, 1.05, BOMB_REACH, bay)

func _end_run() -> void:
	_mode = "orbit"
	var off := global_position - _center
	_ang = atan2(off.z, off.x)
	for door: Node3D in _bay:
		create_tween().tween_property(door, "rotation:z", 0.0, 1.2)

# ---- the beam: the jaw opens, and a point of fire runs you down ----
func _start_beam() -> void:
	var mouth := _mouth()
	var p := _player.global_position
	var fwd := p - mouth
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.5 else Vector3.FORWARD
	var side := Vector3.UP.cross(fwd).normalized()
	_beam_off = side * BEAM_START * (1.0 if randf() < 0.5 else -1.0)
	_beam_floor = p.y
	_beam_aim = p + _beam_off
	_beam_v = 0.0
	_beam = "charge"
	_beam_k = 0.0
	_beam_burn_point(mouth)
	# where it will light, marked on the ground as a warning: it rides beside
	# you, locked on, until it fires
	_beam_mark = Strike.zone(get_tree().current_scene, _beam_at, BEAM_HALF)
	_place_mark()
	create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).tween_property(_jaw,"rotation:x",deg_to_rad(34.0),.6)
	# Keep the draft on the mouth so an interrupted charge cuts off.
	_beam_snd = AudioStreamPlayer3D.new()
	Build.props(_beam_snd, {
		stream = Sfx._stream("fortress_draw"), unit_size = 41.0, max_distance = 420.0,
		volume_db = 3.0, max_db = 0.0, pitch_scale = 1.5 / BEAM_CHARGE,
	})
	add_child(_beam_snd)
	_beam_snd.global_position = mouth
	_beam_snd.play()

func _beam_tick(delta: float) -> void:
	if _beam == "idle":
		return
	_beam_k += delta
	var mouth := _mouth()
	var p := _player.global_position
	# your level, held through a jump (or it would aim at the air over you and
	# burn the ground beyond)
	if p.y < _beam_floor or (_player is CharacterBody3D and (_player as CharacterBody3D).is_on_floor()):
		_beam_floor = p.y
	if _beam == "charge":
		_beam_aim = Vector3(p.x + _beam_off.x, _beam_floor, p.z + _beam_off.z)   # locked on, beside you
		_beam_burn_point(mouth)
		_place_mark()
		_mouth_mat.emission_energy_multiplier = 0.6 + 7.0 * clampf(_beam_k / BEAM_CHARGE, 0.0, 1.0)
		var mat := _beam_mark.mesh.surface_get_material(0) as ShaderMaterial
		mat.set_shader_parameter("left", maxf(0.0, 1.0 - _beam_k / BEAM_CHARGE))
		_beam_snd.global_position = mouth
		if _beam_k >= BEAM_CHARGE:
			_beam = "fire"
			_beam_k = 0.0
			_beam_v = BEAM_CHASE0
			_beam_hit = 0.0
			_beam_hits = 0
			_beam_mesh.visible = true
			mat.set_shader_parameter("burning", true)
			# The report comes from the jaw. The sustained burn follows
			# the actual first surface struck, even when cover intercepts it.
			Sfx.play_3d(self, mouth, "fortress_ignite", 4.0, 1.0, 48.0)
			_beam_snd.stop()
			Build.props(_beam_snd, {
				stream = Sfx._stream("fortress_beam"), unit_size = 8.0, max_distance = 120.0,
				volume_db = -1.0, max_db = -1.0, pitch_scale = 1.0,
				bus = Sfx._room_bus(get_tree().current_scene, "fortress_beam"),
			})
			_beam_snd.global_position = _beam_at + _beam_n * .18
			_beam_snd.play()
		return
	# it runs straight at where you are now, gathering speed
	_beam_v = minf(BEAM_CHASE, _beam_v + BEAM_ACCEL * delta)
	var to := Vector2(p.x - _beam_aim.x, p.z - _beam_aim.z)
	var dist := to.length()
	if dist > 0.001:
		var k := minf(_beam_v * delta, dist) / dist
		_beam_aim.x += to.x * k
		_beam_aim.z += to.y * k
	_beam_aim.y = _beam_floor
	_beam_burn_point(mouth)
	_place_mark()
	var g := _beam_at
	_beam_mesh.global_transform = Transform3D(Basis.looking_at(g - mouth, Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5), (mouth + g) * 0.5)
	_beam_mesh.scale = Vector3(1.0 + 0.15 * sin(_t * 50.0), mouth.distance_to(g), 1.0 + 0.15 * sin(_t * 50.0))
	_beam_glow.global_position = g + _beam_n
	_beam_snd.global_position = g + _beam_n * .18
	_beam_snd.max_db = -1.0 - 25.0 * smoothstep(BEAM_FIRE - .09, BEAM_FIRE, _beam_k)
	_beam_glow.light_energy = 5.0 + 1.5 * sin(_t * 37.0)
	_wake_drop(g, _beam_n)
	_beam_hit -= delta
	if _beam_hit <= 0.0:
		_beam_hit = 0.1
		var d := p - g
		if Vector2(d.x, d.z).length() < BEAM_HALF and absf(d.y) < 3.0 and _player.has_method("take_damage") and _beam_reaches(g):
			_beam_hits += 1
			if _beam_hits <= BEAM_HITS:
				_player.call("take_damage", BEAM_HIT, g, self)
		Fx.impact(get_tree().current_scene, g, _beam_n, Color(1.0, 0.45, 0.12), 1.26, false, false)
		_boil-=.1
		if _boil<=0.0:
			_boil=.24
			Strike.plume(get_tree().current_scene,g,_beam_n,Color(.45,.38,.33,.38),1.1,3.9,.43,5)
	if _beam_k >= BEAM_FIRE:
		Sfx.play_3d(self, g, "fortress_vent", 0.0, 1.0, 9.0)
		_stop_beam()

# Where it burns: the first solid thing on the line from its mouth through the
# point it is running you down with. A roof over you, a wall, a hut takes it
# before you do. (Its own drones, the soldiers and you are not in its way.)
func _beam_burn_point(mouth: Vector3) -> void:
	var dir := _beam_aim - mouth
	var q := PhysicsRayQueryParameters3D.create(mouth, mouth + dir * (1.0 + 30.0 / maxf(dir.length(), 1.0)), 1)
	var ex: Array[RID] = [get_rid()]
	if _player is CollisionObject3D:
		ex.append((_player as CollisionObject3D).get_rid())
	var space := get_world_3d().direct_space_state
	for i in 3:
		q.exclude = ex
		var h := space.intersect_ray(q)
		if h.is_empty():
			break
		var col: Object = h["collider"]
		if col is CharacterBody3D or (col is Node and (col as Node).is_in_group("bot_part")):
			ex.append((col as CollisionObject3D).get_rid())
			continue
		_beam_at = h["position"]
		_beam_n = h["normal"] if (h["normal"] as Vector3).length() > 0.1 else Vector3.UP
		return
	_beam_at = _beam_aim
	_beam_n = Vector3.UP

# Nothing solid between where it burns and you: under a roof or behind a wall
# beside the burning point, it does not reach you.
func _beam_reaches(g: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(g + _beam_n * 0.4, _player.global_position + Vector3(0.0, 1.0, 0.0), 1)
	q.exclude = [get_rid(), (_player as CollisionObject3D).get_rid()] if _player is CollisionObject3D else [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

# A basis whose Y is the face's normal (a disc laid flat on it).
func _flat_on(n: Vector3) -> Basis:
	return Basis() if n.y > 0.999 else Basis(Quaternion(Vector3.UP, n.normalized()))

func _place_mark() -> void:
	if _beam_mark != null and is_instance_valid(_beam_mark):
		_beam_mark.global_transform = Transform3D(_flat_on(_beam_n), _beam_at + _beam_n * 0.05)

# The wake: a patch of hot ground each WAKE_GAP it runs (held hot while it
# sits on you), each cooling away over WAKE_LIFE.
func _wake_drop(g: Vector3, n: Vector3) -> void:
	if g.distance_to(_wake_last) < WAKE_GAP:
		_wake_age[(_wake_i + WAKE_N - 1) % WAKE_N] = 0.0
		_wake_live = true
		return
	_wake_last = g
	_wake_age[_wake_i] = 0.0
	_wake_xf[_wake_i] = Transform3D(_flat_on(n), g + n * 0.04)
	_wake_i = (_wake_i + 1) % WAKE_N
	_wake_live = true

func _wake_tick(delta: float) -> void:
	if not _wake_live:
		return
	_wake_live = false
	for i in WAKE_N:
		var a := _wake_age[i]
		if a < 0.0:
			continue
		a += delta
		if a >= WAKE_LIFE:
			_wake_age[i] = -1.0
			_wake.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
			continue
		_wake_age[i] = a
		_wake_live = true
		var u := a / WAKE_LIFE
		var xf: Transform3D = _wake_xf[i]
		_wake.set_instance_transform(i, Transform3D(xf.basis * Basis.from_scale(Vector3(1.0 - 0.35 * u, 1.0, 1.0 - 0.35 * u)), xf.origin))
		_wake.set_instance_color(i, Color(1.0, 1.0, 1.0, (1.0 - u) * (1.0 - u)))

func _stop_beam() -> void:
	_beam = "idle"
	_beam_mesh.visible = false
	_beam_glow.light_energy = 0.0
	_mouth_mat.emission_energy_multiplier = 0.6
	_wake_last = Vector3.INF
	if _beam_mark != null and is_instance_valid(_beam_mark):
		_beam_mark.queue_free()
	_beam_mark = null
	if _beam_snd != null and is_instance_valid(_beam_snd):
		_beam_snd.queue_free()
	_beam_snd = null
	create_tween().tween_property(_jaw, "rotation:x", deg_to_rad(4.0), 0.8)

func _mouth() -> Vector3:
	return _head.to_global(Vector3(0.0, -1.2, 2.6))

# ---- burning wreckage shaken off it (LAST STAND) ----
func _drop_debris() -> void:
	var from := to_global(Vector3(randf_range(-10.0, 10.0), -2.0, randf_range(-12.0, 12.0)))
	var tpos := _ground(from + Vector3(_vel.x, 0.0, _vel.z) * 1.0)
	if tpos.distance_to(_player.global_position) > 30.0:
		return
	_strike(tpos, "debris", 1.5, 0.65, 3.2, from)

# The deck guns throw the same hot round in volleys. Build its two
# surfaces once, with a dark nose below a bright tracer at the base.
var _round_mesh: ArrayMesh

func _shell_mesh() -> ArrayMesh:
	if _round_mesh:
		return _round_mesh
	var steel := Art.surface()
	Art.shell(steel, [[-.96,.045,.045,0],[-.78,.16,.16,0],[-.43,.292,.292,0],
		[-.19,.33,.33,0],[.47,.33,.33,0],[.52,.35,.35,0],[.67,.35,.35,0],
		[.69,.31,.31,0],[.78,.31,.31,0]], 1.0, 12)
	steel.index()
	_round_mesh = steel.commit()
	_round_mesh.surface_set_material(0, _plain(Color("4a433a"), .54, .62))
	var tracer := Art.surface()
	Art.shell(tracer, [[.33,.34,.34,0],[.48,.34,.34,0]], 1.0, 12)
	Art.shell(tracer, [[.77,.24,.24,0],[.89,.22,.22,0],[1.24,.056,.056,0]], 1.0, 12)
	tracer.index()
	tracer.commit(_round_mesh)
	_round_mesh.surface_set_material(1, _glow_mat(Color(1.0, .4, .09), 4.0))
	return _round_mesh

# ---- every strike: a warning ring on the ground, the thing falling, the blast
func _strike(tpos: Vector3, kind: String, warn: float, power: float, reach: float, from: Vector3) -> void:
	var scene := get_tree().current_scene
	var game := get_tree().get_first_node_in_group("game")
	if scene == null or game == null:
		return
	var mark := Strike.zone(scene, tpos, reach)
	mark.create_tween().tween_property(mark.mesh.surface_get_material(0), "shader_parameter/left", 0.0, warn)
	# the thing coming down
	var body := MeshInstance3D.new()
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var start := tpos + Vector3(0.0, 34.0, 0.0)
	var burn: Array = []
	var report := "explosion"
	match kind:
		"bomb":
			var bm := CapsuleMesh.new()
			Build.props(bm, {radius = 0.32, height = 1.5, material = _plain(Color(0.12, 0.13, 0.11), 0.6, 0.4)})
			body.mesh = bm
			start = from
		"debris":
			var dm := BoxMesh.new()
			dm.size = Vector3(randf_range(1.2, 2.4), randf_range(0.6, 1.4), randf_range(1.2, 2.6))
			dm.material = _plain(Color(0.2, 0.19, 0.18), 0.9, 0.4)
			body.mesh = dm
			start = from
			burn = _fire_fx(body, Vector3.ZERO, 0.8)
		"missile":
			report = "fortress_missile"
			Sfx.play_3d(self, from, "fortress_rack", 0.0, randf_range(.93, 1.06), 38.0)
			var mi := CapsuleMesh.new()
			Build.props(mi, {radius = 0.25, height = 1.8, material = _plain(Color(0.55, 0.55, 0.52), 0.5, 0.5)})
			body.mesh = mi
			start = from
			var trail := CPUParticles3D.new()
			Build.props(trail, {
				mesh = Fx._sprite("bh_smoke", "smoke", false, true), amount = 30, lifetime = 1.0,
				local_coords = false, gravity = Vector3(0.0, 0.5, 0.0), scale_amount_min = 0.5,
				scale_amount_max = 0.9, scale_amount_curve = Fx._curve([Vector2(0.0, 0.5), Vector2(1.0, 2.0)]),
				color_ramp = Fx._ramp([[0.0, Color(0.75, 0.72, 0.68, 0.6)], [1.0, Color(0.6, 0.6, 0.6, 0.0)]]),
				cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			})
			body.add_child(trail)
			var glow := MeshInstance3D.new()
			var gq := QuadMesh.new()
			gq.size = Vector2(0.9, 0.9)
			gq.material = _flash_mat()
			glow.mesh = gq
			glow.position = Vector3(0.0, -0.9, 0.0)
			body.add_child(glow)
		"shell":
			report = "fortress_shell"
			body.mesh = _shell_mesh()
	scene.add_child(body)
	body.global_position = start
	# Only the first, aimed shell whistles. The rest bracket it 120 ms apart.
	if kind == "shell" and is_equal_approx(warn, SHELL_WARN):
		var incoming := body.create_tween()
		incoming.tween_interval(maxf(0.0, warn - .67))
		incoming.tween_callback(Sfx.play_3d.bind(scene, tpos + Vector3.UP * 3.5, "fortress_incoming", 0.0, 1.0, 13.0))
	if not burn.is_empty():
		_light_fire(burn)       # lit once it is in the world: lit before, it costs a whole frame
	var tw := body.create_tween()
	if kind == "missile":
		var apex := (start + tpos) * 0.5 + Vector3(0.0, 14.0 + start.distance_to(tpos) * 0.15, 0.0)
		tw.tween_method(func(u: float) -> void:
			var p := start.lerp(apex, u).lerp(apex.lerp(tpos, u), u)
			var ahead := start.lerp(apex, minf(u + 0.02, 1.0)).lerp(apex.lerp(tpos, minf(u + 0.02, 1.0)), minf(u + 0.02, 1.0))
			body.global_position = p
			if ahead.distance_to(p) > 0.001:
				body.global_transform.basis = Basis.looking_at(ahead - p, Vector3.UP) * Basis(Vector3.RIGHT, -PI * 0.5),
			0.0, 1.0, warn).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	else:
		tw.tween_property(body, "global_position", tpos, warn).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if kind == "debris":
			tw.parallel().tween_property(body, "rotation", Vector3(randf_range(-6.0, 6.0), randf_range(-6.0, 6.0), randf_range(-6.0, 6.0)), warn)
		elif kind == "bomb":
			Sfx.play_3d(body, start, "whistle", -2.0, randf_range(0.85, 1.0))
	tw.tween_callback(Callable(game, "artillery_impact").bind(tpos, power, reach, Color(1.0, .55, .18), 1.0, report))
	tw.tween_callback(Strike.ground.bind(scene,tpos,Color(.55,.49,.42,.35),minf(1.3,power)))
	tw.tween_callback(mark.queue_free)
	tw.tween_callback(body.queue_free)

# The ground under a point (or the point itself, over the void).
func _ground(at: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0.0, 6.0, 0.0), at + Vector3(0.0, -40.0, 0.0))
	q.exclude = [get_rid(), (_player as CollisionObject3D).get_rid()] if _player is CollisionObject3D else [get_rid()]
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return (h.position as Vector3) if not h.is_empty() else at

# ---- the living machine: fans, radar, lights, the head, the guns ----
func _animate(delta: float) -> void:
	for e: Dictionary in _engines:
		if e["alive"]:
			(e["rotor"] as Node3D).rotation.y += float(e["spin"]) * delta
	_radar.rotation.y += 0.9 * delta
	var blink := fmod(_t, 1.2) < 0.15
	for i in _navs.size():
		_navs[i].visible = blink if i < 2 else fmod(_t + 0.6, 1.0) < 0.08
	# the head turns to watch you
	if _state != "dying" and not _headless:
		_head.rotation -= _reel          # (knocked off its aim: taken off before it aims again)
		var lp := to_local(_player.global_position + Vector3(0.0, 1.5, 0.0)) - _head.position
		var want_yaw := clampf(atan2(lp.x, lp.z), deg_to_rad(-50.0), deg_to_rad(50.0))
		var want_pitch := clampf(atan2(-lp.y, Vector2(lp.x, lp.z).length()), deg_to_rad(-5.0), deg_to_rad(58.0))
		var k := 1.0 - exp(-2.0 * delta)
		_head.rotation.y = lerp_angle(_head.rotation.y, want_yaw, k)
		_head.rotation.x = lerp_angle(_head.rotation.x, want_pitch, k)
		_reel_v += (-_reel * 38.0 - _reel_v * 4.5) * delta
		_reel += _reel_v * delta
		_head.rotation += _reel
	if not _headless:
		var heat:=smoothstep(0.08,0.55,_jaw.rotation.x)
		for j in _louvers.size():
			_louvers[j].rotation.y=(1 if j<4 else -1)*heat*(.54+.11*(j%4))
		_head_shape.transform = Transform3D(_head.transform.basis.orthonormalized(), _head.position)   # (the shape itself is sized up)
	if _state == "fight" or _state == "trans":
		_eye_mat.emission_energy_multiplier = (4.0 + float(_stage) * 2.5) * (0.85 + 0.15 * sin(_t * (3.0 + float(_stage) * 3.0)))
	# the deck guns settle back after a salvo, and lay on you
	for c: Dictionary in _cannons:
		c["kick"] = maxf(0.0, float(c["kick"]) - delta * 2.5)
		var barrel: Node3D = c["barrel"]
		var kick:=float(c["kick"])
		barrel.position.z=.9-.88*kick*kick+.072*sin(TAU*kick)*kick
		var yaw: Node3D = c["yaw"]
		var d := yaw.global_transform.basis.inverse() * (_player.global_position - yaw.global_position)
		yaw.rotation.y = lerp_angle(yaw.rotation.y, yaw.rotation.y + atan2(d.x, d.z), 1.0 - exp(-1.2 * delta))
	# the searchlights hunt round you
	for i in _searchlights.size():
		var s := _searchlights[i]
		var wander := Vector3(sin(_t * (0.7 + 0.2 * float(i)) + float(i) * 2.0) * 7.0, 0.0, cos(_t * (0.53 + 0.15 * float(i))) * 7.0)
		var aim := _player.global_position + wander
		if s.global_position.distance_to(aim) > 1.0:
			s.look_at(aim, Vector3.UP)
	if _stage >= 2:
		_keel_light.light_energy = 1.0 + 0.6 * absf(sin(_t * 9.0)) * (1.0 if fmod(_t, 0.9) < 0.6 else 0.2)
	if _drone_snd != null:
		_drone_snd.pitch_scale = 1.0 - 0.06 * float(_stage) + (0.04 * sin(_t * 7.0) if _stage == 2 else 0.0)

# ============================ DAMAGE AND DEATH ============================

func is_head_point(point: Vector3) -> bool:
	if _dead or point == Vector3.ZERO:
		return false
	var l := _head.to_local(point)
	return absf(l.x) < 3.1 and absf(l.y) < 2.5 and absf(l.z) < 2.7

func take_damage(amount: float, point: Vector3) -> void:
	if _dead or _state != "fight":
		return
	var head := is_head_point(point)
	if head:
		amount *= HEADSHOT * Main.head_mult()    # between the eyes, as the soldiers take one
		get_tree().call_group("game", "note_headshot")
	# EXECUTIONER, on every life against that life's own bar: at III a headshot
	# under 25% takes the whole bar, and on it comes into its next life (or dies)
	amount *= Main.mark_mult(self)   # SUNDER: struck by the anti-tank rifle in the last 30 s (main.gd)
	amount = Main.execute(amount, _hp, LIFE_HP[_stage], true, head)
	# a round into a ball turret wears that turret down too
	if point != Vector3.ZERO:
		for tu: Dictionary in _turrets:
			if tu["alive"] and (tu["yaw"] as Node3D).global_position.distance_to(point) < 1.6:
				tu["hp"] = float(tu["hp"]) - amount
				if float(tu["hp"]) <= 0.0:
					_kill_turret(tu)
				break
		if _spark_t <= 0.0:
			_spark_t = 0.05
			Fx.impact(get_tree().current_scene, point, (_player.global_position - point).normalized() if _player != null else Vector3.UP, Color(1.0, 0.7, 0.35), 1.2, false, false)
	Main.dealt(amount, _hp)
	_hp -= amount
	get_tree().call_group("game", "boss_hp", clampf(_hp / float(LIFE_HP[_stage]), 0.0, 1.0))
	if _hp <= 0.0:
		if _stage < 2:
			_next_stage()
		elif Main.scenes() and not Main.act_two():
			_begin_beaten()        # (Egret has its scene first: it hangs in the sky, below)
		else:
			_begin_death()

func _kill_turret(tu: Dictionary) -> void:
	tu["alive"] = false
	tu["left"] = 0
	var cs: CollisionShape3D = tu["shape"]
	cs.set_deferred("disabled", true)
	var yaw: Node3D = tu["yaw"]
	var at := yaw.global_position
	Fx.explosion(get_tree().current_scene, at, 1.6)
	Sfx.play_3d(self, at, "explosion", 4.0, 0.9)
	(tu["pitch"] as Node3D).rotation = Vector3(deg_to_rad(70.0), 0.0, deg_to_rad(25.0))   # slumped, dead
	var f := _fire_fx(yaw, Vector3.ZERO, 0.7)
	_light_fire(f)
	tu["fx"] = f

# One life gone: it burns, sheds what it sheds, and comes on again worse.
func _next_stage() -> void:
	_stage += 1
	_state = "trans"
	_trans_t = 0.0
	_hp = 0.0
	if _beam != "idle":
		_stop_beam()
	if _mode == "run":
		_end_run()
	for tu: Dictionary in _turrets:
		tu["left"] = 0
	var scene := get_tree().current_scene
	# a run of blasts down the hull
	for i in 7:
		get_tree().create_timer(float(i) * 0.22, false).timeout.connect(func() -> void:
			if is_instance_valid(self):
				var p := to_global(Vector3(randf_range(-6.0, 6.0), randf_range(-2.0, 4.0), randf_range(-14.0, 16.0)))
				Fx.explosion(get_tree().current_scene, p, randf_range(1.6, 2.6))
				Sfx.play_3d(self, p, "explosion", 5.0, randf_range(0.6, 0.85)))
	if _player != null and _player.has_method("add_shake"):
		_player.call("add_shake", 0.3)
	if _stage == 1:
		# BROADSIDE: the flank armour blown away, the forward port fan alight
		for pl: Node3D in _plates:
			var xf := pl.global_transform
			remove_child(pl)
			scene.add_child(pl)
			pl.global_transform = xf
			var side := 1.0 if (pl.global_position - global_position).dot(global_transform.basis.x) >= 0.0 else -1.0
			var drop := pl.create_tween().set_parallel(true)
			drop.tween_property(pl, "global_position", pl.global_position + global_transform.basis.x * side * 9.0 + Vector3(0.0, -45.0, 0.0), 3.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			drop.tween_property(pl, "rotation", pl.rotation + Vector3(randf_range(-1.5, 1.5), randf_range(-1.0, 1.0), side * 2.5), 3.2)
			drop.chain().tween_callback(pl.queue_free)
		_wound_engine(0, false)
		for i in 3:
			_light_fire(_fires[i])
	else:
		# LAST STAND: the aft starboard fan torn off and falling, the hull alight end to end
		_wound_engine(3, true)
		for f: Array in _fires:
			_light_fire(f)
	Sfx.play_3d(self, global_position, "fortress_horn", 9.0, 0.82 if _stage == 2 else 0.9)
	if _stage == 2:
		get_tree().call_group("game", "claim_music", THEME_HOT)
	get_tree().call_group("game", "boss_bar_init", NAMES[_stage])
	get_tree().call_group("game", "boss_hp", 0.0)
	var fill := create_tween()
	fill.tween_interval(0.8)
	fill.tween_method(func(v: float) -> void: get_tree().call_group("game", "boss_hp", v), 0.0, 1.0, TRANSITION - 1.2)

func _wound_engine(i: int, tear_off: bool) -> void:
	var e: Dictionary = _engines[i]
	var pivot: Node3D = e["pivot"]
	var at := pivot.global_position
	Fx.explosion(get_tree().current_scene, at, 3.0)
	Sfx.play_3d(self, at, "explosion", 7.0, 0.5)
	(e["glow"] as MeshInstance3D).visible = false
	if not tear_off:
		e["spin"] = 2.2                                   # it limps on, burning
		_light_fire(e["fx"])
		pivot.rotation = Vector3(deg_to_rad(9.0), 0.0, deg_to_rad(-7.0))
		return
	e["alive"] = false
	for c in get_children():
		if c is CollisionShape3D and c.has_meta("engine") and (c as CollisionShape3D).position.distance_to(ENGINE_AT[i]) < 0.1:
			(c as CollisionShape3D).set_deferred("disabled", true)
	var xf := pivot.global_transform
	remove_child(pivot)
	var scene := get_tree().current_scene
	scene.add_child(pivot)
	pivot.global_transform = xf
	_light_fire(e["fx"])
	var land := _ground(pivot.global_position + Vector3(_vel.x, 0.0, _vel.z) * 2.0)
	var tw := pivot.create_tween().set_parallel(true)
	tw.tween_property(pivot, "global_position", land, 2.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(pivot, "rotation", pivot.rotation + Vector3(2.2, 1.0, 3.1), 2.4)
	var game := get_tree().get_first_node_in_group("game")
	if game != null:
		tw.chain().tween_callback(Callable(game, "artillery_impact").bind(land, 1.2, 7.0))
	tw.chain().tween_callback(pivot.queue_free)

# The last life gone: the fires chain along the hull, it noses over and falls
# out of the sky, and goes up where it hits. `quiet`: Egret's scene lets it
# fall (fall): no horn, it noses over at once, and away from you.
func _begin_death(quiet := false) -> void:
	_state = "dying"
	_dead = true
	_die_t = 1.6 if quiet else 0.0
	if _beam != "idle":
		_stop_beam()
	for door: Node3D in _bay:
		create_tween().tween_property(door, "rotation:z", 0.0, 1.0)
	for e: Dictionary in _engines:
		e["spin"] = float(e["spin"]) * 0.5
	get_tree().call_group("game", "flash_hitmarker", true)
	if not quiet:
		Sfx.play_3d(self, global_position, "fortress_horn", 10.0, 0.62)
	if _player != null and _player.has_method("add_shake"):
		_player.call("add_shake", 0.35)
	# fall outward, away from the fight (or from you)
	var out := global_position - (_player.global_position if quiet and _player != null else _center)
	out.y = 0.0
	if out.length() < 1.0:
		out = Vector3(sin(_yaw), 0.0, cos(_yaw))
	_run_dir = out.normalized()

func _death(delta: float) -> void:
	_die_t += delta
	if randf() < delta * 4.0:
		var p := to_global(Vector3(randf_range(-10.0, 10.0), randf_range(-3.0, 5.0), randf_range(-15.0, 17.0)))
		Fx.explosion(get_tree().current_scene, p, randf_range(1.4, 2.8))
		Sfx.play_3d(self, p, "explosion", 5.0, randf_range(0.55, 0.85))
	for e: Dictionary in _engines:
		e["spin"] = maxf(0.0, float(e["spin"]) - 1.5 * delta)
		if e["alive"]:
			(e["rotor"] as Node3D).rotation.y += float(e["spin"]) * delta
	if not _headless:
		_eye_mat.emission_energy_multiplier = maxf(0.0, 9.0 - _die_t * 3.0) * (1.0 if randf() > 0.2 else 0.1)
	_keel_light.light_energy = 1.4 * (1.0 if randf() > 0.4 else 0.0) * maxf(0.0, 1.0 - _die_t / 3.0)
	if _die_t < 2.2:
		_vel = _vel.lerp(_run_dir * 4.0, 1.0 - exp(-1.0 * delta))
		global_position += _vel * delta
		return
	# over it goes
	_vel += Vector3(0.0, -9.0, 0.0) * delta
	_vel = _vel.lerp(Vector3(_run_dir.x * 9.0, _vel.y, _run_dir.z * 9.0), 1.0 - exp(-1.0 * delta))
	global_position += _vel * delta
	_yaw = lerp_angle(_yaw, atan2(_run_dir.x, _run_dir.z), 1.0 - exp(-0.8 * delta))
	rotation = Vector3(lerpf(rotation.x, deg_to_rad(30.0), 1.0 - exp(-0.8 * delta)), _yaw, lerpf(rotation.z, deg_to_rad(28.0), 1.0 - exp(-0.6 * delta)))
	# down until the hull meets the ground (or, over the void, until it is well under the fight)
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3(0.0, -6.0, 0.0) + _vel * 0.15)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		_crash(hit.position)
	elif global_position.y < _anchor.y - 60.0 or _die_t > 12.0:
		_crash(global_position)

func _crash(at: Vector3) -> void:
	set_physics_process(false)
	var scene := get_tree().current_scene
	for i in 6:
		var p := at + Vector3(randf_range(-12.0, 12.0), randf_range(0.0, 4.0), randf_range(-12.0, 12.0))
		Fx.explosion(scene, p, randf_range(3.0, 5.0))
	Fx.explosion(scene, at + Vector3(0.0, 2.0, 0.0), 7.0)
	Sfx.play_3d(self, at, "explosion", 9.0, 0.55)
	var game := get_tree().get_first_node_in_group("game")
	if game != null:
		game.call("artillery_impact", at, 0.8, 11.0)
	if _player != null and _player.has_method("add_shake"):
		_player.call("add_shake", clampf(1.0 - _player.global_position.distance_to(at) / 120.0, 0.25, 1.0) * 0.6)
	get_tree().call_group("game", "stop_music")      # the boom, then quiet
	if Main.act_two():
		get_tree().call_group("game", "boss_defeat_scene", "behemoth", 2.0)   # (ACT II has no scene in the sky: it falls, then they talk)
	get_tree().call_group("game", "on_boss_killed")
	queue_free()

# ============================ BEATEN (THE STORY) ============================
# Egret's defeat scene (2026-12-07, asked for: "for after he hits zero hp,
# instead of blowing up, he should pause in the sky"). In the story its last
# life's end does not bring it down: it stops dead in the air, burning, comes
# round to face you and holds (_hang), its head still on you, and main plays
# the scene (egret_beaten, egretend.gd). The scene knocks the head about with
# THE RAIN's icicles (reel), takes it off at the neck (behead: it falls on its
# own and stays where it lands, burning) and at last lets the hull fall
# (fall: the old death, without the horn), which goes up where it hits and
# ends the fight as it always did (_crash, on_boss_killed).
const HANG_OFF := 44.0             # how far off you (flat) it comes to hold: its face to you, its head about 23 m off
const HANG_TURN := 0.32            # rad/s it comes round to you
const HANG_SAG := 1.5              # how far it settles under the height it fought at
var _headless := false
var _head_down := false            # (the head, off, has landed)
var _reel := Vector3.ZERO          # the head knocked off its aim, springing back (_animate)
var _reel_v := Vector3.ZERO
var _flick := 0.0                  # its eyes failing after a blow
var _eyes_hit := 0                 # icicles through its eyes (pierce_eye): at two they are out
var _head_v := Vector3.ZERO        # the head, off, falling
var _head_spin := Vector3.ZERO
var _hang_dir := Vector3.ZERO      # where the scene wants it held, off you (flat: hang_at), and how far
var _hang_off := HANG_OFF
var _hang_y := -INF

func _begin_beaten() -> void:
	_state = "beaten"
	_dead = true
	_die_t = 0.0
	_mode = "orbit"
	if _beam != "idle":
		_stop_beam()
	for door: Node3D in _bay:
		create_tween().tween_property(door, "rotation:z", 0.0, 1.0)
	for e: Dictionary in _engines:
		e["spin"] = float(e["spin"]) * 0.5
	get_tree().call_group("game", "flash_hitmarker", true)
	Sfx.play_3d(self, global_position, "fortress_horn", 6.0, 0.5)     # (a groan, not its horn)
	if _player != null and _player.has_method("add_shake"):
		_player.call("add_shake", 0.3)
	get_tree().call_group("game", "egret_beaten", self)

# Dead in the air: it slows to a stop, comes round to face you at HANG_OFF,
# settles a little, lists, and burns.
func _hang(delta: float) -> void:
	_die_t += delta
	var flat := Vector3(_player.global_position.x - global_position.x, 0.0, _player.global_position.z - global_position.z)
	var want := _hang_target()
	want.y += sin(_t * 0.5) * 0.5
	var far := not settled()
	_vel = _vel.lerp(((want - global_position) * 0.45).limit_length(14.0 if far else 6.0), 1.0 - exp(-(1.2 if far else 0.8) * delta))
	global_position += _vel * delta
	if flat.length() > 1.0:
		var turn := HANG_TURN * (2.0 if far else 1.0)
		_yaw += clampf(angle_difference(_yaw, atan2(flat.x, flat.z)), -turn * delta, turn * delta)
	rotation = Vector3(deg_to_rad(2.0 + sin(_t * 0.4) * 1.2), _yaw, deg_to_rad(float(LIST[2]) + sin(_t * 0.6) * 1.5))
	for e: Dictionary in _engines:
		e["spin"] = maxf(float(e["spin"]) * 0.4, float(e["spin"]) - 0.3 * delta)
	# a blast somewhere on it now and then
	if randf() < delta * 0.9:
		var p := to_global(Vector3(randf_range(-10.0, 10.0), randf_range(-3.0, 5.0), randf_range(-15.0, 12.0)))
		Fx.explosion(get_tree().current_scene, p, randf_range(0.8, 1.6))
		Sfx.play_3d(self, p, "explosion", 0.0, randf_range(0.7, 0.95))
	_flick = maxf(0.0, _flick - delta)
	if not _headless and _eyes_hit < 2:
		_eye_mat.emission_energy_multiplier = 4.5 * (0.85 + 0.15 * sin(_t * 2.0)) * (0.08 if _flick > 0.0 and randf() < 0.6 else 1.0)
	_keel_light.light_energy = 1.1 * (1.0 if randf() > 0.2 else 0.3)

# Where it holds: off you along `_hang_dir` (the scene's choice, hang_at: a
# bearing you can see its head from), or along where it was when it stopped.
func _hang_target() -> Vector3:
	var dir := _hang_dir
	if dir == Vector3.ZERO:
		dir = Vector3(global_position.x - _player.global_position.x, 0.0, global_position.z - _player.global_position.z)
		dir = dir.normalized() if dir.length() > 0.5 else Vector3.FORWARD
	var at := _player.global_position + dir * _hang_off
	at.y = _hang_y if _hang_y > -INF else hang_y()
	return at

func hang_y() -> float:
	return _anchor.y + float(ALT_UP[2]) - HANG_SAG

func hang_at(dir: Vector3, off: float, y: float) -> void:
	_hang_dir = dir
	_hang_off = off
	_hang_y = y

# Room for all of it, held at `at` and turned to `face`: nothing of the map in
# a box round the hull, its wings, its fans and its head.
func fits(at: Vector3, face: Vector3) -> bool:
	var box := BoxShape3D.new()
	box.size = Vector3(32.0, 18.5, 38.0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = Transform3D(Basis(Vector3.UP, atan2(face.x - at.x, face.z - at.z)), at) * Transform3D(Basis.IDENTITY, Vector3(0.0, -2.25, 5.0))
	q.collision_mask = 1
	q.exclude = [get_rid()]
	for r in get_world_3d().direct_space_state.intersect_shape(q, 8):
		var c: Object = r.get("collider")
		if c is Node and ((c as Node).is_in_group("bots") or (c as Node).is_in_group("bot_part") or (c as Node).is_in_group("player")):
			continue
		return false
	return true

# At its place, and turned to you.
func settled() -> bool:
	var want := _hang_target()
	var flat := Vector3(_player.global_position.x - global_position.x, 0.0, _player.global_position.z - global_position.z)
	return Vector2(want.x - global_position.x, want.z - global_position.z).length() < 4.0 \
		and absf(angle_difference(_yaw, atan2(flat.x, flat.z))) < 0.15

# Where its head will be, held at `at` and turned to `face`.
static func head_when(at: Vector3, face: Vector3) -> Vector3:
	var f := Vector3(face.x - at.x, 0.0, face.z - at.z).normalized()
	return at + f * 21.6 + Vector3(0.0, -6.0, 0.0)

# Where the scene looks: its face, its neck (between the swivel and the head),
# and a point on the front of its head for an icicle to go into.
func head_point() -> Vector3:
	return _head.to_global(Vector3(0.0, 0.4, 0.8)) if is_instance_valid(_head) else global_position

func neck_point() -> Vector3:
	return to_global(Vector3(0.0, -3.5, 19.4))

func head_hit_point() -> Vector3:
	return _head.to_global(Vector3(randf_range(-2.2, 2.2), randf_range(-0.6, 2.0), randf_range(1.4, 2.4)))

func head_node() -> Node3D:
	return _head

# A blow to the head (an icicle): it is knocked off its aim (rad/s, about its
# own axes) and springs back; its eyes stutter.
func reel(kick: Vector3) -> void:
	if _headless:
		return
	_reel_v += kick
	_flick = 0.3

# An icicle through an eye (both are one light): the first sets them
# stuttering, the second puts them out, as if pierced.
func pierce_eye(at: Vector3) -> void:
	_eyes_hit += 1
	Fx.impact(get_tree().current_scene, at, (_player.global_position - at).normalized(), Color(1.0, 0.3, 0.12), 1.4, false, true)
	if _eyes_hit == 1:
		_flick = 0.9
	elif _eyes_hit == 2:
		_eyes_out()
		Sfx.play_3d(self, at, "fortress_horn", 3.0, 0.42)     # (a groan out of it)

# The eyes flare and go out. They are unshaded: the colour itself goes out
# too, or they burn on red whatever the glow.
func _eyes_out() -> void:
	var eyes := create_tween()
	eyes.tween_property(_eye_mat, "emission_energy_multiplier", 9.0, 0.05)
	eyes.tween_property(_eye_mat, "emission_energy_multiplier", 0.6, 0.2)
	eyes.tween_property(_eye_mat, "emission_energy_multiplier", 3.0, 0.07)
	eyes.tween_property(_eye_mat, "emission_energy_multiplier", 0.0, 0.3)
	create_tween().tween_property(_eye_mat, "albedo_color", Color(0.07, 0.02, 0.02), 0.3).set_delay(0.2)

# The head off at the neck (`push`: the way the cut went). It falls on its own,
# tumbling, and stays where it lands; the stump burns.
func behead(push: Vector3) -> void:
	if _headless:
		return
	_headless = true
	_head_shape.set_deferred("disabled", true)
	var scene := get_tree().current_scene
	var neck := neck_point()
	var xf := _head.global_transform
	remove_child(_head)
	scene.add_child(_head)
	_head.global_transform = xf
	var away := Vector3(xf.origin.x - _player.global_position.x, 0.0, xf.origin.z - _player.global_position.z).normalized()
	_head_v = _vel * 0.5 + push.normalized() * 3.0 + away * 2.5 + Vector3(0.0, 1.5, 0.0)     # (off the cut, and away from you)
	_head_spin = Vector3(randf_range(0.6, 1.2) * (1.0 if randf() < 0.5 else -1.0), randf_range(-0.8, 0.8), randf_range(0.8, 1.4) * signf(push.x + 0.01))
	if _eyes_hit < 2:
		_eyes_out()
	create_tween().tween_property(_mouth_mat, "emission_energy_multiplier", 0.0, 1.2)
	create_tween().tween_property(_mouth_mat, "albedo_color", Color(0.06, 0.03, 0.02), 1.2)
	Fx.explosion(scene, neck, 1.8)
	Fx.impact(scene, neck, push.normalized(), Color(1.0, 0.7, 0.35), 2.5, false, true)
	Sfx.play_3d(self, neck, "explosion", 6.0, 0.8)
	_light_fire(_fire_fx(self, to_local(neck), 1.4))
	if _player != null and _player.has_method("add_shake"):
		_player.call("add_shake", 0.45)

func _head_tick(delta: float) -> void:
	if not is_instance_valid(_head):
		_head_down = true
		return
	_head_v += Vector3(0.0, -12.0, 0.0) * delta
	var from := _head.global_position
	var to := from + _head_v * delta
	_head.global_position = to
	_head.rotation += _head_spin * delta
	var q := PhysicsRayQueryParameters3D.create(from, to + Vector3(0.0, -2.6, 0.0), 1)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		_head_down = true
		var g: Vector3 = hit.position
		_head.global_position = g + Vector3(0.0, 2.2, 0.0)
		_head.rotation = Vector3(_head.rotation.x * 0.3 + 0.35, _head.rotation.y, _head.rotation.z * 0.3 + 0.25)
		var scene := get_tree().current_scene
		Fx.explosion(scene, g + Vector3(0.0, 1.0, 0.0), 1.6)
		Sfx.play_3d(self, g, "explosion", 7.0, 0.6)
		_light_fire(_fire_fx(_head, Vector3(0.0, 1.5, -1.0), 0.9))
		if _player != null and _player.has_method("add_shake"):
			_player.call("add_shake", clampf(1.0 - _player.global_position.distance_to(g) / 80.0, 0.15, 1.0) * 0.5)
	elif to.y < _anchor.y - 120.0:
		_head_down = true             # (off the edge of the world: let it go)

# Let it fall now (the scene's end; or at once, wherever there is no scene).
func fall() -> void:
	if _state == "beaten":
		_begin_death(true)
