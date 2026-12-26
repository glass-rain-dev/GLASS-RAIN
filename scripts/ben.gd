extends Node3D
# BEN (2026-12-25, asked for: a joke, `bendrowned` in the console): who the Bad
# Man is while it is on (main.gd `_ben`, `be_ben`). The boy off a cartridge
# nobody remembers buying, twice the size he should be: a green hood with a tail
# to it and a green tunic, home made, over the pyjamas he went out in; one boot;
# pale as a sink; and all of it running with water. His face does not move. His
# eyes are wide open, one on you and one just past you, his brows are up as if
# you had asked him something, and he has a small polite smile, which gets wider.
# He is drawn as his own console drew him, whatever the map's light is doing
# (ben_skin.gdshader).
#
# The command is a wink at an old story about a haunted cartridge. He is not the
# boy in it: that one is a big company's, as the tune is that goes with him, and
# this game is public. This one has the name, which is anybody's (asked for; he
# was BOB for an evening), and the rest is ours, his look, his tune and every
# noise he makes, and is to stay so: a hood and never a long pointed cap, dark
# hair, no pointed ears, no sword, shield or strap, and nothing sung, said or
# quoted from anywhere.
#
# He is only a look. badman.gd owns the fight, the hitbox, the clock on his
# face and his men; it asks this for a body (`build`), and hands its sounds
# and music through SOUNDS and TRACK. He stands as tall as the Bad Man does,
# with his head where the Bad Man's is, so nothing about shooting him changes.
#
# How he moves: in steps, STEPS to the second, never between them. Stood
# waiting he is a statue in one of WAITS, another each place he goes, and
# another again if you look away for long enough. He comes at you swimming: a
# crawl for the charge you provoked, butterfly for the real one. Swatted, he
# brings up all he swallowed. At half his health his head goes right round, and
# comes back with the smile the other way up.

const Build = preload("res://scripts/build.gd")
const Fx = preload("res://scripts/fx.gd")

const CALLED := "BEN"
const TRACK := 30                # his tune (music.gd _compose_ben)...
const TRACK_HOT := 31            # ...and from half his health
const INK := Color(0.74, 1.0, 0.86)
# What each of the Bad Man's sounds is, coming from him (ben_sound.gd).
const SOUNDS := {
	"laugh": "ben_giggle", "despair": "ben_choke", "scream": "ben_scream", "shriek": "ben_yelp",
	"toll": "ben_toll", "gore": "ben_drain", "bm_fold": "ben_plop", "bm_rake": "ben_slap",
	"bm_hook": "ben_slop", "bm_crush": "ben_dunk", "bm_parry": "ben_burst", "bm_tag": "ben_tag",
}
# His grin, on the Bad Man's clock and by his rules (badman.gd GRIN: [column,
# row, threshold]): it opens over the little smile he has painted on him and goes
# on out, up round his cheeks, further than a face has room for; then the teeth.
const GRIN := [
	[0, -2, 0.06], [1, -2, 0.13], [2, -2, 0.2], [3, -1, 0.28], [4, -1, 0.36], [5, 0, 0.45], [6, 1, 0.55],
	[1, -1, 0.68], [3, 0, 0.8],
]
# ...and the dark of his mouth behind it: [column, row, the step it opens with]
const GAPE := [[0, -1, 0], [1, -1, 1], [2, -1, 2], [3, 0, 3], [4, 0, 4], [5, 1, 5]]
const PX := 0.034                # a pixel of it
const MOUTH := 0.118             # its middle row, up from his neck
const NECK := 2.55               # his neck, where his head turns
const GLOW := 0.42               # his eyes, against the white of the Bad Man's face
const STEPS := 12.0

# [each arm's swing forward and lift out, right then left; his head's tilt; and
# whether he has his back to you, all but his head]
const WAITS := [
	[Vector2(0.0, 0.16), Vector2(0.0, 0.16), 0.0, false],     # as he came out of the box
	[Vector2(0.0, 1.57), Vector2(0.0, 1.57), 0.0, false],     # not yet told how to stand
	[Vector2(0.0, 2.8), Vector2(0.0, 2.8), 0.0, false],       # help
	[Vector2(0.0, 2.6), Vector2(0.0, 0.16), -0.34, false],    # hello
	[Vector2(1.57, 0.0), Vector2(1.57, 0.0), 0.0, false],     # can he have it back
	[Vector2(0.0, 0.16), Vector2(0.0, 0.16), 0.0, true],
	[Vector2(0.0, 0.1), Vector2(0.0, 0.1), 0.62, false],      # listening
]

# His face, the shape of it: up from his neck, then out from the middle of it to
# the edge of his jaw, [across, forward]. It is flat either side of his nose,
# where the eyes are laid.
const FACE_ROWS := [
	[0.6, [0.0, 0.1], [0.05, 0.1], [0.16, 0.06], [0.2, -0.05]],
	[0.5, [0.0, 0.25], [0.05, 0.25], [0.19, 0.2], [0.26, 0.04]],
	[0.405, [0.0, 0.298], [0.05, 0.298], [0.205, 0.246], [0.285, 0.05]],
	[0.375, [0.0, 0.284], [0.05, 0.276], [0.205, 0.224], [0.285, 0.05]],
	[0.2, [0.0, 0.284], [0.05, 0.276], [0.205, 0.224], [0.28, 0.05]],
	[0.13, [0.0, 0.284], [0.05, 0.28], [0.2, 0.212], [0.262, 0.04]],
	[0.05, [0.0, 0.264], [0.05, 0.258], [0.155, 0.18], [0.205, 0.03]],
	[0.0, [0.0, 0.205], [0.05, 0.2], [0.1, 0.12], [0.14, 0.0]],
	[-0.03, [0.0, 0.0], [0.05, 0.0], [0.08, 0.0], [0.1, -0.05]],
]
const SEEN := Rect2(0.3, 0.5, 0.6, 0.52)       # how much of him FACE is painted to cover: from here across, and down

# His hood: up from his neck, then from the edge of the opening round to the
# back, [across, back]; and the ridge it all meets along, [up, back].
const HOOD_ROWS := [
	[-0.1, [0.13, -0.15], [0.21, -0.02], [0.16, 0.15], [0.0, 0.2]],
	[0.06, [0.225, -0.17], [0.31, 0.0], [0.24, 0.22], [0.0, 0.31]],
	[0.24, [0.3, -0.2], [0.365, 0.01], [0.275, 0.27], [0.0, 0.37]],
	[0.42, [0.285, -0.27], [0.35, 0.0], [0.27, 0.28], [0.0, 0.39]],
	[0.55, [0.17, -0.345], [0.26, -0.03], [0.21, 0.25], [0.0, 0.36]],
]
const HOOD_RIDGE := [[0.635, -0.365], [0.69, -0.06], [0.675, 0.17], [0.61, 0.33]]

# The sheet: 4 x 4 patches of 32 pixels (`_dab`).
enum {SKIN, FACE, GREEN, HEM, LINEN, LEATHER, DARK, HAIR, WEED, BONE, SHELL, PALM, JUNK}     # (and all past PALM is junk)

var him: Node                    # the Bad Man, if he is in one's place (null: a portrait, a probe)
var trunk: Node3D                # all of him but his head
var head: Node3D
var tail: Node3D                 # his hood's
var arms: Array[Node3D] = []     # right, left
var legs: Array[Node3D] = []
var grin: Array[Node3D] = []     # a pivot a step of GRIN
var gape: Array[Node3D] = []     # ...and of GAPE
var skin: ShaderMaterial
var eyes: ShaderMaterial
var _white: StandardMaterial3D
var _pool: MeshInstance3D
var _spew: CPUParticles3D
var _next := 0.0                 # till he may move again
var _wait: Array = WAITS[0]
var _look := 0.0                 # till he may change while you look away
var _at := Vector3.INF           # where he was stood
var _stroke := 0.0
var _level := -0.45              # the water in his eyes
var _slop := 0.0
var _glitch := 0.0
var _seen_hit := -1

static func ink_white() -> StandardMaterial3D:
	return Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, emission_enabled = true, emission = INK,
		emission_energy_multiplier = 2.6, albedo_color = INK, disable_fog = true,
	})

# His body, facing -z, feet at 0, in the Bad Man's own measure. `white` is what
# his face is lit with: badman.gd brightens and gutters it, and all that glows
# on him goes by it.
func build(white: StandardMaterial3D) -> void:
	_white = white
	skin = _skin_mat()
	eyes = _eye_mat()
	var made := _models()
	trunk = Node3D.new()
	add_child(trunk)
	_part(trunk, made["body"], skin)
	for i in 2:
		var s := 1.0 - 2.0 * float(i)
		var arm := Node3D.new()
		arm.position = Vector3(s * 0.25, 2.3, 0.0)
		trunk.add_child(arm)
		_part(arm, made["arm_r" if i == 0 else "arm_l"], skin)
		arms.append(arm)
		var leg := Node3D.new()
		leg.position = Vector3(s * 0.112, 1.3, 0.0)
		trunk.add_child(leg)
		_part(leg, made["leg_r" if i == 0 else "leg_l"], skin)
		legs.append(leg)
	head = Node3D.new()
	head.position = Vector3(0.0, NECK, 0.0)
	add_child(head)
	_part(head, made["head"], skin)
	_part(head, made["hood"], skin)
	_part(head, made["eyes"], eyes)
	tail = Node3D.new()
	tail.position = Vector3(0.37, 0.58, 0.3)
	head.add_child(tail)
	_part(tail, made["tail"], skin)
	_build_grin()
	_pool = MeshInstance3D.new()
	_pool.mesh = _pool_mesh()
	_pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pool.top_level = true
	add_child(_pool)
	_strike(_wait)
	# what runs off him, and what he brings up
	var drip := _water(18, 0.6, Color(0.2, 0.36, 0.34))
	Build.props(drip, {
		emission_shape = CPUParticles3D.EMISSION_SHAPE_RING, emission_ring_axis = Vector3.UP, emission_ring_radius = 0.34,
		emission_ring_inner_radius = 0.2, emission_ring_height = 0.1, direction = Vector3.DOWN, spread = 8.0,
		initial_velocity_min = 0.1, initial_velocity_max = 0.7, position = Vector3(0.0, 1.08, 0.0),
	})
	add_child(drip)
	drip.ready.connect(func() -> void: drip.emitting = true)     # (set before it is in the tree it costs a hitch)
	_spew = _water(70, 0.75, Color(0.34, 0.6, 0.54))
	Build.props(_spew, {
		emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX, emission_box_extents = Vector3(0.05, 0.02, 0.01), direction = Vector3(0.0, -0.1, -1.0),
		spread = 9.0, initial_velocity_min = 1.6, initial_velocity_max = 3.0, position = Vector3(0.0, MOUTH - 0.02, -0.3),
	})
	head.add_child(_spew)

static func _water(n: int, life: float, col: Color) -> CPUParticles3D:
	var bead := BoxMesh.new()
	bead.size = Vector3(0.02, 0.04, 0.02)
	bead.material = Build.mat({shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, albedo_color = col})
	var p := CPUParticles3D.new()
	Build.props(p, {
		mesh = bead, amount = n, lifetime = life, gravity = Vector3(0.0, -9.0, 0.0), emitting = false,
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
	})
	return p

func _build_grin() -> void:
	for g: Array in GRIN:
		grin.append(_cell(g[0], g[1], _white, 0.94, 0.004))
	var dark := Build.mat({shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, albedo_color = Color(0.02, 0.012, 0.02)})
	for g: Array in GAPE:
		gape.append(_cell(g[0], g[1], dark, 1.04, -0.004))

# A pixel of his mouth, and the one across from it, on a pivot at their height.
func _cell(col: int, row: int, mat: Material, wide: float, out: float) -> Node3D:
	var px := BoxMesh.new()
	px.size = Vector3(PX * wide, PX * wide, 0.02)
	px.material = mat
	var step := Node3D.new()
	step.position = Vector3(0.0, MOUTH + float(row) * PX, 0.0)
	step.visible = false
	head.add_child(step)
	for c: int in ([0] if col == 0 else [col, -col]):
		# laid on his face where it is, and where it will be turned over
		var x := float(c) * PX
		var z := maxf(_forward(x, step.position.y), _forward(x, MOUTH - PX - float(row) * PX))
		var p := MeshInstance3D.new()
		Build.props(p, {
			mesh = px, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, position = Vector3(x, 0.0, -z - out),
			rotation = Vector3(0.0, -0.4 * signf(x) if absf(x) > 0.05 else 0.0, 0.0),
		})
		step.add_child(p)
	return step

# His mouth open as far as the grin has got, whichever way up it is.
func open_mouth(over: bool) -> void:
	for k in GAPE.size():
		var row := float(GAPE[k][1])
		gape[k].visible = grin[GAPE[k][2]].visible
		gape[k].position.y = MOUTH + (-1.0 - row if over else row) * PX

# How far forward his face stands at a place on it.
static func _forward(x: float, y: float) -> float:
	for k in FACE_ROWS.size() - 1:
		if y <= float(FACE_ROWS[k][0]) and y >= float(FACE_ROWS[k + 1][0]):
			var t := inverse_lerp(float(FACE_ROWS[k][0]), float(FACE_ROWS[k + 1][0]), y)
			var out := [0.0, 0.0]
			for e in 2:
				var row: Array = FACE_ROWS[k + e]
				for i in range(1, 4):
					if absf(x) <= float(row[i + 1][0]) or i == 3:
						out[e] = lerpf(float(row[i][1]), float(row[i + 1][1]), clampf(inverse_lerp(float(row[i][0]), float(row[i + 1][0]), absf(x)), 0.0, 1.0))
						break
			return lerpf(out[0], out[1], t)
	return 0.2

static func _part(on: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	Build.props(m, {mesh = mesh, material_override = mat, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	on.add_child(m)
	return m

static func _skin_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/ben_skin.gdshader")
	m.set_shader_parameter("sheet", sheet())
	return m

static func _eye_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/ben_eye.gdshader")
	return m

# ---- how he moves ----

func _process(delta: float) -> void:
	if him == null:
		return
	var body := him as Node3D
	var foot := global_position
	_pool.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.18), Vector3(foot.x, body.global_position.y + 0.03, foot.z))
	eyes.set_shader_parameter("glow", _white.emission_energy_multiplier * GLOW)
	if him.get("_dead"):
		return
	var state: String = him.get("_state")
	var hit: int = him.get("_hit_frame")
	if hit != _seen_hit:
		_seen_hit = hit                     # (each round into him jolts the picture)
		_glitch = maxf(_glitch, 0.32)
	_glitch = move_toward(_glitch, 0.3 if state == "turning" else 0.0, delta * 3.0)
	skin.set_shader_parameter("glitch", _glitch)
	# his eyes fill as he is worn down; swatted, it all runs out of him
	var left := clampf(float(him.get("_hp")) / maxf(float(him.get("MAX_HP")), 1.0), 0.0, 1.0)
	var full := lerpf(0.85, -0.5, left)
	_level = move_toward(_level, -1.2 if state == "stunned" else full, delta * (1.1 if state == "stunned" else 0.8))
	eyes.set_shader_parameter("level", _level)
	eyes.set_shader_parameter("slop", _slop)
	eyes.set_shader_parameter("gone", 1.0 if him.get("_frown") else 0.0)
	open_mouth(bool(him.get("_frown")))
	if _spew.emitting != (state == "stunned"):
		_spew.emitting = state == "stunned"
	_next -= delta
	if _next > 0.0:
		return
	_next = (1.0 / 24.0) if state == "flurry" else (1.0 / STEPS)
	if state != "hiding" and state != "spawn":
		trunk.rotation.y = 0.0
	match state:
		"charging": _swim(bool(him.get("_enraged")) or int(him.get("_gauntlet")) > 0 or float(him.get("_charge_mult")) >= 1.0)
		"flurry": _flap(int(him.get("_hit_n")), float(him.get("HIT_GAP")) - float(him.get("_hit_t")))
		"turning": _come_apart(1.0 - float(him.get("_turn_t")) / float(him.get("PHASE2_PAUSE")))
		"stunned": _bring_up()
		_: _stand(body, state)

# A statue, wherever he is stood; another when he has moved, or while you are
# not looking.
func _stand(body: Node3D, state: String) -> void:
	_look -= 1.0 / STEPS
	var moved := _at.distance_to(body.global_position) > 2.0
	var change := moved
	if state == "hiding" and _look <= 0.0:
		_look = randf_range(1.2, 3.0)
		var cam := get_viewport().get_camera_3d()
		change = change or (cam != null and not cam.is_position_in_frustum(head.global_position))
	if change:
		if _at != Vector3.INF:
			var was := _wait
			while _wait == was:
				_wait = WAITS.pick_random()
		if moved:
			_glitch = maxf(_glitch, 0.6)
		_at = body.global_position
	_strike(_wait)

func _strike(w: Array) -> void:
	for i in 2:
		_arm(i, w[i].x, w[i].y)
		legs[i].rotation = Vector3.ZERO
	head.rotation = Vector3(0.0, 0.0, w[2])
	trunk.rotation.y = PI if w[3] else 0.0
	tail.rotation = Vector3(0.0, 0.0, -float(w[2]))
	_slop = float(w[2]) * 0.7

# `on` round from hanging, `out` away from his side (past his head, right up).
func _arm(i: int, on: float, out: float) -> void:
	arms[i].rotation = Vector3(on, 0.0, (1.0 - 2.0 * float(i)) * out)

# At you, through the air, as if there were water in it: a crawl, or with
# everything he has. His head does not go with it: it is on you all the way.
func _swim(all_of_it: bool) -> void:
	_stroke += 1.25 if all_of_it else 0.95
	for i in 2:
		_arm(i, PI - _stroke + (0.0 if all_of_it else PI * float(i)), 0.24)
		legs[i].rotation.x = 0.5 * sin(_stroke * 1.7 + (0.0 if all_of_it else PI * float(i)))
	head.rotation = Vector3(0.44, 0.0, 0.0)
	tail.rotation = Vector3(1.5 + 0.25 * sin(_stroke * 1.3), 0.0, 0.3 * sin(_stroke * 0.9))
	_slop = 0.55 * sin(_stroke * 0.8)

# A wet slap a strike, one arm and then the other, and both of them for the last.
func _flap(n: int, since: float) -> void:
	for i in 2:
		var on_you := n >= 3 or i == n % 2
		if since < 0.1:
			_arm(i, 1.62 if on_you else -0.5, -0.12 if on_you else 0.6)
		elif since < 0.18:
			_arm(i, 0.9 if on_you else 2.4, -0.34 if on_you else 0.3)
		else:
			_arm(i, 0.1 if on_you else 2.9, 0.4 if on_you else 0.3)
		legs[i].rotation.x = 0.0
	head.rotation = Vector3(0.2, 0.0, 0.26 if n % 2 == 0 else -0.26)
	tail.rotation = Vector3(0.7, 0.0, -0.9 if n % 2 == 0 else 0.9)
	_slop = 0.6 if n % 2 == 0 else -0.6

# Half his health gone. His arms come up straight out from his sides, and his
# head goes round: right round, once. He is looking the other way as the smile
# is turned over (badman.gd does that with 0.4 of the pause to go), and it comes
# back to you that way up, with his eyes gone black.
func _come_apart(u: float) -> void:
	for i in 2:
		_arm(i, randf_range(-0.04, 0.04), lerpf(0.16, 1.57, smoothstep(0.05, 0.5, u)))
		legs[i].rotation.x = 0.0
	head.rotation = Vector3(0.0, PI * (smoothstep(0.22, 0.6, u) + smoothstep(0.6, 0.94, u)), randf_range(-0.07, 0.07))
	tail.rotation = Vector3(0.0, 0.0, 0.9 * sin(PI * smoothstep(0.22, 0.94, u)))
	_slop = randf_range(-0.7, 0.7)

func _bring_up() -> void:
	for i in 2:
		_arm(i, 0.5 + randf_range(-0.05, 0.05), 0.1)
		legs[i].rotation.x = 0.0
	head.rotation = Vector3(-0.4 + randf_range(-0.06, 0.06), 0.0, 0.0)
	tail.rotation = Vector3(-0.6, 0.0, 0.0)
	_slop = randf_range(-0.25, 0.25)

# Gone from where he stood, with nothing thrown up as he goes: a ring in the
# wet and the wet itself, which dries.
func leave(at: Vector3) -> void:
	var scene := get_tree().current_scene
	if scene == null or not is_visible_in_tree():
		return
	Fx.ring(scene, at, Vector3.UP, 1.5, 1.1)
	var left := MeshInstance3D.new()
	left.mesh = _pool_mesh()
	left.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.add_child(left)
	left.global_transform = Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * 1.18), at + Vector3.UP * 0.03)
	var m := left.mesh.surface_get_material(0) as ShaderMaterial
	var tw := left.create_tween()
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("wet", k), 1.0, 0.0, 7.0)
	tw.tween_callback(left.queue_free)

# Down the plughole (badman.gd `_die` turns him as he goes), with both his arms
# up: his pool opens under him and closes over his hands.
func drain(secs: float) -> void:
	_strike(WAITS[2])
	_spew.emitting = false
	var m := _pool.mesh.surface_get_material(0) as ShaderMaterial
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("wet", k), 1.0, 1.22, secs * 0.4)
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("wet", k), 1.22, 0.0, secs * 0.6)

static func _pool_mesh() -> PlaneMesh:
	var p := PlaneMesh.new()
	p.size = Vector2.ONE * 1.5
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/ben_pool.gdshader")
	p.material = m
	return p

# ---- what his men wear ----

static var _worn: Array = []      # the skin and the eyes of it, made once

# His face for a man, hung on the head's bone by badman.gd `_make_mask`, which
# lays the grin over it; and his hood, `wide` over whatever helmet is under it.
static func mask(wide: float) -> Node3D:
	if _worn.is_empty():
		_worn = [_skin_mat(), _eye_mat()]
	var made := _models()
	var root := Node3D.new()
	_part(root, made["mask"], _worn[0])
	_part(root, made["mask_eyes"], _worn[1])
	var hood := _part(root, made["hood"], _worn[0])
	hood.scale = Vector3.ONE * wide
	hood.position = Vector3(0.0, -0.02, 0.0)
	var t := _part(root, made["tail"], _worn[0])
	t.scale = hood.scale
	t.position = hood.position + Vector3(0.37, 0.58, 0.3) * wide
	return root

# The black round a tooth of it.
static var _gum: BoxMesh

static func gum(black: Material) -> MeshInstance3D:
	if _gum == null:
		_gum = BoxMesh.new()
		_gum.size = Vector3(0.027, 0.027, 0.008)
	var m := MeshInstance3D.new()
	Build.props(m, {mesh = _gum, material_override = black, position = Vector3(0.0, 0.0, 0.0025), cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	return m

# ---- the models ----

static var _made := {}

static func _models() -> Dictionary:
	if not _made.is_empty():
		return _made
	_made["head"] = _head()
	_made["hood"] = _hood()
	_made["body"] = _body()
	for s: float in [1.0, -1.0]:
		_made["arm_r" if s > 0.0 else "arm_l"] = _arm_mesh(s)
		_made["leg_r" if s > 0.0 else "leg_l"] = _leg_mesh(s)
	var l := Low.new()
	l.pipe([Vector3(0.0, 0.03, 0.0), Vector3(0.03, -0.2, -0.02), Vector3(0.04, -0.5, -0.05), Vector3(0.03, -0.76, -0.06), Vector3(0.03, -0.82, -0.06), Vector3(0.03, -0.9, -0.06)],
		[0.085, 0.07, 0.052, 0.03, 0.05, 0.012], 6, GREEN)
	_made["tail"] = l.mesh()
	l = Low.new()
	for s: float in [1.0, -1.0]:
		var turn := Basis(Vector3.UP, -s * 0.324)
		l.xf = Transform3D(turn, Vector3(s * 0.1275, 0.2875, -0.25) + turn * Vector3(0.0, 0.0, -0.012))
		l.pane(Vector3.ZERO, 0.155, s < 0.0)
	_made["eyes"] = l.mesh()
	# a plate of his face, a man's size
	l = Low.new()
	l.box(Vector3(0.0, 0.075, -0.127), Vector3(0.21, 0.23, 0.02), FACE)
	l.xf = Transform3D(Basis.from_scale(Vector3(0.37, 0.46, 0.3)), Vector3(0.0, -0.045, -0.052))
	_hair(l)
	_made["mask"] = l.mesh()
	l = Low.new()
	for s: float in [1.0, -1.0]:
		l.pane(Vector3(s * 0.0446, 0.0965, -0.139), 0.058, s < 0.0)
	_made["mask_eyes"] = l.mesh()
	return _made

static func _head() -> ArrayMesh:
	var l := Low.new()
	var rows: Array = []
	for r: Array in FACE_ROWS:
		var row: Array = []
		for i: int in [4, 3, 2, 1, 2, 3, 4]:
			row.append(Vector3((1.0 if row.size() < 3 else -1.0) * float(r[i][0]), r[0], -float(r[i][1])))
		rows.append(row)
	l.grid(rows, Vector3.ZERO, FACE, SEEN)
	# his nose
	l.hexa([Vector3(-0.034, 0.185, -0.27), Vector3(0.034, 0.185, -0.27), Vector3(0.022, 0.19, -0.325), Vector3(-0.022, 0.19, -0.325),
		Vector3(-0.014, 0.29, -0.27), Vector3(0.014, 0.29, -0.27), Vector3(0.01, 0.27, -0.294), Vector3(-0.01, 0.27, -0.294)], SKIN)
	_hair(l)
	return l.mesh()

# His hair, stuck to him: [the two ends of its root, across; its tip, across and up].
static func _hair(l: Low) -> void:
	for h: Array in [[0.0, 0.1, 0.05, 0.43], [0.07, 0.18, 0.15, 0.39], [0.15, 0.25, 0.24, 0.17], [0.01, -0.08, -0.07, 0.375], [-0.06, -0.17, -0.185, 0.36], [-0.14, -0.25, -0.238, 0.22]]:
		var root := func(x: float) -> Vector3: return Vector3(x, 0.61 - absf(x) * 0.42, -0.34 + absf(x) * 0.42)
		var tip := Vector3(h[2], h[3], -_forward(h[2], h[3]) - 0.018)
		var a: Vector3 = root.call(h[0])
		var b: Vector3 = root.call(h[1])
		l.flap(a, b, b.lerp(tip, 0.5) + Vector3(0, 0, -0.03), HAIR)
		l.flap(a, b.lerp(tip, 0.5) + Vector3(0, 0, -0.03), tip, HAIR)

static func _hood() -> ArrayMesh:
	var l := Low.new()
	var rows: Array = []
	for r: Array in HOOD_ROWS:
		var row: Array = []
		for i: int in [1, 2, 3, 4, 3, 2, 1]:
			row.append(Vector3((1.0 if row.size() < 4 else -1.0) * float(r[i][0]), r[0], r[i][1]))
		rows.push_front(row)
	var ridge: Array = []
	for i: int in [0, 1, 2, 3, 2, 1, 0]:
		ridge.append(Vector3(0.0, HOOD_RIDGE[i][0], HOOD_RIDGE[i][1]))
	rows.push_front(ridge)
	l.grid(rows, Vector3(0.0, 0.0, 0.04), GREEN)
	# its edge, and the dark in it
	var edge: Array[Vector3] = []
	for k in range(rows.size() - 1, 0, -1):
		edge.append(rows[k][0])
	edge.append(ridge[0])
	for k in range(1, rows.size()):
		edge.append(rows[k][6])
	for k in edge.size() - 1:
		var a := edge[k]
		var b := edge[k + 1]
		var lip := func(p: Vector3) -> Vector3: return Vector3(p.x * 0.87, lerpf(p.y, 0.27, 0.12), p.z + 0.015)
		var deep := func(p: Vector3) -> Vector3: return Vector3(p.x * 0.8, lerpf(p.y, 0.27, 0.16), 0.06)
		var mid := (a + b) * 0.5
		l.quad(a, b, lip.call(b), lip.call(a), Rect2(0, 0, 1, 1), mid + Vector3.BACK, HEM)
		l.quad(lip.call(a), lip.call(b), deep.call(b), deep.call(a), Rect2(0, 0, 1, 1), mid + (mid - Vector3(0.0, 0.28, mid.z)), DARK)
	# the start of its tail, up off the back of it and over to one side
	l.pipe([Vector3(0.0, 0.56, 0.22), Vector3(0.07, 0.7, 0.33), Vector3(0.24, 0.71, 0.36), Vector3(0.37, 0.6, 0.3)], [0.17, 0.13, 0.1, 0.085], 6, GREEN)
	# what has grown on it
	for p: Vector3 in [Vector3(-0.355, 0.3, 0.03), Vector3(-0.35, 0.36, 0.1), Vector3(-0.335, 0.41, 0.02)]:
		l.shell(p, Vector3(0.0, p.y - 0.06, p.z), 0.034)
	l.ribbon([Vector3(-0.15, 0.69, 0.02), Vector3(-0.3, 0.52, -0.06), Vector3(-0.385, 0.3, -0.07), Vector3(-0.36, 0.08, -0.09), Vector3(-0.4, -0.12, -0.1)], 0.055)
	return l.mesh()

static func _body() -> ArrayMesh:
	var l := Low.new()
	l.tube([[Vector3(0, 2.62, 0), 0.075, 0.075], [Vector3(0, 2.44, 0), 0.09, 0.085]], 6, SKIN)
	# the tunic, and its hem, cut in points with what was to hand
	var skirt := [Vector3(0, 1.1, 0), 0.335, 0.285]
	l.tube([[Vector3(0, 2.5, 0), 0.11, 0.1], [Vector3(0, 2.4, 0), 0.2, 0.13], [Vector3(0, 2.24, 0), 0.232, 0.155],
		[Vector3(0, 1.9, 0), 0.208, 0.148], [Vector3(0, 1.62, 0), 0.196, 0.15], [Vector3(0, 1.48, 0), 0.232, 0.185],
		[Vector3(0, 1.26, 0), 0.298, 0.248], skirt], 8, GREEN, 2)
	l.points(skirt, 8, 0.13)
	# the belt
	l.tube([[Vector3(0, 1.655, 0), 0.212, 0.164], [Vector3(0, 1.575, 0), 0.22, 0.17]], 8, LEATHER)
	l.box(Vector3(0.0, 1.615, -0.165), Vector3(0.1, 0.1, 0.03), BONE)
	l.box(Vector3(0.0, 1.615, -0.176), Vector3(0.056, 0.056, 0.02), LEATHER)
	l.box(Vector3(0.235, 1.52, -0.03), Vector3(0.07, 0.14, 0.13), LEATHER)
	l.box(Vector3(0.245, 1.575, -0.03), Vector3(0.075, 0.04, 0.14), LEATHER)
	# the hood's shoulders over it, the same points to them, and what he shut it with
	var cape := [Vector3(0, 2.2, 0), 0.365, 0.262]
	l.tube([[Vector3(0, 2.57, 0), 0.15, 0.15], [Vector3(0, 2.47, 0), 0.235, 0.19], [Vector3(0, 2.33, 0), 0.335, 0.24], cape], 8, GREEN, 2)
	l.points(cape, 8, 0.12)
	l.shell(Vector3(0.0, 2.41, -0.205), Vector3(0.0, 2.36, 0.0), 0.05)
	# weed, out of his belt
	l.ribbon([Vector3(-0.13, 1.66, -0.17), Vector3(-0.15, 1.5, -0.215), Vector3(-0.17, 1.28, -0.285), Vector3(-0.15, 1.04, -0.325), Vector3(-0.18, 0.84, -0.31)], 0.055)
	return l.mesh()

static func _arm_mesh(s: float) -> ArrayMesh:
	var l := Low.new()
	l.tube([[Vector3(0, 0.07, 0), 0.055, 0.055], [Vector3(0, 0.02, 0), 0.09, 0.09], [Vector3(0, -0.24, 0), 0.094, 0.094]], 6, GREEN)
	# his pyjamas' sleeve, too long for him, gone at the end
	var cuff := [Vector3(0, -0.93, 0), 0.078, 0.078]
	l.tube([[Vector3(0, -0.18, 0), 0.066, 0.066], [Vector3(0, -0.5, 0), 0.056, 0.056], [Vector3(0, -0.56, 0), 0.063, 0.063],
		[Vector3(0, -0.84, 0), 0.058, 0.058], cuff], 6, LINEN)
	l.points(cuff, 6, 0.06, LINEN)
	# the hand: all in one, and a thumb
	l.hexa([Vector3(-0.03, -1.13, 0.03), Vector3(0.03, -1.13, 0.03), Vector3(0.03, -1.13, -0.05), Vector3(-0.03, -1.13, -0.05),
		Vector3(-0.032, -0.9, 0.04), Vector3(0.032, -0.9, 0.04), Vector3(0.032, -0.9, -0.04), Vector3(-0.032, -0.9, -0.04)], PALM)
	l.box(Vector3(-s * 0.012, -1.0, -0.066), Vector3(0.034, 0.1, 0.05), PALM)
	return l.mesh()

static func _leg_mesh(s: float) -> ArrayMesh:
	var l := Low.new()
	if s > 0.0:
		# the boot he has
		l.tube([[Vector3(0, 0.05, 0), 0.09, 0.1], [Vector3(0, -0.3, 0), 0.088, 0.096], [Vector3(0, -0.74, 0), 0.07, 0.076]], 6, LINEN)
		l.tube([[Vector3(0, -0.62, 0), 0.098, 0.104], [Vector3(0, -0.64, 0), 0.122, 0.128], [Vector3(0, -0.76, 0), 0.118, 0.124], [Vector3(0, -0.77, 0), 0.09, 0.096]], 8, LEATHER)
		l.tube([[Vector3(0, -0.74, 0), 0.094, 0.1], [Vector3(0, -1.1, 0), 0.078, 0.086], [Vector3(0, -1.22, 0), 0.084, 0.1]], 8, LEATHER)
		l.hexa([Vector3(-0.085, -1.3, 0.11), Vector3(0.085, -1.3, 0.11), Vector3(0.1, -1.3, -0.16), Vector3(-0.1, -1.3, -0.16),
			Vector3(-0.078, -1.15, 0.1), Vector3(0.078, -1.15, 0.1), Vector3(0.085, -1.2, -0.13), Vector3(-0.085, -1.2, -0.13)], LEATHER)
		l.hexa([Vector3(-0.1, -1.3, -0.15), Vector3(0.1, -1.3, -0.15), Vector3(0.062, -1.3, -0.275), Vector3(-0.062, -1.3, -0.275),
			Vector3(-0.085, -1.2, -0.13), Vector3(0.085, -1.2, -0.13), Vector3(0.05, -1.245, -0.26), Vector3(-0.05, -1.245, -0.26)], LEATHER)
		for p: Vector3 in [Vector3(0.09, -1.02, -0.02), Vector3(0.08, -1.1, -0.06), Vector3(0.095, -0.94, 0.03)]:
			l.shell(p, Vector3(0.0, p.y - 0.02, p.z * 0.4), 0.026)
	else:
		# and the foot he has not
		var end := [Vector3(0, -0.98, 0), 0.088, 0.092]
		l.tube([[Vector3(0, 0.05, 0), 0.09, 0.1], [Vector3(0, -0.3, 0), 0.088, 0.096], [Vector3(0, -0.62, 0), 0.072, 0.078], end], 6, LINEN)
		l.points(end, 6, 0.1, LINEN)
		l.tube([[Vector3(0, -0.9, 0), 0.048, 0.054], [Vector3(0, -1.2, 0), 0.04, 0.046], [Vector3(0, -1.26, 0), 0.05, 0.06]], 6, SKIN)
		l.hexa([Vector3(-0.045, -1.3, 0.09), Vector3(0.045, -1.3, 0.09), Vector3(0.068, -1.3, -0.2), Vector3(-0.056, -1.3, -0.17),
			Vector3(-0.04, -1.22, 0.07), Vector3(0.04, -1.22, 0.07), Vector3(0.06, -1.27, -0.19), Vector3(-0.05, -1.275, -0.16)], PALM)
	return l.mesh()

# What they are built with: few sides, every face flat, each laid whole onto
# one patch of the sheet.
class Low:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var u := PackedVector2Array()
	var xf := Transform3D.IDENTITY

	# Three corners, wound so the face looks away from `inside`.
	func tri(a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, inside: Vector3, patch: int) -> void:
		var out := (c - a).cross(b - a)
		if out.length_squared() < 1e-12:
			return
		if out.dot((a + b + c) / 3.0 - inside) < 0.0:
			var t := b
			b = c
			c = t
			var tu := ub
			ub = uc
			uc = tu
			out = -out
		out = (xf.basis * out).normalized()
		var cell := Vector2(float(patch % 4), float(patch / 4))
		for p: Array in [[a, ua], [b, ub], [c, uc]]:
			v.append(xf * (p[0] as Vector3))
			n.append(out)
			u.append((cell + (p[1] as Vector2).clamp(Vector2.ONE * 0.004, Vector2.ONE * 0.996)) * 0.25 if patch >= 0 else p[1])

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, r: Rect2, inside: Vector3, patch: int) -> void:
		var e := r.end
		tri(a, b, c, r.position, Vector2(e.x, r.position.y), e, inside, patch)
		tri(a, c, d, r.position, e, Vector2(r.position.x, e.y), inside, patch)

	# A skin over rows of points, as many in each, looking away from `axis` at
	# every height. The patch is stretched over the whole of it, or, given what it
	# was painted to cover (`seen`: its near corner across and up, and how far it
	# goes), laid on from in front.
	func grid(rows: Array, axis: Vector3, patch: int, seen := Rect2()) -> void:
		var on := func(p: Vector3) -> Vector2: return Vector2((seen.position.x - p.x) / seen.size.x, (seen.position.y - p.y) / seen.size.y)
		for k in rows.size() - 1:
			var many: int = (rows[k] as Array).size() - 1
			for i in many:
				var a: Vector3 = rows[k][i]
				var b: Vector3 = rows[k][i + 1]
				var c: Vector3 = rows[k + 1][i + 1]
				var d: Vector3 = rows[k + 1][i]
				var mid := Vector3(axis.x, (a.y + b.y + c.y + d.y) * 0.25 - 0.02, axis.z)
				if seen.has_area():
					tri(a, b, c, on.call(a), on.call(b), on.call(c), mid, patch)
					tri(a, c, d, on.call(a), on.call(c), on.call(d), mid, patch)
				else:
					quad(a, b, c, d, Rect2(float(i) / float(many), float(k) / float(rows.size() - 1), 1.0 / float(many), 1.0 / float(rows.size() - 1)), mid, patch)

	# Rings from the top down, each [middle, half across, half through], a flat
	# side to the front. The patch goes round it `times`.
	func tube(rings: Array, sides: int, patch: int, times := 1) -> void:
		var run := PackedFloat32Array([0.0])
		for k in rings.size() - 1:
			run.append(run[k] + (rings[k][0] as Vector3).distance_to(rings[k + 1][0]) + absf(float(rings[k][1]) - float(rings[k + 1][1])) * 0.6)
		var whole := maxf(run[run.size() - 1], 0.0001)
		for k in rings.size() - 1:
			var mid := ((rings[k][0] as Vector3) + (rings[k + 1][0] as Vector3)) * 0.5
			for i in sides:
				quad(at(rings[k], i, sides), at(rings[k], i + 1, sides), at(rings[k + 1], i + 1, sides), at(rings[k + 1], i, sides),
					Rect2(float((i * times) % sides) / float(sides), run[k] / whole, float(times) / float(sides), (run[k + 1] - run[k]) / whole), mid, patch)
		for end: int in [0, rings.size() - 1]:
			var o: Vector3 = rings[end][0]
			var other: Vector3 = rings[1 if end == 0 else rings.size() - 2][0]
			for i in sides:
				tri(o, at(rings[end], i, sides), at(rings[end], i + 1, sides), Vector2(0.5, 0.94), Vector2(0.4, 0.98), Vector2(0.6, 0.98), o.lerp(other, 0.5), patch)

	func at(r: Array, i: int, sides: int) -> Vector3:
		var a := TAU * (float(i) + 0.5) / float(sides)
		return (r[0] as Vector3) + Vector3(sin(a) * float(r[1]), 0.0, cos(a) * float(r[2]))

	# A ring's edge cut in points, hanging `drop` under it.
	func points(ring: Array, sides: int, drop: float, patch := HEM) -> void:
		for i in sides:
			var a := at(ring, i, sides)
			var b := at(ring, i + 1, sides)
			var m := (a + b) * 0.5
			var out := (m - (ring[0] as Vector3)).normalized()
			flap(a, b, m + out * drop * 0.16 + Vector3.DOWN * drop * (1.0 if i % 3 != 1 else 0.62), patch)

	# Three corners of cloth, seen from both sides.
	func flap(a: Vector3, b: Vector3, tip: Vector3, patch: int) -> void:
		var off := (b - a).cross(tip - a).normalized() * 0.1
		for s: float in [1.0, -1.0]:
			tri(a, b, tip, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(0.5, 1.0), (a + b + tip) / 3.0 - off * s, patch)

	# A hose along a path, as thick at each place as it is told.
	func pipe(path: Array, thick: Array, sides: int, patch: int) -> void:
		var last: Array[Vector3] = []
		var side := Vector3.RIGHT
		for k in path.size():
			var along := ((path[mini(k + 1, path.size() - 1)] as Vector3) - (path[maxi(k - 1, 0)] as Vector3)).normalized()
			side = side.slide(along)
			side = side.normalized() if side.length() > 0.05 else Vector3.BACK.slide(along).normalized()
			var ring: Array[Vector3] = []
			for i in sides:
				ring.append((path[k] as Vector3) + side.rotated(along, TAU * float(i) / float(sides)) * float(thick[k]))
			if k > 0:
				var mid := ((path[k] as Vector3) + (path[k - 1] as Vector3)) * 0.5
				for i in sides:
					var j := (i + 1) % sides
					quad(last[i], last[j], ring[j], ring[i], Rect2(float(i) / float(sides), float(k - 1) / float(path.size() - 1), 1.0 / float(sides), 1.0 / float(path.size() - 1)), mid, patch)
			for i in sides:
				if k == 0 or k == path.size() - 1:
					tri(path[k], ring[i], ring[(i + 1) % sides], Vector2(0.5, 0.5), Vector2(0.4, 0.4), Vector2(0.6, 0.4), path[1 if k == 0 else k - 1], patch)
			last = ring

	func box(o: Vector3, size: Vector3, patch: int) -> void:
		var h := size * 0.5
		var p: Array = []
		for y: float in [-1.0, 1.0]:
			for q: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				p.append(o + Vector3(q.x * h.x, y * h.y, q.y * h.z))
		hexa(p, patch)

	# Eight corners: the four of the underside round, then the four over them.
	func hexa(p: Array, patch: int) -> void:
		var mid := Vector3.ZERO
		for q: Vector3 in p:
			mid += q / 8.0
		var all := Rect2(0.0, 0.0, 1.0, 1.0)
		quad(p[3], p[2], p[1], p[0], all, mid, patch)
		quad(p[7], p[6], p[5], p[4], all, mid, patch)
		for i in 4:
			var j := (i + 1) % 4
			quad(p[4 + i], p[4 + j], p[j], p[i], all, mid, patch)

	# Weed: a strip seen from both sides.
	func ribbon(path: Array, wide: float) -> void:
		for k in path.size() - 1:
			var a: Vector3 = path[k]
			var b: Vector3 = path[k + 1]
			var w := Vector3.RIGHT * wide * 0.5
			var up := (b - a).cross(w)
			for s: float in [1.0, -1.0]:
				quad(a - w, a + w, b + w, b - w, Rect2(0.0, float(k) / float(path.size() - 1), 1.0, 1.0 / float(path.size() - 1)), (a + b) * 0.5 - up * s, WEED)

	func shell(o: Vector3, from: Vector3, r: float) -> void:
		var up := (o - from).normalized()
		var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.UP).normalized()
		for i in 5:
			var a := o + side.rotated(up, TAU * float(i) / 5.0) * r
			var b := o + side.rotated(up, TAU * float(i + 1) / 5.0) * r
			var top := o + up * r * 0.95
			quad(top + (a - o) * 0.4, top + (b - o) * 0.4, b, a, Rect2(float(i) / 5.0, 0.0, 0.2, 1.0), o, SHELL)
			tri(top - up * r * 0.25, top + (a - o) * 0.4, top + (b - o) * 0.4, Vector2(0.5, 0.95), Vector2(0.4, 0.9), Vector2(0.6, 0.9), o - up, SHELL)

	# An eye: a square facing -z with the whole of its shader on it.
	func pane(o: Vector3, size: float, past: bool) -> void:
		var h := size * 0.5
		quad(o + Vector3(h, h, 0), o + Vector3(-h, h, 0), o + Vector3(-h, -h, 0), o + Vector3(h, -h, 0), Rect2(2.0 if past else 0.0, 0, 1, 1), o + Vector3.BACK, -1)

	func mesh() -> ArrayMesh:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_TEX_UV] = u
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return m

# ---- his sheet ----

static var _sheet: ImageTexture

static func sheet() -> ImageTexture:
	if _sheet != null:
		return _sheet
	var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
	var r := RandomNumberGenerator.new()
	r.seed = 1998
	for p in 16:
		for y in 32:
			for x in 32:
				img.set_pixel((p % 4) * 32 + x, (p / 4) * 32 + y, _dab(p, x, y, r))
	_sheet = ImageTexture.create_from_image(img)
	return _sheet

# One pixel of one patch. All of it has been a long time under water, and it
# shows from the bottom up.
static func _dab(p: int, x: int, y: int, r: RandomNumberGenerator) -> Color:
	var n := r.randf() - 0.5
	var low := float(y) / 31.0
	var blot := sin(float(x) * 0.62 + sin(float(y) * 0.47) * 2.1) * sin(float(y) * 0.55 + 1.3)
	var c := Color.BLACK
	match p:
		SKIN, PALM:
			c = Color(0.66, 0.73, 0.74) if blot < 0.3 else Color(0.57, 0.65, 0.69)
			if p == SKIN and absf(float(x % 16) - 7.0 - 3.0 * sin(float(y) * 0.33)) < 0.6:
				c = Color(0.49, 0.52, 0.64)          # a vein
			if p == PALM and y > 16 and y % 4 == 0:
				c = c.darkened(0.22)                 # wrinkled: he has been in too long
			if p == PALM and y > 20 and x % 8 == 0:
				c = c.darkened(0.4)                  # what there is of his fingers
		FACE:
			c = Color(0.7, 0.76, 0.75) if blot < 0.4 else Color(0.63, 0.7, 0.72)
			var out := absf(float(x) - 15.5)                                  # from the middle of it, in pixels
			var eye := Vector2(out - 6.8, (float(y) - 12.6) * 0.95).length()
			if eye < 6.4:
				c = c.lerp(Color(0.3, 0.29, 0.4), (0.75 if (x + y) % 2 == 0 else 0.5) * smoothstep(6.6, 4.0, eye))    # sunk, and not slept
			if Vector2(out - 9.0, float(y) - 20.5).length() < 2.8 and (x + y) % 2 == 0:
				c = Color(0.72, 0.52, 0.56)          # rosy cheeks, dithered on
			# his brows, up in the middle
			var brow := 3.9 + (out - 3.0) * 0.44 + maxf(out - 8.5, 0.0) * 0.3
			if out > 2.6 and out < 11.0 and float(y) > brow - 0.6 and float(y) < brow + (1.5 if out < 8.0 else 0.9):
				c = Color(0.12, 0.12, 0.14)
			# the wet, down from the corner of each eye
			if (x == 7 or x == 24) and y > 17 and y < 29 and n > -0.35:
				c = c.lerp(Color(0.34, 0.42, 0.46), 0.6)
			# and his mouth: shut, and pleased to see you
			var smile := 23.6 - maxf(out - 2.0, 0.0) * 0.5
			if out < 5.6 and absf(float(y) - smile) < 0.55:
				c = Color(0.16, 0.12, 0.18)
			elif out < 3.2 and y == 25:
				c = Color(0.5, 0.5, 0.6)
			elif out > 5.5 and out < 6.6 and (y == 20 or y == 21):
				c = Color(0.4, 0.42, 0.5)            # and the crease at each end of it
		GREEN:
			c = Color(0.2, 0.47, 0.23) if blot < 0.35 else Color(0.16, 0.39, 0.21)
			if (x + y * 2) % 4 == 0:
				c = c.darkened(0.13)                 # the weave
			if x % 16 == 0:
				c = c.darkened(0.3)                  # a seam, and he can't sew
				if y % 4 < 2:
					c = Color(0.62, 0.62, 0.5)
			c = c.lerp(Color(0.13, 0.2, 0.12), 0.8 * clampf(low * 1.7 - 0.95 + n * 0.9, 0.0, 1.0))
			if n > 0.475:
				c = Color(0.4, 0.5, 0.22)
		HEM:
			c = Color(0.15, 0.39, 0.19) if (x + y) % 3 != 0 else Color(0.11, 0.29, 0.15)
			c = c.lerp(Color(0.12, 0.15, 0.09), clampf(low * 1.2 - 0.3 + n * 0.5, 0.0, 0.85))
		LINEN:
			c = Color(0.72, 0.73, 0.68)
			if x % 5 == 0:
				c = Color(0.4, 0.48, 0.62)           # the stripe in them
			elif blot > 0.4:
				c = c.darkened(0.12)
			c = c.lerp(Color(0.33, 0.36, 0.26), 0.7 * clampf(low * 1.6 - 0.75 + n * 0.8, 0.0, 1.0))
		LEATHER:
			c = Color(0.31, 0.21, 0.14) if blot < 0.3 else Color(0.23, 0.16, 0.11)
			if y == 3 or y == 4:
				c = Color(0.43, 0.31, 0.21)
			if y > 27:
				c = Color(0.13, 0.09, 0.07)
		DARK:
			c = Color(0.03, 0.045, 0.045)
		HAIR:
			c = Color(0.075, 0.07, 0.075) if x % 4 != 1 else Color(0.19, 0.2, 0.21)
		WEED:
			c = Color(0.13, 0.2, 0.09) if (x + y / 3) % 5 != 0 else Color(0.22, 0.29, 0.1)
			if absi(x - 16) < 2:
				c = Color(0.26, 0.31, 0.13)
		BONE:
			c = Color(0.66, 0.63, 0.52) if n < 0.2 else Color(0.5, 0.45, 0.34)
		SHELL:
			c = Color(0.62, 0.62, 0.57) if x % 4 != 0 else Color(0.38, 0.39, 0.37)
			if y > 27:
				c = Color(0.12, 0.12, 0.13)
		_:
			# what is on the sheet past him: whatever the cartridge had next
			var h := r.randi() % 5
			return [Color(1.0, 0.1, 0.8), Color(0.1, 0.9, 0.9), Color(0.05, 0.05, 0.05), Color(0.9, 0.9, 0.2), Color(0.2, 0.2, 0.9)][h if (x / 3 + y) % 3 == 0 else (y / 2) % 5]
	return c * (1.0 + n * 0.11)
