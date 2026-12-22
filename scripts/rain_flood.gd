extends Node3D
# THE RAIN's flood (rain.gd, his TYPHOON stage): two hunks of the hospital stood
# up before him in a skin of water, and then all the water in the plaza behind
# him comes through at once, takes them with it, and goes at you.
#
# It runs in a lane WIDE either side of its line and does not turn; the hunks in
# it are steered a little, one to each side of you. Stood in it you are carried
# back with it (Main._surge_push, which player.gd adds to your legs as it does
# the wind). It does not reach you off the ground, or up on the statue's stone,
# the slabs or a hunk that is lying; behind any of them it is broken for you.
# At the far side it goes up the front of whatever stands there.

const Main = preload("res://scripts/main.gd")
const Build = preload("res://scripts/build.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Fx = preload("res://scripts/fx.gd")
const Tex = preload("res://scripts/tex.gd")
const Wet = preload("res://scripts/rain_fx.gd")
const Wreck = preload("res://scripts/wreck.gd")

const WIDE := 8.0
const HIGH := 1.6
const SPEED := 23.0
const BACK := 9.0                 # it rises this far behind him
const LONG := 17.0                # this much of it carries you...
const PUSH := Vector2(17.0, 6.0)  # ...at its front, and at the end of it (m/s)
const LEE := 0.3                  # behind stone, this much of that
const STEER := 4.5                # how fast the hunks in it are drawn across toward you
const APART := 1.7                # ...one this far to either side of you

var hos: Node3D
var way := Vector3.FORWARD
var _from := Vector3.ZERO
var _side := Vector3.RIGHT
var _front := 0.0
var _far := 60.0
var _t := 0.0
var _hunks: Array = []            # [wreck, across, how far along it stands, taken up]
var _mesh: MeshInstance3D
var _mat: ShaderMaterial
var _spray: CPUParticles3D
var _mist: CPUParticles3D
var _voice: AudioStreamPlayer3D
var _broke := false
var _wet := false                 # you are in it
var _ring_t := 0.0

func run(h: Node3D, at: Vector3, to: Vector3, list: Array) -> void:
	hos = h
	way = to - at
	way.y = 0.0
	way = way.normalized() if way.length() > 0.1 else Vector3.FORWARD
	_side = way.cross(Vector3.UP).normalized()
	_from = Vector3(at.x, 0.0, at.z) - way * BACK
	# it stops where the plaza does
	_far = BACK
	while _far < 90.0 and hos.on_tiles(_from + way * _far, -0.6):
		_far += 0.5
	h.add_child(self)
	for i in list.size():
		var w: Node3D = list[i]
		var rel := w.global_position - _from
		_hunks.append([w, rel.dot(_side), rel.dot(way), false])
	_hunks.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	_make()

# Stood still at `at`, only to be drawn (hospital.gd rehearse).
func pose(root: Node3D, h: Node3D, at: Vector3) -> void:
	hos = h
	_from = at
	root.add_child(self)
	set_physics_process(false)
	_make(false)
	_mat.set_shader_parameter("grow", 1.0)

func _make(heard := true) -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://scripts/rain_flood.gdshader")
	for k: Array in [["grain", Tex.masonry_grain()], ["high", HIGH], ["wide", WIDE], ["grow", 0.0], ["fierce", 0.6], ["thick", 0.85]]:
		_mat.set_shader_parameter(k[0], k[1])
	var pm := PlaneMesh.new()
	Build.props(pm, {size = Vector2(WIDE * 2.0 + 3.0, 25.0), subdivide_width = 46, subdivide_depth = 62, center_offset = Vector3(0.0, 0.0, 10.5)})
	_mesh = MeshInstance3D.new()
	Build.props(_mesh, {mesh = pm, material_override = _mat, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		custom_aabb = AABB(Vector3(-WIDE - 3.0, -1.0, -5.0), Vector3(WIDE * 2.0 + 6.0, 5.0, 30.0))})
	add_child(_mesh)
	global_transform = Transform3D(Basis(_side, Vector3.UP, -way), _from)
	# what it throws up along its lip
	_spray = CPUParticles3D.new()
	Build.props(_spray, {
		mesh = Wet.sheet(), amount = 110, lifetime = 0.62, local_coords = false, emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX,
		emission_box_extents = Vector3(WIDE - 1.0, 0.25, 0.5), direction = Vector3(0.0, 0.8, -1.0), spread = 24.0, gravity = Vector3(0.0, -15.0, 0.0),
		initial_velocity_min = 5.0, initial_velocity_max = 14.0, scale_amount_min = 0.7, scale_amount_max = 2.1, particle_flag_align_y = true,
		color = Color(Wet.FOAM, 1.0), cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, position = Vector3(0.0, HIGH * 0.75, 0.6),
	})
	_spray.color_ramp = Fx._ramp([[0.0, Color(1.0, 1.0, 1.0, 1.0)], [1.0, Color(1.0, 1.0, 1.0, 0.0)]])
	add_child(_spray)
	_mist = CPUParticles3D.new()
	Build.props(_mist, {
		mesh = Fx._sprite("boss_mist", "smoke", false), amount = 26, lifetime = 0.9, local_coords = false, emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX,
		emission_box_extents = Vector3(WIDE - 1.0, 0.3, 1.0), direction = Vector3(0.0, 1.0, -0.3), spread = 40.0, gravity = Vector3(0.0, 0.6, 0.0),
		initial_velocity_min = 1.0, initial_velocity_max = 4.0, scale_amount_min = 1.6, scale_amount_max = 3.6, angle_max = 360.0,
		color = Color(Wet.FOAM * 0.9, 0.14), cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, position = Vector3(0.0, HIGH, 0.8),
	})
	_mist.color_ramp = Fx._ramp([[0.0, Color(1.0, 1.0, 1.0, 0.0)], [0.2, Color(1.0, 1.0, 1.0, 1.0)], [1.0, Color(1.0, 1.0, 1.0, 0.0)]])
	add_child(_mist)
	if not heard:
		return
	_voice = AudioStreamPlayer3D.new()
	Build.props(_voice, {stream = Sfx._stream("rain_flood"), volume_db = 5.0, unit_size = 20.0, max_distance = 200.0, position = Vector3(0.0, 1.0, 0.0)})
	add_child(_voice)
	_voice.play()

# How high it stands `d` behind its front (the shader's, without its chop).
func _stand(d: float) -> float:
	if d < 0.8:
		return 0.0
	return HIGH * smoothstep(0.8, 2.3, d) * (exp(-maxf(d - 2.3, 0.0) / 4.6) * 0.78 + 0.22) * (1.0 - smoothstep(13.0, 21.0, d))

func _physics_process(delta: float) -> void:
	_t += delta
	_front += SPEED * delta * smoothstep(0.0, 0.35, _t + 0.08)
	var grow := smoothstep(0.0, 0.4, _t)
	if _broke:
		grow = 1.0 - clampf((_front - _far) / 24.0, 0.0, 1.0)
	_mat.set_shader_parameter("grow", grow)
	_mat.set_shader_parameter("gone", _front)
	global_position = _from + way * _front + Vector3(0.0, float(hos.get("level")) - 0.05, 0.0)
	_ring_t -= delta
	if _ring_t <= 0.0 and not _broke:
		_ring_t = 0.16
		hos.call("ripple", _from + way * _front + _side * randf_range(-WIDE, WIDE) * 0.8, 1.6)
	_carry_hunks(delta)
	_carry_you(grow)
	if not _broke and _front >= _far:
		_break_on()
	if _front > _far + 24.0:
		queue_free()

func _carry_hunks(delta: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	for h: Array in _hunks.duplicate():
		if not is_instance_valid(h[0]):
			_hunks.erase(h)
			continue
		var w: Node3D = h[0]
		if not bool(h[3]):
			if _front < float(h[2]) + 0.6:
				continue
			h[3] = true
		var want := float(h[1])
		if p != null:
			want = (p.global_position - _from).dot(_side) + (APART if h == _hunks.back() and _hunks.size() > 1 else (-APART if _hunks.size() > 1 else 0.0))
			want = clampf(want, -WIDE + 1.5, WIDE - 1.5)
		var across := (w.global_position - _from).dot(_side)
		var v := way * SPEED + _side * clampf((want - across) * 4.0, -STEER, STEER)
		if w.call("ride", v, float(hos.get("level")) + 1.35 + 0.12 * sin(_t * 9.0 + across), delta):
			_hunks.erase(h)

func _carry_you(grow: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as CharacterBody3D
	Main._surge_push = Vector3.ZERO
	if p == null or grow < 0.3:
		return
	var rel := p.global_position - _from
	var d := _front - rel.dot(way)
	var inside := d > 0.6 and d < LONG and absf(rel.dot(_side)) < WIDE
	# (off the ground, or up on something: it goes by under you)
	if not inside or p.global_position.y > float(hos.get("level")) + _stand(d) * 0.72:
		_wet = false
		return
	var push := lerpf(PUSH.x, PUSH.y, clampf(d / LONG, 0.0, 1.0)) * grow
	var chest := p.global_position + Vector3(0.0, 0.8, 0.0)
	var q := PhysicsRayQueryParameters3D.create(chest, chest - way * 4.5, 1)
	q.exclude = [p.get_rid()]
	if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		push *= LEE
	if not _wet:
		_wet = true
		p.call("add_shake", 0.16)
		Sfx.play_2d(self, "hos_thud", -4.0, 1.4)
		Wet.burst(hos, p.global_position + Vector3(0.0, 0.6, 0.0) + way * 0.8, Vector3.UP + way * 0.3, 1.0)
	Main._surge_push = way * push

# Up the front of what stands at the far side, and back.
func _break_on() -> void:
	_broke = true
	_spray.emitting = false
	_mist.emitting = false
	var on := _from + way * _far
	for i in 5:
		var at := on + _side * lerpf(-WIDE + 1.5, WIDE - 1.5, i / 4.0) + Vector3(0.0, 1.0, 0.0)
		Wet.burst(hos, at, Vector3.UP * 1.6 - way * 0.6, 2.6, 30.0)
	Sfx.play_3d(hos, on, "hos_thud", 6.0, 0.75, 24.0)
	var tw := _voice.create_tween()
	tw.tween_property(_voice, "volume_db", -40.0, 1.0)

func _exit_tree() -> void:
	Main._surge_push = Vector3.ZERO
