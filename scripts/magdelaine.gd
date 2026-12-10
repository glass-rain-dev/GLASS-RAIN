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
const Build = preload("res://scripts/build.gd")

const SKIN := Color(0.58, 0.4, 0.27)
const BLAZER := Color(0.21, 0.08, 0.42)
const LAPEL := Color(0.14, 0.05, 0.29)
const BLOUSE := Color(0.045, 0.04, 0.05)
const HAIR := Color(0.03, 0.026, 0.028)
const STREAK := Color(0.62, 0.62, 0.64)    # the grey in it
const WOOD := Color(0.16, 0.085, 0.045)
const PAD := Color(0.08, 0.15, 0.1)        # the blotter's green leather
const LEATHER := Color(0.045, 0.03, 0.028)
const PAPER := Color(0.78, 0.75, 0.68)
const GOLD := Color(0.78, 0.58, 0.28)
const GLASS := Color(0.04, 0.32, 0.15)     # the lamp's shade
const LAMP := Color(1.0, 0.85, 0.64)
const SHADE_LO := 0.8                      # where the dark begins (her middle, sat)...
const SHADE_HI := 1.06                     # ...and where it has all but taken her
const SHADE_LEFT := 0.035                  # what light is left in it
const HEAD_AT := Vector3(0.0, 1.47, -0.03)
const HEAD_TURN := Vector3(-0.08, 0.0, 0.0)   # down a touch, square to her body
const RX := 0.077                          # her head's half width, height and depth
const RY := 0.115
const RZ := 0.098
const BUN_DIR := Vector3(0.0, 0.6, 0.8)    # where her hair is drawn back to, from her head's centre
const LAMP_AT := Vector3(-0.72, 0.76, -0.34)

# her body sat: [height, half width, depth before, depth behind, how far forward, squareness]
const TORSO := [
	[0.48, 0.17, 0.11, 0.12, 0.02, 2.6], [0.6, 0.172, 0.112, 0.118, 0.0, 2.6], [0.72, 0.146, 0.1, 0.1, -0.005, 2.5],
	[0.84, 0.15, 0.108, 0.1, -0.01, 2.5], [0.96, 0.16, 0.124, 0.1, -0.012, 2.5], [1.06, 0.166, 0.118, 0.1, -0.01, 2.5],
	[1.15, 0.172, 0.1, 0.095, -0.005, 2.6], [1.21, 0.178, 0.085, 0.085, 0.0, 2.6], [1.255, 0.165, 0.07, 0.07, 0.0, 2.4],
	[1.285, 0.105, 0.058, 0.058, 0.0, 2.2], [1.305, 0.056, 0.048, 0.048, 0.0, 2.0], [1.335, 0.052, 0.046, 0.046, 0.0, 2.0],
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
	ALBEDO = col * lit;
	ROUGHNESS = mix(1.0, rough, k);
	METALLIC = metal * k;
	SPECULAR = 0.5 * mix(0.1, 1.0, k);
	EMISSION = glow * glow_e;
}
"""

var lamp: OmniLight3D
var _st := {}
var _grp := 0

func _ready() -> void:
	_body()
	_arm(1.0)
	_arm(-1.0)
	_head()
	_chair()
	_desk()
	var sh := Shader.new()
	sh.code = SHADOW_SHADER
	# slot: [albedo, roughness, metal, shadowed, extra]
	var looks := {
		"skin": [SKIN, 0.55, 0.0, 1.0], "blazer": [BLAZER, 0.78, 0.0, 1.0], "lapel": [LAPEL, 0.4, 0.0, 1.0],
		"blouse": [BLOUSE, 0.4, 0.0, 1.0], "hair": [HAIR, 0.45, 0.0, 1.0, {"streaks": 0.55, "streak_col": STREAK}],
		"gold": [GOLD, 0.3, 1.0, 1.0], "chair": [LEATHER, 0.5, 0.0, 1.0],
		"wood": [WOOD, 0.35, 0.0, 0.0], "pad": [PAD, 0.7, 0.0, 0.0], "paper": [PAPER, 0.9, 0.0, 0.0],
		"folder": [LEATHER, 0.6, 0.0, 0.0], "lacquer": [Color(0.02, 0.02, 0.022), 0.15, 0.0, 0.0],
		"brass": [Color(0.45, 0.33, 0.16), 0.45, 1.0, 0.0], "glass": [GLASS, 0.12, 0.0, 0.0, {"glow": GLASS, "glow_e": 0.12}],
		"glow": [Color(0.0, 0.0, 0.0), 1.0, 0.0, 0.0, {"glow": LAMP, "glow_e": 2.2}],
	}
	var mesh := ArrayMesh.new()
	var lit_up := 9.0 if OS.get_environment("MAG_LIT") == "1" else 0.0   # (env MAG_LIT=1: no shadow, to look her over)
	for slot: String in _st:
		var st: SurfaceTool = _st[slot]
		st.generate_normals()
		st.commit(mesh)
		var l: Array = looks[slot]
		var m := ShaderMaterial.new()
		m.shader = sh
		for kv in [["albedo", Color(l[0])], ["rough", l[1]], ["metal", l[2]], ["shadowed", l[3]],
				["shade_lo", SHADE_LO + lit_up], ["shade_hi", SHADE_HI + lit_up], ["shade_left", SHADE_LEFT]]:
			m.set_shader_parameter(kv[0], kv[1])
		if l.size() > 4:
			for k: String in l[4]:
				m.set_shader_parameter(k, l[4][k])
		mesh.surface_set_material(mesh.get_surface_count() - 1, m)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	add_child(mi)
	lamp = OmniLight3D.new()
	Build.props(lamp, {light_color = LAMP, light_energy = 1.3, omni_range = 1.9, omni_attenuation = 1.1,
		shadow_enabled = false, position = LAMP_AT + Vector3(0.0, 0.24, 0.0)})
	add_child(lamp)

# ---- her

func _body() -> void:
	_shape("blazer")
	var rows := []
	var mids := []
	for s: Array in TORSO:
		rows.append(_sring(s[0], s[1], s[2], s[3], s[4], s[5], 32))
		mids.append(Vector3(0.0, s[0], s[4]))
	_skin("blazer", rows, mids)
	# the blouse in the V of the lapels, the lapels either side, a button under it
	var hw := func(y: float) -> float: return 0.054 * clampf((y - 0.86) / 0.42, 0.0, 1.0)
	_patch("blouse", func(y: float) -> float: return -hw.call(y), func(y: float) -> float: return hw.call(y), 0.86, 1.285, 0.002)
	for s in [1.0, -1.0]:
		var lw := func(y: float) -> float:
			if y < 1.1:
				return lerpf(0.012, 0.046, (y - 0.86) / 0.24)
			return lerpf(0.046, 0.02, (y - 1.1) / 0.185)
		var x0 := func(y: float) -> float: return s * hw.call(y)
		var x1 := func(y: float) -> float: return s * (hw.call(y) + lw.call(y))
		_patch("lapel", x0 if s > 0.0 else x1, x1 if s > 0.0 else x0, 0.86, 1.285, 0.006)
	_blob("gold", Transform3D(Basis(), Vector3(0.0, 0.838, _front_z(0.0, 0.838) - 0.004)), Vector3(0.011, 0.011, 0.004), 6, 10)
	_tube("skin", [Vector3(0.0, 1.27, 0.005), Vector3(0.0, 1.36, 0.0), Vector3(0.0, 1.44, -0.012)], [0.05, 0.047, 0.045], 16, false, false)

# One arm (s: +1 her right, +X), the forearm laid on the desk, the hands folded.
func _arm(s: float) -> void:
	var sx := func(v: Vector3) -> Vector3: return Vector3(v.x * s, v.y, v.z)
	var wrist: Vector3 = sx.call(Vector3(0.1, 0.802 if s < 0.0 else 0.824, -0.44))
	var pts := [sx.call(Vector3(0.16, 1.19, 0.0)), sx.call(Vector3(0.2, 1.05, -0.07)), sx.call(Vector3(0.225, 0.9, -0.16)),
		sx.call(Vector3(0.17, 0.856, -0.3))]
	var cuff: Vector3 = wrist + (pts[3] - wrist).normalized() * 0.03
	var a: Vector3 = (cuff - pts[3]).normalized()
	pts.append(cuff)
	pts.append(cuff + a * 0.001)
	_tube("blazer", pts, [0.058, 0.055, 0.05, 0.046, 0.043, 0.034], 16, true, false)
	_tube("blouse", [cuff - a * 0.006, cuff + a * 0.011, cuff + a * 0.012], [0.036, 0.035, 0.026], 14, false, false)
	var fwd: Vector3 = (Vector3(-0.85 * s, -0.08 if s > 0.0 else -0.03, -0.42)).normalized()
	_tube("skin", [cuff, wrist, wrist + fwd * 0.02], [0.025, 0.023, 0.022], 12, false, false)
	# her left lies flat, her right over it, its fingers over the left's edge
	_hand(wrist, fwd, Vector3.UP, -1.0 if s > 0.0 else 1.0, 0.55 if s > 0.0 else 0.12)
	if s < 0.0:
		# a thin gold watch on the left wrist
		var w: Vector3 = wrist - a * 0.012
		_tube("gold", [w - a * 0.006, w + a * 0.006], [0.0275, 0.0275], 16, false, false)
		_tube("gold", [w + Vector3(0.0, 0.024, 0.0), w + Vector3(0.0, 0.03, 0.0)], [0.012, 0.012], 14, false, true)

# A hand from its wrist: `fwd` to the fingertips, `up` its back, `thumb` the
# side the thumb is on (across = fwd x up), `curl` how far the fingers bend.
func _hand(wrist: Vector3, fwd: Vector3, up: Vector3, thumb: float, curl: float) -> void:
	fwd = fwd.normalized()
	up = (up - fwd * up.dot(fwd)).normalized()
	var across := fwd.cross(up)
	var palm := wrist + fwd * 0.046
	_blob("skin", Transform3D(Basis(across, up, fwd), palm), Vector3(0.037, 0.014, 0.05), 10, 14)
	var lens := [0.072, 0.08, 0.075, 0.06]
	var offs := [0.024, 0.008, -0.008, -0.024]
	for k in 4:
		var o: float = offs[k] * thumb
		var base: Vector3 = palm + fwd * 0.044 + across * o - up * 0.002
		var dir := (fwd + across * o * 1.2).normalized()
		var l: float = lens[k]
		var p1: Vector3 = base + dir * l * 0.45 - up * l * 0.08 * curl
		var d2 := (dir * (1.0 - curl * 0.45) - up * curl * 0.9).normalized()
		_tube("skin", [base, p1, p1 + d2 * l * 0.55], [0.0092, 0.0084, 0.0066], 8, false, true)
	var tb := wrist + fwd * 0.018 + across * thumb * 0.03 - up * 0.004
	var td := (fwd * 0.75 + across * thumb * 0.45 - up * 0.2).normalized()
	_tube("skin", [tb, tb + td * 0.035, tb + td * 0.06 + fwd * 0.01], [0.012, 0.0105, 0.0085], 8, true, true)

func _head() -> void:
	var xf := Transform3D(Basis.from_euler(HEAD_TURN), HEAD_AT)
	# an egg, the jaw and the back of the skull drawn in under it
	var egg := func(d: Vector3, p: Vector3) -> Vector3:
		p.x *= lerpf(0.74, 1.0, smoothstep(-0.95, 0.15, d.y))
		if d.z > 0.0:
			p.z *= lerpf(0.78, 1.0, smoothstep(-0.9, 0.1, d.y))
		return p
	_blob("skin", xf, Vector3(RX, RY, RZ), 22, 30, egg)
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
		var cut := lerpf(0.6, 0.28, t / 0.5) if t < 0.5 else (lerpf(0.28, 0.02, (t - 0.5) / 0.18) if t < 0.68 else lerpf(0.02, -0.62, (t - 0.68) / 0.32))
		return d.y - cut
	var drawn := func(d: Vector3) -> Vector2:
		var q := d - bn * d.dot(bn)
		return Vector2(atan2(q.dot(e2), q.dot(e1)) / TAU + 0.5, acos(clampf(d.dot(bn), -1.0, 1.0)) / PI)
	_blob("hair", xf * Transform3D(Basis(), Vector3(0.0, 0.004, 0.0)), hr, 40, 56, egg, keep, drawn)
	# the bun, coiled, and two pins through it
	var bc := bn / Vector3(0.0, bn.y / hr.y, bn.z / hr.z).length() + Vector3(0.0, 0.004, 0.0) + bn * 0.022   # (on the hair, along bn)
	var coil := func(d: Vector3) -> Vector2: return Vector2(fposmod(atan2(d.y, d.x) / TAU + d.z * 0.8, 1.0), 0.0)
	_blob("hair", xf * Transform3D(Basis(Vector3.RIGHT, Vector3(0.0, 0.8, -0.6), bn), bc), Vector3(0.044, 0.044, 0.03), 12, 18, Callable(), Callable(), coil)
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
	var root := Vector3(s * RX * 0.96, -0.008, 0.012)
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
	_rbox("chair", Transform3D(Basis(Vector3.RIGHT, 0.08), Vector3(0.0, 0.94, 0.2)), Vector3(0.27, 0.38, 0.05), 5.0)
	_rbox("chair", Transform3D(Basis(Vector3.RIGHT, 0.08), Vector3(0.0, 0.94, 0.165)), Vector3(0.22, 0.31, 0.02), 4.0)

# ---- her desk

func _desk() -> void:
	_rbox("wood", Transform3D(Basis(), Vector3(0.0, 0.7375, -0.69)), Vector3(0.85, 0.0225, 0.43), 12.0)
	_rbox("wood", Transform3D(Basis(), Vector3(0.0, 0.45, -1.08)), Vector3(0.8, 0.27, 0.016), 10.0)
	_rbox("pad", Transform3D(Basis(), Vector3(0.0, 0.7625, -0.56)), Vector3(0.36, 0.0025, 0.2), 14.0)
	# papers at her right, a folder over them, and a pen by her hand
	_rbox("paper", Transform3D(Basis(Vector3.UP, 0.2), Vector3(0.43, 0.7612, -0.62)), Vector3(0.105, 0.0008, 0.148), 20.0)
	_rbox("paper", Transform3D(Basis(Vector3.UP, 0.34), Vector3(0.46, 0.7628, -0.64)), Vector3(0.105, 0.0008, 0.148), 20.0)
	_rbox("folder", Transform3D(Basis(Vector3.UP, 0.1), Vector3(0.5, 0.7665, -0.7)), Vector3(0.115, 0.004, 0.155), 12.0)
	_rbox("paper", Transform3D(Basis(Vector3.UP, 0.1), Vector3(0.49, 0.7708, -0.62)), Vector3(0.06, 0.0004, 0.016), 12.0)
	var pa := Vector3(0.2, 0.7665, -0.5)
	var pb := Vector3(0.33, 0.7665, -0.56)
	_tube("lacquer", [pa, pb], [0.0055, 0.0055], 10, true, true)
	_tube("gold", [pa.lerp(pb, 0.62), pa.lerp(pb, 0.66)], [0.0058, 0.0058], 10, false, false)
	# the lamp: a brass foot and stem, a green glass shade lit from under it
	var l := LAMP_AT
	_tube("brass", [l + Vector3(0.0, 0.0, 0.0), l + Vector3(0.0, 0.016, 0.0)], [0.075, 0.07], 20, true, true)
	_tube("brass", [l + Vector3(0.0, 0.01, -0.045), l + Vector3(0.0, 0.28, -0.045), l + Vector3(0.0, 0.295, -0.02)], [0.009, 0.008, 0.007], 8, false, true)
	_shade(l + Vector3(0.0, 0.27, 0.0), 0.13, 0.065)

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
	st.set_uv(ua)
	st.add_vertex(a)
	st.set_uv(ub)
	st.add_vertex(b)
	st.set_uv(uc)
	st.add_vertex(c)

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
			row.append(Vector3(x, y, _front_z(x, y) - lift))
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
