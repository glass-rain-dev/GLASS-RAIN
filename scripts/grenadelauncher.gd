extends "res://scripts/gun.gd"
# Grenade launcher: lobs an arcing, gravity-affected grenade that detonates for
# heavy area damage. Low capacity, slow, very powerful.
#
# The gun: a four-shot revolver launcher in the MGL mould. A fat fluted
# cylinder on a swing-out crane, its chamber mouths showing the olive noses of
# the rounds still in it (and the empty bores of the ones that are not); a short
# rifled barrel in a quad-rail front frame with an angled foregrip under it; a
# top strap and rail running the length of it carrying a reflex sight with a
# ranging chevron and holdover ticks for the lob; a pistol grip and a
# collapsible stock.
#
# Every shot the cylinder's clockwork turns the next round up under the barrel.
# To reload the support hand thumbs the latch and swings the cylinder out, the
# gun tips muzzle-up and the ejector dumps the spent cases, then the hand brings
# up the fresh rounds and pushes them home one by one, turning the cylinder
# between them, and flicks it shut.

const Grenade = preload("res://scripts/grenade.gd")

const FIRE_RATE := 0.7
const MAG_SIZE := 4
const PICKUP_AMMO := 1.2           # with AMMO_MULT about one and a half a pack, the fraction carried to the next (2026-12-09, asked for: "only like 1-2 per ammop"; it was 4, a full cylinder)
const RESERVE_START := 12
const RESERVE_CAP := 80          # the most carried past the cylinder (2026-12-09)
const RELOAD_TIME := 2.6
const DRAW_TIME := 0.55
const DRAW_READY := 0.4
const BUFFER := 0.12             # a pull this close to the end of the cycle is held, not dropped
const BORE := Vector3(0.0, 0.075, 0.0)          # the barrel's axis (x, y)
const MUZZLE := Vector3(0.0, 0.075, -0.475)
const PIVOT := Vector3(0.0, 0.05, 0.42)         # the kick rocks it about the butt
const CYL := Vector3(0.0, 0.031, -0.0625)       # the cylinder's centre
const CRANE := Vector3(-0.035, -0.035, -0.0625) # the crane's hinge, below and left of it
const CRANE_OPEN := 1.45
const R_CH := 0.044                              # chambers from the cylinder's axis
const CYL_R := 0.072
const CYL_LEN := 0.125
const FCG := Vector3(0.0, 0.015, 0.015)         # the rifle's trigger group, moved
const FORE := Vector3(0.0, -0.019, 0.045)       # the rifle's foregrip block, moved
const CASINGS := 8
# Aim-down-sights: the chevron's point at gun-local (0, SIGHT, -0.035) lands on
# the camera's axis.
const SIGHT := 0.17
const ADS_HIP_POS := Vector3(0.26, -0.20, -0.42)
const ADS_AIM_POS := Vector3(0.0, -SIGHT, -0.30)
const ADS_FOV := 66.0
const ADS_SPEED := 12.0
const RK_STIFF := 150.0
const RK_DAMP := 15.0
# The reload as fractions of its length: the hand takes the cylinder and the
# latch, swings it out, the gun tips up and the hand strokes the ejector, the
# gun comes level, the rounds go in (one sub-step each between load0 and
# load1), the hand swings the cylinder home and goes back to the foregrip.
const RK := {"latch": 0.08, "swing": 0.15, "tip": 0.22, "eject": 0.28, "level": 0.34, "load0": 0.36,
	"load1": 0.77, "close0": 0.81, "close": 0.86, "back": 0.96}

var _fcg: Node3D
var _fore: Node3D
var _crane: Node3D
var _cyl: Node3D
var _rod: Node3D
var _hand_round: Node3D          # the round in the support hand while loading
var _ch_case: Array[Node3D] = []   # per chamber: the case (its head shows at the back)
var _ch_proj: Array[Node3D] = []   # per chamber: the projectile (its nose shows at the front)
var _ch := [1, 1, 1, 1]          # per chamber: 1 loaded, 2 a spent case, 0 empty
var _top := 0                    # the chamber under the barrel
var _cyl_ang := 0.0              # the cylinder's turn, eased toward the top chamber's
var _index_t := 1.0              # seconds since the clockwork was let go
var _salvo_spin := 0.0           # a salvo spins the cylinder right round; this is what is left of the turn
var _flash_ball: MeshInstance3D
var _flash_mat: StandardMaterial3D
var _gap_smoke: GPUParticles3D
# EXTENDED MAGS: rounds held over what the four chambers take. They have no
# model of their own: once every chamber is spent, the spare goes off anyway.
var _spare: int = Main.mag_cap(MAG_SIZE) - MAG_SIZE
var _spare_add := 0              # spare rounds this reload adds
var _queue: Array[int] = []      # the chambers this reload fills, in order
var _loaded_n := 0               # how many of them are in

const DRAW_SFX := Vector3(-5.0, 0.8, 0.86)    # the draw's sound: dB, pitch from, to
# the big cases: heavier, they skip higher and settle sooner, with their own clunk
const BRASS := {"fall": 12.0, "skip": 0.02, "bounce": 0.28, "spin": 0.4, "sound": "gl_case", "db": -6.0,
	"pitch": Vector2(0.9, 1.08), "settle": 3}

func _init() -> void:
	super()
	semi = true              # ADRENALINE is damage on it, not fire rate
	_mag = Main.mag_cap(MAG_SIZE)
	_reserve = RESERVE_START
	_reload_time = RELOAD_TIME

func _prepare() -> void:
	_fire_rate = FIRE_RATE * Main.fire_rate_mult()
	_reload_time = RELOAD_TIME * Main.reload_mult()

func _holster() -> void:
	if _reloading:
		_reloading = false
		_sync_chambers()

func _melee_spark(hit: Dictionary) -> void:
	Fx.impact(get_tree().current_scene, hit.position, hit.normal, Color(1.0, 0.8, 0.5), 0.8)

# Its smoke: the base's curl with its own count, life, drift, size and speed.
func _puff(tex: Texture2D, amount: int, life: float, dir: Vector3, s0: float, s1: float, v0: float, v1: float) -> GPUParticles3D:
	return _smoke_emitter(tex, {amount = amount, lifetime = life, explosiveness = 0.9}, {
		direction = dir, spread = 30.0, initial_velocity_min = v0, initial_velocity_max = v1,
		gravity = Vector3(0.0, 0.4, 0.0), damping_min = 2.0, damping_max = 3.5, scale_min = s0, scale_max = s1,
	}, 0.35, Color(0.72, 0.7, 0.68, 0.38))

static var _tex: Dictionary = {}
func _textures() -> Dictionary:
	if _tex.is_empty():
		_tex = {"steel": Tex.gunmetal(971), "grip": Tex.stipple(972, 1.0), "poly": Tex.stipple(973, 0.25),
			"puff": Tex.puff()}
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

func _teeth_z(parent: Node3D, mat: Material, y: float, z0: float, count: int, step: float) -> void:
	for i in count:
		_part_on(parent, mat, Vector3(0.034, 0.006, 0.011), Vector3(0.0, y, z0 + float(i) * step))

# The round materials, shared by the chambers, the hand and the flying case.
var _rm := {}
func _round_mats() -> Dictionary:
	if _rm.is_empty():
		_rm = {
			"case": _tmat("steel", Color(0.62, 0.58, 0.46), 40.0, 0.5, 0.7, 0.4),   # anodised aluminium
			"head": _tmat("steel", Color(0.82, 0.66, 0.36), 40.0, 0.35, 0.9, 0.4),
			"band": _plain(Color(0.66, 0.36, 0.2), 0.35, 0.9),
			"body": _tmat("steel", Color(0.24, 0.27, 0.17), 40.0, 0.55, 0.3, 0.4),   # olive drab
			"he": _plain(Color(0.78, 0.66, 0.12), 0.5),
			"fuze": _plain(Color(0.12, 0.12, 0.12), 0.4, 0.6),
		}
	return _rm

# A 40 mm round, its case head at the node and its nose down -z. The case and
# the projectile are separate children (a fired chamber keeps only the case).
func _build_round(parent: Node3D) -> Array:
	var m := _round_mats()
	var case := Node3D.new()
	parent.add_child(case)
	_cyl_on(case, m["case"], 0.0212, 0.046, Vector3(0.0, 0.0, -0.025), Vector3(90, 0, 0), 18)
	_cyl_on(case, m["head"], 0.0228, 0.005, Vector3(0.0, 0.0, -0.0025), Vector3(90, 0, 0), 18)
	_cyl_on(case, m["head"], 0.0045, 0.002, Vector3(0.0, 0.0, 0.0005), Vector3(90, 0, 0), 10)   # primer
	var proj := Node3D.new()
	parent.add_child(proj)
	_cyl_on(proj, m["band"], 0.0214, 0.006, Vector3(0.0, 0.0, -0.05), Vector3(90, 0, 0), 18)
	_cyl_on(proj, m["body"], 0.0206, 0.022, Vector3(0.0, 0.0, -0.064), Vector3(90, 0, 0), 18)
	_cyl_on(proj, m["he"], 0.0208, 0.006, Vector3(0.0, 0.0, -0.072), Vector3(90, 0, 0), 18)
	var nose := MeshInstance3D.new()
	var sm := SphereMesh.new()
	Build.props(sm, {radius = 0.0206, height = 0.0412, radial_segments = 18, rings = 8, material = m["body"]})
	Build.props(nose, {mesh = sm, position = Vector3(0.0, 0.0, -0.075), scale = Vector3(1.0, 1.0, 1.15)})
	proj.add_child(nose)
	_cyl_on(proj, m["fuze"], 0.0065, 0.008, Vector3(0.0, 0.0, -0.0985), Vector3(90, 0, 0), 10)
	return [case, proj]

func _build_viewmodel() -> void:
	_rig = Node3D.new()
	add_child(_rig)
	_wrist = Node3D.new()
	_wrist.position = PIVOT
	_rig.add_child(_wrist)
	_gun = Node3D.new()
	_gun.position = -PIVOT
	_wrist.add_child(_gun)
	var anod := _tmat("steel", Color(0.17, 0.175, 0.18), 22.0, 0.48, 0.55, 0.6)
	var cylm := _tmat("steel", Color(0.21, 0.215, 0.225), 24.0, 0.4, 0.75, 0.6)
	var steel := _tmat("steel", Color(0.24, 0.245, 0.26), 26.0, 0.32, 0.88, 0.6)
	var bright := _tmat("steel", Color(0.46, 0.47, 0.49), 30.0, 0.3, 0.9, 0.5)
	var poly := _tmat("poly", Color(0.075, 0.075, 0.08), 30.0, 0.66, 0.05, 0.8)
	var grip := _tmat("grip", Color(0.085, 0.083, 0.08), 34.0, 0.9, 0.0, 1.4)
	var fde := _tmat("poly", Color(0.36, 0.3, 0.2), 30.0, 0.7, 0.0, 0.9)           # flat dark earth furniture
	var fde_grip := _tmat("grip", Color(0.34, 0.28, 0.19), 34.0, 0.88, 0.0, 1.2)
	var black := _plain(Color(0.03, 0.03, 0.035), 0.85)
	var rubber := _plain(Color(0.035, 0.035, 0.04), 0.95)
	var bore := _plain(Color(0.01, 0.01, 0.01), 1.0)
	var glass := Build.mat({
		transparency = BaseMaterial3D.TRANSPARENCY_ALPHA, albedo_color = Color(0.5, 0.75, 0.85, 0.12),
		roughness = 0.04, metallic = 0.3,
	})

	# ===== the barrel: short and fat, rifled, crowned =====
	_cyl_on(_gun, anod, 0.034, 0.34, Vector3(0.0, BORE.y, -0.3), Vector3(90, 0, 0), 24)
	_cyl_on(_gun, bore, 0.0245, 0.05, Vector3(0.0, BORE.y, -0.452), Vector3(90, 0, 0), 20)
	for i in 6:                                                                   # the lands, catching a little light
		var th := TAU * float(i) / 6.0
		_part_on(_gun, cylm, Vector3(0.004, 0.003, 0.048), Vector3(cos(th) * 0.023, BORE.y + sin(th) * 0.023, -0.452), Vector3(0, 0, rad_to_deg(th) + 90.0))
	_torus_on(_gun, steel, 0.026, 0.036, Vector3(0.0, BORE.y, -0.47), Vector3(90, 0, 0), 32)
	_torus_on(_gun, anod, 0.031, 0.038, Vector3(0.0, BORE.y, -0.43), Vector3(90, 0, 0), 32)
	# ===== the front frame: a quad rail round the barrel's back half =====
	_chamfered(_gun, anod, Vector3(0.092, 0.088, 0.23), Vector3(0.0, 0.079, -0.25), 0.012)

	for sx in [-1.0, 1.0]:
		for i in 6:
			_part_on(_gun, steel, Vector3(0.006, 0.026, 0.011), Vector3(sx * 0.049, 0.079, -0.33 + float(i) * 0.03))   # side rails
		for i in 4:
			_part_on(_gun, black, Vector3(0.003, 0.012, 0.03), Vector3(sx * 0.0465, 0.048, -0.31 + float(i) * 0.045))   # vents
	_part_on(_gun, steel, Vector3(0.03, 0.006, 0.12), Vector3(0.0, 0.033, -0.28))      # bottom rail, under the foregrip
	_part_on(_gun, anod, Vector3(0.016, 0.08, 0.016), Vector3(-0.035, -0.005, -0.134))   # the crane's front lug
	_torus_on(_gun, steel, 0.006, 0.009, Vector3(0.047, 0.05, -0.15), Vector3(0, 0, 90))   # sling cup
	# ===== the top strap and its rail, over the cylinder to the rear frame =====
	_part_on(_gun, anod, Vector3(0.036, 0.018, 0.16), Vector3(0.0, 0.114, -0.06))
	_part_on(_gun, anod, Vector3(0.03, 0.01, 0.48), Vector3(0.0, 0.127, -0.12))
	_teeth_z(_gun, steel, 0.135, -0.355, 21, 0.022)
	# ===== the rear frame: a broad upper with the recoil shield, a narrower lower =====
	_chamfered(_gun, anod, Vector3(0.1, 0.085, 0.13), Vector3(0.0, 0.0825, 0.065), 0.01)
	_part_on(_gun, anod, Vector3(0.062, 0.05, 0.13), Vector3(0.0, 0.015, 0.065))
	_part_on(_gun, anod, Vector3(0.016, 0.04, 0.02), Vector3(-0.035, -0.025, 0.012))    # the crane's rear lug
	_part_on(_gun, cylm, Vector3(0.09, 0.075, 0.004), Vector3(0.0, 0.07, 0.0))          # the recoil shield
	_part_on(_gun, bore, Vector3(0.006, 0.006, 0.004), Vector3(0.0, BORE.y, 0.0005))   # the firing pin hole
	_part_on(_gun, bright, Vector3(0.012, 0.018, 0.02), Vector3(-0.052, 0.07, 0.03))   # the cylinder latch (L)
	_part_on(_gun, black, Vector3(0.002, 0.05, 0.002), Vector3(-0.0505, 0.08, 0.1))
	_part_on(_gun, black, Vector3(0.002, 0.002, 0.11), Vector3(0.0505, 0.06, 0.065))
	for pz in [0.04, 0.1]:
		_cyl_on(_gun, bright, 0.004, 0.066, Vector3(0.0, 0.015, pz), Vector3(0, 0, 90), 10)
	_part_on(_gun, bright, Vector3(0.002, 0.016, 0.05), Vector3(0.0505, 0.09, 0.07))    # data plate (R)
	# ===== the crane and the cylinder =====
	_crane = Node3D.new()
	_crane.position = CRANE
	_gun.add_child(_crane)
	_cyl_on(_crane, steel, 0.006, 0.135, Vector3.ZERO, Vector3(90, 0, 0), 12)          # hinge pin
	var arm := CYL - CRANE
	for az in [-0.064, 0.064]:
		_part_on(_crane, steel, Vector3(0.014, arm.length(), 0.008), Vector3(arm.x * 0.5, arm.y * 0.5, az),
			Vector3(0, 0, rad_to_deg(atan2(-arm.x, arm.y))))
	_cyl = Node3D.new()
	_cyl.position = CYL - CRANE
	_crane.add_child(_cyl)
	_cyl_on(_cyl, cylm, CYL_R, CYL_LEN, Vector3.ZERO, Vector3(90, 0, 0), 32)
	_torus_on(_cyl, cylm, CYL_R - 0.006, CYL_R + 0.001, Vector3(0.0, 0.0, -CYL_LEN * 0.5), Vector3(90, 0, 0), 32)   # bevelled front edge
	for k in 4:
		var a := PI * 0.5 + PI * 0.5 * float(k)
		var fa := a + PI * 0.25
		_part_on(_cyl, black, Vector3(0.016, 0.006, CYL_LEN * 0.8), Vector3(cos(fa) * (CYL_R - 0.001), sin(fa) * (CYL_R - 0.001), 0.0),
			Vector3(0, 0, rad_to_deg(fa) + 90.0))                                   # flutes
		# each chamber: its mouth at the front (dark when empty, the olive nose of
		# the round when loaded) and at the back the case head, if there is one
		var cp := Vector3(cos(a) * R_CH, sin(a) * R_CH, 0.0)
		_torus_on(_cyl, steel, 0.0215, 0.0255, cp + Vector3(0.0, 0.0, -CYL_LEN * 0.5 - 0.001), Vector3(90, 0, 0), 24)
		_cyl_on(_cyl, bore, 0.0215, 0.0012, cp + Vector3(0.0, 0.0, -CYL_LEN * 0.5 - 0.0006), Vector3(90, 0, 0), 20)
		_cyl_on(_cyl, bore, 0.0215, 0.0012, cp + Vector3(0.0, 0.0, CYL_LEN * 0.5 + 0.0006), Vector3(90, 0, 0), 20)
		var nose := Node3D.new()
		nose.position = cp + Vector3(0.0, 0.0, -CYL_LEN * 0.5 - 0.0012)
		_cyl.add_child(nose)
		var nm := MeshInstance3D.new()
		var sm := SphereMesh.new()
		Build.props(sm, {
			radius = 0.0195, height = 0.039, radial_segments = 18, rings = 8, material = _round_mats()["body"],
		})
		nm.mesh = sm
		nm.scale = Vector3(1.0, 1.0, 0.42)
		nose.add_child(nm)
		_cyl_on(nose, _round_mats()["fuze"], 0.006, 0.005, Vector3(0.0, 0.0, -0.008), Vector3(90, 0, 0), 10)
		var head := Node3D.new()
		head.position = cp + Vector3(0.0, 0.0, CYL_LEN * 0.5 + 0.0012)
		_cyl.add_child(head)
		_cyl_on(head, _round_mats()["head"], 0.0228, 0.004, Vector3(0.0, 0.0, 0.002), Vector3(90, 0, 0), 18)
		_cyl_on(head, _round_mats()["case"], 0.0045, 0.002, Vector3(0.0, 0.0, 0.0045), Vector3(90, 0, 0), 10)   # primer
		_ch_case.append(head)
		_ch_proj.append(nose)
	_part_on(_cyl, bright, Vector3(0.03, 0.03, 0.004), Vector3(0.0, 0.0, CYL_LEN * 0.5 + 0.001), Vector3(0, 0, 45))   # ejector star
	_rod = Node3D.new()
	_cyl.add_child(_rod)
	_cyl_on(_rod, steel, 0.0055, 0.05, Vector3(0.0, 0.0, -CYL_LEN * 0.5 - 0.015), Vector3(90, 0, 0), 12)
	_cyl_on(_rod, grip, 0.009, 0.014, Vector3(0.0, 0.0, -CYL_LEN * 0.5 - 0.04), Vector3(90, 0, 0), 14)   # its knurled head
	# ===== the reflex sight: an open hood, an angled window, a ranging chevron =====
	var sz := -0.035
	_part_on(_gun, anod, Vector3(0.042, 0.01, 0.07), Vector3(0.0, 0.145, sz + 0.01))
	_part_on(_gun, steel, Vector3(0.012, 0.012, 0.024), Vector3(0.026, 0.142, sz + 0.02))   # clamp knob
	for sx in [-1.0, 1.0]:
		_part_on(_gun, anod, Vector3(0.006, 0.05, 0.016), Vector3(sx * 0.025, 0.172, sz + 0.012))
	_part_on(_gun, anod, Vector3(0.056, 0.008, 0.02), Vector3(0.0, 0.2, sz + 0.012))
	_part_on(_gun, anod, Vector3(0.03, 0.008, 0.03), Vector3(0.0, 0.149, sz + 0.035))      # emitter housing, low under the sight line
	_part_on(_gun, glass, Vector3(0.044, 0.048, 0.002), Vector3(0.0, 0.174, sz + 0.012), Vector3(-8, 0, 0))
	var ret := _glow(Color(1.0, 0.55, 0.12), 10.0)
	for sx in [-1.0, 1.0]:
		_part_on(_gun, ret, Vector3(0.0045, 0.0007, 0.0005), Vector3(sx * 0.0016, SIGHT - 0.0016, sz), Vector3(0, 0, -sx * 45.0))
	for k in 3:
		var w := 0.003 - float(k) * 0.0006
		_part_on(_gun, ret, Vector3(w, 0.0005, 0.0005), Vector3(0.0, SIGHT - 0.0055 - float(k) * 0.0037, sz))
	# ===== the foregrip, on the rifle's frame, moved =====
	_fore = Node3D.new()
	_fore.position = FORE
	_gun.add_child(_fore)
	_afg = Node3D.new()
	_afg.position = Vector3(0.0, 0.054, -0.345)
	_afg.rotation.x = deg_to_rad(22.0)
	_fore.add_child(_afg)
	_part_on(_afg, fde, Vector3(0.03, 0.085, 0.036), Vector3(0.0, -0.042, 0.0))
	_part_on(_afg, fde_grip, Vector3(0.032, 0.06, 0.004), Vector3(0.0, -0.045, -0.0185))
	_part_on(_afg, fde, Vector3(0.034, 0.012, 0.05), Vector3(0.0, -0.004, 0.012))
	# ===== the trigger group, on the rifle's frame, moved =====
	_fcg = Node3D.new()
	_fcg.position = FCG
	_gun.add_child(_fcg)
	_part_on(_fcg, anod, Vector3(0.016, 0.006, 0.095), Vector3(0.0, -0.062, 0.035))
	_part_on(_fcg, anod, Vector3(0.016, 0.04, 0.006), Vector3(0.0, -0.044, -0.012))
	_part_on(_fcg, anod, Vector3(0.016, 0.03, 0.006), Vector3(0.0, -0.048, 0.082))
	_cyl_on(_fcg, steel, 0.008, 0.02, Vector3(-0.036, 0.012, 0.09), Vector3(0, 0, 90))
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
	# ===== the collapsible stock =====
	_cyl_on(_gun, anod, 0.02, 0.2, Vector3(0.0, 0.08, 0.23), Vector3(90, 0, 0))
	_chamfered(_gun, fde, Vector3(0.054, 0.1, 0.15), Vector3(0.0, 0.055, 0.33), 0.01)
	_part_on(_gun, fde, Vector3(0.06, 0.03, 0.11), Vector3(0.0, 0.118, 0.33))            # cheek riser
	_part_on(_gun, fde, Vector3(0.014, 0.06, 0.1), Vector3(0.0, -0.0, 0.34))
	_part_on(_gun, steel, Vector3(0.01, 0.02, 0.04), Vector3(0.0, 0.0, 0.29))
	_part_on(_gun, rubber, Vector3(0.06, 0.13, 0.024), Vector3(0.0, 0.055, 0.418))        # recoil pad
	_torus_on(_gun, steel, 0.006, 0.009, Vector3(-0.028, 0.02, 0.38), Vector3(0, 0, 90))
	# the round the support hand carries while it loads
	_hand_round = Node3D.new()
	_gun.add_child(_hand_round)
	_build_round(_hand_round)
	_hand_round.visible = false
	_build_hands()
	_sync_chambers(true)

# ------------------------------------------------------------------ hands ----
# The shared gloved hands, laid out as on the rifle: its trigger group and its
# foregrip, each moved to where this gun carries them.

const GRIP_C := Vector2(0.0, 0.0)
const GRIP_H := Vector2(0.0225, 0.025)
const GRIP_K := 0.007
const AFG_H := Vector2(0.015, 0.018)
const AFG_K := 0.01
const SUP_FORE := Vector3(-0.55, -0.55, 0.63)
const CUP_O := Vector3(0.0, 0.0123, -0.362)
const CUP_AXIS := Vector3(0.0, 0.927, 0.375)

func _build_hands() -> void:
	var h := Hands.new("launcher")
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
	_fore.add_child(_support)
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

# The support hand closed on something, as a motion of the whole hand in gun
# space, so it can be chained with the crane's swing.
func _hold(at: Vector3, axis: Vector3, fore: Vector3) -> Transform3D:
	var tf := Transform3D(Basis.IDENTITY, FORE)
	return tf * _grip_at(at - FORE, axis, fore) * tf.affine_inverse()

func _crane_xf(k: float) -> Transform3D:
	var b := Basis(Vector3.BACK, CRANE_OPEN * k)
	return Transform3D(b, CRANE - b * CRANE)

# ------------------------------------------------------------------ chambers --

# Make the chambers agree with the count in the gun (after a restore, a salvo,
# or a reload cut short): that many loaded, from the top round on.
func _sync_chambers(force := false) -> void:
	var n := 0
	for s in _ch:
		if int(s) == 1:
			n += 1
	if n + _spare != _mag or force:
		var want := mini(_mag, 4)
		_spare = _mag - want
		for k in 4:
			var idx := (_top + k) % 4
			_ch[idx] = 1 if k < want else (2 if int(_ch[idx]) != 0 else 0)
	_show_chambers()

func _show_chambers() -> void:
	for k in 4:
		_ch_case[k].visible = int(_ch[k]) != 0
		_ch_proj[k].visible = int(_ch[k]) == 1

func _next_loaded(from: int) -> int:
	for k in range(1, 5):
		var idx := (from + k) % 4
		if int(_ch[idx]) == 1:
			return idx
	return from

# The cylinder angle with chamber `idx` up under the barrel (turning one way, on).
func _angle_for(idx: int) -> float:
	var target := -PI * 0.5 * float(idx)
	while target > _cyl_ang + 0.01:
		target -= TAU
	return target

# ------------------------------------------------------------------ effects --

func _build_fx() -> void:
	var t := _textures()
	_flash_root = Node3D.new()
	_flash_root.position = MUZZLE
	_gun.add_child(_flash_root)
	_flash_mat = Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		blend_mode = BaseMaterial3D.BLEND_MODE_ADD, albedo_texture = t["puff"],
		albedo_color = Color(1.0, 0.62, 0.3, 0.9), billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED,
		cull_mode = BaseMaterial3D.CULL_DISABLED,
	})
	_flash_ball = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.3, 0.3)
	q.material = _flash_mat
	Build.props(_flash_ball, {
		mesh = q, position = Vector3(0.0, 0.0, -0.06),
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
	})
	_flash_root.add_child(_flash_ball)
	_flash_light = OmniLight3D.new()
	Build.props(_flash_light, {light_color = Color(1.0, 0.66, 0.36), omni_range = 9.0, light_energy = 0.0})
	_flash_root.add_child(_flash_light)
	_smoke = _puff(t["puff"], 12, 1.4, Vector3(0.0, 0.3, -1.0), 0.07, 0.18, 0.6, 1.6)
	_flash_root.add_child(_smoke)
	_gap_smoke = _puff(t["puff"], 6, 0.9, Vector3(1.0, 0.4, 0.0), 0.03, 0.07, 0.4, 0.9)
	(_gap_smoke.process_material as ParticleProcessMaterial).spread = 180.0
	_gap_smoke.position = Vector3(0.0, BORE.y, -0.128)
	_gun.add_child(_gap_smoke)
	_set_flash(false)
	# the spent 40 mm cases, pooled
	var cm := CylinderMesh.new()
	Build.props(cm, {
		top_radius = 0.0212, bottom_radius = 0.0212, height = 0.046, radial_segments = 14, rings = 1,
		material = _round_mats()["case"],
	})
	for i in CASINGS:
		var c := MeshInstance3D.new()
		Build.props(c, {mesh = cm, visible = false, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
		_fx.add_child(c)
		var head := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		Build.props(hm, {
			top_radius = 0.0228, bottom_radius = 0.0228, height = 0.005, radial_segments = 14, rings = 1,
			material = _round_mats()["head"],
		})
		head.mesh = hm
		head.position = Vector3(0.0, -0.0235, 0.0)
		c.add_child(head)
		_cases.append(c)
		_case_v.append(Vector3.ZERO)
		_case_w.append(Vector3.ZERO)
		_case_life.append(0.0)
		_case_bounce.append(0)

func _set_flash(on: bool) -> void:
	_flash_ball.visible = on
	if not on:
		_flash_light.light_energy = 0.0

func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	add_child(_hud_layer)
	_ammo_label = Hud.ammo(_hud_layer, "GRENADE LAUNCHER", Main.mag_cap(MAG_SIZE))

# ------------------------------------------------------------------- tick ----

func _physics_process(delta: float) -> void:
	_update_cases(delta)
	if not active:
		return
	_cooldown = maxf(0.0, _cooldown - delta)
	_buffer = maxf(0.0, _buffer - delta)
	_draw_t = minf(_draw_t + delta, DRAW_TIME)
	_since_shot += delta
	_index_t += delta
	if not _reloading:
		_sync_chambers()
	if _reloading:
		_reload_t += delta
		_reload_events()
		if _reload_t >= _reload_time:
			_finish_reload()
	if Input.is_action_just_pressed("reload"):
		_start_reload()
	var can_fire := not _reloading and _draw_t >= DRAW_READY
	# the salvo: middle-click dumps the whole cylinder in one spread-blast
	if Input.is_action_just_pressed("altfire") and _cooldown <= 0.0 and can_fire and _mag > 0:
		_salvo()
	else:
		if Input.is_action_just_pressed("fire"):
			_buffer = BUFFER
		if _buffer > 0.0 and _cooldown <= 0.0 and can_fire:
			_buffer = 0.0
			if _mag > 0:
				_fire()
			else:
				Sfx.play_2d(self, "dry_fire", -3.0, randf_range(0.7, 0.76))
				if _reserve > 0:
					_start_reload()
	var want_aim := Input.is_action_pressed("aim") and not _reloading and _draw_t >= DRAW_READY
	_aim_toward(want_aim, delta)
	_animate(delta)
	_update_ammo()
	if _flash_t > 0.0:
		_flash_t -= delta
		var f := clampf(_flash_t / 0.07, 0.0, 1.0)
		_flash_ball.scale = Vector3.ONE * (0.5 + 0.8 * (1.0 - f)) * randf_range(0.9, 1.1)
		_flash_mat.albedo_color = Color(1.0, 0.62, 0.3, 0.9 * f)
		_flash_light.light_energy = 9.0 * f
		if _flash_t <= 0.0:
			_set_flash(false)

# How the gun moves with you (the base's _carry reads it): the recoil pivot,
# the landing dip [pitch, push], the lag behind your aim [gain, limit, follow]
# and how much of it is left aimed, the stride bob [x, y, roll] and how much
# aimed, the stride's rate [base, per m/s], breathing [rate; height, pitch],
# the sprint carry [in, out; pose] and the pose it is drawn up from.
const FEEL := {
	"wrist": PIVOT, "land": Vector2(3.0, 0.3), "sway": Vector3(0.014, 0.12, 6.5), "sway_aim": 0.3,
	"bob": Vector3(0.01, 0.012, 0.024), "bob_aim": 0.25, "stride": Vector2(2.9, 0.7),
	"breath_rate": 0.0015, "breath": Vector2(0.002, 0.004), "sprint_rate": Vector2(7.0, 14.0),
	"sprint_pos": Vector3(-0.045, -0.035, 0.03), "sprint_rot": Vector3(-0.35, 0.38, 0.3),
	"draw_pos": Vector3(0.0, -0.28, 0.06), "draw_rot": Vector3(-0.9, 0.0, 0.5),
}

func _animate(delta: float) -> void:
	# the gun moving with you (base: _carry): [sway, bob and breath, the carry and the draw]
	var c := _carry(delta)

	# ---- the cylinder: the clockwork turning the next round up after a shot ----
	var target := _angle_for(_top)
	if not _reloading:
		var k := smoothstep(0.06, 0.18, _index_t)
		_cyl_ang = lerpf(_cyl_ang, target, k) if _index_t < 0.18 else target
	# ---- the reload ----
	var r := _reload_pose()
	var side_k: float = r[0]
	var tip_k: float = r[1]
	var load_k: float = r[2]
	var hand: Transform3D = r[3]
	_crane.rotation.z = CRANE_OPEN * float(r[4])
	_rod.position.z = float(r[5]) * 0.03
	var hr: Transform3D = r[6]
	_hand_round.visible = bool(r[7])
	_hand_round.transform = hr
	_salvo_spin = maxf(0.0, _salvo_spin - delta * TAU * 3.0)
	_cyl.rotation.z = _cyl_ang + _salvo_spin
	_support.transform = Transform3D(Basis.IDENTITY, -FORE) * hand * Transform3D(Basis.IDENTITY, FORE)

	var rp: Vector3 = c[0] + c[2]
	var rr: Vector3 = c[1] + c[3]
	var rb := Basis.from_euler(rr)
	var carry := Transform3D(rb, rp + PIVOT - rb * PIVOT)
	var tb := Basis.from_euler(Vector3(0.12, 0.3, -0.55) * side_k + Vector3(0.75, 0.2, -0.25) * tip_k
		+ Vector3(-0.2, 0.3, -0.3) * load_k)
	var load := Transform3D(tb, Vector3(-0.14, 0.11, 0.04) * side_k + Vector3(-0.12, 0.02, 0.0) * tip_k
		+ Vector3(-0.12, 0.07, -0.03) * load_k + CYL - tb * CYL)
	_rig.transform = carry * load
	var trig := Input.is_action_pressed("fire") and not _reloading or _since_shot < 0.08
	_trigger.rotation.x = lerpf(_trigger.rotation.x, -0.3 if trig else 0.0, 1.0 - exp(-40.0 * delta))

# Where the reload is: the cants (side up, muzzle up, the back of the cylinder
# to you), the support hand as a motion in gun space, the crane's swing, the
# ejector's stroke, the round in the hand and whether it shows.
func _reload_pose() -> Array:
	if not _reloading:
		return [0.0, 0.0, 0.0, Transform3D.IDENTITY, 0.0, 0.0, Transform3D.IDENTITY, false]
	var u := clampf(_reload_t / _reload_time, 0.0, 1.0)
	var latch: float = RK["latch"]
	var swing: float = RK["swing"]
	var tip: float = RK["tip"]
	var eject: float = RK["eject"]
	var level: float = RK["level"]
	var load0: float = RK["load0"]
	var load1: float = RK["load1"]
	var close0: float = RK["close0"]
	var close: float = RK["close"]
	var back: float = RK["back"]
	# the hand on the cylinder's flank, its grip running along the cylinder
	var h_cyl := _hold(CYL + Vector3(-CYL_R - 0.008, -0.01, 0.0), Vector3.FORWARD, Vector3(-0.55, -0.65, 0.5))
	var h_out := _crane_xf(1.0) * h_cyl
	var cyl_out := _crane_xf(1.0) * Transform3D(Basis.IDENTITY, CYL)        # the swung-out cylinder's centre
	var rod_tip := cyl_out * Vector3(0.0, 0.0, -CYL_LEN * 0.5 - 0.045)
	var h_rod := _hold(rod_tip + Vector3(0.0, 0.0, -0.012), Vector3.FORWARD, Vector3(-0.4, -0.8, 0.35))
	var h_low := Transform3D(Basis(Vector3.FORWARD, 0.5), Vector3(-0.08, -0.3, 0.14)) * h_out
	var hand := Transform3D.IDENTITY
	var crane := 0.0
	var rod := 0.0
	var rnd := Transform3D.IDENTITY
	var shown := false
	if u < latch:
		hand = Transform3D.IDENTITY.interpolate_with(h_cyl, smoothstep(0.0, latch, u))
	elif u < swing:
		crane = smoothstep(latch, swing, u)
		hand = _crane_xf(crane) * h_cyl
	elif u < tip:
		crane = 1.0
		hand = h_out.interpolate_with(h_rod, smoothstep(swing, tip, u))
	elif u < eject:
		crane = 1.0
		var k := smoothstep(tip, eject, u)
		rod = sin(k * PI)                                    # stroked in, sprung back
		hand = h_rod.interpolate_with(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.03)) * h_rod, sin(k * PI))
	elif u < load0:
		crane = 1.0
		hand = h_rod.interpolate_with(h_low, smoothstep(eject, load0, u))
	elif u < load1:
		crane = 1.0
		var n := maxi(1, _queue.size())
		var sub := (u - load0) / (load1 - load0) * float(n)
		var i := mini(int(sub), n - 1)
		var f := sub - float(i)
		# this round's chamber, turned up to the top of the swung-out cylinder
		var ch_at := cyl_out * Vector3(0.0, R_CH, CYL_LEN * 0.5)      # the top chamber's mouth, at the back
		var axis := (cyl_out.basis * Vector3.BACK).normalized()
		var seated := Transform3D(cyl_out.basis, ch_at)
		var behind := Transform3D(cyl_out.basis, ch_at + axis * 0.11)
		var below := Transform3D(cyl_out.basis * Basis(Vector3.RIGHT, 0.6), ch_at + Vector3(-0.06, -0.24, 0.16))
		var grip_on := Vector3(0.0, 0.0, 0.03)                       # the hand round the case, behind the head
		if f < 0.42:
			rnd = below.interpolate_with(behind, smoothstep(0.0, 0.42, f))
		elif f < 0.75:
			rnd = behind.interpolate_with(seated, smoothstep(0.42, 0.75, f))
		else:
			rnd = seated
		shown = f < 0.75 and i < _queue.size()
		var rp := rnd * grip_on
		var h_round := _hold(rp, rnd.basis * Vector3.FORWARD, Vector3(-0.45, -0.7, 0.55))
		if f < 0.75:
			hand = h_round
		else:
			hand = h_round.interpolate_with(h_low, smoothstep(0.75, 1.0, f))
		if i == 0 and f < 0.42:
			hand = h_low.interpolate_with(h_round, smoothstep(0.0, 0.42, f))
	elif u < close0:
		crane = 1.0
		hand = h_low.interpolate_with(h_out, smoothstep(load1, close0, u))
	elif u < close:
		var k := smoothstep(close0, close, u)
		crane = 1.0 - k * k
		hand = _crane_xf(crane) * h_cyl
	else:
		hand = h_cyl.interpolate_with(Transform3D.IDENTITY, smoothstep(close, back, u))
	var side_k := smoothstep(0.0, latch, u) * (1.0 - smoothstep(swing, tip, u)) \
		+ smoothstep(load1, close0, u) * (1.0 - smoothstep(close, back, u))
	var tip_k := smoothstep(swing, tip, u) * (1.0 - smoothstep(eject, level, u))
	var load_k := smoothstep(eject, level, u) * (1.0 - smoothstep(load1, close0, u))
	return [side_k, tip_k, load_k, hand, crane, rod, rnd, shown]

# The reload's events, each once: the latch and swing, the cases dumped, each
# round home (its chamber filled and the cylinder turned to the next), the
# cylinder shut.
func _reload_events() -> void:
	var u := _reload_t / _reload_time
	if u >= float(RK["latch"]) and not (_reload_sfx & 1):
		_reload_sfx |= 1
		Sfx.play_2d(self, "gl_open", -2.0, randf_range(0.96, 1.04))
	if u >= float(RK["tip"]) + 0.02 and not (_reload_sfx & 2):
		_reload_sfx |= 2
		Sfx.play_2d(self, "gl_eject", -2.0, randf_range(0.96, 1.04))
		var cyl_xf := _crane_xf(1.0) * Transform3D(Basis(Vector3.BACK, _cyl_ang), CYL)
		for k in 4:
			if int(_ch[k]) == 2:
				_ch[k] = 0
				var a := PI * 0.5 + PI * 0.5 * float(k)
				_eject_case(cyl_xf * Vector3(cos(a) * R_CH, sin(a) * R_CH, CYL_LEN * 0.5 + 0.02), cyl_xf.basis)
		_show_chambers()
	var load0: float = RK["load0"]
	var load1: float = RK["load1"]
	var n := _queue.size()
	if n > 0 and u >= load0 and u < load1 + 0.01:
		var sub := (u - load0) / (load1 - load0) * float(n)
		var i := mini(int(sub), n - 1)
		var f := sub - float(i)
		# turn the next chamber up while the hand is down fetching the round
		var want := _angle_for(_queue[i])
		_cyl_ang = lerpf(_cyl_ang, want, smoothstep(0.0, 0.35, f)) if f < 0.35 else want
		var done := i + (1 if f >= 0.72 else 0)
		if done > _loaded_n:
			while _loaded_n < done:
				_ch[_queue[_loaded_n]] = 1
				_loaded_n += 1
			_show_chambers()
			Sfx.play_2d(self, "gl_load", -3.0, randf_range(0.95, 1.05))
			_rpv += 0.8
	if u >= float(RK["close"]) - 0.01 and not (_reload_sfx & 4):
		_reload_sfx |= 4
		Sfx.play_2d(self, "gl_close", -1.0, randf_range(0.96, 1.04))
		_rpv += 2.6
		_rrv -= 1.2
		_top = _next_loaded((_top + 3) % 4) if int(_ch[_top]) != 1 else _top
		_cyl_ang = _angle_for(_top)

# ---------------------------------------------------------------- casings --

func _eject_case(at: Vector3, b: Basis) -> void:
	var i := _case_idx
	_case_idx = (_case_idx + 1) % _cases.size()
	var c := _cases[i]
	var g := _gun.global_transform
	c.global_transform = Transform3D(g.basis * b * Basis(Vector3.RIGHT, PI * 0.5), g * at)
	var pv := (_player as CharacterBody3D).velocity if _player is CharacterBody3D else Vector3.ZERO
	_case_v[i] = g.basis * (b * Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3), randf_range(0.6, 1.0))) \
		+ Vector3(0.0, -0.5, 0.0) + pv * 0.85
	_case_w[i] = Vector3(randf_range(-12.0, 12.0), randf_range(-8.0, 8.0), randf_range(-12.0, 12.0))
	_case_life[i] = 3.0
	_case_bounce[i] = 0
	c.visible = true

# ------------------------------------------------------------------ firing --

# SALVO: fire every grenade in the cylinder at once, fanned out with random
# spread - an area-obliterating carpet instead of a single lob. The cylinder
# spins round under them.
func _salvo() -> void:
	var n := _mag
	_mag = 0
	_spare = 0
	_cooldown = _fire_rate * 1.6
	_since_shot = 0.0
	_update_ammo()
	var origin := _flash_root.global_position
	var fwd := -_cam.global_transform.basis.z
	var mult := _dmg_mult()   # DEATH WISH / DEATH FROM ABOVE / ADRENALINE
	for i in n:
		var spread := 0.14
		var d := (fwd + Vector3(randf_range(-spread, spread), randf_range(-spread * 0.6, spread * 0.9), randf_range(-spread, spread))).normalized()
		var g := Grenade.new()
		get_tree().current_scene.add_child(g)
		g.setup(origin, d, _player, mult * randf_range(0.9, 1.1))
	for k in 4:
		if int(_ch[k]) == 1:
			_ch[k] = 2
	_show_chambers()
	_salvo_spin = TAU                                    # it spins right round under the volley
	_index_t = 0.0
	_flash_t = 0.1
	_set_flash(true)
	_smoke.restart()
	_gap_smoke.restart()
	Sfx.play_2d(self, "gl_shot", 4.0, randf_range(0.78, 0.84))
	Sfx.play_2d(self, "gl_index", -2.0, 1.4)
	_kick(7.0, 1.5, 0.4, 0.3, 0.1)
	_rpv += 12.0
	_rbv += 2.4
	_rrv += randf_range(-2.5, 2.5)
	if _reserve > 0:
		_start_reload()

func _fire() -> void:
	var spare_shot := int(_ch[_top]) != 1 and _spare > 0   # every chamber spent: the spare goes
	if spare_shot:
		_spare -= 1
	_mag -= 1
	_cooldown = _fire_rate   # (ADRENALINE is damage on it: semi)
	_since_shot = 0.0
	_sprint_k *= 0.2
	_update_ammo()
	var origin := _flash_root.global_position
	var fwd := -_cam.global_transform.basis.z
	var mult := _dmg_mult()   # DEATH WISH / DEATH FROM ABOVE / ADRENALINE
	# RAPID ACTION III: sometimes a second grenade goes with it, free, splayed a little apart
	var shots := Main.shots_per_round()
	for s in shots:
		var splay := 0.0 if shots == 1 else (float(s) - 0.5) * 0.07
		var g := Grenade.new()
		get_tree().current_scene.add_child(g)
		g.setup(origin, fwd.rotated(Vector3.UP, splay), _player, mult)
	if not spare_shot:
		_ch[_top] = 2
	_show_chambers()
	if _mag > 0 and not spare_shot:
		_top = _next_loaded(_top)
		_index_t = 0.0
		get_tree().create_timer(0.07, false).timeout.connect(func() -> void:
			if is_instance_valid(self) and active:
				Sfx.play_2d(self, "gl_index", -6.0, randf_range(0.96, 1.04)))
	_flash_t = 0.07
	_set_flash(true)
	_flash_light.light_energy = 9.0
	_smoke.restart()
	_gap_smoke.restart()
	Sfx.play_2d(self, "gl_shot", 1.0, randf_range(0.95, 1.05))
	_kick(3.2, 0.9, 0.3, 0.2, 0.05)
	_rpv += lerpf(7.5, 4.5, _aim)
	_rbv += lerpf(1.6, 1.1, _aim)
	_rrv += randf_range(-1.4, 1.4) * (1.0 - 0.5 * _aim)
	_ryv += randf_range(-0.6, 0.6)
	if _player != null and _player.has_method("add_shake"):
		_player.add_shake(0.08)   # the thump of the launch
	if _mag == 0 and _reserve > 0:
		_start_reload()

func _start_reload() -> void:
	var cap := Main.mag_cap(MAG_SIZE)
	if _reloading or _mag >= cap or _reserve <= 0 or _draw_t < DRAW_READY:
		return
	_sync_chambers()
	# every chamber that is not loaded gets a round, as far as the reserve goes,
	# and what is left of the take tops up the spare
	_queue.clear()
	var take := mini(cap - _mag, _reserve)
	for k in range(1, 5):
		var idx := (_top + k) % 4
		if int(_ch[idx]) != 1 and _queue.size() < take:
			_queue.append(idx)
	if _queue.is_empty():
		return                           # only the spare is short: not worth swinging the cylinder out for
	_spare_add = take - _queue.size()
	_reloading = true
	_reload_t = 0.0
	_reload_time = RELOAD_TIME * Main.reload_mult()   # read now: ADRENALINE moves it
	_reload_sfx = 0
	_loaded_n = 0
	_update_ammo()

func _finish_reload() -> void:
	_reloading = false
	var take := mini(_queue.size(), _reserve)
	_mag += take
	_reserve -= take
	var sp := mini(_spare_add, _reserve)
	_spare += sp
	_mag += sp
	_reserve -= sp
	_spare_add = 0
	for i in _queue.size():
		_ch[_queue[i]] = 1 if i < take else 0
	_queue.clear()
	if int(_ch[_top]) != 1:
		_top = _next_loaded(_top)
	_cyl_ang = _angle_for(_top)
	_sync_chambers()
	_update_ammo()

func _update_ammo() -> void:
	if _ammo_label == null:
		return
	if _reloading:
		_ammo_label.text = "RELOAD %d / %d" % [_mag, _reserve]   # (the numbers live under it: a pack picked up mid-reload shows)
	else:
		_ammo_label.text = "%d / %d" % [_mag, _reserve]

# ---- recoil hooks: the view kick itself lives in the player (one model for
# every gun); each gun reports its shot with its own weight, and reads the
# shared heat back to open its cone under sustained fire ----
const BLOOM := 0.0   # how far the cone opens at full heat

# ---- melee: the player swings; this is what the swing does when it lands.
# A butt-stroke straight ahead, the same reach as the other guns. ----
const MELEE_RANGE := 3.9    # (50% up from 2.6, 2026-11-03)
const MELEE_DAMAGE := 70.0
const MELEE_SCRAP := 1   # rounds refunded per melee kill (SCRAP HARVEST)

# SCRAP HARVEST II: a melee kill puts a full magazine in the gun, free (not out
# of the reserve). Not mid-reload: the reload is already bringing one.
func _scrap_refill() -> void:
	if _reloading:
		return
	for k in 4:
		_ch[k] = 1
	_spare = Main.mag_cap(MAG_SIZE) - 4
	_mag = Main.mag_cap(MAG_SIZE)
	_show_chambers()
	_update_ammo()

