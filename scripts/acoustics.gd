extends Node
# A scene owns the two ambient loops and its own return for contacts. Storms
# already mix the rain under cover. Leave those, dialogue and alerts alone.
const Sfx = preload("res://scripts/sfx.gd")
const Build = preload("res://scripts/build.gd")
# Outside, inside, room size, damping, wet level, first reflection (ms).
const ROOMS := {
	0: ["trees", "vault", 0.63, 0.48, 0.21, 19.0],
	1: ["draft", "hollow", 0.52, 0.28, 0.32, 14.0],
	2: ["draft", "vault", 0.42, 0.55, 0.16, 12.0],
	3: ["works", "works", 0.29, 0.7, 0.13, 6.0],
	4: ["trees", "draft", 0.38, 0.68, 0.18, 9.0],
	5: ["draft", "vault", 0.87, 0.46, 0.3, 38.0],
	6: ["draft", "vault", 0.52, 0.68, 0.16, 16.0],
	8: ["surf", "draft", 0.57, 0.46, 0.2, 16.0],
	9: ["draft", "vault", 0.94, 0.29, 0.39, 46.0],
	10: ["marsh", "draft", 0.32, 0.55, 0.16, 9.0],
	12: ["draft", "works", 0.62, 0.38, 0.21, 18.0],
	13: ["draft", "vault", 0.58, 0.52, 0.18, 18.0],
	14: ["trees", "hollow", 0.74, 0.39, 0.33, 23.0],
	16: ["trees", "hollow", 0.46, 0.55, 0.2, 14.0],
	17: ["draft", "works", 0.73, 0.39, 0.19, 26.0],
	18: ["draft", "vault", 0.78, 0.33, 0.26, 32.0],
	15: ["works", "works", 0.76, 0.35, 0.24, 27.0],
	19: ["slum", "hollow", 0.34, 0.5, 0.19, 8.0],
}
var _level: int
var _storm: bool
var _room: Array
var _bus: StringName
var _verb := AudioEffectReverb.new()
var _outer: AudioStreamPlayer
var _inner: AudioStreamPlayer
var _timer := 0.0
var _cover := 0.0
var _target := 0.0
var _fade := 0.0

func _init(level: int, storm: bool) -> void:
	_level = level
	_storm = storm
	_room = ROOMS.get(level, ROOMS[0])
	name = "Acoustics"

func _ready() -> void:
	_bus = StringName("Environment_%d" % get_instance_id())
	var idx := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(idx, _bus)
	AudioServer.set_bus_send(idx, &"Master")
	Build.props(_verb, {room_size = _room[2], damping = _room[3], predelay_msec = _room[5], dry = 1.0, wet = 0.0})
	AudioServer.add_bus_effect(idx, _verb)
	get_parent().set_meta(&"environment_bus", _bus)
	_outer = _loop(_room[0], 0.93 + 0.02 * (_level % 7))
	if _room[0] != _room[1]:
		_inner = _loop(_room[1], 1.06 - 0.035 * (_level % 6))

func _loop(kind: String, pitch: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	Build.props(p, {stream = Sfx._stream("env_loop_" + kind), volume_db = -80.0, pitch_scale = pitch, bus = _bus})
	add_child(p)
	p.play()
	return p

func _exit_tree() -> void:
	var idx := AudioServer.get_bus_index(_bus)
	if idx > 0:
		AudioServer.remove_bus(idx)
	if get_parent() != null and get_parent().get_meta(&"environment_bus", &"") == _bus:
		get_parent().remove_meta(&"environment_bus")

func _shelter(player: Node3D) -> float:
	# The cathedral's vault and auditorium are above the normal roof test.
	if _level in [3, 5, 9]:
		return 1.0
	var p := player.global_position + Vector3.UP * 1.1
	var space := player.get_world_3d().direct_space_state
	var total := 0.0
	for d: Vector3 in [Vector3.UP, Vector3(0.54, 1.0, 0.34), Vector3(-0.54, 1.0, -0.34)]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + d * 30.0, 1))
		if not hit.is_empty():
			total += 0.5 if d == Vector3.UP else 0.25
	return total

func _physics_process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.2
		var player := get_tree().get_first_node_in_group("player") as Node3D
		if player != null:
			_target = _shelter(player)
			if _fade == 0.0:
				_cover = _target
	_cover = lerpf(_cover, _target, 1.0 - exp(-3.8 * delta))
	_fade = minf(1.0, _fade + delta * 1.4)
	_verb.wet = lerpf(0.027, float(_room[4]), _cover)
	var db := -16.0 if _level in [8, 14, 15, 16] else -19.0
	var gain := db_to_linear(db - (4.0 if _storm else 0.0)) * _fade
	var angle := _cover * PI * 0.5
	var exterior := 1.0 if _inner == null else lerpf(0.065, 1.0, cos(angle))
	_outer.volume_db = linear_to_db(maxf(0.0001, gain * exterior))
	if _inner != null:
		_inner.volume_db = linear_to_db(maxf(0.0001, gain * sin(angle)))
