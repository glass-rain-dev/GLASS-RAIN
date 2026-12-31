extends Node3D
# The base every gun extends: the rifle (weapon.gd), pistol, smg, shotgun, lmg
# and grenadelauncher. It keeps the state they all share (camera, rig, wrist
# and the recoil springs, magazine and reserve, the reload's clock, the muzzle
# flash, tracers and spent brass) and does what they all do the same way:
# finding the camera and the player and building the gun (_ready), drawing it
# and putting it away (set_active), aiming down the sights (_aim_toward), the
# gun moving with you (_carry, shaped by the gun's FEEL), the melee swing
# (melee_strike), and the part and material helpers the viewmodels are built
# from. Each gun is its own model, its own firing and its own reload.
#
# A gun hooks in with:
#   _init (calling super() first: Godot does not chain _init on its own) to
#     set its starting load (_mag, _reserve, _reload_time);
#   _prepare (run perks, read before it is built), _built (anything built after
#     the viewmodel and effects), _holster / _drawn (what it drops or takes up
#     as it is put away or drawn), _melee_scrap, _melee_spark;
#   and the builders every gun has: _build_viewmodel, _build_fx, _build_hud,
#     _textures, _set_flash, _scrap_refill; and _update_ammo where its ammo line
#     shows more than the magazine and what is carried.
#
# The base reads these of the gun's constants by name as it is made (it cannot
# name a subclass's constants when it is compiled): DRAW_TIME, ADS_HIP_POS,
# ADS_AIM_POS, ADS_FOV, ADS_SPEED, RK_STIFF, RK_DAMP, FEEL, DRAW_SFX,
# MELEE_RANGE, MELEE_DAMAGE; and where the gun has them, MELEE_SCRAP,
# TRACER_LIFE, IMPACT_SIZE, BRASS (only what differs from the rifle's),
# CYL_SEGS and TORUS.

const Sfx = preload("res://scripts/sfx.gd")
const Fx = preload("res://scripts/fx.gd")       # shared meaty impact burst
const Tex = preload("res://scripts/tex.gd")
const Hands = preload("res://scripts/hands.gd")
const Main = preload("res://scripts/main.gd")
const Hud = preload("res://scripts/hud.gd")
const Build = preload("res://scripts/build.gd")
const Surfaces = preload("res://scripts/surfaces.gd")
const ViewFinish = preload("res://scripts/view_finish.gd")
var _finish := ViewFinish.new()
var _parts := preload("res://scripts/gun_parts.gd").new()
var _finishes := {}

# how spent brass flies and lands (the rifle's); a gun's BRASS overrides any of it
const BRASS_DEFAULT := {
	"fall": 14.0,                # gravity on a case, m/s²
	"skip": 0.006,               # lifted off what it hit by this
	"bounce": 0.32,              # speed kept off a bounce
	"spin": 0.45,                # tumble kept off a bounce
	"sound": "brass", "db": -8.0, "pitch": Vector2(0.78, 0.98),
	"rings": 2,                  # bounces that ring (each 5 dB quieter)
	"chance": 1.0,               # of a ring sounding at all (a burst lays a carpet)
	"settle": 4,                 # bounces before it lies still regardless
}

# ---- the gun's own numbers, read from its constants in _init ----
var _draw_time := 0.5
var _hip := Vector3.ZERO           # where it sits at the hip ...
var _ads_pos := Vector3.ZERO       # ... and aimed
var _ads_fov := 60.0
var _ads_speed := 12.0
var _rk := Vector2(200.0, 20.0)    # the recoil spring: stiffness, damping
var _feel: Dictionary = {}
var _draw_sfx := Vector3(-7.0, 0.9, 1.0)   # the draw's sound: dB, pitch from, to
var _melee_range := 3.0
var _reserve_cap := 0           # the most the reserve holds (a gun's RESERVE_CAP; 0: no cap)
var _melee_damage := 50.0
var semi := false              # a round a pull: ADRENALINE gives it damage, not fire rate (Main.adren_dmg)
var _melee_scrap_n := 0            # rounds a melee kill gives back (SCRAP HARVEST)
var _tracer_time := 0.04
var _impact_size := 1.1
var _brass: Dictionary = {}
var _cyl_seg := 16                 # a cylinder's sides when a part does not say
# the support hand's closed grip at rest and its forearm (CUP_O, CUP_AXIS, SUP_FORE: _grip_at)
var _cup_o := Vector3.ZERO
var _cup_axis := Vector3.UP
var _sup_fore := Vector3(-0.55, -0.55, 0.63)

# effective timings (run upgrades can shorten these; set in _prepare / the reload)
var _fire_rate := 0.1
var _reload_time := 1.0

var _cam: Camera3D
var _player: Node
var _fx: Node3D                # the gun's effects, parented in the world (tracers, brass)
var _rig: Node3D               # sway, bob, sprint carry, draw and the reload cant
var _wrist: Node3D             # the recoil spring turns this, about the shoulder or the wrist
var _gun: Node3D
var _main_arm: Node3D
var _arm_follow := Vector3.ZERO
var _index_links: Array[Node3D] = []
var _grip_thumb: Node3D
var _indexed := 0.0
var _grip_piv: Node3D
var _afg: Node3D               # an angled foregrip's frame (Y up its length)
var _magazine: Node3D          # its own node: stripped, swapped and seated by the support hand
var _top_rounds: Node3D
var _trigger: Node3D
var _support: Node3D           # the support hand: on the gun, leaves to reload
var _flash_root: Node3D
var _flash_star: MeshInstance3D
var _tongues: Array[MeshInstance3D] = []
var _tongue_mat: StandardMaterial3D
var _flash_light: OmniLight3D
var _smoke: GPUParticles3D
var _flash_t := 0.0
var _cooldown := 0.0
var _buffer := 0.0
var _draw_t := 0.0
var _breath_phase := 0.0
var _pace := 0.0
var _body_speed := Vector3.ZERO
var _follow := Vector3.ZERO
var _since_shot := 1.0
var _cycle_t := 1.0            # seconds since the last shot (drives the action)
var _burst := 0                # rounds in the current burst
var _smoked := true            # this burst's curl of smoke has been let go
var _dry_t := -1.0             # counting to a self-reload after running dry; < 0 when idle
var _mag := 0                  # rounds in the gun (a chambered one included)
var _reserve := 0
var _reloading := false
var _reload_empty := false
var _reload_t := 0.0           # seconds into the reload
var _reload_sfx := 0           # which of the reload's sounds have played (bit flags)
var _tracers: Array[MeshInstance3D] = []
var _tracer_life: Array[float] = []
var _tracer_idx := 0
var _cases: Array[MeshInstance3D] = []
var _case_v: Array[Vector3] = []
var _case_w: Array[Vector3] = []
var _case_life: Array[float] = []
var _case_bounce: Array[int] = []
var _case_idx := 0
# the recoil spring: pitch, push back into the shoulder, roll, yaw
var _rp := 0.0
var _rpv := 0.0
var _rb := 0.0
var _rbv := 0.0
var _rr := 0.0
var _rrv := 0.0
var _ry := 0.0
var _ryv := 0.0
var _sway := Vector2.ZERO
var _prev_look := Vector2.ZERO
var _look_init := false
var _bob_t := 0.0
var _sprint_k := 0.0
var _was_floor := true
var _just_landed := false      # _carry saw the feet touch down this frame
var _ammo_label               # Hud.Ammo: reads the strings written to its text
var _cam_base_fov := 76.0
const MADE_FOV := 76.0        # player.gd MADE_FOV: the view ADS_FOV and the gun's pose were made in
var _aim := 0.0
var _crosshair: Control
var active := true
var _hud_layer: CanvasLayer

func _init() -> void:
	_draw_time = get("DRAW_TIME")
	_draw_t = _draw_time
	_hip = get("ADS_HIP_POS")
	_ads_pos = get("ADS_AIM_POS")
	_ads_fov = get("ADS_FOV")
	_ads_speed = get("ADS_SPEED")
	_rk = Vector2(get("RK_STIFF"), get("RK_DAMP"))
	_feel = get("FEEL")
	_draw_sfx = get("DRAW_SFX")
	_melee_range = get("MELEE_RANGE")
	_melee_damage = get("MELEE_DAMAGE")
	_melee_scrap_n = _tune("MELEE_SCRAP", 0)
	_reserve_cap = _tune("RESERVE_CAP", 0)
	_tracer_time = _tune("TRACER_LIFE", 0.04)
	_impact_size = _tune("IMPACT_SIZE", 1.1)
	_brass = BRASS_DEFAULT.merged(_tune("BRASS", {}), true)
	_cyl_seg = _tune("CYL_SEGS", 16)
	_cup_o = _tune("CUP_O", _cup_o)
	_cup_axis = _tune("CUP_AXIS", _cup_axis)
	_sup_fore = _tune("SUP_FORE", _sup_fore)

# One of the gun's optional constants, or `fallback` when it has none.
func _tune(name: StringName, fallback: Variant) -> Variant:
	var v: Variant = get(name)
	return fallback if v == null else v

func _ready() -> void:
	var cn := get_parent()
	while cn != null and not (cn is Camera3D):
		cn = cn.get_parent()   # the player's hand sits between the gun and the camera
	_cam = cn as Camera3D
	if _cam != null:
		var own = _cam.get_parent().get("FOV")   # the player's, not the camera's, which may be mid-aim
		_cam_base_fov = float(own) if own != null else _cam.fov
		# ADS_FOV is in the view the guns were laid out for (player.gd MADE_FOV):
		# narrowed by as much as the view was, aiming zooms as much as it did and
		# the gun, squashed to match, sits at the eye as it did
		var k := tan(deg_to_rad(_cam_base_fov) * 0.5) / tan(deg_to_rad(MADE_FOV) * 0.5)
		_ads_fov = rad_to_deg(2.0 * atan(k * tan(deg_to_rad(_ads_fov) * 0.5)))
	position = _hip
	var p := get_parent()
	while p != null and not (p is CharacterBody3D):
		p = p.get_parent()
	_player = p
	_prepare()
	_fx = Node3D.new()
	var root := _player.get_parent() if _player != null else get_tree().root
	root.add_child(_fx)
	_build_viewmodel()
	_build_fx()
	_built()
	if _forearm != null:
		_upper = Hands.new("upper_arm").upper_arm(_forearm)
		_upper.visible = false
	_build_hud()
	_update_ammo()
	add_to_group("weapon")

# ---- the hooks and builders a gun fills in ----
func _prepare() -> void:
	pass

func _built() -> void:
	pass

func _holster() -> void:
	pass

func _drawn() -> void:
	pass

func _build_viewmodel() -> void:
	pass

func _build_fx() -> void:
	pass

func _build_hud() -> void:
	pass

# What you ask of the gun, and the time it gets for its reload: nothing while
# both your hands are at something else (player.gd THE MEDKIT). Every gun reads
# the trigger, the sights and the reload key through these.
func _hands_full() -> bool:
	return _player != null and _player.has_method("hands_full") and _player.hands_full()

func _tap(action: StringName) -> bool:
	return Input.is_action_just_pressed(action) and not _hands_full()

func _down(action: StringName) -> bool:
	return Input.is_action_pressed(action) and not _hands_full()

func _work(delta: float) -> float:
	return 0.0 if _hands_full() else delta

# The gun's surfaces by kind, made once a session (each gun keeps its own set).
func _textures() -> Dictionary:
	return {}

# The muzzle flash shown or put out (the star and its tongues; the light goes dark).
func _set_flash(on: bool) -> void:
	_flash_star.visible = on
	for tq in _tongues:
		tq.visible = on
	if not on:
		_flash_light.light_energy = 0.0

# The ammo line in the HUD's corner: the magazine and what is carried (a gun
# that shows more, a chambered round, a belt, writes its own).
func _update_ammo() -> void:
	if _ammo_label == null:
		return
	if _reloading:
		_ammo_label.text = "RELOAD %d / %d" % [_mag, _reserve]   # (the numbers live under it: a pack picked up mid-reload shows)
	else:
		_ammo_label.text = "%d / %d" % [_mag, _reserve]

func _scrap_refill() -> void:
	pass

# Ammo carried past the magazine, never past the gun's RESERVE_CAP (asked for
# 2026-12-09: the SMG 750, the rifle 500, the LMG 1200, the launcher 80, the
# shotgun 120; the anti-tank rifle keeps its own, 20).
func add_reserve(n: int) -> void:
	_reserve += n
	if _reserve_cap > 0:
		_reserve = mini(_reserve, _reserve_cap)
	_update_ammo()

# A reload under way as the map changes is carried over (player.gd save_run_state,
# _spawn_weapon) and goes on from where it was: how far through it is, 0 to 1, or
# -1 with none...
func reload_at() -> float:
	return clampf(_reload_t / maxf(_reload_time, 0.001), 0.0, 1.0) if _reloading else -1.0

# ...and taken up again there, the gun already up, its moments so far gone
# through unheard (in steps: the launcher seats its rounds one at a time).
func resume_reload(u: float) -> void:
	_draw_t = _draw_time
	call("_start_reload")
	if not _reloading:
		return
	Sfx.hush = true
	for i in 25:
		_reload_t = _reload_time * u * float(i) / 24.0
		call("_reload_events")
	Sfx.hush = false
	_rpv = 0.0                    # (nor felt again)
	_rbv = 0.0
	_rrv = 0.0

func reserve_cap() -> int:
	return _reserve_cap

# How far a blow reaches: the gun's own, and RAVAGING STRIKES' more.
const RAV_STRIKE := 0.8
# ...and in ACT II the sword's (player.gd THE SWORD), which now and then goes
# all the way through (asked for: "a flat 20% crit chance", double damage).
const SWORD_REACH := 1.5
const SWORD_CRIT := 0.2
var melee_crit := false               # the last blow was one
func melee_reach() -> float:
	return _melee_range + (RAV_STRIKE if Main.tier("ravaging") >= 1 else 0.0) + (SWORD_REACH if Main.act_two() else 0.0)

func set_active(a: bool) -> void:
	var was := active
	active = a
	visible = a
	if _hud_layer != null:
		_hud_layer.visible = a
	if not a:
		_aim = 0.0
		if _cam != null:
			_cam.fov = _cam_base_fov
		if _crosshair != null:
			_crosshair.modulate.a = 1.0
		_flash_t = 0.0
		if _flash_root != null:
			_set_flash(false)
		# (a gun put away burns nothing out: a tracer still lit as you switched hung
		# in the air for good, the length of the shot)
		for i in _tracers.size():
			_tracers[i].visible = false
			_tracer_life[i] = 0.0
		_holster()
	else:
		if not was or _draw_t >= _draw_time:
			_draw_t = 0.0              # bring it up into view
			_look_init = false
			_follow = Vector3.ZERO
			_pace = 0.0
			if is_inside_tree():
				Sfx.play_2d(self, "draw", _draw_sfx.x, randf_range(_draw_sfx.y, _draw_sfx.z))
		_update_ammo()
		_drawn()

# ------------------------------------------------------------------ model ----

func _part_on(parent: Node3D, mat: Material, sz: Vector3, pos: Vector3, rot := Vector3.ZERO, bevel := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	if bevel>0.0 or (sz[sz.max_axis_index()] >= 0.019 and sz[sz.min_axis_index()] >= 0.003 and mat is StandardMaterial3D and not mat.emission_enabled):
		m.mesh = ViewFinish.block(sz,bevel)
		m.material_override = _finish.surface(mat)
	else:
		var bm := BoxMesh.new()
		bm.size = sz
		bm.material = _finish.surface(mat)
		m.mesh = bm
	m.position = pos
	m.rotation_degrees = rot
	parent.add_child(m)
	return m

func _gpart(mat: Material, sz: Vector3, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	return _part_on(_gun, mat, sz, pos, rot)

# A cylinder part (a cone when r_top is given); seg 0 is the gun's CYL_SEGS.
func _cyl_on(parent: Node3D, mat: Material, r: float, h: float, pos: Vector3, rot := Vector3.ZERO, seg := 0, r_top := -1.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	Build.props(cm, {
		top_radius = r if r_top < 0.0 else r_top, bottom_radius = r, height = h,
		radial_segments = seg if seg > 0 else maxi(_cyl_seg,28 if r>=0.015 else 16), rings = 1, material = _finish.surface(mat),
	})
	Build.props(m, {
		mesh = cm, position = pos, rotation = Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z)),
	})
	parent.add_child(m)
	return m

# A ring (a torus) part: `rings` round it, 0 for the gun's TORUS (rings and
# sides, Vector2i; 28 by 8 unless it says).
func _torus_on(parent: Node3D, mat: Material, inner: float, outer: float, pos: Vector3, rot := Vector3.ZERO, rings := 0) -> MeshInstance3D:
	var detail: Vector2i = _tune(&"TORUS", Vector2i(28, 8))
	var tm := TorusMesh.new()
	Build.props(tm, {inner_radius = inner, outer_radius = outer, rings = rings if rings > 0 else detail.x, ring_segments = detail.y, material = mat})
	var m := MeshInstance3D.new()
	Build.props(m, {mesh = tm, position = pos, rotation = Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z))})
	parent.add_child(m)
	return m

func _gcyl(mat: Material, r: float, h: float, pos: Vector3, rot := Vector3.ZERO, seg := 0) -> MeshInstance3D:
	return _cyl_on(_gun, mat, r, h, pos, rot, seg)

# Use one continuous section through the corners and bevel both ends.
func _chamfered(parent: Node3D, mat: Material, sz: Vector3, pos: Vector3, c: float) -> void:
	_part_on(parent,mat,sz,pos,Vector3.ZERO,c)

func _fit(parent: Node3D, build: Callable) -> MeshInstance3D:
	if _finishes.is_empty():
		_finishes = {
			"oxide": _finish.surface(_tmat("steel",Color(0.196,0.205,0.22),22.0,0.42,0.8,0.68)),
			"dark": _finish.surface(_tmat("steel",Color(0.09,0.097,0.108),25.0,0.51,0.66,0.5)),
			"steel": _finish.surface(_tmat("steel",Color(0.38,0.395,0.41),28.0,0.35,0.88,0.42)),
			"recess": _plain(Color(0.016,0.017,0.02),0.92),
			"brass": _plain(Color(0.72,0.53,0.26),0.38,0.78),
			"copper": _plain(Color(0.56,0.29,0.15),0.41,0.73),
		}
	return _parts.fit(parent,build,_finishes)

# A textured material, triplanar in object space so the texture rides with the part.
func _tmat(kind: String, tint: Color, uv: float, rough: float, metal := 0.0, nscale := 1.0) -> StandardMaterial3D:
	var t: Dictionary = _textures()[kind]
	var mat := Build.mat({
		albedo_color = tint, albedo_texture = t["albedo"], roughness = rough, roughness_texture = t["rough"],
		roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED, metallic = metal, normal_enabled = true,
		normal_texture = t["normal"], normal_scale = nscale, uv1_triplanar = true,
		uv1_scale = Vector3(uv, uv, uv),
		texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC,
	})
	if kind in ["wood","walnut"]: mat.set_meta(&"timber",true)
	# The metal texture also supplies the grain on brass and olive paint.
	if kind in ["steel", "case"] and tint.r <= tint.b:
		mat.set_meta(&"ferrous", true)
	return mat

func _plain(col: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	return Build.mat({albedo_color = col, roughness = rough, metallic = metal})

func _glow(col: Color, e: float) -> StandardMaterial3D:
	return Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, emission_enabled = true, emission = col,
		emission_energy_multiplier = e, albedo_color = col,
	})

# (the star keeps its scale, and so is squashed with the view and flickers: made
# this much larger, it is as big as it was)
const STAR := 1.43

# The muzzle flash, under `parent` at `at`: a billboarded additive star `star`
# across, tinted `tint`; tongues of flame, each [rotation in degrees, position,
# size], a card whose flame runs along its +x (crossed pairs read from any
# angle); and the light it throws on the wall, dark until a shot.
func _make_flash(parent: Node3D, at: Vector3, tint: Color, star: float, tongues: Array, light_col: Color, reach: float) -> void:
	var t := _textures()
	_flash_root = Node3D.new()
	_flash_root.position = at
	parent.add_child(_flash_root)
	var q := QuadMesh.new()
	q.size = Vector2.ONE * star * STAR
	q.material = Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		blend_mode = BaseMaterial3D.BLEND_MODE_ADD, albedo_texture = t["flash"], albedo_color = tint,
		billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED, billboard_keep_scale = true,   # (it shrinks with the gun near a wall)
		cull_mode = BaseMaterial3D.CULL_DISABLED,
	})
	_flash_star = MeshInstance3D.new()
	Build.props(_flash_star, {mesh = q, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	_flash_root.add_child(_flash_star)
	_tongue_mat = Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		blend_mode = BaseMaterial3D.BLEND_MODE_ADD, albedo_texture = t["tongue"],
		cull_mode = BaseMaterial3D.CULL_DISABLED,
	})
	for spec in tongues:
		var tm := QuadMesh.new()
		tm.size = spec[2]
		tm.material = _tongue_mat
		var tq := MeshInstance3D.new()
		Build.props(tq, {
			mesh = tm, position = spec[1], rotation = (spec[0] as Vector3) * (PI / 180.0),
			cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		})
		_flash_root.add_child(tq)
		_tongues.append(tq)
	_flash_light = OmniLight3D.new()
	Build.props(_flash_light, {light_color = light_col, omni_range = reach, light_energy = 0.0})
	_flash_root.add_child(_flash_light)

# The pool of tracer streaks, under the world (_fx).
func _make_tracers(count: int, size: Vector3, mat: Material) -> void:
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	for i in count:
		var tr := MeshInstance3D.new()
		Build.props(tr, {mesh = bm, visible = false, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
		_fx.add_child(tr)
		_tracers.append(tr)
		_tracer_life.append(0.0)

# The pool of spent cases, under the world (_fx).
func _make_cases(count: int, mesh: Mesh) -> void:
	for i in count:
		var c := MeshInstance3D.new()
		Build.props(c, {mesh = mesh, visible = false, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
		_fx.add_child(c)
		_cases.append(c)
		_case_v.append(Vector3.ZERO)
		_case_w.append(Vector3.ZERO)
		_case_life.append(0.0)
		_case_bounce.append(0)

# The curl of smoke a burst leaves hanging at the muzzle: the rifle's, with
# `emit` (GPUParticles3D) and `motion` (ParticleProcessMaterial) overriding any
# of it, growing from `grow` of its size, `tint` as it starts.
func _smoke_emitter(tex: Texture2D, emit := {}, motion := {}, grow := 0.4, tint := Color(0.74, 0.72, 0.70, 0.3)) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	Build.props(p, {amount = 8, lifetime = 1.0, one_shot = true, explosiveness = 0.85, emitting = false, local_coords = false})
	Build.props(p, emit)
	var pm := ParticleProcessMaterial.new()
	Build.props(pm, {
		direction = Vector3(0.0, 0.5, -1.0), spread = 35.0, initial_velocity_min = 0.3,
		initial_velocity_max = 1.0, gravity = Vector3(0.0, 0.45, 0.0), damping_min = 1.5, damping_max = 3.0,
		scale_min = 0.04, scale_max = 0.09,
	})
	Build.props(pm, motion)
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, grow))
	sc.add_point(Vector2(1.0, 1.0))
	var sct := CurveTexture.new()
	sct.curve = sc
	pm.scale_curve = sct
	pm.angle_max = 360.0
	var g := Gradient.new()
	g.set_color(0, tint)
	g.set_color(1, Color(0.6, 0.6, 0.62, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	p.process_material = pm
	var qm := QuadMesh.new()
	qm.material = Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_texture = tex, vertex_color_use_as_albedo = true,
		billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES, billboard_keep_scale = true,
	})
	p.draw_pass_1 = qm
	return p

# The support hand closed on something other than its rest: the middle of its
# grip at `at`, the hand turned so its grip runs along `axis`, and rolled about
# that so the forearm hangs as near `fore` as it can.
func _grip_at(at: Vector3, axis: Vector3, fore: Vector3) -> Transform3D:
	var ax := axis.normalized()
	var rest := _cup_axis.normalized()
	var r1 := Basis.IDENTITY
	if ax.dot(rest) < 0.999:
		r1 = Basis(Quaternion(rest, ax))
	var f0 := r1 * _sup_fore
	var fa := (f0 - ax * f0.dot(ax)).normalized()
	var fb := (fore - ax * fore.dot(ax)).normalized()
	var b := Basis(ax, fa.signed_angle_to(fb, ax)) * r1
	return Transform3D(b, at - b * _cup_o)

# ---- the hands the long guns share (the rifle, the LMG, the launcher and the
# AT rifle: one pistol grip, and but for the LMG one angled foregrip) ----
const RIFLE_GRIP_C := Vector2(0.0, 0.0)    # the grip's section: centre, half sizes, corner
const RIFLE_GRIP_H := Vector2(0.0225, 0.025)
const RIFLE_GRIP_K := 0.007
const AFG_H := Vector2(0.015, 0.018)       # the angled foregrip's section, likewise
const AFG_K := 0.01

# The firing hand closed on the pistol grip (`_grip_piv`): index finger on the
# trigger, three fingers wrapped, the thumb over the top.
func _rifle_grip_hand(h: Hands) -> void:
	var to_grip := _grip_piv.transform.affine_inverse()
	var mcp: Array = []
	var ij := [Vector3(0.034, -0.008, 0.008), to_grip * Vector3(0.034, -0.04, 0.055),
		to_grip * Vector3(0.014, -0.044, 0.014), to_grip * Vector3(-0.008, -0.045, 0.01)]
	_index_links = h.trigger_finger(_grip_piv, ij, 0.0125, to_grip.basis * Vector3(1.0, 0.2, 0.0))
	mcp.append(ij[0])
	for f in [[-0.034, 0.0138, -0.004, [0.062, 0.04, 0.032]],
			[-0.061, 0.0133, 0.004, [0.059, 0.038, 0.03]],
			[-0.087, 0.0117, 0.012, [0.049, 0.032, 0.026]]]:
		mcp.append(h.wrap_finger(_grip_piv, f[0], f[1], f[2], f[3], 1.0, RIFLE_GRIP_C, RIFLE_GRIP_H, RIFLE_GRIP_K))
	var wrist := h.hand_body(_grip_piv, mcp, Vector3.RIGHT, Vector3.BACK, Vector3(-0.15, 0.0, 0.0), Vector3(0.14, -0.9, 0.42), true)
	_main_arm = h.forearm
	h.loft(_grip_piv, h.m["fabric"], [Vector3(0.012, 0.0, 0.029), Vector3(0.012, -0.03, 0.039),
		Vector3(0.02, -0.06, 0.051), wrist + Vector3(-0.006, 0.012, -0.004)],
		[Vector2(0.026, 0.01), Vector2(0.03, 0.013), Vector2(0.03, 0.015), Vector2(0.028, 0.018)], Vector3.BACK)
	_grip_thumb = h.thumb(_grip_piv, [Vector3(-0.004, -0.03, 0.037), Vector3(-0.022, -0.012, 0.022),
		to_grip * Vector3(-0.042, -0.013, 0.112), to_grip * Vector3(-0.048, -0.009, 0.085),
		to_grip * Vector3(-0.042, -0.004, 0.06)], 0.0136, to_grip.basis * Vector3(-0.8, 0.6, 0.0))

# Let the fingers and the sleeve move independently of the palm. `lean` tips
# the wrist off square (hands.gd hand_body).
func _afg_hand(h: Hands, parent: Node3D, lean := Vector3(0.12, 0.0, 0.0)) -> void:
	_support = Node3D.new()
	parent.add_child(_support)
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
		var finger := h.jointed_finger(ap, f[0], f[1], f[2], f[3], -1.0, Vector2.ZERO, AFG_H, AFG_K)
		_fingers.append(finger)
		smcp.append(finger["knuckle"])
		sk += smcp[smcp.size() - 1] / 4.0
	_fore_ap = (to_afg.basis * _sup_fore).normalized()
	var swrist := h.hand_body(ap, smcp, Vector3.LEFT, Vector3.BACK, lean, _fore_ap, true, true)
	_forearm = h.forearm
	_wrist_ap = swrist
	_ap0 = ap.transform if parent == _gun else parent.transform * ap.transform
	var o := _afg.position                # (the thumb, up the handguard's flank over the grip)
	h.thumb(ap, [sk.lerp(swrist, 0.5) + Vector3(0.008, 0.03, 0.0), to_afg * (o + Vector3(-0.04, -0.004, 0.01)),
		to_afg * (o + Vector3(-0.046, 0.014, -0.01)), to_afg * (o + Vector3(-0.048, 0.024, -0.045)),
		to_afg * (o + Vector3(-0.046, 0.029, -0.07))], 0.0136, _afg.transform.basis.inverse() * Vector3(-0.8, 0.6, 0.0))

# ------------------------------------------------------------------- tick ----

# Aiming down the sights, eased in or out: the gun slides from the hip to the
# eye, the view narrows, the crosshair fades.
func _aim_toward(want_aim: bool, delta: float) -> void:
	_aim = lerpf(_aim, 1.0 if want_aim else 0.0, 1.0 - exp(-_ads_speed * delta))
	position = _hip.lerp(_ads_pos, _aim)
	if _cam != null:
		_cam.fov = lerpf(_cam_base_fov, _ads_fov, _aim)
	if _crosshair == null:
		_crosshair = get_tree().get_first_node_in_group("crosshair")
	if _crosshair != null:
		_crosshair.modulate.a = 1.0 - _aim

# One integration step of the recoil spring for one channel.
func _spring(x: float, v: float, delta: float) -> Vector2:
	v += (-_rk.x * x - _rk.y * v) * delta
	return Vector2(x + v * delta, v)

# The gun moving with you, one frame, by its FEEL: the recoil springs settle
# and turn the wrist; a landing dips it; it lags your aim, rides your stride
# and your breathing, drops into the sprint carry and comes up from the draw.
# Returns the rig's offsets in two parts, [sway pos, sway rot, carry pos, carry
# rot]: most guns add them, the SMG mirrors the first for its left gun.
func _press(links: Array[Node3D], trigger: Node3D, thumb: Node3D, rear := 0.0) -> void:
	# Extend along the outside of the guard while handling the weapon.
	# The last two joints take up most of the travel as the sear breaks.
	var pull := -trigger.rotation.x
	var rest := _indexed
	thumb.rotation.x = 0.122*rest - 0.068*pull
	links[0].rotation = Vector3(0.16*rest,lerpf(0.05*pull,-0.32,rest),0)
	links[1].rotation.y = lerpf(0.24*pull + 0.30*rear,-0.46,rest)
	links[2].rotation.y = lerpf(0.34*pull + 0.40*rear,-0.58,rest)

func _carry(delta: float) -> Array:
	var s := _spring(_rp, _rpv, delta); _rp = s.x; _rpv = s.y
	s = _spring(_rb, _rbv, delta); _rb = s.x; _rbv = s.y
	s = _spring(_rr, _rrv, delta); _rr = s.x; _rrv = s.y
	s = _spring(_ry, _ryv, delta); _ry = s.x; _ryv = s.y
	_wrist.rotation = Vector3(_rp, _ry, _rr)
	_wrist.position = (_feel["wrist"] as Vector3) + Vector3(0.0, 0.0, _rb)
	# what the body is doing
	var pv := Vector3.ZERO
	var grounded := true
	if _player is CharacterBody3D:
		pv = (_player as CharacterBody3D).velocity
		grounded = (_player as CharacterBody3D).is_on_floor()
	_just_landed = grounded and not _was_floor
	if _just_landed:
		var land: Vector2 = _feel["land"]
		_rpv -= land.x                      # the gun dips and comes back
		_rbv += land.y
	_was_floor = grounded
	var hs := Vector2(pv.x, pv.z).length()
	# it lags your aim
	var look := Vector2(_cam.global_rotation.y, _cam.global_rotation.x) if _cam != null else Vector2.ZERO
	if not _look_init:
		_prev_look = look
		_look_init = true
	var dl := Vector2(wrapf(look.x - _prev_look.x, -PI, PI), look.y - _prev_look.y)
	_prev_look = look
	var sw: Vector3 = _feel["sway"]
	var tgt := (-dl / maxf(delta, 0.001) * sw.x).limit_length(sw.y) * lerpf(1.0, _feel["sway_aim"], _aim)
	_sway = _sway.lerp(tgt, 1.0 - exp(-sw.z * delta))
	# stride and breathing
	# Gesture sets the weight, sweep and two accents in the reload pose.
	# Keep the new motion on the rig with both hands, clear of the camera.
	var gesture: Vector4 = _feel["gesture"]
	var weight := gesture.x
	var side := gesture.y
	var free := (1.0-_aim)*(1.0-_aim)
	var speed := _cam.global_basis.inverse()*pv if _cam else pv
	if _draw_t<=delta: _body_speed = speed
	_body_speed = _body_speed.lerp(speed,1.0-exp(-delta*lerpf(15.,7.,weight)))
	_follow = _follow.lerp((_body_speed-speed).limit_length(12.0),1.0-exp(-delta*19.0))
	var run := clampf(hs / 15.0, 0.0, 1.0) if grounded else 0.0
	_pace = lerpf(_pace,run,1.0-exp(-delta*12.0))
	var amp := _pace * lerpf(1.0, _feel["bob_aim"], _aim)
	# Each gun lags the same heel strike by its own weight. Standalone
	# viewmodel previews can still drive the cycle without a player.
	if _player != null and _player.get("_bob_t") != null:
		_bob_t = _player.get("_bob_t")
	else:
		var stride: Vector2 = _feel["stride"]
		_bob_t += delta * (stride.x + hs * stride.y)
	_breath_phase = fmod(_breath_phase+delta*1000.0*float(_feel["breath_rate"])*(1.+0.36*_pace),TAU)
	var breath := (sin(_breath_phase)+0.14*sin(2.*_breath_phase+0.3))*(1.0-0.7*_aim)
	# the sprint carry: muzzle down and across the body
	var sprinting := grounded and Input.is_action_pressed("sprint") and hs > 10.0 \
		and _aim < 0.2 and not _reloading and _since_shot > 0.35
	var sr_rate: Vector2 = _feel["sprint_rate"]
	_sprint_k = lerpf(_sprint_k, 1.0 if sprinting else 0.0, 1.0 - exp(-(sr_rate.x if sprinting else sr_rate.y) * delta))
	# the draw: up from below, rolling in
	var u := clampf(_draw_t/_draw_time,0.,1.)
	var undrawn := 1.0-smoothstep(-0.08,0.75+0.09*weight,u)
	var lift := sin(PI*u)
	var clear := maxf(1.0-smoothstep(0.42,0.83,u),_sprint_k)
	if _reloading:
		var progress := _reload_t / maxf(0.001,_reload_time)
		clear = maxf(clear,smoothstep(0.0,0.09,progress)*(1.0-smoothstep(0.82,0.98,progress)))
	_indexed = lerpf(_indexed,clear,1.0-exp(-delta*34.0))
	var sweep := lift*lift*side*free
	var settle := sin(PI*smoothstep(0.53,1.0,u))*free
	var bob: Vector3 = _feel["bob"]
	var bre: Vector2 = _feel["breath"]
	var phase := _bob_t-0.23*weight
	var sp := Vector3(sin(phase)*bob.x, -(0.54+0.46*cos(2.*phase))*bob.y, sin(2.*phase-0.52)*bob.y*0.31)*amp
	var sr := Vector3(0.0, 0.0, sin(phase-0.27)*bob.z*amp)
	sp += _follow*Vector3(0.0012,0.00078,0.001)*free*(0.65+weight)
	sr.z -= _follow.x*0.0032*free
	sp.x += cos(_breath_phase-0.35)*bre.x*0.56*free
	sp.z -= breath*bre.x*0.62*free
	sp += Vector3(0.024*sweep,(0.006+weight*0.006)*settle,-0.011*settle)
	sr += Vector3(0.022*settle,0.083*sweep,-0.107*sweep-0.033*side*settle)
	if _reloading:
		var v := clampf(_reload_t/maxf(_reload_time,0.001),0.,1.)
		var arc := sin(PI*v)
		var first := exp(-pow((v-gesture.z)*17.,2.))
		var second := exp(-pow((v-gesture.w)*20.,2.))
		var accent := (first-second)*arc
		sp += Vector3(0.012*side*sin(TAU*v),0.009*accent,-0.012*arc)*arc
		sr += Vector3(0.036*accent,0.03*arc*arc*side,0.052*side*accent)
	if _since_shot<0.42:
		var t := _since_shot/(0.66+0.55*weight)
		var echo := exp(-t*15.)*sin(t*47.)*free
		sp.z += echo*(0.004+0.009*weight)
		sr.z += echo*side*0.023
	sp.y += breath * bre.x
	sr.x += breath * bre.y
	sr.y += _sway.x
	sr.x += _sway.y
	sp.x += _sway.x * 0.05
	var cp: Vector3 = (_feel["sprint_pos"] as Vector3) * _sprint_k + (_feel["draw_pos"] as Vector3) * undrawn
	var cr: Vector3 = (_feel["sprint_rot"] as Vector3) * _sprint_k + (_feel["draw_rot"] as Vector3) * undrawn
	# The sleeve lags behind the palm. Rotate at the actual wrist so that
	# the hand keeps its contact and the forearm absorbs the change of pace.
	if _main_arm:
		var gait := sin(phase-0.57)*amp
		var roll := 0.046*gait + 0.013*breath + 0.12*sweep - 0.015*_follow.x
		var lift_arm := 0.018*cos(phase*2.0)*amp - 0.09*lift - 0.012*_follow.y
		# The sleeve compresses after the initial kick, then settles against
		# the wrist as the weight comes back down. Keep the aim transform fixed.
		var age := _since_shot/(0.75+0.43*weight)
		var brace := sin(38.0*age)*exp(-13.0*age)*(0.038+weight*0.055)
		_main_arm.rotation = Vector3(lift_arm - 0.32*_rp - brace,0.021*gait - 0.4*_sway.x,roll - 0.5*_rr)
		_arm_follow = Vector3(-lift_arm-0.8*brace,0.32*_sway.x,-roll+0.35*brace)*0.62
		if _forearm:
			_forearm.rotation = _arm_follow
	return [sp, sr, cp, cr]

# Tracers burn out.
func _fade_tracers(delta: float) -> void:
	for i in range(_tracers.size()):
		if _tracer_life[i] > 0.0:
			_tracer_life[i] -= delta
			if _tracer_life[i] <= 0.0:
				_tracers[i].visible = false

# Spent cases fly, tumble, bounce off whatever they hit with a ring, and come to
# rest lying on their side (the gun's BRASS says how).
func _update_cases(delta: float) -> void:
	var space: PhysicsDirectSpaceState3D = null
	for i in _cases.size():
		if _case_life[i] <= 0.0:
			continue
		_case_life[i] -= delta
		var c := _cases[i]
		if _case_life[i] <= 0.0:
			c.visible = false
			continue
		var v := _case_v[i]
		if v == Vector3.ZERO:
			continue                            # at rest
		if space == null:
			space = get_world_3d().direct_space_state
		v.y -= float(_brass["fall"]) * delta
		var from := c.global_position
		var to := from + v * delta
		var q := PhysicsRayQueryParameters3D.create(from, to)
		if _player is CollisionObject3D:
			q.exclude = [(_player as CollisionObject3D).get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			c.global_position = to
			c.global_basis = (Basis.from_euler(_case_w[i] * delta) * c.global_basis).orthonormalized()
		else:
			var nrm: Vector3 = hit.normal
			var speed := v.length()
			c.global_position = (hit.position as Vector3) + nrm * float(_brass["skip"])
			v = v.bounce(nrm) * float(_brass["bounce"])
			_case_w[i] *= float(_brass["spin"])
			var chance := float(_brass["chance"])
			if _case_bounce[i] < int(_brass["rings"]) and speed > 0.6 and (chance >= 1.0 or randf() < chance):
				var pitch: Vector2 = _brass["pitch"]
				Sfx.play_3d(self, hit.position, _brass["sound"], float(_brass["db"]) - float(_case_bounce[i]) * 5.0, randf_range(pitch.x, pitch.y))
			_case_bounce[i] += 1
			if v.length() < 0.3 or _case_bounce[i] >= int(_brass["settle"]):
				v = Vector3.ZERO
				c.global_basis = Basis(Vector3.UP, randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5)   # on its side
		_case_v[i] = v

# ------------------------------------------------------------------ firing --

# What the last swing struck (the player reads it for the blow's weight): 0 the
# world, 1 a man, 2 a man it killed.
var melee_hit_kind := 0
# The sweep: offsets off your sights (along the view's right and up), tried
# after straight ahead and the man a charge went for.
const MELEE_FAN: Array[Vector2] = [Vector2(0.12, 0.0), Vector2(-0.12, 0.0), Vector2(0.0, -0.12),
	Vector2(0.0, 0.09), Vector2(0.24, -0.04), Vector2(-0.24, -0.04)]

func melee_strike(aim := Vector3.INF) -> bool:
	melee_hit_kind = 0
	melee_crit = false
	if _player != null:
		get_tree().call_group("bots", "melee_swung", _player.global_position)   # the Bad Man can be swatted mid-rush
	var origin := _cam.global_position
	var eye := _cam.global_transform.basis
	var fwd := -eye.z
	var space := get_world_3d().direct_space_state
	var ex: Array[RID] = []
	if _player != null:
		ex.append(_player.get_rid())
	# a blow is a sweep, not a pinprick (2026-12-08): straight ahead first, then
	# at the man the charge went for (a little further: the charge carries the
	# blow), then a fan round your sights; the first ray to find a living man is
	# the one that lands, and with none, whatever is straight ahead
	var reach := melee_reach()
	var rays: Array = [[fwd, reach]]
	if aim.is_finite():
		rays.append([(aim - origin).normalized(), reach + 0.6])
	for o in MELEE_FAN:
		rays.append([(fwd + eye.x * o.x + eye.y * o.y).normalized(), reach])
	var hit := {}
	var ahead := {}
	for i in rays.size():
		var q := PhysicsRayQueryParameters3D.create(origin, origin + rays[i][0] * float(rays[i][1]))
		q.collide_with_areas = false
		q.collision_mask &= ~Main.DEAD_LAYER
		q.exclude = ex
		var h := space.intersect_ray(q)
		if h.is_empty():
			continue
		if i == 0:
			ahead = h
		var c = h.collider
		if c != null and (c.is_in_group("bots") or c.is_in_group("bot_part")) and not bool(c.get("_dead")):
			hit = h
			break
	if hit.is_empty():
		# (nobody living: a body straight ahead takes it)
		if Main.shoot_dead(space, origin, origin + fwd * reach if ahead.is_empty() else ahead.position, _melee_damage):
			Sfx.play_2d(self, "sword_hit" if Main.act_two() else "melee_hit", -4.0, randf_range(0.92, 1.05))
			return true
		hit = ahead
	if hit.is_empty():
		return false
	var col = hit.collider
	var is_char: bool = col != null and (col.is_in_group("bots") or col.is_in_group("bot_part"))
	if col != null and col.has_method("take_damage"):
		var mdmg := _melee_damage * (2.5 if Main.tier("scrap") >= 3 and _mag == 0 else 1.0)   # SCRAP HARVEST III: swung empty
		if Main.tier("ravaging") >= 2:
			mdmg *= 2.0                                     # RAVAGING STRIKES II
		if is_char and Main.act_two() and randf() < SWORD_CRIT:
			melee_crit = true
			mdmg *= 2.0
		Main._src = "melee"
		col.take_damage(mdmg, hit.position)
		Main._src = ""
		if col.has_method("melee_struck"):
			col.melee_struck()   # lets the Bad Man distinguish a parry from gunfire
		if is_char and bool(col.get("_dead")):
			_melee_scrap()
		elif col.has_method("melee_knock"):
			col.melee_knock(Vector3(fwd.x, 0.0, fwd.z).normalized())   # driven back off his feet
	if is_char:
		melee_hit_kind = 2 if bool(col.get("_dead")) else 1
		Sfx.play_3d(self, hit.position, "hit", 2.0, randf_range(0.9, 1.0))
		Sfx.play_2d(self, ("sword_crit" if melee_crit else "sword_hit") if Main.act_two() else "melee_hit", -1.0, randf_range(0.92, 1.05))
		get_tree().call_group("game", "flash_hitmarker", false)
		if melee_crit:
			get_tree().call_group("game", "flash_crit")
	else:
		var sound := _melee_spark(hit)
		Sfx.play_3d(self, hit.position, sound, -2.0, randf_range(0.9, 1.05))
		Sfx.play_2d(self, "sword_hit" if Main.act_two() else "melee_hit", -9.0, randf_range(1.2, 1.35))
	return true

# SCRAP HARVEST on a melee kill: a little ammo back for this gun, and from II
# the magazine comes back full, free.
func _melee_scrap() -> void:
	if Main.tier("scrap") >= 1:
		add_reserve(_melee_scrap_n)
		if Main.tier("scrap") >= 2:
			_scrap_refill()

# A melee blow landing on the world.
func _melee_spark(hit: Dictionary) -> String:
	return _spawn_impact(hit)

# Outgoing damage scale from the player's perks (DEATH WISH / DEATH FROM ABOVE),
# and on a gun fired a round a pull, ADRENALINE's stacks (Main.adren_dmg).
func _dmg_mult() -> float:
	var m: float = _player.damage_mult() if _player != null and _player.has_method("damage_mult") else 1.0
	return m * Main.adren_dmg() if semi else m

# Near a wall what you hold is drawn small and close to the eye (player.gd
# _held_clear): where a thing leaving the gun at `p` comes out in the world, and
# one of its parts' frame at its true size.
func _out(p: Vector3) -> Vector3:
	return _player.held_out(p) if _player != null and _player.has_method("held_out") else p

func _true_basis(n: Node3D) -> Basis:
	return _player.held_basis(n) if _player != null and _player.has_method("held_basis") else n.global_basis

func _spawn_tracer(a: Vector3, b: Vector3) -> void:
	var dist := a.distance_to(b)
	if dist < 0.05:
		return
	var t := _tracers[_tracer_idx]
	_tracer_life[_tracer_idx] = _tracer_time
	_tracer_idx = (_tracer_idx + 1) % _tracers.size()
	t.visible = true
	t.global_position = (a + b) * 0.5
	var up := Vector3.UP
	if absf((b - a).normalized().dot(up)) > 0.99:
		up = Vector3.FORWARD
	t.look_at(b, up)
	t.scale = Vector3(1.0, 1.0, dist)

func _spawn_impact(hit: Dictionary, far_point := Vector3.INF, size := -1.0, tint := Color(1.0, 0.7, 0.32)) -> String:
	var point: Vector3 = hit.position if far_point == Vector3.INF else far_point
	var nrm: Vector3 = hit.normal if far_point == Vector3.INF else -hit.normal
	var water := Main.water_height(point) if nrm.y > 0.48 else -INF
	var finish := Surfaces.contact(hit.collider, int(hit.get("shape", -1)), nrm, point, water)
	Fx.impact(get_tree().current_scene, finish.point, nrm, tint, _impact_size if size < 0.0 else size, finish.mark, true, finish.kind)
	return Surfaces.impact_sound(finish.kind)

# ---- recoil hooks: the view kick itself lives in the player (one model for
# every gun); each gun reports its shot with its own weight, and reads the
# shared heat back to open its cone under sustained fire ----
func _kick(pitch: float, yaw: float, permanent: float, heat: float, shake: float) -> void:
	if _player != null and _player.has_method("add_recoil"):
		_player.add_recoil(pitch, yaw, permanent, heat, shake)

func _heat() -> float:
	return float(_player.recoil_heat()) if _player != null and _player.has_method("recoil_heat") else 0.0

# ---- the support hand at work (the LMG's and the pistol's reloads) ----
# A gun whose support hand leaves its grip to reload builds it jointed
# (hands.gd jointed_finger, hand_body(..., true)) and fills these in:
# Its fingers are jointed (hands.gd jointed_finger), so the hand opens as it
# lets go and closes on what it takes. A pose is, for every finger, how much
# more closed than built it is at the knuckle and the bend at its two joints
# (a negative bend leaves the joint as built: its grip on the gun). The
# knuckle at -0.72 lays the finger out flat with the palm.
const P_GRIP := Vector3(0.0, -1.0, -1.0)
const P_OPEN := Vector3(-0.5, 0.5, 0.3)        # let go, reaching: a loose curve
const P_FLAT := Vector3(-0.68, 0.12, 0.08)     # the palm pressed on something
const P_HOOK := Vector3(-0.68, 1.35, 0.45)     # laid over an edge and hooked down it
const P_CUP := Vector3(-0.68, 0.2, 0.95)       # flat under the pouch, the tips up its far side
const P_PINCH := Vector3(-0.35, 1.0, 0.55)     # the belt's end in the fingertips
# The forearm comes from your elbow (in the eye's space, down by your left
# side) whatever the gun is doing: the wrist bends up to WRIST_MAX for it.
const ELBOW := Vector3(-0.26, -0.55, 0.04)
const WRIST_MAX := 1.2
# Looking down at yourself, the whole arm shows, and it is joined to him: elbow and
# upper arm to where the shoulder of the body under you is (from your eye: across,
# up and behind it, his own and not the view's). Hung as it is looking ahead, a
# sleeve came up out of the middle of his chest (2026-12-25, asked for).
const SHOULDER := Vector3(-0.24, -0.36, 0.34)
const SLEEVE := 0.365          # wrist to elbow, and elbow to shoulder
const UPPER := 0.33
const WRIST_LOW := 0.85
var _fingers: Array = []        # the support hand's four fingers, jointed (hands.gd jointed_finger)
var _forearm: Node3D            # its cuff and sleeve, hung from the wrist
var _upper: Node3D              # ...and the arm above the elbow (hands.gd upper_arm), looking down
var _ap0 := Transform3D.IDENTITY     # its frame as built, in gun space (Y up what it grips)
var _grip0 := Transform3D.IDENTITY   # ...and the middle of its grip there
var _wrist_ap := Vector3.ZERO   # its wrist, and the way its forearm was built to hang, in that frame
var _fore_ap := Vector3.BACK
var _hand_live := false         # the hand is off its grip (or its joints are not as built)

# The hand somewhere other than on its grip, as a motion in gun space: the
# middle of its grip at `at`, the palm facing along `palm`, the fingers (laid
# out flat) pointing along `fingers`. The thumb is then on the palm x fingers
# side. The palm's skin lies 0.016 back from `at`.
func _hand_xf(at: Vector3, palm: Vector3, fingers: Vector3) -> Transform3D:
	var x := palm.normalized()
	var z := -fingers
	z = (z - x * z.dot(x)).normalized()
	return Transform3D(Basis(x, z.cross(x), z), at) * _grip0.affine_inverse()

# Between two holds ([at, palm, fingers]), `t` of the way, swung out by `bulge`
# in the middle so the hand goes round the gun and not through it.
func _mix(a: Array, b: Array, t: float, bulge := Vector3.ZERO) -> Array:
	return [(a[0] as Vector3).lerp(b[0], t) + bulge * sin(PI * t),
		(a[1] as Vector3).normalized().lerp((b[1] as Vector3).normalized(), t),
		(a[2] as Vector3).normalized().lerp((b[2] as Vector3).normalized(), t)]

# The fingers' pose between two poses, each finger's own: [knuckle, joint,
# joint] for the four of them, the little fingers a shade more closed.
func _fingers_at(a: Vector3, b: Vector3, t: float) -> Array:
	return Hands.blend(_fingers,a,b,t)

func _set_fingers(pose: Array) -> void:
	Hands.pose_fingers(_fingers,pose)

# A short release and a longer curl, centred on each free movement of
# the hand. The existing pose clocks still control the points of contact.
static func _reach(u: float, start: float, end: float) -> float:
	var t := clampf((u-start)/maxf(end-start,0.001),0.0,1.0)
	return smoothstep(0.0,0.37,t)*(1.0-smoothstep(0.46,1.0,t))

func _relax_hand(amount: float) -> void:
	if amount > 0.0 or _hand_live:
		_set_fingers(_fingers_at(P_GRIP,P_OPEN,clampf(amount,0.0,1.0)))
		_hand_live = amount > 0.0

func _reach_between(keys: Dictionary) -> void:
	var amount := 0.0
	if _reloading:
		var u := clampf(_reload_t/_reload_time,0.0,1.0)
		amount = _reach(u,0.0,keys["grab"])
		if keys.has("hand"):
			amount += _reach(u,keys["seat"],keys["hand"]) * 0.78
			amount += _reach(u,keys.get("let",keys["hand"]),keys["back"])
		else:
			amount += _reach(u,keys["seat"],keys["back"])
	_relax_hand(amount)

# Swing the forearm about the wrist to come from the elbow, `k` of the way
# from how it was built to hang (on its grip, 0). `busy` is how far the hand is
# off at something else (as much as `k`, unless told).
func _aim_forearm(hand: Transform3D, k: float, busy := -1.0) -> void:
	var holder := get_parent() as Node3D
	var up := holder.get_parent() as Node3D              # (player.gd _lift: the gun brought up off a wall)
	var lifted := float(_player.get("_lift_k")) if _player != null else 0.0
	busy = maxf(k if busy < 0.0 else busy, lifted)
	var low := 0.0
	if _cam != null:
		low = smoothstep(0.5, 1.2, -_cam.rotation.x) * (1.0 - _aim) * (1.0 - busy)
	k = maxf(maxf(k, lifted), low)
	if _upper != null:
		_upper.visible = low > 0.0
	if k <= 0.001:
		_forearm.rotation = _arm_follow
		return
	# (your elbow stays by your side as the gun goes up)
	var view := up.global_transform * up.transform.affine_inverse()
	var gun := _gun.global_transform
	var a := hand * _ap0
	var w := a * _wrist_ap
	var e := view * holder.transform * ELBOW
	var from := Vector3.ZERO
	var out := Vector3.ZERO
	if low > 0.0:
		var his := Basis(Vector3.RIGHT, -_cam.rotation.x)
		var flat := view.basis.z.length() / view.basis.x.length()       # (the view is squashed across)
		from = view * (his * SHOULDER * Vector3(flat, flat, 1.0))
		out = his * Vector3(-0.6, -1.0, 0.0)
		e = e.lerp(view * _elbow(view.affine_inverse() * (gun * w), view.affine_inverse() * from, out), low)
		out = view.basis * out
	var d := (a.basis.inverse() * (gun.affine_inverse() * e - w)).normalized()
	var q := Quaternion(_fore_ap, d)
	var most := lerpf(WRIST_MAX, WRIST_LOW, low)
	if q.get_angle() > most:
		q = Quaternion(q.get_axis(), most)
	_forearm.quaternion = Quaternion.from_euler(_arm_follow).slerp(q, k)
	if low > 0.0 and _upper != null:
		var arm := _forearm.global_transform.affine_inverse()
		var joint := _fore_ap * SLEEVE
		var to := (arm * from - joint).normalized()
		# the guard on the outside of the bend
		var side := _fore_ap - to + 0.35 * (arm.basis * out).normalized()
		_upper.transform = Transform3D(Basis.looking_at(-to, side), joint)

# Where an elbow is, between a wrist and a shoulder, hung to the side `out`.
static func _elbow(w: Vector3, s: Vector3, out: Vector3) -> Vector3:
	var d := s - w
	var l := maxf(d.length(), 0.05)
	var along := clampf((l * l + SLEEVE * SLEEVE - UPPER * UPPER) / (2.0 * l), 0.05, SLEEVE)
	var n := (out - d * (out.dot(d) / (l * l))).normalized()
	return w + d / l * along + n * sqrt(maxf(SLEEVE * SLEEVE - along * along, 0.0))

static func _ease(t: float) -> float:
	return smoothstep(0.0, 1.0, clampf(t, 0.0, 1.0))

