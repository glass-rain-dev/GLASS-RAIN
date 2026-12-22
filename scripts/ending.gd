extends Node
# The end of the story's first run (2026-11-17, asked for).
#
# THE RAIN's second bar is gone. He came apart and was thrown down at the place
# it ends (main.gd ENDING_AT, the middle of the Shoreline's beach), and lies
# there on his face trying to get up (rain.gd "felled"). Main hands it to this
# (rain_felled), and you still have yourself. You go up to him (or, if you hang
# back, Daybreak walks up on his own: WAIT), and within TALK_NEAR he speaks to
# him (Cutscene.rain_defeat, 2026-12-22, the user's scene), is stopped in the
# middle of a word, and has nothing more to say.
#
# Then you don't. Daybreak is no longer yours: whatever you press only brings
# up, small in the corner, "your body is no longer yours." (player.gd puppet,
# refused). Your gun goes down and away. The game walks you to him, an even,
# unhurried walk that is not yours (too far off, and it blinks: you are at the
# start of the one walk, ENDING_FROM, so it is always the same). He gets as
# far as his knees as you come, and his head comes up. A blade you have never
# seen slides out of your forearm, glowing blue, and you put it into him, into
# the knot of light in his chest, to the elbow.
#
# Then the two of you bleed, fast, and are drawn in, closer and closer, while
# the light comes up out of the wound and takes everything. At white it holds,
# silent, and goes on to the void (main.gd _goto_void, voidend.gd), and ACT II
# is open from then on (settings.gd).

const Build = preload("res://scripts/build.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Fx = preload("res://scripts/fx.gd")
const Hud = preload("res://scripts/hud.gd")
const Hands = preload("res://scripts/hands.gd")
const Settings = preload("res://scripts/settings.gd")
const Cutscene = preload("res://scripts/cutscene.gd")

const REFUSED := "your body is no longer yours."
const LAND := 1.6             # he is down, and struggling, this long before anything is said
const TALK_NEAR := 4.0        # Daybreak speaks to him once he is within this of him (level)...
const WAIT := 7.0             # ...and goes to him by himself if you have not by now
const WALK_SPEED := 2.1       # an even walk, a little slower than your own
const WALK_MAX := 24.0        # further than this to walk (or no way to him), it blinks you to ENDING_FROM
const STOP := 1.3             # where you stand: this far short of him (level, from his centre)...
const SIDE := 0.3             # ...and this far to the left of his line, so the right arm goes in from the side
const LOOK_SIDE := 0.35       # (rad) the eyes this far to the left of him: he and the wound sit right of centre
const KNEEL_AT := 7.0         # he gets onto his knees as you come within this
const BLEED := 5.6            # the two of you bleeding, drawn together, as the light comes
const DRAW_IN := 0.5          # how far you are drawn in, and he (DRAW_HIM), over BLEED: cheek to cheek,
const DRAW_HIM := 0.25        # never into him (at 0.85 and 0.35 the eye went inside him and he was gone)
const WHITE_HOLD := 1.4       # the white, silent, before the void
# the arm: held up, in the eye's space (its -Z is down the forearm, away from you)
const ARM_LOW := Vector3(0.24, -0.62, -0.08)
const ARM_LOW_R := Vector3(0.9, 0.35, -0.6)
const ARM_HOLD := Vector3(0.2, -0.23, -0.36)
const FIST_ROLL := 0.15       # the fist's turn about the forearm, held and driven in
const SHOULDER := Vector3(0.34, -0.42, 0.08)   # where it is driven from, for the thrust
# the blow: drawn back (DRAW_BACK, in the eye's space, the point tipped up
# DRAW_TIP) with the body turned into it (ROLL_DRAW), then the thrust, THRUST
# long, with a step in (LUNGE) and the head going over with it (ROLL_THRUST);
# in, it drives on DIG deeper over DIG_TIME; and as the light comes the head
# goes over to ROLL_BLEED
const DRAW_BACK := Vector3(0.04, 0.08, 0.18)
const DRAW_TIP := 0.3
const THRUST := 0.12
const LUNGE := 0.12
const DIG := 0.07
const DIG_TIME := 0.4
const ROLL_DRAW := -0.035
const ROLL_THRUST := 0.05
const ROLL_BLEED := 0.11
const RIDE := 0.75            # how much of his fits the arm in him goes with...
const RIDE_RATE := 22.0       # ...and how hard it is thrown after them
# the blade: out of the underside of the wrist, along the forearm and past the fist
const BLADE_LEN := 0.58
const BLADE_Y := -0.048       # (under the fist, in the arm's space)
const SLIT := 0.06            # the arm-space z it slides out at (the cuff's edge)
const BLADE_COL := Color(0.32, 0.7, 1.0)

const BLADE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float cut = 0.0;
uniform vec4 col : source_color = vec4(0.32, 0.7, 1.0, 1.0);
uniform float power = 1.0;
varying float lz;
void vertex() { lz = VERTEX.z; }
void fragment() {
	if (lz > cut) { discard; }
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 1.5);
	float shimmer = 0.85 + 0.15 * sin(TIME * 23.0 + lz * 40.0);
	ALBEDO = mix(col.rgb * 1.9, vec3(1.6), 0.25 + 0.6 * rim) * power * shimmer;
}
"""
const HALO_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_add, depth_draw_never;
uniform float cut = 0.0;
uniform vec4 col : source_color = vec4(0.32, 0.7, 1.0, 1.0);
uniform float power = 1.0;
varying float lz;
void vertex() { lz = VERTEX.z; }
void fragment() {
	if (lz > cut) { discard; }
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float a = across * across * (0.75 + 0.25 * sin(TIME * 13.0 + UV.y * 24.0));
	ALBEDO = col.rgb * 1.6 * power;
	ALPHA = clamp(a * 0.6 * power, 0.0, 1.0);
}
"""

var main: Node
var rain: Node3D
var _p: CharacterBody3D
var _cam: Camera3D
var _view: Node3D            # player.gd _view: what you hold, squashed to draw as at its MADE_FOV; the arm is aimed in its space
var _st := "watch"
var _t := 0.0
var _path := PackedVector3Array()
var _pi := 0
var _stop_at := Vector3.ZERO
var _talked := false                  # Daybreak has had his say, and been stopped: from here he is not yours
var _knelt := false
var _looked := false
var _blinked := false
# the screen
var _layer: CanvasLayer
var _msg: Label
var _msg_t := 0.0
var _black: ColorRect
var _white: ColorRect
var _red: TextureRect
# the arm and the blade
var _arm: Node3D
var _blade: Node3D
var _blade_mats: Array = []
var _blade_light: OmniLight3D
var _out := 0.0
var _stab := Transform3D.IDENTITY     # the arm in the eye's space, as it is driven in
var _in_world := Transform3D.IDENTITY # ...and where it went in, in the world: it stays in him
var _drawn := Transform3D.IDENTITY
# the bleeding and the light
var _glow: MeshInstance3D
var _glow_mat: StandardMaterial3D
var _light: OmniLight3D
var _beat_me := 0.0
var _beat_him := 0.35
var _blood_t := 0.0
var _me_from := Vector3.ZERO
var _him_from := Vector3.ZERO
var _toward := Vector3.FORWARD        # level, from you to him (down his line, not at him: you stand to one side)
var _left := Vector3.LEFT             # level, your left as you face down his line
var _hold := Transform3D.IDENTITY     # the arm held up, the blade on his heart (eye's space)
var _lunge_from := Vector3.ZERO
var _dig_dir := Vector3.FORWARD       # the stab's line, in the world
var _heart_from := Vector3.ZERO
var _ride := Vector3.ZERO
var _hum: AudioStreamPlayer
var _bus_db := 0.0

func _ready() -> void:
	add_to_group("ending")
	_p = get_tree().get_first_node_in_group("player") as CharacterBody3D
	_cam = _p.get("_cam")
	_view = _p.get("_view")
	_layer = CanvasLayer.new()
	_layer.layer = 120
	add_child(_layer)
	_red = TextureRect.new()
	Build.props(_red, {
		texture = _vignette(), mouse_filter = Control.MOUSE_FILTER_IGNORE, anchor_right = 1.0, anchor_bottom = 1.0,
		expand_mode = TextureRect.EXPAND_IGNORE_SIZE, stretch_mode = TextureRect.STRETCH_SCALE,
		modulate = Color(1.0, 1.0, 1.0, 0.0),
	})
	_layer.add_child(_red)
	_black = _veil(Color(0.0, 0.0, 0.0, 0.0))
	_white = _veil(Color(1.0, 1.0, 1.0, 0.0))
	# what you get for trying: small, in the corner
	_msg = Hud.label(REFUSED, 16, Color(0.9, 0.91, 0.94), Hud.caption(2))
	Build.props(_msg, {
		anchor_left = 1.0, anchor_right = 1.0, anchor_top = 1.0, anchor_bottom = 1.0, offset_left = -520.0,
		offset_right = -36.0, offset_top = -64.0, offset_bottom = -34.0,
		horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT, modulate = Color(1.0, 1.0, 1.0, 0.0),
	})
	_msg.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	_msg.add_theme_constant_override("outline_size", 4)
	_layer.add_child(_msg)
	_bus_db = AudioServer.get_bus_volume_db(0)

func _veil(col: Color) -> ColorRect:
	var r := ColorRect.new()
	Build.props(r, {color = col, mouse_filter = Control.MOUSE_FILTER_IGNORE, anchor_right = 1.0, anchor_bottom = 1.0})
	_layer.add_child(r)
	return r

static func _vignette() -> ImageTexture:
	var s := 128
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var c := Vector2(s - 1, s - 1) * 0.5
	for y in s:
		for x in s:
			var d := Vector2(x, y).distance_to(c) / c.length()
			img.set_pixel(x, y, Color(0.55, 0.02, 0.02, smoothstep(0.3, 1.0, d)))
	return ImageTexture.create_from_image(img)

func _exit_tree() -> void:
	AudioServer.set_bus_volume_db(0, _bus_db)     # (the white was silence; the void has its own)

# You tried: it says so, small, in the corner. (Not while he is only walking up
# to say his piece: that is still Daybreak.)
func refused() -> void:
	if _talked:
		_msg_t = 1.9

func _go(st: String) -> void:
	_st = st
	_t = 0.0

func _process(delta: float) -> void:
	_msg_t = maxf(0.0, _msg_t - delta)
	var want := clampf(_msg_t / 0.5, 0.0, 1.0)
	_msg.modulate.a = move_toward(_msg.modulate.a, want, delta * (12.0 if want > _msg.modulate.a else 2.5))

func _physics_process(delta: float) -> void:
	if _p == null or not is_instance_valid(rain):
		return
	_t += delta
	match _st:
		"watch":
			if _t >= LAND and _off() < TALK_NEAR:
				_talk()
			elif _t >= WAIT:
				_take()
		"blink":
			_blink()
		"turn":
			_p.call("look_toward", _head(), 5.0, delta)
			if _t >= 0.9:
				var on := _route(_p.global_position, _stop_at)     # (from where you stand now)
				if not on.is_empty():
					_path = on
					_pi = 0
				_go("walk")
		"walk":
			_walk(delta)
		"stand":
			_p.call("look_toward", _eyes_on(_head(), smoothstep(0.0, 1.1, _t) * 0.5), 4.0, delta)
			if not _looked and _t >= 0.6:
				_looked = true
				rain.call("look_up")
			if _t >= 1.1:
				_build_arm()
				_go("arm")
		"arm":
			_p.call("look_toward", _eyes_on(_heart().lerp(_head(), 0.5), 1.0), 3.0, delta)
			_hold = _aimed_hold()
			var k := smoothstep(0.0, 0.7, _t)
			_arm.transform = Transform3D(Basis.from_euler(ARM_LOW_R), ARM_LOW).interpolate_with(_hold, k)
			if _t >= 0.85:
				_go("blade")
				Sfx.play_2d(self, "blade_out", 6.0, 1.0)
		"blade":
			# the eyes go down to it as it comes out of the arm, and back up to him
			var tip := _blade.global_transform * Vector3(0.0, 0.0, -BLADE_LEN * _out)
			var glance := smoothstep(0.1, 0.5, _t) * (1.0 - smoothstep(1.05, 1.6, _t))
			_p.call("look_toward", _eyes_on(_heart().lerp(_head(), 0.5), 1.0).lerp(_eyes_on(tip, 1.0), 0.45 * glance), 3.0, delta)
			_out = smoothstep(0.0, 1.0, _t / 1.0)
			_place_blade()
			_hold = _aimed_hold()
			_arm.transform = _hold
			_arm.position += Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * 0.0025 * _out
			if _hum == null and _t >= 0.5:
				_hum = AudioStreamPlayer.new()
				Build.props(_hum, {stream = Sfx._stream("blade_hum"), volume_db = -14.0})
				add_child(_hum)
				_hum.play()
			if _t >= 1.8:
				_go("draw")
		"draw":
			# drawn back and up, the point tipped up, the body turned into it; a beat
			_p.call("look_toward", _eyes_on(_heart().lerp(_head(), 0.5), 1.0), 3.0, delta)
			_hold = _aimed_hold()
			_drawn = Transform3D(_hold.basis * Basis(Vector3.RIGHT, DRAW_TIP), _hold.origin + DRAW_BACK)
			var k := smoothstep(0.0, 0.35, _t)
			_arm.transform = _hold.interpolate_with(_drawn, k)
			_p.set("puppet_roll", ROLL_DRAW * k)
			if _t >= 0.45:
				_lunge_from = _p.global_position
				_stab = _stab_xf(_toward * LUNGE)
				_go("thrust")
		"thrust":
			# in, quickening, with a step into it and the head going over
			var k := clampf(_t / THRUST, 0.0, 1.0)
			var e := k * k
			_arm.transform = _drawn.interpolate_with(_stab, e)
			_p.global_position = Vector3(_lunge_from.x, _p.global_position.y, _lunge_from.z) + _toward * LUNGE * e
			_p.set("puppet_roll", lerpf(ROLL_DRAW, ROLL_THRUST, e))
			if _t >= THRUST:
				_strike()
				_go("bleed")
		"bleed":
			_bleed(delta)
		"white":
			_white.color.a = 1.0
			if _t >= WHITE_HOLD:
				Settings.unlock_act_two()
				main.call("_goto_void")
				_go("gone")

# How far you are from him, level.
func _off() -> float:
	return Vector2(_p.global_position.x - rain.global_position.x, _p.global_position.z - rain.global_position.z).length()

# What Daybreak has to say to him, and how it stops. The game is held under it;
# when it is done he is not yours, wherever he is standing.
func _talk() -> void:
	_talked = true
	_go("talk")
	_p.set("puppet_go", Vector3.ZERO)
	_p.velocity = Vector3.ZERO             # (come up at a run, you would slide on past him after it)
	Cutscene.play(get_tree(), Cutscene.rain_defeat()).connect("finished", func() -> void:
		if bool(_p.get("puppet")):
			_go("turn")                    # (he walked up by himself: on, the rest of the way)
		else:
			_take(), CONNECT_ONE_SHOT)

# ---- it takes you ----

func _take() -> void:
	_p.set("puppet", true)
	_p.set("puppet_go", Vector3.ZERO)
	# nothing of the fight on the screen: the HUD, the gun's, the boss's
	for cl in get_tree().current_scene.find_children("*", "CanvasLayer", true, false):
		if cl != _layer:
			(cl as CanvasLayer).visible = false
	# the gun goes down and away
	var hand: Node3D = _p.get("_hand")
	var tw := create_tween()
	tw.tween_property(hand, "position", Vector3(0.1, -0.6, 0.22), 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(hand, "rotation", Vector3(-1.0, 0.25, 0.35), 0.55)
	tw.tween_callback(func() -> void: _p.call("disarm"))
	var to := _p.global_position - rain.global_position
	to.y = 0.0
	_stop_at = _stop_point(_p.global_position)
	_path = _route(_p.global_position, _stop_at)
	if _path.is_empty() or _length(_p.global_position, _path) > WALK_MAX or _path[_path.size() - 1].distance_to(_stop_at) > 1.5:
		_go("blink")
	else:
		_go("turn")

# Too far off: black for a moment, and you are at the start of the one walk.
func _blink() -> void:
	_black.color.a = clampf(_t / 0.25, 0.0, 1.0)
	if not _blinked and _t >= 0.3:
		_blinked = true
		var from: Vector3 = main.call("ending_from", rain.global_position, _p.global_position)
		_p.global_position = from + Vector3.UP * 0.05
		_p.velocity = Vector3.ZERO
		_p.call("force_look", _head())
		_stop_at = _stop_point(from)
		_path = _route(from, _stop_at)
		if _path.is_empty():
			_path = PackedVector3Array([_stop_at])
		Sfx.play_2d(self, "heartbeat", -4.0, 0.8)
	if _t >= 0.9:
		_black.color.a = 1.0 - clampf((_t - 0.9) / 0.55, 0.0, 1.0)
	if _t >= 1.45:
		_black.color.a = 0.0
		_go("turn")

func _walk(delta: float) -> void:
	_p.call("look_toward", _head().lerp(_heart(), 0.4), 4.0, delta)
	var me := _p.global_position
	if not _talked and _off() < TALK_NEAR:
		_talk()
		return
	if _talked and not _knelt and _off() < KNEEL_AT:
		_knelt = true
		rain.call("rise_to_knees")
	while _pi < _path.size() and Vector2(_path[_pi].x - me.x, _path[_pi].z - me.z).length() < 0.35:
		_pi += 1
	var done := _pi >= _path.size() or Vector2(_stop_at.x - me.x, _stop_at.z - me.z).length() < 0.3 or _t > 30.0
	if done:
		_p.set("puppet_go", Vector3.ZERO)
		if not _talked:
			_talk()
			return
		if not _knelt:
			_knelt = true
			rain.call("rise_to_knees")
		_go("stand")
		return
	var d := _path[_pi] - me
	d.y = 0.0
	_p.set("puppet_go", d.normalized() * WALK_SPEED)

# Where you will stand: STOP short of him, on the side you come from, and SIDE
# to the left of his line (it sets the line, `_toward`, and your left on it).
func _stop_point(from: Vector3) -> Vector3:
	var to := from - rain.global_position
	to.y = 0.0
	to = to.normalized() if to.length() > 0.1 else Vector3.BACK
	_toward = -to
	_left = Vector3.UP.cross(_toward)
	var p := rain.global_position + to * STOP + _left * SIDE
	var nav := _p.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(nav) > 0:
		var q := NavigationServer3D.map_get_closest_point(nav, p)
		if q.distance_to(p) < 1.0:
			p = q
	return p

func _route(a: Vector3, b: Vector3) -> PackedVector3Array:
	var nav := _p.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(nav) <= 0:
		return PackedVector3Array()
	return NavigationServer3D.map_get_path(nav, a, b, true)

static func _length(from: Vector3, path: PackedVector3Array) -> float:
	var l := 0.0
	var at := from
	for q in path:
		l += at.distance_to(q)
		at = q
	return l

func _head() -> Vector3:
	return rain.call("_head_c")

func _heart() -> Vector3:
	return rain.call("heart_at")

# Where the eyes go to look at `p` with him off to the right of centre: turned
# `k` of LOOK_SIDE to the left of it (an angle, so he holds his place on the
# screen however close you are drawn; as a distance he slid off the edge).
func _eyes_on(p: Vector3, k: float) -> Vector3:
	var eye := _cam.global_position
	return p + _left * Vector2(p.x - eye.x, p.z - eye.z).length() * tan(LOOK_SIDE * k)

# The arm held up at ARM_HOLD, the forearm (and the blade under it) laid on the
# knot in his chest, the fist turned FIST_ROLL.
func _aimed_hold() -> Transform3D:
	var hc := _view.global_transform.affine_inverse() * _heart()
	var b := Basis.looking_at((hc - ARM_HOLD).normalized(), Vector3.UP) * Basis(Vector3.FORWARD, FIST_ROLL)
	return Transform3D(b, ARM_HOLD)

# ---- the arm, and the blade out of it ----

# A gloved right fist at the end of its forearm (hands.gd, as the guns' are),
# built in its own frame: the forearm runs back toward you down +Z, the fist
# palm down at the origin, the fingers curled under. Then the blade, in the
# underside of the wrist.
func _build_arm() -> void:
	_arm = Node3D.new()
	_arm.position = ARM_LOW
	_arm.rotation = ARM_LOW_R
	_view.add_child(_arm)
	# the grip's frame: its Y across the knuckles (index to little finger, right
	# to left in the arm's space), the fingers closing round it from the back of
	# the hand (its +X, up) over the front and under
	var gf := Node3D.new()
	gf.transform = Transform3D(Basis(Vector3(0.0, 1.0, 0.0), Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 0.0, 1.0)), Vector3.ZERO)
	_arm.add_child(gf)
	var h := Hands.new("ending_fist")
	var hd := Vector2(0.012, 0.014)
	var hk := 0.011
	var mcp: Array = []
	var sk := Vector3.ZERO
	for f in [[0.034, 0.0128, 0.004, [0.05, 0.033, 0.026]], [0.011, 0.0134, 0.004, [0.054, 0.035, 0.028]],
			[-0.012, 0.0128, 0.006, [0.05, 0.033, 0.026]], [-0.033, 0.0112, 0.01, [0.042, 0.028, 0.023]]]:
		mcp.append(h.wrap_finger(gf, f[0], f[1], f[2], f[3], 1.0, Vector2.ZERO, hd, hk))
		sk += mcp[mcp.size() - 1] / 4.0
	var wrist := h.hand_body(gf, mcp, Vector3.RIGHT, Vector3.BACK, Vector3(-0.04, 0.0, 0.0), Vector3(-0.15, 0.0, 1.0))
	h.thumb(gf, [sk.lerp(wrist, 0.55) + Vector3(-0.02, 0.012, 0.0), Vector3(-0.024, 0.05, 0.02), Vector3(-0.034, 0.046, -0.006),
		Vector3(-0.036, 0.03, -0.026), Vector3(-0.031, 0.012, -0.034)], 0.0132, Vector3(-1.0, 0.0, -0.4).normalized())
	# the blade: double-edged, flat to the floor, a diamond in section; and the
	# light round it, both cut off at the slit so it comes out of the arm
	_blade = Node3D.new()
	_arm.add_child(_blade)
	var core := ShaderMaterial.new()
	core.shader = Shader.new()
	core.shader.code = BLADE_SHADER
	var halo := ShaderMaterial.new()
	halo.shader = Shader.new()
	halo.shader.code = HALO_SHADER
	for m in [core, halo]:
		(m as ShaderMaterial).set_shader_parameter("col", BLADE_COL)
		_blade_mats.append(m)
	var bm := MeshInstance3D.new()
	Build.props(bm, {mesh = _blade_mesh(), material_override = core, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	_blade.add_child(bm)
	var hm := MeshInstance3D.new()
	Build.props(hm, {mesh = _halo_mesh(), material_override = halo, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	_blade.add_child(hm)
	_blade_light = OmniLight3D.new()
	Build.props(_blade_light, {light_color = BLADE_COL.lightened(0.2), omni_range = 3.2, light_energy = 0.0, shadow_enabled = false,
		position = Vector3(0.0, 0.0, -BLADE_LEN * 0.5)})
	_blade.add_child(_blade_light)
	_out = 0.0
	_place_blade()

# The blade out by `_out`: slid forward from inside the forearm, and nothing of
# it shown behind the slit.
func _place_blade() -> void:
	var z := lerpf(SLIT + BLADE_LEN + 0.02, SLIT + 0.03, _out)
	_blade.position = Vector3(0.0, BLADE_Y, z)
	for m in _blade_mats:
		(m as ShaderMaterial).set_shader_parameter("cut", SLIT - z)
		(m as ShaderMaterial).set_shader_parameter("power", 0.6 + 0.6 * _out)
	_blade_light.light_energy = 2.2 * _out
	_blade_light.position.z = -BLADE_LEN * (0.15 + 0.5 * _out)

static func _blade_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# a diamond section (edge, spine top, edge, spine under) from the base (z 0)
	# to the point (z -BLADE_LEN): widest a little way up, a long taper
	var rows := [[0.0, 0.019, 0.006], [-0.06, 0.022, 0.006], [-0.3, 0.017, 0.005], [-0.48, 0.009, 0.0035], [-BLADE_LEN, 0.0, 0.0]]
	var ring: Array = []
	for r: Array in rows:
		var z: float = r[0]
		var w: float = r[1]
		var th: float = r[2]
		ring.append([Vector3(w, 0.0, z), Vector3(0.0, th, z), Vector3(-w, 0.0, z), Vector3(0.0, -th, z)])
	for i in rows.size() - 1:
		for k in 4:
			var a: Vector3 = ring[i][k]
			var b: Vector3 = ring[i][(k + 1) % 4]
			var c: Vector3 = ring[i + 1][k]
			var d: Vector3 = ring[i + 1][(k + 1) % 4]
			var n := (b - a).cross(c - a).normalized()
			for v in [a, b, c, b, d, c]:
				st.set_normal(n)
				st.add_vertex(v)
	return st.commit()

static func _halo_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.07
	var z0 := 0.02
	var z1 := -BLADE_LEN - 0.06
	var q := [[Vector3(-w, 0.0, z0), Vector2(0.0, 0.0)], [Vector3(w, 0.0, z0), Vector2(1.0, 0.0)],
		[Vector3(-w, 0.0, z1), Vector2(0.0, 1.0)], [Vector3(w, 0.0, z1), Vector2(1.0, 1.0)]]
	for i in [0, 1, 2, 1, 3, 2]:
		st.set_normal(Vector3.UP)
		st.set_uv(q[i][1])
		st.add_vertex(q[i][0])
	return st.commit()

# The arm as it is driven in: from the shoulder at the knot in his chest, the
# point of the blade a hand's breadth past it, from where the eye will be once
# the step in (`shift`, in the world) is taken.
func _stab_xf(shift := Vector3.ZERO) -> Transform3D:
	var hc := _view.global_transform.translated(shift).affine_inverse() * _heart()
	var dir := (hc - SHOULDER).normalized()
	var reach := BLADE_LEN - SLIT - 0.03            # (the point, from the fist, with the blade out)
	var at := hc - dir * (reach - 0.14)
	var b := Basis.looking_at(dir, Vector3.UP)
	b = b * Basis(Vector3.FORWARD, FIST_ROLL)        # (the fist keeps its turn)
	return Transform3D(b, at - b * Vector3(0.0, BLADE_Y, 0.0))

# ---- it goes in, and the two of you bleed into the light ----

func _strike() -> void:
	rain.call("impale")
	_p.call("add_shake", 0.22)
	Sfx.play_2d(self, "stab", 4.0, 1.0)
	var scene := get_tree().current_scene
	var heart := _heart()
	Fx.blood(scene, heart, (heart - _cam.global_position).normalized(), 2.2, [], false)
	_white.color.a = 0.22
	create_tween().tween_property(_white, "color:a", 0.0, 0.35)
	_in_world = _view.global_transform * _stab
	_dig_dir = (_in_world.basis * Vector3.FORWARD).normalized()
	_me_from = _p.global_position
	_him_from = rain.global_position
	_heart_from = _heart()
	_ride = Vector3.ZERO
	# the light that is coming: a glow in the wound, and a light that grows
	_glow_mat = Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		blend_mode = BaseMaterial3D.BLEND_MODE_ADD, billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED,
		billboard_keep_scale = true, albedo_texture = Fx._glow_tex(), albedo_color = Color(0.75, 0.9, 1.0, 0.0),
		no_depth_test = true, cull_mode = BaseMaterial3D.CULL_DISABLED,
	})
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE
	_glow = MeshInstance3D.new()
	Build.props(_glow, {mesh = qm, material_override = _glow_mat, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	scene.add_child(_glow)
	_light = OmniLight3D.new()
	Build.props(_light, {light_color = Color(0.8, 0.92, 1.0), omni_range = 6.0, light_energy = 1.0, shadow_enabled = false})
	scene.add_child(_light)
	Sfx.play_2d(self, "end_swell", 0.0, 1.0)

func _bleed(delta: float) -> void:
	var k := clampf(_t / BLEED, 0.0, 1.0)
	var e := k * k * (3.0 - 2.0 * k)
	# drawn together: you in, him onto it
	_p.global_position = Vector3(_me_from.x, _p.global_position.y, _me_from.z) + _toward * DRAW_IN * e
	rain.global_position = _him_from - _toward * DRAW_HIM * e
	rain.call("draw_in", k)
	_p.call("look_toward", _eyes_on(_heart().lerp(_head(), 0.6 + 0.3 * k), 1.0 + 0.15 * k), 3.0, delta)
	_p.call("add_shake", 0.004 + 0.012 * k)
	_p.set("puppet_roll", lerpf(ROLL_THRUST, ROLL_BLEED, e))
	# the arm stays in him whichever way your eyes go: it drives on a little
	# deeper as it lands (DIG), then is carried in with you as he comes onto it
	# (so it goes in deeper still, to the elbow), shaking with him
	var dig := _dig_dir * DIG * smoothstep(0.0, DIG_TIME, _t)
	# and it is in him: as his fits throw his chest about, they throw your arm
	# with it (RIDE of how his heart moves in him, not of him coming onto it)
	var shook := (_heart() - _heart_from) - (rain.global_position - _him_from)
	_ride = _ride.lerp(shook * RIDE, 1.0 - exp(-RIDE_RATE * delta))
	_arm.global_transform = Transform3D(_in_world.basis, _in_world.origin + (_p.global_position - _me_from) + dig + _ride)
	_arm.global_position += Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * (0.004 + 0.01 * k)
	# bleeding, both of you, faster and faster
	_blood_t -= delta
	if _blood_t <= 0.0:
		_blood_t = lerpf(0.3, 0.1, k)
		var scene := get_tree().current_scene
		var heart := _heart()
		var side := _cam.global_basis.x * randf_range(-1.0, 1.0)
		Fx.blood(scene, heart + side * 0.15, (_cam.global_position - heart).normalized() + side * 0.6 + Vector3.UP * 0.3, 1.0 + 1.2 * k, [], false)
		var wrist := _arm.global_transform * Vector3(0.0, -0.02, 0.12)
		Fx.blood(scene, wrist, Vector3(randf_range(-0.4, 0.4), -1.0, randf_range(-0.4, 0.4)), 0.8 + 1.0 * k, [], false)
	# two hearts, yours and what is in him, racing
	_beat_me -= delta
	if _beat_me <= 0.0:
		_beat_me = lerpf(0.85, 0.2, k)
		Sfx.play_2d(self, "heartbeat", -1.0 + 4.0 * k, 0.9)
		_red.modulate.a = 0.35 + 0.6 * k
	_beat_him -= delta
	if _beat_him <= 0.0:
		_beat_him = lerpf(0.7, 0.18, k)
		Sfx.play_2d(self, "heartbeat", -5.0 + 4.0 * k, 1.32)
	_red.modulate.a = move_toward(_red.modulate.a, 0.2 + 0.45 * k, delta * 1.5)
	# the light, coming up out of the wound and over everything
	var heart := _heart()
	_glow.global_position = heart
	_glow.scale = Vector3.ONE * (0.4 + 11.0 * k * k * k)
	_glow_mat.albedo_color = Color(lerpf(0.75, 1.0, k), lerpf(0.9, 1.0, k), 1.0, clampf(0.3 + k, 0.0, 1.0))
	_light.global_position = heart + (_cam.global_position - heart) * 0.3
	_light.light_energy = 1.0 + 40.0 * k * k
	_light.omni_range = 4.0 + 22.0 * k
	(_blade_mats[0] as ShaderMaterial).set_shader_parameter("power", 1.2 + 2.0 * k)
	_white.color.a = smoothstep(0.5, 1.0, k)
	if k >= 1.0:
		_white.color.a = 1.0
		_red.modulate.a = 0.0
		AudioServer.set_bus_volume_db(0, -80.0)       # (at white, nothing: not the rain, not the sea)
		_go("white")
