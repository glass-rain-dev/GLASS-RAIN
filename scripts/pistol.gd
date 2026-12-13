extends "res://scripts/gun.gd"
# Starting sidearm: a hammer-fired double-stack service pistol, fifteen in the
# magazine and one in the chamber, with infinite reserve ammo so a run can
# never brick. Built and handled like the real thing:
#
#   - Two gloved hands on it: the firing hand high under the beavertail with the
#     finger on the trigger, the support hand wrapped over it, thumbs forward.
#   - Every shot is mechanical. The trigger breaks, the hammer falls, the slide
#     slams back and home (re-cocking the hammer), and a case is thrown out of
#     the port to the right and rings off the floor. Recoil pivots in the wrist
#     on a stiff spring: a hard snap up, a hair of overshoot, back on target.
#   - The aim is read before the kick, a click in the last moments of the
#     cooldown is held and fired rather than dropped, and the sights sit on the
#     line the bullet leaves on.
#   - Run it dry and the slide locks back. Reload with a round still chambered
#     and you keep it (15+1, quicker); from slide-lock the thumb drops the slide
#     to chamber the first round of the new magazine (15, slower).
#   - It lags your aim, bobs with your stride, drops into a carry while you
#     sprint, and is drawn up into view when you switch to it.

const FIRE_RATE := 0.161       # weightier semi-auto: ~6.2 shots/s
const DAMAGE := 36.7           # clears 100 hp in 3 body shots
const RANGE := 200.0
const SPREAD := 0.012
const MAG_SIZE := 15           # in the magazine; one more rides in the chamber
const PICKUP_AMMO := 15        # a magazine (moot: the pistol's reserve is infinite)
const RELOAD_TACTICAL := 1.15  # round still chambered: swap the magazine, keep the +1
const HUNTER_SKULL := 0.40     # HEADHUNTER: each skull in the streak, on the shots that follow (was 0.25)
const RELOAD_EMPTY := 1.45     # from slide-lock: swap it, then drop the slide
const BUFFER := 0.12           # a click this close to the end of the cooldown is held, not dropped
const DRAW_TIME := 0.34
const DRAW_READY := 0.24       # it can fire once the draw is this far along
const SLIDE_TRAVEL := 0.046
const TRACER_COUNT := 6
const TRACER_LIFE := 0.035
const CASINGS := 14
const MUZZLE := Vector3(0.0, 0.045, -0.31)
const PORT := Vector3(0.03, 0.062, -0.10)    # where the spent case leaves the slide
const WRIST := Vector3(0.0, -0.10, 0.03)     # recoil pivots here, in the hand, not at the gun's origin
const ADS_HIP_POS := Vector3(0.23, -0.19, -0.46)
const ADS_AIM_POS := Vector3(0.0, -0.090, -0.40)   # the sights on the axis, at arm's length so the hands sit low
const ADS_FOV := 62.0
const ADS_SPREAD := 0.002
const ADS_SPEED := 15.0
const MELEE_RANGE := 3.9    # (50% up from 2.6, 2026-11-03)
const MELEE_DAMAGE := 70.0
# The recoil spring: stiff and a little underdamped, so the muzzle snaps up and
# back down onto the target with a hair of overshoot, settled in about a quarter
# of a second — before the next shot is ready.
const RK_STIFF := 300.0
const RK_DAMP := 24.0
# reload breakpoints, as fractions of the reload:
#   [mag released, old mag gone, new mag at the well, seated, on the slide (from
#   empty; the hot swap ignores it), slide dropped (from empty)]
const RT := [0.12, 0.32, 0.56, 0.68, 0.82, -1.0]
const RE := [0.10, 0.26, 0.46, 0.56, 0.66, 0.76]

var _slide: Node3D
var _hammer: Node3D
var _stop: Node3D              # the slide stop: rises when the slide locks back
var _dropped := false          # the slide has been dropped on this empty reload
var _trig_t := 1.0
# recoil spring: pitch (muzzle up), back (into your hand), roll, yaw — position and velocity
var _skulls := 0              # HEADHUNTER: headshots in a row, up to 3, each +40% on the next shot

const DRAW_SFX := Vector3(-8.0, 0.95, 1.05)   # the draw's sound: dB, pitch from, to
const IMPACT_SIZE := 1.0
const CYL_SEGS := 64                           # its round parts: the engine's default cylinder
const BRASS := {"rings": 3, "db": -7.0, "pitch": Vector2(0.88, 1.18)}

func _init() -> void:
	super()
	semi = true              # ADRENALINE is damage on it, not fire rate
	_mag = Main.mag_cap(MAG_SIZE) + 1       # rounds in the gun, the chambered one included
	_reserve = 999999         # infinite: starter weapon never runs dry
	_reload_time = RELOAD_TACTICAL

func _prepare() -> void:
	_fire_rate = FIRE_RATE * Main.fire_rate_mult()

func _holster() -> void:
	_reloading = false
	_dropped = false               # an abandoned empty reload leaves the slide locked back

# SCRAP HARVEST II only (I's ammo back means nothing to a bottomless reserve).
func _melee_scrap() -> void:
	if Main.tier("scrap") >= 2:
		_scrap_refill()

# The pistol's surfaces, shared by every pistol this session.
static var _tex: Dictionary = {}
func _textures() -> Dictionary:
	if _tex.is_empty():
		_tex = {
			"steel": Tex.gunmetal(931), "grip": Tex.stipple(932, 1.0), "poly": Tex.stipple(933, 0.18),
			"flash": Tex.flash(), "tongue": Tex.tongue(), "puff": Tex.puff(),
		}
	return _tex

func add_reserve(_n: int) -> void:
	_update_ammo()   # infinite reserve: pickups are a no-op for the pistol

# ------------------------------------------------------------------ model ----

func _inlay() -> void:
	ViewInlay.new().pistol(_slide)

func _build_viewmodel() -> void:
	_rig = Node3D.new()
	add_child(_rig)
	_wrist = Node3D.new()
	_wrist.position = WRIST
	_rig.add_child(_wrist)
	_gun = Node3D.new()
	_gun.position = -WRIST          # so gun-space coordinates are unchanged at rest
	_wrist.add_child(_gun)
	# ---- a two-tone service pistol: stippled polymer frame, nitrided slide,
	#      bright machined controls, three-dot night sights, stainless barrel ----
	var frame := _tmat("poly", Color(0.10, 0.10, 0.11), 30.0, 0.7, 0.05, 0.8)
	var grip := _tmat("grip", Color(0.11, 0.105, 0.10), 34.0, 0.9, 0.0, 1.4)
	var slidem := _tmat("steel", Color(0.17, 0.175, 0.19), 22.0, 0.34, 0.85, 0.7)
	var ctrl := _tmat("steel", Color(0.38, 0.39, 0.41), 30.0, 0.4, 0.85, 0.5)
	var barrelm := _tmat("steel", Color(0.46, 0.47, 0.49), 30.0, 0.34, 0.9, 0.4)
	var black := Build.mat({albedo_color = Color(0.03, 0.03, 0.035), roughness = 0.85})
	var bore := Build.mat({albedo_color = Color(0.008, 0.008, 0.008), roughness = 1.0})
	var tritium := _glow(Color(0.35, 1.0, 0.55), 1.5)
	var fiber := _glow(Color(1.0, 0.32, 0.12), 2.4)

	# ===================== FRAME (static) =====================
	_gpart(frame, Vector3(0.05, 0.05, 0.20), Vector3(0.0, 0.008, -0.155))                              # receiver body
	_gpart(frame, Vector3(0.02, 0.02, 0.205), Vector3(0.027, -0.006, -0.155), Vector3(0, 0, 45))       # lower R chamfer
	_gpart(frame, Vector3(0.02, 0.02, 0.205), Vector3(-0.027, -0.006, -0.155), Vector3(0, 0, -45))     # lower L chamfer
	_gpart(frame, Vector3(0.044, 0.026, 0.115), Vector3(0.0, -0.018, -0.235))                          # dust cover
	for k in 4:
		_gpart(black, Vector3(0.048, 0.005, 0.011), Vector3(0.0, -0.032, -0.2 - float(k) * 0.026))     # accessory-rail teeth
	_gpart(frame, Vector3(0.03, 0.012, 0.05), Vector3(0.0, 0.03, -0.045), Vector3(18, 0, 0))           # beavertail tang
	_gcyl(ctrl, 0.008, 0.006, Vector3(-0.028, -0.005, -0.14), Vector3(0, 0, 90))                        # takedown pin (L)
	_gpart(ctrl, Vector3(0.004, 0.01, 0.03), Vector3(-0.028, 0.024, -0.06), Vector3(0, 0, 8))           # decocker (L)
	_gpart(ctrl, Vector3(0.014, 0.014, 0.008), Vector3(-0.028, 0.0, -0.075))                            # mag release (L, under the thumb)
	# the slide stop: pivots at its rear so the front lifts when the slide locks back
	_stop = Node3D.new()
	_stop.position = Vector3(-0.028, 0.012, -0.068)
	_gun.add_child(_stop)
	_part_on(_stop, ctrl, Vector3(0.004, 0.011, 0.05), Vector3(0.0, 0.0, -0.022))
	_part_on(_stop, ctrl, Vector3(0.006, 0.008, 0.012), Vector3(-0.002, 0.0, -0.002))                  # its thumb tab
	# trigger guard: bottom + front bars, rounded front, undercut above the trigger
	_gpart(frame, Vector3(0.026, 0.008, 0.06), Vector3(0.0, -0.04, -0.115))
	_gpart(frame, Vector3(0.026, 0.032, 0.008), Vector3(0.0, -0.026, -0.146))
	_gcyl(frame, 0.006, 0.028, Vector3(0.0, -0.043, -0.144), Vector3(0, 0, 90))
	_gpart(frame, Vector3(0.024, 0.012, 0.012), Vector3(0.0, -0.014, -0.088), Vector3(30, 0, 0))
	# the trigger, on its own pivot so it breaks rearward when you fire
	_trigger = Node3D.new()
	_trigger.position = Vector3(0.0, -0.008, -0.106)
	_gun.add_child(_trigger)
	_part_on(_trigger, ctrl, Vector3(0.007, 0.024, 0.007), Vector3(0.0, -0.012, -0.002))
	_part_on(_trigger, ctrl, Vector3(0.007, 0.008, 0.012), Vector3(0.0, -0.022, -0.006), Vector3(-24, 0, 0))   # face
	# the hammer behind the slide: cocked back at rest, falls on the shot
	_hammer = Node3D.new()
	_hammer.position = Vector3(0.0, 0.028, -0.02)
	_gun.add_child(_hammer)
	_part_on(_hammer, ctrl, Vector3(0.011, 0.024, 0.009), Vector3(0.0, 0.012, 0.0))
	_part_on(_hammer, ctrl, Vector3(0.013, 0.008, 0.014), Vector3(0.0, 0.025, 0.004), Vector3(20, 0, 0))   # spur
	# ---- grip: one raked handle hinged from a single pivot at the frame join ----
	_grip_piv = Node3D.new()
	_grip_piv.position = Vector3(0.0, -0.01, -0.05)
	_grip_piv.rotation.x = deg_to_rad(-16.0)
	_gun.add_child(_grip_piv)
	_part_on(_grip_piv, frame, Vector3(0.05, 0.15, 0.06), Vector3(0.0, -0.075, 0.01))                   # grip core
	_part_on(_grip_piv, frame, Vector3(0.056, 0.12, 0.05), Vector3(0.0, -0.066, -0.008))                # front palm swell
	_part_on(_grip_piv, frame, Vector3(0.046, 0.15, 0.024), Vector3(0.0, -0.072, 0.03))                 # backstrap spine
	_part_on(_grip_piv, frame, Vector3(0.052, 0.03, 0.05), Vector3(0.0, -0.006, 0.006), Vector3(6, 0, 0))   # top of grip meeting the frame
	for side in [0.0285, -0.0285]:
		_part_on(_grip_piv, grip, Vector3(0.004, 0.115, 0.05), Vector3(side, -0.08, 0.006))             # stippled side panels
	_part_on(_grip_piv, grip, Vector3(0.05, 0.11, 0.004), Vector3(0.0, -0.08, -0.0335))                 # stippled frontstrap
	_part_on(_grip_piv, frame, Vector3(0.062, 0.016, 0.07), Vector3(0.0, -0.156, 0.012))                # magwell flare
	# ---- magazine: its own node so it can drop free and be driven home ----
	_magazine = Node3D.new()
	_grip_piv.add_child(_magazine)
	_part_on(_magazine, black, Vector3(0.044, 0.14, 0.05), Vector3(0.0, -0.095, 0.01))                  # mag body
	_part_on(_magazine, ctrl, Vector3(0.058, 0.014, 0.074), Vector3(0.0, -0.17, 0.012))                 # floorplate
	_part_on(_magazine, grip, Vector3(0.05, 0.012, 0.024), Vector3(0.0, -0.168, -0.02))                 # floorplate finger lip
	_part_on(_magazine, barrelm, Vector3(0.016, 0.006, 0.026), Vector3(0.0, -0.022, 0.006))             # the top round, brass showing

	# ===================== BARREL + CROWN (static — aligns the muzzle) =====================
	_gcyl(barrelm, 0.013, 0.30, Vector3(0.0, 0.045, -0.18), Vector3(90, 0, 0))                          # barrel
	_gcyl(bore, 0.009, 0.032, Vector3(0.0, 0.045, -0.30), Vector3(90, 0, 0))                            # bore
	_gcyl(barrelm, 0.016, 0.018, Vector3(0.0, 0.045, -0.305), Vector3(90, 0, 0))                        # crown ring
	_gpart(slidem, Vector3(0.024, 0.016, 0.04), Vector3(0.0, 0.056, -0.10))                            # chamber hood (seen through the port)

	# ===================== SLIDE (reciprocating) =====================
	_slide = Node3D.new()
	_gun.add_child(_slide)
	_part_on(_slide, slidem, Vector3(0.052, 0.04, 0.26), Vector3(0.0, 0.05, -0.15))                     # slide body
	_part_on(_slide, slidem, Vector3(0.034, 0.02, 0.26), Vector3(0.0, 0.072, -0.15))                    # top rib
	_part_on(_slide, slidem, Vector3(0.02, 0.02, 0.26), Vector3(0.023, 0.068, -0.15), Vector3(0, 0, 45))   # R top chamfer
	_part_on(_slide, slidem, Vector3(0.02, 0.02, 0.26), Vector3(-0.023, 0.068, -0.15), Vector3(0, 0, -45))  # L top chamfer
	for k in 7:
		_part_on(_slide, black, Vector3(0.056, 0.03, 0.0035), Vector3(0.0, 0.054, -0.036 - float(k) * 0.009))  # rear cocking serrations
	for k in 4:
		_part_on(_slide, black, Vector3(0.056, 0.026, 0.0035), Vector3(0.0, 0.054, -0.238 - float(k) * 0.009))  # front serrations
	_part_on(_slide, bore, Vector3(0.03, 0.022, 0.056), Vector3(0.016, 0.06, -0.10))                    # ejection port (open to the right)
	_part_on(_slide, slidem, Vector3(0.006, 0.014, 0.02), Vector3(0.027, 0.054, -0.13))                 # extractor (R)
	for side in [0.027, -0.027]:
		_part_on(_slide, black, Vector3(0.003, 0.008, 0.12), Vector3(side, 0.044, -0.17))               # flank lightening groove
	_part_on(_slide, slidem, Vector3(0.05, 0.03, 0.012), Vector3(0.0, 0.055, -0.021), Vector3(-14, 0, 0))  # rear breech face plate
	# three-dot night sights
	_part_on(_slide, black, Vector3(0.011, 0.016, 0.013), Vector3(0.011, 0.084, -0.035))               # rear post R
	_part_on(_slide, black, Vector3(0.011, 0.016, 0.013), Vector3(-0.011, 0.084, -0.035))              # rear post L
	_part_on(_slide, tritium, Vector3(0.004, 0.005, 0.003), Vector3(0.016, 0.084, -0.030))             # rear dot R
	_part_on(_slide, tritium, Vector3(0.004, 0.005, 0.003), Vector3(-0.016, 0.084, -0.030))            # rear dot L
	_part_on(_slide, black, Vector3(0.008, 0.02, 0.01), Vector3(0.0, 0.084, -0.265))                   # front post
	_part_on(_slide, fiber, Vector3(0.005, 0.007, 0.004), Vector3(0.0, 0.088, -0.262))                 # front fiber dot

	# ===================== HANDS =====================
	_build_hands()

# ------------------------------------------------------------------ hands ----
# The shared gloved hands (hands.gd), posed on this grip.

# The grip's outline in grip space (x, z): the firing fingers close round this...
const GRIP_C := Vector2(0.0, 0.00325)
const GRIP_H := Vector2(0.0305, 0.03875)
const GRIP_K := 0.008
# ...and the support fingers close round the firing fingers, a bigger outline.
const WRAP_C := Vector2(0.004, -0.0115)
const WRAP_H := Vector2(0.0565, 0.0535)
const WRAP_K := 0.02
# The way the support forearm leaves the wrist, in grip space: straight on from
# the hand (a wrist built cocked to hug the grip swings the sleeve out across
# your view in any other hold); it is always aimed at your elbow (_animate).
const SUP_FORE := Vector3(-0.25, -0.35, 0.9)

func _build_hands() -> void:
	var h := Hands.new("pistol")
	var to_grip := _grip_piv.transform.affine_inverse()

	# ---- the firing hand: the back of the hand along the right flank, the web
	#      high under the beavertail, three fingers closed round the frontstrap,
	#      the index finger on the trigger, the thumb forward along the left ----
	var mcp: Array = []
	var ij := [Vector3(0.047, -0.011, 0.012), to_grip * Vector3(0.037, -0.025, -0.094),
		to_grip * Vector3(0.012, -0.027, -0.120), to_grip * Vector3(-0.012, -0.028, -0.125)]
	h.digit(_grip_piv, ij, 0.0125, to_grip.basis * Vector3(1.0, 0.2, 0.0))   # its last pad on the trigger face
	mcp.append(ij[0])
	for f in [[-0.036, 0.0138, 0.0, [0.064, 0.041, 0.033]],
			[-0.063, 0.0133, 0.009, [0.061, 0.039, 0.031]],
			[-0.089, 0.0117, 0.017, [0.050, 0.033, 0.027]]]:
		mcp.append(h.wrap_finger(_grip_piv, f[0], f[1], f[2], f[3], 1.0, GRIP_C, GRIP_H, GRIP_K))
	var wrist := h.hand_body(_grip_piv, mcp, Vector3.RIGHT, Vector3.BACK, Vector3(-0.15, 0.0, 0.0), Vector3(0.14, -0.9, 0.42))
	# the heel of the hand down the backstrap, from the web under the beavertail
	# to the wrist, bridging the back of the hand and the thumb
	h.loft(_grip_piv, h.m["fabric"], [Vector3(0.014, 0.002, 0.046), Vector3(0.014, -0.03, 0.056),
		Vector3(0.022, -0.06, 0.068), wrist + Vector3(-0.006, 0.012, -0.004)],
		[Vector2(0.03, 0.01), Vector2(0.034, 0.014), Vector2(0.034, 0.016), Vector2(0.03, 0.019)], Vector3.BACK)
	h.thumb(_grip_piv, [Vector3(-0.004, -0.03, 0.054), Vector3(-0.028, -0.012, 0.036),
		to_grip * Vector3(-0.035, -0.001, -0.040), to_grip * Vector3(-0.039, 0.002, -0.080),
		to_grip * Vector3(-0.039, 0.004, -0.106)], 0.0138, to_grip.basis * Vector3(-0.8, 0.6, 0.0))

	# ---- the support hand, closed over the firing fingers from the left with
	#      its thumb along the frame. Its own node: it leaves for the reload ----
	_support = Node3D.new()
	_gun.add_child(_support)
	var sp := Node3D.new()                      # support-hand parts in grip space
	sp.position = _grip_piv.position
	sp.rotation = _grip_piv.rotation
	_support.add_child(sp)
	var smcp: Array = []
	var sk := Vector3.ZERO
	# (jointed, fingers and wrist, since 2026-11-15: this hand leaves the grip to
	# reload, opens, carries the new magazine up and racks the slide; gun.gd
	# drives it)
	_fingers = []
	for f in [[-0.034, 0.0128, 0.0, [0.070, 0.044, 0.034]],
			[-0.060, 0.0134, 0.006, [0.074, 0.046, 0.036]],
			[-0.086, 0.0128, 0.012, [0.070, 0.044, 0.034]],
			[-0.110, 0.0112, 0.020, [0.058, 0.037, 0.029]]]:
		var fj: Dictionary = h.jointed_finger(sp, f[0], f[1], f[2], f[3], -1.0, WRAP_C, WRAP_H, WRAP_K)
		_fingers.append(fj)
		smcp.append(fj["knuckle"])
		sk += smcp[smcp.size() - 1] / 4.0
	_fore_ap = SUP_FORE.normalized()
	var swrist := h.hand_body(sp, smcp, Vector3.LEFT, Vector3.BACK, Vector3(0.12, 0.0, 0.0), SUP_FORE, true)
	_forearm = h.forearm
	_wrist_ap = swrist
	_ap0 = _grip_piv.transform                                  # (the support hand's frame: the grip's)
	_grip0 = _ap0 * Transform3D(Basis.IDENTITY, Vector3(WRAP_C.x, -0.072, WRAP_C.y))   # the middle of its grip
	h.thumb(sp, [sk.lerp(swrist, 0.55) + Vector3(0.008, 0.03, 0.0), Vector3(-0.054, -0.032, 0.022),
		to_grip * Vector3(-0.042, -0.024, -0.048), to_grip * Vector3(-0.042, -0.020, -0.093),
		to_grip * Vector3(-0.041, -0.018, -0.121)], 0.0136, to_grip.basis * Vector3(-0.8, 0.6, 0.0))

func _build_fx() -> void:
	var t := _textures()
	_make_flash(_gun, MUZZLE, Color(1.0, 0.9, 0.7, 0.9), 0.17, [
		[Vector3(0.0, 90.0, 0.0), Vector3(0.0, 0.0, -0.075), Vector2(0.17, 0.045)],
		[Vector3(90.0, 90.0, 0.0), Vector3(0.0, 0.0, -0.075), Vector2(0.17, 0.045)],
	], Color(1.0, 0.76, 0.42), 5.5)
	_smoke = _smoke_emitter(t["puff"], {amount = 6, lifetime = 0.8, explosiveness = 0.9}, {
		direction = Vector3(0.0, 0.2, -1.0), spread = 22.0, initial_velocity_min = 0.6, initial_velocity_max = 1.5,
		gravity = Vector3(0.0, 0.35, 0.0), damping_min = 2.0, damping_max = 3.5, scale_min = 0.035, scale_max = 0.07,
	}, 0.4, Color(0.74, 0.72, 0.70, 0.28))
	_flash_root.add_child(_smoke)
	_set_flash(false)
	# tracers: faint streaks, not lasers
	var tmat := _glow(Color(1.0, 0.82, 0.5), 2.2)
	_make_tracers(TRACER_COUNT, Vector3(0.012, 0.012, 1.0), tmat)
	# spent cases: brass tubes thrown into the world, pooled
	var brass := Build.mat({albedo_color = Color(0.86, 0.66, 0.30), metallic = 0.9, roughness = 0.32})
	var cm := CylinderMesh.new()
	Build.props(cm, {
		top_radius = 0.0048, bottom_radius = 0.0048, height = 0.0195, radial_segments = 8, rings = 1,
		material = brass,
	})
	_make_cases(CASINGS, cm)

func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	add_child(_hud_layer)
	_ammo_label = Hud.ammo(_hud_layer, "PISTOL", Main.mag_cap(MAG_SIZE) + 1)

# ------------------------------------------------------------------- tick ----

func _physics_process(delta: float) -> void:
	_update_cases(delta)              # spent brass keeps falling after you switch away
	if not active:
		return
	_cooldown = maxf(0.0, _cooldown - delta)
	_buffer = maxf(0.0, _buffer - delta)
	_draw_t = minf(_draw_t + delta, DRAW_TIME)
	_since_shot += delta
	_cycle_t += delta
	_trig_t += delta

	# ---- input: reload, then the trigger (held briefly if it came in early) ----
	if _reloading:
		_reload_t += delta
		_reload_events()
		if _reload_t >= _reload_time:
			_finish_reload()
	if Input.is_action_just_pressed("reload"):
		_start_reload()
	if Input.is_action_just_pressed("fire"):
		_buffer = BUFFER
	if _buffer > 0.0 and _cooldown <= 0.0 and not _reloading and _draw_t >= DRAW_READY:
		_buffer = 0.0
		if _mag > 0:
			_fire()
		else:
			_trig_t = 0.0                  # the trigger goes back on nothing
			Sfx.play_2d(self, "dry_fire", -4.0, randf_range(0.96, 1.04))
			_start_reload()

	# ---- aim ----
	var want_aim := Input.is_action_pressed("aim") and not _reloading and _draw_t >= DRAW_READY
	_aim_toward(want_aim, delta)

	_animate(delta)
	_update_flash(delta)

func _update_flash(delta: float) -> void:
	if _flash_t > 0.0:
		_flash_t -= delta
		var f := clampf(_flash_t / 0.05, 0.0, 1.0)
		_flash_star.scale = Vector3.ONE * randf_range(0.8, 1.2) * (0.6 + 0.6 * f)
		for tq in _tongues:
			tq.scale = Vector3(randf_range(0.8, 1.2) * (0.6 + 0.5 * f), randf_range(0.85, 1.15), 1.0)
		_tongue_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.3 + 0.7 * f)
		_flash_light.light_energy = 6.0 * f
		if _flash_t <= 0.0:
			_set_flash(false)
	_fade_tracers(delta)

# How the gun moves with you (the base's _carry reads it): the recoil pivot,
# the landing dip [pitch, push], the lag behind your aim [gain, limit, follow]
# and how much of it is left aimed, the stride bob [x, y, roll] and how much
# aimed, the stride's rate [base, per m/s], breathing [rate; height, pitch],
# the sprint carry [in, out; pose] and the pose it is drawn up from.
const FEEL := {
	"gesture": Vector4(0.32, -1.0, 0.21, 0.69),
	"wrist": WRIST, "land": Vector2(2.6, 0.25), "sway": Vector3(0.011, 0.1, 9.0), "sway_aim": 0.35,
	"bob": Vector3(0.008, 0.010, 0.02), "bob_aim": 0.25, "stride": Vector2(3.0, 0.75),
	"breath_rate": 0.0016, "breath": Vector2(0.0018, 0.004), "sprint_rate": Vector2(8.0, 16.0),
	"sprint_pos": Vector3(-0.03, -0.045, 0.02), "sprint_rot": Vector3(-0.42, 0.38, 0.30),
	"draw_pos": Vector3(0.0, -0.22, 0.04), "draw_rot": Vector3(-0.85, 0.0, 0.45),
}

func _animate(delta: float) -> void:
	# the gun moving with you (base: _carry): [sway, bob and breath, the carry and the draw]
	var c := _carry(delta)

	# ---- the reload cant, the support hand and the magazine ----
	var r := _reload_pose()
	var tilt: float = r["tilt"]
	var rk: float = r["rack"]
	if _reloading or _hand_live:
		_hand_live = _reloading
		var hand: Transform3D = r["hand"]
		_support.transform = hand
		_set_fingers(r["pose"] if _reloading else _fingers_at(P_GRIP, P_GRIP, 0.0))
	_aim_forearm(r["hand"], 1.0)
	_magazine.transform = r["mag"]
	_magazine.visible = r["vis"]

	var rp: Vector3 = c[0] + c[2]
	var rr: Vector3 = c[1] + c[3]
	# the swap: brought in toward the centre and the chest, barely raised, the
	# muzzle tipped up and the gun canted about 20 degrees so the well turns
	# toward the support hand; the rack: upright again, its left side turned a
	# little to you (2026-11-20, asked for: at a roll of 0.8 and lifted 15 cm it
	# lay on its side in front of your face)
	rp += Vector3(-0.08, 0.09, 0.07) * tilt + Vector3(-0.04, 0.05, 0.03) * rk
	rr += Vector3(0.22, 0.12, -0.36) * tilt + Vector3(0.08, 0.16, -0.06) * rk
	_rig.position = rp
	_rig.rotation = rr

	# ---- the action: slide, hammer, trigger, slide stop ----
	var locked := _mag == 0 and not _dropped
	var sk := 0.0
	if locked:
		sk = 1.0
	elif _cycle_t < 0.017:
		sk = _cycle_t / 0.017                                     # thrown back
	elif _cycle_t < 0.08:
		sk = 1.0 - smoothstep(0.017, 0.08, _cycle_t)               # run home by the spring
	if _reloading and _reload_empty and _dropped:
		var since := _reload_t - _reload_time * float(RE[5])
		sk = 1.0 - smoothstep(0.0, 0.035, since)                   # slammed home off the stop
	_slide.position.z = sk * SLIDE_TRAVEL
	# the hammer falls on the shot and is re-cocked as the slide rides over it
	var hammer_x := 0.55 if (_cycle_t > 0.012 or locked) else -0.05
	_hammer.rotation.x = lerpf(_hammer.rotation.x, hammer_x, 1.0 - exp(-45.0 * delta))
	_trigger.rotation.x = -0.32 if _trig_t < 0.06 else lerpf(_trigger.rotation.x, 0.0, 1.0 - exp(-22.0 * delta))
	_stop.rotation.x = lerpf(_stop.rotation.x, 0.22 if locked else 0.0, 1.0 - exp(-30.0 * delta))

# Where the reload is: the cant of the whole gun, the support hand (its motion
# in gun space, its fingers, how far its forearm has turned to the elbow) and
# the magazine (in grip space, and whether it is shown). The hand lets go of
# the grip, opening, and drops away to your belt as the old magazine falls
# clear; comes back up with the new one in its fist and drives it home. From
# empty it then comes up the left of the gun, takes the slide from its flank
# with the fingers over the top, hauls it back off the stop and lets it fly
# home; then it closes on the grip again. The forearm is always
# aimed at your elbow. The new magazine rides rigidly in the hand
# from the moment it is shown until it is seated.
const P_MAG := Vector3(0.25, -1.0, -1.0)   # closed in a fist round the magazine (smaller than the hand it wraps)
const WELL_DROP := 0.11          # how far below seated the new magazine is as it meets the well
func _reload_pose() -> Dictionary:
	if not _reloading:
		return {"tilt": 0.0, "rack": 0.0, "hand": Transform3D.IDENTITY, "pose": [], "arm": 0.0, "mag": Transform3D.IDENTITY, "vis": true}
	var rest := [_grip0.origin, _grip0.basis.x, -_grip0.basis.z]
	var u := clampf(_reload_t / _reload_time, 0.0, 1.0)
	var bp: Array = RE if _reload_empty else RT
	var rel: float = bp[0]
	var gone: float = bp[1]
	var well: float = bp[2]
	var seat: float = bp[3]
	var back: float = bp[4]
	var drop: float = bp[5]
	var home := minf((drop if _reload_empty else seat) + 0.18, 0.94)    # the hand closed on the grip again
	var finish := maxf(back, drop) + 0.06
	var tilt := smoothstep(0.0, rel + 0.04, u) * (1.0 - smoothstep(finish, 1.0, u))
	var rack_k := 0.0
	if _reload_empty:
		tilt = smoothstep(0.0, rel + 0.04, u) * (1.0 - smoothstep(seat, seat + 0.1, u))
		rack_k = smoothstep(seat, back, u) * (1.0 - smoothstep(drop + 0.02, 1.0, u))
	var g := _grip_piv.transform
	var gu := g.basis.y                          # up the grip
	var gf := -g.basis.z                         # out of its front
	# the holds: [where the middle of the hand's grip is, which way the palm
	# faces, which way the fingers point]
	var off := [rest[0] + Vector3(-0.07, -0.13, 0.05), Vector3(0.3, 0.8, 0.2), Vector3(0.2, -0.2, -0.95)]
	var away := [Vector3(-0.15, -0.42, 0.1), Vector3(-0.2, 0.95, 0.2), Vector3(0.35, 0.1, -0.9)]
	# (a fist round the floorplate end, from the left as the hand holds the grip)
	var at_well := [g * Vector3(0.0, -0.16 - WELL_DROP, 0.01), g.basis.x, gf]
	var at_seat := [(at_well[0] as Vector3) + gu * WELL_DROP, at_well[1], at_well[2]]
	# up the left of the gun, then the slide taken in the hand from its left
	# flank, the fingers closed over the top and down the far side as they close
	# round the grip: hauled back off the stop and let go
	var side := [Vector3(-0.07, -0.01, -0.04), Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.6, -0.8)]
	var rack := [Vector3(0.0, 0.05, -0.02), Vector3(1.0, 0.0, 0.0), Vector3(0.0, 1.0, -0.3)]
	var hauled := [(rack[0] as Vector3) + Vector3(0.0, 0.0, 0.02), rack[1], rack[2]]
	var hold := rest
	var pose := _fingers_at(P_GRIP, P_GRIP, 0.0)
	var arm := 1.0
	var holding := false
	if u < rel:
		var t := _ease(u / rel)
		hold = _mix(rest, off, t, Vector3(-0.03, 0.0, 0.0))
		pose = _fingers_at(P_GRIP, P_OPEN, _ease(t / 0.6))
		arm = t
	elif u < gone:
		var t := _ease((u - rel) / (gone - rel))
		hold = _mix(off, away, t)
		pose = _fingers_at(P_OPEN, P_MAG, smoothstep(0.55, 1.0, t))   # (closing on the new one, down at the belt)
	elif u < well:
		var t := _ease((u - gone) / (well - gone))
		hold = _mix(away, at_well, t, Vector3(-0.05, 0.0, 0.03))
		pose = _fingers_at(P_MAG, P_MAG, 0.0)
		holding = true
	elif u < seat:
		var t := smoothstep(well, seat, u)
		hold = _mix(at_well, at_seat, t * t)                 # driven home, quickening
		pose = _fingers_at(P_MAG, P_MAG, 0.0)
		holding = true
	elif _reload_empty and u < back:
		var t := _ease((u - seat) / (back - seat))
		hold = _mix(at_seat, side, t * 2.0, Vector3(-0.03, 0.0, 0.0)) if t < 0.5 else _mix(side, rack, t * 2.0 - 1.0, Vector3(-0.02, 0.04, 0.0))
		pose = _fingers_at(P_MAG, P_OPEN, _ease(t / 0.5)) if t < 0.6 else _fingers_at(P_OPEN, P_MAG, _ease((t - 0.6) / 0.4))
	elif _reload_empty and u < drop:
		hold = _mix(rack, hauled, _ease((u - back) / (drop - back)))    # hauled back off the stop
		pose = _fingers_at(P_MAG, P_MAG, 0.0)
	elif u < home:
		# let go: from empty the hand springs up off the slide as it flies
		# home, then both ways it closes on the grip again
		var u0 := drop if _reload_empty else seat
		var t := _ease((u - u0) / (home - u0))
		if _reload_empty:
			hold = _mix(hauled, rest, t, Vector3(-0.05, 0.03, 0.0))
			pose = _fingers_at(P_MAG, P_OPEN, _ease(t / 0.35)) if t < 0.6 else _fingers_at(P_OPEN, P_GRIP, _ease((t - 0.6) / 0.4))
		else:
			hold = _mix(at_seat, rest, t, Vector3(-0.04, 0.0, 0.0))
			pose = _fingers_at(P_MAG, P_OPEN, _ease(t / 0.45)) if t < 0.6 else _fingers_at(P_OPEN, P_GRIP, _ease((t - 0.6) / 0.4))
		arm = 1.0 - smoothstep(0.55, 1.0, t)
	else:
		arm = 0.0
	var hand := _hand_xf(hold[0], hold[1], hold[2])
	var mag := Transform3D.IDENTITY
	var vis := true
	if u >= rel and u < gone:
		var k := (u - rel) / (gone - rel)
		mag = Transform3D(Basis(Vector3.RIGHT, 0.6 * k), Vector3(0.0, -0.3 * k * k, 0.03 * k))   # the old one falls clear, tumbling
	elif holding:
		var hw := _hand_xf(at_well[0], at_well[1], at_well[2])
		mag = g.affine_inverse() * hand * hw.affine_inverse() * g * Transform3D(Basis.IDENTITY, Vector3(0.0, -WELL_DROP, 0.0))
		vis = u > gone + 0.03
	return {"tilt": tilt, "rack": rack_k, "hand": hand, "pose": pose, "arm": arm, "mag": mag, "vis": vis}

# The reload's sounds and kicks, each once, at its moment.
func _reload_events() -> void:
	var u := _reload_t / _reload_time
	var bp: Array = RE if _reload_empty else RT
	if u >= float(bp[0]) and not (_reload_sfx & 1):
		_reload_sfx |= 1
		Sfx.play_2d(self, "mag_out", -5.0, randf_range(0.97, 1.03))
	if u >= float(bp[3]) and not (_reload_sfx & 2):
		_reload_sfx |= 2
		Sfx.play_2d(self, "mag_in", -3.0, randf_range(0.97, 1.03))
		_rpv += 1.4                          # seated: the gun jumps in the hand
		_rbv -= 0.15
	if _reload_empty and u >= float(bp[5]) and not (_reload_sfx & 4):
		_reload_sfx |= 4
		_dropped = true
		Sfx.play_2d(self, "slide_release", -2.0, randf_range(0.97, 1.03))
		_rpv += 2.2                          # the slide slamming home rocks it
		_rbv += 0.35

# ----------------------------------------------------------------- casings --

func _eject_case() -> void:
	var i := _case_idx
	_case_idx = (_case_idx + 1) % _cases.size()
	var c := _cases[i]
	var b := _gun.global_transform.basis
	c.global_transform = Transform3D(b * Basis(Vector3.RIGHT, PI * 0.5), _gun.to_global(PORT))
	var pv := (_player as CharacterBody3D).velocity if _player is CharacterBody3D else Vector3.ZERO
	_case_v[i] = b * Vector3(randf_range(2.0, 2.8), randf_range(1.7, 2.5), randf_range(0.1, 0.7)) + pv * 0.85
	_case_w[i] = Vector3(randf_range(-30.0, 30.0), randf_range(-20.0, 20.0), randf_range(-30.0, 30.0))
	_case_life[i] = 4.0
	_case_bounce[i] = 0
	c.visible = true

# ------------------------------------------------------------------ firing --

# SCRAP HARVEST II: a melee kill puts a full magazine in the gun, free (not out
# of the reserve). Not mid-reload: the reload is already bringing one.
func _scrap_refill() -> void:
	if _reloading:
		return
	_mag = maxi(_mag, Main.mag_cap(MAG_SIZE) + 1)
	_update_ammo()

func _fire() -> void:
	_mag -= 1
	_cooldown = _fire_rate   # (ADRENALINE is damage on it: semi)
	_cycle_t = 0.0
	_trig_t = 0.0
	_since_shot = 0.0
	_sprint_k *= 0.2                     # firing snaps the gun up out of the carry
	_update_ammo()
	# the aim is read before anything kicks it
	var origin := _cam.global_position
	var aim := -_cam.global_transform.basis.z
	var spread := lerpf(SPREAD, ADS_SPREAD, _aim) * (1.0 + _heat() * BLOOM)
	if Main._upgrades.get("wu_pistol_bore", false):
		spread = 0.0   # MATCH BARREL: dead-on, hip or aim
	var space := get_world_3d().direct_space_state
	# HEADHUNTER: every headshot in a row adds a skull (up to three), each worth
	# +40% (HUNTER_SKULL) on the shots that follow, and the round comes back. Anything but a
	# headshot, a body shot, a wall, the air, and the skulls are gone.
	var hunter: bool = Main._upgrades.get("wu_pistol_head", false)
	var headshot := false
	var ends: Array[Vector3] = []
	for _s in Main.shots_per_round():      # RAPID ACTION III: sometimes a second goes with it, free
		var fwd := (aim + Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread))).normalized()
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
			if col != null and col.has_method("is_head_point") and bool(col.is_head_point(hit.position)):
				headshot = true
			if col != null and col.has_method("take_damage"):
				var dmg := DAMAGE * _dmg_mult()
				if hunter:
					dmg *= 1.0 + HUNTER_SKULL * float(_skulls)
				Main._src = "pistol"
				col.take_damage(dmg, hit.position)
				Main._src = ""
			if is_char:
				Sfx.play_3d(self, hit.position, "hit", 0.0, randf_range(0.95, 1.06))
				get_tree().call_group("game", "flash_hitmarker", false)
			else:
				var sound := _spawn_impact(hit)
				Sfx.play_3d(self, hit.position, sound, -3.0, randf_range(0.95, 1.08))
		ends.append(endp)
	if hunter:
		if headshot:
			_skulls = mini(_skulls + 1, 3)
			_mag = mini(_mag + 1, Main.mag_cap(MAG_SIZE) + 1)   # the round comes back
		else:
			_skulls = 0
		_update_ammo()
	Sfx.play_2d(self, "pistol_shot", 0.0, randf_range(0.97, 1.04))
	# now the kick: the camera, and the gun on its spring in the wrist.
	# MATCH BARREL takes 70% of the kick out of the view, half out of the hand;
	# HEADHUNTER takes the rest out of the view (the gun still jumps in the hand)
	var bore: bool = Main._upgrades.get("wu_pistol_bore", false)
	var rk := 0.3 if bore else 1.0
	var hk := 0.5 if bore else 1.0
	if not hunter:
		_kick(1.9 * rk, 0.5 * rk, 0.25 * rk, 0.15 * rk, 0.012 * rk)
	_rpv += lerpf(7.5, 4.0, _aim) * hk
	_rbv += lerpf(1.4, 0.9, _aim) * hk
	_rrv += randf_range(-1.4, 1.4) * (1.0 - 0.6 * _aim) * hk
	_ryv += randf_range(-0.6, 0.6) * hk
	for e in ends:
		_spawn_tracer(_flash_root.global_position, e)
	_flash_t = 0.05
	_set_flash(true)
	_flash_light.light_energy = 6.0
	_smoke.restart()
	_eject_case()

func _start_reload() -> void:
	if _reloading or _mag >= Main.mag_cap(MAG_SIZE) + 1 or _draw_t < DRAW_READY:
		return
	_reloading = true
	_reload_empty = _mag == 0
	_dropped = false
	_reload_time = (RELOAD_EMPTY if _reload_empty else RELOAD_TACTICAL) * Main.reload_mult()
	_reload_t = 0.0
	_reload_sfx = 0
	_update_ammo()

func _finish_reload() -> void:
	_reloading = false
	_mag = Main.mag_cap(MAG_SIZE) + (0 if _reload_empty else 1)   # from empty, the slide takes the first round
	_dropped = false
	_update_ammo()

func _update_ammo() -> void:
	if _ammo_label == null:
		return
	# the reserve is endless, so with HEADHUNTER its place shows the skulls
	_ammo_label.skulls = _skulls if Main._upgrades.get("wu_pistol_head", false) else -1
	if _reloading:
		_ammo_label.text = "RELOAD %d / ∞" % _mag
	elif _mag > 0:
		_ammo_label.text = "%d+1 / ∞" % (_mag - 1)
	else:
		_ammo_label.text = "0 / ∞"

# ---- recoil hooks: the view kick itself lives in the player (one model for
# every gun); each gun reports its shot with its own weight, and reads the
# shared heat back to open its cone under sustained fire ----
const BLOOM := 0.5   # how far the cone opens at full heat

