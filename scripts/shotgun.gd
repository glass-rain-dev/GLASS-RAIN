extends "res://scripts/gun.gd"
# Double-barreled break-action shotgun (alternate weapon). A boxlock side-by-
# side built the way a gunmaker would put one together: blued tubes under a
# ventilated rib with crowned muzzles and a bead, a case-hardened receiver with
# scroll-engraved side plates and their pins, a top lever, tang safety, gold
# cocking indicators, two triggers inside a bowed guard, and oiled walnut with
# cut checkering at the fore-end and wrist under a rubber pad. Every surface is
# a baked texture (walnut, checkering, case colours, brushed and blued steel)
# rather than a flat colour, because this sits a hand's width from the camera.
#
# It handles like a double gun. The front trigger fires the right barrel, the
# rear the left; each lock's gold indicator drops when its barrel fires. The
# ten pellets go out in an even, round pattern (one down the middle, rings of
# three and six round it) aimed where the crosshair is but leaving the muzzle,
# so what you point at is what you hit. The kick rocks the gun about its butt on
# a heavy spring, and it sways, bobs, carries low at a sprint and comes up from
# below on the draw. The reload is the gun's own: the lever is thumbed over and
# the barrels drop on the hinge, the ejectors throw only the fired hulls (a live
# shell is lifted by the extractor and stays), the support hand fetches one or
# two shells and feeds them home, and the action is swung shut. Pull the trigger
# mid-reload with something to shoot and the gun is snapped shut to take it.

const Projectile = preload("res://scripts/projectile.gd")

const FIRE_RATE := 0.22        # one barrel, then the other: two shells almost together
const PELLETS := 10            # 1 + 3 + 6: see _pattern (12 until 2026-12-15, asked for: 15% fewer)
const PELLET_DAMAGE := 37.4    # x10 = 374 per shell: deletes riflemen, 2 shells ~ a brute (up close: FALLOFF)
const FALLOFF := Vector3(12.0, 30.0, 0.5)   # a pellet's damage: whole to 12 m, down to half by 30 m and on (2026-11-29, asked for: it out-fought every gun to 20 m)
const PELLET_SPEED := 185.0    # effectively instant inside 25 m
const SPREAD := 0.05           # tight combat pattern: most pellets connect to ~15 m
const ADS_SPREAD := 0.022      # aimed: near-slug cluster for mid-range picks
const MOD_PELLETS := 0.15         # each of its two mods: 15% of a plain shell more (2026-12-15, asked for; SCATTERSHOT was 40% more and DRAGON'S BREATH 20% on top)
const SCATTER_SPREAD := 1.4       # SCATTERSHOT (the first mod): a 40% wider pattern
const MAG_SIZE := 2
const PICKUP_AMMO := 4             # four shells
const RESERVE_START := 30
const RESERVE_CAP := 120         # the most carried past the barrels (2026-12-09)
const RELOAD_TWO := 1.6        # both barrels fired: two shells
const RELOAD_ONE := 1.25       # one fired: only its hull is thrown, one shell goes in
const BUFFER := 0.12           # a click this close to the end of the cooldown is held, not dropped
const DRAW_TIME := 0.42
const DRAW_READY := 0.3        # it can fire once the draw is this far along
const AUTO_OPEN := 0.3         # with both barrels fired, the gun breaks itself open after this
const HAND_BLEND := 0.14       # how long a hurried support hand takes back to the fore-end
const HULLS := 6
# Role: burst-spike CQC monster. The AR out-sustains it at range; nothing
# touches it inside 15 m.
const PELLET_COLOR := Color(1.0, 0.85, 0.4)
var _pellet_targets := PackedStringArray(["bots"])

const PIVOT := Vector3(0.0, -0.01, 0.30)     # the kick rocks the gun about its butt, in the shoulder
const HINGE := Vector3(0.0, 0.07, -0.15)     # the barrels break about this pin
const RK_STIFF := 170.0                      # a softer, heavier spring than the pistol's
const RK_DAMP := 19.0
# The reload, as fractions of its length. The action is broken open, the fired
# hulls thrown, the support hand leaves, comes back with the shells and feeds
# them, returns to the fore-end, and the barrels are swung shut.
const R_OPEN := 0.16
const R_EJECT := 0.13
const R_LEAVE := 0.2
const R_AWAY := 0.32
const R_OFFER := 0.46
const R_IN := 0.54
const R_BACK := 0.743   # wrist back under the wood, ready to lift the barrels
const R_CATCH := 0.72   # and only then do the fingers close round it
const R_CLOSE := 0.8
const R_SHUT := 0.87
const COCK_Y := 0.124          # a cocking indicator standing proud; it sinks 3 mm when its lock falls

const ADS_HIP_POS := Vector3(0.26, -0.20, -0.42)
const ADS_AIM_POS := Vector3(0.0, -0.1435, -0.26)  # the top of the bead on the axis: what you aim at sits on it
const ADS_FOV := 64.0
const ADS_SPEED := 13.0
const FLASH_TIME := 0.075

var _sparks: GPUParticles3D
var _breech_smoke: GPUParticles3D
var _wisp: GPUParticles3D       # smoke curling off the muzzle that fired, for a second after
var _wisp_t := 0.0
const WISP_TIME := 1.2
var _settle_t := 0.0             # the hands catching the gun a beat after the kick
var _auto_t := 0.0               # counting down to breaking open on its own after the second barrel
var _live: Array[bool] = [true, true]      # per barrel, left then right: a live shell in it
var _cocked: Array[bool] = [true, true]    # per barrel: its lock is cocked (the indicator stands)
var _to_load: Array[bool] = [false, false] # per barrel: gets a fresh shell this reload
# EXTENDED MAGS: shells held over what the two barrels take. They have no model
# of their own: once both barrels are spent, the spare goes off down one again.
var _spare: int = Main.mag_cap(MAG_SIZE) - MAG_SIZE
var _spare_load := 0             # spare shells this reload adds
var _opened := false             # this reload's events, each once
var _stopped := false
var _ejected := false
var _loaded := false
var _snapped := false
var _skip_load := false          # hurried shut before the shells went in
var _want_close := false         # a trigger pull waiting for the barrels to finish opening
var _muzzles: Array[Marker3D] = []
var _barrels: Node3D            # barrel group that hinges open on reload
var _lever: Node3D              # top opening lever (swings on reload)
var _fences: Array[Node3D] = [] # the round fences behind the breech: put by once it has swung up over them
var _rear_trigger := 0.0
var _trig: Array[Node3D] = []   # per barrel: the rear trigger fires the left, the front the right
var _trig_t: Array[float] = [1.0, 1.0]
var _cock: Array[Node3D] = []   # per barrel: the gold cocking indicator on the top strap
var _fresh: Array[Node3D] = []  # per barrel: the shell head sitting in the chamber
var _held: Node3D               # the shells it brings to the chambers...
var _held_shells: Array[Node3D] = []   # ...one per barrel, shown for the ones being loaded
var _hand_from := Transform3D.IDENTITY
var _hand_blend := 0.0
var _grip_from := 0.0
var _withdraw := false
var _in_hand := Transform3D.IDENTITY
# thrown hulls, pooled: fly, tumble, bounce and lie where they land
var _hulls: Array[Node3D] = []
var _hull_v: Array[Vector3] = []
var _hull_w: Array[Vector3] = []
var _hull_life: Array[float] = []
var _hull_bounce: Array[int] = []
var _hull_idx := 0

const DRAW_SFX := Vector3(-6.0, 0.82, 0.9)    # the draw's sound: dB, pitch from, to
const CYL_SEGS := 20
const TORUS := Vector2i(36, 12)   # its rings: round, and across

func _init() -> void:
	super()
	semi = true              # ADRENALINE is damage on it, not fire rate
	_mag = Main.mag_cap(MAG_SIZE)   # live shells in the chambers, and any spare
	_reserve = RESERVE_START
	_reload_time = RELOAD_TWO

func _prepare() -> void:
	_fire_rate = FIRE_RATE * Main.fire_rate_mult()

func _built() -> void:
	_build_hulls()

func _holster() -> void:
	_reloading = false          # put away mid-reload: the action closes on whatever is in it
	_wisp_t = 0.0
	_settle_t = 0.0
	if _wisp != null:
		_wisp.emitting = false
	_auto_t = 0.0
	_hand_blend = 0.0
	_want_close = false

func _melee_spark(hit: Dictionary) -> String:
	return _spawn_impact(hit, Vector3.INF, 0.8, Color(1.0, 0.8, 0.5))

# The baked furniture, shared by every shotgun this session.
static var _tex: Dictionary = {}
func _textures() -> Dictionary:
	if _tex.is_empty():
		_tex = {
			"walnut": Tex.walnut(910), "check": Tex.checkering(911), "case": Tex.casehardened(912),
			"steel": Tex.gunmetal(913), "shell": Tex.shotshell(914), "rubber": Tex.leather(915),
			"puff": Tex.puff(), "flash": Tex.flash(), "tongue": Tex.tongue(),
		}
	return _tex

# ---- mesh helpers: everything is a box, a cylinder, a squashed cylinder, a
# A cylinder with an elliptical section (rx across, ry deep) - the rounded
# bellies of the fore-end, receiver and stock.
func _ellipse_on(parent: Node3D, mat: StandardMaterial3D, rx: float, ry: float, h: float, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	# (built at its true size and squashed only across: a unit cylinder scaled down
	# took its texture with it, twenty times finer than the parts beside it)
	var m := _cyl_on(parent, mat, rx, h, pos, rot, 28)
	m.scale = Vector3(1.0, 1.0, ry / rx)
	return m

func _sphere_on(parent: Node3D, mat: StandardMaterial3D, r: float, pos: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var sm := SphereMesh.new()
	Build.props(sm, {radius = r, height = r * 2.0, radial_segments = 28, rings = 16, material = _finish.surface(mat)})
	m.mesh = sm
	m.position = pos
	parent.add_child(m)
	return m

func _build_viewmodel() -> void:
	_rig = Node3D.new()
	add_child(_rig)
	_wrist = Node3D.new()
	_wrist.position = PIVOT
	_rig.add_child(_wrist)
	_gun = Node3D.new()
	_gun.position = -PIVOT          # so gun-space coordinates are unchanged at rest
	_wrist.add_child(_gun)
	_barrels = Node3D.new()
	_barrels.position = Vector3(0.0, 0.07, -0.15)   # break-action hinge point
	_gun.add_child(_barrels)
	var blue := _tmat("steel", Color(0.26, 0.27, 0.32), 14.0, 0.34, 0.8, 0.8)     # blued tubes
	var bright := _tmat("steel", Color(0.42, 0.43, 0.45), 14.0, 0.26, 0.9, 0.6)   # polished parts
	var matte := _tmat("steel", Color(0.30, 0.31, 0.34), 30.0, 0.7, 0.6, 1.2)     # file-cut rib
	var case := _tmat("case", Color(1.0, 1.0, 1.0), 6.0, 0.42, 0.5, 1.0)         # receiver
	var walnut := _tmat("walnut", Color(1.0, 1.0, 1.0), 5.0, 0.40, 0.0, 1.0)
	var check := _tmat("check", Color(1.0, 1.0, 1.0), 22.0, 0.60, 0.0, 1.0)
	var brass := _tmat("steel", Color(0.95, 0.72, 0.32), 20.0, 0.30, 0.95, 0.5)
	var rubber := _tmat("rubber", Color(0.06, 0.06, 0.06), 18.0, 0.92, 0.0, 1.2)
	var gold := _plain(Color(1.0, 0.80, 0.36), 0.25, 1.0)
	var bore := _plain(Color(0.012, 0.012, 0.012), 1.0)
	var spacer := _plain(Color(0.88, 0.87, 0.82), 0.55)
	# ===== barrels (hinge open on reload); positions relative to the hinge =====
	for mx in [-0.027, 0.027]:
		_cyl_on(_barrels, blue, 0.0226, 0.60, Vector3(mx, 0.015, -0.29), Vector3(90, 0, 0), 28, 0.0252)   # tube, tapering to the muzzle
		_cyl_on(_barrels, blue, 0.0262, 0.085, Vector3(mx, 0.015, -0.022), Vector3(90, 0, 0), 28)       # the chamber's swell
		_cyl_on(_barrels, bright, 0.0264, 0.004, Vector3(mx, 0.015, -0.066), Vector3(90, 0, 0), 28)     # its edge, struck bright
		_cyl_on(_barrels, bore, 0.0185, 0.03, Vector3(mx, 0.015, -0.576), Vector3(90, 0, 0))      # the bore, black
		_torus_on(_barrels, bright, 0.019, 0.0242, Vector3(mx, 0.015, -0.589), Vector3(90, 0, 0)) # crowned muzzle
		_cyl_on(_barrels, bore, 0.0215, 0.006, Vector3(mx, 0.015, 0.064), Vector3(90, 0, 0))      # chamber mouth
		var mk := Marker3D.new()
		mk.position = Vector3(mx, 0.015, -0.59)
		_barrels.add_child(mk)
		_muzzles.append(mk)
	_part_on(_barrels, blue, Vector3(0.026, 0.036, 0.56), Vector3(0.0, 0.004, -0.29))      # between-barrel web
	_part_on(_barrels, blue, Vector3(0.014, 0.018, 0.50), Vector3(0.0, -0.008, -0.29))     # bottom rib
	_part_on(_barrels, blue, Vector3(0.020, 0.012, 0.56), Vector3(0.0, 0.052, -0.29))      # ventilated top rib
	_part_on(_barrels, matte, Vector3(0.016, 0.004, 0.55), Vector3(0.0, 0.060, -0.29))     # its file-cut face
	for k in 9:
		_part_on(_barrels, blue, Vector3(0.012, 0.010, 0.008), Vector3(0.0, 0.043, -0.06 - float(k) * 0.062))   # rib posts
	_sphere_on(_barrels, brass, 0.0075, Vector3(0.0, 0.066, -0.585))                       # front bead
	_sphere_on(_barrels, brass, 0.005, Vector3(0.0, 0.064, -0.33))                         # mid bead
	_fit(_barrels,_parts.breech)
	_part_on(_barrels, blue, Vector3(0.05, 0.03, 0.06), Vector3(0.0, -0.036, 0.0))         # barrel lump
	_part_on(_barrels, blue, Vector3(0.04, 0.02, 0.03), Vector3(0.0, -0.05, 0.04))         # its hook
	for mx in [-0.027, 0.027]:
		# the shell head in each chamber, brass and primer: there while the chamber
		# holds a shell, live or fired, lifted by the extractor as the action opens
		var sh := Node3D.new()
		sh.position = Vector3(mx, 0.015, 0.0)
		_barrels.add_child(sh)
		_fit(sh,_parts.shell_base)
		_fresh.append(sh)
	# fore-end: a walnut forearm with a rounded belly, checkered both sides,
	# a steel tip with the Anson release and the Deeley latch underneath
	_part_on(_barrels, walnut, Vector3(0.10, 0.052, 0.27), Vector3(0.0, -0.030, -0.20))
	_ellipse_on(_barrels, walnut, 0.05, 0.036, 0.27, Vector3(0.0, -0.046, -0.20), Vector3(90, 0, 0))
	for sxx in [1.0, -1.0]:
		_part_on(_barrels, check, Vector3(0.004, 0.034, 0.15), Vector3(sxx * 0.0505, -0.034, -0.19))
	_part_on(_barrels, bright, Vector3(0.092, 0.05, 0.014), Vector3(0.0, -0.034, -0.342))  # forend tip cap
	_ellipse_on(_barrels, bright, 0.046, 0.034, 0.014, Vector3(0.0, -0.05, -0.342), Vector3(90, 0, 0))
	_cyl_on(_barrels, bright, 0.006, 0.014, Vector3(0.0, -0.050, -0.352), Vector3(90, 0, 0))   # Anson button
	_part_on(_barrels, bright, Vector3(0.05, 0.03, 0.02), Vector3(0.0, -0.064, -0.09))        # Deeley latch
	_part_on(_barrels, case, Vector3(0.072, 0.024, 0.062), Vector3(0.0, -0.03, -0.04))       # the fore-end iron, against the knuckle
	_ellipse_on(_barrels, case, 0.036, 0.016, 0.062, Vector3(0.0, -0.042, -0.04), Vector3(90, 0, 0))
	for sxx in [1.0, -1.0]:
		_part_on(_barrels, bright, Vector3(0.002, 0.012, 0.05), Vector3(sxx * 0.0362, -0.03, -0.04))   # its bright border
		_cyl_on(_barrels, bright, 0.0032, 0.003, Vector3(sxx * 0.0368, -0.03, -0.062), Vector3(0, 0, 90))   # a screw
	# ===== receiver / action (fixed) =====
	_fit(_gun,_parts.action)
	_gcyl(case, 0.027, 0.094, Vector3(0.0, 0.052, -0.15), Vector3(0, 0, 90), 28)    # the knuckle the barrels turn on
	_gpart(case, Vector3(0.09, 0.03, 0.05), Vector3(0.0, 0.03, -0.17))             # the bar under the breech
	_ellipse_on(_gun, case, 0.049, 0.03, 0.19, Vector3(0.0, 0.012, -0.05), Vector3(90, 0, 0))   # rounded belly
	for mx in [-0.027, 0.027]:
		_gcyl(bore, 0.004, 0.004, Vector3(mx, 0.085, -0.09), Vector3(90, 0, 0))     # firing-pin holes
	for mx in [-0.027, 0.027]:
		_fences.append(_sphere_on(_gun, case, 0.03, Vector3(mx, 0.098, -0.115)))
	_gcyl(bright, 0.011, 0.108, Vector3(0.0, 0.07, -0.15), Vector3(0, 0, 90))      # hinge pin
	_gcyl(gold, 0.003, 0.002, Vector3(0.0, 0.124, 0.03), Vector3(0, 0, 0))         # its gold dot
	for mx in [-0.006, 0.006]:
		var ci := Node3D.new()                                                     # cocking indicators: one per lock,
		ci.position = Vector3(mx, COCK_Y, -0.02)                                    # standing while it is cocked
		_gun.add_child(ci)
		_part_on(ci, gold, Vector3(0.004, 0.003, 0.012), Vector3.ZERO)
		_cock.append(ci)
	_lever = Node3D.new()
	_lever.position = Vector3(0.0, 0.108, -0.045)   # kept below the rib's sight line
	_gun.add_child(_lever)
	_fit(_lever,_parts.top_lever)
	_gpart(case, Vector3(0.032, 0.012, 0.11), Vector3(0.0, 0.004, 0.02))          # trigger plate
	_torus_on(_gun, bright, 0.0275, 0.034, Vector3(0.0, 0.002, 0.03), Vector3(0, 0, 90)).scale = Vector3(1.0, 1.0, 1.5)   # guard bow
	# the triggers, each on its own pivot under the plate so it breaks rearward:
	# the rear one fires the left barrel, the gold front one the right
	for tz in [0.038, 0.014]:
		var tp := Node3D.new()
		tp.position = Vector3(0.0, 0.002, tz)
		_gun.add_child(tp)
		if tz > 0.02:
			_part_on(tp, bright, Vector3(0.006, 0.024, 0.006), Vector3(0.0, -0.012, 0.0), Vector3(-8, 0, 0))    # rear trigger
		else:
			_part_on(tp, gold, Vector3(0.006, 0.026, 0.006), Vector3(0.0, -0.012, 0.0), Vector3(-18, 0, 0))     # front trigger, gold
		_trig.append(tp)
	# ===== stock (fixed): wrist, checkered grip, comb with a cast-off cheek,
	# an oval escutcheon, the white-line spacer and the rubber pad =====
	_ellipse_on(_gun, walnut, 0.026, 0.042, 0.12, Vector3(0.0, 0.03, 0.10), Vector3(104, 0, 0))   # wrist
	for sxx in [1.0, -1.0]:
		_part_on(_gun, check, Vector3(0.003, 0.03, 0.06), Vector3(sxx * 0.0265, 0.022, 0.10), Vector3(14, 0, 0))
	_gpart(walnut, Vector3(0.06, 0.11, 0.21), Vector3(0.0, 0.0, 0.225), Vector3(6, 0, 0))     # stock body
	_ellipse_on(_gun, walnut, 0.03, 0.02, 0.20, Vector3(0.0, 0.053, 0.22), Vector3(96, 0, 0))   # comb
	_ellipse_on(_gun, walnut, 0.03, 0.02, 0.20, Vector3(0.0, -0.056, 0.225), Vector3(96, 0, 0))  # toe line
	_gpart(walnut, Vector3(0.05, 0.045, 0.12), Vector3(0.028, 0.045, 0.20), Vector3(6, 0, 0))   # cheek (cast-off)
	for sxx in [1.0, -1.0]:
		_ellipse_on(_gun, walnut, 0.012, 0.024, 0.05, Vector3(sxx * 0.024, 0.04, 0.068), Vector3(90, 0, 0))   # drop points behind the plates
	_ellipse_on(_gun, gold, 0.012, 0.008, 0.002, Vector3(0.031, 0.0, 0.19), Vector3(0, 0, 90))  # escutcheon
	_gpart(spacer, Vector3(0.064, 0.13, 0.006), Vector3(0.0, -0.01, 0.332))                   # white-line spacer
	_gpart(rubber, Vector3(0.062, 0.135, 0.028), Vector3(0.0, -0.01, 0.349))                  # recoil pad
	_gcyl(bright, 0.007, 0.016, Vector3(0.0, -0.062, 0.28), Vector3(90, 0, 0))                # sling swivel stud
	_torus_on(_gun, bright, 0.006, 0.009, Vector3(0.0, -0.074, 0.28), Vector3(0, 90, 0))      # its ring
	_build_hands()

# ---------------------------------------------------------------- hands ----
# The shared gloved hands (hands.gd). The firing hand closes round the wrist of
# the stock, palm on the right, fingers under, index on the front trigger and
# thumb along the left of the tang. The support hand cradles the fore-end palm
# up, so it rides the barrels down when the action breaks; for the reload it
# drops away, comes back with two shells, feeds them into the chambers and
# returns to swing the action shut.

# The stock's wrist: its centre, and its outline across and deep...
const WRIST_O := Vector3(0.0, 0.03, 0.10)
const WRIST_C := Vector2(0.0, 0.0)
const WRIST_H := Vector2(0.027, 0.042)
const WRIST_K := 0.022
# ...and the fore-end's, in barrel space (deep, across: the pivot's X is down).
const FORE_O := Vector3(0.0, -0.034, -0.17)
const FORE_C := Vector2(0.0, 0.0)
const FORE_H := Vector2(0.044, 0.0525)
const FORE_K := 0.026
const SUP_FORE := Vector3(-0.53, -0.52, 0.67)
const OUT_BY := Vector3(-0.24,0.0,0.05)      # the way back to the wood: out from the action, in the gun's space...
const UP_FROM := Vector3(-0.09,-0.26,0.0)    # ...and up to the fore-end from under it, in the barrels'

func _build_hands() -> void:
	var h := Hands.new("shotgun")
	# ---- the firing hand, under a pivot whose Y runs forward along the wrist ----
	var wp := Node3D.new()
	wp.transform = Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0.242, -0.970), Vector3(0, 0.970, 0.242)), WRIST_O)
	_gun.add_child(wp)
	var to_w := wp.transform.affine_inverse()
	var mcp: Array = []
	var ij := [to_w * Vector3(0.041, 0.0334, 0.0658), to_w * Vector3(0.036, -0.004, 0.036),
		to_w * Vector3(0.014, -0.015, 0.004), to_w * Vector3(-0.01, -0.017, 0.0)]
	_index_links = h.trigger_finger(wp, ij, 0.0125, Vector3.RIGHT)
	mcp.append(ij[0])
	for f in [[0.007, 0.0138, 0.005, [0.064, 0.041, 0.033]],
			[-0.019, 0.0133, 0.005, [0.061, 0.039, 0.031]],
			[-0.043, 0.0117, 0.008, [0.050, 0.033, 0.027]]]:
		mcp.append(h.wrap_finger(wp, f[0], f[1], f[2], f[3], 1.0, WRIST_C, WRIST_H, WRIST_K))
	var dors := Vector3(1.0, 0.0, -0.4).normalized()
	var wrist := h.hand_body(wp, mcp, dors, Vector3(0.3, -1.0, 0.6), Vector3(0.0, -1.4, -0.6),
		to_w.basis * Vector3(0.55, -0.62, 0.55), true)
	_main_arm = h.forearm
	# the web over the top of the wrist, from the knuckles round to the thumb
	h.loft(wp, h.m["fabric"], [to_w * Vector3(0.045, 0.05, 0.08), to_w * Vector3(0.028, 0.074, 0.098),
		to_w * Vector3(0.002, 0.08, 0.108)],
		[Vector2(0.014, 0.012), Vector2(0.016, 0.013), Vector2(0.016, 0.013)], to_w.basis * Vector3(0.6, 0.8, 0.0))
	_grip_thumb = h.thumb(wp, [wrist.lerp(mcp[0], 0.45), to_w * Vector3(-0.01, 0.075, 0.11),
		to_w * Vector3(-0.032, 0.062, 0.088), to_w * Vector3(-0.046, 0.056, 0.06),
		to_w * Vector3(-0.056, 0.052, 0.038)], 0.0136, to_w.basis * Vector3(-0.6, 0.8, 0.0))

	# ---- the support hand: its own node, which rides the barrels ----
	_support = Node3D.new()
	_gun.add_child(_support)
	var fp := Node3D.new()                        # X down, Y back along the fore-end, Z left
	fp.transform = Transform3D(Basis(Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)), FORE_O)
	_support.add_child(fp)
	h.load_by_hand = true
	var smcp: Array = []
	for f in [[-0.042, 0.0128, -0.01, [0.070, 0.044, 0.034]],
			[-0.016, 0.0134, -0.012, [0.074, 0.046, 0.036]],
			[0.010, 0.0128, -0.01, [0.070, 0.044, 0.034]],
			[0.034, 0.0112, -0.004, [0.058, 0.037, 0.029]]]:
		var finger := h.jointed_finger(fp, f[0], f[1], f[2], f[3], 1.0, FORE_C, FORE_H, FORE_K)
		_fingers.append(finger)
		smcp.append(finger["knuckle"])
	_ap0 = fp.transform
	_fore_ap = (_ap0.basis.inverse() * SUP_FORE).normalized()
	_wrist_ap = h.hand_body(fp, smcp, Vector3(0.74, 0.0, -0.67), Vector3.BACK, Vector3(0.0, 0.5, 0.0), _fore_ap, true, true)
	_forearm = h.forearm
	# Oppose the thumb at the index knuckle so it can reach over a shell
	# without dragging the palm around to the other side of the hand.
	h.thumb(fp, [Vector3(0.077,-0.004,0.045),Vector3(0.043,-0.031,0.046),Vector3(0.017,-0.046,0.061),
		Vector3(-0.008,-0.072,0.063),Vector3(-0.018,-0.098,0.064)],0.0136,Vector3(-0.5,0.0,0.85))
	# Loose hulls stay in gun space, independent of the wrist.
	_held = Node3D.new()
	_held.visible = false
	_gun.add_child(_held)
	for mx in [-0.027, 0.027]:
		var s := _shell_mesh()
		s.position = Vector3(mx, 0.0, 0.0)
		_held.add_child(s)
		_held_shells.append(s)

# A 12-gauge shell, sized to these chambers: a red hull with a brass head, rim
# and primer, its axis along Z with the head toward +Z.
func _shell_mesh() -> Node3D:
	var t := _textures()
	if not t.has("hull_mat"):
		t["hull_mat"] = _tmat("shell", Color(1.0, 1.0, 1.0), 24.0, 0.4, 0.0, 1.0)
		t["brass_mat"] = _tmat("steel", Color(0.95, 0.72, 0.32), 20.0, 0.30, 0.95, 0.5)
	var s := Node3D.new()
	_cyl_on(s, t["hull_mat"], 0.018, 0.075, Vector3.ZERO, Vector3(90, 0, 0), 16)
	_cyl_on(s, t["brass_mat"], 0.0195, 0.02, Vector3(0.0, 0.0, 0.03), Vector3(90, 0, 0), 16)
	_fit(s,_parts.shell_base).position.z = -0.0285
	return s

# The index supports the hulls, the thumb comes over their left side and
# the other fingers curl into the palm. Press the rims with the pads, then
# open the hand on its way out. Only close on the wood as the wrist rolls in.
const REACH := [Vector3(-0.21,-0.77,-0.02),Vector3(-0.16,-0.58,0.09),
	Vector3(-0.08,-0.38,0.15),Vector3(0.03,-0.31,0.21),Vector3(-0.25,0,0.1),Vector3(0,0,0),-0.062]
const PAIR := [Vector3(0.04,-0.07,0.16),Vector3(0.08,0.11,0.23),
	Vector3(0.23,0.51,0.47),Vector3(0.35,0.56,0.47),Vector3(1.04,-0.55,0.48),Vector3(0.15,0,0),0.086]
const SINGLE := [Vector3(0.17,0.21,0.23),Vector3(0.16,0.4,0.34),
	Vector3(0.27,0.55,0.56),Vector3(0.35,0.6,0.52),Vector3(1.0,0.02,0.43),Vector3(0.22,0,0),0.045]
const PRESS := [Vector3(0.04,-0.15,0.09),Vector3(0.04,0.19,0.26),
	Vector3(0.62,0.41,0.52),Vector3(0.68,0.62,0.57),Vector3(1.49,0.22,0.81),Vector3(0.19,0,0),0.055]
const PRESS_ONE := [Vector3(0.14,0.18,0.31),Vector3(0.19,0.39,0.48),
	Vector3(0.67,0.47,0.51),Vector3(0.75,0.63,0.56),Vector3(1.37,0.27,0.56),Vector3(0.22,0,0),0.036]
const PEEL := [Vector3(-0.26,-0.44,0.02),Vector3(-0.15,-0.23,0.14),
	Vector3(0.09,0.14,0.37),Vector3(0.2,0.28,0.41),Vector3(0.78,-0.04,0.33),Vector3(0.08,0,0),-0.037]

func _shell_grip(u: float, both: bool, weight: float) -> void:
	var hold := PAIR if both else SINGLE
	var seat := PRESS if both else PRESS_ONE
	if u < 0.25:
		Hands.transfer(_fingers,Hands.HOME,REACH,inverse_lerp(0.157,0.25,u),weight)
	elif u < 0.36:
		Hands.transfer(_fingers,REACH,hold,inverse_lerp(0.25,0.334,u),weight)
	elif u < R_IN:
		Hands.transfer(_fingers,hold,seat,inverse_lerp(0.461,R_IN,u),weight)
	elif u < 0.603:
		Hands.transfer(_fingers,seat,PEEL,inverse_lerp(R_IN,0.603,u),weight)
	elif u < R_CATCH:
		Hands.transfer(_fingers,PEEL,REACH,inverse_lerp(0.61,0.69,u),weight)
	else:
		Hands.transfer(_fingers,REACH,Hands.HOME,inverse_lerp(R_CATCH,R_CATCH+0.06,u),weight)

# Reference the back of the rim throughout. In barrel space the seated
# head is 71 mm behind the hinge, plus the extractor lift while open.
func _delivery(rest: Transform3D, u: float, centre: float, both: bool) -> Transform3D:
	var rise := smoothstep(R_AWAY,R_OFFER,u)
	var push := smoothstep(0.443,R_IN,u)
	var slide := smoothstep(0.455,R_IN,u)
	var swing := 1.0-rise
	var seat := 0.071 + 0.008*minf(-_barrels.rotation.x/0.7,1.0)
	var target := rest*Vector3(centre,0.015,seat + 0.090*(1.0-push))
	var low := rest*FORE_O + Vector3(-0.103,-0.36,0.205)
	# (up beside the action first, then in over its top: cut straight across, the
	# knuckles went through the corner of it)
	var climb := smoothstep(R_AWAY,R_OFFER-0.03,u)
	var across := smoothstep(R_AWAY+0.04,R_OFFER,u)
	var rim := Vector3(lerpf(low.x,target.x,across),lerpf(low.y,target.y,climb),lerpf(low.z,target.z,rise))
	rim += Vector3(-0.133*sin(PI*across),0.04*sin(PI*climb),0.059*sin(PI*rise))
	var angle := Vector3(0.24,0.16,-0.09)*swing + Vector3(0,0.12,-0.09)*sin(PI*rise)
	var shells := Transform3D(rest.basis*Basis.from_euler(angle),rim)
	_held.transform = shells
	for i in 2:
		var side := 2*i-1
		# Bring the rims together in the hand. Let the right nose lead by a
		# few millimetres until both are guided by the chamber walls.
		var lead := (1.0-smoothstep(0.454,0.514,u)) if both else 0.0
		_held_shells[i].position = Vector3(side*(0.027-0.005*swing) if both else 0.0,0,-0.0425-side*0.004*lead)
		_held_shells[i].rotation.y = -side*0.085*swing if both else 0.0
	# The local palm axes on this horizontal fore-end point down and aft.
	# Turn to a thumb-up pinch in the shell frame. During insertion the case
	# slides through the fingers while the hand stays in front of the breech.
	var carry := Vector3(0.007,-0.071,0.023) if both else Vector3(0.001,-0.068,0.018)
	var press := Vector3(-0.004,-0.05,0.072) if both else Vector3(0.002,-0.051,0.067)
	var grip := Vector3(0.16,-0.48,0.18) if both else Vector3(0.22,-0.45,0.27)
	var palm := Basis.from_euler(grip.lerp(Vector3(0.14,-0.38,0.23),slide))*Basis(Vector3.BACK,PI)
	# Rolled back about the rims, so the lower fingers lie over the action's top.
	var roll := Basis(Vector3.RIGHT,-0.45)
	var hold := roll*carry.lerp(press,slide) + Vector3(0,0.014,0)
	return shells*Transform3D(roll*palm,hold)*_ap0.affine_inverse()

func _pose_support(u: float) -> void:
	var rest := _barrels.transform
	var t := rest
	var loading := _reloading and not _skip_load
	var both := _to_load[0] and _to_load[1]
	var centre := 0.0 if both else (0.027 if _to_load[1] else -0.027)
	_held.visible = loading and u>=R_AWAY and u<R_IN
	if loading and u>=R_LEAVE and u<R_BACK:
		var delivery := _delivery(rest,clampf(u,R_AWAY,R_IN),centre,both)
		if u<R_AWAY:
			t = _round(rest,delivery,smoothstep(R_LEAVE,R_AWAY,u),Vector3(-0.08,-0.04,0.0))
		elif u<R_IN:
			t = delivery
		else:
			# Clear the action thumb-up. Move first, then roll underneath as
			# the heel of the glove comes in beside the fore-end.
			var lift := smoothstep(R_IN,0.585,u)
			delivery.origin += rest.basis*Vector3(-0.056,0.005,0.05)*lift
			t = _homeward(delivery,rest,smoothstep(0.557,R_BACK,u),smoothstep(0.6,0.71,u))
	if _hand_blend>0.0:
		var phase := 1.0-_hand_blend/HAND_BLEND
		var back := smoothstep(0.0,1.0,phase)
		if _withdraw:
			# Interrupted with a live barrel. Take the unspent shell down
			# with the hand, let go below the frame and catch the fore-end.
			t = _homeward(_hand_from,rest,back,smoothstep(0.23,1.0,phase),3.2)
			_held.transform = t*_in_hand
			_held.visible = back < 0.5
			_shell_grip(_grip_from,both,1.0-smoothstep(0.48,1.0,back))
		else:
			t = _homeward(_hand_from,rest,back,back)
			if _grip_from >= R_IN:
				_shell_grip(lerpf(_grip_from,maxf(_grip_from,R_CATCH+0.06),phase),both,1.0)     # (the same way home, hurried)
			else:
				_shell_grip(_grip_from,both,1.0-smoothstep(0.75,1.0,phase))
	elif loading or _hand_live:
		_shell_grip(u if loading else 0.0,both,1.0)
	_hand_live = loading or _hand_blend > 0.0
	_support.transform = t
	_aim_forearm(t,0.78*smoothstep(0.0,0.21,(t*FORE_O).distance_to(rest*FORE_O)) + 0.16*_open_k(u))

# Swing about the palm instead of the origin near the hinge.
func _round(a: Transform3D, b: Transform3D, k: float, bow: Vector3, turn := -1.0) -> Transform3D:
	var basis := a.basis.slerp(b.basis,k if turn<0.0 else turn)
	var palm := (a*FORE_O).lerp(b*FORE_O,k) + bow*(2.0*k*(1.0-k))
	return Transform3D(basis,palm-basis*FORE_O)

# Back to the fore-end: out to the left and down past the action, then up under
# the wood, square to it, so the open fingers go round it and never through.
func _homeward(a: Transform3D, b: Transform3D, k: float, turn: float, deep := 1.0) -> Transform3D:
	var from := a*FORE_O
	var to := b*FORE_O
	var far := minf(1.0,from.distance_to(to)*4.0)
	var palm := from.bezier_interpolate(from+OUT_BY*far,to+b.basis*UP_FROM*deep*far,to,k)
	var basis := a.basis.slerp(b.basis,turn)
	return Transform3D(basis,palm-basis*FORE_O)

# ---- the muzzle blast, in layers, all riding the barrels at the muzzle ----
func _build_fx() -> void:
	var t := _textures()
	# two tongues of flame crossed down the barrel axis
	_make_flash(_barrels, Vector3.ZERO, Color(1.0, 0.9, 0.7, 0.85), 0.16, [
		[Vector3(0.0, 90.0, 0.0), Vector3(0.0, 0.0, -0.17), Vector2(0.36, 0.085)],
		[Vector3(90.0, 90.0, 0.0), Vector3(0.0, 0.0, -0.17), Vector2(0.36, 0.085)],
	], Color(1.0, 0.72, 0.4), 5.5)
	# smoke: a puff that stays in the world and drifts up
	_smoke = _puff_emitter(t["puff"], 18, 0.9, Vector3(0.0, 0.0, -1.0), 24.0, 2.0, 4.5, 0.07, 0.16,
		Color(0.72, 0.70, 0.68, 0.45), Color(0.5, 0.5, 0.52, 0.0), Vector3(0.0, 0.35, 0.0))
	_flash_root.add_child(_smoke)
	# embers: bright specks thrown forward that fall away
	_sparks = _spark_emitter(t["flash"])
	_flash_root.add_child(_sparks)
	# a wisp out of the open chambers on reload
	_breech_smoke = _puff_emitter(t["puff"], 8, 0.9, Vector3(0.0, 1.0, 0.6), 35.0, 0.5, 1.2, 0.04, 0.08,
		Color(0.48, 0.47, 0.46, 0.28), Color(0.4, 0.4, 0.42, 0.0), Vector3(0.0, 0.5, 0.0))
	_breech_smoke.position = Vector3(0.0, 0.03, 0.07)
	_barrels.add_child(_breech_smoke)
	# the muzzle's wisp: a thin, slow thread of smoke that hangs where it left
	_wisp = _puff_emitter(t["puff"], 22, 1.3, Vector3(0.0, 0.25, -1.0), 12.0, 0.08, 0.3, 0.025, 0.06,
		Color(0.66, 0.65, 0.64, 0.22), Color(0.55, 0.55, 0.57, 0.0), Vector3(0.0, 0.42, 0.0))
	Build.props(_wisp, {one_shot = false, explosiveness = 0.0})
	_barrels.add_child(_wisp)
	_set_flash(false)

func _puff_emitter(tex: Texture2D, amount: int, life: float, dir: Vector3, spread: float, v0: float, v1: float,
		s0: float, s1: float, c0: Color, c1: Color, grav: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	Build.props(p, {
		amount = amount, lifetime = life, one_shot = true, explosiveness = 0.92, emitting = false,
		local_coords = false,
	})
	var pm := ParticleProcessMaterial.new()
	Build.props(pm, {
		direction = dir, spread = spread, initial_velocity_min = v0, initial_velocity_max = v1, gravity = grav,
		damping_min = 2.5, damping_max = 4.0, scale_min = s0, scale_max = s1,
	})
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.35))
	sc.add_point(Vector2(0.3, 0.8))
	sc.add_point(Vector2(1.0, 1.0))
	var sct := CurveTexture.new()
	sct.curve = sc
	Build.props(pm, {
		scale_curve = sct, angle_min = 0.0, angle_max = 360.0, angular_velocity_min = -40.0,
		angular_velocity_max = 40.0,
	})
	var g := Gradient.new()
	g.set_color(0, c0)
	g.set_color(1, c1)
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	var m := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_texture = tex, vertex_color_use_as_albedo = true,
		billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES, billboard_keep_scale = true,
		cull_mode = BaseMaterial3D.CULL_DISABLED,
	})
	q.material = m
	p.draw_pass_1 = q
	return p

func _spark_emitter(tex: Texture2D) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	Build.props(p, {
		amount = 30, lifetime = 0.45, one_shot = true, explosiveness = 1.0, emitting = false,
		local_coords = false,
	})
	var pm := ParticleProcessMaterial.new()
	Build.props(pm, {
		direction = Vector3(0.0, 0.0, -1.0), spread = 13.0, initial_velocity_min = 11.0,
		initial_velocity_max = 24.0, gravity = Vector3(0.0, -9.0, 0.0), damping_min = 5.0, damping_max = 9.0,
		scale_min = 0.02, scale_max = 0.05,
	})
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.85, 0.5, 1.0))
	g.set_color(1, Color(1.0, 0.35, 0.08, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	var m := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		blend_mode = BaseMaterial3D.BLEND_MODE_ADD, albedo_texture = tex, vertex_color_use_as_albedo = true,
		billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES, billboard_keep_scale = true,
	})
	q.material = m
	p.draw_pass_1 = q
	return p

func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	add_child(_hud_layer)
	_ammo_label = Hud.ammo(_hud_layer, "SHOTGUN", Main.mag_cap(MAG_SIZE))

func _physics_process(delta: float) -> void:
	delta *= Main.mine                # (REMEMBRANCE: your own clock)
	_update_hulls(delta)              # thrown hulls keep falling after you switch away
	if not active:
		return
	_sync_barrels()
	_cooldown = maxf(0.0, _cooldown - delta)
	_buffer = maxf(0.0, _buffer - delta)
	_draw_t = minf(_draw_t + delta, DRAW_TIME)
	_since_shot += delta
	_trig_t[0] += delta
	_trig_t[1] += delta
	_hand_blend = maxf(0.0, _hand_blend - delta)
	if _wisp_t > 0.0:
		_wisp_t -= delta
		if _wisp_t <= 0.0:
			_wisp.emitting = false
	if _settle_t > 0.0:
		_settle_t -= delta
		if _settle_t <= 0.0:
			_rpv -= 1.4                  # the hands catch the rise and haul the barrels back down
			_rbv -= 0.35

	# ---- input: the reload, then the triggers (a click held briefly if it came
	#      in early; a click mid-reload snaps the gun shut to take the shot) ----
	if _reloading:
		_reload_t += delta
		if _want_close:
			_hurry()
		_reload_events()
		if _reload_t >= _reload_time:
			_finish_reload()
	elif _auto_t > 0.0:
		_auto_t -= delta
		if _auto_t <= 0.0:
			_start_reload()
	if Input.is_action_just_pressed("reload"):
		_start_reload()
	if Input.is_action_just_pressed("fire"):
		_buffer = BUFFER
		if _reloading:
			_want_close = true
			_hurry()
	if _buffer > 0.0 and _cooldown <= 0.0 and not _reloading and _draw_t >= DRAW_READY:
		_buffer = 0.0
		if _mag > 0:
			_fire()
		else:
			_trig_t[1] = 0.0                  # the front trigger goes back on a fired lock: nothing
			Sfx.play_2d(self, "dry_fire", -6.0, randf_range(0.8, 0.86))
			_start_reload()

	# ---- aim ----
	var want_aim := Input.is_action_pressed("aim") and not _reloading and _draw_t >= DRAW_READY
	_aim_toward(want_aim, delta)

	_animate(delta)
	_update_flash(delta)

# The blast flickers for a few frames, the light dying with it.
func _update_flash(delta: float) -> void:
	if _flash_t <= 0.0:
		return
	_flash_t -= delta
	var f := clampf(_flash_t / FLASH_TIME, 0.0, 1.0)
	_flash_star.scale = Vector3.ONE * randf_range(0.75, 1.25) * (0.5 + 0.7 * f)
	for tq in _tongues:
		tq.scale = Vector3(randf_range(0.8, 1.2) * (0.55 + 0.6 * f), randf_range(0.8, 1.15), 1.0)
	_tongue_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.35 + 0.65 * f)
	_flash_light.light_energy = 9.0 * f
	if _flash_t <= 0.0:
		_set_flash(false)

# How the gun moves with you (the base's _carry reads it): the recoil pivot,
# the landing dip [pitch, push], the lag behind your aim [gain, limit, follow]
# and how much of it is left aimed, the stride bob [x, y, roll] and how much
# aimed, the stride's rate [base, per m/s], breathing [rate; height, pitch],
# the sprint carry [in, out; pose] and the pose it is drawn up from.
const FEEL := {
	"gesture": Vector4(0.69, 0.86, 0.19, 0.82),
	"wrist": PIVOT, "land": Vector2(3.0, 0.3), "sway": Vector3(0.014, 0.12, 7.0), "sway_aim": 0.35,
	"bob": Vector3(0.01, 0.012, 0.025), "bob_aim": 0.25, "stride": Vector2(3.0, 0.7),
	"breath_rate": 0.0015, "breath": Vector2(0.002, 0.005), "sprint_rate": Vector2(7.0, 14.0),
	"sprint_pos": Vector3(-0.04, -0.03, 0.03), "sprint_rot": Vector3(-0.36, 0.4, 0.3),
	"draw_pos": Vector3(0.0, -0.26, 0.06), "draw_rot": Vector3(-0.9, 0.0, 0.5),
}

func _animate(delta: float) -> void:
	# ---- recoil, on a heavy spring, rocking the gun about its butt ----
	# the gun moving with you (base: _carry): [sway, bob and breath, the carry and the draw]
	var c := _carry(delta)

	# ---- the reload: the break, and the gun brought in and canted toward you ----
	var u := clampf(_reload_t / _reload_time, 0.0, 1.0) if _reloading else 0.0
	var open := _open_k(u) if _reloading else 0.0
	var tilt := smoothstep(0.0, 0.14, u) * (1.0 - smoothstep(R_SHUT, 1.0, u)) if _reloading else 0.0
	var lever := smoothstep(0.0, 0.05, u) * (1.0 - smoothstep(R_SHUT - 0.02, R_SHUT + 0.03, u)) if _reloading else 0.0

	var rp: Vector3 = c[0] + c[2]
	var rr: Vector3 = c[1] + c[3]
	# a long gun turns about its butt in the shoulder, not about its middle...
	var rb := Basis.from_euler(rr)
	var carry := Transform3D(rb, rp + PIVOT - rb * PIVOT)
	# ...except to load it: the stock drops under the arm and the gun turns up
	# about the hinge, so the dropped barrels hang level and the open chambers
	# come up facing you, brought in toward the chest
	# the flick that throws the hulls: the breech jerked up and back at the eject,
	# and the gun rocked past level as the hands bring it shut and up again
	var flick := _bump(u, R_EJECT - 0.04, R_EJECT + 0.1) if _reloading else 0.0
	var after := _bump(u, R_SHUT - 0.01, 1.0) if _reloading else 0.0
	var tb := Basis.from_euler(Vector3(0.45, 0.15, 0.35) * tilt + Vector3(0.22, -0.05, 0.08) * flick + Vector3(-0.07, 0.0, -0.05) * after)
	var load := Transform3D(tb, Vector3(-0.12, 0.06, 0.04) * tilt + Vector3(0.0, 0.02, 0.025) * flick + HINGE - tb * HINGE)
	_rig.transform = carry * load

	_barrels.rotation.x = -0.7 * open
	for f in _fences:
		f.visible = open < 0.5          # (the shells come in where they stand)
	_lever.rotation.y = lever * 0.6 - 0.14 * (_bump(u, R_SHUT - 0.02, R_SHUT + 0.09) if _reloading else 0.0)   # it snaps back past centre
	_pose_support(u)

	# ---- the locks: the triggers break rearward, the indicators stand or sink ----
	for i in 2:
		if _trig_t[i] < 0.06:
			_trig[i].rotation.x = -0.35
		else:
			_trig[i].rotation.x = lerpf(_trig[i].rotation.x, 0.0, 1.0 - exp(-22.0 * delta))
		var cy := COCK_Y if _cocked[i] else COCK_Y - 0.003
		_cock[i].position.y = lerpf(_cock[i].position.y, cy, 1.0 - exp(-40.0 * delta))
		_fresh[i].position.z = 0.008 * minf(open, 1.0)   # the extractor lifts the heads as it opens
	var rear := not _live[1] and (_live[0] or _trig_t[0] < 0.12) and _trig_t[1] > 0.08
	_rear_trigger = lerpf(_rear_trigger,1.0 if rear else 0.0,1.0-exp(-23.0*delta))
	_press(_index_links,_trig[0 if rear else 1],_grip_thumb,_rear_trigger)
	var unlock := smoothstep(0.0,0.05,u)*(1.0-smoothstep(0.075,0.17,u))
	_grip_thumb.rotation.x += 0.52*unlock
	_grip_thumb.rotation.z = -0.42*unlock

# A smooth hump from 0 at `a` to 1 halfway and back to 0 at `b`.
func _bump(u: float, a: float, b: float) -> float:
	if u <= a or u >= b:
		return 0.0
	return sin(PI * (u - a) / (b - a))

# The barrels on the hinge through the reload: dropped open with a little
# bounce off the stop, held, then swung up hard into the breech.
func _open_k(u: float) -> float:
	if u < R_OPEN:
		return smoothstep(0.0, R_OPEN, u) * 1.07
	if u < R_OPEN + 0.07:
		return lerpf(1.07, 1.0, smoothstep(R_OPEN, R_OPEN + 0.07, u))
	if u < R_CLOSE:
		return 1.0 + 0.07 * smoothstep(R_CLOSE - 0.07, R_CLOSE, u)   # let down a touch, to swing them up
	var k := clampf((u - R_CLOSE) / (R_SHUT - R_CLOSE), 0.0, 1.0)
	return 1.07 * (1.0 - k * k)

# The reload's moments, each once: the action breaking (which cocks both locks),
# the barrels fetching up on the stop, the fired hulls thrown, the new shells
# seated, and the action locking shut.
func _reload_events() -> void:
	var u := _reload_t / _reload_time
	if not _opened and u >= 0.02:
		_opened = true
		_cocked[0] = true
		_cocked[1] = true
		Sfx.play_2d(self, "sg_open", -3.0, randf_range(0.97, 1.03))
	if not _stopped and u >= R_OPEN:
		_stopped = true
		_rpv -= 1.6                          # the barrels' weight fetching up on the stop
	if not _ejected and u >= R_EJECT:
		_ejected = true
		var thrown := false
		for i in 2:
			if not _live[i]:
				_fresh[i].visible = false
				_eject_hull(i)
				Sfx.play_2d(self, "sg_eject", -6.0, randf_range(0.94, 1.08))
				thrown = true
		if thrown and not Sfx.hush:
			_breech_smoke.restart()
	if not _loaded and not _skip_load and u >= R_IN:
		_loaded = true
		for i in 2:
			if _to_load[i] and _reserve > 0:
				_live[i] = true
				_reserve -= 1
				_fresh[i].visible = true
		while _spare_load > 0 and _reserve > 0:
			_spare += 1
			_reserve -= 1
			_spare_load -= 1
		_spare_load = 0
		_mag = int(_live[0]) + int(_live[1]) + _spare
		Sfx.play_2d(self, "sg_shell", -4.0, randf_range(0.96, 1.04))
	if not _snapped and u >= R_SHUT - 0.01:
		_snapped = true
		Sfx.play_2d(self, "sg_close", -1.0, randf_range(0.97, 1.03))
		_rpv += 2.4                          # slammed shut: the gun jumps in your hands
		_rbv -= 0.2

# A trigger pull mid-reload. With something to shoot (the new shells are in, or
# a live one never left its chamber) the action is swung shut early and the shot
# taken as it locks: the hand comes straight back to the fore-end, carrying any
# shells it had not fed. With nothing to shoot the click just waits. If the
# barrels are still dropping it waits for them to reach the stop first.
func _hurry() -> void:
	var u := _reload_t / _reload_time
	if u >= R_CLOSE:
		_want_close = false
		_buffer = maxf(_buffer, _reload_time * (1.0 - u) + 0.06)
		return
	var shells_in := _loaded
	if not shells_in and _mag == 0:
		_want_close = false
		return
	if u < R_OPEN + 0.04:
		return                               # still opening: take it at the stop
	_want_close = false
	if not shells_in:
		_skip_load = true
	_hand_from = _support.transform
	_grip_from = u
	_withdraw = not shells_in and _held.visible
	if _withdraw:
		_in_hand = _hand_from.affine_inverse()*_held.transform
	_hand_blend = HAND_BLEND if u < R_BACK else 0.0       # (already on the wood, it rides the barrels up)
	_reload_t = _reload_time * R_CLOSE
	_buffer = _reload_time * (1.0 - R_CLOSE) + 0.06

# ----------------------------------------------------------------- hulls --

func _build_hulls() -> void:
	for k in HULLS:
		var h := _shell_mesh()
		h.visible = false
		_fx.add_child(h)
		_hulls.append(h)
		_hull_v.append(Vector3.ZERO)
		_hull_w.append(Vector3.ZERO)
		_hull_life.append(0.0)
		_hull_bounce.append(0)

# A fired hull kicked out of chamber `i` by its ejector: up and out over your
# right shoulder (thrown in the view's frame, since the open barrels point
# anywhere), spinning, so it clears the screen in a few frames.
func _eject_hull(i: int) -> void:
	if Sfx.hush:
		return                               # (thrown on the last map)
	var k := _hull_idx
	_hull_idx = (_hull_idx + 1) % _hulls.size()
	var h := _hulls[k]
	var b := _true_basis(_barrels)
	var mx := -0.027 if i == 0 else 0.027
	h.global_transform = Transform3D(b, _out(_barrels.to_global(Vector3(mx, 0.015, 0.05))))
	var pv := (_player as CharacterBody3D).velocity if _player is CharacterBody3D else Vector3.ZERO
	var eye := _cam.global_transform.basis if _cam != null else b
	var out := randf_range(1.0, 1.4) if i == 1 else randf_range(0.6, 0.9)
	_hull_v[k] = eye * Vector3(out, randf_range(1.6, 2.1), randf_range(0.6, 1.0)) + pv * 0.85
	_hull_w[k] = Vector3(randf_range(-14.0, 14.0), randf_range(-8.0, 8.0), randf_range(-14.0, 14.0))
	_hull_life[k] = 5.0
	_hull_bounce[k] = 0
	h.visible = true

# Thrown hulls fly, tumble, bounce with a hollow tock, and lie on their sides.
func _update_hulls(delta: float) -> void:
	var space: PhysicsDirectSpaceState3D = null
	for i in _hulls.size():
		if _hull_life[i] <= 0.0:
			continue
		_hull_life[i] -= delta
		var h := _hulls[i]
		if _hull_life[i] <= 0.0:
			h.visible = false
			continue
		var v := _hull_v[i]
		if v == Vector3.ZERO:
			continue                            # at rest
		if space == null:
			space = get_world_3d().direct_space_state
		v.y -= 13.0 * delta
		var from := h.global_position
		var to := from + v * delta
		var q := PhysicsRayQueryParameters3D.create(from, to)
		if _player is CollisionObject3D:
			q.exclude = [(_player as CollisionObject3D).get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			h.global_position = to
			h.global_basis = (Basis.from_euler(_hull_w[i] * delta) * h.global_basis).orthonormalized()
		else:
			var nrm: Vector3 = hit.normal
			var speed := v.length()
			h.global_position = (hit.position as Vector3) + nrm * 0.02
			v = v.bounce(nrm) * 0.3
			_hull_w[i] *= 0.4
			if _hull_bounce[i] < 3 and speed > 0.6:
				Sfx.play_3d(self, hit.position, "sg_hull", -5.0 - float(_hull_bounce[i]) * 5.0, randf_range(0.9, 1.12))
			_hull_bounce[i] += 1
			if v.length() < 0.3 or _hull_bounce[i] >= 4:
				v = Vector3.ZERO
				h.global_basis = Basis(Vector3.UP, randf() * TAU)    # on its side
		_hull_v[i] = v

# ----------------------------------------------------------------- firing --

# The barrels' state follows the shell count when something else sets it (a
# carried-over magazine at spawn): the right barrel is loaded first.
func _sync_barrels() -> void:
	if int(_live[0]) + int(_live[1]) + _spare == _mag:
		return
	var live := mini(_mag, 2)
	_spare = _mag - live
	_live[1] = live >= 1
	_live[0] = live >= 2
	for i in 2:
		_fresh[i].visible = true

func _fire() -> void:
	if not _live[0] and not _live[1] and _spare > 0:
		_spare -= 1                        # both barrels spent: the spare goes (EXTENDED MAGS)
	var b := 1 if _live[1] else 0          # the front trigger and right barrel first
	_live[b] = false
	_cocked[b] = false
	_mag -= 1
	_cooldown = _fire_rate   # (ADRENALINE is damage on it: semi)
	_trig_t[b] = 0.0
	_since_shot = 0.0
	_sprint_k *= 0.2                       # firing snaps the gun up out of the carry
	_update_ammo()
	# the aim is read before anything kicks it
	var origin := _cam.global_position
	var eye := _cam.global_transform.basis
	var spread := lerpf(SPREAD, ADS_SPREAD, _aim)
	var mk := _muzzles[b]
	var muzzle := _out(mk.global_position)
	var space := get_world_3d().direct_space_state
	var excl: Array[RID] = []
	if _player is CollisionObject3D:
		excl.append((_player as CollisionObject3D).get_rid())
	# a muzzle pushed into a wall fires from the eye instead, so nothing tunnels
	var q0 := PhysicsRayQueryParameters3D.create(origin, muzzle)
	q0.exclude = excl
	var clear := space.intersect_ray(q0).is_empty()
	var pdmg := PELLET_DAMAGE
	pdmg *= _dmg_mult()   # DEATH WISH / DEATH FROM ABOVE / ADRENALINE
	var dragon: bool = Main._upgrades.get("wu_shotgun_dragon", false)   # DRAGON'S BREATH
	var mods := 0
	if Main._upgrades.get("wu_shotgun_scatter", false):   # SCATTERSHOT
		mods += 1
		spread *= SCATTER_SPREAD
	if dragon:
		mods += 1                          # (DRAGON'S BREATH: every pellet alight)
	var pellets := roundi(float(PELLETS) * (1.0 + MOD_PELLETS * float(mods)))   # 10, 12, 13
	var pcol := Color(1.0, 0.42, 0.12) if dragon else PELLET_COLOR
	# RAPID ACTION III: sometimes a second shell's worth goes with it, free, each pattern turned its own way
	for _s in Main.shots_per_round():
		var shell := Projectile.Shell.new()
		var turn := randf() * TAU
		for i in pellets:
			# each pellet is laid on the crosshair's pattern, then sent from the
			# muzzle to where that line lands, so the pattern centres on what you aim at
			var off := _pattern(i, turn, pellets) * spread
			var d := (-eye.z + eye.x * off.x + eye.y * off.y).normalized()
			var q := PhysicsRayQueryParameters3D.create(origin, origin + d * 60.0)
			q.exclude = excl
			q.collide_with_areas = false
			var hit := Main.shot_ray(space, q)   # (WALLHACKS: through anything to the enemy)
			var aim_pt: Vector3 = hit.position if not hit.is_empty() else origin + d * 60.0
			var from := muzzle if clear and aim_pt.distance_to(origin) > 1.5 else origin
			var pellet := Projectile.new()
			pellet.pellet = true
			pellet.shell = shell
			pellet.falloff = FALLOFF
			get_tree().current_scene.add_child(pellet)
			pellet.setup(from, aim_pt - from, _player, pdmg, PELLET_SPEED, _pellet_targets, pcol, dragon)
	# the blast, at the barrel that fired
	_flash_root.position = mk.position
	_flash_t = FLASH_TIME
	_set_flash(true)
	_flash_light.light_energy = 9.0
	_smoke.restart()
	_sparks.restart()
	_wisp.position = mk.position
	_wisp.emitting = true
	_wisp_t = WISP_TIME
	_settle_t = 0.09
	Sfx.play_2d(self, "sg_shot", 1.0, randf_range(0.96, 1.03))
	# now the kick: the view, and the gun on its spring in the shoulder. Each
	# barrel sits off the centreline, so each rolls and yaws the gun its own way.
	var side := 1.0 if b == 1 else -1.0
	_kick(5.5, 1.2, 0.3, 0.3, 0.09)
	if _player != null and _player.has_method("add_shake"):
		_player.add_shake(0.06)   # the boom of a full charge
	_rpv += lerpf(5.6, 3.2, _aim)
	_rbv += lerpf(1.3, 0.8, _aim)
	_rrv += side * randf_range(0.6, 1.2) * (1.0 - 0.5 * _aim)
	_ryv += side * randf_range(0.3, 0.6) * (1.0 - 0.4 * _aim)
	if _mag == 0 and _reserve > 0:
		_auto_t = AUTO_OPEN

# Where pellet `i` sits in the shot's pattern, in units of the spread: one down
# the middle, a ring of four round it and seven round those, each jostled a
# little and the whole pattern turned at random, so a shell throws an even,
# round, readable pattern instead of a clump with strays.
func _pattern(i: int, turn: float, n := PELLETS) -> Vector2:
	var inner := roundi(float(n - 1) * 0.36)   # (1 + 3 + 6 for a plain shell's 10; wider rings for more)
	var outer := n - 1 - inner
	var r := 0.0
	var a := turn
	if i >= 1 and i <= inner:
		r = 0.45
		a += TAU * float(i - 1) / float(inner)
	elif i > inner:
		r = 0.92
		a += TAU * float(i - 1 - inner) / float(outer) + 0.3
	return Vector2(cos(a), sin(a)) * r + Vector2(randf_range(-0.12, 0.12), randf_range(-0.12, 0.12))

# (The shells in, or left out of it, there is nothing more to carry to the next
# map: it is only being shut.)
func reload_at() -> float:
	return -1.0 if _loaded or _skip_load else super()

func _start_reload() -> void:
	if _reloading or _draw_t < DRAW_READY:
		return
	_sync_barrels()
	var n := mini(Main.mag_cap(MAG_SIZE) - _mag, _reserve)
	if n <= 0:
		return
	# which barrels get shells: the fired ones, the right first if only one fits
	var left := n
	for i in [1, 0]:
		_to_load[i] = not _live[i] and left > 0
		if _to_load[i]:
			left -= 1
	if left == n:
		return                             # only the spare is short: not worth breaking the gun open for
	_spare_load = left                     # the rest of the take tops up the spare
	for i in 2:
		_held_shells[i].visible = _to_load[i]
	_reloading = true
	_auto_t = 0.0
	_reload_time = (RELOAD_TWO if n >= 2 else RELOAD_ONE) * Main.reload_mult()
	_reload_t = 0.0
	_opened = false
	_stopped = false
	_ejected = false
	_loaded = false
	_snapped = false
	_skip_load = false
	_want_close = false
	_update_ammo()

func _finish_reload() -> void:
	_reloading = false
	_want_close = false
	_update_ammo()

# ---- recoil hooks: the view kick itself lives in the player (one model for
# every gun); each gun reports its shot with its own weight, and reads the
# shared heat back to open its cone under sustained fire ----
const BLOOM := 0.0   # how far the cone opens at full heat

# ---- melee: the player swings; this is what the swing does when it lands.
# A butt-stroke straight ahead, the same reach as the other guns. ----
const MELEE_RANGE := 3.9    # (50% up from 2.6, 2026-11-03)
const MELEE_DAMAGE := 80.0
const MELEE_SCRAP := 2   # rounds refunded per melee kill (SCRAP HARVEST)

# SCRAP HARVEST II: a melee kill puts a full magazine in the gun, free (not out
# of the reserve). Not mid-reload: the reload is already bringing one.
func _scrap_refill() -> void:
	if _reloading:
		return
	_mag = maxi(_mag, Main.mag_cap(MAG_SIZE))
	_sync_barrels()
	_cocked[0] = true
	_cocked[1] = true
	_auto_t = 0.0
	_update_ammo()

