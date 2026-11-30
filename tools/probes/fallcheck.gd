extends SceneTree
# Does anyone fall out of the map? (headless; env LVL, STG default 14, SECS
# default 40, FALL: the height under which a man counts as fallen, default 5).
# Boots a wave, watches every soldier every frame, and prints how many there
# were, how many fell under FALL (with the last place each stood above it) and
# how many are left.
var _m: Node
var _t0 := 0
var _last := {}      # bot -> its last position above FALL
var _fell := {}
var _seen := 0
var _seen_set := {}

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "2")))
	ms.set("_stage", int(_env("STG", "14")))
	ms.set("_dbg_boss", "none")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _kind(b: Node) -> String:
	for k in ["is_brute", "is_runner", "is_warden", "is_signaller", "is_artillery", "is_gargoyle", "is_sentry", "is_sniper", "is_elite"]:
		if b.get(k) == true:
			return k.substr(3)
	return "rifle"

func _physics_process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	var p := get_first_node_in_group("player")
	if p != null:
		p.set("_hp", 99999.0)
	var fall := float(_env("FALL", "5"))
	for b in get_nodes_in_group("bots"):
		if not (b is Node3D) or not is_instance_valid(b):
			continue
		var y := (b as Node3D).global_position.y
		if not _seen_set.has(b):
			_seen_set[b] = true
			_seen += 1
		if y >= fall and b is CharacterBody3D and (b as CharacterBody3D).is_on_floor():
			_last[b] = str((b as Node3D).global_position.snapped(Vector3.ONE * 0.1)) + " " + _kind(b)
		elif y < fall and not _fell.has(b) and _last.has(b):
			_fell[b] = _last[b]
	if t > float(_env("SECS", "40")):
		var alive := get_nodes_in_group("bots").size()
		var where := []
		for b in _fell:
			where.append(str(_fell[b]))
		print("FALLCHECK L%s: %d seen, %d fell under %.0f m, %d left. Fell from: %s" % [_env("LVL", "2"), _seen, _fell.size(), fall, alive, ", ".join(where)])
		quit()
		return true
	return false
