extends "res://scripts/gun.gd"
# SMG: a compact full-auto bullet hose, and the fastest killer in the game at
# arm's length. Heavy rounds through a wide cone: inside ten metres nothing
# empties a rifleman quicker, and past twenty the cone throws most of a burst
# into the air, so range is the rifle's. It is also the handiest thing you carry:
# quickest up from the draw, quickest to the sights, a little lighter on your
# feet, and it kicks no harder on the run than standing still.
#
# The gun: a stippled polymer lower under a chamfered steel upper with stamped
# ribs down its flanks, a squared polymer handguard (a rail on top, slots down
# its flanks, a hand stop at its front) with the barrel out of it to a clamped
# sight block and a slotted compensator, a hooded front post with a fibre dot
# and a notch rear sight between protective ears, a curved polymer magazine, a
# stippled grip with finger swells, and no stock: the end cap carries a buffer
# knob and a sling plate. The bolt rides in the ejection port and runs on every shot; the
# charging handle sits forward on the left. (2026-12-08, asked for: the support
# hand was on a slim shroud near the muzzle, "gripping the barrel itself instead
# of the handguard", and a wire stock folded along the right ran into the corner
# of the view; a stock collapsed behind the end cap was tried, and its butt
# plate filled the sights.)
#
# It handles like a closed-bolt SMG: a round rides in the chamber, so the
# magazine reads 36+1. The first round after a pause goes nearly where you
# point; a held burst opens up with heat and climbs. The aim is read before the
# kick. With rounds left the support hand strips the magazine, brings a fresh
# one up the well and slaps it home; run dry, the bolt locks back with a dead
# click, the empty drops free as the hand goes for a fresh one, and after it is
# home the hand racks the charging handle before going back to the handguard. Brass spills
# out of the port to the right and rattles off the floor, and a burst ends in a
# curl of smoke from the muzzle.
#
# POINT BLANK (its first upgrade) makes you lighter on your feet with it in your
# hands, and every round that lands inside eight metres jolts the man it hits
# off his aim: the gun you run at people with. AKIMBO (the second) puts another
# one in your left hand: the right-hand rig, hand and all, copied and mirrored
# across your view. The two fire in turn, twice as fast between them, from two
# magazines; there is no hand free to aim with or to change a magazine, so both
# guns come down out of sight to be reloaded.

const FIRE_RATE := 0.068       # ~880 rpm
const DAMAGE := 28.6           # four rounds put down a rifleman: the quickest kill in the kit
const RANGE := 200.0
const SPREAD := 0.055           # wide: the price of the damage
const ADS_SPREAD := 0.020          # (0.024 until 2026-11-29, asked for: a little tighter aimed)
const FIRST_SHOT := 0.45       # the first round after a pause goes this fraction of the cone
const MAG_SIZE := 36           # in the magazine; one more rides in the chamber
const PICKUP_AMMO := 18            # half a magazine: full-auto
const RESERVE_START := 180
const RESERVE_CAP := 750         # the most carried past the magazine (2026-12-09)
const RELOAD_TACTICAL := 1.4   # round chambered: swap the magazine, keep the +1
const RELOAD_EMPTY := 1.8      # bolt locked back: swap it, then rack the charging handle
const AUTO_RELOAD := 0.3       # run dry with the trigger held and it reloads itself after this
const BUFFER := 0.1            # a click this close to the end of the cooldown is held, not dropped
const DRAW_TIME := 0.3
const DRAW_READY := 0.2        # it can fire once the draw is this far along: the quickest in the kit
const BOLT_TRAVEL := 0.032
const RACK_TRAVEL := 0.045
const TRACER_COUNT := 12
const TRACER_LIFE := 0.035
const CASINGS := 24
const MUZZLE := Vector3(0.0, 0.035, -0.548)
const PORT := Vector3(0.034, 0.038, -0.115)    # where the spent case leaves the port
const WRIST := Vector3(0.0, -0.06, 0.03)       # the kick pivots here, in the firing hand
const ADS_HIP_POS := Vector3(0.25, -0.21, -0.42)
const ADS_AIM_POS := Vector3(0.0, -0.10, -0.30)   # front post tip in the rear notch, on axis
const ADS_FOV := 62.0
const ADS_SPEED := 19.0
const MELEE_RANGE := 3.9    # (50% up from 2.6, 2026-11-03)
const MELEE_DAMAGE := 70.0
const MELEE_SCRAP := 15   # rounds refunded per melee kill (SCRAP HARVEST)
const RK_STIFF := 260.0
const RK_DAMP := 22.0
const POINT_BLANK := 8.0       # POINT BLANK: a hit this close jolts a man off his aim
const DUAL_KICK := 0.55        # AKIMBO: each round's kick on the view, so twice the rounds climb ~1.1x
# The reloads as fractions of their length: the hand takes the magazine, draws
# it out, is down out of sight with the swap made, brings the new one under the
# well, seats it, and comes back to the handguard. From empty the magazine is let
# go at "grab" and falls free while the hand goes straight down for a fresh one
# ("pull" is unused), and after seating it goes to the charging handle, racks
# it, lets it go, and comes back.
const RT := {"grab": 0.13, "pull": 0.27, "swap": 0.33, "up": 0.48, "seat": 0.55, "back": 0.78}
const RE := {"grab": 0.07, "pull": 0.07, "swap": 0.25, "up": 0.37, "seat": 0.44,
	"hand": 0.54, "rack": 0.6, "let": 0.64, "back": 0.84}

var _dual := false             # AKIMBO: a second gun in the left hand
var _side := 0                 # AKIMBO: which gun fires next (0 right, 1 left)

var _charger: Node3D            # the charging handle, racked after an empty magazine
var _bolt: Node3D               # the bolt in the port: runs on every shot, locks back on empty
var _released := false         # the bolt has gone home on this empty reload
# AKIMBO's left gun: the right one's rig, copied and mirrored (see _build_left)
var _lrig: Node3D
var _lwrist: Node3D
var _left_arm: Node3D
var _lgun: Node3D
var _lbolt: Node3D
var _ltrigger: Node3D
var _lmagazine: Node3D
var _lflash_root: Node3D
var _lflash_star: MeshInstance3D
var _ltongues: Array[MeshInstance3D] = []
var _lflash_light: OmniLight3D
var _lsmoke: GPUParticles3D
var _lflash_t := 0.0
var _lcycle_t := 1.0
var _lp := 0.0                 # its own recoil spring, kicked by its own shots
var _lpv := 0.0
var _lb := 0.0
var _lbv := 0.0
var _lr := 0.0
var _lrv := 0.0
var _ly := 0.0
var _lyv := 0.0

const DRAW_SFX := Vector3(-7.0, 0.95, 1.05)   # the draw's sound: dB, pitch from, to
const IMPACT_SIZE := 0.85
const TORUS := Vector2i(28, 10)   # its rings: round, and across
const BRASS := {"db": -9.0, "pitch": Vector2(0.88, 1.18), "chance": 0.6}   # a burst lays a carpet of them

func _init() -> void:
	super()
	_mag = Main.mag_cap(MAG_SIZE) + 1       # rounds in the gun, the chambered one included
	_reserve = RESERVE_START
	_reload_time = RELOAD_TACTICAL

func _prepare() -> void:
	_dual = Main._upgrades.get("wu_smg_dual", false)
	_fire_rate = FIRE_RATE * Main.fire_rate_mult() * (0.5 if _dual else 1.0)
	_mag = _full()

func _built() -> void:
	if _dual:
		_build_left()

func _holster() -> void:
	_reloading = false
	_released = false
	_dry_t = -1.0
	_lflash_t = 0.0
	if _lflash_star != null:
		_show_flash(_lflash_star, _ltongues, _lflash_light, false)
	if _player != null and _player.has_method("set_weapon_speed"):
		_player.set_weapon_speed(1.0)   # drop the SMG's footwork when holstered

func _drawn() -> void:
	if _player != null and _player.has_method("set_weapon_speed"):
		# light on your feet while it is in your hands, lighter still with POINT BLANK
		_player.set_weapon_speed(1.18 if Main._upgrades.get("wu_smg_momentum", false) else 1.06)

# The SMG's surfaces, shared by every SMG this session.
static var _tex: Dictionary = {}
func _textures() -> Dictionary:
	if _tex.is_empty():
		_tex = {
			"steel": Tex.gunmetal(941), "grip": Tex.stipple(942, 1.0), "poly": Tex.stipple(943, 0.2),
			"flash": Tex.flash(), "tongue": Tex.tongue(), "puff": Tex.puff(),
		}
	return _tex

# ------------------------------------------------------------------ model ----

func _build_viewmodel() -> void:
	_rig = Node3D.new()
	add_child(_rig)
	_wrist = Node3D.new()
	_wrist.position = WRIST
	_rig.add_child(_wrist)
	_gun = Node3D.new()
	_gun.position = -WRIST          # so gun-space coordinates are unchanged at rest
	_wrist.add_child(_gun)
	var poly := _tmat("poly", Color(0.10, 0.10, 0.11), 30.0, 0.66, 0.05, 0.8)
	var grip := _tmat("grip", Color(0.11, 0.105, 0.10), 34.0, 0.9, 0.0, 1.4)
	var steel := _tmat("steel", Color(0.19, 0.195, 0.21), 22.0, 0.38, 0.85, 0.7)
	var ctrl := _tmat("steel", Color(0.42, 0.43, 0.45), 30.0, 0.36, 0.9, 0.5)
	var barrelm := _tmat("steel", Color(0.48, 0.49, 0.51), 30.0, 0.32, 0.9, 0.4)
	var brass := _tmat("steel", Color(0.9, 0.68, 0.32), 30.0, 0.3, 0.95, 0.4)
	var black := _plain(Color(0.03, 0.03, 0.035), 0.85)
	var bore := _plain(Color(0.008, 0.008, 0.008), 1.0)
	var fiber := _glow(Color(0.3, 1.0, 0.5), 1.8)

	# ===== receiver: a polymer lower under a chamfered steel upper =====
	_gpart(poly, Vector3(0.06, 0.058, 0.34), Vector3(0.0, 0.008, -0.14))
	_gpart(poly, Vector3(0.02, 0.02, 0.345), Vector3(0.027, -0.018, -0.14), Vector3(0, 0, 45))    # lower chamfers
	_gpart(poly, Vector3(0.02, 0.02, 0.345), Vector3(-0.027, -0.018, -0.14), Vector3(0, 0, -45))
	_gpart(steel, Vector3(0.062, 0.024, 0.34), Vector3(0.0, 0.049, -0.14))
	_gpart(steel, Vector3(0.018, 0.018, 0.34), Vector3(0.026, 0.057, -0.14), Vector3(0, 0, 45))   # top chamfers
	_gpart(steel, Vector3(0.018, 0.018, 0.34), Vector3(-0.026, 0.057, -0.14), Vector3(0, 0, -45))
	for side in [0.031, -0.031]:
		_gpart(steel, Vector3(0.003, 0.004, 0.2), Vector3(side, 0.046, -0.19))     # stamped stiffening ribs
		_gpart(poly, Vector3(0.003, 0.004, 0.18), Vector3(side, -0.004, -0.2))
		_gpart(black, Vector3(0.002, 0.03, 0.002), Vector3(side, 0.022, -0.31))    # the lower's parting line
	_gpart(steel, Vector3(0.056, 0.05, 0.012), Vector3(0.0, 0.03, 0.028))         # rear end cap
	_finish.relief(_gun, steel, "smg", [
		[Basis.IDENTITY, Vector3(-19, 16, 34), 4.0],
		[Basis.IDENTITY, Vector3(19, 16, 34), 4.0],
		[ViewFinish.SIDE, Vector3(-30, 16, -85), 4.5],
	])
	# a rail along the top, with its cross-slots
	_gpart(black, Vector3(0.03, 0.008, 0.25), Vector3(0.0, 0.064, -0.105))
	for k in 8:
		_gpart(steel, Vector3(0.034, 0.005, 0.01), Vector3(0.0, 0.069, 0.005 - float(k) * 0.03))
	# the ejection port, open to the right, a dark slot over the bolt's travel
	_gpart(bore, Vector3(0.003, 0.022, 0.1), Vector3(0.0305, 0.036, -0.09))
	_bolt = Node3D.new()
	_gun.add_child(_bolt)
	_part_on(_bolt, steel, Vector3(0.004, 0.018, 0.05), Vector3(0.0318, 0.036, -0.115))       # bolt carrier
	_part_on(_bolt, black, Vector3(0.002, 0.004, 0.04), Vector3(0.0338, 0.036, -0.112))       # its cut
	_part_on(_bolt, ctrl, Vector3(0.004, 0.006, 0.012), Vector3(0.0336, 0.041, -0.135))        # extractor claw
	# the charging handle forward on the left, in its slot
	_gpart(black, Vector3(0.004, 0.006, 0.08), Vector3(-0.0305, 0.045, -0.09))
	_charger = Node3D.new()
	_gun.add_child(_charger)
	_part_on(_charger, ctrl, Vector3(0.03, 0.012, 0.012), Vector3(-0.045, 0.045, -0.115))
	_cyl_on(_charger, ctrl, 0.008, 0.01, Vector3(-0.062, 0.045, -0.115), Vector3(0, 0, 90))      # its knob
	# fire selector and bolt catch on the left, the mag release on the right
	_gpart(ctrl, Vector3(0.006, 0.02, 0.028), Vector3(-0.033, 0.0, -0.005))
	_gcyl(ctrl, 0.006, 0.004, Vector3(-0.034, 0.0, 0.006), Vector3(0, 0, 90))
	_gpart(ctrl, Vector3(0.006, 0.012, 0.02), Vector3(-0.033, -0.014, -0.03))
	_gpart(ctrl, Vector3(0.014, 0.012, 0.012), Vector3(0.033, -0.004, 0.02))
	_gpart(poly, Vector3(0.044, 0.012, 0.074), Vector3(0.0, -0.016, -0.152))         # the mag well's lip

	# ===== the handguard, the barrel out of it, the compensator =====
	# A polymer forend off the receiver's front, squared with chamfered corners
	# (the outline the support hand closes on: HG_H), a low rail on top, slots
	# down its flanks and a hand stop at its front.
	_gcyl(barrelm, 0.014, 0.24, Vector3(0.0, 0.035, -0.42), Vector3(90, 0, 0))
	var hl := HG_BACK - HG_FRONT
	var hz := (HG_BACK + HG_FRONT) * 0.5
	var hc := SHROUD_O.y
	var hg := _tmat("poly", Color(0.17, 0.165, 0.15), 30.0, 0.7, 0.05, 0.8)
	_gpart(hg, Vector3(HG_H.y * 2.0, HG_H.x * 2.0 - 0.016, hl), Vector3(0.0, hc, hz))
	_gpart(hg, Vector3(HG_H.y * 2.0 - 0.016, HG_H.x * 2.0, hl), Vector3(0.0, hc, hz))
	for sx in [1.0, -1.0]:
		for sy in [1.0, -1.0]:
			_gpart(hg, Vector3(0.0124, 0.0124, hl), Vector3(sx * (HG_H.y - 0.008), hc + sy * (HG_H.x - 0.008), hz), Vector3(0, 0, 45))
		for k in 3:
			_gpart(black, Vector3(0.002, 0.009, 0.026), Vector3(sx * (HG_H.y + 0.0004), hc, HG_BACK - 0.03 - float(k) * 0.04))   # the slots
		_gpart(hg, Vector3(0.002, 0.004, hl), Vector3(sx * (HG_H.y + 0.0004), hc + 0.02, hz))                      # a ridge along each flank
	_gpart(black, Vector3(0.018, 0.005, hl - 0.01), Vector3(0.0, hc + HG_H.x + 0.0025, hz))
	for k in 5:
		_gpart(steel, Vector3(0.02, 0.003, 0.008), Vector3(0.0, hc + HG_H.x + 0.005, HG_BACK - 0.015 - float(k) * 0.028))
	_gpart(hg, Vector3(0.04, 0.022, 0.012), Vector3(0.0, hc - HG_H.x - 0.006, HG_FRONT + 0.008), Vector3(-12, 0, 0))   # the hand stop
	_gpart(black, Vector3(0.05, 0.05, 0.004), Vector3(0.0, hc, HG_FRONT + 0.001))                                    # its front face, dark round the bore
	_gcyl(steel, 0.018, 0.008, Vector3(0.0, 0.035, HG_FRONT - 0.004), Vector3(90, 0, 0), 20)                        # the barrel nut
	_gcyl(steel, 0.019, 0.024, Vector3(0.0, 0.035, -0.49), Vector3(90, 0, 0), 20)                                  # the sight block's clamp
	for side in [0.019, -0.019]:
		_gcyl(ctrl, 0.0035, 0.006, Vector3(side, 0.022, -0.49), Vector3(0, 0, 90), 8)                               # its screws
	_gcyl(ctrl, 0.017, 0.04, Vector3(0.0, 0.035, -0.52), Vector3(90, 0, 0), 20)
	for k in 3:
		_gpart(bore, Vector3(0.012, 0.004, 0.006), Vector3(0.0, 0.051, -0.508 - float(k) * 0.011))   # comp slots
	_gcyl(bore, 0.0095, 0.012, Vector3(0.0, 0.035, -0.536), Vector3(90, 0, 0))

	# ===== sights: a hooded post with a fibre dot, a notch between ears =====
	_gpart(steel, Vector3(0.012, 0.03, 0.022), Vector3(0.0, 0.062, -0.49))           # front sight tower, off its clamp
	_gpart(steel, Vector3(0.006, 0.026, 0.008), Vector3(0.0, 0.087, -0.49))          # the post, its tip at 0.100
	_gpart(fiber, Vector3(0.005, 0.006, 0.005), Vector3(0.0, 0.099, -0.487))
	_torus_on(_gun, steel, 0.013, 0.017, Vector3(0.0, 0.091, -0.49), Vector3(90, 0, 0))   # the hood
	_gpart(steel, Vector3(0.04, 0.008, 0.016), Vector3(0.0, 0.072, 0.0))              # rear sight base
	for side in [0.014, -0.014]:
		_gpart(steel, Vector3(0.008, 0.026, 0.012), Vector3(side, 0.089, 0.0))       # the notch's sides
	for side in [0.025, -0.025]:
		_gpart(steel, Vector3(0.005, 0.03, 0.018), Vector3(side, 0.086, 0.0))        # protective ears

	# ===== trigger and guard =====
	_gpart(poly, Vector3(0.024, 0.006, 0.066), Vector3(0.0, -0.038, -0.056))
	_gpart(poly, Vector3(0.024, 0.02, 0.006), Vector3(0.0, -0.028, -0.088))
	_gcyl(poly, 0.006, 0.024, Vector3(0.0, -0.036, -0.087), Vector3(0, 0, 90))
	_trigger = Node3D.new()
	_trigger.position = Vector3(0.0, -0.014, -0.046)
	_gun.add_child(_trigger)
	_part_on(_trigger, ctrl, Vector3(0.007, 0.02, 0.007), Vector3(0.0, -0.01, 0.0))
	_part_on(_trigger, ctrl, Vector3(0.007, 0.007, 0.011), Vector3(0.0, -0.018, -0.004), Vector3(-24, 0, 0))

	# ===== the grip: one raked handle on its own pivot, stippled, with swells =====
	_grip_piv = Node3D.new()
	_grip_piv.position = Vector3(0.0, -0.007, 0.0158)
	_grip_piv.rotation.x = deg_to_rad(-15.0)
	_gun.add_child(_grip_piv)
	_part_on(_grip_piv, poly, Vector3(0.045, 0.11, 0.05), Vector3(0.0, -0.055, 0.0))
	for side in [0.0235, -0.0235]:
		_part_on(_grip_piv, grip, Vector3(0.003, 0.085, 0.04), Vector3(side, -0.06, 0.0))     # stippled panels
	_part_on(_grip_piv, grip, Vector3(0.04, 0.09, 0.003), Vector3(0.0, -0.058, 0.0255))       # stippled backstrap
	for fy in [-0.048, -0.074]:
		_cyl_on(_grip_piv, poly, 0.006, 0.043, Vector3(0.0, fy, -0.025), Vector3(0, 0, 90), 10)   # finger swells
	_part_on(_grip_piv, poly, Vector3(0.05, 0.008, 0.056), Vector3(0.0, -0.113, 0.002))      # grip cap

	# ===== the magazine: its own node so the support hand can swap it =====
	_magazine = Node3D.new()
	_gun.add_child(_magazine)
	_part_on(_magazine, poly, Vector3(0.038, 0.13, 0.07), Vector3(0.0, -0.075, -0.155), Vector3(6, 0, 0))
	_part_on(_magazine, poly, Vector3(0.038, 0.11, 0.068), Vector3(0.0, -0.175, -0.175), Vector3(18, 0, 0))
	for k in 3:
		_part_on(_magazine, black, Vector3(0.041, 0.004, 0.05), Vector3(0.0, -0.12 - float(k) * 0.035, -0.165 - float(k) * 0.011), Vector3(14, 0, 0))
	_part_on(_magazine, ctrl, Vector3(0.04, 0.02, 0.072), Vector3(0.0, -0.23, -0.19), Vector3(18, 0, 0))
	_part_on(_magazine, brass, Vector3(0.012, 0.008, 0.028), Vector3(0.0, -0.007, -0.152))     # the top round

	# ===== the end cap's buffer knob and sling plate (no stock) =====
	_gcyl(steel, 0.012, 0.012, Vector3(0.0, 0.03, 0.04), Vector3(90, 0, 0), 16)
	_gcyl(black, 0.007, 0.002, Vector3(0.0, 0.03, 0.047), Vector3(90, 0, 0), 12)
	_gpart(ctrl, Vector3(0.004, 0.03, 0.022), Vector3(-0.0295, 0.02, 0.022))
	# cross pins through the lower, a brass deflector behind the port, sling loops
	for pz in [-0.03, -0.265]:
		_gcyl(ctrl, 0.0035, 0.063, Vector3(0.0, -0.006, pz), Vector3(0, 0, 90), 10)
	_gpart(steel, Vector3(0.008, 0.016, 0.012), Vector3(0.033, 0.042, -0.03))
	_torus_on(_gun, ctrl, 0.006, 0.009, Vector3(-0.031, 0.015, -0.29), Vector3(0, 0, 90))
	_torus_on(_gun, ctrl, 0.006, 0.009, Vector3(-0.033, 0.012, 0.03), Vector3(0, 0, 90))
	_build_hands()

# ------------------------------------------------------------------ hands ----
# The shared gloved hands (hands.gd): the firing hand round the grip with its
# finger on the trigger and its thumb on the selector, the support hand palm-up
# under the shroud. The support hand leaves for the reload.

# The grip's outline in grip space (x, z)...
const GRIP_C := Vector2(0.0, 0.0)
const GRIP_H := Vector2(0.0235, 0.026)
const GRIP_K := 0.007
# ...and the handguard's, in a pivot whose X is down, Y back along it, Z left:
# where the hand closes on it (behind the hand stop), its half-size (deep,
# across) and corner; the handguard runs from HG_BACK to HG_FRONT.
const SHROUD_O := Vector3(0.0, 0.03, -0.385)
const HG_H := Vector2(0.03, 0.029)
const HG_K := 0.011
const HG_BACK := -0.305
const HG_FRONT := -0.455
const SUP_FORE := Vector3(-0.45, -0.5, 0.72)       # the support forearm at rest
# where the support hand goes to work: closed on the magazine (its grip running
# down the mag, out of the well), and on the charging handle
const MAG_CUP := Vector3(0.0, -0.14, -0.168)
const MAG_AXIS := Vector3(0.0, -0.97, -0.24)
const MAG_FORE := Vector3(-0.5, -0.65, 0.55)
const CHARGE_CUP := Vector3(-0.074, 0.046, -0.112)
const CHARGE_FORE := Vector3(-0.6, -0.7, 0.3)

func _build_hands() -> void:
	var h := Hands.new("smg")
	var to_grip := _grip_piv.transform.affine_inverse()
	# ---- the firing hand ----
	var mcp: Array = []
	var ij := [Vector3(0.036, -0.008, 0.008), to_grip * Vector3(0.034, -0.022, -0.028),
		to_grip * Vector3(0.013, -0.024, -0.058), to_grip * Vector3(-0.01, -0.025, -0.061)]
	h.digit(_grip_piv, ij, 0.0125, to_grip.basis * Vector3(1.0, 0.2, 0.0))   # its last pad on the trigger
	mcp.append(ij[0])
	for f in [[-0.034, 0.0138, -0.004, [0.062, 0.04, 0.032]],
			[-0.061, 0.0133, 0.004, [0.059, 0.038, 0.03]],
			[-0.086, 0.0117, 0.012, [0.049, 0.032, 0.026]]]:
		mcp.append(h.wrap_finger(_grip_piv, f[0], f[1], f[2], f[3], 1.0, GRIP_C, GRIP_H, GRIP_K))
	var wrist := h.hand_body(_grip_piv, mcp, Vector3.RIGHT, Vector3.BACK, Vector3(-0.15, 0.0, 0.0), Vector3(0.14, -0.9, 0.42), true)
	_main_arm = h.forearm
	h.loft(_grip_piv, h.m["fabric"], [Vector3(0.012, 0.0, 0.029), Vector3(0.012, -0.03, 0.039),
		Vector3(0.02, -0.06, 0.051), wrist + Vector3(-0.006, 0.012, -0.004)],
		[Vector2(0.026, 0.01), Vector2(0.03, 0.013), Vector2(0.03, 0.015), Vector2(0.028, 0.018)], Vector3.BACK)
	h.thumb(_grip_piv, [Vector3(-0.004, -0.03, 0.037), Vector3(-0.022, -0.012, 0.022),
		to_grip * Vector3(-0.036, -0.006, 0.0), to_grip * Vector3(-0.04, -0.002, -0.038),
		to_grip * Vector3(-0.041, 0.0, -0.062)], 0.0136, to_grip.basis * Vector3(-0.8, 0.6, 0.0))
	# ---- the support hand, under the handguard ----
	_support = Node3D.new()
	_gun.add_child(_support)
	var sp := Node3D.new()
	sp.transform = Transform3D(Basis(Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)), SHROUD_O)
	_support.add_child(sp)
	var smcp: Array = []
	for f in [[-0.038, 0.0128, -0.026, [0.056, 0.036, 0.028]],
			[-0.013, 0.0134, -0.028, [0.058, 0.038, 0.029]],
			[0.012, 0.0128, -0.026, [0.056, 0.036, 0.028]],
			[0.035, 0.0112, -0.02, [0.048, 0.031, 0.024]]]:
		var finger := h.jointed_finger(sp, f[0], f[1], f[2], f[3], 1.0, Vector2.ZERO, HG_H, HG_K)
		_fingers.append(finger)
		smcp.append(finger["knuckle"])
	_ap0 = sp.transform
	_fore_ap = (_ap0.basis.inverse() * SUP_FORE).normalized()
	_wrist_ap = h.hand_body(sp, smcp, Vector3.RIGHT, Vector3.BACK, Vector3(0.3, 0.6, 0.0), _fore_ap, true)
	_forearm = h.forearm
	h.thumb(sp, [Vector3(0.037, 0.02, 0.024), Vector3(0.027, 0.0, 0.041), Vector3(0.01, -0.02, 0.046),
		Vector3(-0.004, -0.048, 0.046), Vector3(-0.012, -0.066, 0.043)], 0.0136, Vector3(-0.5, 0.0, 0.85))

# AKIMBO: the left gun is the right one, hand and all, mirrored across your view
# (a mirrored right hand is a left hand), and built by copying the finished
# right-hand rig, so the two can never drift apart. The mirror is fixed; the
# copy's own pose is driven each frame alongside the original's.
func _build_left() -> void:
	var mirror := Node3D.new()
	mirror.transform = Transform3D(Basis(Vector3(-1.0, 0.0, 0.0), Vector3.UP, Vector3.BACK), Vector3(-2.0 * ADS_HIP_POS.x, 0.0, 0.0))
	add_child(mirror)
	_lrig = _rig.duplicate() as Node3D
	mirror.add_child(_lrig)
	_lwrist = _twin(_wrist)
	_left_arm = _twin(_main_arm)
	_lgun = _twin(_gun)
	_lbolt = _twin(_bolt)
	_ltrigger = _twin(_trigger)
	_lmagazine = _twin(_magazine)
	_lflash_root = _twin(_flash_root)
	_lflash_star = _twin(_flash_star) as MeshInstance3D
	for tq in _tongues:
		_ltongues.append(_twin(tq) as MeshInstance3D)
	_lflash_light = _twin(_flash_light) as OmniLight3D
	_lsmoke = _twin(_smoke) as GPUParticles3D
	# both hands are on grips: nothing is left to cup a shroud
	_support.visible = false
	(_twin(_support) as Node3D).visible = false
	_show_flash(_lflash_star, _ltongues, _lflash_light, false)

# The left gun's copy of one of the right gun's nodes, found by where it sits
# in the tree (a copy keeps the order of children; it renames them).
func _twin(n: Node) -> Node3D:
	var path: Array[int] = []
	var at := n
	while at != _rig:
		path.push_front(at.get_index())
		at = at.get_parent()
	var t: Node = _lrig
	for i in path:
		t = t.get_child(i)
	return t as Node3D

# A full load: the magazine and, unless it ran dry, the round in the chamber;
# twice over with AKIMBO.
func _full(empty := false) -> int:
	return (Main.mag_cap(MAG_SIZE) + (0 if empty else 1)) * (2 if _dual else 1)

# The support hand closed on something other than the shroud: its palm (where
# the shroud sits) at `at`, the hand turned so its grip runs along `axis`, and
# rolled about that so the forearm hangs as near `fore` as it can.
func _grip_at(at: Vector3, axis: Vector3, fore: Vector3) -> Transform3D:
	var ax := axis.normalized()
	var r1 := Basis.IDENTITY
	if ax.dot(Vector3.BACK) < 0.999:
		r1 = Basis(Quaternion(Vector3.BACK, ax))
	var f0 := r1 * SUP_FORE
	var fa := (f0 - ax * f0.dot(ax)).normalized()
	var fb := (fore - ax * fore.dot(ax)).normalized()
	var b := Basis(ax, fa.signed_angle_to(fb, ax)) * r1
	return Transform3D(b, at - b * SHROUD_O)

# ------------------------------------------------------------------ effects --

func _build_fx() -> void:
	var t := _textures()
	_make_flash(_gun, MUZZLE, Color(1.0, 0.9, 0.7, 0.9), 0.21, [
		[Vector3(0.0, 90.0, 0.0), Vector3(0.0, 0.0, -0.09), Vector2(0.2, 0.05)],
		[Vector3(90.0, 90.0, 0.0), Vector3(0.0, 0.0, -0.09), Vector2(0.2, 0.05)],
	], Color(1.0, 0.78, 0.45), 6.0)
	_smoke = _smoke_emitter(t["puff"], {}, {spread = 25.0, scale_max = 0.08})
	_flash_root.add_child(_smoke)
	_set_flash(false)
	# tracers: faint streaks, not lasers
	var tmat := _glow(Color(1.0, 0.82, 0.5), 2.2)
	_make_tracers(TRACER_COUNT, Vector3(0.012, 0.012, 1.0), tmat)
	# spent 9 mm cases, pooled
	var brass := Build.mat({albedo_color = Color(0.86, 0.66, 0.30), metallic = 0.9, roughness = 0.32})
	var cm := CylinderMesh.new()
	Build.props(cm, {
		top_radius = 0.0048, bottom_radius = 0.0048, height = 0.0195, radial_segments = 8, rings = 1,
		material = brass,
	})
	_make_cases(CASINGS, cm)

func _set_flash(on: bool) -> void:
	_show_flash(_flash_star, _tongues, _flash_light, on)

func _show_flash(star: MeshInstance3D, tongues: Array[MeshInstance3D], light: OmniLight3D, on: bool) -> void:
	star.visible = on
	for tq in tongues:
		tq.visible = on
	if not on:
		light.light_energy = 0.0

func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	add_child(_hud_layer)
	_ammo_label = Hud.ammo(_hud_layer, "SMG ×2" if _dual else "SMG", _full())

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
	_lcycle_t += delta
	if _since_shot > 0.2:
		_burst = 0
	if not _smoked and _since_shot > 0.12:
		_smoked = true
		_smoke.restart()                  # the burst's breath hangs at the muzzle
		if _dual:
			_lsmoke.restart()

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
			Sfx.play_2d(self, "dry_fire", -4.0, randf_range(1.02, 1.08))
			_start_reload()
	if not held and _cooldown < 0.0:
		_cooldown = 0.0                   # let go: no owed time carries into the next burst

	# ---- aim ----
	# (AKIMBO: a gun in each hand, and no way to sight down either)
	var want_aim := Input.is_action_pressed("aim") and not _reloading and _draw_t >= DRAW_READY and not _dual
	_aim_toward(want_aim, delta)

	_animate(delta, held)
	_update_flash(delta)

func _update_flash(delta: float) -> void:
	_flash_t = _flash_tick(delta, _flash_t, _flash_star, _tongues, _flash_light)
	if _dual:
		_lflash_t = _flash_tick(delta, _lflash_t, _lflash_star, _ltongues, _lflash_light)
	_fade_tracers(delta)

# One gun's muzzle flash, dying away: returns what is left of it.
func _flash_tick(delta: float, t: float, star: MeshInstance3D, tongues: Array[MeshInstance3D], light: OmniLight3D) -> float:
	if t <= 0.0:
		return t
	t -= delta
	var f := clampf(t / 0.035, 0.0, 1.0)
	star.scale = Vector3.ONE * randf_range(0.75, 1.25) * (0.6 + 0.6 * f)
	star.rotation.z = randf() * TAU
	for tq in tongues:
		tq.scale = Vector3(randf_range(0.7, 1.25) * (0.6 + 0.5 * f), randf_range(0.8, 1.2), 1.0)
	_tongue_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.3 + 0.7 * f)
	light.light_energy = 5.0 * f
	if t <= 0.0:
		_show_flash(star, tongues, light, false)
	return t

# How the gun moves with you (the base's _carry reads it): the recoil pivot,
# the landing dip [pitch, push], the lag behind your aim [gain, limit, follow]
# and how much of it is left aimed, the stride bob [x, y, roll] and how much
# aimed, the stride's rate [base, per m/s], breathing [rate; height, pitch],
# the sprint carry [in, out; pose] and the pose it is drawn up from.
const FEEL := {
	"gesture": Vector4(0.22, 0.77, 0.17, 0.64),
	"wrist": WRIST, "land": Vector2(2.6, 0.25), "sway": Vector3(0.012, 0.1, 8.0), "sway_aim": 0.35,
	"bob": Vector3(0.008, 0.010, 0.02), "bob_aim": 0.25, "stride": Vector2(3.0, 0.75),
	"breath_rate": 0.0016, "breath": Vector2(0.0018, 0.004), "sprint_rate": Vector2(8.0, 16.0),
	"sprint_pos": Vector3(-0.04, -0.05, 0.03), "sprint_rot": Vector3(-0.5, 0.42, 0.32),
	"draw_pos": Vector3(0.0, -0.24, 0.05), "draw_rot": Vector3(-0.85, 0.0, 0.45),
}

func _animate(delta: float, held: bool) -> void:
	# the gun moving with you (base: _carry): [sway, bob and breath, the carry and the draw]
	var c := _carry(delta)
	if _dual:
		var s := _spring(_lp, _lpv, delta); _lp = s.x; _lpv = s.y
		s = _spring(_lb, _lbv, delta); _lb = s.x; _lbv = s.y
		s = _spring(_lr, _lrv, delta); _lr = s.x; _lrv = s.y
		s = _spring(_ly, _lyv, delta); _ly = s.x; _lyv = s.y
		_lwrist.rotation = Vector3(_lp, _ly, _lr)
		_lwrist.position = WRIST + Vector3(0.0, 0.0, _lb)
		if _just_landed:
			_lpv -= 2.6
			_lbv += 0.25

	# ---- the reload: the cant, the support hand, the magazine, the handle ----
	var tilt := 0.0
	var rack_cant := 0.0
	var hand := Transform3D.IDENTITY
	var mag := Transform3D.IDENTITY
	var charge := 0.0
	var dip := 0.0
	if _reloading and _dual:
		# AKIMBO: no hand is free, so both guns come down out of sight, tipped
		# muzzle-up so the empties drop clear, and come back up loaded
		var u := clampf(_reload_t / _reload_time, 0.0, 1.0)
		dip = smoothstep(0.0, 0.28, u) * (1.0 - smoothstep(0.7, 1.0, u))
		var out := smoothstep(0.08, 0.3, u) * (1.0 - smoothstep(0.42, 0.62, u))
		mag = Transform3D(Basis.IDENTITY, Vector3(0.0, -0.4, 0.05) * out)
	elif _reloading:
		var r := _reload_pose()
		tilt = r[0]
		rack_cant = r[1]
		hand = r[2]
		mag = r[3]
		charge = r[4]
	_support.transform = hand
	_magazine.transform = mag
	_charger.position.z = charge
	if _dual:
		_lmagazine.transform = mag

	# how the hands move with you (sway, bob, breathing): the same way for both
	# guns, so the mirrored left one is given it mirrored back...
	var sp: Vector3 = c[0]
	var sr: Vector3 = c[1]
	# ...and what the arm does (the carry, the draw, the reload), which each
	# hand does on its own side
	var bp: Vector3 = c[2]
	var br: Vector3 = c[3]
	bp += Vector3(-0.09, 0.05, 0.05) * tilt            # brought in toward the chest
	br += Vector3(0.22, 0.22, -0.48) * tilt            # rolled so the well faces the support hand
	bp += Vector3(0.02, 0.02, 0.0) * rack_cant
	br += Vector3(0.0, -0.12, 0.62) * rack_cant        # turned back over to show the left side for the rack
	bp += Vector3(0.03, -0.34, 0.08) * dip
	br += Vector3(0.9, 0.25, -0.35) * dip
	_rig.position = sp + bp
	_rig.rotation = sr + br
	if _dual:
		_lrig.position = Vector3(-sp.x, sp.y, sp.z) + bp
		_lrig.rotation = Vector3(sr.x, -sr.y, -sr.z) + br
		# The trailing hand catches up before both settle.
		var delay := sin(PI*clampf(_draw_t/_draw_time,0.,1.))
		_lrig.position.y -= delay*delay*0.046
		_lrig.rotation.z -= delay*delay*0.15
		_left_arm.rotation = _main_arm.rotation + Vector3(0.04*delay,0.0,-0.04*sin(_bob_t)*_pace)
	else:
		_reach_between(RE if _reload_empty else RT)
		_aim_forearm(hand,0.62*tilt)

	# ---- the action: the bolt runs, locks back on empty; the trigger breaks ----
	var locked := _mag == 0 and not _released
	_bolt.position.z = _bolt_travel(_cycle_t, locked)
	var trig := held and _mag > 0 and not _reloading or _since_shot < 0.05
	_trigger.rotation.x = lerpf(_trigger.rotation.x, -0.3 if trig else 0.0, 1.0 - exp(-40.0 * delta))
	if _dual:
		_lbolt.position.z = _bolt_travel(_lcycle_t, locked)
		_ltrigger.rotation.x = _trigger.rotation.x

# Where a bolt is, `t` after its gun last fired: thrown back, run home by the
# spring, or held back on an empty magazine.
func _bolt_travel(t: float, locked: bool) -> float:
	var bk := 0.0
	if locked:
		bk = 1.0
	elif t < 0.012:
		bk = t / 0.012
	elif t < 0.05:
		bk = 1.0 - smoothstep(0.012, 0.05, t)
	return bk * BOLT_TRAVEL

# Where the reload is: the gun's cant, the extra turn for the rack, the support
# hand, the magazine riding in it, and the charging handle. The magazine is
# carried rigidly by the hand from the moment it takes hold of it until it is
# seated, so it goes where the hand goes; from empty the old one is let go and
# falls out of the well on its own (_dropped_mag) while the hand fetches the new.
# The hand moves between its holds by where its palm is (_hmix), each leg bowed
# round the gun: blended about the node's origin, a third of a metre behind the
# palm, it swung out wide and passed through the gun.
func _reload_pose() -> Array:
	var u := clampf(_reload_t / _reload_time, 0.0, 1.0)
	var bp: Dictionary = RE if _reload_empty else RT
	var grab: float = bp["grab"]
	var pull: float = bp["pull"]
	var swap: float = bp["swap"]
	var up: float = bp["up"]
	var seat: float = bp["seat"]
	var back: float = bp["back"]
	# (the cant goes as the hand comes home, not after: held to the end, the gun
	# was still turned in to the chest as the hand reached it, and the forearm
	# swung up at the camera)
	var home: float = bp["let"] if _reload_empty else seat
	var tilt := smoothstep(0.0, grab + 0.04, u) * (1.0 - smoothstep(home, back + 0.06, u))
	var g_seat := _grip_at(MAG_CUP, MAG_AXIS, MAG_FORE)
	var g_pull := _grip_at(MAG_CUP + MAG_AXIS * 0.13, MAG_AXIS, MAG_FORE)
	# down out of sight with a magazine: the palm well under the well and to the
	# left, the hand turned off the line of it
	var b_down := Basis(Vector3.FORWARD, -0.6) * g_pull.basis
	var g_down := Transform3D(b_down, MAG_CUP + MAG_AXIS * 0.34 + DOWN_AT - b_down * SHROUD_O)
	var g_under := _grip_at(MAG_CUP + MAG_AXIS * 0.07, MAG_AXIS, MAG_FORE)
	var rest := Transform3D.IDENTITY
	var hand := rest
	var rack_cant := 0.0
	var charge := 0.0
	if _reload_empty and u < swap:
		# the release pressed, the empty let fall: the hand dives down and out
		# to the left for a fresh one, under the handguard and clear of the well
		hand = _hmix(rest, g_down, smoothstep(0.03, swap, u), BOW_DIVE)
	elif u < grab:
		hand = _hmix(rest, g_seat, smoothstep(0.0, grab, u), BOW_UNDER)
	elif u < pull:
		hand = _hmix(g_seat, g_pull, smoothstep(grab, pull, u))
	elif u < swap:
		hand = _hmix(g_pull, g_down, smoothstep(pull, swap, u), BOW_AWAY)
	elif u < up:
		hand = _hmix(g_down, g_under, smoothstep(swap, up, u), BOW_AWAY)
	elif u < seat:
		hand = _hmix(g_under, g_seat, smoothstep(up, seat, u))
	elif not _reload_empty:
		hand = _hmix(g_seat, rest, smoothstep(seat, back, u), BOW_UNDER)
	else:
		var hd: float = bp["hand"]
		var rk: float = bp["rack"]
		var lt: float = bp["let"]
		var g_charge := _grip_at(CHARGE_CUP, Vector3.BACK, CHARGE_FORE)
		var g_racked := Transform3D(g_charge.basis, g_charge.origin + Vector3(0.0, 0.0, RACK_TRAVEL))
		rack_cant = smoothstep(seat, hd, u) * (1.0 - smoothstep(lt, back, u))
		if u < hd:
			hand = _hmix(g_seat, g_charge, smoothstep(seat, hd, u), BOW_LEFT)
		elif u < lt:
			var k := smoothstep(hd, rk, u)
			hand = g_charge.interpolate_with(g_racked, k)
			charge = RACK_TRAVEL * k
		else:
			hand = _hmix(g_racked, rest, smoothstep(lt, back, u), BOW_HOME)
	var mag := Transform3D.IDENTITY
	if _reload_empty and u >= grab and u < swap:
		mag = _dropped_mag((u - grab) * _reload_time)
	elif u >= grab and u < seat:
		mag = hand * g_seat.affine_inverse()
	return [tilt, rack_cant, hand, mag, charge]

# (The gun is rolled over for the reload, so its own down reads as down and to
# the left on the screen and its left as up: the dive goes down and back in its
# space to drop out of sight.)
# How each leg of the hand's way bows (half this at its middle), in the gun's
# space: under the handguard to the well and back, down and out to the left for
# a fresh magazine, round the left flank to the charging handle, and home.
const DOWN_AT := Vector3(0.03, -0.04, 0.12)
const BOW_UNDER := Vector3(-0.05, -0.09, 0.0)
const BOW_DIVE := Vector3(0.02, -0.16, 0.08)
const BOW_AWAY := Vector3(-0.08, -0.04, 0.0)
const BOW_LEFT := Vector3(-0.09, 0.0, 0.0)
const BOW_HOME := Vector3(-0.07, -0.05, 0.0)

# The support hand from hold `a` to hold `b` by `k`: its palm (SHROUD_O, the
# point it closes round) along a curve bowed by `bow`, the hand turning about it.
func _hmix(a: Transform3D, b: Transform3D, k: float, bow := Vector3.ZERO) -> Transform3D:
	var pa := a * SHROUD_O
	var pb := b * SHROUD_O
	var c := (pa + pb) * 0.5 + bow
	var p := pa.lerp(c, k).lerp(c.lerp(pb, k), k)
	var q := a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), k)
	var bs := Basis(q)
	return Transform3D(bs, p - bs * SHROUD_O)

# The empty magazine `t` seconds after it was let go: out of the well along it,
# falling faster, and tipping over once it is clear.
func _dropped_mag(t: float) -> Transform3D:
	var d := 0.5 * 9.8 * t * t
	var tip := clampf((d - 0.08) * 6.0, 0.0, 1.4)
	var r := Basis(Vector3.RIGHT, -tip) * Basis(Vector3.FORWARD, tip * 0.4)
	var c := MAG_CUP
	return Transform3D(r, c - r * c + MAG_AXIS * d + Vector3(0.0, 0.0, 0.12 * t))

# The reload's sounds and kicks, each once, at its moment.
func _reload_events() -> void:
	if _dual:
		_dual_reload_events()
		return
	var u := _reload_t / _reload_time
	var bp: Dictionary = RE if _reload_empty else RT
	if u >= float(bp["grab"]) and not (_reload_sfx & 1):
		_reload_sfx |= 1
		Sfx.play_2d(self, "smg_mag_out", -4.0, randf_range(0.97, 1.03))
	if u >= float(bp["seat"]) - 0.01 and not (_reload_sfx & 2):
		_reload_sfx |= 2
		Sfx.play_2d(self, "smg_mag_in", -2.0, randf_range(0.97, 1.03))
		_rpv += 1.6                          # slapped home: the gun jumps in the hand
		_rbv -= 0.18
	if _reload_empty and u >= float(bp["hand"]) and not (_reload_sfx & 4):
		_reload_sfx |= 4
		Sfx.play_2d(self, "smg_charge", -4.0, randf_range(0.97, 1.03))
	if _reload_empty and u >= float(bp["let"]) and not (_reload_sfx & 8):
		_reload_sfx |= 8
		_released = true
		Sfx.play_2d(self, "smg_bolt", -2.0, randf_range(0.97, 1.03))
		_rpv += 2.0                          # the bolt slamming home rocks it
		_rbv += 0.3

# AKIMBO's reload, heard while both guns are down: two empties out, two fresh
# magazines in, and from empty both bolts let go together.
func _dual_reload_events() -> void:
	var u := _reload_t / _reload_time
	for e: Array in [[0.14, 1, "smg_mag_out", -4.0], [0.22, 2, "smg_mag_out", -6.0],
			[0.5, 4, "smg_mag_in", -2.0], [0.6, 8, "smg_mag_in", -3.0]]:
		if u >= float(e[0]) and not (_reload_sfx & int(e[1])):
			_reload_sfx |= int(e[1])
			Sfx.play_2d(self, str(e[2]), float(e[3]), randf_range(0.95, 1.05))
	if _reload_empty and u >= 0.82 and not (_reload_sfx & 16):
		_reload_sfx |= 16
		_released = true
		Sfx.play_2d(self, "smg_bolt", -2.0, randf_range(0.97, 1.03))
		_rpv += 2.0
		_lpv += 2.0

# ----------------------------------------------------------------- casings --

func _eject_case(side := 0) -> void:
	var i := _case_idx
	_case_idx = (_case_idx + 1) % _cases.size()
	var c := _cases[i]
	var g := _gun if side == 0 else _lgun
	var b := g.global_transform.basis
	# the left gun's frame is a mirror image; the brass leaving it is not
	var rb := b if side == 0 else Basis(-b.x, b.y, b.z)
	c.global_transform = Transform3D(rb * Basis(Vector3.RIGHT, PI * 0.5), g.to_global(PORT))
	var pv := (_player as CharacterBody3D).velocity if _player is CharacterBody3D else Vector3.ZERO
	_case_v[i] = b * Vector3(randf_range(2.2, 3.0), randf_range(1.2, 2.0), randf_range(0.2, 0.8)) + pv * 0.85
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
	_mag = maxi(_mag, _full())
	_dry_t = -1.0
	_update_ammo()

func _fire() -> void:
	_mag -= 1
	# in a held burst the time the last tick overshot the cycle is carried into
	# the next, so it really runs at the rated 880 rpm rather than rounding every
	# cycle up to whole physics ticks; a fresh pull starts a clean cycle
	var owed := clampf(-_cooldown, 0.0, 0.02) if _since_shot < _fire_rate + 0.03 else 0.0
	_cooldown = _fire_rate / Main.rush() - owed     # ADRENALINE, live
	var first := _burst == 0
	_burst += 1
	# AKIMBO: the guns take it in turns, right then left
	var side := _side if _dual else 0
	if _dual:
		_side = 1 - _side
	if side == 0:
		_cycle_t = 0.0
	else:
		_lcycle_t = 0.0
	_since_shot = 0.0
	_smoked = false
	_sprint_k *= 0.2                   # firing snaps the gun up out of the carry
	_update_ammo()
	# the aim is read before anything kicks it: a round cone, tight on the
	# first round of a burst, opening with heat
	var origin := _cam.global_position
	var eye := _cam.global_transform.basis
	var spread := lerpf(SPREAD, ADS_SPREAD, _aim) * (1.0 + _heat() * BLOOM)
	if first:
		spread *= FIRST_SHOT
	var space := get_world_3d().direct_space_state
	var ends: Array[Vector3] = []
	for _s in Main.shots_per_round():      # RAPID ACTION III: sometimes a second goes with it, free
		var a := randf() * TAU
		var r := spread * pow(randf(), 0.75)
		var fwd := (-eye.z + eye.x * cos(a) * r + eye.y * sin(a) * r).normalized()
		var to := origin + fwd * RANGE
		var q := PhysicsRayQueryParameters3D.create(origin, to)
		q.collide_with_areas = false
		if _player != null:
			q.exclude = [_player.get_rid()]
		var hit := Main.shot_ray(space, q)   # (WALLHACKS: through anything to the enemy)
		var endp := to
		if not hit.is_empty():
			endp = hit.position
			var col = hit.collider
			var is_char: bool = col != null and (col.is_in_group("bots") or col.is_in_group("bot_part"))
			if col != null and col.has_method("take_damage"):
				var dmg := DAMAGE * _dmg_mult()
				Main._src = "smg"
				col.take_damage(dmg, hit.position)
				Main._src = ""
			if is_char:
				Sfx.play_3d(self, hit.position, "hit", 0.0, randf_range(0.95, 1.06))
				get_tree().call_group("game", "flash_hitmarker", false)
				# POINT BLANK: from close up, every round jolts him off his aim
				if Main._upgrades.get("wu_smg_momentum", false) and col.has_method("flinch") and _player != null \
						and (_player as Node3D).global_position.distance_to(hit.position) <= POINT_BLANK:
					col.flinch()
			else:
				var sound := _spawn_impact(hit)
				if randf() < 0.5:
					Sfx.play_3d(self, hit.position, sound, -4.0, randf_range(0.95, 1.08))
		ends.append(endp)
	Sfx.play_2d(self, "smg_shot", -1.0, randf_range(0.96, 1.05))
	# now the kick: the view, and the gun on its spring in the hand. A burst
	# shivers and climbs; the yaw wanders one way then the other.
	var kk := DUAL_KICK if _dual else 1.0
	_kick(0.9 * kk, 0.45 * kk, 0.35, 0.09 * kk, 0.008)
	var wander := sin(float(_burst) * 0.6) * 0.35 * (1.0 - 0.4 * _aim)
	if side == 0:
		_rpv += lerpf(1.7, 0.9, _aim)
		_rbv += lerpf(0.55, 0.35, _aim)
		_rrv += randf_range(-0.5, 0.5) * (1.0 - 0.5 * _aim)
		_ryv += wander
		for e in ends:
			_spawn_tracer(_flash_root.global_position, e)
		_flash_t = 0.035
		_set_flash(true)
		_flash_light.light_energy = 5.0
	else:
		_lpv += 1.7
		_lbv += 0.55
		_lrv += randf_range(-0.5, 0.5)
		_lyv += wander
		for e in ends:
			_spawn_tracer(_lflash_root.global_position, e)
		_lflash_t = 0.035
		_show_flash(_lflash_star, _ltongues, _lflash_light, true)
		_lflash_light.light_energy = 5.0
	_eject_case(side)
	if _mag == 0:
		Sfx.play_2d(self, "dry_fire", -8.0, 1.1)      # the bolt catching on the follower: run dry
		if _reserve > 0:
			_dry_t = 0.0

func _start_reload() -> void:
	if _reloading or _mag >= _full() or _reserve <= 0 or _draw_t < DRAW_READY:
		return
	_reloading = true
	_reload_empty = _mag == 0
	_released = false
	_dry_t = -1.0
	_reload_time = (RELOAD_EMPTY if _reload_empty else RELOAD_TACTICAL) * Main.reload_mult()
	_reload_t = 0.0
	_reload_sfx = 0
	_update_ammo()

# The new magazine is full; from empty the rack chambers one out of it.
func _finish_reload() -> void:
	_reloading = false
	var target := _full(_reload_empty)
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
	elif _dual:
		_ammo_label.text = "%d / %d" % [_mag, _reserve]      # both guns' rounds together
	elif _mag > 0:
		_ammo_label.text = "%d+1 / %d" % [_mag - 1, _reserve]
	else:
		_ammo_label.text = "0 / %d" % _reserve

# ---- recoil hooks: the view kick itself lives in the player (one model for
# every gun); each gun reports its shot with its own weight, and reads the
# shared heat back to open its cone under sustained fire ----
const BLOOM := 0.6   # how far the cone opens at full heat (the cone is already wide)

func _kick(pitch: float, yaw: float, permanent: float, heat: float, shake: float) -> void:
	if _player != null and _player.has_method("add_recoil"):
		_player.add_recoil(pitch, yaw, permanent, heat, shake, true)   # steady on the move

