extends "res://scripts/gun.gd"
# Assault rifle: the precision gun. A flat-top AR with a tube red-dot, a
# free-float handguard with an angled foregrip, a brake on the muzzle and a
# collapsible stock. Its fight is range and precision: three rounds put down a
# rifleman at any distance, and its aimed dot is a laser, so it is the gun that
# lands headshots on purpose (half again, two to the head). A thirty-round
# magazine and a quick reload keep it in a long fight.
#
# The gun: an anodised upper with chamfered edges over a lower with a flared
# mag well, a bolt carrier that runs in the ejection port on every shot, a dust
# cover that flips open on the first round, a forward assist and a brass
# deflector, a working trigger, a bolt catch on the left, a curved aluminium
# magazine, a stippled grip and a stippled handguard with its slots.
#
# It handles like a closed-bolt rifle: a round rides in the chamber (30+1). The
# aim is read before the kick, and the kick rocks the gun about the shoulder on
# a spring. Run it dry and the bolt locks back; the support hand strips the
# magazine, brings a fresh one up the well and seats it, and from empty slaps
# the bolt catch to send the carrier home. The brake throws its flash out to
# the sides, brass flies forward and right, and a burst leaves smoke hanging.

const FIRE_RATE := 0.11
const DAMAGE := 44.0
const RANGE := 260.0
const SPREAD := 0.012
const ADS_SPREAD := 0.0015
const FIRST_SHOT := 0.5        # the first round after a pause goes into half the hip cone
const MAG_SIZE := 30           # in the magazine; one more rides in the chamber
const PICKUP_AMMO := 15            # half a magazine: full-auto
const RESERVE_START := 120
const RESERVE_CAP := 500         # the most carried past the magazine (2026-12-09)
const RELOAD_TACTICAL := 1.6   # round chambered: swap the magazine, keep the +1
const RELOAD_EMPTY := 1.95     # bolt locked back: swap it, then slap the bolt catch
const AUTO_RELOAD := 0.3       # run dry with the trigger held and it reloads itself after this
const BUFFER := 0.1            # a click this close to the end of the cooldown is held, not dropped
const DRAW_TIME := 0.45
const DRAW_READY := 0.32       # it can fire once the draw is this far along
const BOLT_TRAVEL := 0.045
const TRACER_COUNT := 10
const TRACER_LIFE := 0.04
const CASINGS := 20
const MUZZLE := Vector3(0.0, 0.085, -0.79)
const PORT := Vector3(0.036, 0.086, -0.01)     # where the spent case leaves the port
const PIVOT := Vector3(0.0, 0.03, 0.38)        # the kick rocks the gun about the butt, in the shoulder
const MAGWELL := Vector3(0.0, -0.04, -0.06)    # the reload turns the gun about the well
# Aim-down-sights: the red dot at gun-local (0, 0.185, -0.052) lands dead on the
# camera's axis, so the dot is the reticle and the round goes where it sits.
const ADS_HIP_POS := Vector3(0.28, -0.22, -0.45)
const ADS_AIM_POS := Vector3(0.0, -0.185, -0.30)
const ADS_FOV := 55.0
const ADS_SPEED := 14.0
const MELEE_RANGE := 3.9    # (50% up from 2.6, 2026-11-03)
const MELEE_DAMAGE := 70.0
const MELEE_SCRAP := 10   # rifle rounds refunded per melee kill (SCRAP HARVEST)
const RK_STIFF := 220.0
const RK_DAMP := 21.0
# The reloads as fractions of their length: the hand takes the magazine, draws
# it out, is down out of sight with the swap made, brings the new one under the
# well, seats it, and (from empty) comes up to the bolt catch, slaps it, and
# goes back to the foregrip.
const RT := {"grab": 0.13, "pull": 0.27, "swap": 0.33, "up": 0.48, "seat": 0.56, "back": 0.8}
const RE := {"grab": 0.11, "pull": 0.22, "swap": 0.27, "up": 0.39, "seat": 0.46,
	"hand": 0.56, "slap": 0.62, "back": 0.84}

var _bolt: Node3D              # the carrier in the port: runs on every shot, locks back on empty
var _dust: Node3D              # the ejection-port cover: flips open on the first round
var _catch: Node3D             # the bolt catch, slapped after an empty magazine
var _dust_open := false
var _released := false         # the carrier has gone home on this empty reload

const DRAW_SFX := Vector3(-7.0, 0.88, 0.95)   # the draw's sound: dB, pitch from, to

func _init() -> void:
	super()
	_mag = Main.mag_cap(MAG_SIZE) + 1       # rounds in the gun, the chambered one included
	_reserve = RESERVE_START
	_reload_time = RELOAD_TACTICAL

func _prepare() -> void:
	_fire_rate = FIRE_RATE * Main.fire_rate_mult()

func _holster() -> void:
	_reloading = false
	_released = false
	_dry_t = -1.0

# The rifle's surfaces, shared by every rifle this session.
static var _tex: Dictionary = {}
func _textures() -> Dictionary:
	if _tex.is_empty():
		_tex = {
			"steel": Tex.gunmetal(951), "grip": Tex.stipple(952, 1.0), "poly": Tex.stipple(953, 0.25),
			"flash": Tex.flash(), "tongue": Tex.tongue(), "puff": Tex.puff(),
		}
	return _tex

# ------------------------------------------------------------------ model ----

func _gtorus(mat: Material, inner_r: float, outer_r: float, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var tm := TorusMesh.new()
	Build.props(tm, {
		inner_radius = inner_r, outer_radius = outer_r, rings = 28, ring_segments = 10, material = mat,
	})
	Build.props(m, {
		mesh = tm, position = pos, rotation = Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z)),
	})
	_gun.add_child(m)
	return m

func _rail_teeth(mat: Material, y: float, z0: float, count: int, step: float) -> void:
	for i in count:
		_gpart(mat, Vector3(0.034, 0.006, 0.011), Vector3(0.0, y, z0 + float(i) * step))

func _build_viewmodel() -> void:
	_rig = Node3D.new()
	add_child(_rig)
	_wrist = Node3D.new()
	_wrist.position = PIVOT
	_rig.add_child(_wrist)
	_gun = Node3D.new()
	_gun.position = -PIVOT          # so gun-space coordinates are unchanged at rest
	_wrist.add_child(_gun)
	var anod := _tmat("steel", Color(0.19, 0.19, 0.205), 22.0, 0.45, 0.6, 0.6)      # anodised aluminium
	var steel := _tmat("steel", Color(0.24, 0.245, 0.26), 26.0, 0.32, 0.88, 0.6)
	var bright := _tmat("steel", Color(0.46, 0.47, 0.49), 30.0, 0.3, 0.9, 0.5)
	var poly := _tmat("poly", Color(0.09, 0.09, 0.1), 30.0, 0.66, 0.05, 0.8)
	var grip := _tmat("grip", Color(0.1, 0.098, 0.094), 34.0, 0.9, 0.0, 1.4)
	var fde := _tmat("poly", Color(0.36, 0.3, 0.2), 30.0, 0.7, 0.0, 0.9)             # flat dark earth furniture
	var fde_grip := _tmat("grip", Color(0.34, 0.28, 0.19), 34.0, 0.88, 0.0, 1.2)
	var brass := _tmat("steel", Color(0.9, 0.68, 0.32), 30.0, 0.3, 0.95, 0.4)
	var black := _plain(Color(0.03, 0.03, 0.035), 0.85)
	var rubber := _plain(Color(0.035, 0.035, 0.04), 0.95)
	var bore := _plain(Color(0.008, 0.008, 0.008), 1.0)
	var optic := _tmat("steel", Color(0.05, 0.05, 0.06), 30.0, 0.4, 0.5, 0.5)
	var glass := Build.mat({
		transparency = BaseMaterial3D.TRANSPARENCY_ALPHA, albedo_color = Color(0.10, 0.16, 0.18, 0.18),
		roughness = 0.05,
	})

	# ===== lower receiver: body, a flared mag well, the buffer junction =====
	_gpart(anod, Vector3(0.06, 0.07, 0.25), Vector3(0.0, 0.01, 0.035))
	_gpart(anod, Vector3(0.066, 0.055, 0.085), Vector3(0.0, -0.045, -0.06))         # mag well
	_gpart(anod, Vector3(0.072, 0.012, 0.094), Vector3(0.0, -0.074, -0.06))         # its flared lip
	_gpart(anod, Vector3(0.058, 0.045, 0.05), Vector3(0.0, 0.045, 0.165))           # buffer junction
	for side in [0.0335, -0.0335]:
		_gpart(black, Vector3(0.002, 0.03, 0.002), Vector3(side, 0.0, -0.105))       # takedown pin heads
		_gcyl(steel, 0.0045, 0.004, Vector3(side, 0.03, 0.14), Vector3(0, 0, 90), 10)
	# ===== upper receiver: chamfered, flat top rail, port, assist, deflector =====
	_gpart(anod, Vector3(0.064, 0.07, 0.40), Vector3(0.0, 0.08, -0.04))
	_gpart(anod, Vector3(0.02, 0.02, 0.40), Vector3(0.029, 0.112, -0.04), Vector3(0, 0, 45))
	_gpart(anod, Vector3(0.02, 0.02, 0.40), Vector3(-0.029, 0.112, -0.04), Vector3(0, 0, -45))
	_gpart(anod, Vector3(0.03, 0.01, 0.46), Vector3(0.0, 0.121, -0.10))
	_rail_teeth(steel, 0.128, -0.31, 20, 0.022)
	_gpart(bore, Vector3(0.003, 0.03, 0.09), Vector3(0.0325, 0.086, -0.01))          # the port
	_bolt = Node3D.new()
	_gun.add_child(_bolt)
	_part_on(_bolt, bright, Vector3(0.004, 0.024, 0.06), Vector3(0.0333, 0.086, -0.02))       # bolt carrier
	_part_on(_bolt, black, Vector3(0.002, 0.004, 0.05), Vector3(0.0355, 0.09, -0.02))         # its cut
	_part_on(_bolt, steel, Vector3(0.004, 0.008, 0.012), Vector3(0.035, 0.093, -0.045))       # extractor
	_dust = Node3D.new()
	_dust.position = Vector3(0.0345, 0.071, -0.01)                                 # hinged along the port's foot
	_gun.add_child(_dust)
	_part_on(_dust, anod, Vector3(0.003, 0.03, 0.088), Vector3(0.0, 0.015, 0.0))
	_part_on(_dust, steel, Vector3(0.004, 0.006, 0.01), Vector3(0.0015, 0.024, 0.03))         # its latch bump
	_gpart(anod, Vector3(0.016, 0.026, 0.016), Vector3(0.038, 0.072, 0.05))         # brass deflector
	_gcyl(steel, 0.011, 0.026, Vector3(0.04, 0.094, 0.075), Vector3(0, 0, 90))      # forward assist
	_gcyl(bright, 0.009, 0.006, Vector3(0.054, 0.094, 0.075), Vector3(0, 0, 90))
	_gpart(anod, Vector3(0.068, 0.03, 0.09), Vector3(0.0, 0.092, 0.115))            # charging-handle housing
	_gpart(steel, Vector3(0.02, 0.016, 0.06), Vector3(0.0, 0.118, 0.14))            # charging handle
	_gpart(steel, Vector3(0.05, 0.012, 0.02), Vector3(0.0, 0.118, 0.168))           # its wings
	# ===== controls: selector, mag release, bolt catch =====
	_gcyl(steel, 0.008, 0.02, Vector3(-0.036, 0.012, 0.09), Vector3(0, 0, 90))
	_gpart(poly, Vector3(0.008, 0.016, 0.026), Vector3(-0.043, 0.008, 0.09))
	_gpart(bright, Vector3(0.012, 0.014, 0.014), Vector3(0.036, -0.005, -0.02))     # mag release
	_catch = Node3D.new()
	_gun.add_child(_catch)
	_part_on(_catch, steel, Vector3(0.006, 0.026, 0.018), Vector3(-0.034, 0.028, -0.03))
	_part_on(_catch, grip, Vector3(0.004, 0.012, 0.016), Vector3(-0.0375, 0.02, -0.03))     # its paddle
	# ===== trigger and guard =====
	_gpart(anod, Vector3(0.016, 0.006, 0.095), Vector3(0.0, -0.062, 0.035))
	_gpart(anod, Vector3(0.016, 0.04, 0.006), Vector3(0.0, -0.044, -0.012))
	_gpart(anod, Vector3(0.016, 0.03, 0.006), Vector3(0.0, -0.048, 0.082))
	_trigger = Node3D.new()
	_trigger.position = Vector3(0.0, -0.025, 0.025)
	_gun.add_child(_trigger)
	_part_on(_trigger, bright, Vector3(0.008, 0.022, 0.008), Vector3(0.0, -0.011, 0.0))
	_part_on(_trigger, bright, Vector3(0.008, 0.008, 0.012), Vector3(0.0, -0.02, -0.004), Vector3(-24, 0, 0))
	# ===== the pistol grip, on its own pivot, stippled, with a beavertail =====
	_grip_piv = Node3D.new()
	_grip_piv.position = Vector3(0.0, -0.025, 0.12)
	_grip_piv.rotation.x = deg_to_rad(-20.0)
	_gun.add_child(_grip_piv)
	_part_on(_grip_piv, poly, Vector3(0.044, 0.125, 0.05), Vector3(0.0, -0.0625, 0.0))
	for side in [0.0225, -0.0225]:
		_part_on(_grip_piv, grip, Vector3(0.003, 0.095, 0.04), Vector3(side, -0.068, 0.0))
	_part_on(_grip_piv, grip, Vector3(0.04, 0.1, 0.003), Vector3(0.0, -0.066, -0.0255))      # stippled frontstrap
	_part_on(_grip_piv, poly, Vector3(0.042, 0.03, 0.024), Vector3(0.0, -0.008, 0.032), Vector3(25, 0, 0))   # beavertail
	_part_on(_grip_piv, poly, Vector3(0.048, 0.01, 0.056), Vector3(0.0, -0.126, 0.002))      # grip cap
	# ===== the magazine: its own node so the support hand can swap it =====
	_magazine = Node3D.new()
	_gun.add_child(_magazine)
	_part_on(_magazine, anod, Vector3(0.05, 0.11, 0.072), Vector3(0.0, -0.095, -0.062), Vector3(6, 0, 0))
	_part_on(_magazine, anod, Vector3(0.048, 0.1, 0.07), Vector3(0.0, -0.19, -0.085), Vector3(16, 0, 0))
	for i in 4:
		_part_on(_magazine, black, Vector3(0.052, 0.004, 0.072), Vector3(0.0, -0.075 - float(i) * 0.045, -0.06 - float(i) * 0.012), Vector3(12, 0, 0))
	_part_on(_magazine, poly, Vector3(0.054, 0.024, 0.078), Vector3(0.0, -0.245, -0.104), Vector3(16, 0, 0))   # floor plate
	_part_on(_magazine, brass, Vector3(0.012, 0.01, 0.05), Vector3(0.0, -0.038, -0.058))      # the top round
	# ===== handguard: free-float, stippled FDE, slotted, rail on top =====
	_gpart(fde, Vector3(0.062, 0.062, 0.34), Vector3(0.0, 0.085, -0.31))
	_gpart(fde, Vector3(0.02, 0.02, 0.34), Vector3(0.027, 0.054, -0.31), Vector3(0, 0, 45))   # lower chamfers
	_gpart(fde, Vector3(0.02, 0.02, 0.34), Vector3(-0.027, 0.054, -0.31), Vector3(0, 0, -45))
	_gpart(anod, Vector3(0.03, 0.01, 0.34), Vector3(0.0, 0.121, -0.31))
	_rail_teeth(steel, 0.128, -0.47, 7, 0.022)
	for sx in [-1.0, 1.0]:
		for i in 5:
			_gpart(black, Vector3(0.004, 0.012, 0.032), Vector3(sx * 0.031, 0.088, -0.21 - float(i) * 0.054))   # M-LOK slots
	for i in 4:
		_gpart(black, Vector3(0.012, 0.004, 0.032), Vector3(0.0, 0.0535, -0.23 - float(i) * 0.06))
	_gtorus(steel, 0.006, 0.009, Vector3(-0.032, 0.085, -0.17), Vector3(0, 0, 90))   # QD sling cup
	# ===== the angled foregrip, on its own frame =====
	_afg = Node3D.new()
	_afg.position = Vector3(0.0, 0.054, -0.345)
	_afg.rotation.x = deg_to_rad(22.0)
	_gun.add_child(_afg)
	_part_on(_afg, fde, Vector3(0.03, 0.085, 0.036), Vector3(0.0, -0.042, 0.0))
	_part_on(_afg, fde_grip, Vector3(0.032, 0.06, 0.004), Vector3(0.0, -0.045, -0.0185))     # its gripping face
	_part_on(_afg, fde, Vector3(0.034, 0.012, 0.05), Vector3(0.0, -0.004, 0.012))            # thumb shelf
	# ===== barrel and brake =====
	_gcyl(steel, 0.013, 0.24, Vector3(0.0, 0.085, -0.6), Vector3(90, 0, 0))
	_gcyl(steel, 0.02, 0.08, Vector3(0.0, 0.085, -0.745), Vector3(90, 0, 0), 20)
	for i in 3:
		for sx in [-1.0, 1.0]:
			_gpart(bore, Vector3(0.006, 0.026, 0.01), Vector3(sx * 0.0185, 0.085, -0.722 - float(i) * 0.02))   # side ports
	_gcyl(bore, 0.009, 0.05, Vector3(0.0, 0.085, -0.775), Vector3(90, 0, 0))
	# ===== the collapsible stock =====
	_gcyl(anod, 0.02, 0.18, Vector3(0.0, 0.06, 0.22), Vector3(90, 0, 0))
	_gpart(poly, Vector3(0.052, 0.09, 0.14), Vector3(0.0, 0.03, 0.30))
	_gpart(poly, Vector3(0.06, 0.03, 0.1), Vector3(0.0, 0.09, 0.30))               # cheek riser
	_gpart(poly, Vector3(0.012, 0.06, 0.1), Vector3(0.0, -0.01, 0.31))             # underside strut
	_gpart(steel, Vector3(0.01, 0.02, 0.04), Vector3(0.0, -0.02, 0.3))             # adjustment lever
	_gpart(rubber, Vector3(0.058, 0.12, 0.022), Vector3(0.0, 0.03, 0.385))          # recoil pad
	# ===== the optic: a tube red dot; hollow rings and struts keep the bore clear,
	# the sight line sits at y = 0.185 so the dot lands on the point of impact =====
	_gpart(optic, Vector3(0.05, 0.035, 0.1), Vector3(0.0, 0.1345, -0.02))          # mount, clear of the bore
	_gpart(anod, Vector3(0.072, 0.016, 0.06), Vector3(0.0, 0.124, -0.02))
	_gcyl(steel, 0.012, 0.024, Vector3(0.044, 0.126, -0.02), Vector3(0, 0, 90))
	for i in 18:                                                                    # the tube: staves round an open bore
		var th := TAU * float(i) / 18.0
		_gpart(optic, Vector3(0.006, 0.0124, 0.08), Vector3(cos(th) * 0.034, 0.185 + sin(th) * 0.034, -0.02), Vector3(0, 0, rad_to_deg(th)))
	_gtorus(optic, 0.03, 0.039, Vector3(0.0, 0.185, 0.016), Vector3(90, 0, 0))
	_gtorus(optic, 0.028, 0.040, Vector3(0.0, 0.185, -0.058), Vector3(90, 0, 0))
	_gcyl(steel, 0.013, 0.024, Vector3(0.0, 0.224, -0.012))                        # elevation turret
	_gcyl(steel, 0.016, 0.008, Vector3(0.0, 0.238, -0.012))
	_gcyl(steel, 0.013, 0.024, Vector3(0.030, 0.185, -0.012), Vector3(0, 0, 90))   # windage turret
	_gcyl(steel, 0.016, 0.008, Vector3(0.044, 0.185, -0.012), Vector3(0, 0, 90))
	_gcyl(steel, 0.015, 0.022, Vector3(-0.031, 0.185, 0.012), Vector3(0, 0, 90))   # brightness knob
	_gtorus(optic, 0.030, 0.038, Vector3(0.0, 0.185, -0.074), Vector3(90, 0, 0))   # hood
	_gtorus(rubber, 0.028, 0.037, Vector3(0.0, 0.185, 0.030), Vector3(90, 0, 0))   # eyecup
	_gcyl(glass, 0.027, 0.004, Vector3(0.0, 0.185, -0.056), Vector3(90, 0, 0))     # objective lens
	var dot := MeshInstance3D.new()                                                 # the reticle
	var dm := SphereMesh.new()
	Build.props(dm, {radius = 0.0014, height = 0.0028, material = _glow(Color(1.0, 0.12, 0.10), 8.0)})
	dot.mesh = dm
	dot.position = Vector3(0.0, 0.185, -0.052)
	_gun.add_child(dot)
	_build_hands()

# ------------------------------------------------------------------ hands ----
# The shared gloved hands (hands.gd): the firing hand round the pistol grip with
# its finger on the trigger and its thumb on the selector, the support hand
# closed on the angled foregrip with its thumb along the handguard. The support
# hand leaves for the reload.

# The grip's outline in grip space (x, z)...
const GRIP_C := Vector2(0.0, 0.0)
const GRIP_H := Vector2(0.0225, 0.025)
const GRIP_K := 0.007
# ...and the foregrip's, in its frame (Y up its length).
const AFG_H := Vector2(0.015, 0.018)
const AFG_K := 0.01
const SUP_FORE := Vector3(-0.55, -0.55, 0.63)       # the support forearm at rest
# The support hand's grip: the middle of its closed fingers on the foregrip and
# the way the grip runs, at rest; where it goes to work on the magazine (its
# grip running up the mag into the well) and on the bolt catch.
const CUP_O := Vector3(0.0, 0.0123, -0.362)
const CUP_AXIS := Vector3(0.0, 0.927, 0.375)
const MAG_CUP := Vector3(0.0, -0.15, -0.075)
const MAG_UP := Vector3(0.0, 0.96, 0.28)
const MAG_FORE := Vector3(-0.45, -0.65, 0.55)
const CATCH_CUP := Vector3(-0.056, 0.03, -0.04)
const CATCH_FORE := Vector3(-0.6, -0.65, 0.4)

func _build_hands() -> void:
	var h := Hands.new("rifle")
	var to_grip := _grip_piv.transform.affine_inverse()
	# ---- the firing hand ----
	var mcp: Array = []
	var ij := [Vector3(0.034, -0.008, 0.008), to_grip * Vector3(0.034, -0.04, 0.055),
		to_grip * Vector3(0.014, -0.044, 0.014), to_grip * Vector3(-0.008, -0.045, 0.01)]
	h.digit(_grip_piv, ij, 0.0125, to_grip.basis * Vector3(1.0, 0.2, 0.0))   # its last pad on the trigger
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
	_gun.add_child(_support)
	var ap := Node3D.new()
	ap.transform = _afg.transform
	_support.add_child(ap)
	var to_afg := _afg.transform.affine_inverse()
	var smcp: Array = []
	var sk := Vector3.ZERO
	for f in [[-0.015, 0.0128, -0.004, [0.058, 0.038, 0.03]],
			[-0.04, 0.0134, -0.004, [0.062, 0.04, 0.032]],
			[-0.065, 0.0128, 0.0, [0.058, 0.038, 0.03]],
			[-0.088, 0.0112, 0.006, [0.048, 0.032, 0.026]]]:
		smcp.append(h.wrap_finger(ap, f[0], f[1], f[2], f[3], -1.0, Vector2.ZERO, AFG_H, AFG_K))
		sk += smcp[smcp.size() - 1] / 4.0
	var swrist := h.hand_body(ap, smcp, Vector3.LEFT, Vector3.BACK, Vector3(0.12, 0.0, 0.0), _afg.transform.basis.inverse() * SUP_FORE)
	h.thumb(ap, [sk.lerp(swrist, 0.5) + Vector3(0.008, 0.03, 0.0), to_afg * Vector3(-0.04, 0.05, -0.335),
		to_afg * Vector3(-0.046, 0.068, -0.355), to_afg * Vector3(-0.048, 0.078, -0.39),
		to_afg * Vector3(-0.046, 0.083, -0.415)], 0.0136, _afg.transform.basis.inverse() * Vector3(-0.8, 0.6, 0.0))

# ------------------------------------------------------------------ effects --

func _build_fx() -> void:
	var t := _textures()
	# the brake throws its blast out to the sides through its ports, and a
	# short tongue straight on; each a crossed pair of cards (the texture's
	# flame runs along the card's +x) so it reads from any angle
	_make_flash(_gun, MUZZLE, Color(1.0, 0.9, 0.7, 0.9), 0.17, [
		[Vector3(0.0, 0.0, 0.0), Vector3(0.075, 0.0, 0.045), Vector2(0.13, 0.045)],
		[Vector3(90.0, 0.0, 0.0), Vector3(0.075, 0.0, 0.045), Vector2(0.13, 0.045)],
		[Vector3(0.0, 180.0, 0.0), Vector3(-0.075, 0.0, 0.045), Vector2(0.13, 0.045)],
		[Vector3(90.0, 180.0, 0.0), Vector3(-0.075, 0.0, 0.045), Vector2(0.13, 0.045)],
		[Vector3(0.0, 90.0, 0.0), Vector3(0.0, 0.0, -0.055), Vector2(0.12, 0.04)],
		[Vector3(90.0, 90.0, 0.0), Vector3(0.0, 0.0, -0.055), Vector2(0.12, 0.04)],
	], Color(1.0, 0.78, 0.45), 7.0)
	_smoke = _smoke_emitter(t["puff"])
	_flash_root.add_child(_smoke)
	_set_flash(false)
	# tracers: faint streaks, not lasers
	var tmat := _glow(Color(1.0, 0.82, 0.5), 2.2)
	_make_tracers(TRACER_COUNT, Vector3(0.014, 0.014, 1.0), tmat)
	# spent 5.56 cases, pooled: longer and bottlenecked
	var brass := Build.mat({albedo_color = Color(0.86, 0.66, 0.30), metallic = 0.9, roughness = 0.32})
	var cm := CylinderMesh.new()
	Build.props(cm, {
		top_radius = 0.0035, bottom_radius = 0.0052, height = 0.032, radial_segments = 8, rings = 1,
		material = brass,
	})
	_make_cases(CASINGS, cm)

func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	add_child(_hud_layer)
	_ammo_label = Hud.ammo(_hud_layer, "ASSAULT RIFLE", Main.mag_cap(MAG_SIZE) + 1)

# ------------------------------------------------------------------- tick ----

func _physics_process(delta: float) -> void:
	_update_cases(delta)              # spent brass keeps falling after you switch away
	if not active:
		return
	_cooldown -= delta                # runs below zero while the trigger is held: see _fire
	_buffer = maxf(0.0, _buffer - delta)
	_draw_t = minf(_draw_t + delta, DRAW_TIME)
	_since_shot += delta
	_cycle_t += delta
	if _since_shot > 0.25:
		_burst = 0
	if not _smoked and _since_shot > 0.15:
		_smoked = true
		_smoke.restart()                  # the burst's breath hangs at the brake

	# ---- input: reload, then the trigger (held for full auto; an early tap is
	#      kept briefly; a pull on empty clicks and reloads) ----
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
	var pulled := Input.is_action_just_pressed("fire")
	if pulled:
		_buffer = BUFFER
	var held := Input.is_action_pressed("fire")
	if (held or _buffer > 0.0) and _cooldown <= 0.0 and not _reloading and _draw_t >= DRAW_READY:
		_buffer = 0.0
		if _mag > 0:
			_fire()
		elif pulled:
			Sfx.play_2d(self, "dry_fire", -4.0, randf_range(0.92, 0.98))
			_start_reload()
	if not held and _cooldown < 0.0:
		_cooldown = 0.0                   # let go: no owed time carries into the next burst

	# ---- aim ----
	var want_aim := Input.is_action_pressed("aim") and not _reloading and _draw_t >= DRAW_READY
	_aim_toward(want_aim, delta)

	_animate(delta, held)
	_update_flash(delta)

func _update_flash(delta: float) -> void:
	if _flash_t > 0.0:
		_flash_t -= delta
		var f := clampf(_flash_t / 0.045, 0.0, 1.0)
		_flash_star.scale = Vector3.ONE * randf_range(0.75, 1.2) * (0.6 + 0.6 * f)
		_flash_star.rotation.z = randf() * TAU
		for tq in _tongues:
			tq.scale = Vector3(randf_range(0.75, 1.25) * (0.6 + 0.5 * f), randf_range(0.8, 1.2), 1.0)
		_tongue_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.3 + 0.7 * f)
		_flash_light.light_energy = 6.5 * f
		if _flash_t <= 0.0:
			_set_flash(false)
	_fade_tracers(delta)

# How the gun moves with you (the base's _carry reads it): the recoil pivot,
# the landing dip [pitch, push], the lag behind your aim [gain, limit, follow]
# and how much of it is left aimed, the stride bob [x, y, roll] and how much
# aimed, the stride's rate [base, per m/s], breathing [rate; height, pitch],
# the sprint carry [in, out; pose] and the pose it is drawn up from.
const FEEL := {
	"wrist": PIVOT, "land": Vector2(2.8, 0.3), "sway": Vector3(0.012, 0.1, 7.5), "sway_aim": 0.3,
	"bob": Vector3(0.009, 0.011, 0.022), "bob_aim": 0.25, "stride": Vector2(3.0, 0.72),
	"breath_rate": 0.0015, "breath": Vector2(0.0018, 0.004), "sprint_rate": Vector2(7.5, 15.0),
	"sprint_pos": Vector3(-0.05, -0.04, 0.03), "sprint_rot": Vector3(-0.4, 0.42, 0.3),
	"draw_pos": Vector3(0.0, -0.26, 0.06), "draw_rot": Vector3(-0.9, 0.0, 0.5),
}

func _animate(delta: float, held: bool) -> void:
	# the gun moving with you (base: _carry): [sway, bob and breath, the carry and the draw]
	var c := _carry(delta)

	# ---- the reload: the cant, the support hand, the magazine, the catch ----
	var tilt := 0.0
	var catch_k := 0.0
	var hand := Transform3D.IDENTITY
	var mag := Transform3D.IDENTITY
	var pressed := 0.0
	if _reloading:
		var r := _reload_pose()
		tilt = r[0]
		catch_k = r[1]
		hand = r[2]
		mag = r[3]
		pressed = r[4]
	_support.transform = hand
	_magazine.transform = mag
	_catch.position.x = 0.003 * pressed

	var rp: Vector3 = c[0] + c[2]
	var rr: Vector3 = c[1] + c[3]
	# a long gun turns about its butt in the shoulder, not about its middle...
	var rb := Basis.from_euler(rr)
	var carry := Transform3D(rb, rp + PIVOT - rb * PIVOT)
	# ...except to reload it: it is brought in and rolled about the well so the
	# well faces the support hand, then turned back to show the left side for
	# the catch
	var tb := Basis.from_euler(Vector3(0.18, 0.2, -0.45) * tilt + Vector3(0.0, -0.08, 0.55) * catch_k)
	var load := Transform3D(tb, Vector3(-0.13, 0.11, 0.03) * tilt + MAGWELL - tb * MAGWELL)
	_rig.transform = carry * load

	# ---- the action: the carrier runs and locks back on empty; the dust cover
	#      flies open on the first round; the trigger breaks ----
	var locked := _mag == 0 and not _released
	var bk := 0.0
	if locked:
		bk = 1.0
	elif _cycle_t < 0.02:
		bk = _cycle_t / 0.02                                       # thrown back
	elif _cycle_t < 0.075:
		bk = 1.0 - smoothstep(0.02, 0.075, _cycle_t)               # run home by the buffer spring
	_bolt.position.z = bk * BOLT_TRAVEL
	_dust.rotation.z = lerpf(_dust.rotation.z, -1.9 if _dust_open else 0.0, 1.0 - exp(-30.0 * delta))
	var trig := held and _mag > 0 and not _reloading or _since_shot < 0.06
	_trigger.rotation.x = lerpf(_trigger.rotation.x, -0.3 if trig else 0.0, 1.0 - exp(-40.0 * delta))

# Where the reload is: the gun's cant, the turn to show the catch, the support
# hand, the magazine riding in it, and the catch pressed in. The magazine is
# carried rigidly by the hand from the moment it takes hold of it until it is
# seated, so it goes where the hand goes.
func _reload_pose() -> Array:
	var u := clampf(_reload_t / _reload_time, 0.0, 1.0)
	var bp: Dictionary = RE if _reload_empty else RT
	var grab: float = bp["grab"]
	var pull: float = bp["pull"]
	var swap: float = bp["swap"]
	var up: float = bp["up"]
	var seat: float = bp["seat"]
	var back: float = bp["back"]
	var tilt := smoothstep(0.0, grab + 0.04, u) * (1.0 - smoothstep(back, 1.0, u))
	var g_seat := _grip_at(MAG_CUP, MAG_UP, MAG_FORE)
	var g_pull := _grip_at(MAG_CUP - MAG_UP * 0.14, MAG_UP, MAG_FORE)
	var g_down := Transform3D(Basis(Vector3.FORWARD, -0.6) * g_pull.basis, g_pull.origin + Vector3(-0.06, -0.26, 0.12))
	var g_under := _grip_at(MAG_CUP - MAG_UP * 0.07, MAG_UP, MAG_FORE)
	var hand := Transform3D.IDENTITY
	var catch_k := 0.0
	var pressed := 0.0
	if u < grab:
		hand = Transform3D.IDENTITY.interpolate_with(g_seat, smoothstep(0.0, grab, u))
	elif u < pull:
		hand = g_seat.interpolate_with(g_pull, smoothstep(grab, pull, u))
	elif u < swap:
		hand = g_pull.interpolate_with(g_down, smoothstep(pull, swap, u))
	elif u < up:
		hand = g_down.interpolate_with(g_under, smoothstep(swap, up, u))
	elif u < seat:
		hand = g_under.interpolate_with(g_seat, smoothstep(up, seat, u))
	elif not _reload_empty:
		hand = g_seat.interpolate_with(Transform3D.IDENTITY, smoothstep(seat, back, u))
	else:
		var hd: float = bp["hand"]
		var sl: float = bp["slap"]
		var g_near := _grip_at(CATCH_CUP + Vector3(-0.05, 0.0, 0.0), CUP_AXIS, CATCH_FORE)
		var g_catch := _grip_at(CATCH_CUP, CUP_AXIS, CATCH_FORE)
		catch_k = smoothstep(seat, hd, u) * (1.0 - smoothstep(sl + 0.04, back, u))
		if u < hd:
			hand = g_seat.interpolate_with(g_near, smoothstep(seat, hd, u))
		elif u < sl:
			var k := smoothstep(hd, sl, u)
			hand = g_near.interpolate_with(g_catch, k * k)        # the slap: accelerating in
			pressed = k * k
		elif u < sl + 0.04:
			hand = g_catch
			pressed = 1.0 - (u - sl) / 0.04
		else:
			hand = g_catch.interpolate_with(Transform3D.IDENTITY, smoothstep(sl + 0.04, back, u))
	var mag := Transform3D.IDENTITY
	if u >= grab and u < seat:
		mag = hand * g_seat.affine_inverse()
	return [tilt, catch_k, hand, mag, pressed]

# The reload's sounds and kicks, each once, at its moment.
func _reload_events() -> void:
	var u := _reload_t / _reload_time
	var bp: Dictionary = RE if _reload_empty else RT
	if u >= float(bp["grab"]) and not (_reload_sfx & 1):
		_reload_sfx |= 1
		Sfx.play_2d(self, "ar_mag_out", -4.0, randf_range(0.97, 1.03))
	if u >= float(bp["seat"]) - 0.01 and not (_reload_sfx & 2):
		_reload_sfx |= 2
		Sfx.play_2d(self, "ar_mag_in", -2.0, randf_range(0.97, 1.03))
		_rpv += 1.6                          # seated: the rifle jumps in your hands
		_rbv -= 0.18
	if _reload_empty and u >= float(bp["slap"]) and not (_reload_sfx & 4):
		_reload_sfx |= 4
		_released = true
		Sfx.play_2d(self, "ar_bolt", -2.0, randf_range(0.97, 1.03))
		_rpv += 2.2                          # the carrier slamming home rocks it
		_rbv += 0.32

# ----------------------------------------------------------------- casings --

func _eject_case() -> void:
	var i := _case_idx
	_case_idx = (_case_idx + 1) % _cases.size()
	var c := _cases[i]
	var b := _gun.global_transform.basis
	c.global_transform = Transform3D(b * Basis(Vector3.RIGHT, PI * 0.5), _gun.to_global(PORT))
	var pv := (_player as CharacterBody3D).velocity if _player is CharacterBody3D else Vector3.ZERO
	# out to the right and a little forward, the way an AR throws its brass
	_case_v[i] = b * Vector3(randf_range(2.6, 3.4), randf_range(0.9, 1.5), randf_range(-0.9, -0.3)) + pv * 0.85
	_case_w[i] = Vector3(randf_range(-30.0, 30.0), randf_range(-20.0, 20.0), randf_range(-30.0, 30.0))
	_case_life[i] = 3.0
	_case_bounce[i] = 0
	c.visible = true

# ------------------------------------------------------------------ firing --

# SCRAP HARVEST II: a melee kill puts a full magazine in the gun, free (not out
# of the reserve). Not mid-reload: the reload is already bringing one.
func _scrap_refill() -> void:
	if _reloading:
		return
	_mag = maxi(_mag, Main.mag_cap(MAG_SIZE) + 1)
	_dry_t = -1.0
	_update_ammo()

func _fire() -> void:
	_mag -= 1
	# in a held burst the time the last tick overshot the cycle is carried into
	# the next, so it really runs at its rated rate rather than rounding every
	# cycle up to whole physics ticks; a fresh pull starts a clean cycle
	var owed := clampf(-_cooldown, 0.0, 0.02) if _since_shot < _fire_rate + 0.03 else 0.0
	_cooldown = _fire_rate / Main.rush() - owed     # ADRENALINE, live
	var first := _burst == 0
	_burst += 1
	_cycle_t = 0.0
	_since_shot = 0.0
	_smoked = false
	_dust_open = true
	_sprint_k *= 0.2                   # firing snaps the gun up out of the carry
	_update_ammo()
	# the aim is read before anything kicks it: a round cone, the first round
	# of a burst into half of it, opening with heat
	var origin := _cam.global_position
	var eye := _cam.global_transform.basis
	var spread := lerpf(SPREAD, ADS_SPREAD, _aim) * (1.0 + _heat() * BLOOM)
	if first:
		spread *= FIRST_SHOT
	var space := get_world_3d().direct_space_state
	# OVERPENETRATION: FMJ rounds punch through everyone AND cover, hitting
	# everything in a line (mild falloff per body); otherwise stop at the first.
	var pierce: bool = Main._upgrades.get("wu_rifle_pierce", false)
	# TUNGSTEN: instead of losing a little to everything it goes through, the
	# round gains 20% for every body it has gone through (walls cost it nothing)
	var tungsten: bool = pierce and Main._upgrades.get("wu_rifle_tungsten", false)
	var ends: Array[Vector3] = []
	for _s in Main.shots_per_round():      # RAPID ACTION III: sometimes a second goes with it, free
		var a := randf() * TAU
		var r := spread * pow(randf(), 0.75)
		var fwd := (-eye.z + eye.x * cos(a) * r + eye.y * sin(a) * r).normalized()
		var to := origin + fwd * RANGE
		var endp := to
		var bodies := 0
		var exclude: Array[RID] = []
		if _player != null:
			exclude.append(_player.get_rid())
		var cast_from := origin
		var pass_i := 0
		while true:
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
				var dmg := DAMAGE * _dmg_mult() * (pow(1.2, float(bodies)) if tungsten else pow(0.88, float(pass_i)))
				Main._src = "rifle"
				col.take_damage(dmg, hit.position)
				Main._src = ""
			if is_char:
				bodies += 1
				Sfx.play_3d(self, hit.position, "hit", 0.0, randf_range(0.95, 1.06))
				get_tree().call_group("game", "flash_hitmarker", false)
			else:
				_spawn_impact(hit.position)
				Sfx.play_3d(self, hit.position, "impact", -3.0, randf_range(0.95, 1.08))
			if not pierce:
				break
			if col is CollisionObject3D:
				exclude.append((col as CollisionObject3D).get_rid())   # punch through it
			cast_from = hit.position + fwd * 0.05
			pass_i += 1
			if pass_i >= 16:
				break
		ends.append(to if pierce else endp)   # an FMJ round draws its full streak down the lane
	Sfx.play_2d(self, "ar_shot", 0.0, randf_range(0.97, 1.04))
	# now the kick: the view, and the rifle on its spring in the shoulder
	_kick(1.35, 0.4, 0.35, 0.12, 0.012)
	_rpv += lerpf(2.6, 1.4, _aim)
	_rbv += lerpf(0.75, 0.5, _aim)
	_rrv += randf_range(-0.6, 0.6) * (1.0 - 0.5 * _aim)
	_ryv += sin(float(_burst) * 0.7) * 0.3 * (1.0 - 0.4 * _aim)
	for e in ends:
		_spawn_tracer(_flash_root.global_position, e)
	_flash_t = 0.045
	_set_flash(true)
	_flash_light.light_energy = 6.5
	_eject_case()
	if _mag == 0:
		Sfx.play_2d(self, "dry_fire", -8.0, 0.95)       # the carrier catching on the follower: run dry
		if _reserve > 0:
			_dry_t = 0.0

func _start_reload() -> void:
	if _reloading or _mag >= Main.mag_cap(MAG_SIZE) + 1 or _reserve <= 0 or _draw_t < DRAW_READY:
		return
	_reloading = true
	_reload_empty = _mag == 0
	_released = false
	_dry_t = -1.0
	_reload_time = (RELOAD_EMPTY if _reload_empty else RELOAD_TACTICAL) * Main.reload_mult()
	_reload_t = 0.0
	_reload_sfx = 0
	_update_ammo()

# The new magazine is full; from empty the catch chambers one out of it.
func _finish_reload() -> void:
	_reloading = false
	var target := Main.mag_cap(MAG_SIZE) + (0 if _reload_empty else 1)
	var take := mini(target - _mag, _reserve)
	_mag += take
	_reserve -= take
	_released = false
	_update_ammo()

func _update_ammo() -> void:
	if _ammo_label == null:
		return
	if _reloading:
		_ammo_label.text = "RELOAD %d / %d" % [_mag, _reserve]   # (the numbers live under it: a pack picked up mid-reload shows)
	elif _mag > 0:
		_ammo_label.text = "%d+1 / %d" % [_mag - 1, _reserve]
	else:
		_ammo_label.text = "0 / %d" % _reserve

# ---- recoil hooks: the view kick itself lives in the player (one model for
# every gun); each gun reports its shot with its own weight, and reads the
# shared heat back to open its cone under sustained fire ----
const BLOOM := 0.8   # how far the cone opens at full heat

