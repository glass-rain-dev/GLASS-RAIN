extends Node
# The void, after the story's first run ends (2026-11-17, asked for; main.gd
# _build_void_level builds the room: a white sky, a floor that is not there,
# Daybreak with nothing in his hands).
#
# Utter whiteness, and a black rain. You are yourself again, for a moment, in
# nothing. Then a line comes up in a box, "Not how it was supposed to
# happen.", and again, and again, over and over, faster each time, while the
# rain slows, stops, hangs, and begins to go back up, faster and faster, until
# it is going up too fast to see. Then it is the title again (with ACT II on
# it: settings.gd act_two, set as THE RAIN fell, main.gd rain_felled).
#
# The rain is one MultiMesh of streaks in a box that rides round your eye,
# drawn by RAIN_SHADER from a single number, how far it has fallen (`_fall`),
# so its speed can be anything, either way, at no cost. Each streak is as long
# as the distance it covers in a twentieth of a second.

const Build = preload("res://scripts/build.gd")
const Sfx = preload("res://scripts/sfx.gd")

const LINE := "Not how it was supposed to happen."
const DROPS := 2600
const BOX := Vector3(34.0, 26.0, 34.0)
const FALL := 9.0             # its speed at first (m/s, down)
const SLOW_AT := Vector2(5.0, 13.0)     # it slows to a stop between these (s)
const HANG := 1.0             # stopped, hanging, this long
const RISE := 0.62            # then up, faster and faster: e^(RISE t)
const TEXT_AT := 3.0
const REP0 := 2.6             # the first line, typed and held (s)...
const REP_SHRINK := 0.85      # ...each after it this much quicker (so they all go by in about 20 s)
const SHOWN := 6              # lines in the box at first; past that it grows upward a line a repetition
const GROW_TOP := 40.0        # ...until its top is this far under the screen's (2026-12-15, asked for)
const END_AT := 23.0          # (s) and gone, to the title

const RAIN_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, skip_vertex_transform, depth_draw_never;
uniform float fall = 0.0;
uniform float stretch = 0.4;
uniform float width = 0.012;
uniform float alpha = 1.0;
uniform vec3 eye = vec3(0.0);
uniform vec3 box = vec3(34.0, 26.0, 34.0);
varying float near;
void vertex() {
	vec3 base = INSTANCE_CUSTOM.xyz * box;
	vec3 p;
	p.x = eye.x + mod(base.x - eye.x, box.x) - box.x * 0.5;
	p.z = eye.z + mod(base.z - eye.z, box.z) - box.z * 0.5;
	p.y = eye.y + mod(base.y - fall - eye.y, box.y) - box.y * 0.5;
	vec3 to = vec3(eye.x - p.x, 0.0, eye.z - p.z);
	near = smoothstep(1.0, 2.6, length(to));       // (a drop at your eye would be a black bar across it)
	to = length(to) > 0.001 ? normalize(to) : vec3(0.0, 0.0, 1.0);
	vec3 side = vec3(-to.z, 0.0, to.x);
	vec3 w = p + side * VERTEX.x * width * (0.7 + 0.6 * INSTANCE_CUSTOM.w) + vec3(0.0, VERTEX.y * stretch, 0.0);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
}
void fragment() {
	ALBEDO = vec3(0.02, 0.02, 0.025);
	ALPHA = alpha * near * (1.0 - smoothstep(0.35, 0.5, abs(UV.y - 0.5)) * 0.6);
}
"""

var main: Node
var _p: Node3D
var _cam: Camera3D
var _t := 0.0
var _fall := 0.0
var _mat: ShaderMaterial
var _rain: MultiMeshInstance3D
var _layer: CanvasLayer
var _white: ColorRect
var _box: PanelContainer
var _text: Label
var _lines: Array = []
var _rep := 0
var _typed := 0.0
var _hold := -1.0             # (-1: still typing the line)
var _hiss: AudioStreamPlayer
var _hiss_up: AudioStreamPlayer

func _ready() -> void:
	_p = get_tree().get_first_node_in_group("player") as Node3D
	_cam = _p.get("_cam") if _p != null else null
	# the rain
	var qm := QuadMesh.new()
	qm.size = Vector2(1.0, 1.0)
	var mm := MultiMesh.new()
	Build.props(mm, {transform_format = MultiMesh.TRANSFORM_3D, use_custom_data = true, mesh = qm})
	mm.instance_count = DROPS
	var rng := RandomNumberGenerator.new()
	rng.seed = 2511
	for i in DROPS:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	_mat = ShaderMaterial.new()
	_mat.shader = Shader.new()
	_mat.shader.code = RAIN_SHADER
	_mat.set_shader_parameter("box", BOX)
	_mat.set_shader_parameter("alpha", 0.0)
	_rain = MultiMeshInstance3D.new()
	Build.props(_rain, {multimesh = mm, material_override = _mat, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))})
	add_child(_rain)
	# the white the light left you in, lifting off the white of this
	_layer = CanvasLayer.new()
	_layer.layer = 110
	add_child(_layer)
	_white = ColorRect.new()
	Build.props(_white, {color = Color(1.0, 1.0, 1.0, 1.0), mouse_filter = Control.MOUSE_FILTER_IGNORE, anchor_right = 1.0, anchor_bottom = 1.0})
	_layer.add_child(_white)
	# the box the line comes up in (the story's own: cutscene.gd), with no one's
	# name over it
	_box = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	Build.props(sb, {
		bg_color = Color(0.03, 0.03, 0.04, 0.94), border_width_left = 5, border_width_top = 1,
		border_color = Color(0.8, 0.82, 0.86), content_margin_left = 28.0, content_margin_right = 28.0,
		content_margin_top = 16.0, content_margin_bottom = 16.0,
	})
	_box.add_theme_stylebox_override("panel", sb)
	Build.props(_box, {
		anchor_left = 0.12, anchor_right = 0.88, anchor_top = 1.0, anchor_bottom = 1.0, offset_top = -262.0,
		offset_bottom = -76.0, visible = false, mouse_filter = Control.MOUSE_FILTER_IGNORE,
	})
	_layer.add_child(_box)
	_text = Label.new()
	_text.add_theme_font_size_override("font_size", 21)
	_text.add_theme_color_override("font_color", Color(0.9, 0.91, 0.94))
	_text.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_text.clip_text = true
	_box.add_child(_text)
	# its sound: the rain's own hiss, down, and turned over, up
	_hiss = AudioStreamPlayer.new()
	Build.props(_hiss, {stream = Sfx._stream("rain"), volume_db = -80.0})
	add_child(_hiss)
	_hiss.play()
	_hiss_up = AudioStreamPlayer.new()
	Build.props(_hiss_up, {stream = Sfx._stream("rain_up"), volume_db = -80.0})
	add_child(_hiss_up)
	_hiss_up.play()

# The rain's speed at `t` (m/s, down; below zero it is going up).
static func speed(t: float) -> float:
	var up_at := SLOW_AT.y + HANG
	if t < SLOW_AT.x:
		return FALL
	if t < SLOW_AT.y:
		return FALL * (1.0 - smoothstep(SLOW_AT.x, SLOW_AT.y, t))
	if t < up_at:
		return 0.0
	return -(exp((t - up_at) * RISE) - 1.0) * 2.5

func _process(delta: float) -> void:
	_t += delta
	var v := speed(_t)
	_fall += v * delta
	var eye := _cam.global_position if _cam != null else Vector3.ZERO
	_mat.set_shader_parameter("fall", _fall)
	_mat.set_shader_parameter("eye", eye)
	_mat.set_shader_parameter("stretch", clampf(absf(v) * 0.05, 0.3, 60.0))
	_mat.set_shader_parameter("width", lerpf(0.012, 0.03, clampf(absf(v) / 300.0, 0.0, 1.0)) if v < 0.0 else 0.012)
	_mat.set_shader_parameter("alpha", clampf((_t - 0.4) / 1.6, 0.0, 1.0))
	_white.color.a = 1.0 - clampf(_t / 1.4, 0.0, 1.0)
	# its sound: falling, then up
	var fall_k := clampf(v / FALL, 0.0, 1.0)
	_hiss.volume_db = linear_to_db(maxf(fall_k * clampf(_t / 2.0, 0.0, 1.0), 0.0001)) - 15.0
	_hiss.pitch_scale = lerpf(0.4, 1.0, fall_k)
	var up_k := clampf(-v / 120.0, 0.0, 1.0)
	_hiss_up.volume_db = linear_to_db(maxf(sqrt(up_k), 0.0001)) - 6.0
	_hiss_up.pitch_scale = lerpf(0.5, 3.2, up_k)
	_type(delta)
	if _t >= END_AT:
		set_process(false)
		main.call("_return_to_menu")

# The line, over and over in the box, faster each time: the nth takes REP0 *
# REP_SHRINK^n to type and hold (a little over a third of it held), and the
# next comes under it; once one takes less than a frame, a few go by a frame.
func _type(delta: float) -> void:
	if _t < TEXT_AT:
		return
	_box.visible = true
	var budget := delta
	var guard := 0
	while budget > 0.0 and guard < 4:
		guard += 1
		var whole := REP0 * pow(REP_SHRINK, float(_rep))
		var typing := whole * 0.62
		if _hold < 0.0:
			var rate := float(LINE.length()) / typing
			var need := (float(LINE.length()) - _typed) / rate
			if budget < need:
				_typed += budget * rate
				budget = 0.0
			else:
				budget -= need
				_typed = float(LINE.length())
				_hold = whole - typing
		else:
			if budget < _hold:
				_hold -= budget
				budget = 0.0
			else:
				budget -= _hold
				_hold = -1.0
				_typed = 0.0
				_rep += 1
				_lines.append(LINE)
				if _lines.size() > 400:
					_lines.pop_front()
	var shown: Array = _lines.duplicate()
	shown.append(LINE.substr(0, int(_typed)))
	# the box grows upward a line at a time past SHOWN, as far as the screen lets it
	var lh := _text.get_theme_font("font").get_height(_text.get_theme_font_size("font_size")) + float(_text.get_theme_constant("line_spacing"))
	var room := get_viewport().get_visible_rect().size.y - 262.0 - GROW_TOP
	var most := SHOWN + maxi(0, int(room / maxf(lh, 1.0)))
	while shown.size() > most:
		shown.pop_front()
	_box.offset_top = -262.0 - lh * float(maxi(0, shown.size() - SHOWN))
	_text.text = "\n".join(shown)
