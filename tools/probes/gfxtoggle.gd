extends SceneTree
# The graphics switched in play (headless; env LVL default 5): boots the map
# with the setting as STANDARD, then switches it HIGH and back as the pause
# menu does (settings.gd toggle_hifi, then main apply_graphics through the
# "game" group), and prints after each what the map's environment and lamps
# are: SDFGI, SSR, SSIL, the ambient, how many lamps throw a shadow and how
# many of those dual paraboloid, MSAA, and how many meshes it stopped throwing a
# shadow (glows, and the fittings round a lamp: main _hifi_unshadow), with the
# time the switch took. Back at STANDARD it must read as it
# did at the start. Puts the saved setting back as it found it.
const Settings = preload("res://scripts/settings.gd")
var _t0 := 0
var _m: Node
var _step := 0
var _was := false
var _first := ""

func _init() -> void:
	OS.set_environment("HIFI", "")
	Settings.load_and_apply()
	_was = Settings.hifi
	if Settings.hifi:
		Settings.toggle_hifi()
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 5)
	ms.set("_stage", 0)
	ms.set("_dbg_boss", "none")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _state() -> String:
	var we: WorldEnvironment = _m.get("_world_env")
	var e: Environment = we.environment if we != null else null
	var lamps := 0
	var dp := 0
	for l in _m.find_children("*", "Light3D", true, false):
		if (l as Light3D).shadow_enabled and not (l is DirectionalLight3D):
			lamps += 1
			if l is OmniLight3D and (l as OmniLight3D).omni_shadow_mode == OmniLight3D.SHADOW_DUAL_PARABOLOID:
				dp += 1
	var env_s := "no environment"
	if e != null:
		env_s = "sdfgi %s (%d cascades from %.2f m), ssr %s, ssil %s, ambient %.3f" % [str(e.sdfgi_enabled), e.sdfgi_cascades,
			e.sdfgi_min_cell_size, str(e.ssr_enabled), str(e.ssil_enabled), e.ambient_light_energy]
	return "%s; %d lamps with shadows (%d dual paraboloid); msaa %d" % [env_s, lamps, dp, get_root().msaa_3d]

func _process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	if t > 90.0 or not is_instance_valid(_m) or _m.get("_hifi_casters") == null:
		print("GFX gave up: main did not come up (a parse error?)")
		quit()
		return true
	if t < 4.0 + float(_step):
		return false
	match _step:
		0:
			_first = _state()
			print("GFX standard at load: %s" % _first)
			Settings.toggle_hifi()
			var t0 := Time.get_ticks_usec()
			call_group("game", "apply_graphics")
			print("GFX switching HIGH took %.1f ms, %d meshes stopped throwing a shadow" % [float(Time.get_ticks_usec() - t0) / 1000.0, (_m.get("_hifi_casters") as Array).size()])
		1:
			print("GFX switched HIGH:    %s" % _state())
			Settings.toggle_hifi()
			call_group("game", "apply_graphics")
		2:
			var s := _state()
			print("GFX switched back:    %s" % s)
			print("GFX back as it was: %s" % str(s == _first))
			if Settings.hifi != _was:
				Settings.toggle_hifi()
			quit()
			return true
	_step += 1
	return false
