extends SceneTree
# BEN (ben.gd: `bendrowned`, the Bad Man's joke stand-in).
# Windowed, on a bare stage with no map, up in a second: POSES (default all of
# wait0..wait6, swim, fly, slap, slop, dunk, turn<0..100> that far through the turn,
# sick) from VIEWS (front, three, side, back, face, low, far: 12 m off at the game's
# own field of view), GRIN=0..1 how much of it is lit, HP=0..1 how much of him is
# left (his eyes), FROWN=1, MAN=1 a grey man of 2.4 m beside him for scale, MASK=1
# what his men wear, by itself, FOG=x a black fog that thick;
# out/ben_<pose>_<view>.png.
# MODE=game, headless: the word typed into the console in the middle of the Bad
# Man's fight (LVL default 6), and what is then there: the body, his bar, his
# track, his sounds, the face's clock, his men's faces and hoods; his second
# half; the word again, and the Bad Man back; BEN again, killed; and the run's
# end putting the switch off. WRONG for anything that is not as it should be.
# MODE=masks: SECS (15) of the Bad Man's fight, or his (BEN=1), and how long each
# man's mask was anywhere but on his head after it was put on him.
# MODE=fight, windowed: him in the real fight on LVL (6): hiding NEAR (5), 11 and 20 m
# before you, coming at you, striking, brought up short by your blow, and going
# down the drain; out/ben_fight_<n>.png.
# Any other probe plays the Bad Man's fight with him: env BEN=1.
const Ben = preload("res://scripts/ben.gd")

class Stand extends Node3D:
	const HIT_GAP := 0.28
	const PHASE2_PAUSE := 2.8
	const MAX_HP := 100.0
	var _hp := 100.0
	var _turn_t := 0.0
	var _frown := false
	var _state := "spawn"
	var _dead := false
	var _hit_frame := -1
	var _enraged := false
	var _gauntlet := 0
	var _charge_mult := 1.0
	var _hit_n := 0
	var _hit_t := 0.0

var _him: Stand
var _ben: Node3D
var _cam: Camera3D
var _todo: Array = []
var _f := 0
var _mode := ""

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	_mode = _env("MODE", "look")
	if _mode != "look":
		_begin_game()
		return
	var stage := Node3D.new()
	root.add_child(stage)
	current_scene = stage
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.1, 0.12)
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.glow_enabled = true
	if _env("FOG", "") != "":
		env.background_color = Color(0.0, 0.0, 0.0)
		env.fog_enabled = true
		env.fog_density = float(_env("FOG", "0.1"))
		env.fog_light_color = Color(0.005, 0.005, 0.008)
	we.environment = env
	stage.add_child(we)
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60.0, 60.0)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.2, 0.2, 0.22)
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.material = fm
	floor.mesh = pm
	stage.add_child(floor)
	if _env("MAN", "") != "":
		var m := MeshInstance3D.new()
		var c := CapsuleMesh.new()
		c.radius = 0.34
		c.height = 2.4
		m.mesh = c
		m.position = Vector3(1.5, 1.2, 0.0)
		stage.add_child(m)
	_him = Stand.new()
	stage.add_child(_him)
	var lean := Node3D.new()
	_him.add_child(lean)
	_ben = Ben.new()
	_ben.set("him", _him)
	_ben.call("build", Ben.ink_white())
	lean.add_child(_ben)
	_him.scale = Vector3.ONE * 1.18
	_him.set("_hp", 100.0 * float(_env("HP", "1")))
	if _env("MASK", "") != "":
		_him.visible = false
		var m: Node3D = Ben.mask(0.5)
		m.position = Vector3(0.0, 3.2, -0.1)
		m.scale = Vector3.ONE * 2.0
		stage.add_child(m)
	_cam = Camera3D.new()
	stage.add_child(_cam)
	_cam.current = true
	for p: String in _env("POSES", "wait0,wait1,wait2,wait3,wait4,wait5,wait6,swim,fly,slap,slop,dunk,turn40,turn60,turn85,sick").split(","):
		for v: String in _env("VIEWS", "front").split(","):
			_todo.append([p, v])

func _put(p: String) -> void:
	var lean := _ben.get_parent() as Node3D
	lean.rotation = Vector3.ZERO
	lean.position = Vector3.ZERO
	_him.set("_enraged", p == "fly")
	_him.set("_charge_mult", 1.0 if p == "fly" else 0.7)
	_him.set("_hit_t", 0.25)
	match p:
		"swim", "fly":
			_him.set("_state", "charging")
			lean.rotation.x = -0.5
		"slap", "slop", "dunk":
			_him.set("_state", "flurry")
			_him.set("_hit_n", {"slap": 1, "slop": 2, "dunk": 3}[p])
			lean.rotation.x = -0.3
		"sick":
			_him.set("_state", "stunned")
			lean.rotation.x = 0.3
			lean.position.y = -0.16
		_:
			_him.set("_state", "turning" if p.begins_with("turn") else "spawn")
			if p.begins_with("turn"):
				_him.set("_turn_t", 2.8 * (1.0 - float(p.substr(4)) / 100.0))
			else:
				_ben.set("_wait", Ben.WAITS[int(p.substr(4))])
	var over := _env("FROWN", "") != "" or (p.begins_with("turn") and int(p.substr(4)) >= 60)
	_him.set("_frown", over)
	_ben.get("skin").set_shader_parameter("glitch", 0.0)
	var lit := float(_env("GRIN", "1" if not p.begins_with("wait") else "0.5"))
	var g: Array = _ben.get("grin")
	for i in g.size():
		var row := float(Ben.GRIN[i][1])
		(g[i] as Node3D).visible = lit >= float(Ben.GRIN[i][2])
		(g[i] as Node3D).position.y = Ben.MOUTH + (-1.0 - row if over else row) * Ben.PX
	_ben.call("open_mouth", over)

func _aim(v: String) -> void:
	_cam.fov = 40.0
	var at := Vector3(0.0, 1.85, 0.0)
	var d := Vector3(0.0, 0.0, -1.0)
	var far := 5.8
	match v:
		"three": d = Vector3(0.75, 0.12, -1.0)
		"side": d = Vector3(1.0, 0.0, 0.0)
		"back": d = Vector3(0.4, 0.1, 1.0)
		"face":
			at = Vector3(0.0, 3.3, -0.1)
			far = 1.9
		"low":
			d = Vector3(0.35, -0.24, -1.0)
			far = 4.4
			at = Vector3(0.0, 2.1, 0.0)
		"far":
			far = 12.0
			_cam.fov = 64.0
	_cam.look_at_from_position(at + d.normalized() * far, at)

func _process(_d: float) -> bool:
	if _mode == "game":
		return _play()
	if _mode == "masks":
		return _watch(_d)
	if _mode == "fight":
		return _film()
	if _todo.is_empty():
		quit()
		return true
	var job: Array = _todo[0]
	if _f == 0:
		_put(job[0])
		_aim(job[1])
		_at = Time.get_ticks_msec()
	_f += 1
	if _f < 8 or Time.get_ticks_msec() - _at < 450:      # (he moves twelve times a second)
		if not str(job[0]).begins_with("turn"):
			_ben.set("_glitch", 0.0)
		return false
	var img := root.get_texture().get_image()
	img.save_png("res://tools/probes/out/ben_%s_%s.png" % [job[0], job[1]])
	print("BEN %s %s" % [job[0], job[1]])
	_todo.pop_front()
	_f = 0
	_at = 0
	return false

# ---- in the game ----

var _m: Node
var _b: Node3D
var _step := 0
var _at := 0
var _bad := 0

func _begin_game() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "6")))
	ms.set("_stage", 4)
	ms.set("_dbg_boss", "badman")
	ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	root.add_child(_m)
	current_scene = _m

func _type(line: String) -> void:
	for n in root.find_children("*", "CanvasLayer", true, false):
		if n.get_script() != null and (n.get_script() as Script).resource_path.ends_with("console.gd"):
			n.call("_run", line)
			var log: Array = n.get_script().get("_log")
			print("BEN  %s" % str(log.back()).strip_edges())
			return
	_say(false, "no console")

func _say(ok: bool, what: String) -> void:
	print("BEN %s %s" % ["  ok   " if ok else "  WRONG", what])
	if not ok:
		_bad += 1

func _is_ben(on: bool) -> void:
	var inside: Node = _b.get("_ben")
	_say((inside != null) == on, "the body is %s" % ("BEN's" if inside != null else "the Bad Man's"))
	_say(((_b.get("_smile") as Array).size() == Ben.GRIN.size()) == on, "a grin of %d steps" % (_b.get("_smile") as Array).size())
	var lbl: Label = _m.get("_boss_name_lbl")
	_say(lbl.text == ("BEN" if on else "THE BAD MAN"), "the bar says %s" % lbl.text)
	var want: int = _b.call("_track", bool(_b.get("_phase2")))
	_say(int(_m.get("_music_claim")) == want and (want in [30, 31]) == on, "track %d claimed" % int(_m.get("_music_claim")))
	_say(str(_b.call("_v", "laugh")) == ("ben_giggle" if on else "laugh"), "he laughs with %s" % str(_b.call("_v", "laugh")))

# The track sounding now (99: none).
func _tune() -> int:
	for n in root.find_children("*", "", true, false):
		if n.get_script() != null and (n.get_script() as Script).resource_path.ends_with("music.gd"):
			var pl: Variant = n.get("_player")
			if pl != null and (pl as AudioStreamPlayer).playing:
				return int(n.get("track"))
	return 99

func _men(on: bool) -> void:
	var faces := (_b.get("_masks") as Array).filter(func(x: Variant) -> bool: return is_instance_valid(x))
	var hoods := faces.filter(func(x: Node) -> bool: return x.get_child(0).get_child_count() > 0 and x.get_child(0).get_child(0).get_child_count() >= 4)
	_say(faces.size() > 0 and hoods.size() == (faces.size() if on else 0), "%d men in his face, %d in a hood" % [faces.size(), hoods.size()])
	# worn on the head, and not lying at his feet
	for x: Node3D in faces:
		var sk := x.get_parent() as Skeleton3D
		var man: Node = sk
		while man != null and not man.is_in_group("bots"):
			man = man.get_parent()
		if man == null or bool(man.get("_dead")):
			continue
		var bone := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("head"))).origin
		_say(x.global_position.distance_to(bone) < 0.3, "his face is %.2f m up, his head %.2f" % [x.global_position.y - (man as Node3D).global_position.y, bone.y - (man as Node3D).global_position.y])
	var per := 0
	if not faces.is_empty():
		for piece in (faces[0] as Node).get_child(0).get_children():
			if piece is MeshInstance3D and (piece as MeshInstance3D).material_override in (_b.get("_mask_grin") as Array):
				per += 1
	_say(per > 0, "%d pixels of grin on each" % per)

func _play() -> bool:
	var p := get_first_node_in_group("player")
	if p == null:
		return false
	p.set("_hp", 99999.0)
	if _b == null or not is_instance_valid(_b):
		_b = null
		for n in get_nodes_in_group("bots"):
			if n.get("is_boss") == true:
				_b = n
	var now := Time.get_ticks_msec()
	if _at == 0:
		_at = now
	var t := float(now - _at) / 1000.0
	match _step:
		0:
			# (his first men take a while to come in)
			if _b != null and str(_b.get("_state")) == "hiding" and (not (_b.get("_masks") as Array).is_empty() or t > 30.0):
				_is_ben(false)
				_men(false)
				_type("bendrowned")
				_is_ben(true)
				_next()
		1:
			if t > 1.5 and (_tune() == 30 or t > 25.0):
				_say(_tune() == 30, "his tune is playing, %.1f s after he was asked for" % t)
				_men(true)
				_b.call("_hurt", float(_b.get("_hp")) - float(_b.get("MAX_HP")) * 0.49)
				_say(str(_b.get("_state")) == "turning", "half his health gone: %s" % str(_b.get("_state")))
				_next()
		2:
			if bool(_b.get("_frown")) and int(_b.get("_gauntlet")) > 0:
				var g: Array = _b.get("_smile")
				_say((g[0] as Node3D).position.y > (g[5] as Node3D).position.y, "his grin turned over")
				_say(int(_m.get("_music_claim")) == Ben.TRACK_HOT, "track %d now" % int(_m.get("_music_claim")))
				_type("bendrowned 0")
				_is_ben(false)
				g = _b.get("_smile")
				_say((g[0] as Node3D).position.y > (g[9] as Node3D).position.y, "the Bad Man's comes back turned over")
				_next()
		3:
			if t > 1.0:
				_men(false)
				_type("bendrowned 1")
				_is_ben(true)
				_type("bendrowned maybe")
				_next()
		4:
			if t > 1.0:
				_b.call("_hurt", 99999.0)
				_say(bool(_b.get("_dead")), "killed")
				_next()
		5:
			if t > 2.5:
				_say(get_nodes_in_group("bots").filter(func(n: Node) -> bool: return n.get("is_boss") == true).is_empty(), "gone down the drain")
				_say((load("res://scripts/main.gd") as Script).get("_ben") == true, "still on")
				_m.call("_console_off")
				_say((load("res://scripts/main.gd") as Script).get("_ben") == false, "off with the run")
				print("BEN %s" % ("ALL OK" if _bad == 0 else "%d WRONG" % _bad))
				quit()
				return true
	if t > 40.0:
		_say(false, "stuck at step %d" % _step)
		quit()
		return true
	return false

# [what, how long after to take it]
const FILM := [["hide", 0.7], ["hide", 0.7], ["hide", 0.7], ["come", 0.2], ["strike", 0.05], ["sick", 0.9], ["drain", 0.55]]
var _shot := 0
var _from := Vector3.INF
var _way := Vector3.ZERO

func _film() -> bool:
	var p := get_first_node_in_group("player") as Node3D
	if p == null:
		return false
	p.set("_hp", 99999.0)
	for n in get_nodes_in_group("bots"):
		if n.get("is_boss") == true:
			_b = n
	var now := Time.get_ticks_msec()
	if _at == 0:
		_at = now
	if _step == 0:
		if _b != null and str(_b.get("_state")) == "hiding" and now - _at > 3000:
			# the longest clear line round you, and he on it
			var far := 0.0
			_from = p.global_position
			for k in 48:
				var d := Vector3(sin(TAU * float(k) / 48.0), 0.0, cos(TAU * float(k) / 48.0))
				var q := PhysicsRayQueryParameters3D.create(_from + Vector3.UP, _from + Vector3.UP + d * 40.0)
				q.exclude = [(p as CollisionObject3D).get_rid()]
				var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
				var clear := 40.0 if hit.is_empty() else _from.distance_to(hit.position)
				if clear > far:
					far = clear
					_way = d
			print("BEN fight: %.0f m of clear floor" % far)
			_step = 1
			_at = 0
		return false
	if _shot >= FILM.size():
		quit()
		return true
	var what: String = FILM[_shot][0]
	if _step == 1:
		p.call("force_look", _from + _way * 6.0 + Vector3.UP * 2.4)
		var off: float = [float(_env("NEAR", "5")), 11.0, 20.0, 13.0, 13.0, 3.2, 5.0][_shot]
		if what != "strike":
			_b.set("_state", "hiding")
			_b.set("_calm_t", 6.0)
			_b.global_position = _from + _way * off + Vector3.UP * 0.1
			_b.call("_model_home")
		match what:
			"come": _b.call("_begin_charge")
			"sick": _b.call("_stun")
			"drain": _b.call("_hurt", 99999.0)
		_step = 2
		_at = now
	if what == "hide":
		_b.set("_calm_t", 13.0)
	if what == "strike" and int(_b.get("_hit_n")) < 1 and now - _at < 4000:
		_at = maxi(_at, now - 3000)
		if str(_b.get("_state")) == "charging" or str(_b.get("_state")) == "flurry":
			return false
	if now - _at < int(1000.0 * float(FILM[_shot][1])):
		return false
	root.get_texture().get_image().save_png("res://tools/probes/out/ben_fight_%d.png" % _shot)
	print("BEN fight %d: %s, %s, %.1f m off" % [_shot, what, str(_b.get("_state")) if is_instance_valid(_b) else "gone", _b.global_position.distance_to(p.global_position) if is_instance_valid(_b) else 0.0])
	_shot += 1
	_step = 1
	_at = 0
	return false

# Every mask, every frame: is it on the head it was hung on?
var _off := {}
var _seen := {}

func _watch(d: float) -> bool:
	if _at == 0:
		_at = Time.get_ticks_msec()
	var p := get_first_node_in_group("player")
	if p != null:
		p.set("_hp", 99999.0)
	for n in get_nodes_in_group("bots"):
		if n.get("is_boss") == true:
			for x: Variant in n.get("_masks"):
				if not is_instance_valid(x):
					continue
				var sk := (x as Node3D).get_parent() as Skeleton3D
				var man: Node = sk
				while man != null and not man.is_in_group("bots"):
					man = man.get_parent()
				if man == null or bool(man.get("_dead")):
					continue
				var bone := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("head"))).origin
				_seen[x] = float(_seen.get(x, 0.0)) + d
				if (x as Node3D).global_position.distance_to(bone) > 0.3:
					_off[x] = float(_off.get(x, 0.0)) + d
	if Time.get_ticks_msec() - _at < int(1000.0 * float(_env("SECS", "15"))):
		return false
	for x: Variant in _seen:
		print("BEN mask on for %5.2f s, off his head for %.2f of it" % [_seen[x], float(_off.get(x, 0.0))])
	quit()
	return true

func _next() -> void:
	_step += 1
	_at = Time.get_ticks_msec()
