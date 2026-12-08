extends SceneTree
# What each part of the high render quality costs the GPU (windowed: run with
# --resolution 1920x1080 --disable-vsync; env LVL default 5, CASE, HIFI default
# 1). Boots the map with its garrison cleared and you stood at the spawn, waits
# for it to settle, applies CASE (one change from the map's own settings), and
# prints the GPU's time a frame (RenderingServer's measured render time, the
# root viewport's) averaged over SECS (default 3), uncapped. CASEs: base (main.gd's
# own set: lean since 2026-11-21), no_sdfgi, sdfgi_half, sdfgi_c2, no_ssil,
# no_ssr, ssao_high_half, fog_128, fog_64, msaa_off, fsr2, fsr2_70, shadow4k,
# omni_dp, omni_off, voxelgi. To measure the full set the lean one came from:
# BOTS=1 keeps the garrison (STG its stage, default 0), to weigh the soldiers.
# HF_CASC=4 HF_SSIL=1 HF_SSR=1. TORCH=1 with your flashlight on. SHOT=1 saves the frame to out/gpucost_L<LVL>_h<HIFI>_<CASE>.png.
var _t0 := 0
var _m: Node
var _phase := 0
var _sum := 0.0
var _n := 0
var _cpu := 0.0

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	if OS.get_environment("HIFI") == "":
		OS.set_environment("HIFI", "1")
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "5")))
	ms.set("_stage", int(_env("STG", "0")))
	ms.set("_dbg_boss", "none")
	ms.set("_torch_lit", OS.get_environment("TORCH") == "1")   # (TORCH=1: the flashlight on)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _apply(c: String) -> void:
	var RS := RenderingServer
	var we: WorldEnvironment = _m.get("_world_env")
	var env: Environment = we.environment if we != null else null
	var vp := get_root()
	match c:
		"no_sdfgi": env.sdfgi_enabled = false
		"sdfgi_half": RS.gi_set_use_half_resolution(true)
		"sdfgi_c2": env.sdfgi_cascades = 2
		"no_ssil": env.ssil_enabled = false
		"no_ssr": env.ssr_enabled = false
		"ssao_high_half": RS.environment_set_ssao_quality(RS.ENV_SSAO_QUALITY_HIGH, true, 0.5, 2, 50.0, 300.0)
		"fog_128": RS.environment_set_volumetric_fog_volume_size(128, 96)
		"fog_64": RS.environment_set_volumetric_fog_volume_size(64, 64)
		"msaa_off": vp.msaa_3d = Viewport.MSAA_DISABLED
		"fsr2", "fsr2_70":
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
			vp.scaling_3d_scale = 0.7 if c == "fsr2_70" else 0.77
		"shadow4k": RS.directional_shadow_atlas_set_size(4096, true)
		"omni_dp", "omni_off":
			for l in _m.find_children("*", "OmniLight3D", true, false):
				if c == "omni_off":
					(l as OmniLight3D).shadow_enabled = false
				else:
					(l as OmniLight3D).omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
		"voxelgi":
			# GI baked once at load over the hall instead of SDFGI (the Auditorium: x -17..17, z -24..20, 16 up)
			env.sdfgi_enabled = false
			var vg := VoxelGI.new()
			vg.size = Vector3(37.0, 18.0, 47.0)
			vg.position = Vector3(0.0, 8.0, -2.0)
			vg.subdiv = VoxelGI.SUBDIV_128
			_m.add_child(vg)
			var b0 := Time.get_ticks_msec()
			vg.bake()
			print("GPUCOST voxelgi baked in %d ms" % (Time.get_ticks_msec() - b0))

func _process(d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	var vrid := get_root().get_viewport_rid()
	match _phase:
		0:
			if t < 6.0 or get_first_node_in_group("player") == null:
				return false
			if _env("BOTS", "") != "1":
				for b in get_nodes_in_group("bots"):
					b.queue_free()
			var p := get_first_node_in_group("player") as Node3D
			p.set_physics_process(false)
			p.set("_hp", 1.0e9)              # (BOTS=1: they shoot at you while it measures)
			p.set_process_input(false)
			Engine.max_fps = 0          # (uncapped: capped, the GPU idles between frames, drops its clocks, and the times wander by a millisecond and more)
			RenderingServer.viewport_set_measure_render_time(vrid, true)
			_apply(_env("CASE", "base"))
			_phase = 1
			_t0 = Time.get_ticks_msec()
		1:
			if t < 4.0:
				return false
			_phase = 2
			_t0 = Time.get_ticks_msec()
		2:
			_sum += RenderingServer.viewport_get_measured_render_time_gpu(vrid)
			_cpu += RenderingServer.viewport_get_measured_render_time_cpu(vrid)
			_n += 1
			if t < float(_env("SECS", "3")):
				return false
			if _env("SHOT", "") == "1":
				get_root().get_texture().get_image().save_png("res://tools/probes/out/gpucost_L%s_h%s_%s.png" % [_env("LVL", "5"), _env("HIFI", "1"), _env("CASE", "base")])
			var shot := get_root().get_texture().get_image()
			shot.resize(64, 36)
			var luma := 0.0
			for y in 36:
				for x in 64:
					luma += shot.get_pixel(x, y).get_luminance() / (64.0 * 36.0)
			var lit := 0
			for l in _m.find_children("*", "Light3D", true, false):
				if (l as Light3D).shadow_enabled and not (l is DirectionalLight3D):
					lit += 1
			print("GPUCOST L%s hifi %s %-15s gpu %.2f ms  cpu(render) %.2f ms  over %d frames, %d lamps with shadows, the picture's mean brightness %.3f" % [_env("LVL", "5"), _env("HIFI", "1"), _env("CASE", "base"), _sum / _n, _cpu / _n, _n, lit, luma])
			quit()
			return true
	return false
