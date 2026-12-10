extends CharacterBody3D
# THE HOST'S SECOND FORM (2026-12-09, QUEEN OF CORPSES, asked for: after the
# first is brought to zero, "mission devours Dr. Racquel", and "boss model
# switches out to a pure infected one, closer to a sort of huge viral being or
# gnarled, treelike mass of flesh. Much slower and less evasive, but bombards
# you with bile and melees with lumbering, whipping arms if you get too close.
# Can resurrect bodies at a further range, including already killed infected.
# Desperation move, at half health, resurrects EVERY body on the map, even dead
# infected, unless they are gored, and summons 3 infected manglers. About the
# same health as the old stage 1, maybe 10% more. Frantic remix of music").
#
# What she is without him: seven metres of her flesh grown up out of where he
# knelt, a trunk of strands twisted round a core, roots out over the floor, a
# crown of branches with her bile swelling in knots along them, her heart open
# in the front of the core (the weak point, HEART), and two arms that hang to
# the ground and drag there until you come near. It hauls itself at you, slow
# (SPEED), and stops a few metres off (KEEP):
# - THE WHIP: inside WHIP_REACH an arm is reared back over its shoulder and
#   whipped through the arc in front of it; each arm is a chain on springs
#   (_arm_step), so the tip lags and cracks.
# - THE SLAM: further off, an arm goes up, the ground is marked under you, and
#   it comes down there.
# - THE BILE: anywhere in BILE_MIN..BILE_MAX, seen or not (it lobs over racks),
#   the knots in its crown swell and it throws BILE_N of them, scattered round
#   where you are going; each splashes and leaves its creep.
# - ITS ROOTS: FEEDS spines (hostspine.gd, `low`: along the floor) go out from
#   its foot to the dead within REACH, the Host's own fallen included, and up
#   they get, its. With no dead in reach, the living within LIVING_REACH.
# - DESPERATION (at half): rooted, its arms and crown thrown up, a ring of its
#   light running out over the whole map; then every whole body on the map is
#   its (the gored, pulverized, hidden, are not), and MANGLERS of its own
#   Manglers come up out of the floor round it (mangler.gd `infested`).
# It takes the garrison's rounds at half (bot.gd _fight_host, Main._src
# "garrison"), as the first form does. Its music is track 25 (music.gd
# _compose_host_frantic). Its bar is MISSION - QUEEN OF CORPSES (the user's name
# for her), halves notched.
const Sfx = preload("res://scripts/sfx.gd")
const Main = preload("res://scripts/main.gd")
const Fx = preload("res://scripts/fx.gd")
const Creep = preload("res://scripts/creep.gd")
const HostSpine = preload("res://scripts/hostspine.gd")
const Build = preload("res://scripts/build.gd")

const MAX_HP := 16500.0            # (the first form's 15000 before this update, and 10% more)
const GARRISON_MULT := 0.5
const HEART := 1.75                # a round into its heart
const HEART_AT := Vector3(0.0, 3.0, -0.78)
const SPEED := 2.4                 # hauling itself: your walk is about four times it
const TURN := 0.9
const GRAVITY := 22.0
const STEP_UP := 0.8
const KEEP := 5.5                  # it comes no nearer than this
const COL_GLOW := Color(0.72, 1.0, 0.3)
const GROW := 3.4                  # up out of him
const BAR_NAME := "MISSION - QUEEN OF CORPSES"   # (the user's, 2026-12-09)
const THEME := 25                  # music.gd: the lullaby, frantic
# the arms
const ARM_N := 16
const ARM_SEG := 0.45              # 7.2 m of arm
const ARM_R := [0.42, 0.1]         # its thickness at the shoulder, at the tip
const SHOULDER := [Vector3(1.0, 3.6, -0.1), Vector3(-1.0, 3.6, -0.1)]
const CHAIN_K := 90.0              # each joint's spring toward the one before it...
const CHAIN_C := 8.0               # ...under-damped, so a swing runs down it and cracks
const WHIP_REACH := 7.6
const WHIP_WIND := 0.8
const WHIP_TIME := 0.42
const WHIP_DMG := 34.0
const SLAM_MIN := 4.5
const SLAM_MAX := 8.5
const SLAM_WIND := 0.9
const SLAM_TIME := 0.32
const SLAM_RADIUS := 2.8
const SLAM_DMG := 46.0
const SLAM_ODDS := 0.4             # where both reach you, a slam this often (else the whip: inside its reach it took every swing)
const ARM_CD := 1.5
const THROW := 9.0
# the bile
const BILE_MIN := 7.0
const BILE_MAX := 48.0
const BILE_WIND := 0.9
const BILE_N := 5
const BILE_GAP := 0.14
const BILE_FLIGHT := 1.5
const BILE_APEX := 8.0
const BILE_SCATTER := 4.5
const BILE_RADIUS := 2.8
const BILE_DMG := 16.0
const BILE_CREEP := 3.5
const BILE_LIFE := 30.0
const BILE_CD := 5.5
# its roots, raising the dead
const FEEDS := 4
const REACH := 46.0
const LIVING_REACH := 16.0
const FEED_CD := 0.45
const SPINE_HP := 220.0
const INFESTED_MAX := 36
const CROWD := 20                  # the garrison keeps coming while fewer stand (host.gd)
const ADD_CD := 2.5
# desperation
const DESPERATE_AT := 0.5
const DESPERATE_TIME := 2.8
const MANGLERS := 3
const HITBOX_LAYER := 1 << 9

var _dead := false
var is_boss := true
var born := false                  # (host.gd) come up out of the first form: it grows, then fights
var raised := 0                    # bodies raised, the first form's count carried on (probes)
var garrison_taken := 0.0          # what the garrison's rounds have taken off it (probes)
var _creep = null                  # (host.gd) its field, handed on
var _towers: Array = []            # (host.gd) its acid towers, handed on
var _hp := MAX_HP
var _player: Node3D
var _state := "grow"
var _st := 0.0
var _did := false
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _arm_cd := 2.0
var _bile_cd := 3.0
var _feed_cd := 1.0
var _add_t := 4.0
var _tally_t := 0.0
var _hum_t := 4.0
var _desperate_due := false
var _desperate_done := false
var _globs: Array = []             # [node, from, to, t]
var _bile_left := 0
var _bile_t := 0.0
var _side := 0                     # the arm that strikes (0 right, 1 left)
var _slam_at := Vector3.ZERO
var _slam_mark: MeshInstance3D
var _hit_flash := 0.0
var _beat := 0.0
var _home := Vector3.ZERO
var _feeds: Array = []
var _wave: MeshInstance3D          # (desperation) its light running out over the map
# getting about
var _los := false
var _lane := false
var _sight_t := 0.0
var _path := PackedVector3Array()
var _path_t := 0.0
var _path_i := 0
var _prog_pos := Vector3.ZERO
var _prog_t := 2.0
var _stuck_t := 0.0
var _force_nav := 0.0
var _gait := 0.0
# the body
var _vis: Node3D                   # everything seen (it grows: Jolt will not scale the body)
var _crown: Node3D
var _mats := {}
var _heart_light: OmniLight3D
var _pustules: Array = []          # [MeshInstance3D, rest scale]
var _arms: Array = []              # one Dictionary an arm (_make_arm)
var _move_shape: CollisionShape3D
var _hitbox: Hitbox
var _arm_shapes: Array = []        # three capsules an arm

func _ready() -> void:
	add_to_group("bots")
	_rng.randomize()
	_player = get_tree().get_first_node_in_group("player")
	floor_snap_length = STEP_UP + 0.05
	_build_model()
	_move_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.9
	cap.height = 3.2
	_move_shape.shape = cap
	_move_shape.position.y = 1.6
	add_child(_move_shape)
	_hitbox = Hitbox.new()
	Build.props(_hitbox, {body = self, collision_layer = HITBOX_LAYER, collision_mask = 0})
	_hitbox.add_to_group("bot_part")
	_hitbox.add_to_group("host_foe")
	add_child(_hitbox)
	_shape(CapsuleShape3D.new(), 1.05, 4.6, Vector3(0.0, 2.4, 0.0))       # the trunk
	_shape(SphereShape3D.new(), 2.0, 0.0, Vector3(0.0, 5.7, 0.0))         # the crown
	_shape(SphereShape3D.new(), 0.5, 0.0, HEART_AT)                       # the heart, proud of the trunk
	for a in 2:
		for k in 3:
			_arm_shapes.append(_shape(CapsuleShape3D.new(), 0.34, 2.6, Vector3.ZERO))
	if _creep == null:
		_creep = Creep.new()
		get_tree().current_scene.add_child.call_deferred(_creep)
	_home = global_position
	_prog_pos = global_position
	if born:
		_go("grow")
		Sfx.play_3d(self, global_position + Vector3(0.0, 2.0, 0.0), "host_burst", 6.0, 0.6)
	else:
		_go("grow")
		_st = GROW * 0.6
	_place_arms(0.016)
	_grow_pose()

func _shape(s: Shape3D, r: float, h: float, at: Vector3) -> CollisionShape3D:
	if s is CapsuleShape3D:
		(s as CapsuleShape3D).radius = r
		(s as CapsuleShape3D).height = maxf(h, r * 2.0 + 0.01)
	elif s is SphereShape3D:
		(s as SphereShape3D).radius = r
	var cs := CollisionShape3D.new()
	cs.shape = s
	cs.position = at
	_hitbox.add_child(cs)
	return cs

# Its fight starts: its bar, its music, and its scream.
func _begin() -> void:
	add_to_group("host_boss")        # (the garrison turns on it: bot.gd _fight_host)
	get_tree().call_group("game", "boss_bar_init", BAR_NAME, 2)
	get_tree().call_group("game", "boss_hp", 1.0)
	get_tree().call_group("game", "resume_music", THEME)
	Sfx.play_3d(self, global_position + Vector3(0.0, 5.0, 0.0), "host_shriek", 8.0, 0.55)
	if _player != null and _player.has_method("add_shake"):
		_player.call("add_shake", 0.3)
	_go("hunt")

func _vanish() -> void:
	if not _relocate():
		global_position = _home
	velocity = Vector3.ZERO

func alert(_pos: Vector3) -> void:
	pass

func melee_swung(_pos: Vector3) -> void:
	pass

# The garrison's side of it (bot.gd _fight_host).
func aim_point() -> Vector3:
	return _heart_pos()

func ring_radius() -> float:
	return 16.0

func melee_reach() -> float:
	return 2.0

func _heart_pos() -> Vector3:
	return _vis.global_transform * HEART_AT

# ================================ THE MODEL ================================

# Her flesh, all of it now: wine-black lacquer grained along its length like a
# root's bark, her light in a web of veins over it and pooled in its pits,
# beating, and the whole of it slowly writhing (COLOR.g how much, COLOR.r how
# much of the web shows).
const FLESH_SHADER := "
shader_type spatial;
uniform vec3 shell : source_color = vec3(0.11, 0.028, 0.06);
uniform vec3 black : source_color = vec3(0.022, 0.016, 0.022);
uniform vec3 glow : source_color = vec3(0.72, 1.0, 0.3);
uniform float pulse = 0.5;
uniform float flash = 0.0;
uniform float writhe = 1.0;
varying float vglow;
float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}
float ridge(vec2 p) {
	return 1.0 - abs(vn(p) * 2.0 - 1.0);
}
void vertex() {
	vglow = COLOR.r;
	float w = sin(TIME * 1.7 + VERTEX.y * 2.3 + VERTEX.x * 1.3) * sin(TIME * 1.1 + VERTEX.z * 2.9);
	VERTEX += NORMAL * w * 0.04 * writhe * COLOR.g;
}
void fragment() {
	float bark = vn(vec2(UV.x * 3.0, UV.y * 0.55));
	float striae = vn(vec2(UV.x * 16.0, UV.y * 1.4));
	float web = pow(ridge(UV * vec2(2.4, 1.0) + 7.3), 10.0);
	float fine = pow(ridge(UV * vec2(7.0, 2.6) + 1.7), 16.0);
	float pits = smoothstep(0.8, 0.92, vn(UV * vec2(4.5, 2.2) + 31.0));
	vec3 n0 = normalize(NORMAL);
	float sheen = pow(1.0 - clamp(dot(n0, normalize(VIEW)), 0.0, 1.0), 2.5);
	vec3 col = mix(black, shell, 0.35 + 0.65 * bark) * (0.75 + 0.35 * striae);
	col = mix(col, vec3(0.03, 0.2, 0.17), sheen * 0.4);
	col = mix(col, vec3(0.3, 0.1, 0.42), sheen * (1.0 - sheen) * 0.5);
	col = mix(col, black, pits * 0.8);
	ALBEDO = col;
	float h = 0.006 * bark + 0.002 * striae + 0.0015 * web - 0.003 * pits;
	vec3 dpx = dFdx(VERTEX);
	vec3 dpy = dFdy(VERTEX);
	vec3 r1 = cross(dpy, n0);
	vec3 r2 = cross(n0, dpx);
	float det = dot(dpx, r1);
	NORMAL = normalize(abs(det) * n0 - 1.6 * sign(det) * (dFdx(h) * r1 + dFdy(h) * r2));
	ROUGHNESS = 0.16 + 0.16 * striae;
	SPECULAR = 0.7;
	CLEARCOAT = 0.6;
	CLEARCOAT_ROUGHNESS = 0.15;
	RIM = 0.4;
	RIM_TINT = 0.6;
	float v = (web * 0.9 + fine * 0.35) * vglow;
	EMISSION = glow * (v * (0.12 + 1.0 * pulse) + pits * vglow * (0.35 + 0.65 * pulse)) + vec3(0.9, 0.7, 0.68) * flash;
}
"

static var _cache := {}            # the meshes, made once a session

func _build_model() -> void:
	var flesh := ShaderMaterial.new()
	flesh.shader = Shader.new()
	flesh.shader.code = FLESH_SHADER
	flesh.set_shader_parameter("glow", COL_GLOW)
	var ivory := Build.mat({
		albedo_color = Color(0.86, 0.8, 0.66), roughness = 0.32, clearcoat_enabled = true, clearcoat = 0.5,
	})
	var shell := Build.mat({
		albedo_color = Color(0.1, 0.025, 0.055), roughness = 0.2, metallic_specular = 0.7, clearcoat_enabled = true,
		clearcoat = 0.7, clearcoat_roughness = 0.15, rim_enabled = true, rim = 0.45, rim_tint = 0.7,
	})
	var glow := Build.mat({shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, albedo_color = COL_GLOW})
	var heart := Build.mat({
		albedo_color = COL_GLOW, emission_enabled = true, emission = COL_GLOW, emission_energy_multiplier = 2.2,
		roughness = 0.2,
	})
	_mats = {"flesh": flesh, "bone": ivory, "plate": ivory, "shell": shell, "glow": glow, "heart": heart}
	if _cache.is_empty():
		_cache = _sculpt()
	_vis = Node3D.new()
	add_child(_vis)
	var body := MeshInstance3D.new()
	body.mesh = _cache["body"]
	body.set_surface_override_material(0, flesh)
	body.set_surface_override_material(1, ivory)
	_vis.add_child(body)
	_crown = Node3D.new()
	_crown.position = Vector3(0.0, 4.4, 0.0)
	_vis.add_child(_crown)
	var cm := MeshInstance3D.new()
	cm.mesh = _cache["crown"]
	cm.position = Vector3(0.0, -4.4, 0.0)
	cm.set_surface_override_material(0, flesh)
	cm.set_surface_override_material(1, ivory)
	_crown.add_child(cm)
	# the knots of bile along its branches (what it throws)
	var sm := SphereMesh.new()
	Build.props(sm, {radius = 1.0, height = 2.0, radial_segments = 10, rings = 6})
	for p: Vector3 in _cache["knots"]:
		var k := MeshInstance3D.new()
		Build.props(k, {mesh = sm, material_override = glow, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
		var r := _rng.randf_range(0.16, 0.24)
		k.scale = Vector3.ONE * r
		k.position = p - Vector3(0.0, 4.4, 0.0)
		_crown.add_child(k)
		_pustules.append([k, r])
	# its heart, open in the front of the core, and its light
	var hm := MeshInstance3D.new()
	Build.props(hm, {mesh = sm, material_override = heart, position = HEART_AT + Vector3(0.0, 0.0, 0.06),
		scale = Vector3(0.3, 0.46, 0.22), cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	_vis.add_child(hm)
	_heart_light = OmniLight3D.new()
	Build.props(_heart_light, {light_color = COL_GLOW, light_energy = 1.0, omni_range = 6.0, position = HEART_AT + Vector3(0.0, 0.0, -0.6),
		light_specular = 0.2})
	_vis.add_child(_heart_light)
	for i in 2:
		_arms.append(_make_arm(i))

# The body and the crown, sculpted (the trunk's strands, the core, the roots,
# the shoulders; the branches, twigs and their ivory points).
func _sculpt() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026120901
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var iv := SurfaceTool.new()
	iv.begin(Mesh.PRIMITIVE_TRIANGLES)
	# the core: a mass bent forward, swelling at the belly
	var core := PackedVector3Array()
	var cr := PackedFloat32Array()
	for k in 16:
		var y := lerpf(-0.2, 4.9, float(k) / 15.0)
		core.append(Vector3(0.05 * sin(y * 1.3), y, -0.12 * sin(y * 0.6)))
		cr.append(lerpf(0.66, 0.5, smoothstep(3.6, 4.9, y)) + 0.22 * exp(-pow((y - 2.6) / 0.9, 2.0)))
	_tube(st, core, cr, 14, 1.7, 0.14, Color(1.0, 1.0, 0.0))
	# its strands, twisted round it
	for s in 6:
		var a0 := TAU * float(s) / 6.0 + 0.2
		var pts := PackedVector3Array()
		var rs := PackedFloat32Array()
		for k in 15:
			var y := lerpf(-0.4, 4.7, float(k) / 14.0)
			var ang := a0 + 0.95 * y / 4.7
			var rad := lerpf(1.3, 0.62, smoothstep(0.0, 2.6, y)) + 0.16 * smoothstep(3.0, 4.6, y)
			pts.append(Vector3(cos(ang) * rad, y, sin(ang) * rad))
			rs.append(lerpf(0.44, 0.3, smoothstep(0.0, 2.6, y)) + 0.04 * sin(y * 4.0 + float(s)))
		_tube(st, pts, rs, 10, float(s) * 3.1, 0.09, Color(0.85, 0.6, 0.0))
	# its roots out over the floor, into it at their ends
	for r in 9:
		var ang := TAU * float(r) / 9.0 + rng.randf_range(-0.2, 0.2)
		var len := rng.randf_range(3.2, 5.2)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var side := dir.cross(Vector3.UP)
		var pts := PackedVector3Array()
		var rs := PackedFloat32Array()
		for k in 11:
			var u := float(k) / 10.0
			var p := dir * lerpf(0.8, len, u) + side * 0.35 * sin(u * 5.0 + float(r))
			p.y = lerpf(0.7, -0.15, smoothstep(0.0, 0.5, u)) + 0.12 * sin(u * 9.0 + float(r) * 2.0) * (1.0 - u)
			if u > 0.85:
				p.y -= (u - 0.85) * 2.4
			pts.append(p)
			rs.append(lerpf(0.4, 0.07, u))
		_tube(st, pts, rs, 8, float(r) * 7.7, 0.1, Color(0.6, 0.0, 0.0))
	# its shoulders, the knots its arms hang from
	for sh: Vector3 in SHOULDER:
		var pts := PackedVector3Array([Vector3(sh.x * 0.2, sh.y - 0.4, sh.z), Vector3(sh.x * 0.6, sh.y - 0.05, sh.z), sh * Vector3(1.05, 1.0, 1.0)])
		_tube(st, pts, PackedFloat32Array([0.4, 0.55, 0.46]), 10, sh.x * 4.0, 0.12, Color(1.0, 0.6, 0.0))
	# its heart's lips: two ivory hooks cradling it
	for sx in [-1.0, 1.0]:
		var base := HEART_AT + Vector3(sx * 0.36, -0.42, 0.1)
		var axis := Vector3(-sx * 0.25, 1.0, -0.25).normalized()
		HostSpine.lathe(iv, [0.0, 0.3, 0.65, 0.9], [0.11, 0.08, 0.04, 0.0], 6, base, axis, Vector3(1.0, 0.0, 0.0).cross(axis).normalized())
	var body := ArrayMesh.new()
	st.index()
	st.generate_normals()
	st.commit(body)
	iv.commit(body)
	# the crown: branches up and out of the trunk's top, curling at their ends,
	# a twig off each, ivory at every point; knots of bile along them
	var cst := SurfaceTool.new()
	cst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var civ := SurfaceTool.new()
	civ.begin(Mesh.PRIMITIVE_TRIANGLES)
	var knots: Array = []
	for b in 7:
		var ang := TAU * float(b) / 7.0 + rng.randf_range(-0.25, 0.25)
		var out := Vector3(cos(ang), 0.0, sin(ang))
		var top := rng.randf_range(6.1, 7.1)
		var far := rng.randf_range(2.2, 3.0)
		var pts := PackedVector3Array()
		var rs := PackedFloat32Array()
		for k in 12:
			var u := float(k) / 11.0
			var p := out * lerpf(0.55, far, pow(u, 0.8)) + out.cross(Vector3.UP) * 0.4 * sin(u * 4.0 + float(b))
			p.y = lerpf(4.2, top, sin(u * PI * 0.5)) - 0.9 * pow(maxf(0.0, u - 0.7) / 0.3, 2.0)
			pts.append(p)
			rs.append(lerpf(0.34, 0.07, u))
		_tube(cst, pts, rs, 8, float(b) * 5.3, 0.1, Color(0.7, 0.4, 0.0))
		var tip := pts[pts.size() - 1]
		var tg := (tip - pts[pts.size() - 2]).normalized()
		HostSpine.lathe(civ, [0.0, 0.35, 0.8], [0.08, 0.05, 0.0], 6, tip - tg * 0.05, tg, tg.cross(Vector3.UP if absf(tg.y) < 0.9 else Vector3.RIGHT).normalized())
		# a twig off it, and its point
		var j := pts[6]
		var tw := (out.rotated(Vector3.UP, rng.randf_range(0.6, 1.0) * (1.0 if b % 2 == 0 else -1.0)) + Vector3.UP * 0.7).normalized()
		var tpts := PackedVector3Array()
		var trs := PackedFloat32Array()
		for k in 6:
			var u := float(k) / 5.0
			tpts.append(j + tw * 1.5 * u + Vector3.UP * 0.25 * sin(u * PI))
			trs.append(lerpf(0.15, 0.035, u))
		_tube(cst, tpts, trs, 6, float(b) * 9.1, 0.08, Color(0.6, 0.2, 0.0))
		var ttip := tpts[tpts.size() - 1]
		HostSpine.lathe(civ, [0.0, 0.3], [0.04, 0.0], 5, ttip, tw, tw.cross(Vector3.UP).normalized())
		knots.append(pts[4] + out * 0.12 + Vector3.UP * 0.18)
		if b % 2 == 0:
			knots.append(pts[8] + Vector3.UP * 0.12)
	var crown := ArrayMesh.new()
	cst.index()
	cst.generate_normals()
	cst.commit(crown)
	civ.commit(crown)
	# a length of arm: knotted, along +Y round the origin at unit size (laid by _place_arms)
	var ast := SurfaceTool.new()
	ast.begin(Mesh.PRIMITIVE_TRIANGLES)
	var apts := PackedVector3Array()
	var ars := PackedFloat32Array()
	for k in 6:
		var u := float(k) / 5.0
		apts.append(Vector3(0.0, u - 0.5, 0.0))
		ars.append([0.86, 1.06, 1.14, 1.04, 0.94, 0.86][k])
	_tube(ast, apts, ars, 10, 0.0, 0.08, Color(0.75, 0.0, 0.0))
	ast.index()
	ast.generate_normals()
	var seg := ArrayMesh.new()
	ast.commit(seg)
	# its hand: three ivory hooks
	var hst := SurfaceTool.new()
	hst.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var a := TAU * float(k) / 3.0
		var radial := Vector3(cos(a), 0.0, sin(a))
		var axis := (Vector3.UP + radial * 0.7).normalized()
		HostSpine.lathe(hst, [0.0, 0.25, 0.55, 0.8], [0.09, 0.07, 0.035, 0.0], 6, radial * 0.05, axis, axis.cross(radial.cross(Vector3.UP).normalized() if radial.cross(Vector3.UP).length() > 0.01 else Vector3.RIGHT).normalized())
	var hand := ArrayMesh.new()
	hst.commit(hand)
	return {"body": body, "crown": crown, "seg": seg, "hand": hand, "knots": knots}

# A tube along `pts` with radii `rs`, `sides` round, gnarled by `amp` (a share
# of its radius) of noise; its texture runs round it in metres (u) and along it
# in metres (v), and every vertex carries `col`. Wound as hostspine.gd lathe.
static func _tube(st: SurfaceTool, pts: PackedVector3Array, rs: PackedFloat32Array, sides: int, seed: float, amp: float, col: Color) -> void:
	var n := pts.size()
	var t0 := (pts[1] - pts[0]).normalized()
	var u := t0.cross(Vector3.UP if absf(t0.y) < 0.9 else Vector3.RIGHT).normalized()
	var circ := 0.0
	for r in rs:
		circ += TAU * r
	circ = maxf(1.0, roundf(circ / float(n)))
	var rows: Array = []
	var along := 0.0
	for k in n:
		var tg: Vector3
		if k == 0:
			tg = (pts[1] - pts[0]).normalized()
		elif k == n - 1:
			tg = (pts[k] - pts[k - 1]).normalized()
		else:
			tg = (pts[k + 1] - pts[k - 1]).normalized()
		u = (u - tg * u.dot(tg)).normalized()
		var v := u.cross(tg)
		if k > 0:
			along += pts[k].distance_to(pts[k - 1])
		var row: Array = []
		for j in sides + 1:
			var th := TAU * float(j) / float(sides)
			var rad := u * cos(th) + v * sin(th)
			var g := 1.0 + amp * (_noise(pts[k] * 1.8 + rad * 0.8 + Vector3(seed, seed * 0.37, 0.0)) * 2.0 - 1.0)
			row.append([pts[k] + rad * rs[k] * g, Vector2(float(j) / float(sides) * circ, along)])
		rows.append(row)
	for k in n - 1:
		for j in sides:
			var A: Array = rows[k][j]
			var B: Array = rows[k + 1][j]
			var C: Array = rows[k][j + 1]
			var D: Array = rows[k + 1][j + 1]
			for e: Array in [A, C, B, C, D, B]:
				st.set_color(col)
				st.set_uv(e[1])
				st.add_vertex(e[0])

static func _hash(x: int, y: int, z: int) -> float:
	var n := x * 374761393 + y * 668265263 + z * 1274126177
	n = (n ^ (n >> 13)) * 1274126177
	return float((n ^ (n >> 16)) & 0xffff) / 65535.0

static func _noise(p: Vector3) -> float:
	var i := Vector3i(floori(p.x), floori(p.y), floori(p.z))
	var f := p - Vector3(i)
	f = f * f * (Vector3(3.0, 3.0, 3.0) - 2.0 * f)
	var x0 := lerpf(lerpf(_hash(i.x, i.y, i.z), _hash(i.x + 1, i.y, i.z), f.x), lerpf(_hash(i.x, i.y + 1, i.z), _hash(i.x + 1, i.y + 1, i.z), f.x), f.y)
	var x1 := lerpf(lerpf(_hash(i.x, i.y, i.z + 1), _hash(i.x + 1, i.y, i.z + 1), f.x), lerpf(_hash(i.x, i.y + 1, i.z + 1), _hash(i.x + 1, i.y + 1, i.z + 1), f.x), f.y)
	return lerpf(x0, x1, f.z)

# ================================ THE ARMS ================================

# An arm: a MultiMesh of its lengths, its hand, and each joint's turn and lift
# (yaw from its facing, pitch from level) with their speeds. The first joint is
# driven toward what the state wants; each after it springs toward the one
# before (CHAIN_K, CHAIN_C), so a swing goes down it as a wave.
func _make_arm(i: int) -> Dictionary:
	var mm := MultiMesh.new()
	Build.props(mm, {transform_format = MultiMesh.TRANSFORM_3D, mesh = _cache["seg"], instance_count = ARM_N})
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _mats["flesh"]
	_vis.add_child(mi)
	var hand := MeshInstance3D.new()
	Build.props(hand, {mesh = _cache["hand"], material_override = _mats["bone"]})
	_vis.add_child(hand)
	var side := -1.0 if i == 0 else 1.0           # (the right arm turns right: yaw down)
	var yaw := PackedFloat32Array()
	var pitch := PackedFloat32Array()
	var vy := PackedFloat32Array()
	var vp := PackedFloat32Array()
	for k in ARM_N:
		yaw.append(side * 0.5)
		pitch.append(-1.1 + 0.08 * float(k))
		vy.append(0.0)
		vp.append(0.0)
	return {"mm": mm, "hand": hand, "side": side, "yaw": yaw, "pitch": pitch, "vy": vy, "vp": vp,
		"pts": PackedVector3Array(), "at": SHOULDER[i]}

# One arm a tick: its root toward (`yaw_t`, `pitch_t`) on a spring as stiff as
# `stiff`, each joint after toward the one before plus `curl`.
func _arm_step(a: Dictionary, yaw_t: float, pitch_t: float, curl: float, stiff: float, delta: float) -> void:
	var yaw: PackedFloat32Array = a["yaw"]
	var pitch: PackedFloat32Array = a["pitch"]
	var vy: PackedFloat32Array = a["vy"]
	var vp: PackedFloat32Array = a["vp"]
	var steps := 2
	var dt := delta / float(steps)
	var c0 := 2.0 * sqrt(stiff) * 0.85
	for s in steps:
		vy[0] += ((yaw_t - yaw[0]) * stiff - vy[0] * c0) * dt
		vp[0] += ((pitch_t - pitch[0]) * stiff - vp[0] * c0) * dt
		yaw[0] += vy[0] * dt
		pitch[0] += vp[0] * dt
		for k in range(1, ARM_N):
			vy[k] += ((yaw[k - 1] - yaw[k]) * CHAIN_K - vy[k] * CHAIN_C) * dt
			vp[k] += ((pitch[k - 1] + curl - pitch[k]) * CHAIN_K - vp[k] * CHAIN_C) * dt
			yaw[k] += vy[k] * dt
			pitch[k] = clampf(pitch[k] + vp[k] * dt, -1.6, 1.6)
	a["yaw"] = yaw
	a["pitch"] = pitch
	a["vy"] = vy
	a["vp"] = vp
	# its joints, in its own space, dragged along the floor where they reach it
	var pts := PackedVector3Array()
	var p: Vector3 = a["at"]
	pts.append(p)
	for k in ARM_N:
		var d := Vector3(-sin(yaw[k]) * cos(pitch[k]), sin(pitch[k]), -cos(yaw[k]) * cos(pitch[k]))
		p = p + d * ARM_SEG
		p.y = maxf(p.y, 0.15 + float(k) * 0.004)
		pts.append(p)
	a["pts"] = pts

# What the state wants of the arms, then each laid along its joints.
func _place_arms(delta: float) -> void:
	for i in _arms.size():
		var a: Dictionary = _arms[i]
		var side: float = a["side"]
		var sway := 0.12 * sin(_t * 0.9 + float(i) * 2.0)
		var yaw_t := side * 0.55 + sway
		var pitch_t := -1.05
		var curl := 0.075
		var stiff := 14.0
		var mine := i == _side
		match _state:
			"wind_whip":
				if mine:
					var u := smoothstep(0.0, WHIP_WIND, _st)
					yaw_t = lerpf(side * 0.55, side * 2.1, u)
					pitch_t = lerpf(-1.05, 0.55, u)
					curl = lerpf(0.075, -0.04, u)
					stiff = 40.0
			"whip":
				if mine:
					var u := smoothstep(0.0, WHIP_TIME, _st)
					yaw_t = lerpf(side * 2.1, -side * 1.3, u)
					pitch_t = lerpf(0.55, -0.12, u)
					curl = -0.02
					stiff = 260.0
			"wind_slam":
				if mine:
					var to := global_transform.affine_inverse() * _slam_at
					yaw_t = atan2(-to.x, -to.z)
					pitch_t = lerpf(-1.05, 1.25, smoothstep(0.0, SLAM_WIND * 0.7, _st))
					curl = -0.05
					stiff = 45.0
			"slam":
				if mine:
					var to := global_transform.affine_inverse() * _slam_at
					yaw_t = atan2(-to.x, -to.z)
					pitch_t = atan2(to.y - 3.6, Vector2(to.x, to.z).length()) - 0.15
					curl = 0.0
					stiff = 320.0
			"recover":
				stiff = 10.0
			"desperate":
				yaw_t = side * 1.15 + 0.15 * sin(_t * 23.0 + float(i))
				pitch_t = 1.1 + 0.12 * sin(_t * 17.0 + float(i) * 1.3)
				curl = -0.03 + 0.05 * sin(_t * 9.0)
				stiff = 70.0
			"grow":
				pitch_t = lerpf(1.3, -1.05, smoothstep(0.3, 1.0, _st / GROW))
				curl = 0.02
				stiff = 30.0
			"dying":
				pitch_t = -1.4
				curl = 0.1
				stiff = 6.0
		_arm_step(a, yaw_t, pitch_t, curl, stiff, delta)
		var pts: PackedVector3Array = a["pts"]
		var mm: MultiMesh = a["mm"]
		for k in ARM_N:
			var d := pts[k + 1] - pts[k]
			var tg := d.normalized() if d.length() > 0.001 else Vector3.DOWN
			var r := lerpf(ARM_R[0], ARM_R[1], float(k) / float(ARM_N - 1))
			mm.set_instance_transform(k, Transform3D(HostSpine._basis(tg, r, d.length() * 1.12), (pts[k] + pts[k + 1]) * 0.5))
		var last := pts[ARM_N] - pts[ARM_N - 1]
		var lt := last.normalized() if last.length() > 0.001 else Vector3.DOWN
		(a["hand"] as MeshInstance3D).transform = Transform3D(HostSpine._basis(lt, 1.0, 1.0), pts[ARM_N] - lt * 0.05)
		# what a round can hit of it: three lengths
		if _hitbox != null and _arm_shapes.size() >= (i + 1) * 3:
			for k in 3:
				var p0 := _vis.transform * pts[k * 5]
				var p1 := _vis.transform * pts[mini(k * 5 + 6, ARM_N)]
				var cs: CollisionShape3D = _arm_shapes[i * 3 + k]
				var dd := p1 - p0
				(cs.shape as CapsuleShape3D).height = maxf(dd.length() + 0.5, 0.8)
				var y := dd.normalized() if dd.length() > 0.001 else Vector3.UP
				var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
				cs.transform = Transform3D(Basis(x, y, x.cross(y)), (p0 + p1) * 0.5)

# Is the arm's length over you this tick?
func _arm_on_you(i: int) -> bool:
	var pts: PackedVector3Array = _arms[i]["pts"]
	var chest := _player.global_position + Vector3(0.0, 1.0, 0.0)
	var feet := _player.global_position + Vector3(0.0, 0.2, 0.0)
	for k in range(3, pts.size()):
		var w := _vis.global_transform * pts[k]
		if w.distance_to(chest) < 1.35 or w.distance_to(feet) < 1.0:
			return true
	return false

# ================================ THE FIGHT ================================

func _physics_process(delta: float) -> void:
	_t += delta
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
		return
	if _dead:
		_dying(delta)
		return
	_hit_flash = maxf(0.0, _hit_flash - delta)
	var flesh := _mats["flesh"] as ShaderMaterial
	flesh.set_shader_parameter("flash", _hit_flash * 4.0)
	# her pulse, racing now
	_beat += delta * (1.5 if not _desperate_done else 2.1)
	var bp := fposmod(_beat, 1.0)
	var hb := clampf(pow(maxf(0.0, sin(bp * TAU)), 6.0) + 0.6 * pow(maxf(0.0, sin((bp - 0.2) * TAU)), 6.0) * float(bp > 0.2), 0.0, 1.0)
	flesh.set_shader_parameter("pulse", hb)
	_heart_light.light_energy = 0.6 + 1.6 * hb
	_st += delta
	_arm_cd -= delta
	_bile_cd -= delta
	_feed_cd -= delta
	_fly_globs(delta)
	var to := _player.global_position - global_position
	to.y = 0.0
	var dist := to.length()
	var want := Vector3.ZERO
	var fighting := _state != "grow"
	if fighting and not Main.enemies_held():
		_garrison(delta)
	_tally_t -= delta
	if _tally_t <= 0.0 and fighting:
		_tally_t = 0.25
		_send_tally()
	_hum_t -= delta
	if _hum_t <= 0.0 and _state == "hunt":
		_hum_t = _rng.randf_range(5.0, 9.0)       # her voice alone now: no hum of his under it
		Sfx.play_3d(self, global_position + Vector3(0.0, 5.0, 0.0), "host_shriek", -2.0, _rng.randf_range(0.42, 0.5))
	match _state:
		"grow":
			if _st >= GROW:
				_begin()
		"hunt":
			_sight(delta)
			if _desperate_due:
				_desperate_due = false
				_go("desperate")
				Sfx.play_3d(self, global_position + Vector3(0.0, 5.0, 0.0), "host_burst", 8.0, 0.7)
				Sfx.play_3d(self, global_position + Vector3(0.0, 5.0, 0.0), "host_shriek", 8.0, 0.6)
				_wave_start()
			else:
				if dist > KEEP:
					want = _route(to.normalized() if dist > 0.1 else Vector3.ZERO, delta) * SPEED
				_face(want if want.length() > 0.1 and dist > KEEP + 3.0 else to, TURN, delta)
				var ahead := _facing().angle_to(to.normalized()) if dist > 0.1 else 0.0
				var whip_ok := _arm_cd <= 0.0 and _los and dist < WHIP_REACH and ahead < 1.3
				var slam_ok := _arm_cd <= 0.0 and _los and dist > SLAM_MIN and dist < SLAM_MAX and ahead < 1.0
				if whip_ok and slam_ok:
					if _rng.randf() < SLAM_ODDS:
						whip_ok = false
					else:
						slam_ok = false
				if whip_ok:
					_side = 0 if _facing().cross(to).y < 0.0 else 1
					_go("wind_whip")
					Sfx.play_3d(self, global_position + Vector3(0.0, 4.0, 0.0), "host_hiss", 4.0, 0.6)
				elif slam_ok:
					_side = 0 if _facing().cross(to).y < 0.0 else 1
					_slam_at = _floor_at(_player.global_position)
					_slam_mark = _mark_ring(_slam_at, SLAM_RADIUS, SLAM_WIND + SLAM_TIME)
					_go("wind_slam")
					Sfx.play_3d(self, global_position + Vector3(0.0, 4.0, 0.0), "host_hiss", 6.0, 0.5)
				elif _bile_cd <= 0.0 and dist > BILE_MIN and dist < BILE_MAX:
					_go("wind_bile")
					Sfx.play_3d(self, global_position + Vector3(0.0, 6.0, 0.0), "host_crouch", 6.0, 0.6)
		"wind_whip":
			_face(to, TURN * 2.0, delta)
			if _st >= WHIP_WIND:
				_go("whip")
				Sfx.play_3d(self, global_position + Vector3(0.0, 3.0, 0.0), "host_whip", 6.0, 0.62)
		"whip":
			if not _did and _st > WHIP_TIME * 0.25 and _arm_on_you(_side):
				_did = true
				_strike_player(WHIP_DMG, _facing().cross(Vector3.UP) * (-1.0 if _side == 0 else 1.0))
			if _st > WHIP_TIME * 0.3 and _st < WHIP_TIME * 0.9:
				_arm_men(_side, WHIP_DMG * 3.0)
			if _st >= WHIP_TIME + 0.1:
				_go("recover")
		"wind_slam":
			if _st >= SLAM_WIND:
				_go("slam")
				Sfx.play_3d(self, global_position + Vector3(0.0, 4.0, 0.0), "host_whip", 6.0, 0.45)
		"slam":
			if not _did and _st >= SLAM_TIME:
				_did = true
				_slam_hit()
			if _st >= SLAM_TIME + 0.2:
				_go("recover")
		"recover":
			if _st >= 0.6:
				_arm_cd = ARM_CD
				_go("hunt")
		"wind_bile":
			_face(to, TURN, delta)
			for pk: Array in _pustules:
				(pk[0] as MeshInstance3D).scale = Vector3.ONE * float(pk[1]) * (1.0 + 0.9 * smoothstep(0.0, BILE_WIND, _st))
			if _st >= BILE_WIND:
				_go("bile")
				_bile_left = BILE_N
				_bile_t = 0.0
		"bile":
			_bile_t -= delta
			if _bile_left > 0 and _bile_t <= 0.0:
				_bile_t = BILE_GAP
				_throw_bile(BILE_N - _bile_left)
				_bile_left -= 1
			if _bile_left <= 0:
				for pk: Array in _pustules:
					(pk[0] as MeshInstance3D).scale = Vector3.ONE * float(pk[1])
				_bile_cd = BILE_CD * (0.7 if _desperate_done else 1.0)
				_go("hunt")
		"desperate":
			_wave_tick()
			if _st >= DESPERATE_TIME:
				_desperate_done = true
				_raise_all()
				_summon()
				if _creep != null and is_instance_valid(_creep):
					_creep.add_patch(global_position, 22.0, -1.0, 0.1)
				_arm_cd = 0.5
				_go("hunt")
	if _state != "grow":
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		else:
			velocity.y = -1.0
		velocity.x = want.x
		velocity.z = want.z
		if not _step_over(Vector3(want.x, 0.0, want.z) * delta):
			move_and_slide()
		if _state == "hunt":
			_unstick(want, delta)
	_gait += delta * Vector2(velocity.x, velocity.z).length() * 1.6
	_body_pose(delta)
	_place_arms(delta)
	_feeder(delta)

func _go(s: String) -> void:
	_state = s
	_st = 0.0
	_did = false

func _facing() -> Vector3:
	return Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))

func _face(dir: Vector3, rate: float, delta: float) -> void:
	if Vector2(dir.x, dir.z).length() < 0.05:
		return
	var want := atan2(-dir.x, -dir.z)
	rotation.y += clampf(angle_difference(rotation.y, want), -rate * delta, rate * delta)

# The whole of it: up out of him as it grows; heaving forward as it hauls
# itself; its crown shuddering in a desperation, drooping as it dies.
func _grow_pose() -> void:
	var u := smoothstep(0.0, 1.0, clampf(_st / GROW, 0.0, 1.0))
	_vis.scale = Vector3.ONE * lerpf(0.2, 1.0, u)
	_vis.position = Vector3(0.0, lerpf(-2.0, 0.0, u), 0.0)

func _body_pose(delta: float) -> void:
	if _state == "grow":
		_grow_pose()
		_vis.rotation = Vector3(_rng.randf_range(-0.03, 0.03), 0.0, _rng.randf_range(-0.03, 0.03)) * (1.0 - _st / GROW)
		return
	var heave := sin(_gait) * 0.07
	var lean := 0.05 * clampf(Vector2(velocity.x, velocity.z).length() / SPEED, 0.0, 1.0) + 0.02 * sin(_t * 0.7)
	_vis.position = Vector3(0.0, heave, 0.0)
	_vis.rotation = Vector3(-lean, 0.0, 0.03 * sin(_gait * 0.5))
	var shake := 0.0
	if _state == "desperate":
		shake = 0.07
	elif _state == "wind_bile":
		shake = 0.02 * smoothstep(0.0, BILE_WIND, _st)
	_crown.rotation = _crown.rotation.lerp(Vector3(_rng.randf_range(-shake, shake), _rng.randf_range(-shake, shake), _rng.randf_range(-shake, shake)), 1.0 - exp(-12.0 * delta))

# ------------------------------------------------------------------ the bile --

func _throw_bile(n: int) -> void:
	var from: Vector3 = (_pustules[n % _pustules.size()][0] as MeshInstance3D).global_position
	var at := _player.global_position
	if _player is CharacterBody3D:
		var v := (_player as CharacterBody3D).velocity
		at += Vector3(v.x, 0.0, v.z) * BILE_FLIGHT * 0.6
	if n > 0:
		var ang := _rng.randf() * TAU
		at += Vector3(cos(ang), 0.0, sin(ang)) * _rng.randf_range(1.0, BILE_SCATTER)
	at = _floor_at(at)
	var glob := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.38
	sm.height = 0.7
	glob.mesh = sm
	glob.material_override = _mats["glow"]
	var lt := OmniLight3D.new()
	Build.props(lt, {light_color = COL_GLOW, light_energy = 1.4, omni_range = 5.0})
	glob.add_child(lt)
	get_tree().current_scene.add_child(glob)
	glob.global_position = from
	_globs.append([glob, from, at, 0.0])
	_mark_ring(at, BILE_RADIUS + 0.6, BILE_FLIGHT)
	Sfx.play_3d(self, from, "host_spit", 4.0, 0.75)

func _fly_globs(delta: float) -> void:
	for i in range(_globs.size() - 1, -1, -1):
		var g: Array = _globs[i]
		var node: MeshInstance3D = g[0]
		g[3] = float(g[3]) + delta
		var u := clampf(float(g[3]) / BILE_FLIGHT, 0.0, 1.0)
		var a: Vector3 = g[1]
		var b: Vector3 = g[2]
		if is_instance_valid(node):
			node.global_position = a.lerp(b, u) + Vector3.UP * (4.0 * BILE_APEX * u * (1.0 - u))
		if u < 1.0:
			continue
		_globs.remove_at(i)
		if is_instance_valid(node):
			node.queue_free()
		Fx.impact(get_tree().current_scene, b + Vector3(0.0, 0.2, 0.0), Vector3.UP, COL_GLOW, 2.0)
		Sfx.play_3d(self, b, "host_squelch", 5.0, 0.6)
		if _creep != null and is_instance_valid(_creep):
			_creep.add_patch(b, BILE_CREEP, BILE_LIFE, 0.08)
		_hit_men(b, BILE_RADIUS, Vector3.ZERO, PI, BILE_DMG * 2.0)
		if _player != null and is_instance_valid(_player) and not _dead:
			var d := _player.global_position - b
			if Vector2(d.x, d.z).length() < BILE_RADIUS and d.y < 2.5 and d.y > -1.5 and _player.has_method("take_damage"):
				_player.call("take_damage", BILE_DMG, b + Vector3(0.0, 0.5, 0.0), self)

# --------------------------------------------------------------- the blows --

func _slam_hit() -> void:
	if _slam_mark != null and is_instance_valid(_slam_mark):
		_slam_mark.queue_free()
	_slam_mark = null
	var scene := get_tree().current_scene
	Fx.impact(scene, _slam_at + Vector3(0.0, 0.2, 0.0), Vector3.UP, Color(0.3, 0.24, 0.2), 3.0)
	Sfx.play_3d(self, _slam_at, "host_erupt", 5.0, 0.8)
	if _creep != null and is_instance_valid(_creep):
		_creep.add_patch(_slam_at, 2.5, BILE_LIFE, 0.08)
	_hit_men(_slam_at, SLAM_RADIUS, Vector3.ZERO, PI, SLAM_DMG * 3.0)
	var d := _player.global_position - _slam_at
	var flat := Vector2(d.x, d.z).length()
	if _player.has_method("add_shake"):
		_player.call("add_shake", clampf(0.4 - flat * 0.03, 0.05, 0.4))
	if flat < SLAM_RADIUS and d.y < 2.5 and d.y > -1.5:
		_strike_player(SLAM_DMG, Vector3(d.x, 0.0, d.z) if flat > 0.1 else _facing())

func _strike_player(dmg: float, away: Vector3) -> void:
	if not _player.has_method("take_damage"):
		return
	_player.call("take_damage", dmg, global_position + Vector3(0.0, 3.0, 0.0), self)
	if _player.has_method("launch"):
		var push := away.normalized() * THROW
		_player.call("launch", Vector3(push.x, THROW * 0.5, push.z))
	Sfx.play_3d(self, _player.global_position, "flesh", 3.0, 0.6)

# The garrison under its blows (host.gd _hit_men).
func _hit_men(at: Vector3, reach: float, dir: Vector3, arc: float, dmg: float) -> void:
	for b in get_tree().get_nodes_in_group("bots"):
		if b == self or not (b is Node3D) or not b.has_method("ally_down") or b.get("_dead") == true or b.is_in_group("infested"):
			continue
		var d := (b as Node3D).global_position - at
		var flat := Vector3(d.x, 0.0, d.z)
		if flat.length() > reach or absf(d.y) > 3.0:
			continue
		if dir != Vector3.ZERO and flat.length() > 1.0 and dir.angle_to(flat.normalized()) > arc:
			continue
		Main._src = "host"
		b.call("take_damage", dmg, (b as Node3D).global_position + Vector3(0.0, 1.2, 0.0))
		Main._src = ""

# The arm through the men in its way.
func _arm_men(i: int, dmg: float) -> void:
	var pts: PackedVector3Array = _arms[i]["pts"]
	for k in range(4, pts.size(), 3):
		_hit_men(_vis.global_transform * pts[k], 1.3, Vector3.ZERO, PI, dmg)

func _mark_ring(at: Vector3, radius: float, t: float) -> MeshInstance3D:
	var mm := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_color = Color(COL_GLOW.r, COL_GLOW.g, COL_GLOW.b, 0.18),
	})
	var cm := CylinderMesh.new()
	Build.props(cm, {top_radius = radius, bottom_radius = radius, height = 0.05, radial_segments = 28, material = mm})
	var mk := MeshInstance3D.new()
	mk.mesh = cm
	mk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(mk)
	mk.global_position = at + Vector3(0.0, 0.1, 0.0)
	var tw := mk.create_tween()
	tw.tween_property(mm, "albedo_color:a", 0.5, t)
	tw.tween_callback(mk.queue_free)
	return mk

func _floor_at(at: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0.0, 3.0, 0.0), at + Vector3(0.0, -8.0, 0.0), 1)
	var ex: Array[RID] = [get_rid()]
	if _player is CollisionObject3D:
		ex.append((_player as CollisionObject3D).get_rid())
	q.exclude = ex
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return h.position if not h.is_empty() else at

# -------------------------------------------------------- its roots, feeding --

func _make_feeds() -> void:
	for i in FEEDS:
		var f := Node3D.new()
		f.set_script(HostSpine)
		Build.props(f, {boss = self, mats = _mats, glow = COL_GLOW, thick = 1.6, low = true, out_time = 0.5,
			spasm = 0.6, spasm_live = 1.6, back_time = 0.35, hp_max = SPINE_HP})
		get_tree().current_scene.add_child(f)
		_feeds.append(f)

func _feeder(delta: float) -> void:
	if _feeds.is_empty():
		if _dead:
			return
		_make_feeds()
	var busy := _state in ["grow", "desperate"] or Main.enemies_held()
	for i in _feeds.size():
		var f: Node = _feeds[i]
		f.call("step", delta, busy, REACH * 1.15, global_position)
		var ang := rotation.y + TAU * (float(i) + 0.5) / float(FEEDS)
		var radial := Vector3(cos(ang), 0.0, sin(ang))
		f.call("draw", global_position + radial * 1.1 + Vector3(0.0, 0.35, 0.0), (radial + Vector3.DOWN * 0.15).normalized())
	if _feed_cd <= 0.0 and not busy:
		for f: Node in _feeds:
			if f.call("idle"):
				_try_feed(f)
				break

func _feeding() -> int:
	var n := 0
	for f: Node in _feeds:
		if f.get("phase") == 1 or f.get("phase") == 2:
			n += 1
	return n

func _infested() -> int:
	var n := 0
	for b in get_tree().get_nodes_in_group("infested"):
		if b.get("_dead") != true:
			n += 1
	return n

# A body it can use: any of the garrison's dead (not a drone), its own fallen
# too, whole (not gored: a pulverized man is hidden), not taken or denied.
func _usable(b: Node) -> bool:
	if b == self or not (b is Node3D) or not b.has_method("ally_down") or b.get("_dead") != true:
		return false
	if b.has_meta("host_taken") or b.has_meta("host_denied") or not (b as Node3D).visible:
		return false
	return b.get("is_gargoyle") != true

func _usable_living(b: Node) -> bool:
	if b == self or not (b is Node3D) or not b.has_method("ally_down") or b.get("_dead") == true:
		return false
	if b.is_in_group("infested") or b.has_meta("host_taken") or b.has_meta("host_denied") or not (b as Node3D).visible:
		return false
	return not (b.get("is_gargoyle") == true or b.get("is_subop") == true or b.get("ambient") == true or float(b.get("rising")) > 0.0)

func _try_feed(f: Node) -> bool:
	_feed_cd = FEED_CD
	if _infested() + _feeding() >= INFESTED_MAX:
		return false
	var best: Node3D = null
	var bd := REACH
	for b in get_tree().get_nodes_in_group("bots"):
		if not _usable(b):
			continue
		var d := global_position.distance_to((b as Node3D).global_position)
		if d < bd:
			bd = d
			best = b
	var alive := false
	if best == null:
		bd = LIVING_REACH
		for b in get_tree().get_nodes_in_group("bots"):
			if not _usable_living(b):
				continue
			var d := global_position.distance_to((b as Node3D).global_position)
			if d < bd:
				bd = d
				best = b
		alive = best != null
	if best == null:
		return false
	f.call("take", best, alive)
	Sfx.play_3d(self, global_position + Vector3(0.0, 1.0, 0.0), "host_spine", 5.0, _rng.randf_range(0.7, 0.8))
	return true

func feed_raised(_f: Node) -> void:
	raised += 1

func spine_cut(_f: Node) -> void:
	if not _dead:
		Sfx.play_3d(self, global_position + Vector3(0.0, 5.0, 0.0), "host_shriek", 4.0, 0.7)

func _drop_feeds() -> void:
	for f: Node in _feeds:
		if is_instance_valid(f):
			f.call("end")
			f.queue_free()
	_feeds.clear()

# ---------------------------------------------------------- the desperation --

# Its light, running out from it over the whole map.
func _wave_start() -> void:
	_wave = MeshInstance3D.new()
	var tm := TorusMesh.new()
	Build.props(tm, {inner_radius = 0.96, outer_radius = 1.0, rings = 128, ring_segments = 4})
	_wave.mesh = tm
	_wave.material_override = Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_color = Color(COL_GLOW.r, COL_GLOW.g, COL_GLOW.b, 0.7),
	})
	_wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(_wave)
	if _player != null and _player.has_method("add_shake"):
		_player.call("add_shake", 0.35)

func _wave_tick() -> void:
	if _wave == null or not is_instance_valid(_wave):
		return
	var u := fposmod(_st, 1.4) / 1.4
	var r := lerpf(2.0, 90.0, u)
	_wave.global_transform = Transform3D(Basis.from_scale(Vector3(r, 0.6, r)), global_position + Vector3(0.0, 0.3, 0.0))
	var wm := _wave.material_override as StandardMaterial3D
	wm.albedo_color.a = 0.7 * (1.0 - u)
	if _st >= DESPERATE_TIME - 0.05:
		_wave.queue_free()
		_wave = null

# Every whole body on the map, up, its; one after another, out from it.
func _raise_all() -> void:
	var main := get_tree().get_first_node_in_group("game")
	if main == null:
		return
	var bodies: Array = []
	for b in get_tree().get_nodes_in_group("bots"):
		if _usable(b):
			bodies.append(b)
	var here := global_position
	bodies.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(here) < b.global_position.distance_to(here))
	if OS.get_environment("HOSTLOG") == "1":
		print("HOSTLOG queen's desperation: %d bodies" % bodies.size())
	for k in bodies.size():
		var b: Node3D = bodies[k]
		b.set_meta("host_taken", true)       # (no root reaches for it while it waits its turn)
		get_tree().create_timer(0.05 * float(k) + 0.02, false).timeout.connect(func() -> void:
			if not is_instance_valid(b) or not b.visible or not is_instance_valid(main):
				return
			var at := b.global_position
			b.visible = false
			main.call("raise_infested", at + Vector3(0.0, 0.3, 0.0), b)
			raised += 1
			Fx.impact(get_tree().current_scene, at + Vector3(0.0, 0.8, 0.0), Vector3.UP, COL_GLOW, 1.4)
			if k % 3 == 0:
				Sfx.play_3d(self, at, "host_squelch", 3.0, _rng.randf_range(0.6, 0.9)))

# Its own Manglers, up out of the floor round it.
func _summon() -> void:
	var map := get_world_3d().navigation_map
	var turn := _rng.randf() * TAU
	for i in MANGLERS:
		var ang := turn + TAU * float(i) / float(MANGLERS)
		var p := global_position + Vector3(cos(ang), 0.0, sin(ang)) * _rng.randf_range(7.0, 10.0)
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			var q := NavigationServer3D.map_get_closest_point(map, p)
			if q != Vector3.ZERO and q.distance_to(p) < 6.0:
				p = q
		var look := _player.global_position
		get_tree().create_timer(0.5 * float(i) + 0.3, false).timeout.connect(func() -> void:
			if _dead or not is_inside_tree():
				return
			Fx.impact(get_tree().current_scene, p + Vector3(0.0, 0.3, 0.0), Vector3.UP, Color(0.08, 0.07, 0.07), 3.0)
			Sfx.play_3d(self, p, "host_erupt", 6.0, 0.6)
			if _creep != null and is_instance_valid(_creep):
				_creep.add_patch(p, 4.0, -1.0, 0.1)
			get_tree().call_group("game", "spawn_infested_mangler", p, look))

# ------------------------------------------------------- the garrison, the tally --

func _garrison(delta: float) -> void:
	_add_t -= delta
	if _add_t > 0.0:
		return
	_add_t = ADD_CD
	var alive := 0
	for b in get_tree().get_nodes_in_group("bots"):
		if b != self and b.get("_dead") != true:
			alive += 1
	var room := mini(2, CROWD - alive)
	var map := get_world_3d().navigation_map
	if room <= 0 or NavigationServer3D.map_get_iteration_id(map) == 0:
		return
	for i in room:
		for t in 20:
			var p := NavigationServer3D.map_get_random_point(map, 1, false)
			var d := p.distance_to(_player.global_position)
			if p == Vector3.ZERO or d < 25.0 or d > 60.0:
				continue
			var r := _rng.randf()
			get_tree().call_group("game", "spawn_add", p + Vector3(0.0, 0.3, 0.0), "brute" if r < 0.1 else ("runner" if r < 0.4 else "rifle"))
			break

func _send_tally() -> void:
	var inf := 0
	var live := 0
	for b in get_tree().get_nodes_in_group("bots"):
		if b == self or b.get("_dead") == true:
			continue
		if b.is_in_group("infested"):
			inf += 1
		else:
			live += 1
	get_tree().call_group("game", "boss_tally", inf, live)

# ------------------------------------------------------------ getting about --

func _sight(delta: float) -> void:
	_sight_t -= delta
	if _sight_t > 0.0:
		return
	_sight_t = 0.2
	var space := get_world_3d().direct_space_state
	var ex: Array[RID] = [get_rid(), _hitbox.get_rid()]
	if _player is CollisionObject3D:
		ex.append((_player as CollisionObject3D).get_rid())
	_los = _clear_line(space, global_position + Vector3(0.0, 3.6, 0.0), _player.global_position + Vector3(0.0, 1.0, 0.0), ex)
	_lane = _los and _clear_line(space, global_position + Vector3(0.0, 0.8, 0.0), _player.global_position + Vector3(0.0, 0.8, 0.0), ex)

# A line clear of the world: what walks (the garrison, its risen) is looked
# past, as the first form's (host.gd _clear_line).
func _clear_line(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, ex: Array[RID]) -> bool:
	var skip: Array[RID] = ex.duplicate()
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	for i in 8:
		q.exclude = skip
		var h := space.intersect_ray(q)
		if h.is_empty():
			return true
		var c: Object = h["collider"]
		if not (c is CharacterBody3D or (c is Node and ((c as Node).is_in_group("bots") or (c as Node).is_in_group("bot_part")))):
			return false
		skip.append(h["rid"])
	return false

func _route(dir: Vector3, delta: float) -> Vector3:
	if _lane and _force_nav <= 0.0:
		_path = PackedVector3Array()
		return dir
	_path_t -= delta
	if _path_t <= 0.0 or _path.is_empty():
		_path_t = 0.6
		var map := get_world_3d().navigation_map
		if NavigationServer3D.map_get_iteration_id(map) == 0:
			return dir
		var from := NavigationServer3D.map_get_closest_point(map, global_position)
		var goal := NavigationServer3D.map_get_closest_point(map, _player.global_position)
		_path = NavigationServer3D.map_get_path(map, from, goal, true)
		_path_i = 1
	while _path_i < _path.size():
		var d := _path[_path_i] - global_position
		d.y = 0.0
		if d.length() > 1.0:
			return d.normalized()
		_path_i += 1
	return dir

func _step_over(motion: Vector3) -> bool:
	if not is_on_floor() or motion.length() < 0.01 or not test_move(global_transform, motion):
		return false
	for h: float in [0.35, STEP_UP]:
		var up := Vector3.UP * h
		if test_move(global_transform, up):
			return false
		var raised_xf := global_transform.translated(up)
		var fwd := motion.normalized() * maxf(motion.length(), 0.5)
		if test_move(raised_xf, fwd):
			continue
		var params := PhysicsTestMotionParameters3D.new()
		params.from = raised_xf.translated(fwd)
		params.motion = Vector3.DOWN * (h + 0.05)
		var res := PhysicsTestMotionResult3D.new()
		if PhysicsServer3D.body_test_motion(get_rid(), params, res) and res.get_collision_normal().y >= 0.7:
			global_position += fwd + Vector3.UP * (h + res.get_travel().y)
			velocity.y = 0.0
			return true
		return false
	return false

# Getting nowhere: the navmesh even where the way looks clear, and after ten
# seconds of it, somewhere else that reaches you.
func _unstick(want: Vector3, delta: float) -> void:
	_force_nav = maxf(0.0, _force_nav - delta)
	_prog_t -= delta
	if _prog_t > 0.0:
		return
	_prog_t = 2.0
	var moved := Vector2(global_position.x - _prog_pos.x, global_position.z - _prog_pos.z).length()
	_prog_pos = global_position
	if moved > SPEED * 0.5 or want.length() < 0.1:
		_stuck_t = maxf(0.0, _stuck_t - 2.0)
		return
	_stuck_t += 2.0
	if _stuck_t >= 2.0 and _force_nav <= 0.0:
		_force_nav = 6.0
		_path = PackedVector3Array()
	if _stuck_t >= 12.0:
		_stuck_t = 0.0
		_relocate()

func _relocate() -> bool:
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0 or _player == null:
		return false
	var goal := NavigationServer3D.map_get_closest_point(map, _player.global_position)
	for i in 40:
		var p := NavigationServer3D.map_get_random_point(map, 1, false)
		if p == Vector3.ZERO:
			continue
		var d := p.distance_to(_player.global_position)
		if d < 18.0 or d > 50.0:
			continue
		var path := NavigationServer3D.map_get_path(map, p, goal, true)
		if path.size() > 1 and path[path.size() - 1].distance_to(goal) < 2.0:
			global_position = p + Vector3(0.0, 0.3, 0.0)
			velocity = Vector3.ZERO
			_path = PackedVector3Array()
			_prog_pos = global_position
			return true
	return false

# ------------------------------------------------------------------ damage --

func is_head_point(point: Vector3) -> bool:
	if _dead or point == Vector3.ZERO:
		return false
	return point.distance_to(_heart_pos()) < 0.65

func take_damage(amount: float, point: Vector3, _attacker: Node = null) -> void:
	if _dead or _state == "grow":
		return
	var garrison := Main._src == "garrison"
	var heart := is_head_point(point)
	if heart:
		amount *= HEART * (1.0 if garrison else Main.head_mult())
		if not garrison:
			get_tree().call_group("game", "note_headshot")
	amount *= Main.mark_mult(self)   # SUNDER (main.gd)
	if garrison:
		amount *= GARRISON_MULT
		garrison_taken += amount
	else:
		amount = Main.execute(amount, _hp, MAX_HP, true, heart)   # EXECUTIONER
	_hp -= amount
	_hit_flash = 0.06
	if point != Vector3.ZERO and _rng.randf() < 0.3:
		Fx.impact(get_tree().current_scene, point, Vector3.UP, Color(0.12, 0.03, 0.06), 0.7)
	get_tree().call_group("game", "boss_hp", clampf(_hp / MAX_HP, 0.0, 1.0))
	if not _desperate_done and _state != "desperate" and _hp <= MAX_HP * DESPERATE_AT:   # (once: struck while it is at it, it went again)
		_desperate_due = true
	if _hp <= 0.0:
		_die()

func _die() -> void:
	if _dead:
		return
	_dead = true
	_go("dying")
	remove_from_group("bots")
	remove_from_group("host_boss")
	if _slam_mark != null and is_instance_valid(_slam_mark):
		_slam_mark.queue_free()
	if _wave != null and is_instance_valid(_wave):
		_wave.queue_free()
	if _hitbox != null:
		_hitbox.queue_free()
		_hitbox = null
	velocity = Vector3.ZERO
	for g: Array in _globs:
		if is_instance_valid(g[0]):
			(g[0] as Node).queue_free()
	_globs.clear()
	_drop_feeds()
	for t in _towers:
		if is_instance_valid(t):
			t.call("fall")
	_towers.clear()
	# all of its own drop with it, the Manglers too
	for b in get_tree().get_nodes_in_group("infested"):
		if b.get("_dead") != true and b.has_method("take_damage"):
			b.call("take_damage", 99999.0, Vector3.ZERO)
	if _creep != null and is_instance_valid(_creep):
		_creep.wither()
	get_tree().call_group("game", "flash_hitmarker", true)
	Sfx.play_3d(self, global_position + Vector3(0.0, 4.0, 0.0), "host_death", 8.0, 0.6)
	Sfx.play_3d(self, global_position + Vector3(0.0, 4.0, 0.0), "host_shriek", 6.0, 0.45)

# It goes down into itself: the crown bowing, the arms falling slack, the
# light going out of it, and it sinks into its own dead floor.
func _dying(delta: float) -> void:
	_st += delta
	var u := smoothstep(0.0, 4.0, _st)
	var flesh := _mats["flesh"] as ShaderMaterial
	flesh.set_shader_parameter("glow", COL_GLOW.lerp(Color(0.02, 0.02, 0.01), smoothstep(0.4, 2.6, _st)))
	flesh.set_shader_parameter("flash", 0.0)
	flesh.set_shader_parameter("writhe", 1.0 - smoothstep(0.0, 2.0, _st))
	(_mats["glow"] as StandardMaterial3D).albedo_color = COL_GLOW.lerp(Color(0.1, 0.11, 0.08), smoothstep(0.5, 2.5, _st))
	(_mats["heart"] as StandardMaterial3D).emission_energy_multiplier = 2.2 * (1.0 - smoothstep(0.3, 2.0, _st))
	_heart_light.light_energy = 1.2 * (1.0 - smoothstep(0.3, 2.0, _st))
	_crown.rotation = Vector3(0.5 * u, 0.0, 0.2 * u) + Vector3(_rng.randf_range(-1.0, 1.0), 0.0, _rng.randf_range(-1.0, 1.0)) * 0.02 * (1.0 - u)
	_vis.position = Vector3(0.0, -2.2 * smoothstep(1.5, 6.0, _st), 0.0)
	_vis.rotation = Vector3(-0.25 * u, 0.0, 0.1 * u)
	if _rng.randf() < delta * 6.0 * (1.0 - u):
		Fx.blood(get_tree().current_scene, global_position + Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(1.0, 4.0), _rng.randf_range(-1.0, 1.0)), Vector3.UP, 1.0, [], false)
	_place_arms(delta)
	if not _did and _st >= 2.2:
		_did = true
		get_tree().call_group("game", "stop_music")
		get_tree().call_group("game", "on_boss_killed")
	if _st > 7.0:
		set_physics_process(false)
		_vis.visible = false

class Hitbox extends StaticBody3D:
	var body: Node
	var _dead: bool:
		get:
			return body == null or not is_instance_valid(body) or body.get("_dead") == true

	func take_damage(amount: float, point: Vector3, attacker: Node = null) -> void:
		if body != null and is_instance_valid(body):
			body.take_damage(amount, point, attacker)

	func is_head_point(point: Vector3) -> bool:
		return body != null and is_instance_valid(body) and bool(body.is_head_point(point))
