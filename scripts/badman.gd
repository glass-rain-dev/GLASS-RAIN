extends CharacterBody3D
# BOSS: THE BAD MAN — a wrong thing wearing the dark. When he arrives, the whole
# map drowns in black fog. He stands somewhere in it, perfectly still, already
# facing you: an all-white smiley face floating in the black, nothing else.
# Wound him and he comes at you — but a charge you provoked by finding him and
# shooting him first is the lesser one: slower, dimmer, lower-voiced, lighter
# hitting, and slow enough to swat. Come within TRIGGER_RANGE of him and he
# comes for you, the full charge; short of it he only stands there and laughs.
# Strike him as he stands and the flurry is on you at once, at full strength
# (only a blow into a charge or a flurry stuns him). Leave him alone for CALM_LIMIT, though, and a toll
# sounds and you get the real thing: too fast to outrun, no windup, no warning
# past the shriek of the charge itself, every strike landing twice as hard, and
# it never gives up — he keeps coming until he reaches you (falling in a pit or
# wedging only relocates him, still coming; 20 s of failure teleports him in
# close). Your one answer is a MELEE that lands on him. Time it as he closes and
# the charge collapses: he is stunned where he stands, crying out in despair,
# for three seconds that he takes 30% more damage in (the swat itself three
# times), and then he flees back into the dark. Miss the moment and the flurry
# is on you: three strikes, each wrenching your eyes into his face, and between
# them he rushes round you to come in from another side. But what you can hit
# of him stays where the last strike came from, at your face wherever you step,
# so a blow swung straight back into it still breaks him, even mid-rush. The
# garrison keeps trickling in while he plays. Keep finding him. At half his
# health his grin turns over and he comes for you three times running, a blow
# on each sending him off to come again; then the toll comes twice as soon.

const Sfx = preload("res://scripts/sfx.gd")
const Main = preload("res://scripts/main.gd")
const Cutscene = preload("res://scripts/cutscene.gd")
const Build = preload("res://scripts/build.gd")
const TagYou = preload("res://scripts/tagyou.gd")
const Hitbox = preload("res://scripts/hitbox.gd")
const Ben = preload("res://scripts/ben.gd")

const MAX_HP := 6864.0          # (30% up from 2640, then doubled 2026-11-03: he died far too fast)
const HEADSHOT := 1.5          # a round in the face, as the soldiers take one
const CHARGE_SPEED := 49.5     # the real charge: you cannot outrun this, and can barely read it (15% up from 43)
const PROVOKED := 0.7          # a charge you started by shooting him: this fast, and hitting this hard.
                               # The reward for finding him first — at 30 m/s the swat window is
                               # ~45% longer, and the flurry does not take half your life.
const TRIGGER_RANGE := 5.0     # come this close to where he stands and he comes for you (9 until it was taken out; back at 7, 2026-11-17; 5 since 2026-11-29: at 7 he came round corners at you)
const FLURRY_HITS := 3
const HIT_DMG := 21.6
const HIT_GAP := 0.28
const DASH_HOLD := 0.07        # after each strike he holds in your face this long, then rushes round you to the next
const DASH_OUT := 2.6          # how far past the flurry's reach the rush swings out (less by a wall)
const DASH_TURN_MIN := 1.2     # how far round you (rad) each strike comes from the last...
const DASH_TURN_MAX := 2.5     # ...to this far
                               # tight now: at 43 m/s it's only a ~0.06 s window
const HIDE_MIN := 24.0         # new hiding spots land this far from you...
const HIDE_MAX := 46.0         # ...to this far
const CHARGE_TIMEOUT := 4.0    # missed you for this long -> gives up, vanishes
const CALM_LIMIT := 25.0       # ignore him this long and he comes to you, enraged (30 until 2026-11-05)
const ADD_CD := 3.9            # the garrison's trickle: relentless during the fight (4.5 until 2026-11-14: 15% quicker)
const ADD_WAVE := 2            # bodies per trickle
const ADD_CAP := 11
const ADD_NEAR := 24.0         # none is ever set down nearer you than this (the crowd's own nudge, main.gd _free_spawn, takes under 5 of it)...
const ADD_FAR := 50.0          # ...nor looked for further off
const ADD_AGAIN := 1.5         # nowhere to put one: tried again this much later
const GRAVITY := 26.0
const HUSH := 11               # his music track (music.gd)
# The grin, pixel by pixel: [column, row, threshold] in face-pixels from the
# centre of his mouth (mirrored where column != 0). A pixel lights once the grin
# value passes its threshold, so it grows a whole pixel at a time and never
# loses the chunky look. It is a plain pixel crescent, and it never leaves his
# face: an open mouth three pixels across at the bottom, five over that, seven
# at the top, and a single pixel ticked up at each corner. It fills in from the
# bottom of the mouth up and out, the corners last.
const GRIN := [
	[0, -2, 0.06], [1, -2, 0.14],
	[0, -1, 0.22], [1, -1, 0.28], [2, -1, 0.36],
	[0, 0, 0.44], [1, 0, 0.5], [2, 0, 0.58], [3, 0, 0.66],
	[4, 1, 0.8],
]
const GRIN_CHARGE := 1.0       # a charge wears the whole grin
const STUN_TIME := 3.0         # a swat stuns him this long...
const STUN_MULT := 1.625       # ...and every round into him meanwhile does this much more (1.3 until 2026-12-28, asked for: a quarter more)
const SWAT_MULT := 3.0         # ...the swat itself, when it connects, this much
# The second phase (2026-11-17, asked for): at PHASE2_AT of his health he stops
# dead for PHASE2_PAUSE while his grin turns over into a frown, then comes for you
# PHASE2_RUSHES times running, full charges that never give up. A blow that lands
# on one does not stun him: he is gone and the next comes at once from
# somewhere else. After the last he is back in the dark, and from then on the
# toll comes in PHASE2_CALM of the time.
const PHASE2_AT := 0.5
const PHASE2_PAUSE := 2.8          # (1.4 until 2026-11-29: now the music stops and he screams in it)
const PHASE2_SCREAM := 0.5         # into the pause, the scream
const HUSH_HOT := 23               # his music from the turn on (music.gd: the lullaby, frantic)
const PHASE2_RUSHES := 3
const PHASE2_CALM := 0.5
const RISE := 0.65             # everything over his legs stands this much higher than it was built: his legs are a man's legs and more
# his dark, as his twenty-five seconds start and at the end of them. Eased a little
# 2026-12-31 (asked for: "now too dark ... improving visibility juuuust a bit"):
# 0.075 to 0.17, 0.07 to 2.4 times it, 0.28 to 0.03, 0.6 to 0.22 and 1 to 0.65 before.
const DARK_FOG := [0.062, 0.13]     # the fog
const DARK_AIR := [0.058, 2.1]      # the volumetric fog, and how many times that at the end
const DARK_FILL := [0.34, 0.08]     # what is left of the map's fill light
const DARK_LIT := [0.68, 0.34]      # ...of a place lit by its own shaders (main.gd `shroud`)
const DARK_EYE := 0.78              # ...and of the exposure, at the end
const MASK_PX := 0.016         # a face-pixel on a soldier's mask (his own are 0.038, on a bigger head)
const BODY_H := 1.5            # the capsule he moves with, before his 1.18 scale: 1.77 m, the navmesh agent's height (the hitbox is all of him)
const HITBOX_LAYER := 1 << 9   # rounds' rays find it; nothing's movement does
const HEAD_HIT := 0.27         # his head's hitbox, a ball round it (it is 0.21 across the middle and half a metre tall)
const STUCK_WINDOW := 0.6      # a charge that covers under STUCK_GAIN in this long is wedged
const STUCK_GAIN := 1.5
const STEP_UP := 0.55           # ledges he is lifted onto mid-stride, as you are (the navmesh walks over half a metre)

var is_boss := true
var _hp := MAX_HP
var _dead := false
var _player: Node3D
var _state := "spawn"          # spawn -> hiding <-> charging -> flurry -> (vanish) hiding
var _hit_n := 0
var _hit_t := 0.0
var _cling := Vector3.ZERO       # where he holds himself off you between flurry strikes
var _dash_to := Vector3.ZERO     # where the next strike comes from: his rush round you ends there
var _dash_out := 0.0             # how far out that rush swings (DASH_OUT, less by a wall)
var _charge_t := 0.0
var _calm_t := 0.0             # how long he's been left alone in the dark
var _enraged := false          # rush charge: strikes land double
var _charge_mult := 1.0        # PROVOKED for a charge you started by shooting him, else 1
var _path := PackedVector3Array()   # charges sprint the navmesh, not a beeline
var _path_i := 0
var _repath_t := 0.0
var _last_pos := Vector3.ZERO  # stuck-detector: where this window of a charge began...
var _win_t := 0.0              # ...and how long ago
var _stuck_n := 0              # windows running that he got nowhere in
var _hitbox: StaticBody3D      # all of him, to shoot at: his body that walks is a man's height
var _body_hit: CollisionShape3D
var _head_hit: CollisionShape3D
var _rage_t := 0.0             # total time this rage rush has been hunting
var _add_t := 6.0
var _laugh_t := 3.0
var _t := 0.0
var _lean: Node3D              # body pivot (leans into the charge)
var _white: StandardMaterial3D # the mask material (glows brighter when enraged)
var _smile: Array[Node3D] = []  # one pivot per GRIN step, including its mirror
var _lit_at := PackedFloat32Array()
var _stun_t := 0.0             # time left stunned (see _stun)
var _swat_frame := -1          # the frame a swat stunned him: the melee landing in it is the swat (SWAT_MULT)
var _hit_frame := -1           # the frame of the last round into him, and what it did
var _hit_amt := 0.0
var _phase2 := false           # past half his health (the second phase)
var _gauntlet := 0             # its rushes still to come
var _turn_t := 0.0             # the pause as it begins
var _frown := false            # the grin turned over
var _screamed := false          # the turn's scream given (_begin_phase2, "turning")
var _hit_waiting := false       # ...and whether he was standing waiting when it landed (melee_struck)
var _rushed := false            # this flurry came out of a charge, not your blow on him waiting: if all of it lands, he taunts you (tagyou.gd)
var _taunt_wait := false       # came by pod: unseen until its hatch opens on him
var _in_pod := false           # ...and then in it with you, until just before it opens
var _intro_done := false
var _env: Environment
var _env_store := {}
var _dark_t := 0.0             # the dark closing in: seconds since it last lifted (to CALM_LIMIT)
var _dark_k := 0.0
var _vf0 := 0.0
var _mask_t := 0.0
var _masks: Array = []          # his face, strapped over every soldier's in the fight
var _mask_grin: Array = []      # one material per GRIN pixel step, shared by every mask
var _mask_black: StandardMaterial3D
# How he looks and sounds: himself, or BEN (`bendrowned` in the console: ben.gd),
# with the face and its pixels that go with it (`_dress`)
var _ben: Node3D
var _grin: Array = GRIN
var _px := 0.038                # a face-pixel
var _mouth := -0.1              # the middle row of his grin, on his head

func _ready() -> void:
	add_to_group("bots")
	_player = get_tree().get_first_node_in_group("player")
	_build_model()
	# What moves him is a man-sized capsule, the navmesh's own agent height: at
	# his full height (3.48 m, scaled) he could not pass under a penthouse door or
	# into a rooftop hut that the navmesh sent him through, and wedged there. What you shoot is all of him, on a layer
	# no one's movement looks for (as the Mangler's torso is).
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = BODY_H
	cs.shape = cap
	cs.position.y = BODY_H * 0.5
	add_child(cs)
	_hitbox = Hitbox.new()
	Build.props(_hitbox, {body = self, collision_layer = HITBOX_LAYER, collision_mask = 0})
	_hitbox.add_to_group("bot_part")
	var hs := CollisionShape3D.new()
	var hcap := CapsuleShape3D.new()
	hcap.radius = 0.42
	hcap.height = 2.3 + RISE
	hs.shape = hcap
	hs.position.y = (2.3 + RISE) * 0.5
	_hitbox.add_child(hs)
	_body_hit = hs
	# ...and his head apart, on his head wherever it goes (_fit_hitbox)
	var ball := SphereShape3D.new()
	ball.radius = HEAD_HIT
	_head_hit = CollisionShape3D.new()
	_head_hit.shape = ball
	_hitbox.add_child(_head_hit)
	add_child(_hitbox)
	_fit_hitbox()
	floor_snap_length = STEP_UP + 0.05   # held to a ramp or a stair at his speed, not thrown off its crest
	get_tree().call_group("game", "boss_bar_init", _called())
	get_tree().call_group("game", "claim_music", _track())   # the dark brings his lullaby with it
	_shroud()
	Sfx._stream(_v("despair"))   # synthesized now, not in the moment he is swatted
	# arriving by drop pod, he waits unseen for the hatch: it opens on him
	if _pod() != null and Main.enemies_held():
		_taunt_wait = true
		_lean.visible = false
	else:
		_taunt()

# He is already there when the fog comes down: directly in front of you,
# perfectly still (or, if you came by pod, standing right out in front of its
# hatch as it swings open, while you are still inside). He laughs. Then he is
# somewhere else.
func _taunt() -> void:
	_taunt_wait = false
	_lean.visible = true
	var pod := _pod()
	if pod != null and _player != null:
		# in the pod with you, as its lights come up: right there, in front of
		# your face, an arm and a half away, inside the sealed hull
		var fwd: Vector3 = -(_player as Node3D).global_transform.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length() > 0.05 else -pod.global_transform.basis.z
		var at: Vector3 = (_player as Node3D).global_position + fwd * 2.3
		var c := pod.global_position
		var off := Vector3(at.x - c.x, 0.0, at.z - c.z)
		if off.length() > 2.6:
			at = Vector3(c.x, at.y, c.z) + off.normalized() * 2.6     # (never through the hull)
		at.y = (_player as Node3D).global_position.y
		global_position = at
		_in_pod = true
		if _player.has_method("force_look"):
			_player.call_deferred("force_look", to_global(Vector3(0.0, 2.2 + RISE, -0.2)))   # your eyes, wrenched up into his face
	elif _player != null:
		var fwd: Vector3 = -(_player as Node3D).global_transform.basis.z
		fwd.y = 0.0
		if fwd.length() < 0.05:
			fwd = Vector3(0.0, 0.0, -1.0)
		global_position = (_player as Node3D).global_position + fwd.normalized() * 5.5
	if _player != null:
		var look := (_player as Node3D).global_position - global_position
		rotation.y = atan2(look.x, look.z) + PI          # (facing you from the first frame)
	Sfx.play_2d(self, _v("laugh"), 5.0 if _in_pod else 2.0, 0.7)
	if not _in_pod:
		# first hide waits a beat for the nav bake so the snap lands somewhere real
		# (and for him to have had his say: the clock stops while a cutscene is up)
		get_tree().create_timer(2.0, false).timeout.connect(_first_hide)
	# the story: he has things to say to you first, standing right there
	if Main.scenes() and not _intro_done:
		_intro_done = true
		get_tree().create_timer(0.7, false).timeout.connect(func() -> void:
			if is_inside_tree() and not _dead:
				Cutscene.play(get_tree(), Cutscene.badman_intro()))

func _pod() -> Node3D:
	var game := get_tree().get_first_node_in_group("game")
	var pod = game.get("_pod_node") if game != null else null
	return pod if pod is Node3D and is_instance_valid(pod) else null

# Required "bots"-group interface (he already knows where you are).
func alert(_pos: Vector3) -> void:
	pass

func _mesh(parent: Node3D, mat: StandardMaterial3D, sz: Vector3, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	Build.props(m, {
		mesh = bm, position = pos, rotation = Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z)),
	})
	parent.add_child(m)
	return m

const Art = preload("res://scripts/boss_art.gd")
const Strike = preload("res://scripts/boss_fx.gd")
var _skull: Node3D
var _arms: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _pace := 0.0

# Only the face burns through fog. Fine grain across the silhouette is
# barely visible even in the pod. The crooked limbs read by negative space.
func _figure(black: Material) -> void:
	var st:=Art.surface()
	Art.shell(st,[[1.19,.09,.07,0],[1.31,.18,.115,.02],[1.46,.17,.125,.01],
		[1.72,.102,.085,0],[1.88,.125,.105,0],[2.22,.234,.156,0],
		[2.41,.266,.141,.014],[2.48,.221,.123,.022],[2.54,.096,.081,.021],
		[2.69,.074,.087,-.04]],0.79)
	for s:float in [-1.0,1.0]:
		Art.strand(st,[Vector3(0,2.5,0),Vector3(.26*s,2.41,.01),Vector3(.32*s,2.32,0)],[.05,.091,.027])
		for i in 4:
			var y:=2.32-i*.092
			var w:=s*(.229-i*.028)
			Art.strand(st,[Vector3(w,y,0),Vector3(w*.68,y-.036,-.106),Vector3(0,y-.13,-.09)],[.022,.018,.005])
		var arm:=Node3D.new()
		arm.position=Vector3(s*.297,2.415,0)
		_lean.add_child(arm)
		_arms.append(arm)
		var a:=Art.surface()
		Art.shell(a,[[-1.135,.061,.032,-.055,s*.079],[-1.043,.065,.037,-.032,s*.088],
			[-.974,.031,.03,0,s*.1],[-.65,.059,.047,.072,s*.097],
			[-.56,.048,.044,.099,s*.093],[-.39,.048,.046,.052,s*.066],
			[-.04,.079,.078,0,0],[.053,.047,.051,0,-s*.02]],.85,12)
		for i in 4:
			var x:=s*(.024+.036*i)
			var h:float=[.305,.375,.335,.246][i]
			Art.strand(a,[Vector3(x,-1.093,-.044),Vector3(x*1.2,-1.16-h*.22,-.076),
				Vector3(x*1.33,-1.132-h*.69,-.083),Vector3(x*1.23-.029*s,-1.128-h,-.15)],[.02,.015,.011,.001])
		Art.strand(a,[Vector3(s*.057,-1.027,-.039),Vector3(-s*.031,-1.138,-.09),Vector3(-s*.047,-1.23,-.145)],[.033,.021,.001])
		Art.attach(arm,a,black)
		var leg:=Node3D.new()
		leg.position=Vector3(s*.093,1.345,0)
		_lean.add_child(leg)
		_legs.append(leg)
		var l:=Art.surface()
		Art.shell(l,[[-1.345,.069,.166,-.083,s*.052],[-1.3,.067,.14,-.058,s*.05],
			[-1.208,.039,.055,.029,s*.048],[-.887,.067,.082,.057,s*.056],
			[-.689,.048,.055,-.012,s*.055],[-.647,.059,.066,-.03,s*.051],
			[-.38,.084,.08,.004,s*.025],[0,.09,.093,0,0]],.82,12)
		Art.attach(leg,l,black)
	Art.attach(_lean,st,black)
	_skull=Node3D.new()
	_skull.position=Vector3(0,2.85,0)
	_lean.add_child(_skull)
	var head:=Art.surface()
	Art.shell(head,[[-.25,.096,.108,-.066],[-.186,.149,.162,-.041],
		[-.082,.199,.201,-.004],[.101,.212,.211,.001],[.2,.192,.19,.017],[.25,.123,.123,.016]],.54,20)
	Art.attach(_skull,head,black)

func _gesture(delta: float) -> void:
	var rush:=_state=="charging"
	var flurry:=_state=="flurry"
	var elapsed:=HIT_GAP-_hit_t
	var beat:=1.0-smoothstep(0.035,HIT_GAP*.72,elapsed) if flurry else 0.0
	var stagger:=_state=="stunned"
	var k:=1.0-exp(-delta*(42.0 if flurry else 13.0))
	if rush:_pace+=delta*17.0
	for i in 2:
		var s:=float(i*2-1)
		var stride:=s*sin(_pace) if rush else 0.0
		var strike:=beat if i==_hit_n%2 else -beat*.48
		var retract:=.43 if flurry and i!=_hit_n%2 else 0.0
		var swing:=stride*.44-.28 if rush else 0.0
		# Reach across his chest, then open the fingers away from the face.
		var rake := lerpf(.46, -.24, smoothstep(.02, .16, elapsed)) if strike > 0.0 else -.24
		var reach := Vector3(swing + strike * 1.22 - retract, s * absf(strike) * rake,
			-s * (.11 * beat + .22 * absf(stride)))
		_arms[i].rotation=_arms[i].rotation.lerp(reach,k)
		_legs[i].rotation.x=lerpf(_legs[i].rotation.x,-stride*.56,k)
	# He comes to a dead stop between charges.
	var cant:=.2 if _state=="turning" else (-.23 if stagger else beat*.12)
	_skull.rotation=_skull.rotation.lerp(Vector3(-_lean.rotation.x*.64,-cant*.44,cant),k)

func _black() -> StandardMaterial3D:
	return Build.mat({albedo_color=Color("101016"), shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED,
		albedo_texture=preload("res://scripts/tex.gd").cloth(614)["albedo"],
		uv1_triplanar=true,uv1_scale=Vector3(3.0,.64,3.0)})

func _build_model() -> void:
	_lean = Node3D.new()
	add_child(_lean)
	_dress()
	scale = Vector3.ONE * 1.18   # just slightly taller than a man

func _himself(black: Material, white: StandardMaterial3D) -> void:
	_figure(black)
	# the face, in chunky pixels (everything grid-aligned to one face-pixel `px`).
	# At first only the eyes float in the dark; the grin draws itself on, wider and
	# wider, as the calm timer counts toward the enraged rush — so the more visible
	# he gets, the closer he is to coming for you.
	var px := _px
	# eyes: small square DOTS, a little too wide-set, unblinking
	_mesh(_skull, white, Vector3(px * 1.6, px * 1.6, 0.02), Vector3(0.1, 0.11, -0.215))
	_mesh(_skull, white, Vector3(px * 1.6, px * 1.6, 0.02), Vector3(-0.1, 0.11, -0.215))
	# Each step carries both its pixels so a pair flickers on together.
	for g in _grin:
		var step := Node3D.new()
		step.position = Vector3(0.0, _mouth + float(g[1]) * px, -0.215)
		step.visible = false
		_skull.add_child(step)
		_smile.append(step)
		var col: int = g[0]
		for c in ([0] if col == 0 else [col, -col]):
			_mesh(step, white, Vector3(px, px, 0.02), Vector3(float(c) * px, 0, 0))

# His body and face put on him: his own, or BEN's (ben.gd). Called again by
# main.gd `be_ben` if the word is typed with him on the field: he changes where
# he stands, in the middle of whatever he is doing, and so do his men's masks,
# the name over his bar and his music.
func _dress() -> void:
	for n in _lean.get_children():
		_lean.remove_child(n)
		n.queue_free()
	_arms.clear()
	_legs.clear()
	_smile.clear()
	_ben = null
	if Main._ben:
		_grin = Ben.GRIN
		_px = Ben.PX
		_mouth = Ben.MOUTH
		_white = Ben.ink_white()
		_ben = Ben.new()
		_ben.set("him", self)
		_ben.call("build", _white)
		_lean.add_child(_ben)
		_skull = _ben.get("head")
		_smile.assign(_ben.get("grin"))
	else:
		_grin = GRIN
		_px = 0.038
		_mouth = -0.1
		_white = Build.mat({
			shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, emission_enabled = true,
			emission = Color(1.0, 1.0, 1.0), emission_energy_multiplier = 2.6, albedo_color = Color(1.0, 1.0, 1.0),
			disable_fog = true,   # the face burns through the shroud: pure glow, that casts no light on anything else
		})
		_himself(_black(), _white)
	_lit_at.resize(_smile.size())
	_lit_at.fill(-1.0)

# Changed on the spot (_dress, above).
func redress() -> void:
	if _dead:
		return
	var bright := _white.emission_energy_multiplier
	_dress()
	_white.emission_energy_multiplier = bright
	for m in _masks:
		if is_instance_valid(m):
			(m as Node).queue_free()        # (each man gets the new one in a moment: _mask_bots)
	_masks.clear()
	_mask_grin.clear()
	for b in get_tree().get_nodes_in_group("bots"):
		b.remove_meta("badmask")
	if _frown:
		_invert_smile()
	get_tree().call_group("game", "boss_bar_init", _called())
	get_tree().call_group("game", "boss_hp", clampf(_hp / MAX_HP, 0.0, 1.0))
	get_tree().call_group("game", "claim_music", _track(_phase2))

func _called() -> String:
	return Ben.CALLED if _ben != null else "THE BAD MAN"

func _track(hot := false) -> int:
	if _ben != null:
		return Ben.TRACK_HOT if hot else Ben.TRACK
	return HUSH_HOT if hot else HUSH

# A sound of his, or BEN's in its place.
func _v(sound: String) -> String:
	return str(Ben.SOUNDS.get(sound, sound)) if _ben != null else sound

# Gone from here: a clean cut, and the sound of it (BEN leaves a puddle).
func _leave() -> void:
	Sfx.play_3d(self, global_position, _v("bm_fold"), 0.0, 1.0)
	if _ben != null:
		_ben.call("leave", global_position)

# Drown the arena in black fog (originals stored; restored when he dies).
func _shroud() -> void:
	_env = get_world_3d().environment
	if _env == null:
		return
	_env_store = {
		"fe": _env.fog_enabled, "fd": _env.fog_density, "fc": _env.fog_light_color,
		"amb": _env.ambient_light_energy, "vf": _env.volumetric_fog_density, "exp": _env.tonemap_exposure,
		"va": _env.volumetric_fog_albedo, "vi": _env.volumetric_fog_ambient_inject, "vem": _env.volumetric_fog_emission_energy,
		"fs": _env.fog_sky_affect, "vs": _env.volumetric_fog_sky_affect,
	}
	_env.fog_enabled = true
	_env.fog_density = DARK_FOG[0]
	_env.fog_light_color = Color(0.005, 0.005, 0.008)
	_env.ambient_light_energy = _env.ambient_light_energy * float(DARK_FILL[0])
	_env.volumetric_fog_density = maxf(_env.volumetric_fog_density, float(DARK_AIR[0]))
	_vf0 = _env.volumetric_fog_density
	# (his dark takes light, it never gives any back: lit by the lamps in it, it
	# hung in the Penthouse as a bright haze with clear windows, 2026-12-30)
	_env.volumetric_fog_albedo = Color(0.012, 0.012, 0.014)
	_env.volumetric_fog_ambient_inject = 0.0
	_env.volumetric_fog_emission_energy = 0.0
	_env.fog_sky_affect = 1.0
	_env.volumetric_fog_sky_affect = 1.0
	_tell_shroud(0.0)

# A place lit by its own shaders is told how dark he has it (main.gd `shroud`):
# how much of its light is left, and how thick his dark lies.
func _tell_shroud(k: float) -> void:
	get_tree().call_group("game", "shroud", lerpf(DARK_LIT[0], DARK_LIT[1], k), _env.fog_density + _env.volumetric_fog_density)

func _unshroud() -> void:
	if _env == null or _env_store.is_empty():
		return
	_env.fog_enabled = _env_store["fe"]
	_env.fog_density = _env_store["fd"]
	_env.fog_light_color = _env_store["fc"]
	_env.ambient_light_energy = _env_store["amb"]
	_env.volumetric_fog_density = _env_store["vf"]
	_env.tonemap_exposure = _env_store["exp"]
	_env.volumetric_fog_albedo = _env_store["va"]
	_env.volumetric_fog_ambient_inject = _env_store["vi"]
	_env.volumetric_fog_emission_energy = _env_store["vem"]
	_env.fog_sky_affect = _env_store["fs"]
	_env.volumetric_fog_sky_affect = _env_store["vs"]
	if is_inside_tree():
		get_tree().call_group("game", "shroud", 1.0, 0.0)
	for m in _masks:
		if is_instance_valid(m):
			(m as Node).queue_free()        # the faces come off when he goes
	_masks.clear()

func _first_hide() -> void:
	if _dead:
		return
	_vanish()

# The grin is the toll's clock, written on his face: hidden at first (just the
# eyes), it draws itself on a pixel at a time as the calm timer runs and is
# whole by the last few seconds before the toll. A charge wears the whole grin.
# Keep one clock for him and every mask. Turning and the three rushes show
# the whole face. After that the shorter countdown runs until his death.
func _face_progress() -> float:
	if _state == "stunned":
		return 0.0
	if _state == "hiding":
		return clampf(_calm_t / _calm_limit(), 0.0, 1.0)
	if _enraged or _state in ["turning", "charging", "flurry"]:
		return GRIN_CHARGE
	return 0.0

func _update_face() -> void:
	var target := _face_progress()
	for i in _smile.size():
		var on := target >= float(_grin[i][2])
		if on and _lit_at[i] < 0.0:
			_lit_at[i] = _t
		elif not on:
			_lit_at[i] = -1.0
		var age := _t - _lit_at[i]
		var lit := on and (age > 0.18 or int(age / 0.045) % 2 == 0)
		_smile[i].visible = lit
		if not _mask_grin.is_empty():
			var m: StandardMaterial3D = _mask_grin[i]
			m.albedo_color = _white.albedo_color if lit else Color.BLACK
			m.emission_energy_multiplier = _white.emission_energy_multiplier if lit else 0.0

# A fresh hiding spot: a random point around the player snapped to the navmesh,
# never closer than 14 m. Works on every map with zero per-map knowledge.
# Candidates are rejected if the snap wandered far from where we aimed (that
# means the ring point fell off the walkable floor and snapped to a wall edge,
# gantry or stray sliver) or if it left the player's vertical stratum — so he
# always hides somewhere you could actually walk to and look at.
func _hide_spot() -> Vector3:
	if _player == null:
		return global_position
	var map := get_world_3d().navigation_map
	var ppos: Vector3 = _player.global_position
	# phase 0 wants the snap close to where the ring aimed (clean open floor).
	# On sparse maps (rooftops: mostly void) that starves, so phase 1 accepts
	# far snaps — they land on whatever walkable surface is nearest, and the
	# reachability + pocket audits still gate what he's allowed to use.
	for phase in 2:
		var snap_max := 4.0 if phase == 0 else 30.0
		for i in 16:
			var a := randf() * TAU
			var r := randf_range(HIDE_MIN, HIDE_MAX)
			var want := ppos + Vector3(cos(a) * r, 0.5, sin(a) * r)
			var p := NavigationServer3D.map_get_closest_point(map, want)
			if p.length_squared() < 0.01:
				continue
			if Vector2(p.x - want.x, p.z - want.z).length() > snap_max:
				continue
			if absf(p.y - ppos.y) > 5.0:
				continue   # not on the player's level: no gantries/ledges
			if p.distance_to(ppos) <= 14.0:
				continue
			if not _spot_ok(p, ppos, map):
				continue   # unreachable, or a cubbyhole no one would find
			return _stood(p)
	# none found: stay where he is, unless that is the void (thrown in by the kill
	# floor, he stayed there falling for good: main _boss_watch), then the floor nearest you
	if global_position.y < Main.OOB_Y:
		var near := NavigationServer3D.map_get_closest_point(map, ppos)
		if near.length_squared() > 0.01:
			return _stood(near)
	return global_position

# A place on the navmesh, and his feet on the floor there: the mesh lies up to
# half a metre over it, and he waited hanging in the air (2026-12-29).
func _stood(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0.0, 0.5, 0.0), p - Vector3(0.0, 1.5, 0.0), 1)
	q.exclude = [get_rid(), _hitbox.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return (p if hit.is_empty() else hit.position as Vector3) + Vector3(0.0, 0.06, 0.0)

# Full audit of a relocation point: it must be genuinely walkable-to from the
# player (no spots behind sealed walls or on disconnected roofs), and not
# tucked into a small roofed pocket (hut, blockhouse). Long roofed spaces like
# the catacomb tunnels stay legal — pockets are roofed AND walled-in.
func _spot_ok(p: Vector3, ppos: Vector3, map: RID) -> bool:
	var path := NavigationServer3D.map_get_path(map, ppos, p, true)
	if path.is_empty() or path[path.size() - 1].distance_to(p) > 1.5:
		return false
	var space := get_world_3d().direct_space_state
	var up := PhysicsRayQueryParameters3D.create(p + Vector3(0.0, 0.4, 0.0), p + Vector3(0.0, 4.5, 0.0))
	up.exclude = [get_rid(), _hitbox.get_rid()]
	if not space.intersect_ray(up).is_empty():
		var hits := 0
		for k in 8:
			var a := TAU * float(k) / 8.0
			var origin := p + Vector3(0.0, 1.5, 0.0)
			var q := PhysicsRayQueryParameters3D.create(origin, origin + Vector3(cos(a) * 3.2, 0.0, sin(a) * 3.2))
			q.exclude = [get_rid(), _hitbox.get_rid()]
			if not space.intersect_ray(q).is_empty():
				hits += 1
		if hits >= 4:
			return false
	return true

func _physics_process(delta: float) -> void:
	if _dead:
		return
	_t += delta
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
		return
	if _taunt_wait:
		# sealed in the dark with you: he is there when the lights come up
		var pod := _pod()
		if pod == null or float(pod.get("_t")) >= 0.7 or float(pod.get("_door")) > 0.0 or not Main.enemies_held():
			_taunt()
		return
	if _in_pod:
		# and gone just before the hiss, so the hatch opens on nothing
		var pod := _pod()
		if pod == null or float(pod.get("_t")) >= 1.6 or float(pod.get("_door")) > 0.0 or not Main.enemies_held():
			_in_pod = false
			_first_hide()
		return
	var ppos := _player.global_position
	var dist := global_position.distance_to(ppos)
	if _player.has_method("haunt_torch"):
		_player.call("haunt_torch", dist)     # (your flashlight fails near him: player.gd)
	if _ben == null:
		_gesture(delta)                       # (BEN moves himself: ben.gd)
	_deepen(delta)
	_mask_t -= delta
	if _mask_t <= 0.0:
		_mask_t = 0.4
		_mask_bots()
	# always, always facing you (+PI: the mask lives on local -Z, Godot-forward)
	var look := ppos - global_position
	if Vector2(look.x, look.z).length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(look.x, look.z) + PI, 1.0 - exp(-14.0 * delta))
	match _state:
		"hiding":
			velocity = Vector3.ZERO
			_lean.rotation.x = lerpf(_lean.rotation.x, 0.0, 1.0 - exp(-8.0 * delta))
			_laugh_t -= delta
			if _laugh_t <= 0.0:
				_laugh_t = randf_range(4.0, 7.0)
				Sfx.play_3d(self, global_position + Vector3(0.0, 2.0, 0.0), _v("laugh"), 9.0, randf_range(0.85, 1.1), 24.0)   # (loud and far: it is how you find him)
			# leave him alone too long and he stops waiting
			_calm_t += delta
			if Main.enemies_held():
				_calm_t -= delta               # a pod is still letting you out: he waits
			elif _calm_t >= _calm_limit():
				_rush()
			elif dist < TRIGGER_RANGE and _unobstructed(ppos):
				_begin_charge()           # (too close: the full charge, not a provoked one)
		"charging":
			_charge_t -= delta
			_repath_t -= delta
			if _repath_t <= 0.0:
				_repath()
			# sprint the navmesh toward you — around walls, around the pit — by
			# walking the path itself: this tick's stride is spent along it corner
			# by corner, so at his speed he never cuts a corner into a door frame
			# (the path keeps the agent's half-metre off every wall; he is 0.42)
			var at := global_position
			var tgt := at
			var left := CHARGE_SPEED * _charge_mult * delta
			while _path_i < _path.size() and left > 0.0:
				var nxt := _path[_path_i]
				var leg := Vector2(nxt.x - tgt.x, nxt.z - tgt.z).length()
				if leg > left:
					tgt += Vector3(nxt.x - tgt.x, 0.0, nxt.z - tgt.z) * (left / leg)
					left = 0.0
				else:
					tgt = Vector3(nxt.x, tgt.y, nxt.z)
					left -= leg
					_path_i += 1
			if left > 0.0:                 # past the path's end: straight in at you
				var rest := Vector3(ppos.x - tgt.x, 0.0, ppos.z - tgt.z)
				if rest.length() > 0.01:
					tgt += rest.normalized() * minf(left, rest.length())
			velocity.x = (tgt.x - at.x) / delta
			velocity.z = (tgt.z - at.z) / delta
			if not is_on_floor():
				velocity.y -= GRAVITY * delta
			else:
				velocity.y = 0.0
			_lean.rotation.x = lerpf(_lean.rotation.x, -0.5, 1.0 - exp(-10.0 * delta))
			if not _step_over(Vector3(velocity.x, 0.0, velocity.z) * delta):
				move_and_slide()
			# Wedged anyway (a body in a doorway, something the navmesh missed):
			# judged by how far he actually got, not how far he jittered. A plain
			# charge gives it up and is gone; a rage rush re-emerges elsewhere,
			# still coming, and the second time running lands him near you.
			_win_t += delta
			if _win_t >= STUCK_WINDOW:
				var got := Vector2(global_position.x - _last_pos.x, global_position.z - _last_pos.z).length()
				_win_t = 0.0
				_last_pos = global_position
				if got < STUCK_GAIN and dist >= 2.4:
					_stuck_n += 1
					if not _enraged and _gauntlet <= 0:
						_dark_reset()
						_vanish()
						return
					if _stuck_n >= 2:
						_stuck_n = 0
						Sfx.play_3d(self, global_position, _v("bm_fold"), -2.0, 1.12)
						global_position = _blink_spot(ppos)
						_repath()
					elif _gauntlet > 0:
						_gauntlet_rush()   # (from somewhere else, still the same rush)
						return
					else:
						_vanish()
						return
				else:
					_stuck_n = 0
			# a rage rush never times out, but 20 s of total failure teleports
			# him in close to end it
			if _enraged or _gauntlet > 0:
				_rage_t += delta
				if _rage_t >= 20.0:
					_rage_t = 0.0
					Sfx.play_3d(self, global_position, _v("bm_fold"), -2.0, 1.12)
					global_position = _blink_spot(ppos)
					_repath()
			if dist < 2.4:
				_state = "flurry"
				_hit_n = 0
				_hit_t = 0.0
				velocity = Vector3.ZERO
			elif _charge_t <= 0.0:
				_dark_reset()                # the rush came to nothing: the dark lifts
				_vanish()
		"flurry":
			velocity = Vector3.ZERO
			# Between strikes what you can hit stays on you: step where you like
			# and it is still where the last strike came from, at your face, so a
			# blow swung back into it lands even as you back away and even as he
			# is already rushing round you to the next. (He was 1.6 m off a running
			# man, and a strafe carried the swing clean past him.) Turn from it and
			# it misses.
			if _hit_n > 0:
				global_position = ppos + _cling
			_hit_t -= delta
			if _hit_t <= 0.0:
				_hit_t = HIT_GAP
				_hit_n += 1
				# you missed your moment. The first strike lands from where his
				# charge brought him in, each after it from where his rush round
				# you ends, wrenching your eyes into his face every time.
				_cling = _dash_to if _hit_n > 1 else _first_side(ppos)
				global_position = ppos + _cling
				if _hit_n < FLURRY_HITS:
					_dash_to = _flurry_side(ppos, _cling)
					_dash_out = _dash_room(ppos, _cling, _dash_to)
				if _player.has_method("take_damage"):
					_player.take_damage(HIT_DMG * (2.0 if _enraged else _charge_mult), ppos, self)
				# a charge you did not stop, its whole flurry landed: his taunt across
				# your eyes as he goes (tagyou.gd: the hint, never said as one, that a
				# blow on him as he comes is the answer). Not on his second phase's
				# rushes, and not if your blow stopped the flurry short (2026-12-08,
				# asked for: it came with the first strike of every charge's flurry).
				if _hit_n >= FLURRY_HITS and _rushed:
					_rushed = false
					if _gauntlet <= 0 and not bool(_player.get("_dying")):
						var tag := TagYou.new()
						if _ben != null:
							tag.ink = Ben.INK
							tag.sound = _v("bm_tag")
						get_tree().current_scene.add_child(tag)
				if _player.has_method("force_look"):
					_player.force_look(to_global(Vector3(0.0, 2.2 + RISE, -0.2)))
				if _player.has_method("add_shake"):
					_player.add_shake(0.12)
				var contact:=global_position.lerp(ppos,0.38)+Vector3.UP*1.45
				Strike.plume(get_tree().current_scene,contact,(global_position-ppos).normalized(),Color(0.035,0.033,0.045,0.68) if _ben==null else Color(0.3,0.46,0.46,0.55),.69,4.2,.28,7)
				# Each blow comes from his new side. A counter stops the sequence here.
				var claw := "bm_crush" if _hit_n >= FLURRY_HITS else ("bm_rake" if _hit_n == 1 else "bm_hook")
				Sfx.play_3d(self, contact, _v(claw), 0.0, randf_range(.96, 1.04))
				if _hit_n >= FLURRY_HITS and _gauntlet > 0:
					_gauntlet_next()   # (the second phase: the next rush, at once)
				elif _hit_n >= FLURRY_HITS:
					_end_rage()   # he got what he came for
					_dark_reset()
					_vanish()
			if _state == "flurry":
				_flurry_model(ppos, delta)
		"turning":
			# stock still and trembling; halfway through, the grin turns over
			velocity = Vector3.ZERO
			_turn_t -= delta
			_lean.rotation.x = lerpf(_lean.rotation.x, 0.0, 1.0 - exp(-8.0 * delta))
			_lean.rotation.z = randf_range(-0.03, 0.03)
			if not _screamed and _turn_t <= PHASE2_PAUSE - PHASE2_SCREAM:
				# in the silence, he screams: from where he is, and in your head
				_screamed = true
				Sfx.play_3d(self, global_position + Vector3(0.0, 2.0, 0.0), _v("scream"), 9.0, 0.82, 30.0)
				Sfx.play_2d(self, _v("scream"), -3.0, 0.8)
				if _player.has_method("add_shake"):
					_player.add_shake(0.14)
			if not _frown and _turn_t <= PHASE2_PAUSE * 0.4:
				_frown = true
				_invert_smile()
				Sfx.play_3d(self, global_position + Vector3(0.0, 2.0, 0.0), _v("laugh"), 6.0, 0.42)
				if _player.has_method("add_shake"):
					_player.add_shake(0.08)
			if _turn_t <= 0.0:
				_lean.rotation.z = 0.0
				get_tree().call_group("game", "resume_music", _track(true))   # and the lullaby comes back, frantic
				_gauntlet = PHASE2_RUSHES
				_gauntlet_rush(true)
		"stunned":
			velocity.x = 0.0
			velocity.z = 0.0
			if not is_on_floor():
				velocity.y -= GRAVITY * delta
				move_and_slide()
			else:
				velocity.y = 0.0
			_stun_t -= delta
			# recoiled and sagging, trembling, the white of him guttering
			_lean.rotation.x = lerpf(_lean.rotation.x, 0.3, 1.0 - exp(-7.0 * delta)) + randf_range(-0.025, 0.025)
			_lean.rotation.z = randf_range(-0.05, 0.05)
			_lean.position.y = lerpf(_lean.position.y, -0.16, 1.0 - exp(-5.0 * delta))
			_white.emission_energy_multiplier = 0.9 + 0.9 * randf()
			if _stun_t <= 0.0:
				_lean.rotation.z = 0.0
				_lean.position.y = 0.0
				_vanish()
		_:
			velocity = Vector3.ZERO   # "spawn": stands motionless until the first hide
	_update_face()
	_fit_hitbox()
	_add_t -= delta
	if _add_t <= 0.0:
		_add_t = ADD_CD / Main.BOSS_ADD_RATE
		_trickle()

# `provoked`: you started this one by shooting him while he hid. The toll's
# is the full charge.
func _begin_charge(provoked := false) -> void:
	if _state == "charging" or _state == "flurry" or _dead:
		return
	_state = "charging"
	_rushed = true
	_charge_mult = PROVOKED if provoked and not _enraged else 1.0
	_charge_t = 999.0 if _enraged else CHARGE_TIMEOUT   # rage does not time out
	_calm_t = 0.0
	_last_pos = global_position
	_win_t = 0.0
	_stuck_n = 0
	_repath()
	if _charge_mult < 1.0:
		Sfx.play_3d(self, global_position, _v("shriek"), 1.0, randf_range(0.74, 0.8))
		_white.emission_energy_multiplier = 1.5
	else:
		# the real one: a scream from where he is, and the same scream in your head
		# so it lands at any range — louder, and a harder jolt, the closer he is
		Sfx.play_3d(self, global_position, _v("scream"), 4.0, randf_range(0.96, 1.04))
		var near := 1.0
		if _player != null:
			near = 1.0 - clampf(global_position.distance_to(_player.global_position) / 50.0, 0.0, 1.0)
			if _player.has_method("add_shake"):
				_player.add_shake(0.05 + 0.08 * near)
		Sfx.play_2d(self, _v("scream"), lerpf(-14.0, -4.0, near), 1.0)

# Where a flurry strike comes from: a new side each time, 1.6 m off you and a
# good way round from `from` (the last), but never out of a wall or from behind
# a pillar, where no swing could reach him.
func _flurry_side(ppos: Vector3, from := Vector3.ZERO) -> Vector3:
	var eye := ppos + Vector3(0.0, 1.5, 0.0)
	var off := Vector3.ZERO
	for i in 6:
		var a := randf() * TAU
		if from != Vector3.ZERO:
			a = atan2(from.z, from.x) + randf_range(DASH_TURN_MIN, DASH_TURN_MAX) * (1.0 if randf() < 0.5 else -1.0)
		off = Vector3(cos(a) * 1.6, 0.2, sin(a) * 1.6)
		if _clear(eye, eye + off * 1.35) >= off.length() * 1.35:   # to him, and his width past
			break
	return off

# The first strike: from the side his charge came in on, at the flurry's reach.
func _first_side(ppos: Vector3) -> Vector3:
	var off := Vector3(global_position.x - ppos.x, 0.0, global_position.z - ppos.z)
	if off.length() < 0.3:
		return _flurry_side(ppos)
	off = off.normalized() * 1.6
	return Vector3(off.x, 0.2, off.z)

# How far out his rush from strike `a` to strike `b` may swing (up to DASH_OUT
# past the flurry's reach), so the arc round you does not run through a wall.
func _dash_room(ppos: Vector3, a: Vector3, b: Vector3) -> float:
	var a0 := atan2(a.z, a.x)
	var am := a0 + wrapf(atan2(b.z, b.x) - a0, -PI, PI) * 0.5
	var eye := ppos + Vector3(0.0, 1.5, 0.0)
	var reach := 1.6 + DASH_OUT + 0.6
	return clampf(_clear(eye, eye + Vector3(cos(am), 0.0, sin(am)) * reach) - 0.6 - 1.6, 0.0, DASH_OUT)

# Nothing but men and the dead between him and you? (2026-11-29, asked for: the
# proximity charge only on "unobstructed proximity", "bodies and enemies dont
# count as blockers": round a corner, through a wall, he stays where he is.) A
# line from his head to your head, then to your middle, through the world only
# (the dead lie on ragdoll.gd's own layer); anything that walks (a soldier,
# the Mangler, a drone) is looked past.
func _unobstructed(ppos: Vector3) -> bool:
	var from := global_position + Vector3(0.0, 1.6 + RISE, 0.0)
	var space := get_world_3d().direct_space_state
	var ex: Array[RID] = [get_rid(), _hitbox.get_rid()]
	if _player is CollisionObject3D:
		ex.append((_player as CollisionObject3D).get_rid())
	for to: Vector3 in [ppos + Vector3(0.0, 1.5, 0.0), ppos + Vector3(0.0, 0.7, 0.0)]:
		var q := PhysicsRayQueryParameters3D.create(from, to)
		q.collision_mask = 1
		var blocked := false
		for k in 8:
			q.exclude = ex
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				break
			var c := hit.collider as Node
			if c is CharacterBody3D or (c != null and (c.is_in_group("bots") or c.is_in_group("bot_part"))):
				ex.append(hit.rid)
				continue
			blocked = true
			break
		if not blocked:
			return true
	return false

# How far a line from `from` toward `to` runs before it meets the world (past
# him and you), or its whole length.
func _clear(from: Vector3, to: Vector3) -> float:
	var ex: Array[RID] = [get_rid(), _hitbox.get_rid()]
	if _player is CollisionObject3D:
		ex.append((_player as CollisionObject3D).get_rid())
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = ex
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return from.distance_to(to) if hit.is_empty() else from.distance_to(hit.position)

# What you see of him in a flurry. For DASH_HOLD after each strike he stands in
# your face where it came from (where his body, and all of him you can hit,
# stays); then he rushes round you, swinging out and slamming back in, to where
# the next one lands. Only his figure goes: the hitbox holds still, so a swing
# into the face that just struck you still breaks him mid-rush.
func _flurry_model(ppos: Vector3, delta: float) -> void:
	var off := _cling
	var rushing := false
	var e := HIT_GAP - _hit_t
	if _hit_n < FLURRY_HITS and e > DASH_HOLD:
		var u := clampf((e - DASH_HOLD) / (HIT_GAP - DASH_HOLD), 0.0, 1.0)
		var a0 := atan2(_cling.z, _cling.x)
		var a := a0 + wrapf(atan2(_dash_to.z, _dash_to.x) - a0, -PI, PI) * smoothstep(0.0, 1.0, u)
		var r := 1.6 + _dash_out * sin(PI * u)
		off = Vector3(cos(a) * r, 0.2, sin(a) * r)
		rushing = true
	var w := ppos + off
	var l := global_transform.affine_inverse() * w
	_lean.position.x = l.x
	_lean.position.z = l.z
	var look := ppos - w
	_lean.rotation.y = wrapf(atan2(look.x, look.z) + PI - rotation.y, -PI, PI)
	_lean.rotation.x = lerpf(_lean.rotation.x, -0.55 if rushing else -0.3, 1.0 - exp(-18.0 * delta))

# His figure back on his body, where the rush left off.
func _model_home() -> void:
	_lean.position.x = 0.0
	_lean.position.z = 0.0
	_lean.rotation.y = 0.0

# ---- the second phase ----

# The toll's time: halved once the second phase has begun.
func _calm_limit() -> float:
	return CALM_LIMIT * (PHASE2_CALM if _phase2 else 1.0)

# Half his health gone: whatever he was doing stops, and he stands stock still
# (_state "turning") while his grin turns over into a frown.
func _begin_phase2() -> void:
	_phase2 = true
	_end_rage()
	_model_home()
	_dark_reset()
	_state = "turning"
	_turn_t = PHASE2_PAUSE
	_frown = false
	_screamed = false
	_calm_t = 0.0
	velocity = Vector3.ZERO
	get_tree().call_group("game", "stop_music")   # the music box stops dead (asked for 2026-11-29)
	Sfx.play_2d(self, _v("toll"), 3.0, 0.62)
	if _player != null and _player.has_method("add_shake"):
		_player.add_shake(0.1)

# The grin upside down: every pixel of it mirrored about the mouth's middle row
# (GRIN's rows run -2 to 1, BEN's the same: a row r goes to -1 - r), so the corners hang where
# the middle was; and the same on every man wearing his face (asked for:
# "have the soldiers change the faces as well on their masks").
func _invert_smile() -> void:
	for n in _smile:
		n.position.y = 2.0 * _mouth - _px - n.position.y
	# and on every man wearing his face, the same (the masks' grin is GRIN on
	# MASK_PX, its middle row at 0.035): known by their grin's materials
	for bone in _masks:
		if not is_instance_valid(bone):
			continue
		for mask in (bone as Node).get_children():
			for piece in (mask as Node).get_children():
				if piece is MeshInstance3D and (piece as MeshInstance3D).material_override in _mask_grin:
					(piece as Node3D).position.y = 0.07 - MASK_PX - (piece as Node3D).position.y

# One of the second phase's rushes: the full charge, one that never gives up,
# from somewhere else on the map (from where he stands, the first, if that is
# well away from you).
func _gauntlet_rush(first := false) -> void:
	if _dead:
		return
	var far := _player != null and global_position.distance_to(_player.global_position) > 12.0
	if not (first and far):
		_leave()
		_model_home()
		global_position = _hide_spot()
		velocity = Vector3.ZERO
	_state = "hiding"                  # (_begin_charge will not start one from a charge or a flurry)
	_begin_charge()
	_charge_mult = PROVOKED            # (the pace and blows of the charge he usually makes, 2026-12-10, asked for: these were the full charge)
	_charge_t = 999.0
	_rage_t = 0.0

# A second-phase rush is over (it reached you and struck, or your blow landed on
# it): the next, at once, from somewhere else; after the last, back into the dark.
func _gauntlet_next() -> void:
	_gauntlet -= 1
	_dark_reset()
	if _gauntlet > 0:
		_gauntlet_rush()
	else:
		_vanish()

func _end_rage() -> void:
	_enraged = false
	_white.emission_energy_multiplier = 2.6

# A ledge in his stride the navmesh walks over (a step, a raised floor, a ramp's
# foot) that his feet would stop dead at: if there is room to lift him over it
# and floor on the far side, he is set down on it, moved on by this tick's
# stride. True if he stepped (and so has moved this tick).
func _step_over(motion: Vector3) -> bool:
	if not is_on_floor() or motion.length() < 0.01 or not test_move(global_transform, motion):
		return false
	var up := Vector3.UP * STEP_UP
	if test_move(global_transform, up):
		return false
	var raised := global_transform.translated(up)
	if test_move(raised, motion):
		return false                       # a wall, not a ledge
	var params := PhysicsTestMotionParameters3D.new()
	params.from = raised.translated(motion)
	params.motion = Vector3.DOWN * (STEP_UP + 0.05)
	var res := PhysicsTestMotionResult3D.new()
	if PhysicsServer3D.body_test_motion(get_rid(), params, res) and res.get_collision_normal().y >= 0.7:
		global_position += motion + Vector3.UP * (STEP_UP + res.get_travel().y)
		velocity.y = 0.0
		return true
	return false

# Fresh sprint line to the player along the navmesh, refreshed as they move.
func _repath() -> void:
	if _player == null:
		return
	var map := get_world_3d().navigation_map
	_path = NavigationServer3D.map_get_path(map, global_position, _player.global_position, true)
	_path_i = 0
	_repath_t = 0.4

# A landing point ~9-13 m from the player for the 20 s last-resort teleport,
# held to the same open-floor rules as hiding spots.
func _blink_spot(ppos: Vector3) -> Vector3:
	var map := get_world_3d().navigation_map
	for i in 10:
		var a := randf() * TAU
		var r := randf_range(9.0, 13.0)
		var want := ppos + Vector3(cos(a) * r, 0.5, sin(a) * r)
		var p := NavigationServer3D.map_get_closest_point(map, want)
		if p.length_squared() < 0.01:
			continue
		if Vector2(p.x - want.x, p.z - want.z).length() > 4.0:
			continue
		if absf(p.y - ppos.y) > 5.0:
			continue
		if not _spot_ok(p, ppos, map):
			continue
		return _stood(p)
	return global_position

# You ignored him for too long. A toll sounds, the mask burns brighter, and he
# comes to you — every strike landing double.
func _rush() -> void:
	if _dead:
		return
	_enraged = true
	_rage_t = 0.0
	_white.emission_energy_multiplier = 6.5
	Sfx.play_2d(self, _v("toll"), 4.0, 1.0)
	_begin_charge()

# Gone between one frame and the next, and stood somewhere else (he went in a
# burst of smoke until 2026-12-23, asked for). If he's mid-rage (fell in a pit,
# wedged on geometry), the new spot is not a hiding place — he re-emerges
# already charging, because a rage rush does not end until he reaches you.
func _vanish() -> void:
	if _dead:
		return
	_leave()
	_model_home()
	global_position = _hide_spot()
	velocity = Vector3.ZERO
	if _enraged:
		_state = "charging"
		_charge_t = 999.0
		_last_pos = global_position
		_win_t = 0.0
		_repath()
		return
	_calm_t = 0.0
	_state = "hiding"
	_laugh_t = randf_range(1.5, 3.0)
	_charge_mult = 1.0
	_white.emission_energy_multiplier = 2.6

# The garrison keeps trickling in while he plays, by twos, out of his dark. His is
# the one fight whose men do not come by drop shell (2026-12-31, asked for:
# "exactly one exception ... keep the slow spawn trickle sans canisters, just make
# sure ppl never spawn too close to the player"): see main.gd THE DROP SHELLS.
func _trickle() -> void:
	var alive := 0
	for b in get_tree().get_nodes_in_group("bots"):
		if b != self and not bool(b.get("_dead")):
			alive += 1
	for i in mini(ADD_WAVE, ADD_CAP - alive):
		var at := _add_spot()
		if at == Vector3.INF:
			_add_t = ADD_AGAIN
			return
		get_tree().call_group("game", "spawn_add", at, "runner" if randf() < 0.5 else "rifle")

# Where one of them comes in: floor with a road to you, ADD_NEAR or more from you,
# and nothing of him to be seen from your eye; on ground too open for that,
# behind your back. INF if there is no such place this moment: he waits, he is
# never set down nearer. (Until then they took _hide_spot, 14 m off and in sight
# or not, which with nowhere to go gives back where the Bad Man himself stands.)
func _add_spot() -> Vector3:
	var map := get_world_3d().navigation_map
	var ppos := _player.global_position
	var cam := get_viewport().get_camera_3d()
	for i in 40:
		var a := randf() * TAU
		var r := randf_range(ADD_NEAR, ADD_FAR)
		var want := ppos + Vector3(cos(a) * r, 0.5, sin(a) * r)
		var p := NavigationServer3D.map_get_closest_point(map, want)
		if p.length_squared() < 0.01 or p.distance_to(ppos) < ADD_NEAR or absf(p.y - ppos.y) > 5.0:
			continue
		if i < 20 and Vector2(p.x - want.x, p.z - want.z).length() > 4.0:
			continue               # (off the floor, and snapped to its edge: only if nothing better turns up)
		if _in_sight(p) and (i < 26 or cam == null or cam.is_position_in_frustum(p + Vector3.UP * 1.2)):
			continue
		var path := NavigationServer3D.map_get_path(map, ppos, p, true)
		if path.is_empty() or path[path.size() - 1].distance_to(p) > 1.5:
			continue
		return _stood(p)
	return Vector3.INF

# Whether any of a man stood at `p` could be seen from your eye (his knees, his
# chest, the top of him), looking past whatever walks.
func _in_sight(p: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var eye := _player.global_position + Vector3(0.0, 1.7, 0.0)
	for h: float in [0.5, 1.4, 2.4]:
		var past: Array[RID] = [get_rid(), _hitbox.get_rid(), (_player as CollisionObject3D).get_rid()]
		var open := true
		for k in 6:
			var q := PhysicsRayQueryParameters3D.create(eye, p + Vector3(0.0, h, 0.0), 1)
			q.exclude = past
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				break
			if not hit.collider is CharacterBody3D:
				open = false
				break
			past.append(hit.rid)
		if open:
			return true
	return false

# The swat: a melee that lands on him (melee_struck, a direct hit) mid-charge
# or mid-flurry breaks it — the charge collapses and he is stunned (_stun), then
# flees back into the dark. Only a hit counts, the swing's own reach and no
# further (a swing near him used to, from 5.75 m, hit or not): time it into his
# rush, or eat the flurry's first blow and land your answer while your eyes are
# dragged onto him.
func _rush_broken() -> void:
	if _dead:
		return
	_end_rage()
	_stun()

# Stunned: the swat lands and something goes out of him. He stops dead where he
# is, recoils and sags and trembles, his grin goes dark, and he gives a long cry
# of despair; for STUN_TIME he does not move, and every round into him does
# STUN_MULT times its damage. Then he is gone, back into the dark.
func _stun() -> void:
	_state = "stunned"
	_model_home()                # (caught mid-rush: he is where your blow landed)
	_dark_reset()
	_stun_t = STUN_TIME
	_swat_frame = Engine.get_process_frames()
	velocity = Vector3.ZERO
	Sfx.play_3d(self, global_position + Vector3.UP * 1.9, _v("bm_parry"), -1.0)
	Sfx.play_3d(self, global_position + Vector3(0.0, 2.0, 0.0), _v("despair"), 4.0, randf_range(0.95, 1.05))

func melee_swung(_pos: Vector3) -> void:
	pass                       # (a swing alone does nothing to him: only a hit, melee_struck)

func melee_struck() -> void:
	if _dead or _state == "turning":
		return
	# struck while he stood waiting: no swat, he answers it point blank
	if (_hit_frame == Engine.get_process_frames() and _hit_waiting) or _state == "hiding" or _state == "spawn":
		_point_blank()
		return
	if (_state == "charging" or _state == "flurry") and _gauntlet > 0:
		_gauntlet_next()     # the second phase: no stun, gone and coming again
		return
	if _state == "charging" or _state == "flurry":
		_rush_broken()
		# the hit landed before it broke him: make it up to a swat's
		if _hit_frame == Engine.get_process_frames():
			_swat_frame = -1
			_hurt(_hit_amt * (SWAT_MULT - 1.0))

# A blow landed on him while he stood waiting (2026-11-17, asked for: only a
# melee while he rushes or strikes stuns him; "while just standing still
# waiting, meleeing him should trigger an immediate, point blank flurry"): the
# full flurry, its first strike at once, from where he stands. (The blow's
# damage had already started a provoked charge, and its melee_struck then
# found him charging and stunned him: walking up and hitting him was a free
# stun.)
func _point_blank() -> void:
	_state = "flurry"
	_rushed = false
	_charge_mult = 1.0
	_calm_t = 0.0
	_hit_n = 0
	_hit_t = 0.0
	velocity = Vector3.ZERO
	_hit_waiting = false

# Is a round landing here a headshot? Anywhere above where his head starts,
# leaning with him when he leans into a charge.
# The middle of his head as he is drawn (BEN's turns at the neck).
func _head_at() -> Vector3:
	return _skull.global_transform * (Vector3(0.0, 0.3, 0.0) if _ben != null else Vector3.ZERO)

# What you shoot laid on what you see (2026-12-29, asked for: a round went clean
# through his head). It was one upright capsule: it stopped at his eyes, and he
# leans half a radian into a charge, his head a metre and a half in front of it.
# In a flurry the body of it stands where it always did, for your swing at the
# face that just struck you (_flurry_model), and his head's stays with it while
# his figure rushes round you.
func _fit_hitbox() -> void:
	if _skull == null or not is_instance_valid(_skull):
		return
	var mid := (2.3 + RISE) * 0.5
	if _state == "flurry":
		_body_hit.transform = Transform3D(Basis.IDENTITY, Vector3(0.0, mid, 0.0))
		if Vector2(_lean.position.x, _lean.position.z).length() > 0.3:
			_head_hit.position = Vector3(0.0, 2.2 + RISE, 0.0)
			return
	else:
		_body_hit.transform = _lean.transform * Transform3D(Basis.IDENTITY, Vector3(0.0, mid, 0.0))
	_head_hit.position = global_transform.affine_inverse() * _head_at()

func is_head_point(point: Vector3) -> bool:
	if _dead or point == Vector3.ZERO or _lean == null:
		return false
	if point.distance_to(_head_hit.global_position) < (HEAD_HIT + 0.02) * scale.x:
		return true
	return point.y >= (_lean.global_transform * Vector3(0.0, 1.95 + RISE, 0.0)).y

func take_damage(amount: float, point: Vector3) -> void:
	if _dead:
		return
	var head := is_head_point(point)
	if head:
		amount *= HEADSHOT * Main.head_mult()   # in the face, as the soldiers take one
		get_tree().call_group("game", "note_headshot")
	amount *= Main.mark_mult(self)   # SUNDER: struck by the anti-tank rifle in the last 30 s (main.gd)
	amount = Main.execute(amount, _hp, MAX_HP, true, head)   # EXECUTIONER: finish him faster
	if _state == "stunned":
		if Engine.get_process_frames() == _swat_frame:
			amount *= SWAT_MULT   # the swat itself, landing as it stuns him
			_swat_frame = -1
		else:
			amount *= STUN_MULT   # stunned and open
	_hit_frame = Engine.get_process_frames()
	_hit_amt = amount
	_hit_waiting = _state == "hiding" or _state == "spawn"
	if _hurt(amount):
		return
	if _state == "hiding" or _state == "spawn":
		_begin_charge(true)   # you found him first: he comes, but not at full strength

# The damage itself, after every multiplier; true if it killed him.
func _hurt(amount: float) -> bool:
	Main.dealt(amount, _hp)
	_hp -= amount
	get_tree().call_group("game", "boss_hp", clampf(_hp / MAX_HP, 0.0, 1.0))
	if not _phase2 and _hp > 0.0 and _hp <= MAX_HP * PHASE2_AT:
		_begin_phase2()
	# Keep the last-quarter laugh without losing the rush warning.
	if _hp > 0.0 and _hp <= MAX_HP * 0.25 and _hp + amount > MAX_HP * 0.25:
		Sfx.play_2d(self, _v("laugh"), 4.0, 0.5)
	if _hp <= 0.0:
		_die()
		return true
	return false

const DRAG_T := 1.0             # his death: dragged down through the floor in this long...
const DRAG_DOWN := 4.2          # ...this far, the whole height of him

func _die() -> void:
	_dead = true
	_unshroud()
	get_tree().call_group("game", "flash_hitmarker", true)
	get_tree().call_group("game", "boss_music_end")   # the music box stops (in the story it plays on into his last words)
	get_tree().call_group("game", "boss_defeat_scene", "badman", 1.6)   # (the story: his last words, once he is under; before the kill is reported, so the cleared card waits for it)
	get_tree().call_group("game", "on_boss_killed")
	get_tree().call_group("game", "rout_garrison")    # (the men he brought break and run: bot.gd THE ROUT)
	Sfx.play_2d(self, _v("scream"), 3.0, 0.6)   # dragged down: his death
	Sfx.play_2d(self, _v("gore"), 1.0, 0.8)
	# and down he goes, face up, through the floor
	set_physics_process(false)
	collision_layer = 0
	_hitbox.collision_layer = 0
	_model_home()
	var tw := create_tween().set_parallel()
	tw.tween_property(_lean, "position:y", -DRAG_DOWN, DRAG_T).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_lean, "rotation:x", 0.5, DRAG_T * 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(u: float) -> void: _lean.rotation.z = 0.09 * sin(u * 71.0) * (1.0 - u), 0.0, 1.0, DRAG_T)
	if _ben != null:
		# BEN goes as water does, round and round
		tw.tween_property(_lean, "rotation:y", TAU * 3.0, DRAG_T).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_ben.call("drain", DRAG_T)
	get_tree().create_timer(DRAG_T + 0.05, false).timeout.connect(queue_free)

func _exit_tree() -> void:
	# safety net: never leave the arena shrouded (e.g. scene tear-down mid-fight)
	if not _dead:
		_unshroud()

# ---- the dark closing in, and his face on all of them ----

# The shroud deepens through his twenty-five seconds: the fog thickening and the
# light draining out of everything but the faces, creeping at first and then
# closing in, until it lifts again (in half a second) at the end of a flurry,
# at a rush that came to nothing, or when he is stunned.
func _deepen(delta: float) -> void:
	if not Main.enemies_held():
		_dark_t = minf(_dark_t + delta, _calm_limit())
	var want := _dark_t / _calm_limit()
	_dark_k = move_toward(_dark_k, want, delta * (2.0 if want < _dark_k else 1.0))
	if _env != null and not _env_store.is_empty():
		var k := _dark_k * (0.4 + 0.6 * _dark_k)
		_env.fog_density = lerpf(DARK_FOG[0], DARK_FOG[1], k)
		_env.ambient_light_energy = float(_env_store["amb"]) * lerpf(DARK_FILL[0], DARK_FILL[1], k)
		_env.volumetric_fog_density = lerpf(_vf0, _vf0 * float(DARK_AIR[1]), k)
		_env.tonemap_exposure = float(_env_store["exp"]) * lerpf(1.0, DARK_EYE, k)
		_tell_shroud(k)

func _dark_reset() -> void:
	_dark_t = 0.0

# Anyone in the fight not yet wearing his face gets it (the drones have no
# face to wear it on), and he passes through every one of them.
func _mask_bots() -> void:
	for b in get_tree().get_nodes_in_group("bots"):
		if b == self or b.has_meta("badmask"):
			continue
		b.set_meta("badmask", true)
		if b is PhysicsBody3D:
			add_collision_exception_with(b)   # he goes through his own like smoke: a doorway full of them never holds him
		# worn on the skeleton's own head bone, so it goes down with him when he
		# dies (the head marker a soldier aims with stops where he fell)
		var sk = b.get("_sk")
		if not (sk is Skeleton3D) or bool(b.get("_dead")) or b.get("is_gargoyle") == true:
			continue
		var bone := BoneAttachment3D.new()
		(sk as Skeleton3D).add_child(bone)
		bone.bone_name = "head"
		bone.transform = (sk as Skeleton3D).get_bone_global_pose((sk as Skeleton3D).find_bone("head"))     # (there now: else it lies at his feet till he next moves)
		var mask := _make_mask(b.get("is_brute") == true)
		if b.get("is_runner") == true:
			mask.position = Vector3(0.0, 0.0, -0.02)    # (just out over his jaw guard; -0.075, out on his night sight's tubes, until they were flipped up 2026-11-21)
		bone.add_child(mask)
		_masks.append(bone)

# His face for a man: a black plate strapped over the face, and on it his two
# eyes and his grin in his own burning white, through the same fog. (BEN's wear
# his face too, and his hood.)
func _make_mask(brute := false) -> Node3D:
	if _mask_grin.is_empty():
		for g in _grin:
			_mask_grin.append(_white.duplicate() as StandardMaterial3D)
	if _mask_black == null:
		_mask_black = Build.mat({
			shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, albedo_color = Color(0.0, 0.0, 0.0),
		})
	var root := Node3D.new()
	if _ben != null:
		root.add_child(Ben.mask(0.62 if brute else 0.5))
	else:
		_mask_piece(root, _mask_black, Vector3(0.17, 0.21, 0.02), Vector3(0.0, 0.075, -0.125))
		for sx in [1.0, -1.0]:
			_mask_piece(root, _white, Vector3(MASK_PX * 1.6, MASK_PX * 1.6, 0.01), Vector3(sx * 0.04, 0.115, -0.137))
	for i in _grin.size():
		var g: Array = _grin[i]
		var col: int = g[0]
		for c in ([0] if col == 0 else [col, -col]):
			var row := -1.0 - float(g[1]) if _frown else float(g[1])   # (turned over, once his is: _invert_smile)
			var tooth := _mask_piece(root, _mask_grin[i], Vector3(MASK_PX, MASK_PX, 0.01),
				Vector3(float(c) * MASK_PX, 0.035 + row * MASK_PX, -0.137))
			if _ben != null:
				tooth.add_child(Ben.gum(_mask_black))     # (white on a white face is no clock)
	return root

func _mask_piece(parent: Node3D, mat: Material, size: Vector3, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	Build.props(mi, {
		mesh = bm, material_override = mat, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		position = pos,
	})
	parent.add_child(mi)
	return mi
