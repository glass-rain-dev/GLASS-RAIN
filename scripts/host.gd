extends CharacterBody3D
# THE HOST. What the parasite becomes when it wins: a man it took and did not
# burst out of, but refined - three and a half metres, long-limbed, upright, his
# face kept and calm (hostbody.gd has the body). It hunts you on foot, at a
# glide just quicker than your walk and well short of your sprint, and it is
# never still: you can kite it, never lose it.
#
# Close in, it lashes: the long tail-spine comes round through the arc in front
# of it at chest height (LASH). Further off, it drops onto all fours - the snap
# from elegant to animal is the warning - and pounces, an arc onto where you
# are going, the ground there marked (POUNCE). After a pounce it has to stand
# up again, slowly: that is the opening.
#
# Its head is its weak point (HEADSHOT). It is a boss: the bar across the top
# of the screen, the quarters notched where it will turn desperate.

const Sfx = preload("res://scripts/sfx.gd")
const Main = preload("res://scripts/main.gd")
const Fx = preload("res://scripts/fx.gd")
const Bot = preload("res://scripts/bot.gd")
const HostBody = preload("res://scripts/hostbody.gd")
const Creep = preload("res://scripts/creep.gd")
const Projectile = preload("res://scripts/projectile.gd")
const Cutscene = preload("res://scripts/cutscene.gd")
const Build = preload("res://scripts/build.gd")

const MAX_HP := 15000.0
const HEADSHOT := 1.75
const OPEN_MULT := 1.3             # getting up from a pounce: the opening
const SPEED := 7.5                 # a glide: your walk is 9.1, your sprint 16.4
const TURN := 3.2
const GRAVITY := 22.0
const STRIDE := 0.85               # a foot's travel either side of the hip
const STEP_UP := 0.7
const COL_GLOW := Color(0.72, 1.0, 0.3)

const LASH_REACH := 6.0            # from its feet: the tail's sweep
const LASH_ARC := 1.6              # rad either side of where it faces
const LASH_WIND := 0.4
const LASH_TIME := 0.32
const LASH_HIGH := 3.6             # up over a jump
const LASH_DMG := 30.0
const LASH_CD := 1.3
const POUNCE_MIN := 8.0
const POUNCE_MAX := 22.0
const POUNCE_WIND := 0.55          # down on all fours, the mark on the ground
const POUNCE_AIR := 0.7
const POUNCE_ARC := 3.2            # how high over the straight line it goes
const POUNCE_RADIUS := 3.4
const POUNCE_HIGH := 3.0
const POUNCE_DMG := 42.0
const POUNCE_CD := 5.0
const LAND_TIME := 0.3
const RISE_TIME := 1.1             # standing up again after it (OPEN_MULT)
const THROW := 9.0
const EMERGE := 2.6                # up out of the ground, at the start
const SPIT_MIN := 11.0            # the spore mortar: lobbed off the tail's tip onto where you are going
const SPIT_MAX := 34.0
const SPIT_WIND := 0.6
const SPIT_FLIGHT := 1.15
const SPIT_RADIUS := 3.0           # its splash
const SPIT_DMG := 18.0
const SPIT_CREEP := 4.5            # and the creep it leaves (SPIT_LIFE seconds)
const SPIT_LIFE := 45.0
const SPIT_CD := 6.5
const DIG := 0.8                   # down into its creep...
const UNDER_SPEED := 24.0          # ...through it...
const SURFACE := 0.75              # ...and up under you, the ground there seething first
const ERUPT_RADIUS := 3.2
const ERUPT_DMG := 26.0
const BURROW_CD := 9.0
const START_CREEP := 10.0          # the patch it rises out of
const RING := [24.0, 28.0, 32.0, 36.0]   # its reach for the dead: grows at each desperation, never shrinks
const BURST_TIME := 2.2             # the desperation: rooted, the ring on the ground, then everything in it is its
const TOWERS_PER := 2
const TOWER_MAX := 6
const FEED_CD := 1.0               # between bodies: the dead come first to it
const SPINE_OUT := 0.3
const SPASM := 1.0                 # the body jerking on the end of it (your window to cut the spine)
const SPASM_LIVE := 3.0            # ...a living man, fighting it: three times as long (2026-11-29, asked for: it takes the living too, slower, the dead first)
const SPINE_BACK := 0.3
const SPINE_HP := 140.0           # shoot the spine while the body jerks on it: cut, the body is denied it for good
const STAGGER := 0.9               # (and it reels: OPEN_MULT)
const INFESTED_MAX := 30
const CROWD := 20                  # the garrison keeps coming while fewer stand (its own count among them)
const ADD_CD := 2.5

const BURST_AT := [0.75, 0.5, 0.25]
const THEME := 19                  # music.gd: LULLABY, his cradle song...
const THEME_HOT := 20              # ...and the same, desperate (from its second desperation)

var _dead := false
var is_boss := true                 # (main sends a boss that falls out of the world to _vanish)
var _home := Vector3.ZERO
var _hp := MAX_HP
var _player: Node3D
var _state := "emerge"
var _st := 0.0
var _did := false
var _lash_cd := 2.0
var _pounce_cd := 3.0
var _spit_cd := 4.0
var _burrow_cd := 6.0
var _unseen_t := 0.0
var _creep = null                  # its field (creep.gd)
var _globs: Array = []             # spores in flight: [node, from, to, t]
var _dig_from := Vector3.ZERO
var _dig_to := Vector3.ZERO
var _under_t := 0.0
var _glim: OmniLight3D             # what moves under the creep
var _puff_t := 0.0
var _feed_cd := 3.0
var _corpse: Node3D
var _corpse_at := Transform3D.IDENTITY
var _spine: Node3D                 # the spine it raises the dead with (_draw_spine): its parts hang under this
var _spine_verts: MultiMeshInstance3D
var _spine_core: MultiMeshInstance3D
var _spine_tip: MeshInstance3D
var _spine_beads: Array = []
var _spine_lamp: OmniLight3D
var _spine_len := 0.0              # 0 in .. 1 reaching the body
var _spine_hit: SpineHit
var _spine_hp := SPINE_HP
var _feed_phase := 0              # the dead, alongside all else (_feeder): 0 idle, 1 the spine going out, 2 the body jerking on it, 3 the spine coming back
var _feed_t := 0.0
var _feed_live := false            # the one on the spine was alive when it took him
var _spine_to := Vector3.ZERO      # where the spine ends (the body, or where it let go of one)
var raised := 0                    # bodies it has raised (probes count them)
var _add_t := 4.0
var _ring_i := 0                   # desperations so far
var _burst_due := false
var _towers: Array = []
var _intro_done := false
var _hum_t := 5.0
var _tally_t := 0.0                # the boss bar's INFESTED / GARRISON line, refreshed a few times a second
var _ring: MeshInstance3D            # its reach, on the ground round it
var _ring_r := 0.0
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _hit_flash := 0.0
var _beat := 0.0                   # her pulse (the veins' glow)
var _ph_prev := [0.0, 0.0]         # each foot's gait phase last tick (its footfall)

# hunting
var _los := false
var _lane := false
var _sight_t := 0.0
var _path := PackedVector3Array()
var _path_t := 0.0
var _path_i := 0
var _stuck_t := 0.0
var _force_nav := 0.0
var _side_t := 0.0
var _side_dir := Vector3.ZERO
var _nav_check := 6.5
var _prog_pos := Vector3.ZERO
var _prog_t := 2.0

# the pounce
var _jump_from := Vector3.ZERO
var _jump_to := Vector3.ZERO
var _mark: MeshInstance3D
var _lash_side := 1.0

# the pose
var _gait := 0.0
var _gait_w := 0.0
var _spd := 0.0
var _quad := 0.0                   # down on all fours
var _air := 0.0                    # stretched out in a leap
var _kneel := 0.0                  # knelt (sinking, rising, dying)
var _sink := 1.0                   # 0 up, 1 gone into the ground
var _lash := 0.0                   # the tail's sweep: -1 drawn back to one side .. 1 through
var _arch := 0.0                   # the tail up over its shoulder (the spit)
var _flare := 0.0                  # her wings thrown open (a desperation)
var _heart: OmniLight3D            # her light, shining: the knot in his breast...
var _orb: OmniLight3D              # ...and the orb on the tail
var _look := Vector3.FORWARD
var _rig: Node3D
var _sk: Skeleton3D
var _mats := {}
var _rest: Array = []

var _move_shape: CollisionShape3D
var _hitbox: Hitbox
var _parts: Array = []             # [CollisionShape3D, bone, from, to (in the bone's space), radius]
const HITBOX_LAYER := 1 << 9

func _ready() -> void:
	add_to_group("bots")
	_rng.randomize()
	_player = get_tree().get_first_node_in_group("player")
	floor_snap_length = STEP_UP + 0.05
	_rest = HostBody.rests()
	_build_model()
	_move_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 3.0
	_move_shape.shape = cap
	_move_shape.position.y = 1.5
	add_child(_move_shape)
	_hitbox = Hitbox.new()
	Build.props(_hitbox, {body = self, collision_layer = HITBOX_LAYER, collision_mask = 0})
	_hitbox.add_to_group("bot_part")
	add_child(_hitbox)
	# what a round can hit: the head, the chest and waist, the limbs, the tail
	var T := HostBody.TAIL
	_part(HostBody.SKULL, Vector3(0.0, 0.02, -0.03), Vector3(0.0, 0.28, 0.0), 0.185)
	_part(HostBody.RIBS, Vector3(0.0, -0.1, 0.0), Vector3(0.0, 0.34, 0.0), 0.24)
	_part(HostBody.LOIN, Vector3(0.0, -0.32, 0.0), Vector3(0.0, 0.12, 0.0), 0.17)
	for side in 2:
		var th: int = HostBody.LEG_R if side == 0 else HostBody.LEG_L
		var ua: int = HostBody.ARM_R if side == 0 else HostBody.ARM_L
		_part(th, Vector3.ZERO, Vector3(0.0, -HostBody.THIGH, 0.0), 0.12)
		_part(th + 1, Vector3.ZERO, Vector3(0.0, -HostBody.SHIN, 0.0), 0.08)
		_part(ua, Vector3.ZERO, Vector3(0.0, -HostBody.UPPER, 0.0), 0.08)
		_part(ua + 1, Vector3.ZERO, Vector3(0.0, -HostBody.FOREARM - 0.3, 0.0), 0.07)
	for i in 6:
		var r := lerpf(0.13, 0.06, float(i) / 5.0)
		_part(T + i, Vector3.ZERO, Vector3(0.0, 0.0, HostBody.TAIL_SEG), r)
	_creep = Creep.new()
	get_tree().current_scene.add_child.call_deferred(_creep)
	_home = global_position
	_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	Build.props(tm, {inner_radius = 0.985, outer_radius = 1.0, rings = 96, ring_segments = 4})
	_ring.mesh = tm
	var rm := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_color = Color(COL_GLOW.r, COL_GLOW.g, COL_GLOW.b, 0.0),
	})
	Build.props(_ring, {
		material_override = rm, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, top_level = true,
	})
	add_child(_ring)
	_prog_pos = global_position
	_kneel = 1.0
	_pose(0.016)
	_place_parts()
	get_tree().call_group("game", "boss_bar_init", "THE HOST")
	get_tree().call_group("game", "claim_music", THEME)
	Sfx.play_3d(self, global_position, "host_burrow", 4.0, 0.8)

func _part(bone: int, a: Vector3, b: Vector3, r: float) -> void:
	var cs := CollisionShape3D.new()
	var c := CapsuleShape3D.new()
	c.radius = r
	c.height = maxf(a.distance_to(b) + r * 2.0, r * 2.0 + 0.01)
	cs.shape = c
	_hitbox.add_child(cs)
	_parts.append([cs, bone, a, b, r])

# Fallen out of the world: back onto ground that reaches you.
func _vanish() -> void:
	if not _relocate():
		global_position = _home
	velocity = Vector3.ZERO

# The garrison's interface (it answers none of it).
func alert(_pos: Vector3) -> void:
	pass

func melee_swung(_pos: Vector3) -> void:
	pass

# ================================ THE MODEL ================================

func _build_model() -> void:
	var tex: Dictionary = Bot._rig_textures()
	# the one body: his skin and her lacquer, and the frayed line between them
	var body := ShaderMaterial.new()
	body.shader = Shader.new()
	body.shader.code = BODY_SHADER
	body.set_shader_parameter("skin_tex", tex["skin"]["albedo"])
	body.set_shader_parameter("skin_nrm", tex["skin"]["normal"])
	body.set_shader_parameter("glow", COL_GLOW)
	# her ivory: only where she comes to a point
	var plate := Build.mat({
		albedo_color = Color(0.9, 0.85, 0.71), roughness = 0.3, clearcoat_enabled = true, clearcoat = 0.5,
		normal_enabled = true,
	})
	plate.normal_texture = tex["plate"]["normal"]
	plate.normal_scale = 0.2
	plate.uv1_scale = Vector3(3.0, 3.0, 3.0)
	# ...and the same grown as horn grows, for every point of hers (IVORY_SHADER)
	var ivory := ShaderMaterial.new()
	ivory.shader = Shader.new()
	ivory.shader.code = IVORY_SHADER
	# her lacquer, plain (her fingers on his chest): wine so deep it is nearly black
	var shell := Build.mat({
		albedo_color = Color(0.13, 0.035, 0.075), roughness = 0.2, metallic_specular = 0.7, clearcoat_enabled = true,
		clearcoat = 0.7, clearcoat_roughness = 0.15, rim_enabled = true, rim = 0.45, rim_tint = 0.7,
		emission_enabled = true, emission = Color.BLACK,
	})
	# her veil: the membrane of her wings (VEIL_SHADER), her light in its veins
	var veil := ShaderMaterial.new()
	veil.shader = Shader.new()
	veil.shader.code = VEIL_SHADER
	veil.set_shader_parameter("glow", COL_GLOW)
	var flesh := Build.mat({albedo_color = Color(0.3, 0.04, 0.06), roughness = 0.28, metallic_specular = 0.6})
	var glow := Build.mat({shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, albedo_color = COL_GLOW})
	var vein := Build.mat({shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, albedo_color = COL_GLOW * 0.7})   # (beats: _physics_process)
	var eye := Build.mat({
		albedo_color = Color(0.3, 0.24, 0.08), roughness = 0.3, emission_enabled = true,
		emission = Color(0.95, 0.72, 0.2), emission_energy_multiplier = 0.45,
	})   # the glint at the bottom of each hollow: a hint of yellow
	var socket := Build.mat({albedo_color = Color(0.3, 0.2, 0.19), roughness = 0.8})   # the sockets, in shadow
	var dark := Build.mat({albedo_color = Color(0.03, 0.018, 0.028), roughness = 0.35})   # the hollows of his eyes
	var metal := Build.mat({albedo_color = Color(0.83, 0.66, 0.34), metallic = 0.9, roughness = 0.3})   # the pendant: gold
	_mats = {"body": body, "plate": ivory, "bone": plate, "shell": shell, "veil": veil, "flesh": flesh, "glow": glow,
		"vein": vein, "eye": eye, "socket": socket, "dark": dark, "metal": metal}
	_rig = Node3D.new()
	add_child(_rig)
	_sk = HostBody.skeleton()
	_rig.add_child(_sk)
	var built: Dictionary = HostBody.mesh()
	var mi := MeshInstance3D.new()
	mi.mesh = built["mesh"]
	var slots: Array = built["slots"]
	for i in slots.size():
		mi.set_surface_override_material(i, _mats.get(slots[i], dark))
	_sk.add_child(mi)
	# her light is a light: the knot in his breast and the orb on the tail shine
	# on him and on the ground under him
	_heart = _her_light(HostBody.RIBS, Vector3(0.0, 0.135, -0.3), 1.3)
	_orb = _her_light(HostBody.TAIL + HostBody.TAIL_N - 1, Vector3(0.0, 0.0, HostBody.TAIL_SEG + 0.05), 2.4)

func _her_light(bone: int, at: Vector3, reach: float) -> OmniLight3D:
	var hold := BoneAttachment3D.new()
	_sk.add_child(hold)
	hold.bone_idx = bone
	var lt := OmniLight3D.new()
	Build.props(lt, {light_color = COL_GLOW, light_energy = 0.2, omni_range = reach, position = at, light_specular = 0.1})
	hold.add_child(lt)
	return lt

# The one body (hostbody.gd "body"): his skin and her lacquer on one surface.
# Each point carries how far it is hers (its colour's red, hostbody.gd _hers)
# and which way her tongues run there (green: 0 round him, 1 along a limb);
# this frays the line between the two into those tongues and puts her light in
# the line itself, beating. Her side is mottled and grained the way her
# tongues run, veined with her light, and at a glancing angle has a beetle's
# sheen; his is skin, veined darker where she is near, her capillaries creeping
# into it ahead of her. All of it is in relief (the bump at the end): she
# stands proud of him at her edge, and her veins and grain stand in her.
const BODY_SHADER := "
shader_type spatial;
uniform sampler2D skin_tex : source_color, repeat_enable;
uniform sampler2D skin_nrm : hint_normal, repeat_enable;
uniform vec3 skin : source_color = vec3(0.86, 0.77, 0.73);
uniform vec3 shell : source_color = vec3(0.13, 0.035, 0.075);
uniform vec3 glow : source_color = vec3(0.72, 1.0, 0.3);
uniform float pulse = 0.5;
uniform float flash = 0.0;
varying vec2 mv;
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
	mv = COLOR.rg;
}
void fragment() {
	vec2 fq = mix(vec2(2.5, 30.0), vec2(34.0, 2.5), mv.y);
	float m = mv.x + (vn(UV * fq) - 0.5) * 0.8 + (vn(UV * 60.0) - 0.5) * 0.1;
	float her = smoothstep(0.48, 0.52, m);
	float lip = smoothstep(0.42, 0.56, m);
	float seam = (1.0 - smoothstep(0.0, 0.045, abs(m - 0.5))) * step(0.03, mv.x) * step(mv.x, 0.97);
	float web = pow(ridge(UV * 7.0 + 11.3), 14.0);
	float striae = vn(UV * fq * 5.0);
	float near = smoothstep(0.12, 0.5, m) * (1.0 - her);
	float cap = pow(ridge(UV * 19.0 + 3.1), 10.0) * near;
	vec3 sk = skin * texture(skin_tex, UV * 2.2).rgb;
	sk = mix(sk, sk * vec3(0.72, 0.6, 0.66), near);
	sk = mix(sk, shell * 1.6, cap * 0.7);
	vec3 n0 = normalize(NORMAL);
	float sheen = pow(1.0 - clamp(dot(n0, normalize(VIEW)), 0.0, 1.0), 2.5);
	vec3 sh = shell * (0.7 + 0.5 * vn(UV * 3.0 + 5.0) + 0.25 * striae);
	sh = mix(sh, vec3(0.03, 0.2, 0.17), sheen * 0.45);
	sh = mix(sh, vec3(0.3, 0.1, 0.42), sheen * (1.0 - sheen) * 0.6);
	ALBEDO = mix(sk, sh, her);
	float h = 0.0022 * lip + her * (0.0007 * web + 0.0005 * striae) - 0.0006 * cap;
	vec3 dpx = dFdx(VERTEX);
	vec3 dpy = dFdy(VERTEX);
	vec3 r1 = cross(dpy, n0);
	vec3 r2 = cross(n0, dpx);
	float det = dot(dpx, r1);
	NORMAL = normalize(abs(det) * n0 - 1.6 * sign(det) * (dFdx(h) * r1 + dFdy(h) * r2));
	NORMAL_MAP = texture(skin_nrm, UV * 2.2).rgb;
	NORMAL_MAP_DEPTH = 0.35 * (1.0 - her);
	ROUGHNESS = mix(0.5, 0.2 + 0.12 * striae, her);
	SPECULAR = mix(0.4, 0.7, her);
	CLEARCOAT = 0.6 * her;
	CLEARCOAT_ROUGHNESS = 0.15;
	RIM = mix(0.25, 0.4, her);
	RIM_TINT = 0.6;
	EMISSION = glow * (seam * (0.2 + 0.8 * pulse) + web * her * (0.01 + 0.06 * pulse)) + vec3(0.9, 0.7, 0.68) * flash;
}
"

# Her ivory (hostbody.gd "plate": every point she comes to, each a tube whose
# texture runs from its root): grown as horn grows, ringed round and grained
# along, in relief, and stained with her wine for the first hand's breadth out
# of the body, so no point of hers is stuck on: each one comes out of her.
const IVORY_SHADER := "
shader_type spatial;
uniform vec3 ivory : source_color = vec3(0.9, 0.85, 0.71);
uniform vec3 stain : source_color = vec3(0.16, 0.04, 0.08);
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
void fragment() {
	float rings = vn(vec2(UV.x * 5.0, UV.y * 120.0));
	float grain = vn(vec2(UV.x * 150.0, UV.y * 5.0));
	float root = 1.0 - smoothstep(0.0, 0.065, UV.y + (rings - 0.5) * 0.02);
	vec3 c = ivory * (0.84 + 0.16 * grain) * (0.9 + 0.1 * rings);
	ALBEDO = mix(c, stain, root * 0.9);
	vec3 n0 = normalize(NORMAL);
	float h = 0.0005 * rings + 0.0004 * grain;
	vec3 dpx = dFdx(VERTEX);
	vec3 dpy = dFdy(VERTEX);
	vec3 r1 = cross(dpy, n0);
	vec3 r2 = cross(n0, dpx);
	float det = dot(dpx, r1);
	NORMAL = normalize(abs(det) * n0 - 1.4 * sign(det) * (dFdx(h) * r1 + dFdy(h) * r2));
	ROUGHNESS = mix(0.3, 0.2, root);
	SPECULAR = 0.55;
	CLEARCOAT = 0.5;
	CLEARCOAT_ROUGHNESS = 0.2;
	RIM = 0.2;
	RIM_TINT = 0.5;
}
"

# Her wings' membrane (hostbody.gd _fan: its texture runs one cell per gap
# between two rays across, and root to hem up): deep wine, thinning and
# lightening to the hem, lit through from behind, with a beetle's sheen at a
# glancing angle. It is veined as an insect's wing is: a main vein midway
# between two rays, finer ones beside it, cross-veins making cells of it, all
# of them wandering a little, her light going out along them with each beat.
# The hem is frayed: eaten back in small tears, her veins left standing across
# them as threads.
const VEIL_SHADER := "
shader_type spatial;
render_mode cull_disabled;
uniform vec3 tint : source_color = vec3(0.24, 0.03, 0.08);
uniform vec3 glow : source_color = vec3(0.72, 1.0, 0.3);
uniform float pulse = 0.5;
uniform float flash = 0.0;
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
void fragment() {
	float u = fract(UV.x);
	float v = UV.y;
	float w = (vn(UV * vec2(3.0, 9.0)) - 0.5) * 0.07;
	float main = 1.0 - smoothstep(0.0, 0.022, abs(u - 0.5 + w));
	float fine = 1.0 - smoothstep(0.0, 0.05, abs(fract(u * 4.0 + w * 4.0) - 0.5));
	float rung = 1.0 - smoothstep(0.0, 0.07, abs(fract(v * 11.0 + floor(UV.x * 4.0) * 0.37 + w * 6.0) - 0.5));
	float vein = max(max(main, fine * 0.7), rung * 0.35) * smoothstep(0.04, 0.2, v);
	float thin = smoothstep(0.45, 1.0, v);
	float fray = vn(UV * vec2(9.0, 26.0)) + 0.5 * vn(UV * vec2(23.0, 60.0));
	float cut = v - 0.955 + (fray - 0.75) * 0.09;
	if (cut > 0.0 && max(main, fine * 0.7) < 0.5) {
		discard;
	}
	float hem = smoothstep(-0.035, 0.0, cut);
	float sheen = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.5);
	vec3 c = mix(tint * 0.45, tint * 1.25, thin) * (1.0 - 0.5 * vein);
	c = mix(c, vec3(0.03, 0.17, 0.15), sheen * 0.3);
	ALBEDO = mix(c, tint * 2.0, hem * 0.5);
	ROUGHNESS = 0.3;
	SPECULAR = 0.6;
	float wave = 0.5 + 0.5 * sin(v * 5.0 - TIME * 2.4);
	EMISSION = glow * vein * (0.04 + 0.4 * pulse * (0.5 + 0.5 * wave)) * (0.3 + 0.7 * v) + tint * (0.5 * sheen) + vec3(flash);
	BACKLIGHT = vec3(0.22, 0.03, 0.05) * (0.4 + 0.6 * thin);
}
"

# ============================== THE CREATURE ==============================

func _physics_process(delta: float) -> void:
	_t += delta
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
		return
	if _dead:
		if _feed_phase != 0:
			_end_feed()
			_draw_spine()
		_dying(delta)
		return
	_hit_flash = maxf(0.0, _hit_flash - delta)
	(_mats["body"] as ShaderMaterial).set_shader_parameter("flash", _hit_flash * 4.0)
	(_mats["shell"] as StandardMaterial3D).emission = Color(0.9, 0.55, 0.6) * (_hit_flash * 4.0)
	(_mats["veil"] as ShaderMaterial).set_shader_parameter("flash", _hit_flash * 2.5)
	# her pulse, in every vein of him: two beats and a
	# rest, quicker with each desperation
	_beat += delta * (0.9 + 0.3 * float(_ring_i))
	var bp := fposmod(_beat, 1.0)
	var hb := pow(maxf(0.0, sin(bp * TAU)), 6.0) + 0.6 * pow(maxf(0.0, sin((bp - 0.2) * TAU)), 6.0) * float(bp > 0.2)
	(_mats["vein"] as StandardMaterial3D).albedo_color = COL_GLOW * (0.45 + 0.55 * clampf(hb, 0.0, 1.0))
	(_mats["veil"] as ShaderMaterial).set_shader_parameter("pulse", clampf(hb, 0.0, 1.0))
	(_mats["body"] as ShaderMaterial).set_shader_parameter("pulse", clampf(hb, 0.0, 1.0))
	_heart.light_energy = 0.05 + 0.3 * clampf(hb, 0.0, 1.0)
	_orb.light_energy = 0.25 + 0.15 * clampf(hb, 0.0, 1.0)
	_st += delta
	_lash_cd -= delta
	_pounce_cd -= delta
	_spit_cd -= delta
	_feed_cd -= delta
	_hum_t -= delta
	if _hum_t <= 0.0 and _state == "hunt":
		_hum_t = _rng.randf_range(7.0, 12.0)   # calm: a man humming, and under it, her
		Sfx.play_3d(self, global_position + Vector3(0.0, 3.2, 0.0), "host_hum", 3.0, _rng.randf_range(0.95, 1.05))
	if _state != "emerge" and not Main.enemies_held():
		_garrison(delta)
	_tally_t -= delta
	if _tally_t <= 0.0:
		_tally_t = 0.25
		_send_tally()
	_burrow_cd -= delta
	_unseen_t = 0.0 if _los else _unseen_t + delta
	_fly_globs(delta)
	var to := _player.global_position - global_position
	to.y = 0.0
	var dist := to.length()
	var want := Vector3.ZERO
	var airborne := false
	if _state != "emerge" and Main.enemies_held():
		_go("hunt")
	else:
		_sight(delta)
		match _state:
			"emerge":
				_sink = 1.0 - smoothstep(0.0, EMERGE * 0.75, _st)
				_kneel = 1.0 - smoothstep(EMERGE * 0.6, EMERGE, _st)
				if not _did and _st > 0.3:
					_did = true
					Fx.impact(get_tree().current_scene, global_position + Vector3(0.0, 0.3, 0.0), Vector3.UP, Color(0.3, 0.24, 0.18), 3.0)
					if _creep != null and _creep.is_inside_tree():
						_creep.add_patch(global_position, START_CREEP, -1.0, 0.1)
				if _st >= EMERGE:
					_sink = 0.0
					_kneel = 0.0
					if Main._story and not _intro_done:
						_intro_done = true     # risen, it (they) have things to say to you first
						get_tree().create_timer(0.4, false).timeout.connect(func() -> void:
							if is_inside_tree() and not _dead:
								Cutscene.play(get_tree(), Cutscene.host_intro()))
					_go("hunt")
			"hunt":
				want = _route(to.normalized() if dist > 0.1 else Vector3.ZERO, delta) * SPEED
				if _side_t > 0.0:
					_side_t -= delta
					want = _side_dir * SPEED
				_face(want if want.length() > 0.1 else to, TURN, delta)
				if _los:
					var ahead := _facing().angle_to(to.normalized()) if dist > 0.1 else 0.0
					if _lash_cd <= 0.0 and dist < LASH_REACH - 0.4 and ahead < 1.0:
						_go("wind_lash")
						_lash_side = 1.0 if _facing().cross(to).y < 0.0 else -1.0
						Sfx.play_3d(self, global_position + Vector3(0.0, 2.0, 0.0), "host_hiss", 0.0, 1.1)
					elif _spit_cd <= 0.0 and dist > SPIT_MIN and dist < SPIT_MAX and (dist > POUNCE_MAX or _pounce_cd > 0.0 or _rng.randf() < 0.5):
						_go("wind_spit")
						Sfx.play_3d(self, global_position + Vector3(0.0, 3.0, 0.0), "host_hiss", 2.0, 0.7)
					elif _pounce_cd <= 0.0 and dist > POUNCE_MIN and dist < POUNCE_MAX and ahead < 0.8:
						_go("crouch")
						_aim_pounce()
						Sfx.play_3d(self, global_position + Vector3(0.0, 1.5, 0.0), "host_crouch", 4.0, 1.0)
				if _burst_due:
					_burst_due = false
					_go("burst")
					Sfx.play_3d(self, global_position + Vector3(0.0, 3.0, 0.0), "host_burst", 6.0, 1.0)
				if _state == "hunt" and _burrow_cd <= 0.0 and (dist > 20.0 or _unseen_t > 2.0) and _creep != null and _creep.on(global_position):
					_try_burrow()
			"stagger":
				_arch = lerpf(_arch, 0.0, 1.0 - exp(-6.0 * delta))
				_kneel = 0.3 * (1.0 - smoothstep(0.0, STAGGER, _st))
				if _st >= STAGGER:
					_kneel = 0.0
					_go("hunt")
			"burst":
				_arch = smoothstep(0.0, 0.8, _st)
				_kneel = 0.35 * smoothstep(0.0, 0.5, _st)
				if _st >= BURST_TIME:
					_burst()
					_arch = 0.0
					_kneel = 0.0
					_go("hunt")
			"wind_spit":
				_face(to, 3.0, delta)
				_arch = smoothstep(0.0, SPIT_WIND, _st)
				if _st >= SPIT_WIND:
					_spit()
					_go("spat")
			"spat":
				_arch = 1.0 - smoothstep(0.0, 0.5, _st)
				if _st >= 0.5:
					_arch = 0.0
					_spit_cd = SPIT_CD
					_go("hunt")
			"dig":
				_kneel = smoothstep(0.0, DIG * 0.4, _st)
				_sink = smoothstep(DIG * 0.2, DIG, _st)
				if _st >= DIG:
					_sink = 1.0
					_move_shape.disabled = true
					_under_t = clampf(_dig_from.distance_to(_dig_to) / UNDER_SPEED, 0.5, 2.5)
					_go("under")
			"under":
				airborne = true
				velocity = Vector3.ZERO
				var u := clampf(_st / _under_t, 0.0, 1.0)
				global_position = _dig_from.lerp(_dig_to, u)
				_glim.global_position = global_position + Vector3(0.0, 0.25, 0.0)
				_puff_t -= delta
				if _puff_t <= 0.0:
					_puff_t = 0.16
					Fx.impact(get_tree().current_scene, global_position + Vector3(0.0, 0.1, 0.0), Vector3.UP, Color(0.26, 0.06, 0.05), 0.9)
				if u >= 1.0:
					_go("surface")
					_mark_ring(_dig_to, ERUPT_RADIUS, SURFACE)
					Sfx.play_3d(self, global_position, "host_burrow", 3.0, 1.3)
			"surface":
				airborne = true
				velocity = Vector3.ZERO
				_puff_t -= delta
				if _puff_t <= 0.0:
					_puff_t = 0.1
					Fx.impact(get_tree().current_scene, global_position + Vector3(_rng.randf_range(-1.5, 1.5), 0.1, _rng.randf_range(-1.5, 1.5)), Vector3.UP, Color(0.3, 0.07, 0.05), 1.1)
				if _st >= SURFACE:
					_erupt()
					_go("rise_up")
			"rise_up":
				_face(to, 4.0, delta)
				_sink = 1.0 - smoothstep(0.0, 0.55, _st)
				_kneel = 1.0 - smoothstep(0.3, 0.9, _st)
				if _st >= 0.9:
					_sink = 0.0
					_kneel = 0.0
					_burrow_cd = BURROW_CD
					_lash_cd = minf(_lash_cd, 0.3)
					_go("hunt")
			"wind_lash":
				_face(to, 4.0, delta)
				_lash = -_lash_side * smoothstep(0.0, LASH_WIND, _st)
				if _st >= LASH_WIND:
					_go("lash")
					Sfx.play_3d(self, global_position + Vector3(0.0, 2.0, 0.0), "host_whip", 4.0, 1.0)
			"lash":
				_lash = lerpf(-_lash_side, _lash_side, smoothstep(0.0, LASH_TIME, _st))
				if not _did and _st >= LASH_TIME * 0.45:
					_did = true
					_lash_hit()
				if _st >= LASH_TIME:
					_go("settle")
			"settle":
				_lash = lerpf(_lash, 0.0, 1.0 - exp(-6.0 * delta))
				if _st >= 0.35:
					_lash = 0.0
					_lash_cd = LASH_CD
					_go("hunt")
			"crouch":
				_face(_jump_to - global_position, 5.0, delta)
				_quad = smoothstep(0.0, POUNCE_WIND * 0.8, _st)
				if _st >= POUNCE_WIND:
					_go("air")
					Sfx.play_3d(self, global_position + Vector3(0.0, 2.0, 0.0), "host_wings", 3.0, 1.0)
					_jump_from = global_position
					Sfx.play_3d(self, global_position + Vector3(0.0, 1.5, 0.0), "host_whip", 3.0, 0.6)
			"air":
				airborne = true
				var u := clampf(_st / POUNCE_AIR, 0.0, 1.0)
				var p := _jump_from.lerp(_jump_to, u) + Vector3.UP * (4.0 * POUNCE_ARC * u * (1.0 - u))
				velocity = (p - global_position) / maxf(delta, 0.001)
				global_position = p
				_air = sin(PI * u)
				_quad = 1.0 - _air
				if u >= 1.0:
					velocity = Vector3.ZERO
					_go("land")
					_land_hit()
			"land":
				_air = 0.0
				_quad = 1.0
				if _st >= LAND_TIME:
					_go("rise")
			"rise":
				_quad = 1.0 - smoothstep(0.0, RISE_TIME, _st)
				_face(to, 1.5, delta)
				if _st >= RISE_TIME:
					_quad = 0.0
					_pounce_cd = POUNCE_CD
					_lash_cd = maxf(_lash_cd, 0.4)
					_go("hunt")
	if not airborne:
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		else:
			velocity.y = -1.0
		velocity.x = want.x
		velocity.z = want.z
		if not _step_over(Vector3(want.x, 0.0, want.z) * delta):
			move_and_slide()
	_spd = Vector2(velocity.x, velocity.z).length() if not airborne else 0.0
	if _state == "hunt":
		_unstick(want, delta)
	_pose(delta)
	_place_parts()
	_feeder(delta)
	_draw_spine()
	_draw_ring(delta)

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

# Where it will come down: where you are going, a little ahead of you, on the
# ground, and never further than it can leap.
func _aim_pounce() -> void:
	var at := _player.global_position
	if _player is CharacterBody3D:
		var v := (_player as CharacterBody3D).velocity
		at += Vector3(v.x, 0.0, v.z) * 0.4
	var off := at - global_position
	off.y = 0.0
	if off.length() > POUNCE_MAX:
		at = global_position + off.normalized() * POUNCE_MAX + Vector3(0.0, at.y - global_position.y, 0.0)
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0.0, 3.0, 0.0), at + Vector3(0.0, -8.0, 0.0))
	var ex: Array[RID] = [get_rid(), _hitbox.get_rid()]
	if _player is CollisionObject3D:
		ex.append((_player as CollisionObject3D).get_rid())
	q.exclude = ex
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	_jump_to = h.position if not h.is_empty() else _player.global_position
	if _mark != null and is_instance_valid(_mark):
		_mark.queue_free()
	var mm := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_color = Color(COL_GLOW.r, COL_GLOW.g, COL_GLOW.b, 0.2),
	})
	var cm := CylinderMesh.new()
	Build.props(cm, {
		top_radius = POUNCE_RADIUS, bottom_radius = POUNCE_RADIUS, height = 0.05, radial_segments = 28,
		material = mm,
	})
	_mark = MeshInstance3D.new()
	_mark.mesh = cm
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(_mark)
	_mark.global_position = _jump_to + Vector3(0.0, 0.08, 0.0)
	_mark.create_tween().tween_property(mm, "albedo_color:a", 0.5, POUNCE_WIND + POUNCE_AIR * 0.8)

func _land_hit() -> void:
	if _mark != null and is_instance_valid(_mark):
		_mark.queue_free()
	_mark = null
	var scene := get_tree().current_scene
	Fx.impact(scene, global_position + Vector3(0.0, 0.2, 0.0), Vector3.UP, Color(0.32, 0.26, 0.2), 2.6)
	Sfx.play_3d(self, global_position, "host_erupt", 2.0, 1.3)
	var d := _player.global_position - global_position
	var flat := Vector2(d.x, d.z).length()
	if _player.has_method("add_shake"):
		_player.call("add_shake", clampf(0.35 - flat * 0.015, 0.04, 0.35))
	if flat < POUNCE_RADIUS and d.y < POUNCE_HIGH and d.y > -1.5:
		_strike_player(POUNCE_DMG, Vector3(d.x, 0.0, d.z) if flat > 0.1 else -_facing())

# A ring on the ground where something is coming, filling in over `t`.
func _mark_ring(at: Vector3, radius: float, t: float) -> MeshInstance3D:
	var mm := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_color = Color(COL_GLOW.r, COL_GLOW.g, COL_GLOW.b, 0.18),
	})
	var cm := CylinderMesh.new()
	Build.props(cm, {
		top_radius = radius, bottom_radius = radius, height = 0.05, radial_segments = 28, material = mm,
	})
	var mk := MeshInstance3D.new()
	mk.mesh = cm
	mk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(mk)
	mk.global_position = at + Vector3(0.0, 0.1, 0.0)
	var tw := mk.create_tween()
	tw.tween_property(mm, "albedo_color:a", 0.5, t)
	tw.tween_callback(mk.queue_free)
	return mk

# The ground under a point (or the point itself if there is none).
func _floor_at(at: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0.0, 3.0, 0.0), at + Vector3(0.0, -8.0, 0.0), 1)
	var ex: Array[RID] = [get_rid()]
	if _player is CollisionObject3D:
		ex.append((_player as CollisionObject3D).get_rid())
	q.exclude = ex
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return h.position if not h.is_empty() else at

# THE SPORE MORTAR: off the tail's tip, high, onto where you will be.
func _spit() -> void:
	var from := _bone_xf(HostBody.TAIL + HostBody.TAIL_N - 1) * Vector3(0.0, 0.0, HostBody.TAIL_SEG)
	var at := _player.global_position
	if _player is CharacterBody3D:
		var v := (_player as CharacterBody3D).velocity
		at += Vector3(v.x, 0.0, v.z) * SPIT_FLIGHT * 0.7
	at = _floor_at(at)
	var glob := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.32
	sm.height = 0.6
	glob.mesh = sm
	glob.material_override = _mats["glow"]
	var lt := OmniLight3D.new()
	Build.props(lt, {light_color = COL_GLOW, light_energy = 1.4, omni_range = 5.0})
	glob.add_child(lt)
	get_tree().current_scene.add_child(glob)
	glob.global_position = from
	_globs.append([glob, from, at, 0.0])
	_mark_ring(at, SPIT_RADIUS + 1.0, SPIT_FLIGHT)
	Sfx.play_3d(self, from, "host_spit", 3.0, 1.0)

func _fly_globs(delta: float) -> void:
	for i in range(_globs.size() - 1, -1, -1):
		var g: Array = _globs[i]
		var node: MeshInstance3D = g[0]
		g[3] = float(g[3]) + delta
		var u := clampf(float(g[3]) / SPIT_FLIGHT, 0.0, 1.0)
		var a: Vector3 = g[1]
		var b: Vector3 = g[2]
		if is_instance_valid(node):
			node.global_position = a.lerp(b, u) + Vector3.UP * (4.0 * 6.0 * u * (1.0 - u))
		if u < 1.0:
			continue
		_globs.remove_at(i)
		if is_instance_valid(node):
			node.queue_free()
		Fx.impact(get_tree().current_scene, b + Vector3(0.0, 0.2, 0.0), Vector3.UP, COL_GLOW, 1.8)
		Sfx.play_3d(self, b, "host_squelch", 4.0, 0.7)
		if _creep != null and is_instance_valid(_creep):
			_creep.add_patch(b, SPIT_CREEP, SPIT_LIFE, 0.08)
		if _player != null and is_instance_valid(_player) and not _dead:
			var d := _player.global_position - b
			if Vector2(d.x, d.z).length() < SPIT_RADIUS and d.y < 2.5 and d.y > -1.5 and _player.has_method("take_damage"):
				_player.call("take_damage", SPIT_DMG, b + Vector3(0.0, 0.5, 0.0), self)

# Down into the creep, to come up under you: somewhere in it near you, or
# failing that the nearest of it to you (if that is much nearer than here).
func _try_burrow() -> void:
	var pp := _player.global_position
	var near: Array = _creep.cells_near(pp, 4.0, 14.0, 10)
	var dest := Vector3.INF
	if not near.is_empty():
		dest = near[_rng.randi() % near.size()]
	else:
		var n: Vector3 = _creep.nearest(pp)
		if n != Vector3.INF and n.distance_to(pp) < global_position.distance_to(pp) - 8.0:
			dest = n
	if dest == Vector3.INF:
		_burrow_cd = 2.0
		return
	_dig_from = global_position
	_dig_to = dest + Vector3(0.0, 0.05, 0.0)
	if _glim == null:
		_glim = OmniLight3D.new()
		Build.props(_glim, {light_color = COL_GLOW, light_energy = 2.0, omni_range = 4.0})
		get_tree().current_scene.add_child(_glim)
	_glim.visible = true
	_glim.global_position = global_position
	_go("dig")
	Sfx.play_3d(self, global_position, "host_burrow", 4.0, 1.0)

func _erupt() -> void:
	_move_shape.disabled = false
	if _glim != null:
		_glim.visible = false
	var scene := get_tree().current_scene
	Fx.impact(scene, global_position + Vector3(0.0, 0.3, 0.0), Vector3.UP, Color(0.3, 0.07, 0.05), 3.0)
	Fx.impact(scene, global_position + Vector3(0.0, 0.5, 0.0), Vector3.UP, COL_GLOW, 1.6)
	Sfx.play_3d(self, global_position, "host_erupt", 2.0, 1.0)
	Sfx.play_3d(self, global_position + Vector3(0.0, 2.0, 0.0), "host_shriek", 0.0, 1.1)
	var d := _player.global_position - global_position
	var flat := Vector2(d.x, d.z).length()
	if _player.has_method("add_shake"):
		_player.call("add_shake", clampf(0.3 - flat * 0.015, 0.03, 0.3))
	if flat < ERUPT_RADIUS and d.y < 3.0 and d.y > -1.5:
		_strike_player(ERUPT_DMG, Vector3(d.x, 0.0, d.z) if flat > 0.1 else -_facing())

# ------------------------------------------------------------ the dead --

# The line under its bar: its own risen against the garrison still living
# (everyone else standing, drones too).
func _send_tally() -> void:
	var inf := 0
	var live := 0
	for b in get_tree().get_nodes_in_group("bots"):
		if b == self or bool(b.get("_dead")):
			continue
		if b.is_in_group("infested"):
			inf += 1
		else:
			live += 1
	get_tree().call_group("game", "boss_tally", inf, live)

func _infested() -> int:
	var n := 0
	for b in get_tree().get_nodes_in_group("infested"):
		if not bool(b.get("_dead")):
			n += 1
	return n

# A body it can use: one of the garrison's dead (not a drone), not already its
# own, not taken or denied. (Torn bodies and fallen sentries are its too: a
# ragdoll leaves the body lying there.)
func _usable(b: Node) -> bool:
	if b == self or not (b is Node3D) or not b.has_method("ally_down") or not bool(b.get("_dead")):
		return false
	if b.is_in_group("infested") or b.has_meta("host_taken") or b.has_meta("host_denied") or not (b as Node3D).visible:
		return false
	return not bool(b.get("is_gargoyle"))

# One of the living it can take when no dead are in reach: a man of the
# garrison on his feet (no drone, nothing of its own, no boss, none getting up).
func _usable_living(b: Node) -> bool:
	if b == self or not (b is Node3D) or not b.has_method("ally_down") or bool(b.get("_dead")):
		return false
	if b.is_in_group("infested") or b.has_meta("host_taken") or b.has_meta("host_denied") or not (b as Node3D).visible:
		return false
	return not (bool(b.get("is_gargoyle")) or bool(b.get("is_subop")) or bool(b.get("ambient")) or float(b.get("rising")) > 0.0)

# The dead, alongside whatever else it is doing. A spine goes out of its back
# to the nearest body in its ring, the body jerks on the end of it, and up it
# gets, the Host's. It never stops to do it: it stalks, lashes, spits and
# pounces on while the spine works. Out of reach (a pounce away), gone under
# the creep, or taking them all in a desperation, it lets go and draws the
# spine back in (the body can be taken again). Shot through, the body is
# denied it for good and the Host reels (spine_hit).
const FEED_BUSY := ["emerge", "dig", "under", "surface", "rise_up", "burst"]

func _feeder(delta: float) -> void:
	var busy := _state in FEED_BUSY or Main.enemies_held()
	if _feed_phase == 0:
		if _feed_cd <= 0.0 and not busy:
			_try_feed()
		return
	_feed_t += delta
	if _feed_phase < 3:
		var gone := not _corpse_ok()
		if gone or busy or global_position.distance_to(_corpse_at.origin) > float(RING[_ring_i]) * 1.25:
			_let_go()
			return
		_spine_to = _corpse.global_position + Vector3(0.0, 0.5, 0.0)
	match _feed_phase:
		1:      # out, and into him
			_spine_len = smoothstep(0.0, SPINE_OUT, _feed_t)
			if _feed_t >= SPINE_OUT:
				_feed_phase = 2
				_feed_t = 0.0
				Fx.blood(get_tree().current_scene, _corpse.global_position + Vector3(0.0, 1.0, 0.0), Vector3.UP, 1.0, [], false)
				Sfx.play_3d(self, _corpse.global_position, "host_squelch", 4.0, 1.0)
		2:      # the dead man jerks on the end of it (a living one longer, and harder)
			var spasm := SPASM_LIVE if _feed_live else SPASM
			var j := (0.2 if _feed_live else 0.12) * (1.0 - _feed_t / spasm)
			_corpse.global_transform = _corpse_at.translated(Vector3(_rng.randf_range(-j, j), _rng.randf_range(0.0, j * 1.5), _rng.randf_range(-j, j))).rotated_local(Vector3.UP, _rng.randf_range(-j, j))
			if _rng.randf() < 0.1:
				Sfx.play_3d(self, _corpse.global_position, "host_squelch", -2.0, _rng.randf_range(0.8, 1.3))
			if _feed_t >= spasm:
				_raise()
				_feed_phase = 3
				_feed_t = 0.0
		3:      # back in
			_spine_len = maxf(0.0, _spine_len - delta / SPINE_BACK)
			if _spine_len <= 0.0:
				_end_feed()

# The nearest body in reach: reach for it (true when it does).
func _try_feed() -> bool:
	_feed_cd = 0.5
	if _infested() >= INFESTED_MAX:
		return false
	var best: Node3D = null
	var bd: float = RING[_ring_i]
	for b in get_tree().get_nodes_in_group("bots"):
		if not _usable(b):
			continue
		var d := global_position.distance_to((b as Node3D).global_position)
		if d < bd:
			bd = d
			best = b
	_feed_live = false
	if best == null:
		# no dead in reach: the living, the nearest
		for b in get_tree().get_nodes_in_group("bots"):
			if not _usable_living(b):
				continue
			var d := global_position.distance_to((b as Node3D).global_position)
			if d < bd:
				bd = d
				best = b
		_feed_live = best != null
	if best == null:
		return false
	_corpse = best
	_corpse.set_meta("host_taken", true)
	_corpse_at = _corpse.global_transform
	_spine_to = _corpse.global_position + Vector3(0.0, 0.5, 0.0)
	_spine_len = 0.0
	_spine_hp = SPINE_HP
	_feed_phase = 1
	_feed_t = 0.0
	Sfx.play_3d(self, global_position + Vector3(0.0, 2.5, 0.0), "host_spine", 4.0, 1.0)
	return true

func _corpse_ok() -> bool:
	return _corpse != null and is_instance_valid(_corpse) and _corpse.visible

# It gets up: the body goes, and what it was stands where it lay, the Host's.
func _raise() -> void:
	if not _corpse_ok():
		return
	var at := _corpse_at.origin
	_corpse.global_transform = _corpse_at
	_corpse.visible = false
	raised += 1
	if OS.get_environment("HOSTLOG") == "1":
		print("HOSTLOG %.1f raised %s" % [Time.get_ticks_msec() / 1000.0, "a corpse" if bool(_corpse.get("_dead")) else "one of the living"])
	var main := get_tree().get_first_node_in_group("game")
	if main != null and main.has_method("raise_infested"):
		if bool(_corpse.get("_dead")):
			main.call("raise_infested", at + Vector3(0.0, 0.3, 0.0), _corpse)
		else:
			main.call("infest_living", _corpse)      # (taken alive: he is its now, one man and not two)
	Fx.impact(get_tree().current_scene, at + Vector3(0.0, 0.8, 0.0), Vector3.UP, COL_GLOW, 1.4)
	Sfx.play_3d(self, at, "host_squelch", 2.0, 0.7)

# The body put back as it lay and let go (another try may take it), and the
# spine drawn back in from wherever it had got to.
func _let_go() -> void:
	if _corpse != null and is_instance_valid(_corpse) and _corpse.visible:
		_corpse.global_transform = _corpse_at
		_corpse.remove_meta("host_taken")
	_corpse = null
	_feed_phase = 3
	_feed_t = 0.0

func _end_feed() -> void:
	if _corpse != null and is_instance_valid(_corpse) and _corpse.visible:
		_corpse.global_transform = _corpse_at
		if not _corpse.has_meta("host_denied"):
			_corpse.remove_meta("host_taken")
	_corpse = null
	_spine_len = 0.0
	_feed_phase = 0
	_feed_cd = FEED_CD

# The spine it raises the dead with (redrawn 2026-11-15, asked for: it was a
# plain cylinder stretched straight to the body). It comes up out of its back,
# arcs over and plunges down into the corpse from above, writhing as it goes
# and thrashing while the body jerks on it: a core of her wine-black lacquer
# sheathed in ivory vertebrae, each with a thorn raked back off its crown, and
# a barbed point; while it feeds, beads of her light run up it from the body,
# and the wound glows. Its parts are made once (_spine_build) and laid along
# the curve each frame, so a long one costs no more to draw than a short one.
const SPINE_SLOTS := 72             # the most vertebrae it ever shows
const SPINE_BEADS := 4
func _draw_spine() -> void:
	var on := _spine_len > 0.01 and _feed_phase != 0
	if not on:
		if _spine != null:
			_spine.visible = false
		_spine_shapes(false)
		return
	if _spine == null:
		_spine_build()
	var rib := _bone_xf(HostBody.RIBS)
	var a := rib * Vector3(0.0, 0.35, 0.3)
	var out := (a - rib.origin).normalized()
	var b := _spine_to
	var span := a.distance_to(b)
	if span < 0.2:
		_spine.visible = false
		_spine_shapes(false)
		return
	_spine.visible = true
	var c1 := a + out * (1.0 + 0.3 * span) + Vector3.UP * (0.15 * span)
	var c2 := b + Vector3.UP * (1.0 + 0.35 * span)
	var side := (b - a).cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.01 else Vector3.RIGHT
	# the curve, out as far as it has reached, sampled; it writhes along its
	# length (still at both ends), harder and quicker while the body jerks on it
	var feeding := _feed_phase == 2
	var amp := (0.18 + 0.02 * span) * (1.0 if feeding else 0.45)
	var pts := PackedVector3Array()
	var acc := PackedFloat32Array()
	var total := 0.0
	for i in SPINE_SAMPLES + 1:
		var f := float(i) / float(SPINE_SAMPLES)
		var p := a.bezier_interpolate(c1, c2, b, _spine_len * f)
		var w := sin(f * PI) * amp * (sin(_t * (9.0 if feeding else 5.0) - f * 9.0) + (0.35 * sin(_t * 23.0 + f * 4.0) if feeding else 0.0))
		p += side * w + Vector3.UP * (0.4 * w * cos(_t * 4.0 + f * 6.0))
		if i > 0:
			total += p.distance_to(pts[i - 1])
		pts.append(p)
		acc.append(total)
	# the vertebrae, the core between them, the point
	var sp := clampf(span / 36.0, 0.34, 0.9)
	var tip_len := minf(clampf(total * 0.08, 0.35, 0.9), total)
	var body_len := total - tip_len
	var nv := mini(int(body_len / sp), SPINE_SLOTS)
	var verts: MultiMesh = _spine_verts.multimesh
	var core: MultiMesh = _spine_core.multimesh
	var prev := 0.0
	for k in nv:
		var s := sp * (float(k) + 0.5)
		var r := _spine_r(s, total)
		var q := _spine_at(pts, acc, s)
		verts.set_instance_transform(k, Transform3D(_spine_basis(q[1], r, sp * 0.3), q[0]))
		_spine_seg(core, k, pts, acc, prev, s, total)
		prev = s
	_spine_seg(core, nv, pts, acc, prev, body_len, total)
	verts.visible_instance_count = nv
	core.visible_instance_count = nv + 1
	var qt := _spine_at(pts, acc, body_len)
	var rt := maxf(_spine_r(body_len, total), 0.07) * 1.3
	_spine_tip.transform = Transform3D(_spine_basis(qt[1], rt, tip_len), qt[0])
	# her light, running up it from the body, and the wound
	for k in SPINE_BEADS:
		var bead: MeshInstance3D = _spine_beads[k]
		bead.visible = feeding
		if feeding:
			var s := body_len * (1.0 - fposmod(_t * 0.9 + float(k) / float(SPINE_BEADS), 1.0))
			bead.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * _spine_r(s, total) * 1.2), _spine_at(pts, acc, s)[0])
	_spine_lamp.visible = feeding
	if feeding:
		_spine_lamp.position = b
		_spine_lamp.light_energy = 0.9 + 0.6 * sin(_t * 9.0)
	_spine_place_hit(pts, acc, total)

const SPINE_SAMPLES := 48

# The core's radius `s` metres out of the back, `total` long: thick at the root,
# thin at the point.
static func _spine_r(s: float, total: float) -> float:
	return lerpf(0.12, 0.045, clampf(s / maxf(total, 0.01), 0.0, 1.0))

# Where the curve is `s` metres along it, and which way it runs there.
static func _spine_at(pts: PackedVector3Array, acc: PackedFloat32Array, s: float) -> Array:
	var i := clampi(acc.bsearch(s), 1, pts.size() - 1)
	var seg := acc[i] - acc[i - 1]
	var f := clampf((s - acc[i - 1]) / seg, 0.0, 1.0) if seg > 0.0001 else 0.0
	var d := pts[i] - pts[i - 1]
	return [pts[i - 1].lerp(pts[i], f), d.normalized() if d.length() > 0.0001 else Vector3.UP]

# A part's basis on the curve: +Y along it (`len` long), +Z its back (as near
# up as it can be), `r` across.
static func _spine_basis(t: Vector3, r: float, len: float) -> Basis:
	var z := Vector3.UP - t * t.dot(Vector3.UP)
	if z.length() < 0.05:
		z = Vector3.FORWARD - t * t.dot(Vector3.FORWARD)
	z = z.normalized()
	return Basis(t.cross(z) * r, t * len, z * r)

# One length of the core, from `s0` to `s1` along the curve.
func _spine_seg(core: MultiMesh, k: int, pts: PackedVector3Array, acc: PackedFloat32Array, s0: float, s1: float, total: float) -> void:
	var p0: Vector3 = _spine_at(pts, acc, s0)[0]
	var p1: Vector3 = _spine_at(pts, acc, s1)[0]
	var d := p1 - p0
	var t := d.normalized() if d.length() > 0.0001 else Vector3.UP
	core.set_instance_transform(k, Transform3D(_spine_basis(t, _spine_r((s0 + s1) * 0.5, total), maxf(d.length(), 0.01) + 0.04), (p0 + p1) * 0.5))

# The parts, made once: the vertebra (a slim ivory ring round the joint, slot
# "bone", as her tail is ringed, and a thorn raked back off its crown, slot
# "plate"), a length of core (her lacquer, swelling between the rings as her
# almonds do down his back), the barbed point (slot "plate", its texture running from its root
# so it comes stained out of her), the beads and the glow in the wound. Each is
# built round +Y with +Z its back at unit size; _draw_spine stretches them.
func _spine_build() -> void:
	_spine = Node3D.new()
	_spine.top_level = true
	get_tree().current_scene.add_child(_spine)
	var vm := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe(st, [-0.5, -0.25, 0.0, 0.25, 0.5], [0.98, 1.2, 1.27, 1.2, 0.98], 10, Vector3.ZERO, Vector3.UP, Vector3.RIGHT)
	st.commit(vm)
	vm.surface_set_material(0, _mats["bone"])
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe(st, [0.0, 0.5, 1.15, 1.8], [0.42, 0.28, 0.12, 0.0], 6, Vector3(0.0, 0.2, 1.15), Vector3(0.0, -0.8, 1.0).normalized(), Vector3.RIGHT)
	st.commit(vm)
	vm.surface_set_material(1, _mats["plate"])
	var cm := ArrayMesh.new()
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe(st, [-0.5, -0.3, -0.05, 0.25, 0.5], [0.86, 1.08, 1.18, 1.08, 0.86], 10, Vector3.ZERO, Vector3.UP, Vector3.RIGHT)
	st.commit(cm)
	cm.surface_set_material(0, _mats["shell"])
	var tm := ArrayMesh.new()
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe(st, [0.0, 0.1, 0.3, 0.55, 0.8, 1.0], [1.0, 1.2, 1.0, 0.62, 0.28, 0.0], 10, Vector3.ZERO, Vector3.UP, Vector3.RIGHT)
	for k in 3:
		var ang := TAU * float(k) / 3.0 + 0.5
		var radial := Vector3(cos(ang), 0.0, sin(ang))
		var axis := (radial * 0.55 - Vector3.UP).normalized()       # (a hook: back toward the root, and out)
		var u := axis.cross(Vector3.UP).normalized()
		_lathe(st, [0.0, 0.18, 0.38], [0.24, 0.12, 0.0], 6, Vector3(0.0, 0.52, 0.0) + radial * 0.7, axis, u)
	st.commit(tm)
	tm.surface_set_material(0, _mats["plate"])
	_spine_verts = _spine_multi(vm)
	_spine_core = _spine_multi(cm)
	_spine_tip = MeshInstance3D.new()
	Build.props(_spine_tip, {mesh = tm, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	_spine.add_child(_spine_tip)
	var sm := SphereMesh.new()
	Build.props(sm, {radius = 1.0, height = 2.0, radial_segments = 8, rings = 4, material = _mats["glow"]})
	_spine_beads = []
	for k in SPINE_BEADS:
		var bead := MeshInstance3D.new()
		Build.props(bead, {mesh = sm, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
		_spine.add_child(bead)
		_spine_beads.append(bead)
	_spine_lamp = OmniLight3D.new()
	Build.props(_spine_lamp, {light_color = COL_GLOW, omni_range = 3.5, light_energy = 1.0, shadow_enabled = false})
	_spine.add_child(_spine_lamp)

func _spine_multi(mesh: Mesh) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	Build.props(mm, {transform_format = MultiMesh.TRANSFORM_3D, mesh = mesh, instance_count = SPINE_SLOTS + 1})
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	Build.props(mi, {multimesh = mm, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	_spine.add_child(mi)
	return mi

# A lathe into `st`: rings at `ys` along `axis` from `base`, of radii `rs`,
# `sides` round, starting from `u` (square to the axis). Wound clockwise from
# outside, normals out, its texture running round (u) and from the first ring
# to the last (v).
static func _lathe(st: SurfaceTool, ys: Array, rs: Array, sides: int, base: Vector3, axis: Vector3, u: Vector3) -> void:
	var v := u.cross(axis)
	var n := ys.size()
	var ring: Array = []
	for k in n:
		var dr := float(rs[mini(k + 1, n - 1)]) - float(rs[maxi(k - 1, 0)])
		var dy := float(ys[mini(k + 1, n - 1)]) - float(ys[maxi(k - 1, 0)])
		var nl := Vector2(dy, -dr).normalized()
		var row: Array = []
		for j in sides + 1:
			var th := TAU * float(j) / float(sides)
			var rad := u * cos(th) + v * sin(th)
			row.append([base + axis * float(ys[k]) + rad * float(rs[k]), (rad * nl.x + axis * nl.y).normalized(),
				Vector2(float(j) / float(sides), (float(ys[k]) - float(ys[0])) / (float(ys[n - 1]) - float(ys[0])))])
		ring.append(row)
	for k in n - 1:
		for j in sides:
			var A: Array = ring[k][j]
			var B: Array = ring[k + 1][j]
			var C: Array = ring[k][j + 1]
			var D: Array = ring[k + 1][j + 1]
			for e: Array in [A, C, B, C, D, B]:
				st.set_normal(e[1])
				st.set_uv(e[2])
				st.add_vertex(e[0])

# What a round can cut: four lengths of it along the curve, while it is out
# and in the body.
const SPINE_HITS := 4
func _spine_place_hit(pts: PackedVector3Array, acc: PackedFloat32Array, total: float) -> void:
	if _spine_hit == null:
		_spine_hit = SpineHit.new()
		Build.props(_spine_hit, {host = self, collision_layer = HITBOX_LAYER, collision_mask = 0})
		_spine_hit.add_to_group("bot_part")
		for k in SPINE_HITS:
			var cs := CollisionShape3D.new()
			cs.shape = CapsuleShape3D.new()
			(cs.shape as CapsuleShape3D).radius = 0.24
			_spine_hit.add_child(cs)
		get_tree().current_scene.add_child(_spine_hit)
	var live := (_feed_phase == 1 or _feed_phase == 2) and _spine_len > 0.3
	_spine_shapes(live)
	if not live:
		return
	_spine_hit.global_transform = Transform3D.IDENTITY
	for k in SPINE_HITS:
		var p0: Vector3 = _spine_at(pts, acc, total * float(k) / float(SPINE_HITS))[0]
		var p1: Vector3 = _spine_at(pts, acc, total * float(k + 1) / float(SPINE_HITS))[0]
		var d := p1 - p0
		var cs: CollisionShape3D = _spine_hit.get_child(k)
		(cs.shape as CapsuleShape3D).height = maxf(d.length() + 0.4, 0.5)
		var y := d.normalized() if d.length() > 0.0001 else Vector3.UP
		var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
		cs.transform = Transform3D(Basis(x, y, x.cross(y)), (p0 + p1) * 0.5)

func _spine_shapes(live: bool) -> void:
	if _spine_hit == null:
		return
	for cs in _spine_hit.get_children():
		(cs as CollisionShape3D).disabled = not live

# Its reach for the dead, drawn on the ground round its feet: faint, pulsing,
# growing out to the new size at each desperation.
func _draw_ring(delta: float) -> void:
	if _ring == null:
		return
	var burst := _state == "burst"
	var want: float = RING[mini(_ring_i + 1, RING.size() - 1)] if burst else RING[_ring_i]   # (bursting: out to what it will take)
	_ring_r = want if _ring_r <= 0.0 else move_toward(_ring_r, want, delta * (3.0 if burst else 6.0))
	var shown := 0.0 if (_dead or _sink > 0.5) else 1.0
	var m := _ring.material_override as StandardMaterial3D
	var glow := (0.55 + 0.3 * sin(_t * 14.0)) if burst else (0.16 + 0.07 * sin(_t * 2.4))
	m.albedo_color.a = move_toward(m.albedo_color.a, shown * glow, delta * (4.0 if burst else 1.0))
	_ring.global_transform = Transform3D(Basis.from_scale(Vector3(_ring_r, 0.4, _ring_r)), global_position + Vector3(0.0, 0.25, 0.0))

# A round into the spine (SpineHit): enough of them and it is cut through -
# the body on the end of it is denied it for good, and the Host reels.
func spine_hit(amount: float, point: Vector3) -> void:
	if _dead or (_feed_phase != 1 and _feed_phase != 2):
		return
	_spine_hp -= amount
	Fx.impact(get_tree().current_scene, point, Vector3.UP, COL_GLOW, 0.6)
	if _spine_hp > 0.0:
		return
	if _corpse != null and is_instance_valid(_corpse):
		_corpse.global_transform = _corpse_at
		_corpse.set_meta("host_denied", true)
	_corpse = null
	_feed_phase = 3                 # what is left of it whips back in
	_feed_t = 0.0
	Fx.impact(get_tree().current_scene, point, Vector3.UP, COL_GLOW, 2.2)
	Fx.blood(get_tree().current_scene, point, Vector3.UP, 1.2, [], false)
	Sfx.play_3d(self, point, "host_cut", 4.0, 1.0)
	Sfx.play_3d(self, global_position + Vector3(0.0, 3.0, 0.0), "host_shriek", 4.0, 1.25)
	get_tree().call_group("game", "flash_hitmarker", true)
	# it reels if it is on its feet (in the air, or under the creep, it only screams)
	if _state in ["hunt", "settle", "wind_lash", "lash", "wind_spit", "spat", "rise"]:
		_go("stagger")

# The garrison keeps coming while the Host lives - it is what it feeds on -
# while fewer than CROWD stand (its own risen among them, so the more of them
# it has, the fewer of the living come).
func _garrison(delta: float) -> void:
	_add_t -= delta
	if _add_t > 0.0:
		return
	_add_t = ADD_CD
	var alive := 0
	for b in get_tree().get_nodes_in_group("bots"):
		if b != self and not bool(b.get("_dead")):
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

# DESPERATION (at each quarter): everything in its ring is its own - every
# whole body gets up, every man of the garrison standing in it is taken where
# he stands - its creep blooms out round it, it plants towers, and its reach
# grows (and never shrinks back).
func _burst() -> void:
	_ring_i = mini(_ring_i + 1, RING.size() - 1)
	if _ring_i == 2:
		get_tree().call_group("game", "claim_music", THEME_HOT)
	var r: float = RING[_ring_i]
	var scene := get_tree().current_scene
	Fx.impact(scene, global_position + Vector3(0.0, 1.0, 0.0), Vector3.UP, COL_GLOW, 4.0)
	Sfx.play_3d(self, global_position, "host_erupt", 4.0, 0.7)
	if _player.has_method("add_shake"):
		_player.call("add_shake", 0.25)
	if _creep != null and is_instance_valid(_creep):
		_creep.add_patch(global_position, 10.0 + 4.0 * float(_ring_i), -1.0, 0.1)
	var main := get_tree().get_first_node_in_group("game")
	var room := INFESTED_MAX - _infested()
	for b in get_tree().get_nodes_in_group("bots"):
		if room <= 0 or main == null:
			break
		if b == self or not (b is Node3D) or not b.has_method("ally_down") or not (b as Node3D).visible:
			continue
		if (b as Node3D).global_position.distance_to(global_position) > r:
			continue
		var dead := bool(b.get("_dead"))
		if dead and not _usable(b):
			continue
		if not dead and (b.is_in_group("infested") or bool(b.get("is_gargoyle")) or bool(b.get("is_sentry"))):
			continue
		var at := (b as Node3D).global_position
		if not dead:
			b.call("take_damage", 99999.0, Vector3.ZERO)      # (taken: what he was dies, what gets up is the Host's)
		b.set_meta("host_taken", true)
		(b as Node3D).visible = false
		main.call("raise_infested", at + Vector3(0.0, 0.3, 0.0), b)
		Fx.impact(scene, at + Vector3(0.0, 0.8, 0.0), Vector3.UP, COL_GLOW, 1.2)
		room -= 1
	for i in TOWERS_PER:
		if _towers.size() >= TOWER_MAX:
			break
		var ang := _rng.randf() * TAU
		var at := _floor_at(global_position + Vector3(cos(ang), 0.0, sin(ang)) * _rng.randf_range(7.0, 16.0))
		var t := Tower.new()
		scene.add_child(t)
		t.global_position = at
		t.setup(self, _mats, _creep)
		_towers.append(t)

func _lash_hit() -> void:
	var d := _player.global_position - global_position
	var flat := Vector3(d.x, 0.0, d.z)
	if flat.length() > LASH_REACH or d.y > LASH_HIGH or d.y < -1.5:
		return
	if flat.length() > 1.0 and _facing().angle_to(flat.normalized()) > LASH_ARC:
		return
	# (the tail comes round from one side: it throws you on toward the other)
	var across := _facing().cross(Vector3.UP) * _lash_side
	_strike_player(LASH_DMG, (flat.normalized() + across * 0.8) if flat.length() > 0.1 else across)

func _strike_player(dmg: float, away: Vector3) -> void:
	if not _player.has_method("take_damage"):
		return
	_player.call("take_damage", dmg, global_position + Vector3(0.0, 2.0, 0.0), self)
	if _player.has_method("launch"):
		var push := away.normalized() * THROW
		_player.call("launch", Vector3(push.x, THROW * 0.5, push.z))
	Sfx.play_3d(self, _player.global_position, "flesh", 2.0, 0.7)

# ------------------------------------------------------------ getting about --

# Can it see you (from its head, to your chest), and is the way between you
# clear at its knees?
func _sight(delta: float) -> void:
	_sight_t -= delta
	if _sight_t > 0.0:
		return
	_sight_t = 0.2
	var ex: Array[RID] = [get_rid(), _hitbox.get_rid()]
	if _player is CollisionObject3D:
		ex.append((_player as CollisionObject3D).get_rid())
	var space := get_world_3d().direct_space_state
	var eye := global_position + Vector3(0.0, lerpf(3.3, 1.6, _quad), 0.0)
	var q := PhysicsRayQueryParameters3D.create(eye, _player.global_position + Vector3(0.0, 1.2, 0.0))
	q.exclude = ex
	_los = space.intersect_ray(q).is_empty()
	var k := PhysicsRayQueryParameters3D.create(global_position + Vector3(0.0, 0.8, 0.0), _player.global_position + Vector3(0.0, 0.8, 0.0))
	k.exclude = ex
	_lane = _los and space.intersect_ray(k).is_empty()

# Straight at you when the way is clear, otherwise along the soldiers' navmesh.
func _route(dir: Vector3, delta: float) -> Vector3:
	if _lane and _force_nav <= 0.0:
		_path = PackedVector3Array()
		return dir
	_path_t -= delta
	if _path_t <= 0.0 or _path.is_empty():
		_path_t = 0.5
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
		if d.length() > 0.8:
			return d.normalized()
		_path_i += 1
	return dir

# A kerb, a log, a low rock in its stride: lifted over it (mangler.gd).
func _step_over(motion: Vector3) -> bool:
	if not is_on_floor() or motion.length() < 0.01 or not test_move(global_transform, motion):
		return false
	for h: float in [0.35, STEP_UP]:
		var up := Vector3.UP * h
		if test_move(global_transform, up):
			return false
		var raised := global_transform.translated(up)
		var fwd := motion.normalized() * maxf(motion.length(), 0.5)
		if test_move(raised, fwd):
			continue
		var params := PhysicsTestMotionParameters3D.new()
		params.from = raised.translated(fwd)
		params.motion = Vector3.DOWN * (h + 0.05)
		var res := PhysicsTestMotionResult3D.new()
		if PhysicsServer3D.body_test_motion(get_rid(), params, res) and res.get_collision_normal().y >= 0.7:
			global_position += fwd + Vector3.UP * (h + res.get_travel().y)
			velocity.y = 0.0
			return true
		return false
	return false

# Getting nowhere: the navmesh even where the way looks clear, then a step
# aside, and after ten seconds of it, somewhere else that does reach you.
func _unstick(want: Vector3, delta: float) -> void:
	_force_nav = maxf(0.0, _force_nav - delta)
	if _nav_check > 0.0:
		_nav_check -= delta
		if _nav_check <= 0.0:
			var map := get_world_3d().navigation_map
			if NavigationServer3D.map_get_iteration_id(map) == 0:
				_nav_check = 1.0
				return
			var goal := NavigationServer3D.map_get_closest_point(map, _player.global_position)
			var here := NavigationServer3D.map_get_closest_point(map, global_position)
			if goal == Vector3.ZERO or here == Vector3.ZERO:
				_nav_check = 2.0
			else:
				var path := NavigationServer3D.map_get_path(map, here, goal, true)
				if path.size() < 2 or path[path.size() - 1].distance_to(goal) > 3.0:
					if not _relocate():
						_nav_check = 3.0
	_prog_t -= delta
	if _prog_t > 0.0:
		return
	_prog_t = 2.0
	var moved := Vector2(global_position.x - _prog_pos.x, global_position.z - _prog_pos.z).length()
	_prog_pos = global_position
	var to := _player.global_position - global_position
	to.y = 0.0
	if to.length() < LASH_REACH or moved > SPEED * 0.6 or want.length() < 0.1:
		_stuck_t = maxf(0.0, _stuck_t - 2.0)
		return
	_stuck_t += 2.0
	if _stuck_t >= 2.0 and _force_nav <= 0.0:
		_force_nav = 5.0
		_path = PackedVector3Array()
	if _stuck_t >= 4.0 and _side_t <= 0.0:
		_side_dir = Vector3.UP.cross(to.normalized()) * (1.0 if _rng.randf() < 0.5 else -1.0)
		_side_t = 1.5
	if _stuck_t >= 10.0:
		_stuck_t = 0.0
		_relocate()

func _relocate() -> bool:
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return false
	var goal := NavigationServer3D.map_get_closest_point(map, _player.global_position)
	for i in 40:
		var p := NavigationServer3D.map_get_random_point(map, 1, false)
		if p == Vector3.ZERO:
			continue
		var d := p.distance_to(_player.global_position)
		if d < 25.0 or d > 70.0:
			continue
		var path := NavigationServer3D.map_get_path(map, p, goal, true)
		if path.size() > 1 and path[path.size() - 1].distance_to(goal) < 2.0:
			global_position = p + Vector3(0.0, 0.3, 0.0)
			velocity = Vector3.ZERO
			_path = PackedVector3Array()
			_force_nav = 0.0
			_prog_pos = global_position
			return true
	return false

# ------------------------------------------------------------------ damage --

func is_head_point(point: Vector3) -> bool:
	if _dead or point == Vector3.ZERO:
		return false
	var hx := _bone_xf(HostBody.SKULL)
	return (hx * Vector3(0.0, 0.16, -0.03)).distance_to(point) < 0.3

func take_damage(amount: float, point: Vector3, _attacker: Node = null) -> void:
	if _dead or _sink > 0.5:
		return
	var head := is_head_point(point)
	if head:
		amount *= HEADSHOT * Main.head_mult()
		get_tree().call_group("game", "note_headshot")
	if _state == "rise" or _state == "land" or _state == "stagger":
		amount *= OPEN_MULT
	amount *= Main.mark_mult(self)   # SUNDER: struck by the anti-tank rifle in the last 30 s (main.gd)
	amount = Main.execute(amount, _hp, MAX_HP, true, head)   # EXECUTIONER
	if _ring_i < BURST_AT.size() and _hp - amount <= MAX_HP * float(BURST_AT[_ring_i]):
		amount = _hp - MAX_HP * float(BURST_AT[_ring_i])   # (it cannot be driven past a desperation)
		if not _burst_due and _state != "burst":
			_burst_due = true
	_hp -= amount
	_hit_flash = 0.08
	get_tree().call_group("game", "boss_hp", clampf(_hp / MAX_HP, 0.0, 1.0))
	if point != Vector3.ZERO and _rng.randf() < 0.3:
		var ex: Array[RID] = [get_rid(), _hitbox.get_rid()]
		Fx.blood(get_tree().current_scene, point, (point - _player.global_position).normalized() if _player != null else Vector3.UP, 0.7, ex, false)
	if _hp <= 0.0:
		_die()

func _die() -> void:
	if _dead:
		return
	_dead = true
	_go("dying")
	if _mark != null and is_instance_valid(_mark):
		_mark.queue_free()
	remove_from_group("bots")
	if _hitbox != null:
		_hitbox.queue_free()
		_hitbox = null
	velocity = Vector3.ZERO
	_move_shape.disabled = false
	_sink = 0.0
	_arch = 0.0
	for g: Array in _globs:
		if is_instance_valid(g[0]):
			(g[0] as Node).queue_free()
	_globs.clear()
	if _glim != null and is_instance_valid(_glim):
		_glim.queue_free()
	if _corpse != null and is_instance_valid(_corpse) and _corpse.visible:
		_corpse.global_transform = _corpse_at
	_corpse = null
	if _spine != null and is_instance_valid(_spine):
		_spine.queue_free()
	_spine = null
	if _spine_hit != null and is_instance_valid(_spine_hit):
		_spine_hit.queue_free()
	_spine_hit = null
	for t in _towers:
		if is_instance_valid(t):
			t.call("fall")
	_towers.clear()
	# its risen drop with it
	for b in get_tree().get_nodes_in_group("infested"):
		if not bool(b.get("_dead")) and b.has_method("take_damage"):
			b.call("take_damage", 99999.0, Vector3.ZERO)
	if _creep != null and is_instance_valid(_creep):
		_creep.wither()               # its floor dies with it
	get_tree().call_group("game", "flash_hitmarker", true)
	Sfx.play_3d(self, global_position + Vector3(0.0, 3.0, 0.0), "host_death", 6.0, 1.0)

# Down onto its knees, the head going back; then forward onto its hands, and
# the glow goes out of it.
func _dying(delta: float) -> void:
	_st += delta
	_quad = lerpf(_quad, 0.0, 1.0 - exp(-4.0 * delta))
	_air = 0.0
	_lash = lerpf(_lash, 0.0, 1.0 - exp(-4.0 * delta))
	_kneel = smoothstep(0.0, 1.2, _st)
	(_mats["glow"] as StandardMaterial3D).albedo_color = COL_GLOW.lerp(Color(0.12, 0.13, 0.1), smoothstep(1.0, 3.0, _st))
	(_mats["vein"] as StandardMaterial3D).albedo_color = COL_GLOW.lerp(Color(0.1, 0.11, 0.08), smoothstep(0.6, 2.6, _st))   # her pulse stops first
	(_mats["veil"] as ShaderMaterial).set_shader_parameter("glow", COL_GLOW.lerp(Color(0.02, 0.02, 0.01), smoothstep(0.6, 2.6, _st)))
	(_mats["veil"] as ShaderMaterial).set_shader_parameter("flash", 0.0)
	(_mats["body"] as ShaderMaterial).set_shader_parameter("glow", COL_GLOW.lerp(Color(0.02, 0.02, 0.01), smoothstep(0.6, 2.6, _st)))
	(_mats["body"] as ShaderMaterial).set_shader_parameter("flash", 0.0)
	_heart.light_energy = 0.2 * (1.0 - smoothstep(0.6, 2.6, _st))
	_orb.light_energy = 0.3 * (1.0 - smoothstep(1.0, 3.0, _st))
	(_mats["shell"] as StandardMaterial3D).emission = Color.BLACK
	if not _did and _st >= 2.2:
		_did = true
		get_tree().call_group("game", "stop_music")
		get_tree().call_group("game", "on_boss_killed")
	_pose(delta)
	if _st > 5.0:
		set_physics_process(false)

# ================================ THE POSE ================================

func _bone_xf(b: int) -> Transform3D:
	return _sk.global_transform * _sk.get_bone_global_pose(b)

# Each hitbox piece onto its bone.
func _place_parts() -> void:
	if _hitbox == null:
		return
	var under := _sink > 0.5
	for p: Array in _parts:
		var cs: CollisionShape3D = p[0]
		cs.disabled = under
		var bx := _bone_xf(p[1])
		var a: Vector3 = bx * (p[2] as Vector3)
		var b: Vector3 = bx * (p[3] as Vector3)
		var axis := b - a
		if axis.length() < 0.001:
			axis = Vector3.UP
		var y := axis.normalized()
		var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
		cs.global_transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)

# The whole body from a handful of numbers, blended between its four
# attitudes: upright and walking, down on all fours, stretched in a leap,
# knelt. Everything is worked out in body space (feet on y = 0, facing -Z).
# The tail's pitches, bone by bone (positive hangs it down): standing, it falls
# from the small of the back like a train and lifts again toward the barb.
const TAIL_UP := [0.7, 0.3, 0.0, -0.25, -0.35, -0.35, -0.3, -0.25]
# (down on all fours the hips are highest and the tail's root points up: it
# rises off them and comes over its back, the barb forward: a scorpion's)
const TAIL_QUAD := [0.45, 0.25, 0.0, -0.3, -0.45, -0.5, -0.4, -0.3]
const TAIL_AIR := [0.55, 0.42, 0.22, 0.05, 0.0, 0.0, 0.0, 0.0]
const TAIL_ARCH := [-0.3, -0.45, -0.5, -0.45, -0.4, -0.35, -0.3, -0.25]
const TAIL_KNEEL :=[0.45, 0.4, 0.15, -0.05, -0.1, -0.1, -0.12, -0.12]

# How it moves: unhurried, and never jerked. Standing, it is a statue that
# breathes: tall, the arms held a little open, a hand coming up now and then
# beside its face; walking, it glides, the trunk level and the shoulders still,
# each foot set down toe first in front of the other. Down on all fours it is
# not a man on his hands and knees but the thing she is: slung low between four
# splayed limbs, knees and elbows up and out, hips higher than the chest, the
# spine in a slow sideways wave, the head craned up off the long neck and held
# dead still on you while the body moves under it, the tail up over its back.
func _pose(delta: float) -> void:
	var O: Array = HostBody.OFFSET
	var walk_w := clampf(_spd / 2.5, 0.0, 1.0)
	_gait_w = lerpf(_gait_w, walk_w, 1.0 - exp(-6.0 * delta))
	_gait = fposmod(_gait + _spd * delta / (4.0 * STRIDE), 1.0)
	_flare = lerpf(_flare, 1.0 if _state == "burst" else 0.0, 1.0 - exp(-5.0 * delta))
	var gw := _gait_w
	var q := _quad
	var a := _air
	var k := _kneel
	var fl := _flare
	var up := (1.0 - q) * (1.0 - a) * (1.0 - k)              # how far it stands as a man stands
	var idle := (1.0 - gw) * up                             # ...and still
	var br := sin(_t * 2.1)                                 # the breath: in and out every three seconds
	var qa := smoothstep(0.2, 0.8, q)                       # its hands: last off the ground as it rises
	var coil := sin(_t * 1.3)                               # the wave that runs along it when it is down
	# ---- the trunk: at a walk it sinks a little onto bent legs and stays
	# there, level; the hips roll and nothing above them answers. Standing, its
	# weight drifts from foot to foot. Down, the hips stay up and the chest goes
	# to the ground ----
	var hip_y := HostBody.HIP - 0.2 * gw + (0.006 * br + 0.012 * sin(_t * 0.9)) * idle + 0.05 * fl * up
	hip_y = lerpf(hip_y, 0.85 + 0.025 * sin(_t * 2.6), q)
	hip_y = lerpf(hip_y, 1.35, a)
	hip_y = lerpf(hip_y, 1.0, k)
	var lean := lerpf(0.03 * gw, 2.0, q)
	lean = lerpf(lean, 1.3, a)
	lean = lerpf(lean, 0.12, k)
	var loin := lerpf(0.03, 0.0, q)
	loin = lerpf(loin, -0.1, a)
	loin = lerpf(loin, 0.12, k)
	var ribs := lerpf(0.02 + 0.015 * br * up - 0.14 * fl, -0.25, q)
	ribs = lerpf(ribs, -0.2, a)
	ribs = lerpf(ribs, 0.28, k)
	var sway := 0.06 * sin(TAU * _gait) * gw + 0.03 * sin(_t * 0.55) * idle + 0.07 * coil * q
	var twist := 0.03 * sin(TAU * _gait) * gw
	var roll := 0.05 * sin(TAU * _gait) * gw + 0.02 * sin(_t * 0.55) * idle + 0.05 * sin(_t * 1.3 + 1.0) * q
	var shift := Vector3(0.03 * sin(_t * 0.55), 0.0, 0.0) * idle
	var lash := _lash
	var pel := Transform3D(Basis(Vector3.UP, sway - lash * 0.25) * Basis(Vector3.RIGHT, -lean) * Basis(Vector3.FORWARD, roll),
		Vector3(0.0, hip_y, 0.0) + shift)
	_sk.set_bone_pose_position(HostBody.ROOT, pel.origin)
	_sk.set_bone_pose_rotation(HostBody.ROOT, pel.basis.get_rotation_quaternion())
	# (down, a turn about the spine's own forward is a bend to the side: the wave)
	var ql := Basis(Vector3.UP, -twist * 0.5 - lash * 0.15) * Basis(Vector3.RIGHT, -loin) \
		* Basis(Vector3.FORWARD, -roll * 0.5 + 0.12 * sin(_t * 1.3 - 0.7) * q)
	var gl := pel * Transform3D(ql, O[HostBody.LOIN])
	_sk.set_bone_pose_rotation(HostBody.LOIN, ql.get_rotation_quaternion())
	var qr := Basis(Vector3.UP, -twist * 0.5 - lash * 0.15) * Basis(Vector3.RIGHT, -ribs) \
		* Basis(Vector3.FORWARD, -roll * 0.7 + 0.14 * sin(_t * 1.3 - 1.4) * q)
	var gr := gl * Transform3D(qr, O[HostBody.RIBS])
	_sk.set_bone_pose_rotation(HostBody.RIBS, qr.get_rotation_quaternion())
	# ---- the head: on you, turned to you without hurry, and cocked a little as
	# it considers you (slowly, standing; like a bird's when it is down, the
	# long neck craned right up to keep the face on you); bowed when it kneels,
	# thrown back at a desperation ----
	if _player != null and is_instance_valid(_player) and not _dead:
		var head_at := global_transform * (gr * Vector3(0.0, 0.62, -0.02))
		var tgt := global_transform.basis.inverse() * (_player.global_position + Vector3(0.0, 1.5, 0.0) - head_at)
		if tgt.length() > 0.1:
			_look = _look.slerp(tgt.normalized(), 1.0 - exp(-3.5 * delta))
	var want := Basis.looking_at(_look if _look.length() > 0.01 else Vector3.FORWARD, Vector3.UP)
	want = want * Basis(Vector3.RIGHT, -0.7 * k * (1.0 if not _dead else -0.6) + 0.3 * fl)
	want = want * Basis(Vector3.BACK, (0.1 * sin(_t * 0.45) + 0.06 * sin(_t * 0.23 + 1.0)) * up + 0.2 * sin(_t * 0.8) * q)
	var rel := (gr.basis.orthonormalized().inverse() * want).get_rotation_quaternion()
	var lim := lerpf(1.2, 2.0, q)
	if rel.get_angle() > lim:
		rel = Quaternion.IDENTITY.slerp(rel, lim / rel.get_angle())
	var qt := Quaternion.IDENTITY.slerp(rel, 0.5)
	_sk.set_bone_pose_rotation(HostBody.THROAT, qt)
	_sk.set_bone_pose_rotation(HostBody.SKULL, qt)
	# ---- the arms: held a little off the body, the hands turned open (the
	# long fingers fanned to the front), never quite still; at a walk they
	# trail. Now and then one hand comes up, open, beside its face: a blessing,
	# or a beckoning. When the tail comes over to spit, the right hand goes out
	# toward you; at a desperation both open wide and lift. Down, they are
	# planted wide, one ahead of the other, the elbows up and out ----
	for side in 2:
		var s := 1.0 if side == 0 else -1.0
		var ua: int = HostBody.ARM_R if side == 0 else HostBody.ARM_L
		var sh: Vector3 = gr * (O[ua] as Vector3)
		var ph := fposmod(_gait + 0.5 * float(side), 1.0)
		var drift := 0.03 * sin(_t * 0.4 + 2.0 * float(side)) * idle
		var hand := sh + Vector3(s * (0.2 + drift + 0.04 * gw),
			-1.08 + 0.02 * br * up + 0.03 * sin(_t * 0.7 + 2.3 * float(side)) * idle,
			lerpf(-0.1, 0.16, gw) + 0.1 * gw * cos(TAU * ph) - drift)
		var pole := gr.basis * Vector3(0.35 * s, 0.0, 1.0)
		var ges := pow(maxf(0.0, sin(_t * 0.33 + PI * float(side) + 0.6)), 8.0) * up * (1.0 - fl)
		var cast := _arch * (1.0 - fl) * up * (1.0 if side == 0 else 0.0)
		hand = hand.lerp(sh + Vector3(s * 0.26, 0.1, -0.42), ges)
		hand = hand.lerp(sh + _look.normalized() * 1.0 + Vector3(0.0, 0.12, 0.0), cast)
		pole = pole.lerp(Vector3(0.5 * s, -1.0, 0.35), maxf(ges, cast))
		hand = hand.lerp(Vector3(sh.x + s * 0.3, 0.045, sh.z - 0.38 - 0.1 * s), qa)
		hand = hand.lerp(sh + Vector3(s * 0.45, -0.12, -1.05), a)      # reaching, the claws spread
		hand = hand.lerp(Vector3(sh.x + s * 0.1, 0.06, sh.z - 0.15), k)  # on the ground at its knees
		hand = hand.lerp(sh + Vector3(s * 0.88, 0.3, -0.12), fl * (1.0 - q) * (1.0 - a))
		pole = pole.lerp(Vector3(0.5 * s, 1.0, 0.3), qa)
		pole = pole.lerp(Vector3(0.0, -1.0, 0.5), fl * (1.0 - q) * (1.0 - a))
		var ik := Bot._two_bone(sh, hand, HostBody.UPPER, HostBody.FOREARM, pole, false)
		var ub: Basis = ik[0]
		var fb: Basis = ik[1]
		var curl := (0.18 + 0.1 * sin(_t * 0.8 + 2.0 * float(side))) * up
		var hb := (fb * Basis(Vector3.UP, s * 1.1) * Basis(Vector3.RIGHT, curl)).orthonormalized()
		hb = hb.slerp(Basis(Vector3.RIGHT, PI * 0.5), k * 0.8)
		# (down: the hand flat, the fingers spread on the ground and turned out)
		hb = hb.slerp(Basis(Vector3.UP, -s * 0.45) * Basis(Vector3(0.0, s, 0.0), Vector3(0.0, 0.0, 1.0), Vector3(s, 0.0, 0.0)), qa)
		_sk.set_bone_pose_rotation(ua, (gr.basis.inverse() * ub).get_rotation_quaternion())
		_sk.set_bone_pose_rotation(ua + 1, (ub.inverse() * fb).get_rotation_quaternion())
		_sk.set_bone_pose_rotation(ua + 2, (fb.inverse() * hb).orthonormalized().get_rotation_quaternion())
	# ---- the legs: at a walk, long low steps, each foot swung through with
	# the toe pointed and set down nearly in front of the other. Down, they
	# are folded wide of the hips, the knees up beside its back, on the toes ----
	for side in 2:
		var s := 1.0 if side == 0 else -1.0
		var th: int = HostBody.LEG_R if side == 0 else HostBody.LEG_L
		var ph := fposmod(_gait + 0.5 * float(side), 1.0)
		var z: float
		var y := HostBody.ANKLE
		var toe := 0.0
		if ph < 0.5:
			z = lerpf(-STRIDE, STRIDE, ph / 0.5)
		else:
			var u := (ph - 0.5) / 0.5
			z = lerpf(STRIDE, -STRIDE, smoothstep(0.0, 1.0, u))
			y += 0.22 * sin(PI * u)
			toe = -0.45 * sin(PI * u)
		var foot := Vector3((0.15 - 0.08 * gw) * s, y, z * gw)
		foot = foot.lerp(Vector3(0.45 * s, 0.33, 0.45 + 0.12 * s), q)
		foot = foot.lerp(Vector3(0.2 * s, hip_y - 0.4, 1.6), a)
		foot = foot.lerp(Vector3(0.2 * s, HostBody.ANKLE, 0.8), k)
		toe = lerpf(toe * gw, 0.6, k)
		# the foot coming down: its fall, soft and heavy
		if gw > 0.4 and up > 0.5 and float(_ph_prev[side]) > 0.85 and ph < 0.15 and not _dead and is_inside_tree():
			Sfx.play_3d(self, global_transform * foot, "host_step", -3.0, _rng.randf_range(0.92, 1.08))
		_ph_prev[side] = ph
		var hip: Vector3 = pel * (O[th] as Vector3)
		var kpole := Vector3(0.12 * s, 0.0, -1.0).lerp(Vector3(0.6 * s, 0.8, -0.4), q)
		var ik := Bot._two_bone(hip, foot, HostBody.THIGH, HostBody.SHIN, kpole, true)
		var tb: Basis = ik[0]
		var sb: Basis = (ik[1] as Basis).orthonormalized()
		var fb := Basis(Vector3.RIGHT, toe)
		fb = fb.slerp(Basis(Vector3.UP, -s * 0.5) * Basis(Vector3.RIGHT, -0.75), q)          # heel up, toes out
		fb = fb.slerp((sb * Basis(Vector3.RIGHT, -PI * 0.5 + 0.3)).orthonormalized(), a)     # pointed, in a leap
		_sk.set_bone_pose_rotation(th, (pel.basis.inverse() * tb).get_rotation_quaternion())
		_sk.set_bone_pose_rotation(th + 1, (tb.inverse() * sb).get_rotation_quaternion())
		_sk.set_bone_pose_rotation(th + 2, (sb.inverse() * fb).orthonormalized().get_rotation_quaternion())
	# ---- the tail: held off the ground behind like a train, a slow wave always
	# running down it; a lash brings it round through the front ----
	for i in HostBody.TAIL_N:
		var pitch: float = TAIL_UP[i]
		pitch = lerpf(pitch, TAIL_QUAD[i], q)
		pitch = lerpf(pitch, TAIL_AIR[i], a)
		pitch = lerpf(pitch, TAIL_KNEEL[i], k)
		var f := float(i) / float(HostBody.TAIL_N - 1)
		var yaw := sin(_t * 1.5 - float(i) * 0.75) * lerpf(0.06, 0.2, f) * (1.0 - a) * (1.0 - 0.4 * q)
		yaw += 0.07 * sin(TAU * _gait + PI) * gw * (1.0 - f)   # its root swinging with the hips
		yaw += lash * lerpf(0.45, 0.2, f) + k * 0.28   # (knelt, it coils round beside it)
		pitch = lerpf(pitch, TAIL_ARCH[i], _arch)       # up and over its shoulder to throw
		pitch -= absf(lash) * 0.4 * (1.0 - f)
		pitch += 0.02 * br * up * (1.0 - f)              # its root heaving with the breath
		pitch += 0.05 * sin(_t * 1.1 - float(i) * 0.6) * f * (1.0 - a)
		pitch -= 0.18 * gw * up * (1.0 - f)              # (and gathered up clear of the legs at a walk)
		_sk.set_bone_pose_rotation(HostBody.TAIL + i, (Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)).get_rotation_quaternion())
	# ---- her wings. The forewings stand behind his head as a collar, and go
	# on standing as the trunk goes down (a hood, then); they open a little
	# with each beat of her, wide and shivering at a desperation, and lean out
	# of the tail's way when it comes over the shoulder. The hindwings hang from
	# his shoulder blades as a mantle whatever the trunk does: they trail at a
	# walk, open in a leap, and when it is down they are lifted up and back off
	# it, half open, either side of the tail ----
	var rb := gr.basis.orthonormalized()
	var stand := Basis.IDENTITY.slerp(rb, 0.4)
	var open := maxf(a, fl)
	var beat := pow(maxf(0.0, sin(fposmod(_beat, 1.0) * TAU)), 6.0)
	for side in 2:
		var s := 1.0 if side == 0 else -1.0
		var fan := (0.03 * br + 0.04 * beat) * up + 0.3 * fl + 0.45 * _arch + 0.14 * q + 0.03 * sin(_t * 23.0 + float(side)) * fl
		var vb := stand * Basis(Vector3.BACK, -s * fan)
		_sk.set_bone_pose_rotation(HostBody.VEIL + side, (rb.inverse() * vb).get_rotation_quaternion())
		var wi: int = HostBody.WING + side * 2
		var piv: Vector3 = gr * (O[wi] as Vector3)
		var back := acos(clampf((piv.y - 0.3) / HostBody.WING_LEN, 0.0, 1.0)) + 0.12 + 0.18 * gw + 0.02 * br * up
		back = lerpf(back, 2.15 + 0.06 * coil, q)
		var swing := 0.06 * sin(TAU * _gait + PI * float(side)) * gw + 0.02 * sin(_t * 0.6 + 2.0 * float(side)) * idle
		for e in 2:
			var spread := (0.9 if e == 0 else 1.5) * open + (0.25 if e == 0 else 0.8) * q * (1.0 - open)
			spread += (0.3 * _arch + 0.2 * up * (1.0 - open)) * float(e) + swing * (0.5 + float(e))
			var wb := Basis(Vector3.BACK, s * spread) * Basis(Vector3.RIGHT, -back)
			_sk.set_bone_pose_rotation(wi + e, (rb.inverse() * wb).get_rotation_quaternion())
	_rig.position.y = -_sink * 4.0

class Hitbox extends StaticBody3D:
	var body: Node
	var _dead: bool:
		get:
			return body == null or not is_instance_valid(body) or bool(body.get("_dead"))

	func take_damage(amount: float, point: Vector3, attacker: Node = null) -> void:
		if body != null and is_instance_valid(body):
			body.take_damage(amount, point, attacker)

	func is_head_point(point: Vector3) -> bool:
		return body != null and is_instance_valid(body) and bool(body.is_head_point(point))

# An ACID TOWER, planted at a desperation: a spire of its bone out of a knot of
# its flesh, a green bulb in it that spits acid at you while you are in sight
# and in reach. It keeps the creep round it alive (and laid again where you
# burn it); kill it and that creep dies back. They fall with the Host.
class Tower extends StaticBody3D:
	const HP := 900.0
	const RANGE := 34.0
	const FIRE_CD := 2.0
	const ACID_DMG := 12.0
	const ACID_SPEED := 24.0
	const CREEP_R := 7.0
	var host: Node
	var _creep = null
	var _hp := HP
	var _dead := false
	var _t := 1.5
	var _creep_t := 0.0
	var _bulb: MeshInstance3D
	var _vis: Node3D                 # (what grows and shrinks: Jolt will not scale the body)
	var _flash := 0.0

	func setup(h: Node, mats: Dictionary, creep) -> void:
		host = h
		_creep = creep
		collision_layer = 1 << 9
		collision_mask = 0
		add_to_group("bot_part")
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.5
		cap.height = 3.4
		cs.shape = cap
		cs.position.y = 1.7
		add_child(cs)
		_vis = Node3D.new()
		add_child(_vis)
		var base := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		Build.props(bm, {top_radius = 0.35, bottom_radius = 0.8, height = 1.2})
		base.mesh = bm
		base.material_override = mats["flesh"]
		base.position.y = 0.5
		_vis.add_child(base)
		var spire := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		Build.props(sm, {top_radius = 0.02, bottom_radius = 0.3, height = 3.0})
		spire.mesh = sm
		spire.material_override = mats["bone"]
		spire.position.y = 2.4
		_vis.add_child(spire)
		for i in 3:
			var sp := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			Build.props(cm, {top_radius = 0.01, bottom_radius = 0.12, height = 1.1})
			sp.mesh = cm
			sp.material_override = mats["bone"]
			var a := TAU * float(i) / 3.0
			sp.transform = Transform3D(Basis(Vector3(cos(a), 0.0, sin(a)).cross(Vector3.UP).normalized(), 0.7), Vector3(cos(a) * 0.45, 1.2, sin(a) * 0.45))
			_vis.add_child(sp)
		_bulb = MeshInstance3D.new()
		var bs := SphereMesh.new()
		bs.radius = 0.3
		bs.height = 0.6
		_bulb.mesh = bs
		_bulb.material_override = mats["glow"]
		_bulb.position.y = 1.9
		_vis.add_child(_bulb)
		var lt := OmniLight3D.new()
		Build.props(lt, {light_color = Color(0.72, 1.0, 0.3), light_energy = 1.2, omni_range = 6.0})
		lt.position.y = 1.9
		_vis.add_child(lt)
		_vis.scale = Vector3.ONE * 0.05
		create_tween().tween_property(_vis, "scale", Vector3.ONE, 0.8)
		if _creep != null and is_instance_valid(_creep):
			_creep.add_patch(global_position, CREEP_R, -1.0, 0.1)

	func _physics_process(delta: float) -> void:
		if _dead:
			return
		_flash = maxf(0.0, _flash - delta)
		_bulb.scale = Vector3.ONE * (1.0 + 0.12 * sin(float(Time.get_ticks_msec()) * 0.006) + _flash * 2.0)
		_creep_t -= delta
		if _creep_t <= 0.0:
			_creep_t = 6.0
			if _creep != null and is_instance_valid(_creep):
				_creep.add_patch(global_position, CREEP_R, -1.0, 0.05)
		_t -= delta
		if _t > 0.0:
			return
		_t = FIRE_CD
		var pl := get_tree().get_first_node_in_group("player") as Node3D
		if pl == null:
			return
		var from := _bulb.global_position
		var aim := pl.global_position + Vector3(0.0, 1.1, 0.0)
		if from.distance_to(aim) > RANGE:
			return
		var q := PhysicsRayQueryParameters3D.create(from, aim, 1)
		var ex: Array[RID] = [get_rid()]
		if pl is CollisionObject3D:
			ex.append((pl as CollisionObject3D).get_rid())
		q.exclude = ex
		if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			return
		var p := Projectile.new()
		get_tree().current_scene.add_child(p)
		p.setup(from, (aim - from).normalized(), self, ACID_DMG, ACID_SPEED, PackedStringArray(["player"]), Color(0.72, 1.0, 0.3))
		Sfx.play_3d(self, from, "host_spit", -2.0, 1.5)

	func take_damage(amount: float, point: Vector3, _attacker: Node = null) -> void:
		if _dead:
			return
		_hp -= amount * Main.mark_mult(self)   # (SUNDER)
		_flash = 0.06
		if point != Vector3.ZERO:
			Fx.impact(get_tree().current_scene, point, Vector3.UP, Color(0.3, 0.07, 0.05), 0.5)
		if _hp <= 0.0:
			get_tree().call_group("game", "flash_hitmarker", true)
			fall()

	func is_head_point(_point: Vector3) -> bool:
		return false

	func fall() -> void:
		if _dead:
			return
		_dead = true
		collision_layer = 0
		if _creep != null and is_instance_valid(_creep):
			_creep.scorch(global_position, CREEP_R)
		Fx.impact(get_tree().current_scene, global_position + Vector3(0.0, 1.5, 0.0), Vector3.UP, Color(0.72, 1.0, 0.3), 2.0)
		Sfx.play_3d(self, global_position, "host_squelch", 2.0, 0.6)
		var tw := create_tween()
		tw.tween_property(_vis, "scale", Vector3(1.0, 0.05, 1.0), 0.9)
		tw.tween_callback(queue_free)

# The spine, to shoot at while it feeds (host.gd _draw_spine places it).
class SpineHit extends StaticBody3D:
	var host: Node
	var _dead: bool:
		get:
			return host == null or not is_instance_valid(host) or bool(host.get("_dead"))

	func take_damage(amount: float, point: Vector3, _attacker: Node = null) -> void:
		if host != null and is_instance_valid(host):
			host.spine_hit(amount * Main.mark_mult(self), point)   # (SUNDER)

	func is_head_point(_point: Vector3) -> bool:
		return false
