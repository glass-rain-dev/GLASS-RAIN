extends SceneTree
# The Catacombs' drowned yard's rain sound by the storm (headless; env STORM,
# the run's storm state 0..4, default each in turn): boots the Catacombs at it
# and prints every rain sound playing (the storm's hiss and the yard's own
# positional loop, with their loudness). At CLOUDY (0) nothing falls and no
# rain should sound (2026-12-08).

var _states: Array = []
var _i := 0
var _t := 0.0
var _main: Node = null

func _initialize() -> void:
	var e := OS.get_environment("STORM")
	_states = [int(e)] if e != "" else [0, 1, 2, 3, 4]
	_boot()

func _boot() -> void:
	var M = load("res://scripts/main.gd")
	M._level = 1
	M._stage = 3
	M._storm = int(_states[_i])
	if _main != null:
		_main.queue_free()
	_main = load("res://main.tscn").instantiate()
	root.add_child(_main)
	current_scene = _main
	_t = 0.0

func _process(delta: float) -> bool:
	_t += delta
	if _t < 3.0:
		return false
	var out: Array = []
	var todo: Array[Node] = [_main]
	while not todo.is_empty():
		var n: Node = todo.pop_back()
		todo.append_array(n.get_children())
		if (n is AudioStreamPlayer or n is AudioStreamPlayer3D) and n.get("stream") == load("res://scripts/sfx.gd")._stream("rain"):
			out.append("%s %s at %.0f dB" % [n.get_class(), "playing" if n.get("playing") else "stopped", float(n.get("volume_db"))])
	print("YARD storm %d (state %d): %s" % [int(_states[_i]), int(_main.call("storm_level")), "none" if out.is_empty() else ", ".join(out)])
	_i += 1
	if _i >= _states.size():
		return true
	_boot()
	return false
