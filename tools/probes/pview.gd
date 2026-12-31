extends SceneTree
# One or more views of a level: env LVL, VIEWS="name:x,y,z:tx,ty,tz;..." (bots removed).
# MEN=kind:x,y,z;... stands men there (rifle, brute, runner...), held still as they first pose.
# LOOT=x,y,z drops an ammo can and a medkit side by side there, to look at.
# MARK=x,y,z,r;... lays a strike's mark (boss_fx.gd zone) r across its middle on the
# ground under each, half its time gone.
# TWEAK=a,b,... takes things out to see past them: fog, ssr, glow, ssil, ssao,
# refl, storm (the sun), omni (the lamps), matte, noemit, rain (every particle:
# the weather's rain and snow, gusts), bright (the exposure x2.2, for a storm's dark).
# STORM=n builds the map in that state of the storm; TEAR=s calls the storm up a
# state (main storm_up_live: on the Rooftops, the block torn) and waits s seconds
# before the pictures.
# CW=1 (the Causeway, LVL=10) reads every point as s,a,y: metres along the marsh
# from its south end, metres across the highway's middle, height (d1.7: that far
# over the deck there).
# FOV (default 75; the game's own is 64), WAIT ms before the first (default 3000),
# FRAMES each view is held (default 8; 24 lets the volumetric fog settle), CLEAN=1
# without the HUD and what you hold.
const OUT := "res://tools/probes/out/"
var _t0 := 0
var _phase := 0
var _cam: Camera3D
var _views: Array = []
var _i := 0
var _f := 0
var _torn := false
func _v3(s: String) -> Vector3:
	var p := s.split(",")
	if OS.get_environment("CW") == "1":
		var m: Script = load("res://scripts/main.gd")
		var y := float(p[2]) if not p[2].begins_with("d") else float(m.call("cw_deck", float(p[0]))) + float(p[2].substr(1))
		return m.call("mire_pt", float(p[0]), float(m.call("cw_off", float(p[0]))) + float(p[1]), y)
	return Vector3(float(p[0]), float(p[1]), float(p[2]))
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	for v in OS.get_environment("VIEWS").split(";"):
		var p := v.split(":")
		_views.append([p[0], _v3(p[1]), _v3(p[2])])
	ms.set("_level", int(OS.get_environment("LVL")))
	ms.set("_stage", 0)
	if OS.get_environment("STORM") != "":
		ms.set("_storm", int(OS.get_environment("STORM")))
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
	_t0 = Time.get_ticks_msec()
func _process(_d: float) -> bool:
	if _phase == 0:
		if Time.get_ticks_msec() - _t0 < (int(OS.get_environment("WAIT")) if OS.get_environment("WAIT") != "" else 3000):
			return false
		for b in get_root().get_tree().get_nodes_in_group("bots"): b.queue_free()
		for n in current_scene.find_children("*", "CharacterBody3D", true, false):
			if n.is_in_group("player"):
				n.set_physics_process(false)
				n.set_process_input(false)
		if OS.get_environment("TEAR") != "" and not _torn:
			# (the storm called up first, and the tweaks after the wait: the new
			# storm puts its own fog and rain in)
			_torn = true
			current_scene.call("storm_up_live")
			_t0 = Time.get_ticks_msec()
			_phase = 2
			return false
		var tw := OS.get_environment("TWEAK")
		for we in current_scene.find_children("*", "WorldEnvironment", true, false):
			var env: Environment = we.environment
			if tw.contains("fog"): env.fog_enabled = false; env.volumetric_fog_enabled = false
			if tw.contains("ssr"): env.ssr_enabled = false
			if tw.contains("glow"): env.glow_enabled = false
			if tw.contains("ssil"): env.ssil_enabled = false
			if tw.contains("ssao"): env.ssao_enabled = false
			if tw.contains("refl"): env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
			if tw.contains("bright"): env.tonemap_exposure *= 2.2      # (a storm's dark: to see the shapes in it)
		if tw.contains("rain"):                    # (the weather's particles hidden: rain, snow, gusts, to see past them)
			for p in current_scene.find_children("*", "GPUParticles3D", true, false): p.visible = false
			for p in current_scene.find_children("*", "CPUParticles3D", true, false): p.visible = false
		if tw.contains("storm"):
			for l in current_scene.find_children("*", "DirectionalLight3D", true, false): l.visible = false
		if tw.contains("omni"):
			for l in current_scene.find_children("*", "OmniLight3D", true, false): l.visible = false
			for l in current_scene.find_children("*", "SpotLight3D", true, false): l.visible = false
		if tw.contains("matte") or tw.contains("noemit"):
			for mi in current_scene.find_children("*", "MeshInstance3D", true, false):
				var mesh: Mesh = (mi as MeshInstance3D).mesh
				if mesh == null: continue
				for si in mesh.get_surface_count():
					var sm = mesh.surface_get_material(si)
					if sm is StandardMaterial3D and sm.emission_texture != null:
						if tw.contains("matte"):
							sm.metallic = 0.0; sm.roughness = 1.0
						if tw.contains("noemit"):
							sm.emission_enabled = false
					if sm is StandardMaterial3D and tw.contains("matte"):
						sm.metallic = 0.0; sm.roughness = 1.0
		if OS.get_environment("LOOT") != "":       # an ammo can and a medkit dropped side by side at LOOT=x,y,z
			var lp := _v3(OS.get_environment("LOOT"))
			for e: Array in [["res://scripts/pickup.gd", -0.45], ["res://scripts/healthkit.gd", 0.45]]:
				var a := Area3D.new()
				a.set_script(load(e[0]))
				current_scene.add_child(a)
				a.global_position = lp + Vector3(float(e[1]), 0.0, 0.0)
		for e in OS.get_environment("MARK").split(";", false):
			var p := e.split(",")
			var from := Vector3(float(p[0]), float(p[1]) + 1.5, float(p[2]))
			var down := (current_scene as Node3D).get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 30.0, 1))
			if not down.is_empty():
				var mk: MeshInstance3D = load("res://scripts/boss_fx.gd").zone(current_scene, down.position, float(p[3]))
				mk.mesh.surface_get_material(0).set_shader_parameter("left", 0.5)
		if OS.get_environment("MEN") != "":
			for e in OS.get_environment("MEN").split(";"):
				var p := e.split(":")
				current_scene.call("_spawn_kind", p[0], _v3(p[1]))
			for b in get_nodes_in_group("bots"):
				if not b.is_queued_for_deletion():
					create_timer(0.35).timeout.connect(b.set_physics_process.bind(false))
		if OS.get_environment("CLEAN") == "1":
			for n in get_root().find_children("*", "CanvasLayer", true, false):
				if (n as CanvasLayer).layer > 0: n.visible = false
			for n in get_nodes_in_group("player"): n.visible = false
		_cam = Camera3D.new()
		_cam.fov = float(OS.get_environment("FOV")) if OS.get_environment("FOV") != "" else 75.0
		current_scene.add_child(_cam)
		_phase = 1
		return false
	if _phase == 2:
		if Time.get_ticks_msec() - _t0 < int(float(OS.get_environment("TEAR")) * 1000.0):
			return false
		_t0 = 0
		_phase = 0
		return false
	var v: Array = _views[_i]
	_cam.global_position = v[1]
	_cam.look_at(v[2], Vector3.UP)
	_cam.current = true
	_f += 1
	if _i == 0 and _f < 8 and OS.get_environment("MEN") != "" and Time.get_ticks_msec() - _t0 < 4200:
		_f = 0                 # (till they have posed)
	if _f == 6 and OS.get_environment("FLASH") == "1":
		current_scene.call("_lightning")
	if _f < (int(OS.get_environment("FRAMES")) if OS.get_environment("FRAMES") != "" else 8):
		return false
	get_root().get_texture().get_image().save_png(OUT + "v_%s.png" % v[0])
	_i += 1
	_f = 0
	if _i >= _views.size():
		quit()
		return true
	return false
