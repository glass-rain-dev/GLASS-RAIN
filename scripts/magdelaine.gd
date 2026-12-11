extends Node3D
# MAGDELAINE, for the story's scenes (2026-12-10, asked for: "a tan skinned
# woman, black, slightly greying streaked hair in a bun, with in a purple blazer
# sitting at a desk. she should have no distinguishable facial features save a
# fairly tall, elegant triangular nose and sharp, small ears. her whole upper
# body should be fading off into shadow so it should be hard to make out her
# features or even much about her above her mid-torso, the classic wreathed in
# shadow boss look"). Add one anywhere: it builds itself in _ready, sat at her
# desk facing -Z (the desk in front of her), her floor at y 0. Her portrait is
# tools/make_portrait.gd BOSS=magdelaine. The same day the nose was made smaller
# and thinner and her head kept square to her body (asked for: as first made,
# long and shown in profile, it was "kinda ridiculous and kills the shadow
# effect"; "its fine if the nose doesnt show up").
#
# Built here, once, not on the garrison's rig: one mesh in this node's own
# space (so the shadow is measured up her in it) out of the little builders at
# the end (_blob, _tube, _rbox, _tri). Every surface is SHADOW_SHADER: as lit as
# anything up to SHADE_LO (her middle), then going into the dark by SHADE_HI on
# a smoky, uneven edge, and above it all but black (SHADE_LEFT): only her
# outline against what is behind her. (A cold rim of fresnel light round her
# edges was taken off the same day, asked for.) Her face has only a small
# nose: no eyes, no mouth. The desk and what is on it are not shadowed (`shadowed` 0). The light
# is her desk lamp's (`lamp`, under its green shade at her left).
#
# `live` (set before she is added) is the title's office (main.gd
# `_menu_office`, 2026-12-10, asked for: "waiting in her office to hear the next
# update from daybreak, landline next to her, papers on her desk, occasionally
# shifting and even more occasionally playing with one of those newtons cradle
# knick knacks on her desk"): her body goes on a small rig (`_rig`: hips,
# chest, head, arms and the joints of her right hand, her mesh weighted as it is
# built, `_weigh`), the desk gets the phone (`_phone`) and the cradle
# (`_cradle`), and she lives (`_process`): she breathes, shifts now and then
# (`SHIFTS`: sits back, leans in, her weight onto a side, a look at the phone),
# and more rarely reaches out (`_key_at`), lifts the cradle's end ball and
# lets it go, and watches it knock (`_cradle_tick`). Her arms are solved to
# their wrists (`_reach`), so her hands stay on the desk whatever her body
# does. The shadow is measured in this node's space after the rig has moved
# her, so it stays where it is and she moves through it.
const Build = preload("res://scripts/build.gd")
const Sfx = preload("res://scripts/sfx.gd")

const SKIN := Color(0.58, 0.385, 0.285)
const BLAZER := Color(0.255, 0.095, 0.405)
const LAPEL := Color(0.155, 0.055, 0.24)
const BLOUSE := Color(0.045, 0.04, 0.05)
const HAIR := Color(0.03, 0.026, 0.028)
const STREAK := Color(0.62, 0.62, 0.64)    # the grey in it
const WOOD := Color(0.16, 0.085, 0.045)
const PAD := Color(0.08, 0.15, 0.1)        # the blotter's green leather
const LEATHER := Color(0.045, 0.03, 0.028)
const PAPER := Color(0.78, 0.75, 0.68)
const GOLD := Color(0.64, 0.46, 0.23)
const GLASS := Color(0.04, 0.32, 0.15)     # the lamp's shade
const LAMP := Color(1.0, 0.85, 0.64)
const SHADE_LO := 0.85                     # where the dark begins (her middle, sat)...
const SHADE_HI := 1.135                    # ...and where it has all but taken her
const SHADE_LEFT := 0.015                  # what the desk light can still reach
const HEAD_AT := Vector3(0.0, 1.365, -0.078)
const HEAD_TURN := Vector3(-0.08, 0.0, 0.0)   # down a touch, square to her body
const RX := 0.077                          # her head's half width, height and depth
const RY := 0.115
const RZ := 0.098
const BUN_DIR := Vector3(0.0, 0.6, 0.8)    # where her hair is drawn back to, from her head's centre
const LAMP_AT := Vector3(-0.72, 0.76, -0.34)

# ---- live: her rig, the phone, the cradle
enum { B_ROOT, B_SPINE, B_CHEST, B_HEAD, B_RUP, B_RFORE, B_RHAND, B_LUP, B_LFORE, B_LHAND }
const PARENT := [-1, 0, 1, 2, 2, 4, 5, 2, 7, 8]
const SPINE_AT := Vector3(0.0, 0.56, 0.03)    # where she bends, sat
const CHEST_AT := Vector3(0.0, 0.92, -0.028)
const NECK_AT := Vector3(0.0, 1.266, -0.056)
# live, the dark begins where the office's hung lamps stop reaching her, at her
# chest (sat behind the desk, the portrait's line left nothing of her above it)
const LIVE_LO := 0.932
const LIVE_HI := 1.165
const PHONE_AT := Vector3(-0.65, 0.76, -0.745)
const PHONE_YAW := 0.5                      # turned toward her
const CRADLE_AT := Vector3(0.397, 0.76, -0.559)
const CR_H := 0.2                           # its rails over the desk
const CR_L := 0.14                          # how far each ball hangs under them
const CR_R := 0.021                         # a ball
const CR_GAP := 0.0425                      # ball to ball, touching
const CR_W := 8.37                          # each swing's angular frequency (sqrt(g / CR_L))
const CR_LOSS := 0.955                      # what a knock keeps of the swing
const CR_LOW := 0.07                        # under it the ends stop trading and the five swing together
const LIFT := 0.5                           # how far she draws the end ball out (rad)
const RELEASE := 2.95                       # ...and when she lets it go, into her reach
# the pinch: where the fingers meet the ball, in the hand's own frame
# (across, up, toward the fingertips), and which way the fingers point
const GRIP := Vector3(-0.040, -0.042, 0.101)
const PINCH_FWD := Vector3(0.38, -0.22, -0.90)
# what she does now and then: [hips, head (each pitch, yaw, roll), in, hold, out, mirrored]
const SHIFTS := [
	[Vector3(0.075, 0.0, 0.0), Vector3(0.06, 0.0, 0.0), 1.6, Vector2(2.5, 4.5), 1.8, false],      # sits back
	[Vector3(-0.07, 0.0, 0.0), Vector3(-0.15, 0.0, 0.0), 1.4, Vector2(2.0, 3.5), 1.6, false],    # leans in over her hands
	[Vector3(0.0, 0.045, 0.05), Vector3(0.0, -0.04, -0.045), 1.2, Vector2(2.0, 4.0), 1.4, true],  # her weight onto one side
	[Vector3(0.0, 0.05, 0.0), Vector3(-0.2, 0.3, 0.03), 0.9, Vector2(1.4, 2.4), 1.2, false],     # a look at the phone
]
const PLAY_EVERY := Vector2(32.0, 55.0)
const SHIFT_GAP := Vector2(5.0, 11.0)

# her body sat: [height, half width, depth before, depth behind, how far forward, squareness]
const TORSO := [
	[0.48, 0.18, 0.11, 0.12, 0.02, 2.6], [0.6, 0.187, 0.128, 0.125, 0.0, 2.6],
	[0.72, 0.163, 0.12, 0.11, -0.008, 2.5], [0.77, 0.15, 0.114, 0.103, -0.012, 2.4],
	[0.81, 0.143, 0.108, 0.102, -0.018, 2.3], [0.85, 0.144, 0.109, 0.104, -0.021, 2.3],
	[0.89, 0.15, 0.116, 0.109, -0.025, 2.35], [0.95, 0.166, 0.133, 0.114, -0.03, 2.38],
	[0.99, 0.172, 0.142, 0.116, -0.033, 2.4], [1.025, 0.174, 0.14, 0.116, -0.034, 2.35],
	[1.065, 0.17, 0.122, 0.112, -0.035, 2.3], [1.105, 0.174, 0.101, 0.102, -0.036, 2.45],
	[1.14, 0.19, 0.09, 0.091, -0.036, 2.65], [1.168, 0.181, 0.08, 0.081, -0.036, 2.5],
	[1.184, 0.157, 0.074, 0.076, -0.037, 2.3], [1.197, 0.115, 0.068, 0.068, -0.039, 2.2],
	[1.218, 0.067, 0.058, 0.061, -0.043, 2.0], [1.228, 0.055, 0.05, 0.055, -0.046, 2.0],
]

const SHADOW_SHADER := """
shader_type spatial;
uniform vec3 albedo : source_color = vec3(0.5);
uniform float rough = 0.7;
uniform float metal = 0.0;
uniform float shadowed = 1.0;
uniform float shade_lo = 0.9;
uniform float shade_hi = 1.22;
uniform float shade_left = 0.035;
uniform float streaks = 0.0;
uniform float cloth = 0.0;
uniform vec3 streak_col : source_color = vec3(0.6);
uniform vec3 glow : source_color = vec3(0.0);
uniform float glow_e = 0.0;
varying vec3 vp;

float h3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}
float n3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1.0, 0.0, 0.0)), f.x), mix(h3(i + vec3(0.0, 1.0, 0.0)), h3(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(h3(i + vec3(0.0, 0.0, 1.0)), h3(i + vec3(1.0, 0.0, 1.0)), f.x), mix(h3(i + vec3(0.0, 1.0, 1.0)), h3(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}
float n1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(h3(vec3(i, 7.0, 3.0)), h3(vec3(i + 1.0, 7.0, 3.0)), f);
}
void vertex() {
	vp = VERTEX;
}
void fragment() {
	// the edge of the dark is smoke, not a line
	float wisp = (n3(vp * 7.0) - 0.5) * 0.18 + (n3(vp * 21.0 + 3.1) - 0.5) * 0.07;
	float k = mix(1.0, 1.0 - smoothstep(shade_lo, shade_hi, vp.y + wisp), shadowed);
	float lit = mix(shade_left, 1.0, k);
	vec3 col = albedo;
	float s = 0.0;
	if (streaks > 0.0) {
		// grey strands drawn back with the hair (UV.x runs round the way it is drawn)
		s = smoothstep(0.7, 0.88, n1(UV.x * 150.0)) + smoothstep(0.66, 0.84, n1(UV.x * 34.0 + 5.0)) * 0.8;
		s = clamp(s, 0.0, 1.0) * streaks;
		col = mix(col, streak_col, s);
	}
	// The grain is laid out on the cutting table (UV2), so it moves with her.
	// Fade the fine twill away at the distance of the office camera.
	if (cloth > 0.0) {
		vec2 threads = UV2 * 185.0;
		float fine = 1.0 - smoothstep(0.22, 0.8, length(fwidth(threads)));
		float nap = n3(vec3(UV2 * 57.0, 4.5)) - 0.5;
		float weave = sin(6.283 * (threads.x + threads.y * 0.57 + nap * 0.84)) * fine;
		col *= 1.0 + cloth * (nap * 0.27 + weave * 0.09);
	}
	ALBEDO = col * lit;
	ROUGHNESS = mix(1.0, rough, k);
	METALLIC = metal * k;
	SPECULAR = 0.5 * mix(0.012, 1.0, k);
	// The briefing plays over pure black. Leave the faintest body of
	// shadow over it, continuous from her collar to her hair. No rim.
	float dark = 0.009 + 0.003 * wisp + 0.003 * NORMAL.z;
	EMISSION = glow * glow_e + vec3(0.94, 0.85, 1.0) * dark * (1.0 - k);
}
"""

var lamp: Light3D
var live := false
var _st := {}             # the meshes being built into, by slot: one of the three below
var _her := {}
var _still := {}
var _ball := {}
var _grp := 0
var _weigh := Callable()  # live: each vertex of her given its bones and weights as it is laid
var _mats := {}
var _sk: Skeleton3D
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _act := {}            # what she is doing ({} sat still)
var _next := INF          # when she next shifts, and plays (from `wake`)
var _play_at := INF
var _pinch_q := Quaternion.IDENTITY
var _balls: Array[Node3D] = []
var _cr := {}             # the cradle's swing ({} at rest)
var _click: AudioStreamPlayer

# slot: [albedo, roughness, metal, shadowed, extra]
const LOOKS := {
	"skin": [SKIN, 0.69, 0.0, 1.0], "nail": [Color(0.54, 0.29, 0.255), 0.34, 0.0, 1.0],
	"blazer": [BLAZER, 0.76, 0.0, 1.0, {"cloth": 1.0}], "lapel": [LAPEL, 0.53, 0.0, 1.0, {"cloth": 0.6}],
	"welt": [Color(0.315, 0.155, 0.415), 0.56, 0.0, 1.0], "cuff": [Color(0.46, 0.388, 0.425), 0.62, 0.0, 1.0],
	"blouse": [BLOUSE, 0.4, 0.0, 1.0], "hair": [HAIR, 0.45, 0.0, 1.0, {"streaks": 0.55, "streak_col": STREAK}],
	"gold": [GOLD, 0.44, 0.88, 1.0], "chair": [LEATHER, 0.5, 0.0, 1.0],
	"wood": [WOOD, 0.35, 0.0, 0.0], "pad": [PAD, 0.7, 0.0, 0.0], "paper": [PAPER, 0.9, 0.0, 0.0],
	"folder": [LEATHER, 0.6, 0.0, 0.0], "lacquer": [Color(0.02, 0.02, 0.022), 0.15, 0.0, 0.0],
	"brass": [Color(0.45, 0.33, 0.16), 0.45, 1.0, 0.0], "glass": [GLASS, 0.12, 0.0, 0.0, {"glow": GLASS, "glow_e": 0.12}],
	"glow": [Color(0.0, 0.0, 0.0), 1.0, 0.0, 0.0, {"glow": LAMP, "glow_e": 2.2}],
	"chrome": [Color(0.86, 0.87, 0.9), 0.08, 1.0, 0.0], "string": [Color(0.72, 0.72, 0.7), 0.5, 0.0, 0.0],
	"plastic": [Color(0.022, 0.022, 0.025), 0.5, 0.0, 0.0], "keys": [Color(0.4, 0.4, 0.38), 0.55, 0.0, 0.0],
	"display": [Color(0.02, 0.05, 0.03), 0.2, 0.0, 0.0, {"glow": Color(0.35, 0.75, 0.5), "glow_e": 0.3}],
	"led": [Color(0.0, 0.0, 0.0), 1.0, 0.0, 0.0, {"glow": Color(0.25, 1.0, 0.4), "glow_e": 1.6}],
}

func _ready() -> void:
	_st = _her
	if live:
		_weigh = _w_torso
	_body()
	_arm(1.0)
	_arm(-1.0)
	_head()
	_weigh = Callable()
	_st = _still
	_chair()
	_desk()
	if live:
		_phone()
		_cradle()
	var body := MeshInstance3D.new()
	body.mesh = _commit(_her)
	if live:
		_sk = _rig()
		_sk.add_child(body)
		body.skeleton = NodePath("..")
		body.skin = _sk.create_skin_from_rest_transforms()
	else:
		add_child(body)
	var still := MeshInstance3D.new()
	still.mesh = _commit(_still)
	add_child(still)
	if live:
		# A little of the lamplight bounced off the blotter onto the books.
		# Behind her, facing the shelves, so her head is still in silhouette.
		var bounce := SpotLight3D.new()
		Build.props(bounce, {position = Vector3(-0.075, 1.09, 0.105), rotation = Vector3(0.37, PI, 0.0),
			light_color = Color(1.0, 0.78, 0.56), light_energy = 0.82, spot_range = 1.55,
			spot_angle = 62.0, spot_angle_attenuation = 1.2, light_specular = 0.0})
		add_child(bounce)
		# her lamp shines down from under its shade onto the desk and her hands, never up
		# into her face: the office's light is all from below her shoulders
		lamp = SpotLight3D.new()
		Build.props(lamp, {light_color = LAMP, light_energy = 2.6, spot_range = 1.9, spot_angle = 82.0,
			spot_attenuation = 1.0, spot_angle_attenuation = 1.4, shadow_enabled = true,
			position = LAMP_AT + Vector3(0.0, 0.25, 0.0), rotation = Vector3(-PI * 0.5, 0.0, 0.0)})
	else:
		lamp = OmniLight3D.new()
		Build.props(lamp, {light_color = LAMP, light_energy = 1.03, omni_range = 1.9, omni_attenuation = 1.1,
			shadow_enabled = false, position = LAMP_AT + Vector3(0.0, 0.24, 0.0)})
	add_child(lamp)
	set_process(live)
	if live:
		add_to_group("menu_live")
		_rng.randomize()
		_pinch_q = _pinch()
		_click = AudioStreamPlayer.new()
		_click.stream = Sfx._stream("cradle")
		add_child(_click)

# Every slot built into `sts` committed into one mesh, each with its material.
func _commit(sts: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for slot: String in sts:
		var st: SurfaceTool = sts[slot]
		st.generate_normals()
		st.index()
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _mat(slot))
	return mesh

func _mat(slot: String) -> ShaderMaterial:
	if _mats.has(slot):
		return _mats[slot]
	if not _mats.has("_shader"):
		var sh := Shader.new()
		sh.code = SHADOW_SHADER
		_mats["_shader"] = sh
	var lit_up := 9.0 if OS.get_environment("MAG_LIT") == "1" else 0.0   # (env MAG_LIT=1: no shadow, to look her over)
	var l: Array = LOOKS[slot]
	var m := ShaderMaterial.new()
	m.shader = _mats["_shader"]
	for kv in [["albedo", Color(l[0])], ["rough", l[1]], ["metal", l[2]], ["shadowed", l[3]],
			["shade_lo", (LIVE_LO if live else SHADE_LO) + lit_up], ["shade_hi", (LIVE_HI if live else SHADE_HI) + lit_up],
			["shade_left", SHADE_LEFT]]:
		m.set_shader_parameter(kv[0], kv[1])
	if l.size() > 4:
		for k: String in l[4]:
			m.set_shader_parameter(k, l[4][k])
	_mats[slot] = m
	return m

# ---- her

func _body() -> void:
	_shape("blazer")
	var rows := []
	var mids := []
	for i in TORSO.size() - 1:
		var a: Array = TORSO[i]
		var b: Array = TORSO[i + 1]
		var steps := 4 if a[0] >= 0.72 and a[0] < 0.99 else 1
		for k in range(0 if i == 0 else 1, steps + 1):
			var section := []
			for j in a.size():
				section.append(lerpf(a[j], b[j], float(k) / steps))
			var row := _sring(section[0], section[1], section[2], section[3], section[4], section[5], 56)
			for j in row.size():
				var p: Vector3 = row[j]
				if p.z < section[4]:
					p.z += _drape(p.x, p.y)
				row[j] = p
			rows.append(row)
			mids.append(Vector3(0.0, section[0], section[4]))
	_skin("blazer", rows, mids)
	_tube("skin", [Vector3(0.0, 1.18, -0.037), Vector3(0.0, 1.226, -0.045), Vector3(0.0, 1.263, -0.055),
		Vector3(0.0, 1.293, -0.061), Vector3(0.0, 1.326, -0.068)], [0.071, 0.054, 0.046, 0.047, 0.054], 24, false, false)
	# The lapels roll out from a single fastening. A sliver of lighter silk
	# along each turned edge, and the step where the collar meets it.
	_patch("blouse", func(y: float) -> float: return -_opening(y), _opening, 0.844, 1.21, 0.003)
	for side: float in [-1.0, 1.0]:
		_lapel(side, [[0.843, 0.005], [0.90, 0.03], [1.015, 0.053], [1.10, 0.065], [1.123, 0.069], [1.13, 0.037]])
		_lapel(side, [[1.127, 0.033], [1.151, 0.057], [1.178, 0.039], [1.199, 0.016], [1.213, 0.003]])
		var dart := []
		for i in 18:
			var y := 0.71 + i * 0.014
			dart.append(_front(side * (0.089 + 0.10 * (y - 0.83)), y, 0.002))
		_tube("blazer", dart, _radii(dart, 0.00185), 8)
	# The overlapping fronts pull across to the button and fall apart below it.
	_tube("lapel", [_front(-0.034, 0.72), _front(-0.026, 0.768), _front(-0.014, 0.82), _front(-0.005, 0.85)],
		[0.003, 0.003, 0.0025, 0.0015], 8)
	var stud := _front(0.0, 0.836, 0.006)
	_blob("gold", Transform3D(Basis(), stud), Vector3(0.012, 0.012, 0.005), 8, 16)
	_blob("lapel", Transform3D(Basis(), stud + Vector3.FORWARD * 0.003), Vector3(0.008, 0.008, 0.003), 6, 14)

func _radii(path: Array, r: float) -> Array:
	var radii := []
	radii.resize(path.size())
	radii.fill(r)
	return radii

func _opening(y: float) -> float:
	return clampf((y - 0.845) * 0.192, 0.0, 0.065)

# Bias folds from the fastening to either side of her waist.
func _drape(x: float, y: float) -> float:
	var edge := smoothstep(0.0, 0.085, absf(x)) * (1.0 - smoothstep(0.11, 0.14, absf(x)))
	var d := y - 0.836 - 0.07 * x
	return 0.009 * edge * exp(-absf(d) * 16.0) * sin(90.0 * d - 47.0 * absf(x))

func _front(x: float, y: float, lift := 0.002) -> Vector3:
	return Vector3(x, y, _front_z(x, y) + _drape(x, y) - lift)

func _lapel(side: float, cut: Array) -> void:
	_shape("lapel")
	var last := []
	var edge := []
	for i in cut.size() - 1:
		var steps := ceili((cut[i + 1][0] - cut[i][0]) / 0.012)
		for j in range(0 if i == 0 else 1, steps + 1):
			var t := float(j) / steps
			var y := lerpf(cut[i][0], cut[i + 1][0], t)
			var width := lerpf(cut[i][1], cut[i + 1][1], t)
			var row := []
			for u: float in [0.0, 0.14, 0.38, 0.72, 0.97, 1.0, 1.0]:
				var lift := 0.006 + (0.008 * sin(PI * u) + 0.006 * u) * smoothstep(0.0, 0.03, width)
				var p := _front(side * (_opening(y) + width * u), y, lift if row.size() < 6 else -0.001)
				var k := row.size()
				if k == 5:
					edge.append(p)
				if k > 0 and not last.is_empty():
					var n := Vector3.FORWARD if k < 6 else Vector3.RIGHT * side
					_tri("lapel", last[k - 1], last[k], p, n)
					_tri("lapel", last[k - 1], p, row[k - 1], n)
				row.append(p)
			last = row
	_tube("welt", edge, _radii(edge, 0.00155), 6)

# From the crown of the shoulder down to the cuff. Longer on the outside
# of the bent elbow, gathered at the crook and again above the wrist.
func _arm(s: float) -> void:
	var sh := _shoulder(s)
	var el := _elbow(s)
	var wr := _wrist(s)
	var upper := (el - sh).normalized()
	var fore := (wr - el).normalized()
	var outer := (upper - fore).normalized()
	var axis := upper.cross(fore).normalized()
	if live:
		_weigh = _w_arm.bind(s)
	_shape("blazer")
	var rows := []
	var mids := []
	var seam := []
	# Centres just before and after the elbow follow a rounded corner. A
	# little extra cloth on the outside keeps the elbow round as it opens.
	for cut: Array in [[-0.076, 0.002], [-0.071, 0.032], [-0.058, 0.053], [-0.037, 0.067],
			[-0.01, 0.071], [0.019, 0.069], [0.062, 0.063], [0.122, 0.058], [0.17, 0.055],
			[0.20, 0.052], [0.216, 0.056], [0.227, 0.054], [0.237, 0.058], [0.25, 0.055],
			[0.263, 0.052], [0.28, 0.058], [0.30, 0.054], [0.32, 0.056], [0.34, 0.056],
			[0.36, 0.059], [0.38, 0.056], [0.396, 0.06], [0.411, 0.055], [0.425, 0.058],
			[0.441, 0.055], [0.46, 0.052], [0.479, 0.05], [0.49, 0.052], [0.501, 0.05],
			[0.514, 0.047], [0.53, 0.046], [0.548, 0.045], [0.558, 0.044], [0.561, 0.042], [0.562, 0.034]]:
		var d: float = cut[0]
		var bend := clampf((d - 0.23) / 0.18, 0.0, 1.0)
		var dir := upper.lerp(fore, bend).normalized()
		var mid := el + upper * (minf(d, 0.41) - 0.32 - 0.09 * bend * bend) + fore * (0.09 * bend * bend + maxf(d - 0.41, 0.0))
		var across := dir.cross(axis)
		var row := []
		for j in 28:
			var a := TAU * float(j) / 28.0
			var out := across * cos(a) + axis * sin(a)
			var inside := (1.0 - out.dot(outer)) * 0.5
			var fold := smoothstep(0.12, 0.235, d) * (1.0 - smoothstep(0.445, 0.522, d))
			var r := float(cut[1]) + fold * (0.0045 * sin(138.0 * d + 2.4 * sin(a) * s) * inside + 0.0015 * sin(5.0 * a + d * 39.0))
			row.append(mid + out * r)
		if d > 0.43 and d < 0.56:
			seam.append(row[5 if s > 0.0 else 23])
		rows.append(row)
		mids.append(mid)
	_skin("blazer", rows, mids)
	_tube("lapel", seam, _radii(seam, 0.0014), 6)
	var cuff: Vector3 = mids[-1]
	var top := (Vector3.UP - fore * fore.y).normalized()
	var outside := fore.cross(top) * s
	var band := (outside + top * 0.45).normalized()
	for i in 3:
		var p := cuff - fore * (0.012 + 0.017 * i) + band * (0.044 + 0.002 * i)
		_tube("gold", [p, p + band * 0.0025], [0.006, 0.0055], 10, false, true)
	_tube("cuff", [cuff - fore * 0.012, cuff + fore * 0.012, cuff + fore * 0.015, cuff + fore * 0.016, cuff + fore * 0.0165],
		[0.036, 0.035, 0.033, 0.026, 0.022], 24, false, false)
	_tube("skin", [cuff, wr - fore * 0.016, wr - fore * 0.006, wr, wr + _hand_fwd(s) * 0.018],
		[0.026, 0.024, 0.0225, 0.021, 0.017], 20, false, false)
	if s < 0.0:
		var w := wr - fore * 0.016
		_tube("gold", [w - fore * 0.006, w + fore * 0.006], [0.026, 0.026], 24, false, false)
		_tube("gold", [w + top * 0.022, w + top * 0.029], [0.014, 0.014], 20, false, false)
		_blob("blouse", Transform3D(Basis(outside, top, fore), w + top * 0.029), Vector3(0.011, 0.002, 0.011), 8, 18)
	if live:
		_weigh = _w_one.bind(B_RHAND if s > 0.0 else B_LHAND)
	_hand(s)

# The heel and the knuckles are the ends of the same palm. The fingers
# start inside it. Her left hand bears the weight, the right hand drapes
# over it, the little finger dropping furthest over the edge.
func _hand(s: float) -> void:
	var frame := Transform3D(_hand_frame(s), _wrist(s))
	_shape("skin")
	var rows := []
	var mids := []
	for section: Array in [[-0.018, 0.021, 0.018], [0.0, 0.024, 0.019], [0.016, 0.028, 0.019],
			[0.032, 0.035, 0.018], [0.05, 0.037, 0.0165], [0.068, 0.0365, 0.014], [0.078, 0.034, 0.012], [0.084, 0.029, 0.0085], [0.086, 0.021, 0.003]]:
		var row := []
		var z: float = section[0]
		for j in 24:
			var a := TAU * j / 24.0
			var x := sin(a)
			var y := cos(a)
			var tip := smoothstep(0.05, 0.085, z)
			var arch := 0.002 - 0.004 * x * x
			row.append(frame * Vector3(x * float(section[1]), arch + y * float(section[2]),
				z - tip * (0.006 * x * x + 0.004 * x * s)))
		rows.append(row)
		mids.append(frame * Vector3(0.0, 0.0, z))
	_skin("skin", rows, mids)
	_blob("skin", frame * Transform3D(Basis(), Vector3(-0.022 * s, -0.006, 0.033)), Vector3(0.016, 0.014, 0.028), 10, 14)
	for k in 5:
		_digit(s, frame, k)

# Each row is a finger's three bends in degrees, measured down from the
# back of the hand. The index and thumb take the ball between their pads,
# the others fold loosely into the palm, out of the way of the frame.
const DRAPED := [[3, 18, 34], [6, 26, 43], [9, 33, 52], [12, 42, 59]]
const CLOSED := [[9, 50, 97], [28, 99, 149], [35, 108, 155], [42, 113, 162]]
const DIGIT_LENGTHS := [[0.035, 0.021, 0.017], [0.038, 0.024, 0.017], [0.035, 0.022, 0.016], [0.029, 0.017, 0.014]]
var _knuckles: Array[Vector3] = []
var _closing: Array[Quaternion] = []
var _opening_hand: Array[Quaternion] = []

func _finger_dir(k: int, angle: float) -> Vector3:
	var a := deg_to_rad(angle)
	return Vector3((k - 1.3) * 0.035, -sin(a), cos(a)).normalized()

func _digit(s: float, frame: Transform3D, k: int) -> void:
	var thumb := k == 4
	var base := Vector3(-0.024 * s, -0.005, 0.026) if thumb else Vector3((k - 1.5) * 0.0166 * s, 0.001, [0.079, 0.081, 0.078, 0.07][k])
	var pts := [frame * base]
	var radii := []
	var r: float = [0.0088, 0.009, 0.0084, 0.0073, 0.0115][k]
	var rigged := live and s > 0.0
	var bone := PARENT.size() + _knuckles.size()
	var tip: Vector3 = pts[0]
	var dir := Vector3.ZERO
	var joints := []
	for j in 3:
		var rest: Vector3
		var closed: Vector3
		var loose: Vector3
		var length: float
		if thumb:
			rest = [Vector3(-0.019 * s, -0.003, 0.028), Vector3(-0.001 * s, 0.001, 0.025), Vector3(0.007 * s, 0.003, 0.02)][j]
			closed = [Vector3(-0.02, -0.026, 0.014), Vector3(-0.007, -0.018, 0.015), Vector3(0.004, -0.006, 0.02)][j]
			loose = [Vector3(-0.029, -0.019, 0.004), Vector3(-0.014, -0.02, 0.007), Vector3(0.003, -0.015, 0.016)][j]
			length = rest.length()
		else:
			rest = _finger_dir(k, DRAPED[k][j] if s > 0.0 else [-3, 1, 3][j])
			rest.x *= s
			closed = _finger_dir(k, CLOSED[k][j])
			loose = _finger_dir(k, [3, 24, 40][j] + 6 * k)
			length = DIGIT_LENGTHS[k][j]
		dir = (frame.basis * rest).normalized()
		if rigged:
			_knuckles.append(tip)
			_closing.append(Quaternion(dir, (frame.basis * closed).normalized()))
			_opening_hand.append(Quaternion(dir, (frame.basis * loose).normalized()))
			joints.append(tip)
		if j == 0:
			pts[0] = tip - dir * 0.009
			radii.append(r * 1.08)
		pts.append(tip)
		radii.append(r * [1.06, 0.99, 0.87][j])
		pts.append(tip + dir * length * 0.53)
		radii.append(r * [0.96, 0.87, 0.82][j])
		tip += dir * length
	pts.append(tip)
	radii.append(r * 0.76)
	if rigged:
		joints.append(tip)
		_weigh = _w_digit.bind(bone, joints)
	_tube("skin", pts, radii, 12, true, true)
	if rigged:
		_weigh = _w_one.bind(bone + 2)
	var x := dir.cross(-s * frame.basis.x if thumb else frame.basis.y).normalized()
	var y := x.cross(dir)
	_blob("nail", Transform3D(Basis(x, y, dir), tip - dir * 0.002 + y * r * 0.73), Vector3(r * 0.54, 0.0014, r * 0.79), 6, 10)

func _w_digit(p: Vector3, bone: int, joints: Array) -> Array:
	var before := B_RHAND
	for j in 3:
		var axis: Vector3 = joints[j + 1] - joints[j]
		var u := (p - Vector3(joints[j])).dot(axis.normalized())
		if u < 0.008:
			var w := smoothstep(-0.008, 0.008, u)
			return _ww([before, 1.0 - w, bone + j, w])
		before = bone + j
	return _w_one(p, before)

func _fingers(open: float, grip: float) -> void:
	var previous := Quaternion.IDENTITY
	for i in _knuckles.size():
		if i % 3 == 0:
			previous = Quaternion.IDENTITY
		var q := Quaternion.IDENTITY.slerp(_opening_hand[i], open).slerp(_closing[i], grip)
		_sk.set_bone_pose_rotation(PARENT.size() + i, previous.inverse() * q)
		previous = q

func _head() -> void:
	if live:
		_weigh = _w_one.bind(B_HEAD)
	var xf := Transform3D(Basis.from_euler(HEAD_TURN), HEAD_AT)
	# High cheeks taper into a narrow jaw, the chin just proud of the throat.
	var egg := func(d: Vector3, p: Vector3) -> Vector3:
		p.x *= lerpf(0.7, 1.0, smoothstep(-0.95, -0.09, d.y))
		p.z -= 0.035 * (1.0 - smoothstep(-1.0, -0.53, d.y))
		if d.z > 0.0:
			p.z *= lerpf(0.78, 1.0, smoothstep(-0.9, 0.1, d.y))
		return p
	_blob("skin", xf, Vector3(RX, RY, RZ), 32, 42, egg)
	_nose(xf)
	_ear(xf, 1.0)
	_ear(xf, -1.0)
	# the hair: a shell over the skull from a high hairline, back over the ears to the nape
	var bn := BUN_DIR.normalized()
	var hr := Vector3(RX + 0.007, RY + 0.012, RZ + 0.008)
	var e1 := Vector3(0.0, 0.8, -0.6)          # (square to bn, up and forward: its opposite, the seam, runs down to the nape)
	var e2 := bn.cross(e1)
	var keep := func(d: Vector3) -> float:
		var h := Vector2(d.x, d.z)
		var t := 0.5 if h.length() < 0.001 else (h.normalized().y + 1.0) * 0.5   # 0 the front, 1 the back
		var cut := 0.49 + 0.055 * sin(6.0 * d.x + 0.7) - 0.53 * smoothstep(0.09, 0.51, t) - 0.6 * smoothstep(0.49, 0.96, t)
		return d.y - cut
	var drawn := func(d: Vector3) -> Vector2:
		var q := d - bn * d.dot(bn)
		return Vector2(atan2(q.dot(e2), q.dot(e1)) / TAU + 0.5, acos(clampf(d.dot(bn), -1.0, 1.0)) / PI)
	_blob("hair", xf * Transform3D(Basis(), Vector3(0.0, 0.004, 0.0)), hr, 40, 56, egg, keep, drawn)
	# the bun, coiled, and two pins through it
	var bc := Vector3(0.0, 0.109, 0.072)
	var coil := func(d: Vector3) -> Vector2: return Vector2(fposmod(atan2(d.y, d.x) / TAU + d.z * 0.8, 1.0), 0.0)
	var knot := func(d: Vector3, p: Vector3) -> Vector3:
		return p * (1.0 + 0.05 * cos(d.z * 11.0 - 3.0 * atan2(d.y, d.x)) * (1.0 - d.z * d.z))
	_blob("hair", xf * Transform3D(Basis(Vector3.RIGHT, e1, bn), bc), Vector3(0.053, 0.047, 0.042), 24, 36, knot, Callable(), coil)
	for p: Array in [[Vector3(-0.068, 0.03, -0.004), Vector3(0.056, -0.022, 0.012)], [Vector3(0.066, 0.036, -0.006), Vector3(-0.05, -0.016, 0.014)]]:
		var a: Vector3 = xf * (bc + p[0])
		var b: Vector3 = xf * (bc + p[1])
		_tube("gold", [a, b], [0.0028, 0.0024], 6, true, true)
		_blob("gold", Transform3D(Basis(), a), Vector3(0.006, 0.006, 0.006), 6, 8)

# Her face's front at height y (on its middle line, in the head's own space).
func _face_z(y: float) -> float:
	return -RZ * sqrt(maxf(0.0, 1.0 - (y / RY) * (y / RY)))

# Small, narrow and straight, from where the brows would be to a sharp tip: a
# ridge and two flat sides down to the wings.
func _nose(xf: Transform3D) -> void:
	_shape("skin", true)
	var yb := 0.01
	var yt := -0.038
	var b := Vector3(0.0, yb, _face_z(yb) - 0.002)
	var t := Vector3(0.0, yt, _face_z(yt) - 0.019)
	var c := Vector3(0.0, yt - 0.007, _face_z(yt - 0.007) - 0.003)
	var mid := Vector3(0.0, (yb + yt) * 0.5, _face_z((yb + yt) * 0.5) + 0.004)
	for s in [1.0, -1.0]:
		var bl := Vector3(0.005 * s, yb - 0.003, _face_z(yb) + 0.003)
		var al := Vector3(0.0105 * s, yt + 0.003, _face_z(yt) - 0.005)
		var ac := Vector3(0.009 * s, yt - 0.003, _face_z(yt - 0.003) + 0.003)
		for tri: Array in [[b, t, al], [b, al, bl], [t, c, al], [c, ac, al]]:
			var g: Vector3 = (tri[0] + tri[1] + tri[2]) / 3.0
			_tri("skin", xf * tri[0], xf * tri[1], xf * tri[2], xf.basis * (g - mid))

# Small and close to the head, a crisp edge and a point at the top-back.
func _ear(xf: Transform3D, s: float) -> void:
	_shape("skin", true)
	var root := Vector3(s * RX * 0.937, -0.008, 0.009)
	var back := Vector3(s * 0.34, 0.0, 0.94).normalized()
	var up := Vector3(0.0, cos(0.25), sin(0.25))
	var n := back.cross(up).normalized()
	if n.x * s < 0.0:
		n = -n
	var outline := [Vector2(0.0, -0.022), Vector2(0.01, -0.021), Vector2(0.016, -0.01), Vector2(0.019, 0.004),
		Vector2(0.018, 0.016), Vector2(0.014, 0.03), Vector2(0.007, 0.02), Vector2(0.002, 0.012), Vector2(-0.002, 0.0)]
	var cen := Vector2(0.009, 0.002)
	for side in [1.0, -1.0]:
		var off: Vector3 = n * 0.0025 * side
		var cp: Vector3 = root + back * cen.x + up * cen.y + off
		for i in outline.size():
			var p0: Vector2 = outline[i]
			var p1: Vector2 = outline[(i + 1) % outline.size()]
			_tri("skin", xf * cp, xf * (root + back * p0.x + up * p0.y + off), xf * (root + back * p1.x + up * p1.y + off), xf.basis * (n * side))
	for i in outline.size():
		var p0: Vector2 = outline[i]
		var p1: Vector2 = outline[(i + 1) % outline.size()]
		var a := root + back * p0.x + up * p0.y
		var b := root + back * p1.x + up * p1.y
		var edge := (b - a).cross(n).normalized()
		var o := back * (((p0 + p1) * 0.5).x - cen.x) + up * (((p0 + p1) * 0.5).y - cen.y)
		if edge.dot(o) < 0.0:
			edge = -edge
		_tri("skin", xf * (a + n * 0.0025), xf * (b + n * 0.0025), xf * (b - n * 0.0025), xf.basis * edge)
		_tri("skin", xf * (a + n * 0.0025), xf * (b - n * 0.0025), xf * (a - n * 0.0025), xf.basis * edge)

# A leather chair behind her, its back to her shoulders (only it shows): higher,
# her head was lost black on its black.
func _chair() -> void:
	_rbox("chair", Transform3D(Basis(Vector3.RIGHT, 0.08), Vector3(0.0, 0.86, 0.2)), Vector3(0.27, 0.33, 0.05), 5.0)
	_rbox("chair", Transform3D(Basis(Vector3.RIGHT, 0.08), Vector3(0.0, 0.86, 0.165)), Vector3(0.22, 0.29, 0.02), 4.0)

# ---- her desk

func _desk() -> void:
	_rbox("wood", Transform3D(Basis(), Vector3(0.0, 0.7375, -0.69)), Vector3(0.85, 0.0225, 0.43), 12.0)
	_rbox("wood", Transform3D(Basis(), Vector3(0.0, 0.45, -1.08)), Vector3(0.8, 0.27, 0.016), 10.0)
	if live:
		_desk_live()
	else:
		_desk_papers()
	# the lamp: a brass foot and stem, a green glass shade lit from under it
	var l := LAMP_AT
	_tube("brass", [l + Vector3(0.0, 0.0, 0.0), l + Vector3(0.0, 0.016, 0.0)], [0.075, 0.07], 20, true, true)
	_tube("brass", [l + Vector3(0.0, 0.01, -0.045), l + Vector3(0.0, 0.28, -0.045), l + Vector3(0.0, 0.295, -0.02)], [0.009, 0.008, 0.007], 8, false, true)
	_shade(l + Vector3(0.0, 0.27, 0.0), 0.13, 0.065)

# The portrait's: the blotter before her, papers at her right, a folder over
# them, and a pen by her hand.
func _desk_papers() -> void:
	_rbox("pad", Transform3D(Basis(), Vector3(0.0, 0.7625, -0.56)), Vector3(0.36, 0.0025, 0.2), 14.0)
	_rbox("paper", Transform3D(Basis(Vector3.UP, 0.2), Vector3(0.43, 0.7612, -0.62)), Vector3(0.105, 0.0008, 0.148), 20.0)
	_rbox("paper", Transform3D(Basis(Vector3.UP, 0.34), Vector3(0.46, 0.7628, -0.64)), Vector3(0.105, 0.0008, 0.148), 20.0)
	_rbox("folder", Transform3D(Basis(Vector3.UP, 0.1), Vector3(0.5, 0.7665, -0.7)), Vector3(0.115, 0.004, 0.155), 12.0)
	_rbox("paper", Transform3D(Basis(Vector3.UP, 0.1), Vector3(0.49, 0.7708, -0.62)), Vector3(0.06, 0.0004, 0.016), 12.0)
	var pa := Vector3(0.2, 0.7665, -0.5)
	var pb := Vector3(0.33, 0.7665, -0.56)
	_tube("lacquer", [pa, pb], [0.0055, 0.0055], 10, true, true)
	_tube("gold", [pa.lerp(pb, 0.62), pa.lerp(pb, 0.66)], [0.0058, 0.0058], 10, false, false)

# The office's: the blotter moved to her left for the cradle, a sheet on it
# she has been reading with the pen across it, and the rest of the papers in a
# stack at the front of the desk on her right, the folder on them.
func _desk_live() -> void:
	# the front, seen across the room: three raised panels and a plinth (plain, it was a black slab)
	for px in [-0.53, 0.0, 0.53]:
		_rbox("wood", Transform3D(Basis(), Vector3(px, 0.455, -1.1)), Vector3(0.22, 0.2, 0.008), 10.0)
		_rbox("wood", Transform3D(Basis(), Vector3(px, 0.455, -1.106)), Vector3(0.18, 0.16, 0.006), 10.0)
	_rbox("wood", Transform3D(Basis(), Vector3(0.0, 0.2, -1.09)), Vector3(0.81, 0.025, 0.018), 10.0)
	_rbox("wood", Transform3D(Basis(), Vector3(0.0, 0.705, -1.1)), Vector3(0.82, 0.015, 0.012), 10.0)
	_rbox("pad", Transform3D(Basis(), Vector3(-0.12, 0.7625, -0.56)), Vector3(0.36, 0.0025, 0.2), 14.0)
	_rbox("paper", Transform3D(Basis(Vector3.UP, -0.09), Vector3(-0.14, 0.7656, -0.64)), Vector3(0.105, 0.0006, 0.148), 20.0)
	var pa := Vector3(-0.04, 0.7675, -0.73)
	var pb := Vector3(0.09, 0.7675, -0.77)
	_tube("lacquer", [pa, pb], [0.0055, 0.0055], 10, true, true)
	_tube("gold", [pa.lerp(pb, 0.62), pa.lerp(pb, 0.66)], [0.0058, 0.0058], 10, false, false)
	var y := 0.7608
	for k in 9:
		var r := 0.18 + sin(float(k) * 2.3) * 0.07
		var o := Vector3(sin(float(k) * 1.7) * 0.008, 0.0, cos(float(k) * 2.9) * 0.008)
		_rbox("paper", Transform3D(Basis(Vector3.UP, r), Vector3(0.66, y, -0.84) + o), Vector3(0.105, 0.0007, 0.148), 20.0)
		y += 0.0017
	_rbox("folder", Transform3D(Basis(Vector3.UP, 0.06), Vector3(0.64, y + 0.003, -0.87)), Vector3(0.115, 0.004, 0.155), 12.0)
	_rbox("paper", Transform3D(Basis(Vector3.UP, 0.06), Vector3(0.63, y + 0.0072, -0.79)), Vector3(0.06, 0.0004, 0.016), 12.0)
	_rbox("paper", Transform3D(Basis(Vector3.UP, -0.32), Vector3(0.5, 0.7608, -0.94)), Vector3(0.105, 0.0007, 0.148), 20.0)

# The lamp's shade: half a cylinder along x, open underneath, glowing inside.
func _shade(c: Vector3, half: float, r: float) -> void:
	var arc := func(x: float, rr: float) -> Array:
		var row := []
		for a in 15:
			var th := PI * float(a) / 14.0
			row.append(c + Vector3(x, sin(th) * rr * 0.9, -cos(th) * rr))
		return row
	for inner in [false, true]:
		var slot := "glow" if inner else "glass"
		_shape(slot)
		var rr := r * (0.94 if inner else 1.0)
		var r0: Array = arc.call(-half, rr)
		var r1: Array = arc.call(half, rr)
		for a in 14:
			var q := [r0[a], r0[a + 1], r1[a + 1], r1[a]]
			var axis := Vector3(((q[0] + q[1] + q[2] + q[3]) * 0.25).x, c.y, c.z)
			var out: Vector3 = (q[0] + q[1] + q[2] + q[3]) * 0.25 - axis
			if inner:
				out = -out
			_tri(slot, q[0], q[1], q[2], out)
			_tri(slot, q[0], q[2], q[3], out)
	_shape("glass", true)
	for e in [-1.0, 1.0]:
		var row: Array = arc.call(half * e, r)
		for a in 14:
			_tri("glass", c + Vector3(half * e, 0.0, 0.0), row[a], row[a + 1], Vector3(e, 0.0, 0.0))
			_tri("glass", c + Vector3(half * e, 0.0, 0.0), row[a], row[a + 1], Vector3(-e, 0.0, 0.0))

# ---- the office's (live)

# A desk phone, its front to her: a body with its deck falling toward her, the
# handset in its cradle down the left, twelve keys and a small display on the
# right, the line's lamp lit, and the coiled cord from the handset round into
# its side.
func _phone() -> void:
	var xf := Transform3D(Basis(Vector3.UP, PHONE_YAW), PHONE_AT)
	_rbox("plastic", xf * Transform3D(Basis(), Vector3(0.0, 0.022, 0.0)), Vector3(0.1, 0.022, 0.11), 7.0)
	var deck := xf * Transform3D(Basis(Vector3.RIGHT, 0.14), Vector3(0.0, 0.046, -0.01))
	_rbox("plastic", deck, Vector3(0.096, 0.014, 0.098), 7.0)
	_rbox("plastic", xf * Transform3D(Basis(), Vector3(-0.052, 0.062, -0.005)), Vector3(0.04, 0.012, 0.1), 6.0)
	var hy := 0.088
	_tube("plastic", [xf * Vector3(-0.052, hy - 0.006, -0.075), xf * Vector3(-0.052, hy + 0.004, -0.03),
		xf * Vector3(-0.052, hy + 0.004, 0.03), xf * Vector3(-0.052, hy - 0.006, 0.075)], [0.013, 0.012, 0.012, 0.013], 12, false, false)
	for e in [-1.0, 1.0]:
		_rbox("plastic", xf * Transform3D(Basis(Vector3.RIGHT, -0.12 * e), Vector3(-0.052, hy - 0.012, 0.088 * e)), Vector3(0.024, 0.014, 0.028), 5.0)
	for r in 4:
		for c in 3:
			_rbox("keys", deck * Transform3D(Basis(), Vector3(0.022 + float(c) * 0.023, 0.0165, -0.022 + float(r) * 0.021)), Vector3(0.0085, 0.003, 0.0072), 6.0)
	_rbox("display", deck * Transform3D(Basis(), Vector3(0.045, 0.0145, -0.062)), Vector3(0.034, 0.0015, 0.014), 8.0)
	_blob("led", deck * Transform3D(Basis(), Vector3(0.084, 0.015, -0.084)), Vector3(0.0035, 0.0025, 0.0035), 6, 8)
	# the cord: off the handset's near end, down onto the desk, round, and into its side
	var path := [xf * Vector3(-0.052, 0.072, 0.1), xf * Vector3(-0.056, 0.04, 0.135), xf * Vector3(-0.07, 0.008, 0.16),
		xf * Vector3(-0.12, 0.008, 0.165), xf * Vector3(-0.155, 0.008, 0.11), xf * Vector3(-0.14, 0.01, 0.05), xf * Vector3(-0.102, 0.02, 0.03)]
	_coil("plastic", path, 0.0055, 0.0016, 0.0042)

# A coiled cord along a path: a wire of radius `wire` wound `r` round it, a
# turn every `pitch`.
func _coil(slot: String, path: Array, r: float, wire: float, pitch: float) -> void:
	var run := [0.0]
	for i in path.size() - 1:
		run.append(float(run[i]) + (path[i + 1] as Vector3).distance_to(path[i]))
	var total: float = run[run.size() - 1]
	var pts := []
	var nrm := Vector3.ZERO
	var s := 0.0
	var i := 0
	while s <= total:
		while i < path.size() - 2 and s > float(run[i + 1]):
			i += 1
		var a: Vector3 = path[i]
		var b: Vector3 = path[i + 1]
		var tg := (b - a).normalized()
		var c := a.lerp(b, clampf((s - float(run[i])) / maxf(0.0001, float(run[i + 1]) - float(run[i])), 0.0, 1.0))
		if nrm == Vector3.ZERO:
			nrm = tg.cross(Vector3.RIGHT if absf(tg.x) < 0.9 else Vector3.UP).normalized()
		nrm = (nrm - tg * nrm.dot(tg)).normalized()
		var ph := TAU * s / pitch
		pts.append(c + (nrm * cos(ph) + tg.cross(nrm) * sin(ph)) * r)
		s += pitch / 7.0
	var rads := []
	rads.resize(pts.size())
	rads.fill(wire)
	_tube(slot, pts, rads, 5, true, true)

# A Newton's cradle on the desk at her right: a lacquered foot, a chrome frame
# (a post at each corner, a rail down each side, a bar across each end), and
# its five balls, each hung on a V of line from both rails (`_balls`, swung
# about the rails' line by `_cradle_tick`).
func _cradle() -> void:
	var o := CRADLE_AT
	var hx := CR_GAP * 2.0 + 0.154   # room inside the post for her curled fingers
	_rbox("lacquer", Transform3D(Basis(), o + Vector3(0.0, 0.008, 0.0)), Vector3(hx + 0.022, 0.008, 0.07), 8.0)
	for ex in [-1.0, 1.0]:
		for ez in [-1.0, 1.0]:
			_tube("chrome", [o + Vector3(hx * ex, 0.016, 0.05 * ez), o + Vector3(hx * ex, CR_H, 0.05 * ez)], [0.0032, 0.0032], 8, false, false)
			_blob("chrome", Transform3D(Basis(), o + Vector3(hx * ex, CR_H, 0.05 * ez)), Vector3(0.0048, 0.0048, 0.0048), 6, 10)
			_blob("chrome", Transform3D(Basis(), o + Vector3(hx * ex, 0.019, 0.05 * ez)), Vector3(0.006, 0.003, 0.006), 6, 10)
		_tube("chrome", [o + Vector3(-hx, CR_H, 0.05 * ex), o + Vector3(hx, CR_H, 0.05 * ex)], [0.0032, 0.0032], 8, false, false)
		_tube("chrome", [o + Vector3(hx * ex, CR_H, -0.05), o + Vector3(hx * ex, CR_H, 0.05)], [0.0032, 0.0032], 8, false, false)
	# one ball and its lines, in the space of the rails' line over it, shared by all five
	_st = _ball
	_blob("chrome", Transform3D(Basis(), Vector3(0.0, -CR_L, 0.0)), Vector3(CR_R, CR_R, CR_R), 14, 22)
	_blob("chrome", Transform3D(Basis(), Vector3(0.0, -CR_L + CR_R + 0.0015, 0.0)), Vector3(0.0032, 0.0036, 0.0032), 6, 8)
	for e in [-1.0, 1.0]:
		_tube("string", [Vector3(0.0, 0.0, 0.05 * e), Vector3(0.0, -CR_L + CR_R + 0.004, 0.0)], [0.0006, 0.0006], 4, false, false)
	_st = _still
	var mesh := _commit(_ball)
	for k in 5:
		var p := Node3D.new()
		p.position = o + Vector3(float(k - 2) * CR_GAP, CR_H, 0.0)
		add_child(p)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		p.add_child(mi)
		_balls.append(p)

# ---- her rig (live)

func _shoulder(s: float) -> Vector3:
	return Vector3(0.174 * s, 1.117, -0.041)

func _elbow(s: float) -> Vector3:
	return Vector3(0.259 * s, 0.836 if s > 0.0 else 0.84, -0.205 if s > 0.0 else -0.187)

func _wrist(s: float) -> Vector3:
	return Vector3(-0.101, 0.797, -0.42) if s < 0.0 else Vector3(0.101, 0.829, -0.449)

# The way a hand points from its wrist, laid on the desk.
func _hand_fwd(s: float) -> Vector3:
	return (Vector3(-0.83, -0.106, -0.55) if s > 0.0 else Vector3(0.81, -0.121, -0.58)).normalized()

# A hand's frame as it lies: across, up (its back), toward the fingertips (as _hand builds it).
func _hand_frame(s: float) -> Basis:
	var f := _hand_fwd(s)
	var u := (Vector3.UP - f * f.y).normalized()
	return Basis(f.cross(u), u, f)

func _joint(b: int) -> Vector3:
	match b:
		B_SPINE: return SPINE_AT
		B_CHEST: return CHEST_AT
		B_HEAD: return NECK_AT
		B_RUP: return _shoulder(1.0)
		B_RFORE: return _elbow(1.0)
		B_RHAND: return _wrist(1.0)
		B_LUP: return _shoulder(-1.0)
		B_LFORE: return _elbow(-1.0)
		B_LHAND: return _wrist(-1.0)
	return Vector3.ZERO

# A bone's place at rest, from its parent's.
func _rest(b: int) -> Vector3:
	return _joint(b) - (_joint(PARENT[b]) if PARENT[b] >= 0 else Vector3.ZERO)

func _rig() -> Skeleton3D:
	var sk := Skeleton3D.new()
	for b in PARENT.size():
		sk.add_bone("b%d" % b)
	for b in PARENT.size():
		sk.set_bone_parent(b, PARENT[b])
		sk.set_bone_rest(b, Transform3D(Basis(), _rest(b)))
	for i in _knuckles.size():
		var b := sk.add_bone("finger_%d_%d" % [i / 3, i % 3])
		var root := i % 3 == 0
		sk.set_bone_parent(b, B_RHAND if root else b - 1)
		var parent := _wrist(1.0) if root else _knuckles[i - 1]
		sk.set_bone_rest(b, Transform3D(Basis(), _knuckles[i] - parent))
	sk.reset_bone_poses()
	add_child(sk)
	return sk

# The weights, given each vertex as it is laid: her body by height (the hips
# held, the middle bending, the chest, the neck going with her head), her arms
# by how far down the arm, her right fingers by the bend at each joint.
var _one := {}
func _w_one(_p: Vector3, b: int) -> Array:
	if not _one.has(b):
		_one[b] = [PackedInt32Array([b, 0, 0, 0]), PackedFloat32Array([1.0, 0.0, 0.0, 0.0])]
	return _one[b]

func _w_torso(p: Vector3) -> Array:
	var r := 1.0 - smoothstep(0.5, 0.66, p.y)
	var h := smoothstep(1.215, 1.318, p.y)
	var c := smoothstep(0.82, 1.0, p.y) - h
	return _ww([B_ROOT, r, B_SPINE, 1.0 - r - c - h, B_CHEST, c, B_HEAD, h])

func _w_arm(p: Vector3, s: float) -> Array:
	var up := B_RUP if s > 0.0 else B_LUP
	var sh := _shoulder(s)
	var el := _elbow(s)
	var wr := _wrist(s)
	# The bisector through the elbow gives a smooth bend even at the inner
	# crease. Weigh the cuff entirely to the forearm, never to the knuckles.
	var upper := (el - sh).normalized()
	var fore := (wr - el).normalized()
	var a := smoothstep(-0.054, 0.078, (p - sh).dot(upper))
	var b := smoothstep(-0.079, 0.079, (p - el).dot((upper + fore).normalized()))
	var c := smoothstep(-0.014, 0.014, (p - wr).dot(fore))
	return _ww([B_CHEST, 1.0 - a, up, a - b, up + 1, b - c, up + 2, c])

# Up to four bones and their weights out of [bone, weight, ...], summing to one.
func _ww(bw: Array) -> Array:
	var bs := PackedInt32Array([0, 0, 0, 0])
	var ws := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var k := 0
	var tot := 0.0
	for i in range(0, bw.size(), 2):
		var w := float(bw[i + 1])
		if w > 0.0005 and k < 4:
			bs[k] = int(bw[i])
			ws[k] = w
			tot += w
			k += 1
	if k == 0:
		ws[0] = 1.0
	else:
		for i in k:
			ws[i] /= tot
	return [bs, ws]


# How her right hand turns from lying on the desk to pinch the cradle's end ball.
func _pinch() -> Quaternion:
	var f := PINCH_FWD.normalized()
	var u := (Vector3.UP - f * f.y).normalized()
	return (Basis(f.cross(u), u, f) * _hand_frame(1.0).inverse()).get_rotation_quaternion()

# The end ball on her right with its line drawn out th, and where her wrist
# has to be to hold it between her fingers.
func _ball_at(th: float) -> Vector3:
	return CRADLE_AT + Vector3(CR_GAP * 2.0 + sin(th) * CR_L, CR_H - cos(th) * CR_L, 0.0)

func _grip_wrist(th: float) -> Vector3:
	return _ball_at(th) - Basis(_pinch_q) * (_hand_frame(1.0) * GRIP)

# A glance first, then a shift in the chair. The hand describes a single
# arc on the way out, with room under the near rail for her knuckles. On
# the way home she draws back towards herself before crossing the desk.
func _key_at(t: float) -> Array:
	var rest := _wrist(1.0)
	var out := smoothstep(0.42, 1.60, t)
	var back := smoothstep(2.93, 4.87, t)
	var turn := smoothstep(0.51, 1.45, t) * (1.0 - smoothstep(3.29, 4.65, t))
	var lift := smoothstep(1.81, 2.66, t)
	var held := lift * LIFT if t <= RELEASE else -1.0
	var w := _grip_wrist(lift * LIFT)
	if t < 1.60:
		w = rest.bezier_interpolate(rest + Vector3(0.054, 0.125, 0.148),
			w + Vector3(-0.016, 0.062, 0.173), w, out)
	elif t > RELEASE:
		w = w.bezier_interpolate(w + Vector3(-0.005, 0.029, 0.26),
			rest + Vector3(0.092, 0.143, 0.12), rest, back)
	var look := smoothstep(0.0, 0.63, t) * (1.0 - smoothstep(10.3, 11.65, t))
	var lean := smoothstep(0.23, 1.59, t) * (1.0 - smoothstep(3.20, 5.26, t))
	var draw := lift * (1.0 - smoothstep(2.98, 3.92, t))
	var sit := smoothstep(4.55, 5.77, t) * (1.0 - smoothstep(9.18, 11.42, t))
	var hips := Vector3(-0.116, -0.115, -0.076) * lean + Vector3(-0.006, -0.026, -0.027) * draw
	hips += Vector3(0.04, -0.032, -0.009) * sit
	var head := Vector3(-0.265, -0.32, 0.021) * look - hips * 0.66
	head += Vector3(0.018, -0.063, -0.029) * draw
	# A small lift of the chin as she watches it settle.
	head.x += 0.052 * smoothstep(4.61, 6.0, t) * (1.0 - smoothstep(9.42, 10.56, t))
	return [w, turn, held, hips, head]

# The title is up (main.gd `_build_menu`): from now she shifts, and in a while plays.
func wake() -> void:
	_next = _t + _rng.randf_range(2.5, 5.0)
	var first := OS.get_environment("MAG_PLAY")      # (env MAG_PLAY=s: her first play s after, for the probes)
	_play_at = _t + (float(first) if first != "" else _rng.randf_range(10.0, 16.0))

func _process(delta: float) -> void:
	_t += delta
	var hips := Vector3.ZERO
	var head := Vector3.ZERO
	var rw := _wrist(1.0)
	var pinch := 0.0
	var held := -1.0
	var open := 0.0
	var grip := 0.0
	if _act.is_empty():
		if _t >= _play_at and _cr.is_empty():
			_act = {"play": true, "t0": _t}
		elif _t >= _next:
			var pick: Array = SHIFTS[_rng.randi() % SHIFTS.size()]
			var hold: Vector2 = pick[3]
			_act = {"shift": pick, "t0": _t, "hold": _rng.randf_range(hold.x, hold.y), "k": _rng.randf_range(0.7, 1.15),
				"m": -1.0 if pick[5] and _rng.randf() < 0.5 else 1.0}
	if not _act.is_empty():
		var at := _t - float(_act["t0"])
		if _act.has("play"):
			var k := _key_at(at)
			rw = k[0]
			pinch = k[1]
			held = k[2]
			hips = k[3]
			head = k[4]
			open = smoothstep(0.48, 1.10, at) * (1.0 - smoothstep(4.05, 4.92, at))
			grip = smoothstep(1.33, 1.79, at) * (1.0 - smoothstep(RELEASE - 0.14, RELEASE + 0.115, at))
			if at >= RELEASE and not _act.has("let"):
				_act["let"] = true
				_cr = {"side": 1.0, "amp": LIFT, "t": 0.0, "first": true, "all": -1.0}
			if at >= 12.0:
				_act = {}
				_next = _t + _rng.randf_range(SHIFT_GAP.x, SHIFT_GAP.y)
				_play_at = _t + _rng.randf_range(PLAY_EVERY.x, PLAY_EVERY.y)
		else:
			var sh: Array = _act["shift"]
			var t_in: float = sh[2]
			var t_out: float = sh[4]
			var hold: float = _act["hold"]
			var end := t_in + hold
			var e := smoothstep(0.21, t_in, at) * (1.0 - smoothstep(end, end + t_out, at))
			var glance := smoothstep(0.0, t_in * 0.69, at) * (1.0 - smoothstep(end - 0.12, end + t_out * 0.74, at))
			var m := Vector3(1.0, _act["m"], _act["m"]) * float(_act["k"])
			hips = (sh[0] as Vector3) * m * e
			head = (sh[1] as Vector3) * m * glance
			# She rocks a little onto the heel of her hand as she shifts her weight.
			open = 0.22 * smoothstep(0.08, t_in, at) * (1.0 - smoothstep(t_in, end + 0.12, at))
			rw += Vector3(0.008, 0.003, -0.004) * open
			if at >= t_in + hold + t_out:
				_act = {}
				_next = _t + _rng.randf_range(SHIFT_GAP.x, SHIFT_GAP.y)
	# A short intake of breath and a slower release. The shoulders follow
	# her ribs, the head compensates, just a little later.
	var phase := _t * TAU / 4.72 + 0.24 * sin(_t * 0.86) + 0.21 * sin(_t * 0.39)
	var breath := sin(phase) + 0.14 * sin(phase * 2.0)
	head += Vector3(-0.009 * sin(phase - 0.44), 0.012 * sin(_t * 0.79), 0.008 * sin(_t * 1.01))
	_pose(hips, breath, head, rw, pinch)
	_fingers(open, grip)
	_cradle_tick(delta, held)

# Her bones from her hips' and head's turn and a breath (-1..1), her right
# wrist where it is to be and her hand turned `pinch` of the way to the ball.
func _pose(hips: Vector3, breath: float, head: Vector3, rw: Vector3, pinch: float) -> void:
	var twist := Vector3(0.32, 0.52, 0.29) * hips
	var qs := Quaternion.from_euler(hips - twist)
	var qc := Quaternion.from_euler(twist + Vector3(breath * 0.011, 0.002 * breath, 0.0025 * breath))
	var cp := _rest(B_CHEST) + Vector3(0.0, breath * 0.003, -breath * 0.003)
	_sk.set_bone_pose_rotation(B_SPINE, qs)
	_sk.set_bone_pose_rotation(B_CHEST, qc)
	_sk.set_bone_pose_position(B_CHEST, cp)
	_sk.set_bone_pose_rotation(B_HEAD, Quaternion.from_euler(head))
	var gc := Transform3D(Basis(qs), SPINE_AT) * Transform3D(Basis(qc), cp)
	# Her arm goes forward from the shoulder blade. The shoulder rises
	# on the way out, then settles as the fingers close.
	var lead := smoothstep(0.105, 0.44, rw.x)
	var lift := maxf(0.0, rw.y - _wrist(1.0).y - 0.062 * lead)
	var shift := Vector3(0.014 * lead, 0.32 * lift + breath * 0.002, -0.041 * lead)
	var hand := Quaternion(Vector3.FORWARD, -1.9 * lift * (1.0 - pinch)) * Quaternion.IDENTITY.slerp(_pinch_q, pinch)
	_reach(1.0, rw, hand, gc, shift)
	_reach(-1.0, _wrist(-1.0), Quaternion.IDENTITY, gc, Vector3(0.0, breath * 0.002, 0.011 * lead))

# One arm solved to put its wrist at `w` (her space), its hand turned `hand`
# from how it lies at rest, with her chest where `gc` has it. The elbow bends
# the way it does at rest, turned with her chest.
func _reach(s: float, w: Vector3, hand: Quaternion, gc: Transform3D, shift: Vector3) -> void:
	var up := B_RUP if s > 0.0 else B_LUP
	var s0 := _shoulder(s)
	var e0 := _elbow(s)
	var w0 := _wrist(s)
	var l1 := s0.distance_to(e0)
	var l2 := e0.distance_to(w0)
	var offset := s0 - CHEST_AT + shift
	_sk.set_bone_pose_position(up, offset)
	var sp: Vector3 = gc * offset
	var d := w - sp
	var n := d.normalized()
	var dist := clampf(d.length(), absf(l1 - l2) + 0.01, (l1 + l2) * 0.999)
	var a := (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist)
	var h := sqrt(maxf(0.0, l1 * l1 - a * a))
	var n0 := (w0 - s0).normalized()
	var pole: Vector3 = gc.basis * ((e0 - s0) - n0 * (e0 - s0).dot(n0))
	var m := (pole - n * pole.dot(n)).normalized()
	var e := sp + n * a + m * h
	var wp := sp + n * dist
	var qc := gc.basis.get_rotation_quaternion()
	var qu := Quaternion((qc * (e0 - s0)).normalized(), (e - sp).normalized()) * qc
	var qf := Quaternion((qu * (w0 - e0)).normalized(), (wp - e).normalized()) * qu
	_sk.set_bone_pose_rotation(up, qc.inverse() * qu)
	_sk.set_bone_pose_rotation(up + 1, qu.inverse() * qf)
	_sk.set_bone_pose_rotation(up + 2, qf.inverse() * hand)

# The cradle: the end balls trading the swing back and forth, a knock each time
# and a little lost each time, till it is too little to trade and the five
# swing on together and come to rest. `held`: the end ball in her fingers.
func _cradle_tick(dt: float, held: float) -> void:
	var ang := [0.0, 0.0, 0.0, 0.0, 0.0]
	if held >= 0.0:
		ang[4] = held
	elif not _cr.is_empty():
		_cr["t"] = float(_cr["t"]) + dt
		var t: float = _cr["t"]
		if float(_cr["all"]) >= 0.0:
			var a: float = float(_cr["all"]) * exp(-t / 2.2)
			for i in 5:
				ang[i] = a * sin(CR_W * t)
			if a < 0.002:
				_cr = {}
		else:
			var ph := CR_W * t
			var side: float = _cr["side"]
			var amp: float = _cr["amp"]
			var first: bool = _cr["first"]
			var th := amp * (cos(minf(ph, PI * 0.5)) if first else sin(minf(ph, PI)))
			ang[4 if side > 0.0 else 0] = th * side
			if ph >= (PI * 0.5 if first else PI):
				_click.volume_db = -8.0 + linear_to_db(maxf(amp / LIFT, 0.03)) * 0.8
				_click.pitch_scale = _rng.randf_range(0.96, 1.05)
				_click.play()
				_cr["first"] = false
				_cr["side"] = -side
				_cr["amp"] = amp * CR_LOSS
				_cr["t"] = 0.0
				if amp * CR_LOSS < CR_LOW:
					_cr["all"] = amp * CR_LOSS * 0.55
	for i in 5:
		_balls[i].rotation.z = ang[i]

# ---- the builders

func _s(slot: String) -> SurfaceTool:
	if not _st.has(slot):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st[slot] = st
	return _st[slot]

# A new shape: smoothed within itself, or flat.
func _shape(slot: String, flat := false) -> void:
	_grp += 1
	_s(slot).set_smooth_group(0xFFFFFFFF if flat else _grp)

# A triangle facing `out` (Godot's front faces are clockwise: wound so).
func _tri(slot: String, a: Vector3, b: Vector3, c: Vector3, out: Vector3, ua := Vector2.ZERO, ub := Vector2.ZERO, uc := Vector2.ZERO) -> void:
	var st := _s(slot)
	if (b - a).cross(c - a).dot(out) > 0.0:
		var t := b
		b = c
		c = t
		var tu := ub
		ub = uc
		uc = tu
	_vtx(st, a, ua)
	_vtx(st, b, ub)
	_vtx(st, c, uc)

func _vtx(st: SurfaceTool, p: Vector3, uv: Vector2) -> void:
	st.set_uv(uv)
	st.set_uv2(Vector2(p.x + 0.47 * p.z, p.y + 0.78 * p.z))
	if _weigh.is_valid():
		var w: Array = _weigh.call(p)
		st.set_bones(w[0])
		st.set_weights(w[1])
	st.add_vertex(p)

# Rings joined into a skin, each facing away from its row's middle.
func _skin(slot: String, rows: Array, mids: Array) -> void:
	for i in rows.size() - 1:
		var r0: Array = rows[i]
		var r1: Array = rows[i + 1]
		var n := r0.size()
		var mid: Vector3 = (mids[i] + mids[i + 1]) * 0.5
		for j in n:
			var j2 := (j + 1) % n
			var q := [r0[j], r0[j2], r1[j2], r1[j]]
			var out: Vector3 = (q[0] + q[1] + q[2] + q[3]) * 0.25 - mid
			_tri(slot, q[0], q[1], q[2], out)
			_tri(slot, q[0], q[2], q[3], out)

# A section of her body: a squared ellipse, deeper before than behind.
func _sring(y: float, w: float, df: float, db: float, zc: float, p: float, seg: int) -> Array:
	var row := []
	for j in seg:
		var a := TAU * float(j) / float(seg)
		var sx := sin(a)
		var sz := -cos(a)
		row.append(Vector3(w * signf(sx) * pow(absf(sx), 2.0 / p), y, zc + (df if sz < 0.0 else db) * signf(sz) * pow(absf(sz), 2.0 / p)))
	return row

# Where the front of her body is at (x, y).
func _front_z(x: float, y: float) -> float:
	var i := 0
	while i < TORSO.size() - 2 and float(TORSO[i + 1][0]) < y:
		i += 1
	var a: Array = TORSO[i]
	var b: Array = TORSO[i + 1]
	var t := clampf((y - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0)
	var w := lerpf(a[1], b[1], t)
	var df := lerpf(a[2], b[2], t)
	var zc := lerpf(a[4], b[4], t)
	var p := lerpf(a[5], b[5], t)
	return zc - df * pow(maxf(0.0, 1.0 - pow(minf(absf(x) / w, 1.0), p)), 1.0 / p)

# A piece laid over her front between x0(y) and x1(y), `lift` proud of it.
func _patch(slot: String, x0: Callable, x1: Callable, y0: float, y1: float, lift: float) -> void:
	_shape(slot)
	var rows := []
	for i in 13:
		var y := lerpf(y0, y1, float(i) / 12.0)
		var row := []
		for j in 5:
			var x := lerpf(x0.call(y), x1.call(y), float(j) / 4.0)
			row.append(_front(x, y, lift))
		rows.append(row)
	for i in 12:
		for j in 4:
			var q := [rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]]
			_tri(slot, q[0], q[1], q[2], Vector3(0.0, 0.0, -1.0))
			_tri(slot, q[0], q[2], q[3], Vector3(0.0, 0.0, -1.0))

# An ellipsoid (`shape` reworks each point from its direction; `keep` gives each
# direction a margin, kept where it is 0 or more, and the edge is drawn where it
# crosses 0, each point outside it next to one inside pulled in onto the line;
# `uvf` gives each direction its UV).
func _blob(slot: String, xf: Transform3D, r: Vector3, rings := 14, segs := 22, shape := Callable(), keep := Callable(), uvf := Callable()) -> void:
	_shape(slot)
	var pts := []
	var dirs := []
	for i in rings + 1:
		var th := PI * float(i) / float(rings)
		var row := []
		var drow := []
		for j in segs:
			var ph := TAU * float(j) / float(segs)
			var d := Vector3(sin(th) * sin(ph), -cos(th), -sin(th) * cos(ph))
			var p := d * r
			if shape.is_valid():
				p = shape.call(d, p)
			row.append(xf * p)
			drow.append(d)
		pts.append(row)
		dirs.append(drow)
	var vs := []
	var moved := {}
	if keep.is_valid():
		for i in rings + 1:
			var vrow := []
			for j in segs:
				vrow.append(float(keep.call(dirs[i][j])))
			vs.append(vrow)
		var at := pts.duplicate(true)
		var dat := dirs.duplicate(true)
		for i in rings + 1:
			for j in segs:
				var v: float = vs[i][j]
				if v >= 0.0:
					continue
				var sp := Vector3.ZERO
				var sd := Vector3.ZERO
				var n := 0
				for nb in [[i - 1, j], [i + 1, j], [i, (j + 1) % segs], [i, (j + segs - 1) % segs]]:
					if nb[0] < 0 or nb[0] > rings or float(vs[nb[0]][nb[1]]) < 0.0:
						continue
					var t: float = v / (v - float(vs[nb[0]][nb[1]]))
					sp += (pts[i][j] as Vector3).lerp(pts[nb[0]][nb[1]], t)
					sd += (dirs[i][j] as Vector3).lerp(dirs[nb[0]][nb[1]], t)
					n += 1
				if n > 0:
					at[i][j] = sp / float(n)
					dat[i][j] = (sd / float(n)).normalized()
					moved[Vector2i(i, j)] = true
		pts = at
		dirs = dat
	for i in rings:
		for j in segs:
			var j2 := (j + 1) % segs
			var ds := [dirs[i][j], dirs[i][j2], dirs[i + 1][j2], dirs[i + 1][j]]
			var q := [pts[i][j], pts[i][j2], pts[i + 1][j2], pts[i + 1][j]]
			if keep.is_valid():
				var ids := [Vector2i(i, j), Vector2i(i, j2), Vector2i(i + 1, j2), Vector2i(i + 1, j)]
				var inside := 0
				for k in 4:
					if float(vs[ids[k].x][ids[k].y]) >= 0.0:
						inside += 1
				if inside == 0:
					continue
				# a corner out past the line with only the opposite one inside: folded onto its neighbours
				for k in 4:
					if float(vs[ids[k].x][ids[k].y]) < 0.0 and not moved.has(ids[k]):
						q[k] = (q[(k + 1) % 4] + q[(k + 3) % 4]) * 0.5
						ds[k] = ((ds[(k + 1) % 4] + ds[(k + 3) % 4]) * 0.5).normalized()
			var u := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
			if uvf.is_valid():
				for k in 4:
					u[k] = uvf.call(ds[k])
			var out: Vector3 = (q[0] + q[1] + q[2] + q[3]) * 0.25 - xf.origin
			_tri(slot, q[0], q[1], q[2], out, u[0], u[1], u[2])
			_tri(slot, q[0], q[2], q[3], out, u[0], u[2], u[3])

# A box with rounded edges (p: the higher, the squarer).
func _rbox(slot: String, xf: Transform3D, half: Vector3, p: float) -> void:
	var e := 2.0 / p
	_blob(slot, xf, half, 12, 16, func(d: Vector3, _q: Vector3) -> Vector3:
		return Vector3(signf(d.x) * pow(absf(d.x), e), signf(d.y) * pow(absf(d.y), e), signf(d.z) * pow(absf(d.z), e)) * half)

# A tube through points, its radius at each, its ends rounded shut or left open.
func _tube(slot: String, pts: Array, rads: Array, seg := 14, cap0 := true, cap1 := true) -> void:
	_shape(slot)
	var n := pts.size()
	var cs := []
	var rs := []
	var ts := []
	for i in n:
		cs.append(pts[i])
		rs.append(float(rads[i]))
		ts.append((pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized())
	if cap0:
		var t0: Vector3 = ts[0]
		for k in [[0.5, 0.87], [0.85, 0.5], [1.0, 0.0]]:
			cs.push_front(pts[0] - t0 * float(rads[0]) * k[0])
			rs.push_front(float(rads[0]) * k[1])
			ts.push_front(t0)
	if cap1:
		var t1: Vector3 = ts[ts.size() - 1]
		for k in [[0.5, 0.87], [0.85, 0.5], [1.0, 0.0]]:
			cs.append(pts[n - 1] + t1 * float(rads[n - 1]) * k[0])
			rs.append(float(rads[n - 1]) * k[1])
			ts.append(t1)
	var tf: Vector3 = ts[0]
	var e1 := tf.cross(Vector3.UP if absf(tf.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT).normalized()
	var rows := []
	for i in cs.size():
		var t: Vector3 = ts[i]
		e1 = (e1 - t * e1.dot(t)).normalized()
		var e2 := t.cross(e1)
		var row := []
		for j in seg:
			var a := TAU * float(j) / float(seg)
			row.append(cs[i] + (e1 * cos(a) + e2 * sin(a)) * float(rs[i]))
		rows.append(row)
	_skin(slot, rows, cs)
