extends CanvasLayer
# REMEMBRANCE, ACT II's ult, in its first form: FORMLESS REMEMBRANCE (2026-12-24,
# asked for: it "slows time for everyone but you for approx. 5 (from your
# perspective) seconds", "a heavy drag, think mid-level sandevistan"). main.gd puts
# one in every fight of ACT II. C (action "remember") with a whole charge held.
#
# HOW TIME IS SLOWED: Engine.time_scale goes down to PACE, so everything in the
# game that runs on its own delta is slowed, bosses too, without being told; and
# what is yours takes its delta times Main.mine, which is what gives that back
# (player.gd, every gun, your pellets, grenades and charges). A new thing of the
# player's that runs on delta must take it too, and a timer of his is made with
# ignore_time_scale (create_timer's fourth argument). Both are put back whenever
# the game stops under it (paused, a scene, a card), as the map goes, as you die.
#
# THE RAIN is the exception (asked for: he "activates his own slowtime as you do,
# thus enabling you both to move freely while freezing the world around almost
# completely"): in a fight with him the world goes down to RAIN_PACE and he has
# the same gift, Main.his (rain.gd THE TWO OF YOU). What he sets off in it hangs
# where he made it and goes when time comes back.
#
# THE CHARGE: kept in Main._saved_rem, in thirds of a kill (FULL of them): KILL
# for a drowned one of yours, SLOW_KILL for one killed in here, each less as more
# of the garrison is drowned (Main.drowned_worth); one charge at
# most, and with it held a kill counts for nothing. It carries from map to map.
#
# HIM: HIM_ODDS of the time THE RAIN stands somewhere on the map while it lasts,
# looking at you, and is gone with it. Only seen: nothing can touch him, nor he
# you. Never in his own fight.

const Main = preload("res://scripts/main.gd")
const Build = preload("res://scripts/build.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Hud = preload("res://scripts/hud.gd")
const Tex = preload("res://scripts/tex.gd")
const Rain = preload("res://scripts/rain.gd")
const Wet = preload("res://scripts/rain_fx.gd")

const LAST := 5.0                 # s, yours
const PACE := 0.34                # the world's meanwhile
const RAIN_PACE := 0.015          # ...with THE RAIN in it with you
const IN := 0.22
const OUT := 0.4
const FULL := 21                  # seven of them killed at full speed: two or three uses in a longer wave, as asked for
const KILL := 3
const SLOW_KILL := 1
const HIM_ODDS := 0.2
const HIM_AT := Vector2(0.5, 1.5) # s into it that he is there
const HIM_OFF := Vector2(13.0, 34.0)

var _t := -1.0                    # into it, or -1
var _k := 0.0                     # how deep
var _pace := PACE                 # what it is going down to...
var _pace_to := PACE              # ...and what that is on its way to (he may wake in the middle of it)
var _clock := 0.0
var _ring := 1.0
var _p: Node3D
var _boss: Node3D = null          # THE RAIN, if this is his fight
var _mat: ShaderMaterial
var _pane: ColorRect
var _gauge: Control
var _gauge_layer: CanvasLayer
var _loop: AudioStreamPlayer
var _low: AudioEffectLowPassFilter
var _bus := &""
var _held: Array = []             # the loops playing as it began: [player, its bus, its pitch]
var _him: Node3D = null
var _him_t := -1.0

func _ready() -> void:
	add_to_group("remembrance")
	process_priority = 1000       # (last of all in a frame: every delta of it is then from the same clock)
	layer = 0                     # (over the world and what you hold, under the HUD)
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://scripts/remembrance.gdshader")
	_mat.set_shader_parameter("grain", Tex.masonry_grain())
	_pane = ColorRect.new()
	Build.props(_pane, {material = _mat, mouse_filter = Control.MOUSE_FILTER_IGNORE, visible = false})
	_pane.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_pane)
	_gauge_layer = CanvasLayer.new()
	_gauge_layer.layer = 20
	add_child(_gauge_layer)
	_gauge = Hud.Memory.new()
	Build.props(_gauge, {anchor_left = 0.5, anchor_right = 0.5, anchor_top = 1.0, anchor_bottom = 1.0, offset_left = -80.0,
		offset_right = 80.0, offset_top = -92.0, offset_bottom = -22.0})
	_gauge_layer.add_child(_gauge)
	_gauge.call("fill", float(Main._saved_rem) / FULL)
	# what the world is heard through while it lasts
	_bus = StringName("Slowed_%d" % get_instance_id())
	var i := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(i, _bus)
	AudioServer.set_bus_send(i, &"Master")
	_low = AudioEffectLowPassFilter.new()
	_low.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(i, _low)
	_loop = AudioStreamPlayer.new()
	_loop.volume_db = -60.0
	add_child(_loop)
	_make_him.call_deferred()

# Made as the map is, and put by: his body takes too long to build in the middle of a fight.
func _make_him() -> void:
	if get_tree().get_first_node_in_group("the_rain") != null:
		return
	_him = Rain.new()
	_him.set("actor", true)
	_him.position = Vector3(0.0, -400.0, 0.0)
	get_parent().add_child(_him)
	_him.visible = false
	_him.process_mode = Node.PROCESS_MODE_DISABLED

func _exit_tree() -> void:
	_clear_time()
	Sfx.world_bus = &""
	Sfx.world_pitch = 1.0
	var i := AudioServer.get_bus_index(_bus)
	if i > 0:
		AudioServer.remove_bus(i)

func _clear_time() -> void:
	Engine.time_scale = 1.0
	Main.mine = 1.0
	Main.his = 1.0

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_clear_time()             # (whatever is up over the game runs by the real clock)
	elif what == NOTIFICATION_UNPAUSED and _k > 0.0:
		_set_time()

# ---- the charge ----

# A drowned one, killed by you (bot.gd, mangler.gd).
func on_drowned() -> void:
	if Main._saved_rem >= FULL:
		return
	# (THE RAIN's men are all drowned, whatever the wave: in his fight each counts whole)
	var worth := 1.0 if get_tree().get_first_node_in_group("the_rain") != null else Main.drowned_worth()
	Main._saved_rem += float(SLOW_KILL if _t >= 0.0 else KILL) * worth
	if Main._saved_rem > float(FULL) - 0.01:
		Main._saved_rem = FULL
	if _t < 0.0:
		_gauge.call("fill", float(Main._saved_rem) / FULL)
	if Main._saved_rem >= FULL:
		Sfx.play_2d(self, "rem_full", -2.0)

# Filled there and then (the debug console).
func fill() -> void:
	Main._saved_rem = FULL
	_gauge.call("fill", 1.0)

func ready_now() -> bool:
	var rain := get_tree().get_first_node_in_group("the_rain")
	if rain != null and str(rain.call("in_it")) == "down":
		return false              # (struck down, between his bars: there is nothing to spend it on)
	return _t < 0.0 and _k <= 0.0 and Main._saved_rem >= FULL and not Main.enemies_held() and _p != null \
		and not bool(_p.get("puppet")) and not bool(_p.get("_dying")) and not bool(get_parent().get("_cleared"))

# ---- it ----

func _process(delta: float) -> void:
	delta *= Main.mine
	if _p == null or not is_instance_valid(_p):
		_p = get_tree().get_first_node_in_group("player") as Node3D
	if Input.is_action_just_pressed("remember"):
		if ready_now():
			begin()
		elif _t < 0.0:
			_gauge.call("refuse")
			Sfx.play_2d(self, "dry_fire", -8.0, 0.6)
	if _t < 0.0 and _k <= 0.0:
		return
	_clock += delta
	_ring = minf(_ring + delta / 0.7, 1.0)
	if _t >= 0.0:
		_t += delta
		_k = minf(_k + delta / IN, 1.0)
		_with_him()
		_pace = _pace_to * pow(_pace / _pace_to, exp(-12.0 * delta))
		_him_tick(delta)
		_gauge.call("drain", 1.0 - _t / LAST)
		if _t >= LAST:
			stop()
	else:
		_k = maxf(_k - delta / OUT, 0.0)
	_set_time()
	_show()
	if _t < 0.0 and _k <= 0.0:
		_over()

func begin() -> void:
	Main._saved_rem = 0
	_t = 0.0
	_ring = 0.0
	_boss = get_tree().get_first_node_in_group("the_rain") as Node3D
	_pace_to = PACE
	_with_him()
	_pace = _pace_to
	_pane.visible = true
	Sfx.play_2d(self, "rem_in", 2.0)
	_loop.stream = Sfx._stream("rem_loop")
	_loop.play()
	_hush_loops()
	_him_t = -1.0
	if _boss == null and _him != null and (randf() < HIM_ODDS or OS.get_environment("HIM") == "1"):
		_him_t = randf_range(HIM_AT.x, HIM_AT.y)

# Time comes back (it has run out, or you are down, or THE RAIN is).
func stop() -> void:
	if _t < 0.0:
		return
	_t = -1.0
	_him_gone()
	Sfx.play_2d(self, "rem_out", 1.0)
	_gauge.call("fill", float(Main._saved_rem) / FULL)

func _over() -> void:
	_clear_time()
	_pane.visible = false
	_loop.stop()
	Sfx.world_bus = &""
	Sfx.world_pitch = 1.0
	for h: Array in _held:
		if is_instance_valid(h[0]):
			h[0].bus = h[1]
			h[0].pitch_scale = h[2]
	_held = []

# THE RAIN's part in it: he has it too while he is about anything he is free to
# do; hung with the rest of it while what he is doing is the world's (rain.gd
# `in_it`); and struck down, it is over.
func _with_him() -> void:
	if _boss == null or not is_instance_valid(_boss):
		return
	match str(_boss.call("in_it")):
		"free", "held":
			_pace_to = RAIN_PACE
		"down":
			stop()

func _set_time() -> void:
	var e := _k * _k * (3.0 - 2.0 * _k)
	var pace := pow(_pace, e)
	Engine.time_scale = pace
	Main.mine = 1.0 / pace
	Main.his = Main.mine if _boss != null and is_instance_valid(_boss) and _pace_to == RAIN_PACE and str(_boss.call("in_it")) == "free" else 1.0

func _show() -> void:
	var size := get_viewport().get_visible_rect().size
	for p: Array in [["k", _k * _k * (3.0 - 2.0 * _k)], ["ring", 1.0 - pow(1.0 - _ring, 2.0)], ["clock", _clock], ["still", 1.0 if _pace_to == RAIN_PACE else 0.0],
			["aspect", size.x / maxf(size.y, 1.0)]]:
		_mat.set_shader_parameter(p[0], p[1])
	_low.cutoff_hz = 20000.0 * pow(0.036, _k)
	_loop.volume_db = lerpf(-50.0, -4.0, sqrt(_k))
	Sfx.world_pitch = lerpf(1.0, 0.55, _k)
	Sfx.world_bus = _bus
	for h: Array in _held:
		if is_instance_valid(h[0]) and h[3]:
			h[0].pitch_scale = float(h[2]) * lerpf(1.0, 0.74, _k)

# Everything that is sounding on and on goes down with the world: what is in it,
# the weather, the music. (Pitched down, but for the weather's: it sets its own.)
func _hush_loops() -> void:
	_over_loops()
	for kind: String in ["AudioStreamPlayer", "AudioStreamPlayer3D"]:
		for a: Node in get_parent().find_children("*", kind, true, false):
			if not a.playing or a == _loop or a.is_in_group("weapon"):
				continue
			var long: bool = a.stream != null and a.stream.get_length() > 1.8
			if kind == "AudioStreamPlayer" and not long:
				continue              # (your own hands and guns)
			_held.append([a, a.bus, a.pitch_scale, not (a.get_parent() != null and a.get_parent().is_in_group("storm"))])
			a.bus = _bus

func _over_loops() -> void:
	for h: Array in _held:
		if is_instance_valid(h[0]):
			h[0].bus = h[1]
			h[0].pitch_scale = h[2]
	_held = []

# ---- him ----

func _him_tick(_delta: float) -> void:
	if _him_t < 0.0 or _him == null or not is_instance_valid(_him):
		return
	if not _him.visible:
		if _t >= _him_t:
			var at := _him_spot()
			if at == Vector3.INF:
				_him_t = -1.0
				return
			_him.global_position = at
			_him.visible = true
			_him.process_mode = Node.PROCESS_MODE_INHERIT
			_him.call("_set_pose", ["vigil", "float", "float_c"].pick_random())
			_him.set("_flicker", 4)
			_him_face()
			Sfx.play_3d(self, at + Vector3.UP * 1.6, "rem_him", 8.0, 1.0 / Sfx.world_pitch, 18.0)
		return
	_him_face()

func _him_face() -> void:
	var to := _p.global_position - _him.global_position
	_him.set("_yaw", atan2(-to.x, -to.z))

func _him_gone() -> void:
	_him_t = -1.0
	if _him != null and is_instance_valid(_him) and _him.visible:
		Wet.burst(get_parent(), _him.global_position + Vector3.UP * 1.4, Vector3.DOWN, 1.4, 80.0)
		_him.visible = false
		_him.process_mode = Node.PROCESS_MODE_DISABLED
		_him.global_position = Vector3(0.0, -400.0, 0.0)

# Somewhere he can be seen from where you stand, off to one side of what you are
# looking at; anywhere in reach of you, if there is nowhere like it.
func _him_spot() -> Vector3:
	var nav := _p.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(nav) <= 0:
		return Vector3.INF
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position
	var fwd := -cam.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.1 else Vector3.FORWARD
	var space := _p.get_world_3d().direct_space_state
	var ex: Array[RID] = [(_p as CollisionObject3D).get_rid()]
	var other := Vector3.INF
	for i in 60:
		var a := randf_range(0.1, 0.62) * (1.0 if randf() < 0.5 else -1.0)
		var want := _p.global_position + fwd.rotated(Vector3.UP, a) * randf_range(HIM_OFF.x, HIM_OFF.y) + Vector3.UP * randf_range(-3.0, 9.0)
		var at := NavigationServer3D.map_get_closest_point(nav, want)
		var off := at - _p.global_position
		if Vector2(off.x, off.z).length() < HIM_OFF.x * 0.8:
			continue
		var q := PhysicsRayQueryParameters3D.create(eye, at + Vector3.UP * 1.7, 1)
		q.exclude = ex
		if space.intersect_ray(q).is_empty():
			if absf(fwd.signed_angle_to(Vector3(off.x, 0.0, off.z), Vector3.UP)) < 0.75:
				return at
			other = at
	return other
