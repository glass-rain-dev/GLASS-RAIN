extends SceneTree
# The Bad Man's story wave as a run reaches it (headless): the Penthouse booted
# as stage 4 (wave 5) of the story, arriving by drop pod as you do from the
# shop, and every second for SECS (default 45): his state, whether he is seen
# (his body, `_lean`), waiting for the hatch or in the pod with you, where he is
# and how far from you, the pod's clock and door, the boss bar's state, whether
# the game is held and whether a scene is up (skipped with F after a second, as
# a player would). You are made unkillable. For "he never showed up". DROP=s
# throws him under the map at that second (main _boss_watch must put him back).
var _t0 := 0
var _m: Node
var _last := -1
var _skip_at := -1.0

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 6)
	ms.set("_story", true)
	ms.set("_stage", 4)
	ms.set("_dbg_boss", "auto")
	ms.set("_pod_arriving", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m

func _scene() -> Node:
	for n in get_root().find_children("*", "CanvasLayer", true, false):
		var s: Script = n.get_script()
		if s != null and s.resource_path.ends_with("cutscene.gd"):
			return n
	return null

func _process(_d: float) -> bool:
	var p := get_first_node_in_group("player") as Node3D
	if p == null:
		return false
	if _t0 == 0:
		_t0 = Time.get_ticks_msec()
	p.set("_hp", 99999.0)
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	var c := _scene()
	if c != null and _skip_at < 0.0:
		_skip_at = t + 1.0
	if c != null and t > _skip_at and _skip_at > 0.0:
		var ev := InputEventKey.new()
		ev.keycode = KEY_F
		ev.pressed = true
		root.push_input(ev)
		_skip_at = t + 1.0
	if c == null:
		_skip_at = -1.0
	var drop := float(OS.get_environment("DROP")) if OS.get_environment("DROP") != "" else -1.0
	if drop > 0.0 and t >= drop and not has_meta("dropped"):
		set_meta("dropped", true)
		for n in get_root().find_children("*", "CharacterBody3D", true, false):
			var s: Script = n.get_script()
			if s != null and s.resource_path.ends_with("badman.gd"):
				(n as Node3D).global_position = Vector3(0.0, -60.0, 0.0)
				print("BMS dropped him under the map at %.1f s" % t)
	if int(t) != _last:
		_last = int(t)
		var bm: Node3D = null
		for n in get_root().find_children("*", "CharacterBody3D", true, false):
			var s: Script = n.get_script()
			if s != null and s.resource_path.ends_with("badman.gd"):
				bm = n
		var pod: Node = _m.get("_pod_node")
		var pod_s := "no pod"
		if pod != null and is_instance_valid(pod):
			pod_s = "pod t %.1f door %.2f" % [float(pod.get("_t")), float(pod.get("_door"))]
		if bm == null:
			print("BMS %2d s: NO BAD MAN; %s; held %s, paused %s, scene %s, boss_alive %s" % [_last, pod_s,
				str(_m.call("enemies_held")), str(paused), str(c != null), str(_m.get("_boss_alive"))])
		else:
			var lean: Node3D = bm.get("_lean")
			print("BMS %2d s: state %s, seen %s, wait %s, in pod %s, at %s, %.1f m from you; %s; held %s, paused %s, scene %s" % [_last,
				str(bm.get("_state")), str(lean.visible if lean != null else null), str(bm.get("_taunt_wait")), str(bm.get("_in_pod")),
				str(bm.global_position.snapped(Vector3(0.1, 0.1, 0.1))), bm.global_position.distance_to(p.global_position), pod_s,
				str(_m.call("enemies_held")), str(paused), str(c != null)])
	if t > float(OS.get_environment("SECS") if OS.get_environment("SECS") != "" else "45"):
		quit()
		return true
	return false
