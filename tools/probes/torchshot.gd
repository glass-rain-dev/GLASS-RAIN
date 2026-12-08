extends SceneTree
# The flashlight (player.gd _torch), windowed (--resolution 1280x720 --audio-driver
# Dummy): you stood at POS (feet) on LVL looking toward AT, the garrison cleared;
# a picture from your eye with it off and with it on, out/torch_<NAME>_off.png
# and _on.png. STORM=n, HIFI=1 as ever. It switches it with the real key (T).
# SHADOW=0 takes its shadows off, ENERGY=e tries another strength.
# Defaults: the Catacombs' west tunnel.
const OUT := "res://tools/probes/out/"
var _t0 := 0
var _phase := 0
var _f := 0
var _p: Node3D = null
var _name := ""
func _v3(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))
func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "1")))
	ms.set("_stage", 0)
	ms.set("_torch_lit", false)
	if OS.get_environment("STORM") != "":
		ms.set("_storm", int(OS.get_environment("STORM")))
	_name = _env("NAME", "L" + _env("LVL", "1"))
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
	_t0 = Time.get_ticks_msec()
func _key(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	Input.parse_input_event(e)
func _process(_d: float) -> bool:
	if _phase == 0:
		if Time.get_ticks_msec() - _t0 < 4000:
			return false
		for b in current_scene.get_tree().get_nodes_in_group("bots"):
			b.queue_free()
		_p = current_scene.get_tree().get_first_node_in_group("player") as Node3D
		var pos := _v3(_env("POS", "-51,0.2,40"))
		var at := _v3(_env("AT", "-53.5,1.7,-30"))
		_p.global_position = pos
		var cam: Camera3D = _p.get("_cam")
		var d := at - (pos + Vector3.UP * cam.position.y)
		_p.rotation.y = atan2(-d.x, -d.z)
		cam.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
		_p.set_physics_process(false)
		_p.set_process_unhandled_input(false)
		_phase = 1
		return false
	_f += 1
	if _phase == 1 and _f == 20:
		get_root().get_texture().get_image().save_png(OUT + "torch_%s_off.png" % _name)
		_p.set_physics_process(true)
		_key(KEY_T, true)
	elif _phase == 1 and _f == 21:
		_key(KEY_T, false)
	elif _phase == 1 and _f == 23:
		_p.set_physics_process(false)
		var torch: Light3D = _p.get("_torch")
		if OS.get_environment("SHADOW") == "0":
			torch.shadow_enabled = false
		if OS.get_environment("ENERGY") != "":
			torch.light_energy = float(OS.get_environment("ENERGY"))
		print("TORCH on %s, saved %s" % [str(torch.visible), str((load("res://scripts/main.gd") as Script).get("_torch_lit"))])
		if OS.get_environment("NEAR") == "1":
			# whatever throws a shadow and has the lamp inside its bounds (or within a metre)
			var at := torch.global_position
			for g in current_scene.find_children("*", "GeometryInstance3D", true, false):
				var gi := g as GeometryInstance3D
				if not gi.is_visible_in_tree() or gi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
					continue
				var box: AABB = gi.global_transform * gi.get_aabb()
				if box.grow(1.0).has_point(at):
					print("TORCH near: %s (%s) layers %d, box %s, parent %s" % [gi.name, gi.get_class(), gi.layers, str(box), str(gi.get_parent().name)])
		_phase = 2
		_f = 0
	elif _phase == 2 and _f == 20:
		get_root().get_texture().get_image().save_png(OUT + "torch_%s_on.png" % _name)
		quit()
		return true
	return false
