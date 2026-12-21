extends SceneTree
# The hitch after a C4 charge goes off (windowed, --resolution 1280x720; LVL
# default 8, the Shoreline). Clears the garrison (MEN=n stands n riflemen round
# the blast instead), then N (default 3) times, a beat apart: sets off what
# MODE says AT (default 8) m in front of you and times every frame for the 1.5 s
# after, printing each frame over SLOW (default 20) ms with what took it: the
# frame as a whole, the scripts (process), physics, and the renderer's CPU and
# GPU time for the frame.
#  MODE c4     a real charge thrown through the G key and fired by holding it
#  MODE fx     only Fx.explosion as the charge calls it (domes, fire, smoke,
#              sparks, lights, debris, dust, scorch)
#  MODE dome   only Fx.blast_dome
#  MODE burst  Fx.explosion with no radius (no domes: one dim dome)
#  MODE sound  only the charge's two explosion sounds
#  MODE light  only the explosion's two lights
#  MODE pulp   only Fx.pulverize, a man torn apart (GIBS=n of them, default 1)
#  MODE gibs   only Fx.gibs, violent (GIBS=n)
# WATCH=s is how long it is timed after (default 1.5). CUT=decals,particles,
# chunks,lights hides those as they are made, to see what each costs. BUCKET=s
# prints instead the mean GPU and frame time over each s seconds, the half
# second before it going off first (GPU cost that builds up shows only so).
# FAR=n stands n more 11 m off (out of its reach: SHELLSHOCK's), UPG=a,b
# gives the run those upgrades (wu_c4_shock).
const Fx = preload("res://scripts/fx.gd")
const Sfx = preload("res://scripts/sfx.gd")
var _t0 := 0
var _step := 0
var _mark := 0.0
var _n := 0
var _last_us := 0
var _frames: Array = []
var _blast_at := 0.0
var _vrid: RID
var _mode := "c4"
var _ok := 0
var _idle: Array = []         # GPU times of the half second before it

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	_mode = _env("MODE", "c4")
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "8")))
	ms.set("_stage", 0)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	for u in _env("UPG", "").split(",", false):
		(ms.get("_upgrades") as Dictionary)[u] = true
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m)
	current_scene = m
	_t0 = Time.get_ticks_msec()

func _act(a: String, on: bool) -> void:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = on
	Input.parse_input_event(e)

func _ahead(p: Node3D, d: float) -> Vector3:
	var f := -p.global_basis.z
	f.y = 0.0
	return p.global_position + f.normalized() * d

func _process(_d: float) -> bool:
	var s := float(Time.get_ticks_msec() - _t0) / 1000.0
	var p := get_first_node_in_group("player") as Node3D
	if p == null:
		return false
	p.set("_hp", 99999.0)
	var now := Time.get_ticks_usec()
	var dt := float(now - _last_us) / 1000.0
	_last_us = now
	match _step:
		0:
			if s > 9.0:
				_vrid = get_root().get_viewport_rid()
				RenderingServer.viewport_set_measure_render_time(_vrid, true)
				Engine.max_fps = 0
				_step = 1
				_mark = s
		1:
			# the field cleared (or MEN riflemen stood round where it will go off)
			for b in get_nodes_in_group("bots"):
				if b.get("is_boss") != true:
					(b as Node).queue_free()
			if s - _mark > 1.0:
				var men := int(_env("MEN", "0"))
				var at := _ahead(p, float(_env("AT", "8")))
				for k in men:
					var a := TAU * float(k) / float(maxi(men, 1))
					current_scene.call("spawn_add", at + Vector3(cos(a), 0.3, sin(a)) * 2.5, "rifle")
				var far := int(_env("FAR", "0"))
				for k in far:
					var a := TAU * float(k) / float(maxi(far, 1))
					current_scene.call("spawn_add", at + Vector3(cos(a) * 11.0, 0.8, sin(a) * 11.0), "rifle")
				_step = 2
				_mark = s
		2:
			if s - _mark > 1.5:
				_idle.append(RenderingServer.viewport_get_measured_render_time_gpu(_vrid))
			if s - _mark > 2.0:
				_fire(p)
				_blast_at = s
				_frames.clear()
				_step = 3
		3:
			_cut()
			_frames.append([s - _blast_at, dt,
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
				RenderingServer.viewport_get_measured_render_time_cpu(_vrid),
				RenderingServer.viewport_get_measured_render_time_gpu(_vrid)])
			if s - _blast_at > float(_env("WATCH", "1.5")):
				_report()
				_n += 1
				if _n >= int(_env("N", "3")):
					quit()
					return true
				_step = 1
				_mark = s
	return false

func _fire(p: Node3D) -> void:
	var at := _ahead(p, float(_env("AT", "8")))
	var space := (p as Node3D).get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 5, 0), at + Vector3(0, -20, 0)))
	if not hit.is_empty():
		at = hit.position
	var pos := at + Vector3(0.0, 0.12, 0.0)
	var scene := current_scene
	match _mode:
		"c4":
			var C4 := load("res://scripts/c4.gd")
			var c: Node3D = C4.new()
			scene.add_child(c)
			c.global_position = at
			c.call("_plant", at, Vector3.UP)
			c.call("detonate")
		"fx":
			Fx.explosion(scene, pos, 2.6, Color(1.0, 0.6, 0.22), Vector3.UP, 7.5, 80.0 / 420.0)
		"burst":
			Fx.explosion(scene, pos, 2.6, Color(1.0, 0.6, 0.22), Vector3.UP)
		"dome":
			Fx.blast_dome(scene, pos, 7.5, Color(1.0, 0.6, 0.22), true, 80.0 / 420.0)
		"sound":
			Sfx.play_3d(scene, pos, "explosion", 5.0, 0.78)
			Sfx.play_3d(scene, pos, "explosion", 0.0, 0.53)
		"pulp", "gibs":
			for k in int(_env("GIBS", "1")):
				var g := pos + Vector3(float(k % 3) * 1.5 - 1.5, 1.1, float(k / 3) * 1.5)
				if _mode == "pulp":
					Fx.pulverize(scene, g, g - p.global_position, 1.2, Color(0.25, 0.25, 0.24))
				else:
					Fx.gibs(scene, g, 1.2, Color(0.25, 0.25, 0.24), true)
		"light":
			Fx._light(scene, pos + Vector3(0.0, 0.6, 0.0), Color(1.0, 0.75, 0.45), 28.6, 25.8, 0.45)
			Fx._light(scene, pos + Vector3(0.0, 0.9, 0.0), Color(1.0, 0.6, 0.22), 6.5, 14.5, 1.4)

func _cut() -> void:
	var cut := _env("CUT", "")
	if cut == "":
		return
	for c in current_scene.get_children():
		if (cut.contains("decals") and c is Decal) or (cut.contains("particles") and c is CPUParticles3D) \
				or (cut.contains("chunks") and c is Node3D and c.get("on_land") != null) or (cut.contains("lights") and c is OmniLight3D):
			(c as Node3D).visible = false

func _buckets(w: float) -> void:
	var line := ""
	var i := 0
	while i < _frames.size():
		var upto := (floorf(float(_frames[i][0]) / w) + 1.0) * w
		var g := 0.0
		var t := 0.0
		var n := 0
		while i < _frames.size() and float(_frames[i][0]) < upto:
			g += float(_frames[i][5])
			t += float(_frames[i][1])
			n += 1
			i += 1
		line += "  %.1f/%.1f" % [g / n, t / n]
	var idle := 0.0
	for v in _idle:
		idle += float(v) / _idle.size()
	_idle.clear()
	var dec := 0
	for c in current_scene.get_children():
		dec += 1 if c is Decal else 0
	print("C4LAG %s #%d gpu/frame ms: idle %.1f |%s  (%d decals)" % [_mode, _n + 1, idle, line, dec])

func _report() -> void:
	if _env("BUCKET", "") != "":
		_buckets(float(_env("BUCKET", "0.5")))
		return
	var slow := float(_env("SLOW", "20"))
	var worst := 0.0
	var tot := 0.0
	for f in _frames:
		worst = maxf(worst, float(f[1]))
		tot += float(f[1])
	print("C4LAG %s #%d: %d frames, mean %.1f ms, worst %.1f ms" % [_mode, _n + 1, _frames.size(), tot / maxf(1.0, float(_frames.size())), worst])
	for f in _frames:
		if float(f[1]) > slow:
			print("   at %.3f s: frame %.1f ms  (process %.1f, physics %.1f, render cpu %.1f, gpu %.1f)" % [f[0], f[1], f[2], f[3], f[4], f[5]])
