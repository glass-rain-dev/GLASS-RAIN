extends SceneTree
# SUNDER's mark, photographed (windowed, --resolution 1280x720; LVL default 8):
# a rifleman (KIND=brute a brute) held AWAY m off (default 9) with 100000 HP so
# he lives, struck by a real round out of the anti-tank rifle with SUNDER held;
# then pictures as the mark goes on (out/sunder_flash.png), a second on
# (sunder_full.png), with 4 s of its 30 left (sunder_fading.png), and a crop of
# each round him stitched into out/sunder_sheet.png. Prints the mark's time.
var _t0 := 0
var _m: Node
var _p: CharacterBody3D
var _g: Node
var _b: Node3D
var _step := 0
var _t := 0.0
var _shots: Array[String] = []
var _at := Vector2.ZERO           # where he is on the screen

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "8")))
	ms.set("_stage", 3)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	ms.set("_owned", {"pistol": true, "smg": false, "rifle": false, "shotgun": false, "lmg": false, "launcher": false, "atrifle": true})
	ms.set("_saved_weapon", "atrifle")
	var up: Dictionary = ms.get("_upgrades")
	up["wu_at_heavy"] = true
	up["wu_at_sunder"] = true
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _ground(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 30, 0), p + Vector3(0, -30, 0), 1)
	var hit := get_root().get_world_3d().direct_space_state.intersect_ray(q)
	return hit["position"] if not hit.is_empty() else p

func _snap(name: String) -> void:
	var cam := get_root().get_camera_3d()
	_at = cam.unproject_position(_b.global_position + Vector3(0, 1.3, 0))
	get_root().get_texture().get_image().save_png("res://tools/probes/out/sunder_%s.png" % name)
	_shots.append(name)
	var ms: Script = load("res://scripts/main.gd")
	var marks: Dictionary = ms.get("_marks")
	print("SUNDER %s: marked %s, %.1f s left" % [name, str(_b.has_meta("at_mark")), float(marks.get(_b, 0.0))])

func _physics_process(d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	if _p == null:
		_p = get_first_node_in_group("player") as CharacterBody3D
		return false
	if t < 8.0:
		return false
	_p.set("_hp", 9999.0)
	_p.velocity = Vector3.ZERO
	_t += d
	match _step:
		0:
			for w in get_nodes_in_group("weapon"):
				if w.get("active"):
					_g = w
			for b in get_nodes_in_group("bots"):
				b.queue_free()
			var f := -_p.global_transform.basis.z
			f.y = 0.0
			f = f.normalized()
			_m.call("_spawn_bot", _ground(_p.global_position + f * float(_env("AWAY", "9"))) + Vector3(0, 0.2, 0), _env("KIND", "") == "brute")
			var all := get_nodes_in_group("bots")
			_b = all[all.size() - 1]
			_step = 1
			_t = 0.0
		1:
			if _t < 0.6:
				return false
			_b.set_physics_process(false)
			_b.set("_hp", 100000.0)
			_b.set("_hp_max", 100000.0)
			var cam: Camera3D = _p.get("_cam")
			var aim := _b.global_position + Vector3(0, 1.4, 0)
			var to := aim - cam.global_position
			_p.rotation.y = atan2(-to.x, -to.z)
			cam.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
			_step = 2
			_t = 0.0
		2:
			if _t < 0.3:
				return false
			_g.set("_aim", 1.0)
			_g.call("_fire")
			(_p.get("_hand") as Node3D).visible = false      # (the gun and the HUD out of the pictures)
			for cl in _m.find_children("*", "CanvasLayer", true, false):
				(cl as CanvasLayer).visible = false
			_step = 3
			_t = 0.0
		3:
			if _t >= 0.12:
				_snap("flash")
				_step = 4
		4:
			if _t >= 1.6:
				_snap("full")
				var ms: Script = load("res://scripts/main.gd")
				(ms.get("_marks") as Dictionary)[_b] = 4.0
				_step = 5
				_t = 0.0
		5:
			if _t >= 0.5:
				_snap("fading")
				_step = 6
		6:
			_sheet()
			quit()
			return true
	return false

# Each picture cropped round him (the middle third, doubled) side by side.
func _sheet() -> void:
	var tiles: Array[Image] = []
	for s in _shots:
		var img := Image.load_from_file(ProjectSettings.globalize_path("res://tools/probes/out/sunder_%s.png" % s))
		img.convert(Image.FORMAT_RGB8)
		var w := 300
		var h := 300
		var o := Vector2i(clampi(int(_at.x) - w / 2, 0, img.get_width() - w), clampi(int(_at.y) - h / 2, 0, img.get_height() - h))
		var crop := img.get_region(Rect2i(o, Vector2i(w, h)))
		crop.resize(w * 2, h * 2, Image.INTERPOLATE_BILINEAR)
		tiles.append(crop)
	if tiles.is_empty():
		return
	var tw := tiles[0].get_width()
	var th := tiles[0].get_height()
	var sheet := Image.create(tw * tiles.size(), th, false, Image.FORMAT_RGB8)
	for i in tiles.size():
		sheet.blit_rect(tiles[i], Rect2i(Vector2i.ZERO, tiles[i].get_size()), Vector2i(i * tw, 0))
	sheet.save_png("res://tools/probes/out/sunder_sheet.png")
	print("SUNDER sheet -> out/sunder_sheet.png")
