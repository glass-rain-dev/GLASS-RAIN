extends SceneTree
# A boss's cutscene portrait (res://portraits/<name>.res, read by cutscene.gd
# SPEAKERS): the boss himself, rendered with nothing behind him into a 512x640
# picture with a clear background, head to thighs, facing you. Run windowed:
#   $G --path . --resolution 1280x720 --script res://tools/make_portrait.gd
# BOSS=badman (full grin), behemoth (the head in three-quarter view), or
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
# shader's; TOP default 1.57, LOW 0.37: the desk under the scene's box, her hands over it). BOSS=host (2026-12-17:
# THE HOST stood on the Shoreline, turned TURN default -0.25, TOP 0.8 over its
# skull and LOW 1.75 under it; Dr. Racquel's picture and MISSION's in him: the
# spots her eyes open at as she talks, `_eye_spots`, kept on it as meta "eyes",
# shown on out/portrait_host_eyes.png) or BOSS=queen (MISSION grown at the
# Plant's nest, TOP 7.95 and LOW -0.4 over her floor), or BOSS=ben (scripts/ben.gd, the
# Bad Man's joke stand-in, no map: his small smile, his grin put away). Env PREVIEW=1 writes out/portrait_<name>.png and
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
	if _env("BOSS", "rain") in ["daybreak", "magdelaine", "ben"]:
		_m = Node3D.new()
		get_root().add_child(_m); current_scene = _m
		_b = load("res://scripts/%s.gd" % _env("BOSS", "rain")).new()
		if _env("BOSS", "rain") == "ben":
			_b.call("build", _b.call("ink_white"))
		_m.add_child(_b)
		_b.rotation.y = float(_env("TURN", "0.35" if _env("BOSS", "rain") == "daybreak" else "-0.2"))
		return
	var ms: Script = load("res://scripts/main.gd")
	var who := _env("BOSS", "rain")
	ms.set("_level", {"wynard": 5, "queen": 15}.get(who, 8))
	ms.set("_stage", {"host": 19, "queen": 0}.get(who, 24))
	if who != "queen":
		ms.set("_dbg_boss", who)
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
		elif _env("BOSS", "rain") == "ben":
			# turned off you a little, all but his head, which is over to one side
			(_b.get("head") as Node3D).rotation = Vector3(0.0, 0.2, 0.15)
			(_b.get("tail") as Node3D).rotation.z = -0.15
			head = Vector3(0.0, 2.85, 0.0)
			top = float(_env("TOP", "3.4"))
			low = float(_env("LOW", "1.7"))
			fwd = Vector3(0.0, 0.0, -1.0)
		elif _env("BOSS", "rain") == "magdelaine":
			head = Vector3(0.0, 1.5, 0.0)
			top = float(_env("TOP", "1.57"))
			low = float(_env("LOW", "0.37"))
			fwd = Vector3(0.0, 0.0, -1.0)
		elif _env("BOSS", "rain") == "queen":
			# MISSION grown on her own, at the Plant's nest, you before her: the
			# garrison cleared, then held still once she is up
			if Time.get_ticks_msec() - _t0 < 3000:
				_set = false
				return false
			var p := get_first_node_in_group("player") as Node3D
			if _b == null:
				for n in get_nodes_in_group("bots"):
					n.queue_free()
				_b = CharacterBody3D.new()
				_b.set_script(load("res://scripts/hostqueen.gd"))
				_m.add_child(_b)
				_b.global_position = Vector3(-22.0, 0.0, -22.0)
				if p != null:
					p.global_position = _b.global_position + Vector3(0.0, 0.2, 9.0)
				set_meta("grown", -1)
			if p != null:
				p.set("_hp", 99999.0)
			for n in get_nodes_in_group("bots"):
				if n != _b:
					n.queue_free()
			if str(_b.get("_state")) == "grow" or Time.get_ticks_msec() - _t0 < 9000:
				_set = false
				return false
			_b.set_physics_process(false)
			_b.set_process(false)
			if p != null:
				p.set_physics_process(false)
			fwd = -_b.global_transform.basis.z
			fwd.y = 0.0
			fwd = fwd.normalized()
			head = _b.global_position + Vector3(0.0, 4.0, 0.0)
			top = _b.global_position.y + float(_env("TOP", "7.95"))     # (her crown near the top, her heart over the scene's box)
			low = _b.global_position.y + float(_env("LOW", "-0.4"))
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
			if _env("BOSS","rain")=="badman":
				_b.set_physics_process(false)
				_b.rotation=Vector3.ZERO
				_b.get("_lean").transform=Transform3D.IDENTITY
				_b.get("_lean").visible=true
				_b.set("_enraged",true)
				_b.call("_update_face",0.0)
				head=_b.get("_skull").global_position
				fwd=Vector3(0.12,0,-1).normalized()
				top=head.y+.42
				low=head.y-1.55
			elif _env("BOSS","rain")=="behemoth":
				_b.set_physics_process(false)
				_b.rotation=Vector3.ZERO
				var face:Node3D=_b.get("_head")
				face.rotation=Vector3(0.0,-.31,0.0)
				_b.get("_jaw").rotation.x=.075
				head=face.to_global(Vector3(0,.1,1.3))
				top=head.y+5.4
				low=head.y-5.4
				fwd=Vector3(0,-.12,1).normalized()
			elif _env("BOSS", "rain") == "wynard":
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
			elif _env("BOSS", "rain") == "host":
				# THE HOST stood still, a statue that breathes, turned TURN toward the
				# left of the picture (it speaks from the right), its head on you
				_b.set_physics_process(false)
				_b.set_process(false)
				_b.rotation.y = float(_env("TURN", "-0.25"))
				fwd = Vector3(0.0, 0.0, -1.0)
				var p := get_first_node_in_group("player") as Node3D
				if p != null:
					p.set_physics_process(false)
					p.global_position = _b.global_position + fwd * 9.0 + Vector3(0.0, 1.5, 0.0)
				for k: String in ["_quad", "_air", "_kneel", "_sink", "_lash", "_arch"]:
					_b.set(k, 0.0)
				_b.set("_state", "hunt")
				_b.set("_spd", 0.0)
				_b.set("_gait_w", 0.0)
				for k in 120:
					_b.call("_pose", 1.0 / 60.0)
				var sk: Transform3D = _b.call("_bone_xf", 4)     # (hostbody.gd: the skull)
				head = sk.origin
				top = head.y + float(_env("TOP", "0.8"))
				low = head.y - float(_env("LOW", "1.75"))
			else:
				_b.set_physics_process(false)
				_b.set_process(false)
				_b.call("_ghost", false)
				_b.set("_st", "drift")
				_b.get("_shroud").visible=false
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
		_vp.msaa_3d=Viewport.MSAA_4X
		var env := Environment.new()
		Build_props(env, {
			background_mode = Environment.BG_CLEAR_COLOR, ambient_light_source = Environment.AMBIENT_SOURCE_COLOR,
			ambient_light_color = Color(0.55, 0.6, 0.72), ambient_light_energy = float(_env("AMB", {"daybreak": "0.35", "magdelaine": "0.2", "host": "0.25", "queen": "0.6"}.get(_env("BOSS", "rain"), "0.7"))),
			tonemap_mode = Environment.TONE_MAPPER_ACES, tonemap_exposure = float(_env("EXPO", "0.8" if _env("BOSS", "rain") == "host" else "1.1")),
			glow_enabled = _env("BOSS", "rain") in ["daybreak", "magdelaine", "host", "queen", "ben"], glow_intensity = 0.35, glow_hdr_threshold = 1.0,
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
		var key_e := float(_env("KEY", {"wynard": "1.6", "daybreak": "0.9", "magdelaine": "0.63", "host": "1.4", "queen": "1.2"}.get(_env("BOSS", "rain"), "0.0")))
		if key_e > 0.0:
			var key := DirectionalLight3D.new()
			Build_props(key, {light_color = Color(1.0, 0.9, 0.78), light_energy = key_e, light_cull_mask = LAYER, layers = LAYER})
			_m.add_child(key)
			var side := fwd.cross(Vector3.UP)
			key.look_at_from_position(Vector3.ZERO, -fwd * 2.0 + side * 1.2 + Vector3(0.0, -1.4, 0.0), Vector3.UP)
		# a cold rim from behind him, so the char reads against nothing
		var rim := DirectionalLight3D.new()
		Build_props(rim, {light_color = Color(0.55, 0.75, 1.0), light_energy = float(_env("RIM", {"wynard": "1.4", "daybreak": "1.8", "magdelaine": "0.0", "host": "1.8", "queen": "1.0"}.get(_env("BOSS", "rain"), "0.0"))), light_cull_mask = LAYER, layers = LAYER})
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
	var tex := ImageTexture.create_from_image(img)
	if name == "host":
		# where MISSION's eyes may open as she speaks (cutscene.gd): kept on the
		# texture as "eyes", fractions of the picture
		var eyes := _eye_spots(img)
		tex.set_meta("eyes", eyes)
		var dots := img.duplicate() as Image
		for e in eyes:
			dots.fill_rect(Rect2i(int(e.x * W) - 3, int(e.y * H) - 3, 7, 7), Color(0.72, 1.0, 0.3))
		dots.save_png("res://tools/probes/out/portrait_host_eyes.png")
		print("PORTRAIT %d eye spots (out/portrait_host_eyes.png)" % eyes.size())
	if _env("PREVIEW", "") == "":
		ResourceSaver.save(tex, "res://portraits/%s.res" % name)
		print("PORTRAIT wrote res://portraits/%s.res (%dx%d)" % [name, img.get_width(), img.get_height()])
	else:
		print("PORTRAIT preview out/portrait_%s.png" % name)
	quit()
	return true

# (Build.props, without the preload: a tool run before the game's own scripts)
func Build_props(o: Object, d: Dictionary) -> void:
	for k in d:
		o.set(k, d[k])

# THE HOST's portrait: spots on her (the dark of her lacquer, her wings, not
# his pale skin), well inside the outline and over the scene's box, spread out:
# where her eyes open on him as she talks (cutscene.gd SPEAKERS "eyes").
func _eye_spots(img: Image) -> PackedVector2Array:
	var cand: Array = []
	for y in range(30, int(H * 0.76), 5):
		for x in range(16, W - 16, 5):
			var c := img.get_pixel(x, y)
			if c.a < 0.97 or c.get_luminance() > float(_env("DARK", "0.22")):
				continue
			var inside := true
			for d: Vector2i in [Vector2i(14, 0), Vector2i(-14, 0), Vector2i(0, 9), Vector2i(0, -9)]:
				var q := Vector2i(x, y) + d
				if q.x < 0 or q.y < 0 or q.x >= W or q.y >= H or img.get_pixel(q.x, q.y).a < 0.9:
					inside = false
					break
			if inside:
				cand.append(Vector2(x, y))
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for i in range(cand.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Vector2 = cand[i]
		cand[i] = cand[j]
		cand[j] = t
	var out := PackedVector2Array()
	var apart := float(_env("APART", "40"))
	for c: Vector2 in cand:
		var ok := true
		for o in out:
			if Vector2(o.x * W, o.y * H).distance_to(c) < apart:
				ok = false
				break
		if ok:
			out.append(Vector2(c.x / W, c.y / H))
		if out.size() >= 48:
			break
	return out
