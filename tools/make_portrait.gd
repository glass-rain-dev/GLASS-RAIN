extends SceneTree
# A boss's cutscene portrait (res://portraits/<name>.res, read by cutscene.gd
# SPEAKERS): the boss himself, rendered with nothing behind him into a 512x640
# picture with a clear background, head to thighs, facing you. Run windowed:
#   $G --path . --resolution 1280x720 --script res://tools/make_portrait.gd
# BOSS=rain (on the Shoreline; his old portrait was the body he had before he was
# redrawn, 2026-11-15/16: POSE any of rain.gd POSES, default float, LOOK=1 his head
# snapped round onto you) or BOSS=wynard (on his stage in the Auditorium, under its
# spot: POSE a state of his, default stalk, standing with the blade low (in
# guard his shield fills the picture);
# re-rendered 2026-11-21), or BOSS=daybreak (you: scripts/daybreak.gd, stood alone,
# no map, turned TURN (radians, default 0.35) toward the right of the picture,
# where whoever he talks to stands in a scene), or BOSS=magdelaine (scripts/magdelaine.gd,
# sat at her desk, no map, turned TURN (default -0.2) toward the left of the picture:
# she speaks from the right; her lamp with a soft fill, her shadow her own
# shader's; TOP default 1.57, LOW 0.37: the desk under the scene's box, her hands over it). Env PREVIEW=1 writes out/portrait_<name>.png and
# leaves the .res alone. He is put on his own render layer and shot by a camera
# in a SubViewport that sees only that layer, under its own clear environment. Its lights
# must be on that layer too: a camera's cull mask hides lights as well (RAIN's,
# made before that was known, is lit by his own heart and the ambient: RIM 0).
const W := 512
const H := 640
const LAYER := 1 << 19
var _t0 := 0
var _m: Node
var _b: Node3D
var _vp: SubViewport
var _f := 0
var _set := false

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	if _env("BOSS", "rain") in ["daybreak", "magdelaine"]:
		_m = Node3D.new()
		get_root().add_child(_m); current_scene = _m
		_b = load("res://scripts/%s.gd" % _env("BOSS", "rain")).new()
		_m.add_child(_b)
		_b.rotation.y = float(_env("TURN", "0.35" if _env("BOSS", "rain") == "daybreak" else "-0.2"))
		return
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 5 if _env("BOSS", "rain") == "wynard" else 8)
	ms.set("_stage", 24)
	ms.set("_dbg_boss", _env("BOSS", "rain"))
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _layer(n: Node) -> void:
	if n is VisualInstance3D:
		(n as VisualInstance3D).layers = LAYER
	for c in n.get_children():
		_layer(c)

func _process(_d: float) -> bool:
	if not _set:
		_set = true
		var head := Vector3.ZERO
		var top := 0.0
		var low := 0.0
		var fwd := Vector3.ZERO
		if _env("BOSS", "rain") == "daybreak":
			# a man stood easy: the arms a little off his sides and bent, his head
			# turned a little further toward whoever he is talking to, and down
			for s in [1.0, -1.0]:
				var r := "r" if s > 0.0 else "l"
				_b.call("turn", "uarm_" + r, Vector3(0.04, 0.0, s * 0.1))
				_b.call("turn", "farm_" + r, Vector3(0.32, 0.0, 0.0))
			_b.call("turn", "head", Vector3(-0.07, 0.12, 0.0))
			head = Vector3(0.0, 1.69, 0.0)
			top = float(_env("TOP", "1.9"))
			low = float(_env("LOW", "0.72"))      # (LOW=0 TOP=1.9: head to toe, to look him over)
			fwd = Vector3(0.0, 0.0, -1.0)
		elif _env("BOSS", "rain") == "magdelaine":
			head = Vector3(0.0, 1.5, 0.0)
			top = float(_env("TOP", "1.57"))
			low = float(_env("LOW", "0.37"))
			fwd = Vector3(0.0, 0.0, -1.0)
		else:
			if Time.get_ticks_msec() - _t0 < 7000:
				_set = false
				return false
			for n in get_nodes_in_group("bots"):
				var s: Script = n.get_script()
				if s != null and s.resource_path.ends_with(_env("BOSS", "rain") + ".gd"):
					_b = n
				else:
					n.queue_free()
			if _b == null:
				print("PORTRAIT no boss"); quit(); return true
			if _env("BOSS", "rain") == "wynard":
				_b.set_physics_process(false)
				_b.set("_state", _env("POSE", "stalk"))
				_b.set("velocity", Vector3.ZERO)
				fwd = -_b.global_transform.basis.z
				fwd.y = 0.0
				fwd = fwd.normalized()
				var hd: Node3D = _b.get("_head")
				var torso: Node3D = _b.get("_torso")
				# (his head turns to you: stand you where the camera will be)
				var p := get_first_node_in_group("player") as Node3D
				if p != null:
					p.set_physics_process(false)
					p.global_position = _b.global_position + fwd * 6.0
				for k in 180:
					_b.call("_animate", 1.0 / 60.0)
				head = hd.global_position + Vector3(0.0, 0.17, 0.0)
				top = head.y + 0.4
				low = torso.global_position.y - 0.62
			else:
				_b.set_physics_process(false)
				_b.set_process(false)
				_b.call("_ghost", false)
				_b.set("_st", "drift")
				_b.set("_face_lock", false)
				_b.call("_set_pose", _env("POSE", "float"))
				if _env("LOOK", "") != "":
					_b.set("_look", 9)
				for k in 3:
					_b.call("_redraw")
				head = _b.call("_head_c")
				var chest: Vector3 = _b.call("_chest_c")
				var yaw: float = _b.get("_yaw")
				fwd = Vector3(-sin(yaw), 0.0, -cos(yaw))
				top = head.y + 0.35                         # (over his crown)
				low = chest.y - (head.y - chest.y) * 2.1    # (about his thighs)
		_layer(_b)
		# the picture: its own viewport, sharing the map's world (and so its
		# light), but seeing only him, over nothing
		_vp = SubViewport.new()
		# Resolve the slivers of light on her fingers and the piping of her coat.
		var scale := 3 if _env("BOSS", "rain") == "magdelaine" else 1
		Build_props(_vp, {size = Vector2i(W, H) * scale, transparent_bg = true, render_target_update_mode = SubViewport.UPDATE_ALWAYS})
		get_root().add_child(_vp)
		var env := Environment.new()
		Build_props(env, {
			background_mode = Environment.BG_CLEAR_COLOR, ambient_light_source = Environment.AMBIENT_SOURCE_COLOR,
			ambient_light_color = Color(0.55, 0.6, 0.72), ambient_light_energy = float(_env("AMB", {"daybreak": "0.35", "magdelaine": "0.2"}.get(_env("BOSS", "rain"), "0.7"))),
			tonemap_mode = Environment.TONE_MAPPER_ACES, tonemap_exposure = float(_env("EXPO", "1.1")),
			glow_enabled = _env("BOSS", "rain") in ["daybreak", "magdelaine"], glow_intensity = 0.35, glow_hdr_threshold = 1.0,
			glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE,
		})
		var cam := Camera3D.new()
		Build_props(cam, {fov = 30.0, cull_mask = LAYER, environment = env})
		_vp.add_child(cam)
		var mid := Vector3(head.x, (top + low) * 0.5, head.z)
		var span := top - low
		var dist := span * 0.5 / tan(deg_to_rad(15.0)) * float(_env("ZOOM", "1.3" if _env("BOSS", "rain") == "wynard" else "1.0"))
		cam.global_position = mid + fwd * dist
		if _env("BOSS", "rain") == "magdelaine":
			cam.global_position.y += 0.205   # see over her folded hands to the cuffs
		cam.look_at(mid, Vector3.UP)
		cam.current = true
		# a key light from before him, high and to his right (KEY: on for Wynard,
		# whose black plate is nothing under the room's light alone)
		var key_e := float(_env("KEY", {"wynard": "1.6", "daybreak": "0.9", "magdelaine": "0.63"}.get(_env("BOSS", "rain"), "0.0")))
		if key_e > 0.0:
			var key := DirectionalLight3D.new()
			Build_props(key, {light_color = Color(1.0, 0.9, 0.78), light_energy = key_e, light_cull_mask = LAYER, layers = LAYER})
			_m.add_child(key)
			var side := fwd.cross(Vector3.UP)
			key.look_at_from_position(Vector3.ZERO, -fwd * 2.0 + side * 1.2 + Vector3(0.0, -1.4, 0.0), Vector3.UP)
		# a cold rim from behind him, so the char reads against nothing
		var rim := DirectionalLight3D.new()
		Build_props(rim, {light_color = Color(0.55, 0.75, 1.0), light_energy = float(_env("RIM", {"wynard": "1.4", "daybreak": "1.8", "magdelaine": "0.0"}.get(_env("BOSS", "rain"), "0.0"))), light_cull_mask = LAYER, layers = LAYER})
		_m.add_child(rim)
		rim.look_at_from_position(Vector3.ZERO, fwd * 2.0 + Vector3(0.0, -0.6, 0.0), Vector3.UP)
		return false
	_f += 1
	if _f < 12:
		return false
	var img := _vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var name := _env("BOSS", "rain")
	if name == "magdelaine":
		img.resize(W, H, Image.INTERPOLATE_TRILINEAR)
		# her desk runs out beside the scene's box: its foot faded out, not cut off
		var h := img.get_height()
		for y in range(int(h * 0.7), h):
			var k := clampf(1.0 - (float(y) - h * 0.7) / (h * 0.22), 0.0, 1.0)
			k = k * k * (3.0 - 2.0 * k)
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				c.a *= k
				img.set_pixel(x, y, c)
	img.save_png("res://tools/probes/out/portrait_%s.png" % name)
	if _env("PREVIEW", "") == "":
		ResourceSaver.save(ImageTexture.create_from_image(img), "res://portraits/%s.res" % name)
		print("PORTRAIT wrote res://portraits/%s.res (%dx%d)" % [name, img.get_width(), img.get_height()])
	else:
		print("PORTRAIT preview out/portrait_%s.png" % name)
	quit()
	return true

# (Build.props, without the preload: a tool run before the game's own scripts)
func Build_props(o: Object, d: Dictionary) -> void:
	for k in d:
		o.set(k, d[k])
