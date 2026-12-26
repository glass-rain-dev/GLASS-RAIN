extends Node
# ---------------------------------------------------------------------------
# What never stops in the slums (level 19): every bulb in it hangs off somebody
# else's wire, so now and then the lot of them dip, or stutter and come back,
# and a few lamps are always about to go. How wet it is, and how hard it blows,
# is set once, by the state of the storm (`weather`). In the typhoon it also
# keeps what the dead drop on top of the water, not under it, and puts the murk
# of it over your eyes when you duck in it.
# ---------------------------------------------------------------------------
const Pickup = preload("res://scripts/pickup.gd")
const Healthkit = preload("res://scripts/healthkit.gd")

const SICK := 0.2            # the share of the lamps that are failing

var _mats: Array = []
var _lamps: Array = []       # [lamp, its rest, how it fails (0: it does not), its own time]
var _t := 0.0
var _next := 9.0
var _dip := 0.0              # how long the present one has left
var _deep := 0.3             # how low it goes
var _gap := Vector2(16.0, 44.0)
var _was := 1.0
var _flood := -INF
var _murk: ColorRect

func setup(mats: Array, lamps: Array, gale: bool) -> void:
	_mats = mats
	if gale:
		_gap = Vector2(5.0, 15.0)
	var k := 0
	for l: Array in lamps:
		var h := fposmod((l[0] as Node3D).position.x * 0.731 + (l[0] as Node3D).position.z * 0.417, 1.0)
		_lamps.append([l[0], l[1], h if h < SICK * (2.0 if gale else 1.0) else 0.0, h * 40.0])
		k += 1

# The typhoon: the water stands at `y`.
func drown(y: float) -> void:
	_flood = y
	var layer := CanvasLayer.new()
	layer.layer = -1                    # (under the HUD, with the dark corners)
	add_child(layer)
	_murk = ColorRect.new()
	_murk.color = Color(0.075, 0.057, 0.036, 0.0)
	_murk.set_anchors_preset(Control.PRESET_FULL_RECT)
	_murk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_murk)
	get_parent().child_entered_tree.connect(_dropped)

func _dropped(n: Node) -> void:
	if n.get_script() == Pickup or n.get_script() == Healthkit:
		_float.call_deferred(n)

func _float(n: Node3D) -> void:
	if is_instance_valid(n) and n.is_inside_tree() and n.global_position.y < _flood - 0.2:
		n.global_position.y = _flood - 0.2

# `state`: the storm's (weather.gd), 0 dry to 4 the typhoon. `wind` which way it blows.
static func weather(mats: Array, state: int, wind: Vector3, gale: bool) -> void:
	var wet: float = [0.0, 0.45, 0.8, 1.0, 1.0][clampi(state, 0, 4)]
	var rain: float = [0.0, 0.4, 0.8, 1.0, 1.0][clampi(state, 0, 4)]
	var blow: float = [0.2, 0.3, 0.5, 0.8, 1.0][clampi(state, 0, 4)]
	for m: ShaderMaterial in mats:
		m.set_shader_parameter("wet", wet)
		m.set_shader_parameter("rain", rain)
		m.set_shader_parameter("pools", 0.5 + 0.5 * rain)
		m.set_shader_parameter("gale", blow)
		m.set_shader_parameter("wind", wind)
		if gale:
			m.set_shader_parameter("bulbs", 0.9)

func _process(delta: float) -> void:
	_t += delta
	_next -= delta
	if _next <= 0.0:
		_next = randf_range(_gap.x, _gap.y)
		_dip = randf_range(0.12, 0.9)
		_deep = randf_range(0.08, 0.55)
	var k := 1.0
	if _dip > 0.0:
		_dip -= delta
		k = _deep + (0.35 if int(_t * 23.0) % 3 == 0 else 0.0)
	if k != _was:
		_was = k
		for m: ShaderMaterial in _mats:
			m.set_shader_parameter("bulbs", k)
	for l: Array in _lamps:
		if not is_instance_valid(l[0]):
			continue
		var e := k
		if l[2] > 0.0:
			# up, a stammer, and up again; each to its own time
			var u := fposmod(_t * (0.7 + 2.0 * float(l[2])) + float(l[3]), 5.0)
			if u < 0.07 or (u > 0.16 and u < 0.21) or (u > 0.34 and u < 0.5) or (u > 3.1 and u < 3.14):
				e *= 0.05
		(l[0] as Light3D).light_energy = float(l[1]) * e
	if _murk != null:
		var cam := get_viewport().get_camera_3d()
		_murk.color.a = 0.86 * smoothstep(0.03, -0.05, cam.global_position.y - _flood) if cam != null else 0.0
