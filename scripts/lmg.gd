extends "res://scripts/gun.gd"
# LMG: the momentum gun. A belt-fed hundred-round box that gets BETTER the
# longer the trigger is down and the faster you are going: the rate of fire
# spins up from 450 to 800 rpm over 1.6 s of continuous fire and the cone
# tightens with it, moving fire (sprint, slide, air) steadies it further, the
# rounds are heavy enough to punch through one body into the next, and a belt
# swapped with rounds still on it is quick. Standing still buys you nothing.
#
# The gun: a squad automatic in the M249 mould. A phosphate receiver under a
# feed cover hinged at its front, the cover carrying the rail and a holographic
# sight; a canvas pouch clipped under the left side with the belt running up out
# of it into the feed port, link by link, a hundred rounds of brass and copper
# with a red-tipped tracer every fifth; a heavy barrel under a perforated heat
# shield, a folding carry handle, a gas block with the front post, a birdcage
# flash hider and a bipod folded forward; an angled foregrip, a pistol grip,
# a skeletal stock.
#
# The belt is the clock: every shot pulls it one link into the gun, and when
# the last of it is coming up out of the pouch you can see it. Cases drop out
# of the bottom, links spit out of the right, the barrel heats until it glows
# and smokes. To reload the support hand throws the cover open, cups the pouch
# and tugs it off, pushes a fresh one home, lays its belt over onto the feed
# tray, pulls the cover down and presses it shut; from dry it also reaches
# over the top to haul the charging handle back. That hand is jointed (its
# fingers open and close, its forearm comes from your elbow): see _reload_pose.

const RPM_MIN := 450.0          # spun down
const RPM_MAX := 800.0          # at full spin
const SPIN_UP := 1.6            # seconds of continuous fire to full spin: first contact is its weak moment
const SPIN_DOWN := 1.0          # seconds off the trigger to bleed it all off
const DAMAGE := 26.4
const PIERCE := 1               # bodies a round punches through (lighter each time)
const RANGE := 240.0
const SPREAD := 0.045           # spun down
const SPREAD_SPUN := 0.014      # at full spin
const MOVING_SPREAD := 0.75     # sprinting, sliding or airborne: the sling keeps it level
const MOVING_RECOIL := 0.7
const PLANT_SPREAD := 0.3       # DUG IN: planted, the cone is this much of the spun-up cone
const PLANT_KICK := 0.12        # ...and each round kicks this much of a standing one
const MAG_SIZE := 100
const PICKUP_AMMO := 30            # ammo-hungry: a pack is under a third of a belt
const RESERVE_START := 200
const RESERVE_CAP := 1200        # the most carried past the belt (2026-12-09)
const RELOAD_DRY := 5.5         # the box ran dry: fresh belt from scratch, and the handle racked
const RELOAD_HOT := 3.0         # a hot swap with rounds still on the belt
const DRAW_TIME := 0.65        # the slowest up from the draw
const DRAW_READY := 0.5
const HOT_SWAP_MIN := 25        # rounds left for a swap to count as hot
const AUTO_RELOAD := 0.2        # run dry with the trigger held and it reloads itself after this
const MELEE_SCRAP := 25
const TRACER_COUNT := 12
const TRACER_LIFE := 0.05
const CASINGS := 28
const LINKS := 28
const BELT_SEGS := 15           # links of belt drawn between the pouch and the feed port
const BELT_PITCH := 0.0115
const MUZZLE := Vector3(0.0, 0.06, -0.735)
const PORT := Vector3(0.015, -0.032, 0.04)       # cases fall out of the bottom
const CHUTE := Vector3(0.045, 0.078, -0.02)      # links spit out of the right
const PIVOT := Vector3(0.0, 0.03, 0.43)          # the kick rocks it about the butt
const FEED := Vector3(0.0, 0.05, -0.02)          # the reload turns it about the feed
const HINGE := Vector3(0.0, 0.087, -0.165)       # the feed cover's hinge, at its front
const COVER_OPEN := -1.25
const FCG := Vector3(0.0, -0.005, 0.08)          # the trigger group (the rifle's layout, moved)
const FORE := Vector3(0.0, -0.056, -0.015)       # the foregrip block (likewise)
const BOX0 := Vector3(-0.02, -0.105, -0.06)      # the pouch, clipped on
const HANDLE_TRAVEL := 0.09
# Aim-down-sights: the holographic ring's centre at gun-local (0, SIGHT, -0.03)
# lands dead on the camera's axis.
const SIGHT := 0.19
const ADS_HIP_POS := Vector3(0.27, -0.215, -0.44)
const ADS_AIM_POS := Vector3(0.0, -SIGHT, -0.31)
const ADS_FOV := 70.0           # a light shoulder, not a plant
const ADS_SPEED := 9.0            # the slowest to the shoulder
const MELEE_RANGE := 3.9    # (50% up from 2.6, 2026-11-03)
const MELEE_DAMAGE := 70.0
const RK_STIFF := 170.0
const RK_DAMP := 18.0
# The reloads as fractions of their length: the hand is on the cover's rear
# end (latch) and has thrown it open (open), has the pouch (grab) and has it
# away below (drop), has a fresh one clipped on (rise), has the end of its belt
# (lay0) and has laid it on the tray (lay), has the cover's edge (close0) and
# has it shut (close), and from dry is on the charging handle (ch0), has it
# back (pull) and it is home again (home); then back on the foregrip (back).
# The sounds and kicks hang off these (_reload_events), the motion between
# them is _reload_pose.
const RH := {"latch": 0.1, "open": 0.2, "grab": 0.28, "drop": 0.4, "rise": 0.52, "lay0": 0.57,
	"lay": 0.68, "close0": 0.73, "close": 0.8, "back": 0.94}
const RD := {"latch": 0.06, "open": 0.12, "grab": 0.18, "drop": 0.3, "rise": 0.42, "lay0": 0.47,
	"lay": 0.56, "close0": 0.6, "close": 0.66, "ch0": 0.73, "pull": 0.8, "home": 0.85, "back": 0.95}
# The belt's line in the plane of the rounds (gun x, y), from the mouth of the
# pouch up into the feed tray, laid; and the same belt with its end lifted out
# of the tray, loose.
const BELT_FED := [Vector2(-0.05, -0.03), Vector2(-0.068, -0.005), Vector2(-0.072, 0.03), Vector2(-0.062, 0.062),
	Vector2(-0.046, 0.08), Vector2(-0.02, 0.088), Vector2(0.0, 0.089)]
const BELT_LOOSE := [Vector2(-0.05, -0.03), Vector2(-0.068, -0.005), Vector2(-0.076, 0.03), Vector2(-0.082, 0.062),
	Vector2(-0.085, 0.092), Vector2(-0.08, 0.118), Vector2(-0.072, 0.132)]
const BELT_Z := -0.02

var _spin := 0.0                # 0..1: the belt is up to speed at 1
var _planted := false           # DUG IN: crouched and still, the bipod is down
var _plant_k := 0.0             # the legs, folded (0) to planted (1)
var _bipod: Array[Node3D] = []  # the two leg pivots at the yoke

var _fcg: Node3D
var _fore: Node3D
var _cover: Node3D
var _box: Node3D
var _handle: Node3D
var _belt: Array[Node3D] = []
var _barrel_mat: StandardMaterial3D
var _heat_smoke: GPUParticles3D
var _barrel_heat := 0.0                # the barrel: rises with every round, cools off the trigger
var _reload_hot := false
var _belt_k := 1.0              # 1: the belt lies on the tray; 0: loose
var _new_belt := false          # the pouch in hand is the fresh one
var _load_rot := Vector3.ZERO   # the reload's cant, eased toward where the reload wants it
var _load_pos := Vector3.ZERO
var _bits: Array[MeshInstance3D] = []   # cases then links, pooled
var _bit_v: Array[Vector3] = []
var _bit_w: Array[Vector3] = []
var _bit_life: Array[float] = []
var _bit_bounce: Array[int] = []
var _link_idx := 0

const DRAW_SFX := Vector3(-5.0, 0.72, 0.78)   # the draw's sound: dB, pitch from, to
const IMPACT_SIZE := 1.15

func _init() -> void:
	super()
	_mag = Main.mag_cap(MAG_SIZE)
	_reserve = RESERVE_START
	_reload_time = RELOAD_DRY

func _prepare() -> void:
	_reload_time = RELOAD_DRY * Main.reload_mult()

func _holster() -> void:
	_reloading = false
	_belt_k = 1.0
	_new_belt = false
	_dry_t = -1.0
	if _heat_smoke != null:
		_heat_smoke.emitting = false

# Its smoke: the base's curl with its own count, life, drift and size.
func _puff(tex: Texture2D, amount: int, life: float, dir: Vector3, s0: float, s1: float) -> GPUParticles3D:
	return _smoke_emitter(tex, {amount = amount, lifetime = life}, {
		direction = dir, initial_velocity_min = 0.25, initial_velocity_max = 0.9,
		gravity = Vector3(0.0, 0.5, 0.0), scale_min = s0, scale_max = s1,
	})

# The gun's surfaces, shared by every LMG this session.
static var _tex: Dictionary = {}
func _textures() -> Dictionary:
	if _tex.is_empty():
		_tex = {
			"steel": Tex.gunmetal(961), "grip": Tex.stipple(962, 1.0), "poly": Tex.stipple(963, 0.25),
			"cloth": Tex.cloth(964), "flash": Tex.flash(), "tongue": Tex.tongue(), "puff": Tex.puff(),
		}
	return _tex

# ------------------------------------------------------------------ model ----

func _torus_on(parent: Node3D, mat: Material, inner_r: float, outer_r: float, pos: Vector3, rot := Vector3.ZERO, rings := 28) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var tm := TorusMesh.new()
	Build.props(tm, {
		inner_radius = inner_r, outer_radius = outer_r, rings = rings, ring_segments = 8, material = mat,
	})
	Build.props(m, {
		mesh = tm, position = pos, rotation = Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z)),
	})
	parent.add_child(m)
	return m

func _teeth(parent: Node3D, mat: Material, y: float, z0: float, count: int, step: float) -> void:
	for i in count:
		_part_on(parent, mat, Vector3(0.034, 0.006, 0.011), Vector3(0.0, y, z0 + float(i) * step))

func _build_viewmodel() -> void:
	_rig = Node3D.new()
	add_child(_rig)
	_wrist = Node3D.new()
	_wrist.position = PIVOT
	_rig.add_child(_wrist)
	_gun = Node3D.new()
	_gun.position = -PIVOT          # so gun-space coordinates are unchanged at rest
	_wrist.add_child(_gun)
	var park := _tmat("steel", Color(0.15, 0.155, 0.15), 22.0, 0.58, 0.6, 0.6)      # phosphated steel
	var steel := _tmat("steel", Color(0.24, 0.245, 0.26), 26.0, 0.32, 0.88, 0.6)
	var bright := _tmat("steel", Color(0.46, 0.47, 0.49), 30.0, 0.3, 0.9, 0.5)
	var poly := _tmat("poly", Color(0.075, 0.075, 0.08), 30.0, 0.66, 0.05, 0.8)
	var grip := _tmat("grip", Color(0.085, 0.083, 0.08), 34.0, 0.9, 0.0, 1.4)
	var pouch := _tmat("cloth", Color(0.27, 0.29, 0.2), 16.0, 0.95, 0.0, 1.1)
	var web := _tmat("cloth", Color(0.19, 0.2, 0.14), 30.0, 0.95, 0.0, 1.3)
	var od := _tmat("poly", Color(0.25, 0.25, 0.17), 30.0, 0.7, 0.0, 0.9)          # olive furniture
	var od_grip := _tmat("grip", Color(0.23, 0.23, 0.155), 34.0, 0.88, 0.0, 1.2)
	var optic := _tmat("steel", Color(0.06, 0.06, 0.065), 30.0, 0.45, 0.4, 0.5)
	var black := _plain(Color(0.03, 0.03, 0.035), 0.85)
	var rubber := _plain(Color(0.035, 0.035, 0.04), 0.95)
	var bore := _plain(Color(0.008, 0.008, 0.008), 1.0)
	_barrel_mat = _tmat("steel", Color(0.2, 0.2, 0.21), 28.0, 0.4, 0.85, 0.6)
	_barrel_mat.emission_enabled = true
	_barrel_mat.emission = Color(1.0, 0.26, 0.05)
	_barrel_mat.emission_energy_multiplier = 0.0
	var glass := Build.mat({
		transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_color = Color(0.45, 0.62, 0.7, 0.1),   # the faint cool cast of a holo window
		roughness = 0.04, metallic = 0.3,
	})

	# ===== receiver: a broad upper over a narrower lower, chamfered, riveted =====
	_chamfered(_gun, park, Vector3(0.08, 0.066, 0.34), Vector3(0.0, 0.054, 0.0), 0.008)
	_gpart(park, Vector3(0.062, 0.05, 0.34), Vector3(0.0, -0.004, 0.0))
	_gpart(park, Vector3(0.062, 0.04, 0.04), Vector3(0.0, 0.045, 0.19))             # rear block into the stock
	for sx in [-1.0, 1.0]:
		for z in [-0.13, -0.07, 0.07, 0.13]:
			_gcyl(bright, 0.0035, 0.004, Vector3(sx * 0.0405, 0.066, z), Vector3(0, 0, 90), 8)   # rivet heads
		_gpart(park, Vector3(0.004, 0.012, 0.3), Vector3(sx * 0.0405, 0.03, 0.0))      # the side rib
	_gpart(bore, Vector3(0.003, 0.03, 0.045), Vector3(-0.0405, 0.078, BELT_Z))        # feed port (L)
	_gpart(bore, Vector3(0.003, 0.02, 0.035), Vector3(0.0405, 0.078, BELT_Z))         # link chute (R)
	_gpart(bore, Vector3(0.026, 0.003, 0.05), Vector3(0.015, -0.0295, 0.04))          # ejection port (under)
	_gpart(steel, Vector3(0.076, 0.01, 0.12), Vector3(0.0, 0.0905, -0.02))           # the feed tray, under the cover
	for sx in [-0.026, 0.026]:
		_gpart(bore, Vector3(0.006, 0.002, 0.11), Vector3(sx, 0.0962, -0.02))       # its guide rails
	_gpart(bright, Vector3(0.012, 0.008, 0.016), Vector3(-0.044, -0.01, -0.12))      # box latch (L)
	# the plates' seams, the pins through the lower, the link-chute door, the data plate
	for sx in [-1.0, 1.0]:
		_gpart(black, Vector3(0.002, 0.002, 0.33), Vector3(sx * 0.0405, 0.0215, 0.0))
		_gpart(black, Vector3(0.002, 0.04, 0.002), Vector3(sx * 0.0405, 0.054, -0.1))
		_gpart(black, Vector3(0.002, 0.04, 0.002), Vector3(sx * 0.0405, 0.054, 0.1))
		for pz in [0.1, 0.15]:
			_gcyl(bright, 0.004, 0.066, Vector3(0.0, 0.0, pz), Vector3(0, 0, 90), 10)
	_gpart(steel, Vector3(0.003, 0.026, 0.044), Vector3(0.0425, 0.079, BELT_Z + 0.002))
	_gcyl(steel, 0.003, 0.05, Vector3(0.0435, 0.092, BELT_Z + 0.002), Vector3(90, 0, 0), 8)
	_gpart(bright, Vector3(0.002, 0.014, 0.04), Vector3(0.0412, 0.05, 0.095))
	_gpart(steel, Vector3(0.006, 0.02, 0.034), Vector3(0.033, -0.012, 0.04))         # ejection-port cover, sprung open
	# the charging handle: a slot down the right side and the handle riding in it
	_gpart(bore, Vector3(0.003, 0.012, 0.13), Vector3(0.0405, 0.04, -0.09))
	_handle = Node3D.new()
	_gun.add_child(_handle)
	_part_on(_handle, steel, Vector3(0.022, 0.014, 0.016), Vector3(0.052, 0.04, -0.14))
	_cyl_on(_handle, grip, 0.009, 0.016, Vector3(0.066, 0.04, -0.14), Vector3(0, 0, 90), 12)

	# ===== the feed cover: hinged at its front, the rail and the sight on it =====
	_cover = Node3D.new()
	_cover.position = HINGE
	_gun.add_child(_cover)
	var cz := -HINGE.z                                    # cover-local z of gun z = 0
	var cy := -HINGE.y
	_chamfered(_cover, park, Vector3(0.084, 0.03, 0.31), Vector3(0.0, 0.015, 0.155), 0.007)
	_part_on(_cover, park, Vector3(0.03, 0.012, 0.27), Vector3(0.0, 0.036, 0.145))
	_teeth(_cover, steel, 0.045, 0.025, 12, 0.022)
	_part_on(_cover, bright, Vector3(0.05, 0.012, 0.018), Vector3(0.0, 0.016, 0.305))       # the latch at its rear edge
	for sx in [-1.0, 1.0]:
		_part_on(_cover, steel, Vector3(0.006, 0.014, 0.02), Vector3(sx * 0.03, 0.004, 0.0))   # hinge knuckles
	_cyl_on(_cover, steel, 0.005, 0.088, Vector3(0.0, 0.0, 0.0), Vector3(0, 0, 90), 10)       # hinge pin
	# the holographic sight: a box body, a hooded window, the ring and the dot
	var oz := -0.0 + cz                                    # sight centred at gun z = 0
	_part_on(_cover, optic, Vector3(0.04, 0.014, 0.1), Vector3(0.0, 0.049, oz))           # rail clamp
	_part_on(_cover, steel, Vector3(0.012, 0.012, 0.03), Vector3(0.024, 0.049, oz + 0.02))  # throw lever
	_chamfered(_cover, optic, Vector3(0.056, 0.022, 0.11), Vector3(0.0, 0.067, oz), 0.004)   # body, under the window
	_part_on(_cover, optic, Vector3(0.05, 0.022, 0.03), Vector3(0.0, 0.066, oz + 0.04))     # battery bay at the rear, under the window line
	_cyl_on(_cover, steel, 0.008, 0.012, Vector3(0.031, 0.066, oz + 0.04), Vector3(0, 0, 90), 12)   # its cap
	for bx in [-0.012, 0.0, 0.012]:
		_part_on(_cover, rubber, Vector3(0.008, 0.004, 0.008), Vector3(bx, 0.078, oz + 0.042))    # buttons
	for sx in [-1.0, 1.0]:
		_part_on(_cover, optic, Vector3(0.006, 0.054, 0.07), Vector3(sx * 0.026, SIGHT + cy + 0.003, oz - 0.012))
	_part_on(_cover, optic, Vector3(0.058, 0.008, 0.074), Vector3(0.0, SIGHT + cy + 0.033, oz - 0.012))   # the hood
	_part_on(_cover, glass, Vector3(0.046, 0.05, 0.002), Vector3(0.0, SIGHT + cy, oz - 0.045))
	_part_on(_cover, glass, Vector3(0.046, 0.05, 0.002), Vector3(0.0, SIGHT + cy, oz + 0.022))
	var ret := _glow(Color(1.0, 0.16, 0.1), 12.0)
	_torus_on(_cover, ret, 0.0039, 0.0048, Vector3(0.0, SIGHT + cy, oz - 0.03), Vector3(90, 0, 0), 40)
	var dot := MeshInstance3D.new()
	var dm := SphereMesh.new()
	Build.props(dm, {radius = 0.0009, height = 0.0018, material = ret})
	dot.mesh = dm
	dot.position = Vector3(0.0, SIGHT + cy, oz - 0.03)
	_cover.add_child(dot)
	for k in 4:                                           # the ring's four ticks
		var a := float(k) * PI * 0.5
		_part_on(_cover, ret, Vector3(0.0004, 0.0012, 0.0004) if k % 2 == 0 else Vector3(0.0012, 0.0004, 0.0004),
			Vector3(sin(a) * 0.0052, SIGHT + cy + cos(a) * 0.0052, oz - 0.03))

	# ===== barrel, heat shield, carry handle, gas block, flash hider, bipod =====
	_gpart(park, Vector3(0.07, 0.07, 0.04), Vector3(0.0, 0.05, -0.19))              # trunnion
	_cyl_on(_gun, _barrel_mat, 0.0155, 0.5, Vector3(0.0, 0.06, -0.42), Vector3(90, 0, 0), 18)
	_part_on(_gun, park, Vector3(0.044, 0.006, 0.25), Vector3(0.0, 0.082, -0.33))   # heat shield
	for sx in [-1.0, 1.0]:
		_part_on(_gun, park, Vector3(0.005, 0.028, 0.25), Vector3(sx * 0.0215, 0.07, -0.33))
	for i in 8:
		_gpart(bore, Vector3(0.026, 0.0065, 0.014), Vector3(0.0, 0.0825, -0.235 - float(i) * 0.028))   # its perforations
	_gpart(steel, Vector3(0.022, 0.009, 0.01), Vector3(-0.026, 0.074, -0.24))        # carry handle arms (folded L)
	_gpart(steel, Vector3(0.022, 0.009, 0.01), Vector3(-0.026, 0.074, -0.34))
	_chamfered(_gun, poly, Vector3(0.016, 0.022, 0.13), Vector3(-0.043, 0.074, -0.29), 0.004)
	_gpart(park, Vector3(0.042, 0.056, 0.045), Vector3(0.0, 0.05, -0.5))             # gas block
	_gpart(park, Vector3(0.01, 0.07, 0.012), Vector3(0.0, 0.112, -0.5))              # front post
	for sx in [-1.0, 1.0]:
		_gpart(park, Vector3(0.004, 0.05, 0.016), Vector3(sx * 0.013, 0.104, -0.5))  # its ears
	_gcyl(steel, 0.007, 0.08, Vector3(0.0, 0.03, -0.55), Vector3(90, 0, 0), 10)      # gas cylinder
	_gpart(steel, Vector3(0.026, 0.018, 0.026), Vector3(0.0, 0.02, -0.505))          # bipod yoke
	for sx in [-1.0, 1.0]:                                                          # its legs, folded forward
		# each on a pivot at the yoke, so DUG IN can swing it down and out
		var leg := Node3D.new()
		leg.position = Vector3(sx * 0.014, 0.024, -0.515)
		_gun.add_child(leg)
		_bipod.append(leg)
		_cyl_on(leg, steel, 0.0055, 0.15, Vector3(0.0, 0.0, -0.075), Vector3(90, 0, 0), 10)
		_cyl_on(leg, rubber, 0.008, 0.016, Vector3(0.0, 0.0, -0.155), Vector3(90, 0, 0), 10)
	_gcyl(steel, 0.0185, 0.065, Vector3(0.0, 0.06, -0.695), Vector3(90, 0, 0), 18)   # birdcage
	for i in 5:
		var th := TAU * float(i) / 5.0 + PI * 0.5
		_gpart(bore, Vector3(0.006, 0.006, 0.042), Vector3(cos(th) * 0.0182, 0.06 + sin(th) * 0.0182, -0.698), Vector3(0, 0, rad_to_deg(th)))
	_torus_on(_gun, steel, 0.012, 0.019, Vector3(0.0, 0.06, -0.727), Vector3(90, 0, 0))
	_gcyl(bore, 0.012, 0.05, Vector3(0.0, 0.06, -0.71), Vector3(90, 0, 0), 14)

	# ===== the lower handguard, vented, with the angled foregrip under it =====
	_chamfered(_gun, od, Vector3(0.068, 0.047, 0.24), Vector3(0.0, 0.0215, -0.31), 0.008)
	for sx in [-1.0, 1.0]:
		for i in 5:
			_gpart(bore, Vector3(0.004, 0.01, 0.026), Vector3(sx * 0.034, 0.024, -0.22 - float(i) * 0.045))
	_fore = Node3D.new()
	_fore.position = FORE
	_gun.add_child(_fore)
	_afg = Node3D.new()
	_afg.position = Vector3(0.0, 0.054, -0.345)
	_afg.rotation.x = deg_to_rad(22.0)
	_fore.add_child(_afg)
	_part_on(_afg, od, Vector3(0.03, 0.085, 0.036), Vector3(0.0, -0.042, 0.0))
	_part_on(_afg, od_grip, Vector3(0.032, 0.06, 0.004), Vector3(0.0, -0.045, -0.0185))
	_part_on(_afg, od, Vector3(0.034, 0.012, 0.05), Vector3(0.0, -0.004, 0.012))

	# ===== the trigger group, on its own frame (the rifle's layout) =====
	_fcg = Node3D.new()
	_fcg.position = FCG
	_gun.add_child(_fcg)
	_part_on(_fcg, park, Vector3(0.016, 0.006, 0.095), Vector3(0.0, -0.062, 0.035))
	_part_on(_fcg, park, Vector3(0.016, 0.04, 0.006), Vector3(0.0, -0.044, -0.012))
	_part_on(_fcg, park, Vector3(0.016, 0.03, 0.006), Vector3(0.0, -0.048, 0.082))
	_cyl_on(_fcg, steel, 0.008, 0.02, Vector3(-0.036, 0.012, 0.09), Vector3(0, 0, 90))   # selector
	_part_on(_fcg, poly, Vector3(0.008, 0.016, 0.026), Vector3(-0.043, 0.008, 0.09))
	_trigger = Node3D.new()
	_trigger.position = Vector3(0.0, -0.025, 0.025)
	_fcg.add_child(_trigger)
	_part_on(_trigger, bright, Vector3(0.008, 0.022, 0.008), Vector3(0.0, -0.011, 0.0))
	_part_on(_trigger, bright, Vector3(0.008, 0.008, 0.012), Vector3(0.0, -0.02, -0.004), Vector3(-24, 0, 0))
	_grip_piv = Node3D.new()
	_grip_piv.position = Vector3(0.0, -0.025, 0.12)
	_grip_piv.rotation.x = deg_to_rad(-20.0)
	_fcg.add_child(_grip_piv)
	_part_on(_grip_piv, poly, Vector3(0.044, 0.125, 0.05), Vector3(0.0, -0.0625, 0.0))
	for side in [0.0225, -0.0225]:
		_part_on(_grip_piv, grip, Vector3(0.003, 0.095, 0.04), Vector3(side, -0.068, 0.0))
	_part_on(_grip_piv, grip, Vector3(0.04, 0.1, 0.003), Vector3(0.0, -0.066, -0.0255))
	_part_on(_grip_piv, poly, Vector3(0.042, 0.03, 0.024), Vector3(0.0, -0.008, 0.032), Vector3(25, 0, 0))
	_part_on(_grip_piv, poly, Vector3(0.048, 0.01, 0.056), Vector3(0.0, -0.126, 0.002))

	# ===== the skeletal stock =====
	_gcyl(steel, 0.018, 0.16, Vector3(0.0, 0.055, 0.27), Vector3(90, 0, 0))
	_chamfered(_gun, od, Vector3(0.05, 0.026, 0.2), Vector3(0.0, 0.098, 0.33), 0.006)      # top strut
	_chamfered(_gun, od, Vector3(0.044, 0.022, 0.2), Vector3(0.0, -0.022, 0.33), 0.006)    # bottom strut
	_part_on(_gun, od, Vector3(0.05, 0.13, 0.03), Vector3(0.0, 0.038, 0.24))
	_part_on(_gun, od, Vector3(0.052, 0.15, 0.03), Vector3(0.0, 0.038, 0.415))
	_part_on(_gun, od_grip, Vector3(0.056, 0.03, 0.12), Vector3(0.0, 0.112, 0.34))   # cheek pad
	_part_on(_gun, rubber, Vector3(0.056, 0.152, 0.02), Vector3(0.0, 0.038, 0.435))  # butt pad
	_torus_on(_gun, steel, 0.006, 0.009, Vector3(-0.026, -0.01, 0.4), Vector3(0, 0, 90))   # sling loop

	# ===== the pouch, clipped under the left side, and the belt out of it =====
	_box = Node3D.new()
	_box.position = BOX0
	_gun.add_child(_box)
	_part_on(_box, pouch, Vector3(0.09, 0.15, 0.15), Vector3.ZERO)
	_part_on(_box, pouch, Vector3(0.094, 0.02, 0.154), Vector3(0.0, 0.066, 0.0))       # its rolled top seam
	for sz in [-0.045, 0.045]:
		_part_on(_box, web, Vector3(0.094, 0.15, 0.022), Vector3(0.0, 0.0, sz))        # webbing straps round it
		_part_on(_box, black, Vector3(0.012, 0.022, 0.026), Vector3(-0.047, -0.03, sz))   # their buckles
	_part_on(_box, pouch, Vector3(0.004, 0.06, 0.13), Vector3(-0.047, 0.035, 0.0))     # the flap down its side
	_part_on(_box, black, Vector3(0.002, 0.05, 0.11), Vector3(-0.0495, 0.035, 0.0))    # stitching shadow
	_part_on(_box, steel, Vector3(0.07, 0.008, 0.11), Vector3(0.008, 0.077, 0.0))      # the frame that clips it on
	_part_on(_box, black, Vector3(0.02, 0.012, 0.036), Vector3(-0.03, 0.077, BELT_Z - BOX0.z))   # its mouth
	_build_belt()
	_build_hands()

# The belt: one node per link, each a brass case and a copper ball round (every
# fifth a red-tipped tracer) in a dark steel link, carried by the pouch.
func _build_belt() -> void:
	var brass := _tmat("steel", Color(0.9, 0.68, 0.32), 30.0, 0.3, 0.95, 0.4)
	var copper := _plain(Color(0.62, 0.34, 0.18), 0.32, 0.9)
	var red := _plain(Color(0.55, 0.06, 0.04), 0.5)
	var link := _plain(Color(0.12, 0.12, 0.13), 0.42, 0.85)
	for i in BELT_SEGS:
		var s := Node3D.new()
		_box.add_child(s)
		_cyl_on(s, brass, 0.0048, 0.038, Vector3(0.0, 0.0, 0.007), Vector3(90, 0, 0), 10)
		_cyl_on(s, copper, 0.0045, 0.017, Vector3(0.0, 0.0, -0.0205), Vector3(-90, 0, 0), 10, 0.0012)
		if i % 5 == 2:
			_cyl_on(s, red, 0.0022, 0.006, Vector3(0.0, 0.0, -0.0265), Vector3(-90, 0, 0), 8, 0.0011)
		_torus_on(s, link, 0.0047, 0.0059, Vector3(0.0, 0.0, 0.014), Vector3(90, 0, 0), 12)
		_torus_on(s, link, 0.0047, 0.0059, Vector3(0.0, 0.0, -0.002), Vector3(90, 0, 0), 12)
		for c in s.get_children():
			(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # too small to shadow anything
		_belt.append(s)

# ------------------------------------------------------------------ hands ----
# The shared gloved hands (hands.gd), laid out exactly as on the rifle: the
# trigger group and the foregrip are each the rifle's, moved to where this gun
# carries them, so the same grips close on them.

const GRIP_C := Vector2(0.0, 0.0)
const GRIP_H := Vector2(0.0225, 0.025)
const GRIP_K := 0.007
const AFG_H := Vector2(0.015, 0.018)
const AFG_K := 0.01
const SUP_FORE := Vector3(-0.55, -0.55, 0.63)
const CUP_O := Vector3(0.0, 0.0123, -0.362)
const CUP_AXIS := Vector3(0.0, 0.927, 0.375)

func _build_hands() -> void:
	var h := Hands.new("lmg")
	var to_grip := _grip_piv.transform.affine_inverse()
	# ---- the firing hand ----
	var mcp: Array = []
	var ij := [Vector3(0.034, -0.008, 0.008), to_grip * Vector3(0.034, -0.04, 0.055),
		to_grip * Vector3(0.014, -0.044, 0.014), to_grip * Vector3(-0.008, -0.045, 0.01)]
	h.digit(_grip_piv, ij, 0.0125, to_grip.basis * Vector3(1.0, 0.2, 0.0))
	mcp.append(ij[0])
	for f in [[-0.034, 0.0138, -0.004, [0.062, 0.04, 0.032]],
			[-0.061, 0.0133, 0.004, [0.059, 0.038, 0.03]],
			[-0.087, 0.0117, 0.012, [0.049, 0.032, 0.026]]]:
		mcp.append(h.wrap_finger(_grip_piv, f[0], f[1], f[2], f[3], 1.0, GRIP_C, GRIP_H, GRIP_K))
	var wrist := h.hand_body(_grip_piv, mcp, Vector3.RIGHT, Vector3.BACK, Vector3(-0.15, 0.0, 0.0), Vector3(0.14, -0.9, 0.42))
	h.loft(_grip_piv, h.m["fabric"], [Vector3(0.012, 0.0, 0.029), Vector3(0.012, -0.03, 0.039),
		Vector3(0.02, -0.06, 0.051), wrist + Vector3(-0.006, 0.012, -0.004)],
		[Vector2(0.026, 0.01), Vector2(0.03, 0.013), Vector2(0.03, 0.015), Vector2(0.028, 0.018)], Vector3.BACK)
	h.thumb(_grip_piv, [Vector3(-0.004, -0.03, 0.037), Vector3(-0.022, -0.012, 0.022),
		to_grip * Vector3(-0.034, -0.008, 0.112), to_grip * Vector3(-0.04, 0.004, 0.085),
		to_grip * Vector3(-0.041, 0.01, 0.06)], 0.0136, to_grip.basis * Vector3(-0.8, 0.6, 0.0))
	# ---- the support hand, on the foregrip ----
	_support = Node3D.new()
	_fore.add_child(_support)
	var ap := Node3D.new()
	ap.transform = _afg.transform
	_support.add_child(ap)
	var to_afg := _afg.transform.affine_inverse()
	var smcp: Array = []
	var sk := Vector3.ZERO
	# (jointed, fingers and wrist: this hand leaves the grip to reload, and opens)
	_fingers = []
	for f in [[-0.015, 0.0128, -0.004, [0.058, 0.038, 0.03]],
			[-0.04, 0.0134, -0.004, [0.062, 0.04, 0.032]],
			[-0.065, 0.0128, 0.0, [0.058, 0.038, 0.03]],
			[-0.088, 0.0112, 0.006, [0.048, 0.032, 0.026]]]:
		var fj: Dictionary = h.jointed_finger(ap, f[0], f[1], f[2], f[3], -1.0, Vector2.ZERO, AFG_H, AFG_K)
		_fingers.append(fj)
		smcp.append(fj["knuckle"])
		sk += smcp[smcp.size() - 1] / 4.0
	_fore_ap = (_afg.transform.basis.inverse() * SUP_FORE).normalized()
	var swrist := h.hand_body(ap, smcp, Vector3.LEFT, Vector3.BACK, Vector3(0.12, 0.0, 0.0), _fore_ap, true)
	_forearm = h.forearm
	_wrist_ap = swrist
	_ap0 = Transform3D(Basis.IDENTITY, FORE) * _afg.transform
	_grip0 = _ap0 * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.045, 0.0))
	h.thumb(ap, [sk.lerp(swrist, 0.5) + Vector3(0.008, 0.03, 0.0), to_afg * Vector3(-0.04, 0.05, -0.335),
		to_afg * Vector3(-0.046, 0.068, -0.355), to_afg * Vector3(-0.048, 0.078, -0.39),
		to_afg * Vector3(-0.046, 0.083, -0.415)], 0.0136, _afg.transform.basis.inverse() * Vector3(-0.8, 0.6, 0.0))

# The cover's swing about its hinge, `k` of the way open.
func _cover_xf(k: float) -> Transform3D:
	var b := Basis(Vector3.RIGHT, COVER_OPEN * k)
	return Transform3D(b, HINGE - b * HINGE)

# ------------------------------------------------------------------ effects --

func _build_fx() -> void:
	var t := _textures()
	# the birdcage breaks the blast into short petals all round and one long
	# tongue straight on; each a crossed pair of cards
	var specs := [[Vector3(0.0, 90.0, 0.0), Vector3(0.0, 0.0, -0.09), Vector2(0.2, 0.07)],
		[Vector3(90.0, 90.0, 0.0), Vector3(0.0, 0.0, -0.09), Vector2(0.2, 0.07)]]
	for k in 5:
		var a := 90.0 + 72.0 * float(k)
		var d := Vector3(cos(deg_to_rad(a)), sin(deg_to_rad(a)), 0.0)
		specs.append([Vector3(0.0, 0.0, a), d * 0.04 + Vector3(0.0, 0.0, -0.015), Vector2(0.075, 0.03)])
	_make_flash(_gun, MUZZLE, Color(1.0, 0.86, 0.6, 0.95), 0.24, specs, Color(1.0, 0.76, 0.42), 9.5)
	_smoke = _puff(t["puff"], 10, 1.2, Vector3(0.0, 0.5, -1.0), 0.05, 0.12)
	_flash_root.add_child(_smoke)
	# the hot barrel breathing smoke up through its shield
	_heat_smoke = _puff(t["puff"], 14, 1.4, Vector3(0.0, 1.0, 0.0), 0.025, 0.07)
	_heat_smoke.one_shot = false
	_heat_smoke.explosiveness = 0.0
	(_heat_smoke.process_material as ParticleProcessMaterial).emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	(_heat_smoke.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(0.012, 0.004, 0.12)
	_heat_smoke.position = Vector3(0.0, 0.09, -0.33)
	_gun.add_child(_heat_smoke)
	_set_flash(false)
	var tmat := _glow(Color(1.0, 0.72, 0.42), 2.6)
	_make_tracers(TRACER_COUNT, Vector3(0.02, 0.02, 1.0), tmat)
	# spent cases and the links that held them, pooled
	var brass := _plain(Color(0.86, 0.66, 0.30), 0.32, 0.9)
	var cm := CylinderMesh.new()
	Build.props(cm, {
		top_radius = 0.0035, bottom_radius = 0.0052, height = 0.034, radial_segments = 8, rings = 1,
		material = brass,
	})
	var lm := BoxMesh.new()
	lm.size = Vector3(0.012, 0.004, 0.024)
	lm.material = _plain(Color(0.14, 0.14, 0.15), 0.45, 0.85)
	for i in CASINGS + LINKS:
		var c := MeshInstance3D.new()
		Build.props(c, {
			mesh = cm if i < CASINGS else lm, visible = false,
			cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		})
		_fx.add_child(c)
		_bits.append(c)
		_bit_v.append(Vector3.ZERO)
		_bit_w.append(Vector3.ZERO)
		_bit_life.append(0.0)
		_bit_bounce.append(0)

func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	add_child(_hud_layer)
	_ammo_label = Hud.ammo(_hud_layer, "LMG", Main.mag_cap(MAG_SIZE))

# ------------------------------------------------------------------- tick ----

func _physics_process(delta: float) -> void:
	_update_bits(delta)               # brass and links keep falling after you switch away
	if not active:
		return
	# DUG IN: everything lives in the mag as one bottomless belt (folds any
	# fresh reserve — e.g. an ammo pickup — straight in). Runs after the player
	# restores saved ammo, so it survives map transitions cleanly.
	if _belt_fed() and _reserve > 0:
		_mag += _reserve
		_reserve = 0
		_update_ammo()
	_cooldown -= delta               # runs below zero while the trigger is held: see _fire
	_draw_t = minf(_draw_t + delta, DRAW_TIME)
	_since_shot += delta
	_cycle_t += delta
	if _since_shot > 0.25:
		_burst = 0
	if not _smoked and _since_shot > 0.15:
		_smoked = true
		if _burst >= 3:
			_smoke.restart()              # the burst's breath hangs at the muzzle
	_barrel_heat = maxf(0.0, _barrel_heat - delta * (0.22 if _since_shot > 0.3 else 0.05))
	var want_aim := Input.is_action_pressed("aim") and not _reloading and _draw_t >= DRAW_READY
	_aim_toward(want_aim, delta)
	# DUG IN: crouched and still, the bipod comes down: the gun is at full spin
	# from the first round and stays there, and it barely moves when it fires
	var planted := _dug_in() and _player != null and _player.has_method("is_braced") and bool(_player.call("is_braced"))
	if planted != _planted:
		_planted = planted
		Sfx.play_2d(self, "lmg_box_on" if planted else "lmg_cover_open", -9.0, 1.35 if planted else 1.5)
		_update_ammo()
	_plant_k = move_toward(_plant_k, 1.0 if _planted else 0.0, delta / 0.14)
	for i in _bipod.size():
		var leg: Node3D = _bipod[i]
		leg.rotation = Vector3(deg_to_rad(-82.0) * _plant_k, 0.0, deg_to_rad(16.0) * _plant_k * (-1.0 if i == 0 else 1.0))
	# spin: winds up while the trigger is down with rounds to feed, bleeds off
	# when it is not (and planted, it is simply full)
	var held := Input.is_action_pressed("fire")
	var trigger := held and not _reloading and _mag > 0 and _draw_t >= DRAW_READY
	if _planted:
		_spin = 1.0
	elif trigger:
		_spin = minf(1.0, _spin + delta / SPIN_UP)
	else:
		_spin = maxf(0.0, _spin - delta / SPIN_DOWN)
	if _reloading:
		_reload_t += delta
		_reload_events()
		if _reload_t >= _reload_time:
			_finish_reload()
	elif _dry_t >= 0.0:
		_dry_t += delta
		if _dry_t >= AUTO_RELOAD:
			_dry_t = -1.0
			_start_reload()
	if Input.is_action_just_pressed("reload"):
		_start_reload()
	if trigger and _cooldown <= 0.0:
		_fire()
	if not trigger and _cooldown < 0.0:
		_cooldown = 0.0                   # let go: no owed time carries into the next burst
	if Input.is_action_just_pressed("fire") and not _reloading and _mag == 0 and _draw_t >= DRAW_READY:
		Sfx.play_2d(self, "dry_fire", -4.0, randf_range(0.8, 0.86))
		if _reserve > 0:
			_start_reload()
	_animate(delta, held)
	_update_flash(delta)
	_update_ammo()

func _update_flash(delta: float) -> void:
	if _flash_t > 0.0:
		_flash_t -= delta
		var f := clampf(_flash_t / 0.04, 0.0, 1.0)
		_flash_star.scale = Vector3.ONE * randf_range(0.7, 1.25) * (0.6 + 0.6 * f)
		_flash_star.rotation.z = randf() * TAU
		for tq in _tongues:
			tq.scale = Vector3(randf_range(0.7, 1.3) * (0.6 + 0.5 * f), randf_range(0.8, 1.2), 1.0)
		_tongue_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.3 + 0.7 * f)
		_flash_light.light_energy = (7.0 + 3.0 * _spin) * f
		if _flash_t <= 0.0:
			_set_flash(false)
	_fade_tracers(delta)
	_barrel_mat.emission_energy_multiplier = pow(clampf((_barrel_heat - 0.45) / 0.55, 0.0, 1.0), 1.5) * 2.4
	_heat_smoke.emitting = _barrel_heat > 0.55 and active

func _dug_in() -> bool:
	return Main._upgrades.get("wu_lmg_belt", false)

# EMPLACEMENT (the second mod): the belt never ends, no reload.
func _belt_fed() -> bool:
	return Main._upgrades.get("wu_lmg_emplace", false)

# DUG IN, and the bipod down right now (EMPLACEMENT asks, from the player).
func is_planted() -> bool:
	return active and _planted

func _moving() -> bool:
	return _player != null and _player.has_method("is_mobile") and _player.is_mobile()

# How the gun moves with you (the base's _carry reads it): the recoil pivot,
# the landing dip [pitch, push], the lag behind your aim [gain, limit, follow]
# and how much of it is left aimed, the stride bob [x, y, roll] and how much
# aimed, the stride's rate [base, per m/s], breathing [rate; height, pitch],
# the sprint carry [in, out; pose] and the pose it is drawn up from.
const FEEL := {
	"wrist": PIVOT, "land": Vector2(3.4, 0.35), "sway": Vector3(0.016, 0.13, 6.0), "sway_aim": 0.35,
	"bob": Vector3(0.011, 0.013, 0.026), "bob_aim": 0.3, "stride": Vector2(2.8, 0.66),
	"breath_rate": 0.0014, "breath": Vector2(0.002, 0.004), "sprint_rate": Vector2(6.5, 13.0),
	"sprint_pos": Vector3(-0.04, -0.035, 0.03), "sprint_rot": Vector3(-0.3, 0.34, 0.28),
	"draw_pos": Vector3(0.0, -0.3, 0.08), "draw_rot": Vector3(-0.85, 0.0, 0.45),
}

func _animate(delta: float, held: bool) -> void:
	# the gun moving with you (base: _carry): [sway, bob and breath, the carry and the draw]
	var c := _carry(delta)

	# ---- the reload ----
	var r := _reload_pose()
	var hand: Transform3D = r["hand"]
	_belt_k = r["belt"]
	_cover.rotation.x = COVER_OPEN * float(r["cov"])
	_handle.position.z = float(r["handle"]) * HANDLE_TRAVEL
	_box.transform = r["boxx"]
	_layout_belt()

	var rp: Vector3 = c[0] + c[2]
	var rr: Vector3 = c[1] + c[3]
	# the belt hammering at speed
	if _since_shot < 0.08:
		rp += Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * 0.0012 * _spin * (1.0 - 0.6 * _aim)
	var rb := Basis.from_euler(rr)
	var carry := Transform3D(rb, rp + PIVOT - rb * PIVOT)
	# to reload it is brought in and turned about the feed: nose down to show
	# the tray, left side up to the pouch, right side up to the handle. It is
	# eased from the one to the next: the gun has weight, and follows the hands
	var top_k: float = r["top"]
	var box_k: float = r["box"]
	var ch_k: float = r["ch"]
	var ease := 1.0 - exp(-9.0 * delta)
	_load_rot = _load_rot.lerp(CANT_TOP[0] * top_k + CANT_BOX[0] * box_k + CANT_RACK[0] * ch_k, ease)
	_load_pos = _load_pos.lerp(CANT_TOP[1] * top_k + CANT_BOX[1] * box_k + CANT_RACK[1] * ch_k, ease)
	var tb := Basis.from_euler(_load_rot)
	var load := Transform3D(tb, _load_pos + FEED - tb * FEED)
	_rig.transform = carry * load
	# the support hand, once the gun is where it is this frame (its forearm is
	# aimed at your elbow through the gun's place in your view)
	if _reloading or _hand_live:
		_hand_live = _reloading
		_support.transform = Transform3D(Basis.IDENTITY, -FORE) * hand * Transform3D(Basis.IDENTITY, FORE)
		_aim_forearm(hand, float(r["arm"]))
		_set_fingers(r["pose"] if _reloading else _fingers_at(P_GRIP, P_GRIP, 0.0))
	var trig := held and _mag > 0 and not _reloading or _since_shot < 0.06
	_trigger.rotation.x = lerpf(_trigger.rotation.x, -0.3 if trig else 0.0, 1.0 - exp(-40.0 * delta))

# Lay the belt's links along its line: between laid and loose by `_belt_k`,
# pulled one link on after every shot, and only as many links as there are
# rounds left, so the end of the belt comes up out of the pouch as it runs out.
func _layout_belt() -> void:
	var pts: Array[Vector2] = []
	for i in BELT_FED.size():
		pts.append((BELT_LOOSE[i] as Vector2).lerp(BELT_FED[i], _belt_k))
	var line: Array[Vector2] = []
	for i in pts.size() - 1:
		var p0 := pts[maxi(i - 1, 0)]
		var p3 := pts[mini(i + 2, pts.size() - 1)]
		for k in 6:
			line.append(pts[i].cubic_interpolate(pts[i + 1], p0, p3, float(k) / 6.0))
	line.append(pts[pts.size() - 1])
	var acc: Array[float] = [0.0]
	for i in range(1, line.size()):
		acc.append(acc[i - 1] + line[i].distance_to(line[i - 1]))
	var total: float = acc[acc.size() - 1]
	var lag := 1.0 - smoothstep(0.0, 0.045, _cycle_t)        # the pull of the last shot still running
	var shown := BELT_SEGS if _belt_fed() or _new_belt else mini(BELT_SEGS, _mag)
	var inv := Transform3D(Basis.IDENTITY, BOX0).affine_inverse()
	var j := 1
	for i in BELT_SEGS:
		var node := _belt[i]
		var sd := total - 0.012 - (float(i) + lag) * BELT_PITCH
		node.visible = i < shown and sd > 0.0
		if not node.visible:
			continue
		while j < line.size() - 1 and acc[j] < sd:
			j += 1
		j = maxi(j, 1)
		var f := clampf((sd - acc[j - 1]) / maxf(acc[j] - acc[j - 1], 0.0001), 0.0, 1.0)
		var p := line[j - 1].lerp(line[j], f)
		var t := (line[j] - line[j - 1]).normalized()
		var bx := Vector3(t.x, t.y, 0.0)
		var b := Basis(bx, Vector3.BACK.cross(bx), Vector3.BACK)
		node.transform = inv * Transform3D(b, Vector3(p.x, p.y, BELT_Z))
		j = 1

# The cants the gun is brought to, each [turn, shift]: nose down and across to
# show the tray; its left side up to show the pouch; its right up to the handle.
const CANT_TOP := [Vector3(-0.26, 0.28, 0.1), Vector3(-0.13, 0.055, 0.03)]
const CANT_BOX := [Vector3(0.03, 0.24, -0.42), Vector3(-0.09, 0.085, 0.02)]
const CANT_RACK := [Vector3(-0.06, 0.2, 0.34), Vector3(-0.13, 0.05, 0.0)]

# A hold carried by something that moves (the cover on its hinge).
func _ride(h: Array, xf: Transform3D) -> Array:
	return [xf * (h[0] as Vector3), xf.basis * (h[1] as Vector3), xf.basis * (h[2] as Vector3)]

# The hand hooked over the cover's free edge from underneath (the way to pull
# an open cover down), in the closed cover's place: `roll` turns it on round
# the edge.
func _edge_hold(roll: float) -> Array:
	# (by its left corner: the arm stays to the left of your view, not up the middle of it)
	return [HINGE + Vector3(-0.03, 0.016, 0.265), Vector3(0.0, cos(roll), -sin(roll)), Vector3(0.0, sin(roll), cos(roll))]

# Where the reload is: the cants' weights (top, pouch, handle), the support
# hand (its motion in gun space, its fingers, how far the forearm has turned to
# the elbow), the pouch, the belt's lie, the cover's swing and the charging
# handle. The hand takes the cover's rear end from above and throws it open,
# letting go as it swings; drops to the pouch, cups it from under, tugs it off
# and carries it away below; comes back with a full one and pushes it home;
# takes the end of the belt and lays it over onto the tray, pressing it flat;
# hooks the cover's edge, pulls it down, rolls over the edge onto the top of it
# and presses it shut; and from dry reaches over the top to the handle, hauls
# it back and lets it fly. The pouch rides rigidly in the hand from the moment
# it is taken until it is clipped on.
func _reload_pose() -> Dictionary:
	var rest := [_grip0.origin, _grip0.basis.x, -_grip0.basis.z]
	if not _reloading:
		return {"top": 0.0, "box": 0.0, "ch": 0.0, "hand": Transform3D.IDENTITY, "pose": [], "arm": 0.0,
			"boxx": Transform3D(Basis.IDENTITY, BOX0), "belt": 1.0, "cov": 0.0, "handle": 0.0}
	var u := clampf(_reload_t / _reload_time, 0.0, 1.0)
	var bp: Dictionary = RH if _reload_hot else RD
	var latch: float = bp["latch"]
	var open: float = bp["open"]
	var grab: float = bp["grab"]
	var drop: float = bp["drop"]
	var rise: float = bp["rise"]
	var lay0: float = bp["lay0"]
	var lay: float = bp["lay"]
	var close0: float = bp["close0"]
	var close: float = bp["close"]
	var back: float = bp["back"]
	# the holds
	var on_cover := [Vector3(-0.008, 0.101, 0.107), Vector3(0.1, -1.0, 0.0), Vector3(1.0, 0.0, 0.0)]
	# (the pouch from underneath, palm up, the fingers across under it: a hand
	# whose fingers point down has its forearm over it, and yours is below)
	var at_pouch := [Vector3(-0.045, -0.164, -0.03), Vector3(0.0, 1.0, 0.0), Vector3(0.8, 0.0, -0.6)]
	var away := [Vector3(-0.1, -0.46, 0.05), Vector3(-0.25, 0.95, 0.15), Vector3(0.8, 0.2, -0.55)]
	var on_top := [Vector3(-0.012, 0.105, 0.107), Vector3(0.1, -1.0, 0.0), Vector3(1.0, 0.0, 0.0)]     # the palm flat on the cover's rear end, from the side
	var tail0 := [Vector3(-0.087, 0.07, -0.05), Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.95, -0.3)]
	var tail1 := [Vector3(-0.078, 0.086, -0.012), Vector3(0.15, -1.0, 0.0), Vector3(1.0, 0.05, -0.1)]
	var hold := rest
	var pose := _fingers_at(P_GRIP, P_GRIP, 0.0)
	var arm := 1.0
	var cov := 0.0
	var belt_k := 1.0
	var handle := 0.0
	var holding := false
	var let_go := latch + (open - latch) * 0.4           # the cover thrown: the hand leaves it here
	if u < latch:
		var t := _ease(u / latch)
		hold = _mix(rest, on_cover, t, Vector3(-0.09, 0.08, 0.0))
		pose = _fingers_at(P_GRIP, P_OPEN, _ease(t / 0.4)) if t < 0.6 else _fingers_at(P_OPEN, P_HOOK, _ease((t - 0.6) / 0.4))
		arm = _ease(u / (latch * 0.7))
	elif u < let_go:
		cov = smoothstep(latch, open, u)
		hold = _ride(on_cover, _cover_xf(cov))
		pose = _fingers_at(P_HOOK, P_HOOK, 0.0)
		belt_k = 1.0 - cov * 0.6
	elif u < grab:
		cov = smoothstep(latch, open, u)
		belt_k = (1.0 - cov * 0.6) if u < open else 0.4 * (1.0 - smoothstep(open, grab, u))
		var t := _ease((u - let_go) / (grab - let_go))
		hold = _mix(_ride(on_cover, _cover_xf(smoothstep(latch, open, let_go))), at_pouch, t, Vector3(-0.1, 0.0, 0.04))
		pose = _fingers_at(P_HOOK, P_OPEN, _ease(t / 0.4)) if t < 0.55 else _fingers_at(P_OPEN, P_CUP, _ease((t - 0.55) / 0.45))
	elif u < drop:
		cov = 1.0
		belt_k = 0.0
		var t := (u - grab) / (drop - grab)
		var tug := Vector3(0.0, -0.03, 0.0) * smoothstep(0.0, 0.28, t)       # unclipped with a tug...
		var s := smoothstep(0.2, 1.0, t)
		hold = _mix(at_pouch, away, s * s)                                   # ...and carried off below
		hold[0] += tug * (1.0 - s * s)
		pose = _fingers_at(P_CUP, P_CUP, 0.0)
		holding = true
	elif u < rise:
		cov = 1.0
		belt_k = 0.0
		var t := (u - drop) / (rise - drop)
		var s := 1.0 - _ease(t / 0.8)
		hold = _mix(at_pouch, away, s * s)
		# up under the mount, and pushed home
		hold[0] += Vector3(0.0, -0.04, 0.0) * (1.0 - s * s) * (1.0 - smoothstep(0.8, 1.0, t)) \
			+ Vector3(0.0, 0.006, 0.0) * smoothstep(0.86, 1.0, t)
		pose = _fingers_at(P_CUP, P_CUP, 0.0)
		holding = true
	elif u < lay0:
		cov = 1.0
		belt_k = 0.0
		var t := _ease((u - rise) / (lay0 - rise))
		var seated := [at_pouch[0] + Vector3(0.0, 0.006, 0.0) * (1.0 - smoothstep(0.0, 0.25, t)), at_pouch[1], at_pouch[2]]
		hold = _mix(seated, tail0, t, Vector3(-0.05, 0.0, 0.02))
		pose = _fingers_at(P_CUP, P_OPEN, _ease(t / 0.45)) if t < 0.55 else _fingers_at(P_OPEN, P_PINCH, _ease((t - 0.55) / 0.45))
	elif u < lay:
		cov = 1.0
		belt_k = smoothstep(lay0, lay, u)
		hold = _mix(tail0, tail1, belt_k, Vector3(0.0, 0.03, 0.0))
		pose = _fingers_at(P_PINCH, P_FLAT, smoothstep(0.5, 1.0, belt_k))
	elif u < close0:
		cov = 1.0
		var t := _ease((u - lay) / (close0 - lay))
		hold = _mix(tail1, _ride(_edge_hold(0.0), _cover_xf(1.0)), t, Vector3(-0.03, 0.02, 0.07))
		pose = _fingers_at(P_FLAT, P_OPEN, _ease(t / 0.5)) if t < 0.6 else _fingers_at(P_OPEN, P_HOOK, _ease((t - 0.6) / 0.4))
	elif u < close:
		var k := smoothstep(close0, close, u)
		cov = 1.0 - k * k                                     # brought down hard
		var hook := _ride(_edge_hold(0.0), _cover_xf(cov))
		var flat := _ride(on_top, _cover_xf(cov))
		if k < 0.5:
			hold = hook                                       # pulled down by its edge...
			pose = _fingers_at(P_HOOK, P_HOOK, 0.0)
		else:
			# ...then the hand turned over onto the top of it, to press it shut
			var t := _ease((k - 0.5) / 0.38)
			var mid := _mix(hook, flat, 0.5, Vector3(-0.06, 0.07, 0.03))
			mid[1] = (mid[1] as Vector3) + Vector3(-0.8, 0.0, 0.3)
			mid[2] = (mid[2] as Vector3) + Vector3(0.3, 0.5, 0.0)
			hold = _mix(hook, mid, t * 2.0) if t < 0.5 else _mix(mid, flat, t * 2.0 - 1.0)
			pose = _fingers_at(P_HOOK, P_OPEN, _ease(t / 0.5)) if t < 0.5 else _fingers_at(P_OPEN, P_FLAT, _ease(t * 2.0 - 1.0))
	elif _reload_hot:
		var t := _ease((u - close) / (back - close) * 1.15 - 0.15)       # (pressed shut a moment, then away)
		hold = _mix(on_top, rest, t, Vector3(-0.09, 0.06, 0.0))
		pose = _fingers_at(P_FLAT, P_OPEN, _ease(t / 0.4)) if t < 0.62 else _fingers_at(P_OPEN, P_GRIP, _ease((t - 0.62) / 0.38))
		arm = 1.0 - smoothstep(0.5, 1.0, t)
	else:
		var ch0: float = bp["ch0"]
		var pull: float = bp["pull"]
		var home: float = bp["home"]
		# over the top to the handle on the right side: the fingers laid across the
		# top and hooked down in front of it
		var hdl := [Vector3(-0.005, 0.098, -0.188), Vector3(0.2, -1.0, 0.0), Vector3(1.0, 0.0, 0.0)]
		var hauled := [hdl[0] + Vector3(0.0, 0.0, HANDLE_TRAVEL), hdl[1], hdl[2]]
		if u < ch0:
			var t := _ease((u - close) / (ch0 - close) * 1.12 - 0.12)
			hold = _mix(on_top, hdl, t, Vector3(-0.11, 0.05, 0.0))      # (round the sight, not through it)
			pose = _fingers_at(P_FLAT, P_OPEN, _ease(t / 0.4)) if t < 0.6 else _fingers_at(P_OPEN, P_HOOK, _ease((t - 0.6) / 0.4))
		elif u < pull:
			handle = smoothstep(ch0, pull, u)
			hold = _mix(hdl, hauled, handle)
			pose = _fingers_at(P_HOOK, P_HOOK, 0.0)
		elif u < home:
			# let go: the handle flies home on its spring, the hand lifting off behind it
			handle = 1.0 - smoothstep(pull, pull + (home - pull) * 0.5, u)
			var t := _ease((u - pull) / (home - pull))
			hold = [hauled[0] + Vector3(-0.01, 0.035, 0.0) * t, hauled[1], hauled[2]]
			pose = _fingers_at(P_HOOK, P_OPEN, t)
		else:
			var t := _ease((u - home) / (back - home))
			hold = _mix([hauled[0] + Vector3(-0.01, 0.035, 0.0), hauled[1], hauled[2]], rest, t, Vector3(-0.08, 0.05, 0.0))
			pose = _fingers_at(P_OPEN, P_OPEN, 0.0) if t < 0.6 else _fingers_at(P_OPEN, P_GRIP, _ease((t - 0.6) / 0.4))
			arm = 1.0 - smoothstep(0.5, 1.0, t)
	var hand := _hand_xf(hold[0], hold[1], hold[2])
	var boxx := Transform3D(Basis.IDENTITY, BOX0)
	if holding:
		boxx = hand * _hand_xf(at_pouch[0], at_pouch[1], at_pouch[2]).affine_inverse() * boxx
	var top_k := smoothstep(0.0, latch + 0.03, u) * (1.0 - smoothstep(open, grab, u)) \
		+ smoothstep(rise, lay0, u) * (1.0 - smoothstep(close, close + 0.08, u))
	var box_k := smoothstep(open, grab, u) * (1.0 - smoothstep(rise, lay0, u))
	var ch_k := 0.0
	if not _reload_hot:
		ch_k = smoothstep(close, float(bp["ch0"]), u) * (1.0 - smoothstep(float(bp["home"]), back, u))
	top_k *= 1.0 - smoothstep(close, back, u) if _reload_hot else 1.0
	return {"top": clampf(top_k, 0.0, 1.0), "box": box_k, "ch": ch_k, "hand": hand, "pose": pose, "arm": arm,
		"boxx": boxx, "belt": belt_k, "cov": cov, "handle": handle}

# The reload's sounds and kicks, each once, at its moment.
func _reload_events() -> void:
	var u := _reload_t / _reload_time
	var bp: Dictionary = RH if _reload_hot else RD
	var ev := [["open", 0.0, "lmg_cover_open", -3.0], ["grab", 0.02, "lmg_box_off", -3.0],
		["rise", -0.01, "lmg_box_on", -2.0], ["lay0", 0.02, "lmg_belt", -4.0], ["close", -0.005, "lmg_cover_close", -1.0]]
	if not _reload_hot:
		ev.append(["pull", -0.03, "lmg_charge", -2.0])
	for k in ev.size():
		var e: Array = ev[k]
		if u >= float(bp[e[0]]) + float(e[1]) and not (_reload_sfx & (1 << k)):
			_reload_sfx |= 1 << k
			Sfx.play_2d(self, e[2], float(e[3]), randf_range(0.96, 1.04))
			match e[0]:
				"open":
					_rpv += 0.7                  # the cover thrown up against its stop
				"grab":
					_rpv -= 1.3                  # the pouch tugged off: the nose dips after it
					_rrv -= 0.9
				"lay0":
					_rpv -= 0.4
				"rise":
					_rpv += 1.2                  # the pouch clipped home
					_new_belt = true
				"close":
					_rpv += 2.6                  # the cover slammed shut
					_rbv += 0.2
				"pull":
					_rbv += 0.3
	if u >= float(bp["drop"]) and not (_reload_sfx & 64):
		_reload_sfx |= 64
		_new_belt = true                     # the old pouch is gone below; the hand comes back with a full one
	if not _reload_hot and u >= float(bp["pull"]) + (float(bp["home"]) - float(bp["pull"])) * 0.5 and not (_reload_sfx & 128):
		_reload_sfx |= 128
		_rbv -= 0.45                         # the handle let fly: it slams home
		_rpv += 0.9

# ----------------------------------------------------------- brass & links --

func _eject(i: int, at: Vector3, vel: Vector3) -> void:
	var c := _bits[i]
	var b := _gun.global_transform.basis
	c.global_transform = Transform3D(b * Basis(Vector3.RIGHT, PI * 0.5), _gun.to_global(at))
	var pv := (_player as CharacterBody3D).velocity if _player is CharacterBody3D else Vector3.ZERO
	_bit_v[i] = b * vel + pv * 0.85
	_bit_w[i] = Vector3(randf_range(-30.0, 30.0), randf_range(-20.0, 20.0), randf_range(-30.0, 30.0))
	_bit_life[i] = 1.6
	_bit_bounce[i] = 0
	c.visible = true

func _update_bits(delta: float) -> void:
	var space: PhysicsDirectSpaceState3D = null
	for i in _bits.size():
		if _bit_life[i] <= 0.0:
			continue
		_bit_life[i] -= delta
		var c := _bits[i]
		if _bit_life[i] <= 0.0:
			c.visible = false
			continue
		var v := _bit_v[i]
		if v == Vector3.ZERO:
			continue
		if space == null:
			space = get_world_3d().direct_space_state
		v.y -= 14.0 * delta
		var from := c.global_position
		var to := from + v * delta
		var q := PhysicsRayQueryParameters3D.create(from, to)
		if _player is CollisionObject3D:
			q.exclude = [(_player as CollisionObject3D).get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			c.global_position = to
			c.global_basis = (Basis.from_euler(_bit_w[i] * delta) * c.global_basis).orthonormalized()
		else:
			var nrm: Vector3 = hit.normal
			var speed := v.length()
			c.global_position = (hit.position as Vector3) + nrm * 0.006
			v = v.bounce(nrm) * 0.3
			_bit_w[i] *= 0.45
			# at this rate every case can't ring: one in three on its first landing
			if _bit_bounce[i] == 0 and speed > 0.6 and i % 3 == 0:
				Sfx.play_3d(self, hit.position, "brass", -10.0, randf_range(0.7, 0.9) if i < CASINGS else randf_range(0.5, 0.6))
			_bit_bounce[i] += 1
			if v.length() < 0.3 or _bit_bounce[i] >= 3:
				v = Vector3.ZERO
				c.global_basis = Basis(Vector3.UP, randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5)
		_bit_v[i] = v

# ------------------------------------------------------------------ firing --

# SCRAP HARVEST II: a melee kill puts a full magazine in the gun, free (not out
# of the reserve). Not mid-reload: the reload is already bringing one.
func _scrap_refill() -> void:
	if _reloading:
		return
	_mag = maxi(_mag, Main.mag_cap(MAG_SIZE))
	_dry_t = -1.0
	_update_ammo()

func _fire() -> void:
	_mag -= 1
	# in a held burst the time the last tick overshot the cycle is carried into
	# the next, so the belt really runs at its rated rate rather than rounding
	# every cycle up to whole physics ticks; a fresh pull starts a clean cycle
	var cycle := lerpf(60.0 / RPM_MIN, 60.0 / RPM_MAX, _spin) * Main.fire_rate_mult() / Main.rush()   # ADRENALINE, live
	var owed := clampf(-_cooldown, 0.0, 0.02) if _since_shot < cycle + 0.03 else 0.0
	_cooldown = cycle - owed
	_since_shot = 0.0
	_cycle_t = 0.0
	_burst += 1
	_smoked = false
	_barrel_heat = minf(1.0, _barrel_heat + 0.011)
	_sprint_k *= 0.2
	var mobile := _moving()
	Sfx.play_2d(self, "lmg_shot", 0.0, randf_range(0.96, 1.03) * lerpf(0.94, 1.08, _spin))   # pitch climbs with the spin
	var rm := PLANT_KICK if _planted else (MOVING_RECOIL if mobile else 1.0)
	# the aim is read before anything kicks it
	var origin := _cam.global_position
	var aim := -_cam.global_transform.basis.z
	var spread := lerpf(SPREAD, SPREAD_SPUN, _spin) * lerpf(1.0, 0.85, _aim) * (MOVING_SPREAD if mobile else 1.0)
	if _planted:
		spread = SPREAD_SPUN * PLANT_SPREAD * lerpf(1.0, 0.85, _aim)   # DUG IN: on the bipod
	var space := get_world_3d().direct_space_state
	var ends: Array[Vector3] = []
	for _s in Main.shots_per_round():      # RAPID ACTION III: sometimes a second goes with it, free
		var fwd := (aim + Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread))).normalized()
		var to := origin + fwd * RANGE
		var endp := to
		# heavy rounds: a body is punched through and the round carries on, a little
		# lighter, into whatever stands behind it; cover stops it
		var exclude: Array[RID] = []
		if _player != null:
			exclude.append(_player.get_rid())
		var cast_from := origin
		for pass_i in PIERCE + 1:
			var q := PhysicsRayQueryParameters3D.create(cast_from, to)
			q.collide_with_areas = false
			q.exclude = exclude
			var hit := Main.shot_ray(space, q)   # (WALLHACKS: through anything to the enemy)
			if hit.is_empty():
				break
			endp = hit.position
			var col = hit.collider
			var is_char: bool = col != null and (col.is_in_group("bots") or col.is_in_group("bot_part"))
			if col != null and col.has_method("take_damage"):
				var dmg := DAMAGE * _dmg_mult() * pow(0.8, float(pass_i))
				Main._src = "lmg"
				col.take_damage(dmg, hit.position)
				Main._src = ""
			if is_char:
				Sfx.play_3d(self, hit.position, "hit", 0.0, randf_range(0.95, 1.06))
				get_tree().call_group("game", "flash_hitmarker", false)
			else:
				_spawn_impact(hit.position)
				Sfx.play_3d(self, hit.position, "impact", -3.0, randf_range(0.95, 1.08))
				break
			if not (col is CollisionObject3D):
				break
			exclude.append((col as CollisionObject3D).get_rid())
			cast_from = hit.position + fwd * 0.05
		ends.append(endp)
	_kick(1.0 * rm, 0.35 * rm, 0.15 * minf(rm, 1.0), 0.0, 0.014 * rm)   # mostly vertical, little of it stays: hold it through a strafe
	# and the gun on its spring: heavy, so each round moves it less than the
	# rifle's does, but they come faster
	_rpv += lerpf(1.7, 0.9, _aim) * rm
	_rbv += lerpf(0.55, 0.35, _aim) * rm
	_rrv += randf_range(-0.55, 0.55) * (1.0 - 0.5 * _aim) * rm
	_ryv += randf_range(-0.35, 0.35) * (1.0 - 0.4 * _aim) * rm
	for e in ends:
		_spawn_tracer(_flash_root.global_position, e)
	_flash_t = 0.04
	_set_flash(true)
	_flash_light.light_energy = 7.0 + 3.0 * _spin
	_eject(_case_idx, PORT, Vector3(randf_range(-0.4, 0.4), randf_range(-2.6, -1.8), randf_range(0.0, 0.6)))
	_case_idx = (_case_idx + 1) % CASINGS
	_eject(CASINGS + _link_idx, CHUTE, Vector3(randf_range(1.8, 2.6), randf_range(0.4, 1.0), randf_range(-0.3, 0.3)))
	_link_idx = (_link_idx + 1) % LINKS
	if _mag == 0:
		Sfx.play_2d(self, "dry_fire", -8.0, 0.8)       # the belt's last link pulled through: the bolt slams on nothing
		if _reserve > 0:
			_dry_t = 0.0

func _start_reload() -> void:
	if _belt_fed():
		return   # OPEN BOLT: there is no reload — the belt never ends
	if _reloading or _mag >= Main.mag_cap(MAG_SIZE) or _reserve <= 0 or _draw_t < DRAW_READY:
		return
	_reloading = true
	# a hot swap with rounds still on the belt is quick; running the box dry is not
	_reload_hot = _mag >= HOT_SWAP_MIN
	_reload_time = (RELOAD_HOT if _reload_hot else RELOAD_DRY) * Main.reload_mult()
	_reload_t = 0.0
	_reload_sfx = 0
	_dry_t = -1.0
	_new_belt = false
	_spin = 0.0
	_update_ammo()

func _finish_reload() -> void:
	_reloading = false
	_new_belt = false
	_belt_k = 1.0
	var need := Main.mag_cap(MAG_SIZE) - _mag
	var take := mini(need, _reserve)
	_mag += take
	_reserve -= take
	_update_ammo()

func _update_ammo() -> void:
	if _ammo_label == null:
		return
	var planted := "   PLANTED" if _planted else ""
	if _belt_fed():
		_ammo_label.text = "%d  BELT%s" % [_mag, planted]
	elif _reloading:
		_ammo_label.text = "RELOAD %d / %d" % [_mag, _reserve]   # (the numbers live under it: a pack picked up mid-reload shows)
	else:
		_ammo_label.text = "%d / %d%s" % [_mag, _reserve, planted]

# ---- recoil hooks: the view kick itself lives in the player (one model for
# every gun); each gun reports its shot with its own weight, and reads the
# shared heat back to open its cone under sustained fire ----
const BLOOM := 0.0   # no bloom here: spin tightens the cone instead

