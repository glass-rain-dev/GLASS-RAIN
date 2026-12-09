extends SceneTree
# Every sound that starts as a new story game begins (headless): boots the title
# screen, presses STORY MODE (main._begin_run) a moment after the LOADING card
# has gone (main.gd `_warm_up`: a player can't press it sooner), and prints each
# sound effect or music track as it starts playing, with the time since the
# press; SKIP=s skips the briefing (cutscene.gd `skip_all`: no key does) that many seconds in; SECS how
# long to listen (default 12); DEPLOY=s works the pod's hatch control that many
# seconds in (down to the first map).
var _t0 := -1
var _up := -1             # when the LOADING card went
var _m: Node
var _seen := {}
var _skipped := false
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", -1)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
func _name_of(st: AudioStream) -> String:
	var S: Script = load("res://scripts/sfx.gd")
	var cache: Dictionary = S.get("_cache")
	for k in cache.keys():
		if cache[k] == st:
			return str(k)
	return "music/other (%s)" % st.resource_name if st != null else "?"
func _process(_d: float) -> bool:
	var now := Time.get_ticks_msec()
	if _t0 < 0:
		if current_scene != null and current_scene.get("_menu_loading") != null:
			_up = -1
		elif _up < 0 and current_scene != null:
			_up = now
		if _up > 0 and now > _up + 1000 and current_scene != null:
			current_scene.call("_begin_run")
			_t0 = now
			print("PRESS story mode")
		return false
	var t := float(now - _t0) / 1000.0
	var skip := float(OS.get_environment("SKIP")) if OS.get_environment("SKIP") != "" else -1.0
	if skip > 0.0 and t > skip and not _skipped:
		_skipped = true
		load("res://scripts/cutscene.gd").skip_all(self)
		print("SKIP at %.2f" % t)
	for n in get_root().find_children("*", "", true, false):
		if n is AudioStreamPlayer or n is AudioStreamPlayer3D:
			var playing: bool = n.get("playing")
			var id := n.get_instance_id()
			if playing and not _seen.has(id):
				_seen[id] = true
				var st: AudioStream = n.get("stream")
				print("SOUND %.2f s  %s  vol %.1f dB  (%s under %s)" % [t, _name_of(st), float(n.get("volume_db")), n.get_class(), n.get_parent().name if n.get_parent() != null else "-"])
	var dep := float(OS.get_environment("DEPLOY")) if OS.get_environment("DEPLOY") != "" else -1.0
	if dep > 0.0 and t > dep and not _seen.has("deployed"):
		_seen["deployed"] = true
		for p in get_root().find_children("*", "", true, false):
			if p.has_method("deploy") and p.has_method("arrive"):
				p.call("deploy")
				print("DEPLOY at %.2f" % t)
	var secs := float(OS.get_environment("SECS")) if OS.get_environment("SECS") != "" else 12.0
	return t > secs
