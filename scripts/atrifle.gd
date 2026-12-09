extends "res://scripts/gun.gd"
# Anti-tank rifle (2026-11-17, asked for: "a ww2 style anti tank rifle which is
# individually reloaded after every shot, absolutely devastating when hitting,
# and useless when missing, with very limited ammo replenishment and a low ammo
# cap ... mostly a boss and big guy killer but can also be used to clear out
# clusters of enemies due to its ultra penetration").
#
# A single-shot 14.5 mm bolt gun, two metres of it: a long thin barrel ending in
# a double-baffle brake, a tube receiver with the bolt's handle on the left, a
# wooden pistol grip and a wooden fore-grip, a carry handle at the balance, the
# bipod folded under the barrel, the sights off to the left of the barrel, and a
# sprung butt with a leather pad.
#
# How it plays: one round at a time. The recoil throws the bolt open and the case
# out; the support hand goes to the pouch, lays the next round in the breech and
# drives the bolt home. Each round is DAMAGE (a brute, an elite, anything of the
# garrison dies of one), and it goes through everything in its line: every body
# (BODY_KEEP of it left after each) and any cover, however thick and however
# much of it, with nothing lost (2026-11-17, asked for: "by default it should be
# able to penetrate any/all cover, and people"); only the ground and the hills
# stop it. From the hip it goes anywhere near where you look (SPREAD); aimed,
# exactly there. It carries 1 + RESERVE_MAX rounds, and an ammo pack gives it
# very little.
# Mods (2026-11-17, asked for): HEAVY CORE (HEAVY: every round does that much
# more) and SUNDER (whatever a round hits takes Main.AT_MARK more from
# everything else for Main.AT_MARK_TIME; another round starts the time over).

const DAMAGE := 800.0
const RANGE := 400.0
const SPREAD := 0.045          # from the hip: anywhere near where you look
const ADS_SPREAD := 0.0
const MAG_SIZE := 1
const RESERVE_START := 9       # (and one in the breech: 10)
const RESERVE_MAX := 20       # (9 until 2026-12-09, asked for)
const RESERVE_CAP := RESERVE_MAX
const PICKUP_AMMO := 0.3       # an ammo pack: about a third of a round slung, a sixth in hand (pickup.gd)
const RELOAD_TIME := 1.7
const AUTO_RELOAD := 0.22      # the bolt open, it loads itself after this
const BOLT_KICK := 0.07        # the recoil throws the bolt open this long after the shot
const BUFFER := 0.12
const BODY_KEEP := 0.9         # what is left of the round after each body it goes through
const PASSES := 160            # bodies and walls one round can go through (never the limit in practice)
const MARCH := 0.25            # a hull with no sum to it (a crag): walked through in steps this long...
const MARCH_MAX := 40.0        # ...this far at most
const HEAVY := 1.35            # HEAVY CORE
static var last_passes := 0   # (how many bodies and walls the last round went through: for the probes)
const RAY_MASK := 0xFFFFFFFF ^ (1 << 14)   # everything but the dead (ragdoll.gd LAYER): a corpse falling in the line is not a wall
const MOVE := 0.88             # you move this much slower with it in your hands
const DRAW_TIME := 0.7
const DRAW_READY := 0.55
const TRACER_LIFE := 0.1
const IMPACT_SIZE := 2.6
const CASINGS := 6
const BORE_Y := 0.085
const MUZZLE := Vector3(0.0, BORE_Y, -1.25)
const PORT := Vector3(0.0, 0.125, -0.12)        # where the spent case leaves the breech (its port is on top)
const PIVOT := Vector3(0.0, 0.03, 0.42)         # the kick rocks the gun about the butt
const PORT_C := Vector3(0.0, BORE_Y, -0.05)     # the reload turns the gun about the breech
# Aim-down-sights: the sights stand off the barrel's left (at x -0.055), the
# front post's tip on the line y 0.13, so aimed the barrel is beside your eye.
const ADS_HIP_POS := Vector3(0.27, -0.23, -0.5)
const ADS_AIM_POS := Vector3(0.055, -0.13, -0.17)
const ADS_FOV := 42.0
const ADS_SPEED := 8.0
const MELEE_RANGE := 3.9
const MELEE_DAMAGE := 90.0
const RK_STIFF := 150.0
const RK_DAMP := 14.0
const DRAW_SFX := Vector3(-5.0, 0.7, 0.78)
# The bolt: its handle (on the left, for the support hand) turns up BOLT_TURN,
# then it slides back BOLT_TRAVEL.
const BOLT_TURN := 1.22
const BOLT_TRAVEL := 0.12
const KNOB := Vector3(-0.09, -0.012, 0.06)      # the handle's knob, in the bolt's space (on the bore, at z 0)
# The reload as fractions of its length: the hand drops to the pouch, comes up
# with a round over the breech, lays it in, takes the bolt's handle, drives it
# home, turns it down, and goes back to the fore-grip.
const R_DOWN := 0.14
const R_POUCH := 0.22
const R_UP := 0.4
const R_SEAT := 0.5
const R_FWD0 := 0.62
const R_FWD1 := 0.72
const R_LOCK := 0.78
# EXTENDED MAGS: a round a tier more in the gun (doubling one round is only two).
# With one still in it after a shot, the hand works the bolt to chamber it
# instead of going to the pouch: back to the knob (RK_GRAB), drive it home
# (RK_FWD), turn it down (RK_LOCK), back to the fore-grip, in RACK_TIME.
const RACK_TIME := 0.8
const RK_GRAB := 0.32
const RK_FWD := 0.56
const RK_LOCK := 0.66
# The round as it is laid in: along the top of the receiver, its nose a little
# down into the port; where the fist holds it; where the forearm comes from.
const ROUND_DIR := Vector3(0.0, -0.17, -0.985)
const ROUND_BASE := Vector3(0.0, 0.142, -0.03)
const ROUND_LIFT := Vector3(-0.08, 0.06, 0.03)
const ROUND_FORE := Vector3(-0.8, -0.4, 0.45)
const KNOB_FORE := Vector3(-0.6, -0.6, 0.5)

var _bolt: Node3D               # turns and slides: its handle on the left
var _port_bolt: Node3D          # the bolt's bright flank in the port, closed
var _round: Node3D              # the round in the hand
var _kick_open := false         # fired: the bolt is about to fly open
var _open := false              # the bolt open (the kick threw it), until worked or loaded shut
var _rack_t := -1.0             # working the bolt (-1: not)
var _rack_time := RACK_TIME
var _rack_sfx := 0

func _init() -> void:
	super()
	semi = true              # ADRENALINE is damage on it, not fire rate
	_mag = _cap()
	_reserve = RESERVE_START
	_reload_time = RELOAD_TIME

func _prepare() -> void:
	_fire_rate = 0.25

func _holster() -> void:
	_reloading = false
	_dry_t = -1.0
	_kick_open = false
	_rack_t = -1.0
	if _player != null and _player.has_method("set_weapon_speed"):
		_player.set_weapon_speed(1.0)

func _drawn() -> void:
	if _player != null and _player.has_method("set_weapon_speed"):
		_player.set_weapon_speed(MOVE)
	if (_open and _mag > 0) or (_mag == 0 and _reserve > 0):
		_dry_t = 0.0                  # (the breech open: it is worked, or it loads)

# Rounds the gun holds (EXTENDED MAGS: one more a tier).
func _cap() -> int:
	return MAG_SIZE + Main.tier("extmags")

func add_reserve(n: int) -> void:
	_reserve = mini(_reserve + n, RESERVE_MAX)
	_update_ammo()

static var _tex: Dictionary = {}
func _textures() -> Dictionary:
	if _tex.is_empty():
		_tex = {
			"steel": Tex.gunmetal(971), "wood": Tex.walnut(972), "leather": Tex.leather(973),
			"flash": Tex.flash(), "tongue": Tex.tongue(), "puff": Tex.puff(),
		}
	return _tex

# ------------------------------------------------------------------ model ----

func _build_viewmodel() -> void:
	_rig = Node3D.new()
	add_child(_rig)
	_wrist = Node3D.new()
	_wrist.position = PIVOT
	_rig.add_child(_wrist)
	_gun = Node3D.new()
	_gun.position = -PIVOT
	_wrist.add_child(_gun)
	var blued := _tmat("steel", Color(0.13, 0.135, 0.15), 26.0, 0.38, 0.85, 0.6)
	var worn := _tmat("steel", Color(0.34, 0.345, 0.36), 30.0, 0.3, 0.9, 0.5)
	var paint := _tmat("steel", Color(0.2, 0.22, 0.16), 22.0, 0.62, 0.35, 0.7)    # the olive paint on the fittings
	var wood := _tmat("wood", Color(0.62, 0.42, 0.25), 16.0, 0.58, 0.0, 0.8)
	var leather := _tmat("leather", Color(0.32, 0.21, 0.12), 20.0, 0.78, 0.0, 0.9)
	var brass := _tmat("steel", Color(0.9, 0.68, 0.32), 30.0, 0.3, 0.95, 0.4)
	var bore := _plain(Color(0.008, 0.008, 0.008), 1.0)
	var tip := _plain(Color(0.5, 0.08, 0.06), 0.6, 0.3)
	var along := Vector3(90, 0, 0)

	# ===== the receiver: a tube, a collar at its front, the breech's port on
	# top, the bolt's slots on the left, a cap at the back =====
	_gcyl(blued, 0.036, 0.46, Vector3(0.0, BORE_Y, -0.03), along, 20)
	_gcyl(blued, 0.042, 0.05, Vector3(0.0, BORE_Y, -0.235), along, 20)
	_gcyl(worn, 0.031, 0.02, Vector3(0.0, BORE_Y, 0.205), along, 16)
	_gpart(bore, Vector3(0.03, 0.004, 0.12), Vector3(0.0, BORE_Y + 0.036, -0.12))
	_port_bolt = _part_on(_gun, worn, Vector3(0.024, 0.003, 0.11), Vector3(0.0, BORE_Y + 0.0375, -0.12))
	var up := Vector3(-cos(BOLT_TURN), sin(BOLT_TURN), 0.0)
	_gpart(bore, Vector3(0.004, 0.013, 0.14), Vector3(0.0, BORE_Y, 0.125) + up * 0.0365, Vector3(0, 0, -rad_to_deg(BOLT_TURN)))
	_gpart(bore, Vector3(0.004, 0.013, 0.03), Vector3(-0.0365, BORE_Y, 0.06))
	# ===== the bolt: its handle out to the left, a pear knob =====
	_bolt = Node3D.new()
	_bolt.position = Vector3(0.0, BORE_Y, 0.0)
	_gun.add_child(_bolt)
	_cyl_on(_bolt, worn, 0.0075, 0.06, Vector3(-0.058, 0.0, KNOB.z), Vector3(0, 0, 90), 10)
	_cyl_on(_bolt, worn, 0.016, 0.034, KNOB, Vector3(0, 0, -90), 14, 0.012)
	_cyl_on(_bolt, worn, 0.012, 0.012, Vector3(-0.036, 0.0, KNOB.z), Vector3(0, 0, 90), 12)
	# ===== the trigger group under it =====
	_gpart(blued, Vector3(0.05, 0.085, 0.24), Vector3(0.0, 0.0175, 0.03))
	_gpart(blued, Vector3(0.016, 0.006, 0.095), Vector3(0.0, -0.062, 0.035))
	_gpart(blued, Vector3(0.016, 0.04, 0.006), Vector3(0.0, -0.044, -0.012))
	_gpart(blued, Vector3(0.016, 0.03, 0.006), Vector3(0.0, -0.048, 0.082))
	_trigger = Node3D.new()
	_trigger.position = Vector3(0.0, -0.025, 0.025)
	_gun.add_child(_trigger)
	_part_on(_trigger, worn, Vector3(0.008, 0.022, 0.008), Vector3(0.0, -0.011, 0.0))
	_part_on(_trigger, worn, Vector3(0.008, 0.008, 0.012), Vector3(0.0, -0.02, -0.004), Vector3(-24, 0, 0))
	# ===== the pistol grip: wood, on its own pivot, a steel cap =====
	_grip_piv = Node3D.new()
	_grip_piv.position = Vector3(0.0, -0.025, 0.12)
	_grip_piv.rotation.x = deg_to_rad(-20.0)
	_gun.add_child(_grip_piv)
	_part_on(_grip_piv, wood, Vector3(0.044, 0.125, 0.05), Vector3(0.0, -0.0625, 0.0))
	_part_on(_grip_piv, wood, Vector3(0.042, 0.03, 0.024), Vector3(0.0, -0.008, 0.032), Vector3(25, 0, 0))
	_part_on(_grip_piv, blued, Vector3(0.048, 0.01, 0.056), Vector3(0.0, -0.126, 0.002))
	# ===== the barrel: a taper off the receiver, then long and thin =====
	_cyl_on(_gun, blued, 0.025, 0.16, Vector3(0.0, BORE_Y, -0.34), along, 20, 0.033)
	_gcyl(blued, 0.021, 0.72, Vector3(0.0, BORE_Y, -0.78), along, 18)
	for z in [-0.28, -0.4]:
		_gcyl(paint, 0.034, 0.012, Vector3(0.0, BORE_Y, z), along, 18)
	# ===== the brake: a drum with two windows a side, the bore at its face =====
	_gcyl(blued, 0.036, 0.13, Vector3(0.0, BORE_Y, -1.18), along, 20)
	_gcyl(blued, 0.04, 0.012, Vector3(0.0, BORE_Y, -1.117), along, 20)
	for z in [-1.15, -1.21]:
		_gpart(bore, Vector3(0.074, 0.03, 0.026), Vector3(0.0, BORE_Y, z))
	_gcyl(bore, 0.012, 0.004, Vector3(0.0, BORE_Y, -1.246), along, 12)
	# ===== the sights, off the barrel's left: a post in ears at the muzzle, a
	# notch at the breech; the post's tip and the notch on the line y 0.13 =====
	_gpart(paint, Vector3(0.04, 0.012, 0.02), Vector3(-0.035, 0.092, -1.02))
	_gpart(blued, Vector3(0.014, 0.024, 0.016), Vector3(-0.055, 0.1, -1.02))
	_gpart(blued, Vector3(0.0035, 0.02, 0.004), Vector3(-0.055, 0.12, -1.02))
	for sx in [-0.012, 0.012]:
		_gpart(blued, Vector3(0.003, 0.03, 0.012), Vector3(-0.055 + sx, 0.118, -1.02))
	_gpart(paint, Vector3(0.03, 0.014, 0.03), Vector3(-0.042, 0.1, -0.08))
	_gpart(blued, Vector3(0.03, 0.016, 0.008), Vector3(-0.055, 0.112, -0.08))
	for sx in [-0.0105, 0.0105]:
		_gpart(blued, Vector3(0.009, 0.011, 0.008), Vector3(-0.055 + sx, 0.1255, -0.08))
	# ===== the carry handle at the balance =====
	_gcyl(paint, 0.03, 0.04, Vector3(0.0, BORE_Y, -0.52), along, 16)
	for z in [-0.47, -0.57]:
		_gpart(paint, Vector3(0.012, 0.06, 0.012), Vector3(0.0, 0.135, z))
	_gcyl(wood, 0.014, 0.12, Vector3(0.0, 0.165, -0.52), along, 12)
	# ===== the bipod, folded back under the barrel =====
	_gcyl(paint, 0.029, 0.03, Vector3(0.0, BORE_Y, -0.9), along, 16)
	for sx in [-0.02, 0.02]:
		_gcyl(paint, 0.0075, 0.42, Vector3(sx, 0.052, -0.69), along, 8)
		_gpart(paint, Vector3(0.026, 0.008, 0.04), Vector3(sx * 1.3, 0.044, -0.47))
		_gcyl(blued, 0.009, 0.018, Vector3(sx, 0.058, -0.9), Vector3(0, 0, 90), 10)
	# ===== the fore-grip: a wooden handle clamped under the chamber =====
	_gpart(paint, Vector3(0.036, 0.026, 0.05), Vector3(0.0, 0.062, -0.345))
	_afg = Node3D.new()
	_afg.position = Vector3(0.0, 0.054, -0.345)
	_afg.rotation.x = deg_to_rad(22.0)
	_gun.add_child(_afg)
	_part_on(_afg, wood, Vector3(0.03, 0.085, 0.036), Vector3(0.0, -0.042, 0.0))
	for i in 3:
		_part_on(_afg, wood, Vector3(0.031, 0.008, 0.008), Vector3(0.0, -0.022 - float(i) * 0.022, -0.017))   # finger ridges
	_part_on(_afg, blued, Vector3(0.034, 0.008, 0.04), Vector3(0.0, -0.088, 0.0))
	# ===== the stock: a sprung tube back to a leather pad, a wooden cheek rest =====
	_gcyl(blued, 0.03, 0.1, Vector3(0.0, 0.075, 0.26), along, 16)
	for z in [0.225, 0.25, 0.275]:
		_gcyl(worn, 0.032, 0.006, Vector3(0.0, 0.075, z), along, 16)
	_gcyl(blued, 0.022, 0.14, Vector3(0.0, 0.07, 0.36), along, 14)
	_gpart(wood, Vector3(0.045, 0.03, 0.15), Vector3(-0.012, 0.11, 0.33))
	_gpart(blued, Vector3(0.08, 0.18, 0.016), Vector3(0.0, 0.04, 0.425))
	_gpart(leather, Vector3(0.074, 0.17, 0.045), Vector3(0.0, 0.04, 0.455))
	# ===== the round, in the hand on the reload: modelled from its base (at the
	# origin) to its tip (down -z) =====
	_round = Node3D.new()
	_round.visible = false
	_gun.add_child(_round)
	_cyl_on(_round, brass, 0.0115, 0.004, Vector3(0.0, 0.0, -0.002), along, 14)
	_cyl_on(_round, brass, 0.0105, 0.085, Vector3(0.0, 0.0, -0.0465), along, 14)
	_cyl_on(_round, brass, 0.0075, 0.012, Vector3(0.0, 0.0, -0.095), along, 14, 0.0105)
	_cyl_on(_round, brass, 0.0075, 0.02, Vector3(0.0, 0.0, -0.111), along, 14)
	_cyl_on(_round, worn, 0.002, 0.045, Vector3(0.0, 0.0, -0.1435), along, 12, 0.0075)
	_cyl_on(_round, tip, 0.0005, 0.012, Vector3(0.0, 0.0, -0.17), along, 10, 0.0026)
	_build_hands()

# ------------------------------------------------------------------ hands ----
# The shared gloved hands (hands.gd), as the assault rifle's: the firing hand
# round the pistol grip, the support hand closed on the fore-grip. The support
# hand leaves for the reload, rigid, a fist round the round and then round the
# bolt's knob (on the left: its side).

const GRIP_C := Vector2(0.0, 0.0)
const GRIP_H := Vector2(0.0225, 0.025)
const GRIP_K := 0.007
const AFG_H := Vector2(0.015, 0.018)
const AFG_K := 0.01
const SUP_FORE := Vector3(-0.55, -0.55, 0.63)
const CUP_O := Vector3(0.0, 0.0123, -0.362)
const CUP_AXIS := Vector3(0.0, 0.927, 0.375)

func _build_hands() -> void:
	var h := Hands.new("atrifle")
	var to_grip := _grip_piv.transform.affine_inverse()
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
	# the brake throws most of the blast out of its windows to the sides
	_make_flash(_gun, MUZZLE, Color(1.0, 0.86, 0.62, 0.95), 0.36, [
		[Vector3(0.0, 0.0, 0.0), Vector3(0.17, 0.0, 0.06), Vector2(0.32, 0.12)],
		[Vector3(90.0, 0.0, 0.0), Vector3(0.17, 0.0, 0.06), Vector2(0.32, 0.12)],
		[Vector3(0.0, 180.0, 0.0), Vector3(-0.17, 0.0, 0.06), Vector2(0.32, 0.12)],
		[Vector3(90.0, 180.0, 0.0), Vector3(-0.17, 0.0, 0.06), Vector2(0.32, 0.12)],
		[Vector3(0.0, 90.0, 0.0), Vector3(0.0, 0.0, -0.12), Vector2(0.26, 0.1)],
		[Vector3(90.0, 90.0, 0.0), Vector3(0.0, 0.0, -0.12), Vector2(0.26, 0.1)],
	], Color(1.0, 0.76, 0.42), 11.0)
	_smoke = _smoke_emitter(t["puff"], {amount = 14}, {}, 0.6, Color(0.76, 0.74, 0.72, 0.42))
	_flash_root.add_child(_smoke)
	_set_flash(false)
	_make_tracers(4, Vector3(0.03, 0.03, 1.0), _glow(Color(1.0, 0.78, 0.45), 3.5))
	var cm := CylinderMesh.new()
	Build.props(cm, {
		top_radius = 0.0068, bottom_radius = 0.0105, height = 0.11, radial_segments = 10, rings = 1,
		material = Build.mat({albedo_color = Color(0.86, 0.66, 0.3), metallic = 0.9, roughness = 0.32}),
	})
	_make_cases(CASINGS, cm)

func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	add_child(_hud_layer)
	_ammo_label = Hud.ammo(_hud_layer, "ANTI-TANK RIFLE", _cap())

# ------------------------------------------------------------------- tick ----

func _physics_process(delta: float) -> void:
	_update_cases(delta)
	if not active:
		return
	_cooldown -= delta
	_buffer = maxf(0.0, _buffer - delta)
	_draw_t = minf(_draw_t + delta, DRAW_TIME)
	_since_shot += delta
	_cycle_t += delta
	if not _smoked and _since_shot > 0.2:
		_smoked = true
		_smoke.restart()
	# the recoil throws the bolt open and the case out
	if _kick_open and _since_shot >= BOLT_KICK:
		_kick_open = false
		_open = true
		_eject_case()
		Sfx.play_2d(self, "at_bolt_open", -2.0, randf_range(0.96, 1.04))
		if _mag > 0 or _reserve > 0:
			_dry_t = 0.0
	if _reloading:
		_reload_t += delta
		_reload_events()
		if _reload_t >= _reload_time:
			_finish_reload()
	elif _rack_t >= 0.0:
		_rack_t += delta
		_rack_events()
		if _rack_t >= _rack_time:
			_rack_t = -1.0
			_open = false
			_update_ammo()
	elif _dry_t >= 0.0:
		_dry_t += delta
		if _dry_t >= AUTO_RELOAD:
			_dry_t = -1.0
			if _mag > 0:
				_start_rack()            # (a round left in it: the bolt is worked)
			else:
				_start_reload()
	if Input.is_action_just_pressed("reload"):
		_start_reload()
	var pulled := Input.is_action_just_pressed("fire")
	if pulled:
		_buffer = BUFFER
	if _buffer > 0.0 and _cooldown <= 0.0 and not _reloading and _rack_t < 0.0 and _draw_t >= DRAW_READY:
		_buffer = 0.0
		if _mag > 0 and not _open:
			_fire()
		elif pulled and _mag > 0:
			_start_rack()
		elif pulled:
			Sfx.play_2d(self, "dry_fire", -4.0, randf_range(0.8, 0.86))
			_start_reload()
	var want_aim := Input.is_action_pressed("aim") and not _reloading and _rack_t < 0.0 and _draw_t >= DRAW_READY
	_aim_toward(want_aim, delta)
	_animate(delta)
	_update_flash(delta)

func _update_flash(delta: float) -> void:
	if _flash_t > 0.0:
		_flash_t -= delta
		var f := clampf(_flash_t / 0.07, 0.0, 1.0)
		_flash_star.scale = Vector3.ONE * randf_range(0.8, 1.2) * (0.6 + 0.6 * f)
		_flash_star.rotation.z = randf() * TAU
		for tq in _tongues:
			tq.scale = Vector3(randf_range(0.8, 1.25) * (0.6 + 0.5 * f), randf_range(0.8, 1.2), 1.0)
		_tongue_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.3 + 0.7 * f)
		_flash_light.light_energy = 11.0 * f
		if _flash_t <= 0.0:
			_set_flash(false)
	_fade_tracers(delta)

const FEEL := {
	"wrist": PIVOT, "land": Vector2(4.0, 0.4), "sway": Vector3(0.016, 0.14, 5.0), "sway_aim": 0.35,
	"bob": Vector3(0.012, 0.014, 0.028), "bob_aim": 0.3, "stride": Vector2(2.7, 0.66),
	"breath_rate": 0.0013, "breath": Vector2(0.0024, 0.005), "sprint_rate": Vector2(6.0, 12.0),
	"sprint_pos": Vector3(-0.06, -0.06, 0.05), "sprint_rot": Vector3(-0.5, 0.5, 0.35),
	"draw_pos": Vector3(0.0, -0.3, 0.08), "draw_rot": Vector3(-1.0, 0.0, 0.5),
}

func _animate(delta: float, _held := false) -> void:
	var c := _carry(delta)
	var tilt := 0.0
	var hand := Transform3D.IDENTITY
	var round_on := false
	if _reloading:
		var r := _reload_pose()
		tilt = r[0]
		hand = r[1]
		round_on = r[3]
		if round_on:
			_round.transform = r[2]
	elif _rack_t >= 0.0:
		var r := _rack_pose()
		tilt = r[0]
		hand = r[1]
	_support.transform = hand
	_round.visible = round_on
	var k := _bolt_k()
	_bolt.rotation.z = -BOLT_TURN * clampf(k / 0.4, 0.0, 1.0)
	_bolt.position.z = BOLT_TRAVEL * clampf((k - 0.4) / 0.6, 0.0, 1.0)
	_port_bolt.visible = k < 0.4
	var rp: Vector3 = c[0] + c[2]
	var rr: Vector3 = c[1] + c[3]
	var rb := Basis.from_euler(rr)
	var carry := Transform3D(rb, rp + PIVOT - rb * PIVOT)
	# to load it, it is brought in and rolled a little to show its top and left
	# side, the muzzle swung off to the left
	var tb := Basis.from_euler(Vector3(0.1, 0.2, 0.25) * tilt)
	var load := Transform3D(tb, Vector3(-0.12, 0.07, 0.05) * tilt + PORT_C - tb * PORT_C)
	_rig.transform = carry * load
	var trig := _since_shot < 0.08 or Input.is_action_pressed("fire") and _mag > 0 and not _reloading
	_trigger.rotation.x = lerpf(_trigger.rotation.x, -0.3 if trig else 0.0, 1.0 - exp(-40.0 * delta))

# How far open the bolt is: 0 closed and turned down, 0.4 turned up, 1 back.
func _bolt_k() -> float:
	if _reloading:
		if not _reload_empty:
			return 0.0                   # (a round chambered: the magazine is topped up, the bolt left shut)
		var u := _reload_t / _reload_time
		if u < R_FWD0:
			return 1.0
		if u < R_FWD1:
			return lerpf(1.0, 0.4, smoothstep(R_FWD0, R_FWD1, u))
		if u < R_LOCK:
			return lerpf(0.4, 0.0, smoothstep(R_FWD1, R_LOCK, u))
		return 0.0
	if _rack_t >= 0.0:
		var v := _rack_t / _rack_time
		if v < RK_GRAB:
			return 1.0
		if v < RK_FWD:
			return lerpf(1.0, 0.4, smoothstep(RK_GRAB, RK_FWD, v))
		if v < RK_LOCK:
			return lerpf(0.4, 0.0, smoothstep(RK_FWD, RK_LOCK, v))
		return 0.0
	if _open or (_mag == 0 and not _kick_open):
		return clampf((_since_shot - BOLT_KICK) / 0.04, 0.0, 1.0)
	return 0.0

# The fist on the bolt's knob with the bolt at `k`.
func _knob_grip(k: float) -> Transform3D:
	var turn := Basis.from_euler(Vector3(0.0, 0.0, -BOLT_TURN * clampf(k / 0.4, 0.0, 1.0)))
	var at := Vector3(0.0, BORE_Y, BOLT_TRAVEL * clampf((k - 0.4) / 0.6, 0.0, 1.0)) + turn * KNOB
	return _grip_at(at, turn * Vector3.LEFT, KNOB_FORE)

# Where the reload is: the gun's cant, the support hand, the round riding in it
# and whether it is in the hand. The round goes where the hand goes from the
# pouch until it is laid in.
func _reload_pose() -> Array:
	var u := clampf(_reload_t / _reload_time, 0.0, 1.0)
	var tilt := smoothstep(0.0, 0.2, u) * (1.0 - smoothstep(0.82, 1.0, u))
	var cup := ROUND_BASE + ROUND_DIR * 0.03
	var g_seat := _grip_at(cup, ROUND_DIR, ROUND_FORE)
	var g_above := _grip_at(cup + ROUND_LIFT, ROUND_DIR, ROUND_FORE)
	var g_down := Transform3D(Basis(Vector3.FORWARD, -0.5) * g_above.basis, g_above.origin + Vector3(-0.12, -0.3, 0.1))
	var hand := Transform3D.IDENTITY
	if u < R_DOWN:
		hand = Transform3D.IDENTITY.interpolate_with(g_down, smoothstep(0.0, R_DOWN, u))
	elif u < R_POUCH:
		hand = g_down
	elif u < R_UP:
		hand = g_down.interpolate_with(g_above, smoothstep(R_POUCH, R_UP, u))
	elif u < R_SEAT:
		var p := smoothstep(R_UP, R_SEAT, u)
		hand = g_above.interpolate_with(g_seat, p * p)               # pressed in, quickening
	elif not _reload_empty:
		hand = g_seat.interpolate_with(Transform3D.IDENTITY, smoothstep(R_SEAT, 0.8, u))   # (topped up: the bolt is not touched)
	elif u < R_FWD0:
		hand = g_seat.interpolate_with(_knob_grip(1.0), smoothstep(R_SEAT, R_FWD0, u))
	elif u < R_LOCK:
		hand = _knob_grip(_bolt_k())
	else:
		hand = _knob_grip(0.0).interpolate_with(Transform3D.IDENTITY, smoothstep(R_LOCK, 1.0, u))
	var seat := Transform3D(Basis(Vector3.RIGHT, -asin(-ROUND_DIR.y)), ROUND_BASE)
	return [tilt, hand, hand * g_seat.affine_inverse() * seat, u >= 0.18 and u < R_SEAT]

func _reload_events() -> void:
	var u := _reload_t / _reload_time
	if u >= R_SEAT - 0.02 and not (_reload_sfx & 1):
		_reload_sfx |= 1
		Sfx.play_2d(self, "at_load", -3.0, randf_range(0.96, 1.04))
		_rpv += 0.8
	if not _reload_empty:
		return
	if u >= R_FWD1 - 0.01 and not (_reload_sfx & 2):
		_reload_sfx |= 2
		Sfx.play_2d(self, "at_bolt_close", -2.0, randf_range(0.96, 1.04))
		_rpv += 1.6
		_rbv -= 0.2
	if u >= R_LOCK - 0.01 and not (_reload_sfx & 4):
		_reload_sfx |= 4
		Sfx.play_2d(self, "at_bolt_lock", -3.0, randf_range(0.96, 1.04))
		_rrv += 0.6

# Working the bolt on a round left in the gun: the gun's cant (less than for a
# reload) and the support hand, from the fore-grip to the knob, the bolt
# driven home and turned down, and back.
func _rack_pose() -> Array:
	var u := clampf(_rack_t / _rack_time, 0.0, 1.0)
	var tilt := 0.55 * smoothstep(0.0, RK_GRAB, u) * (1.0 - smoothstep(RK_LOCK, 1.0, u))
	var hand := Transform3D.IDENTITY
	if u < RK_GRAB:
		hand = Transform3D.IDENTITY.interpolate_with(_knob_grip(1.0), smoothstep(0.0, RK_GRAB, u))
	elif u < RK_LOCK:
		hand = _knob_grip(_bolt_k())
	else:
		hand = _knob_grip(0.0).interpolate_with(Transform3D.IDENTITY, smoothstep(RK_LOCK, 1.0, u))
	return [tilt, hand]

func _rack_events() -> void:
	var u := _rack_t / _rack_time
	if u >= RK_FWD - 0.01 and not (_rack_sfx & 1):
		_rack_sfx |= 1
		Sfx.play_2d(self, "at_bolt_close", -2.0, randf_range(0.96, 1.04))
		_rpv += 1.6
		_rbv -= 0.2
	if u >= RK_LOCK - 0.01 and not (_rack_sfx & 2):
		_rack_sfx |= 2
		Sfx.play_2d(self, "at_bolt_lock", -3.0, randf_range(0.96, 1.04))
		_rrv += 0.6

func _start_rack() -> void:
	if _rack_t >= 0.0 or _reloading or _kick_open or not _open:
		return
	_rack_t = 0.0
	_rack_time = RACK_TIME * Main.reload_mult()
	_rack_sfx = 0
	_dry_t = -1.0

# ----------------------------------------------------------------- casings --

func _eject_case() -> void:
	var i := _case_idx
	_case_idx = (_case_idx + 1) % _cases.size()
	var c := _cases[i]
	var b := _gun.global_transform.basis
	c.global_transform = Transform3D(b * Basis(Vector3.RIGHT, PI * 0.5), _gun.to_global(PORT))
	var pv := (_player as CharacterBody3D).velocity if _player is CharacterBody3D else Vector3.ZERO
	_case_v[i] = b * Vector3(randf_range(1.0, 1.6), randf_range(2.4, 3.0), randf_range(0.1, 0.4)) + pv * 0.85   # (up out of the top, and right)
	_case_w[i] = Vector3(randf_range(-14.0, 14.0), randf_range(-10.0, 10.0), randf_range(-14.0, 14.0))
	_case_life[i] = 4.0
	_case_bounce[i] = 0
	c.visible = true

# ------------------------------------------------------------------ firing --

func _fire() -> void:
	_mag -= 1
	_cooldown = _fire_rate
	_cycle_t = 0.0
	_since_shot = 0.0
	_smoked = false
	_kick_open = true
	_sprint_k *= 0.2
	_update_ammo()
	var origin := _cam.global_position
	var eye := _cam.global_transform.basis
	var spread := lerpf(SPREAD, ADS_SPREAD, _aim)
	var a := randf() * TAU
	var r := spread * pow(randf(), 0.6)
	var fwd := (-eye.z + eye.x * cos(a) * r + eye.y * sin(a) * r).normalized()
	var to := origin + fwd * RANGE
	var space := get_world_3d().direct_space_state
	var sunder: bool = Main._upgrades.get("wu_at_sunder", false)
	var exclude: Array[RID] = []
	if _player != null:
		exclude.append(_player.get_rid())
	var dmg := DAMAGE * _dmg_mult() * (HEAVY if Main._upgrades.get("wu_at_heavy", false) else 1.0)
	var victims := {}
	var cast_from := origin
	var endp := to
	var n := 0
	var from_inside := false
	for _pass in PASSES:
		n += 1
		var q := PhysicsRayQueryParameters3D.create(cast_from, to, RAY_MASK)
		q.collide_with_areas = false
		q.exclude = exclude
		# after the first, a cast that starts inside something (a man pressed to the
		# far face of the wall; a boss's hitbox reaching into it; the next of the
		# merged boxes a wall is built of) meets it where it starts, not past it;
		# but not when the last cast skimmed a face (see below)
		q.hit_from_inside = from_inside
		var hit := Main.shot_ray(space, q)   # (WALLHACKS: through anything to the enemy)
		if hit.is_empty():
			endp = to
			break
		var p: Vector3 = hit.position
		endp = p
		var col: Object = hit.collider
		var is_char: bool = col != null and ((col as Node).is_in_group("bots") or (col as Node).is_in_group("bot_part"))
		if is_char:
			# one man (or one boss: its hitbox and its body) takes the round once
			var who: Object = col
			var owner_node: Variant = col.get("body")
			if is_instance_valid(owner_node) and owner_node is Node:
				who = owner_node
			if not victims.has(who):
				victims[who] = true
				if col.has_method("take_damage"):
					_strike(col, who, dmg, p, sunder)
				Sfx.play_3d(self, p, "hit", 3.0, randf_range(0.66, 0.74))
				get_tree().call_group("game", "flash_hitmarker", false)
				Fx.impact(get_tree().current_scene, p, -fwd, Color(1.0, 0.7, 0.32), 1.6)
				dmg *= BODY_KEEP
			if col is CollisionObject3D:
				exclude.append((col as CollisionObject3D).get_rid())
			cast_from = p + fwd * 0.02
			from_inside = true
			continue
		# a wall, or anything else (a shield; a charge, which goes off): it goes
		# through, however thick, and on with nothing lost; only the ground stops
		# it. A thing with more than one shape (a shield's face and wings) is struck once.
		if col != null and col.has_method("take_damage") and not victims.has(col):
			victims[col] = true
			_strike(col, col, dmg, p, sunder)
		var inside := _pass > 0 and p.distance_to(cast_from) < 0.001   # (started in it: no face to burst)
		if not inside:
			_spawn_impact(p)
			Sfx.play_3d(self, p, "impact", 0.0, randf_range(0.7, 0.78))
		var depth := _through(space, hit, fwd)
		if depth < 0.0:
			break
		var out := p + fwd * depth
		if (out - origin).dot(fwd) >= RANGE:
			endp = to
			break                            # (it comes out past its range: spent)
		_spawn_impact(out)                   # (and the far side bursts too)
		cast_from = out + fwd * 0.02
		# a line along a face, inside its skin, meets it again at once with nothing
		# to cross, and would crawl along it 2 cm a cast: the next cast steps off it
		from_inside = not (inside and depth < 0.05)
	last_passes = n
	Sfx.play_2d(self, "at_shot", 2.0, randf_range(0.97, 1.03))
	# the kick: the view thrown up, the gun slammed back into the shoulder
	_kick(lerpf(10.0, 7.0, _aim), 1.8, 0.3, 0.0, 0.24)
	_rpv += lerpf(7.0, 4.5, _aim)
	_rbv += 1.8
	_rrv += randf_range(-1.2, 1.2)
	_spawn_tracer(_flash_root.global_position, endp)
	_flash_t = 0.07
	_set_flash(true)
	_flash_light.light_energy = 11.0

# One thing the round strikes (`col`, which is `who` or hands the blow on to
# it): its damage, which SUNDER's mark never raises (it is the round's own),
# then with SUNDER the mark on it (Main.at_mark). A charge is not marked.
func _strike(col: Object, who: Object, amount: float, p: Vector3, sunder: bool) -> void:
	Main._at_round = who
	Main._src = "atrifle"
	col.take_damage(amount, p)
	Main._src = ""
	Main._at_round = null
	if sunder and is_instance_valid(who) and who is Node and not (who as Node).is_in_group("c4hit") \
			and not (who as Node).is_queued_for_deletion() and who.get("_dead") != true:
		Main.at_mark(who as Node, p)

# How far the round goes through the shape it hit (`hit`, going `fwd`) to where
# it comes out of the far face: -1 when it can't (the ground or a hill: one
# sheet of shape, with no far face). A box, a cylinder or a ball is solved in
# its own space (the ray met it, so it has a far face: a graze that comes out
# at nothing goes on from where it touched); anything else (a crag's hull) is
# walked through in MARCH steps, asking what each point is inside of, then
# halved down to the face.
func _through(space: PhysicsDirectSpaceState3D, hit: Dictionary, fwd: Vector3) -> float:
	var rid: RID = hit["rid"]
	var idx := int(hit["shape"])
	var srid := PhysicsServer3D.body_get_shape(rid, idx)
	var p: Vector3 = hit["position"]
	var xf: Transform3D = PhysicsServer3D.body_get_state(rid, PhysicsServer3D.BODY_STATE_TRANSFORM)
	var inv := (xf * PhysicsServer3D.body_get_shape_transform(rid, idx)).affine_inverse()
	var o := inv * (p - fwd * 0.01)         # (from just short of where it went in)
	var d := inv.basis * fwd                # (not unit length: t stays in metres of the world)
	var data: Variant = PhysicsServer3D.shape_get_data(srid)
	var t := -1.0
	match PhysicsServer3D.shape_get_type(srid):
		PhysicsServer3D.SHAPE_BOX:
			t = _out_of_box(o, d, data as Vector3)
		PhysicsServer3D.SHAPE_CYLINDER:
			t = _out_of_cylinder(o, d, float(data["radius"]), float(data["height"]))
		PhysicsServer3D.SHAPE_SPHERE:
			t = _out_of_ball(o, d, float(data))
		PhysicsServer3D.SHAPE_CONVEX_POLYGON, PhysicsServer3D.SHAPE_CAPSULE:
			return _march(space, p, fwd, rid, idx)
		_:
			return -1.0
	return maxf(t - 0.01, 0.0)

# Where a line from `o` along `d` leaves a box of half extents `h` (its own
# space). A line along a face (an axis it does not move on) is left to the others.
static func _out_of_box(o: Vector3, d: Vector3, h: Vector3) -> float:
	var far := INF
	for i in 3:
		if absf(d[i]) < 1e-9:
			continue
		far = minf(far, maxf((-h[i] - o[i]) / d[i], (h[i] - o[i]) / d[i]))
	return far if far < INF else 0.0

# ...an upright cylinder, radius `r`, `hgt` tall, about its centre...
static func _out_of_cylinder(o: Vector3, d: Vector3, r: float, hgt: float) -> float:
	var far := INF
	if absf(d.y) > 1e-9:
		far = maxf((-hgt * 0.5 - o.y) / d.y, (hgt * 0.5 - o.y) / d.y)
	var a := d.x * d.x + d.z * d.z
	if a > 1e-12:
		var b := o.x * d.x + o.z * d.z
		var disc := maxf(b * b - a * (o.x * o.x + o.z * o.z - r * r), 0.0)   # (a graze: the tangent)
		far = minf(far, (-b + sqrt(disc)) / a)
	return far if far < INF else 0.0

# ...a ball of radius `r`.
static func _out_of_ball(o: Vector3, d: Vector3, r: float) -> float:
	var a := d.dot(d)
	var b := o.dot(d)
	var disc := maxf(b * b - a * (o.dot(o) - r * r), 0.0)
	return (-b + sqrt(disc)) / a

func _march(space: PhysicsDirectSpaceState3D, p: Vector3, fwd: Vector3, rid: RID, idx: int) -> float:
	var pq := PhysicsPointQueryParameters3D.new()
	Build.props(pq, {collision_mask = RAY_MASK, collide_with_areas = false})
	var d := 0.0
	while d < MARCH_MAX:
		d += MARCH
		if not _inside(space, pq, p + fwd * d, rid, idx):
			var lo := d - MARCH
			var hi := d
			for _k in 6:
				var mid := (lo + hi) * 0.5
				if _inside(space, pq, p + fwd * mid, rid, idx):
					lo = mid
				else:
					hi = mid
			return hi
	return -1.0

func _inside(space: PhysicsDirectSpaceState3D, pq: PhysicsPointQueryParameters3D, at: Vector3, rid: RID, idx: int) -> bool:
	pq.position = at
	for r in space.intersect_point(pq, 32):
		if r["rid"] == rid and int(r["shape"]) == idx:
			return true
	return false

func _start_reload() -> void:
	if _reloading or _mag >= _cap() or _reserve <= 0 or _draw_t < DRAW_READY or _kick_open:
		return
	_reloading = true
	_reload_empty = _open or _mag == 0    # (else a round is chambered: the magazine is topped up)
	_rack_t = -1.0
	_dry_t = -1.0
	_reload_time = RELOAD_TIME * Main.reload_mult()
	_reload_t = 0.0
	_reload_sfx = 0
	_update_ammo()

# It fills the gun in one trip to the pouch (EXTENDED MAGS: a clip), and the
# bolt is shut on the first of them.
func _finish_reload() -> void:
	_reloading = false
	var n := mini(_cap() - _mag, _reserve)
	if n > 0:
		_mag += n
		_reserve -= n
	_open = false
	_update_ammo()

func _update_ammo() -> void:
	if _ammo_label == null:
		return
	if _reloading:
		_ammo_label.text = "LOADING %d / %d" % [_mag, _reserve]
	else:
		_ammo_label.text = "%d / %d" % [_mag, _reserve]
