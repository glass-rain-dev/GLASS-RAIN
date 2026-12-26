extends SceneTree
# Your own body as you see it looking down (player_body.gd), on a bare stage with
# no map, so it is up in a few seconds. Run it with --fixed-fps 60: a frame is
# then one physics tick.
# DO=a,b,...: stand, tap (W held HOLD ticks, default 4, and let go), walk, stop
# (walked for a second, then let go), sprint, halt (the same from a sprint), back,
# left, right, diag, crouch, creep (walking crouched), jump, slide, turn (turned on
# the spot), reload (DRY=1 from empty), aim (then let go), strike, shoot, stairs,
# slope, down, downstairs (SLOPE=rad, default 0.45, about a stair's). Default
# tap,walk,stop,sprint. HOLD_GUN=key (pistol), RUN=1 a jump on the run.
# Windowed: a strip of N pictures (default 12), EVERY ticks apart (default 3),
# from FROM ticks after it starts (default 0): over them your own eye, looking down
# PITCH (default -1.15 rad; 0 is level), under them from outside, VIEW=side
# (default), three, front or back, with a white ball where your eye is.
# out/body_<do>.png (OUTNAME=x: body_<do>_x.png). GUN=0 without what you hold, EYE=0 or OUT=0 without that row,
# COLS (default 6), W (each picture's width, default 400).
# Headless or not it prints, for each: every footfall with its time, how far you
# went, how high and how far each boot was carried, how far one slid while it bore
# weight, the most it moved in a tick, the hips' height and the knees' bend.
# LOG=1 prints every tick. MAP=n on that map from where you come in, its garrison
# cleared, instead of on the stage (YAW turns you first; half a minute to boot).
# UPG=key,... the perks and mods held (wu_smg_dual: AKIMBO); ACT=2 the sword.
const Main = preload("res://scripts/main.gd")
const Soldier = preload("res://scripts/soldier.gd")

const HEEL := Vector3(0.0, -Soldier.ANKLE, 0.075)
const BALL := Vector3(0.0, -Soldier.ANKLE, -0.115)
const LIFTED := 0.012            # a sole higher than this over the floor bears nothing

var _stage: Node3D
var _p: CharacterBody3D
var _cam: Camera3D
var _body: Node3D
var _sk: Skeleton3D
var _out: SubViewport
var _outcam: Camera3D
var _eye: MeshInstance3D
var _todo: PackedStringArray
var _i := -1
var _tick := 0
var _last := 0
var _wait := 40
var _shots: Array = []           # [your eye's, from outside]
var _held := {}

# what is counted, for each boot
var _was: Array = [null, null]   # its heel and ball last tick, in the world
var _slid := [0.0, 0.0]
var _worst := [0.0, 0.0]
var _jerk := [0.0, 0.0]
var _high := [0.0, 0.0]
var _air := [0, 0]               # how many times it left the floor
var _down := [true, true]
var _from := [Vector3.ZERO, Vector3.ZERO]
var _falls: PackedStringArray = []
var _hip := Vector2(9.0, -9.0)
var _knee := Vector2(999.0, -999.0)
var _start := Vector3.ZERO
var _home := Transform3D.IDENTITY
var _quiet := 0                  # the last tick either boot moved

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _slab(size: Vector3, at: Vector3, col: Color, turn := Vector3.ZERO) -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.95
	bm.material = mat
	mi.mesh = bm
	b.add_child(mi)
	b.rotation = turn
	b.position = at
	_stage.add_child(b)

func _init() -> void:
	_todo = _env("DO", "tap,walk,stop,sprint").split(",", false)
	Main._level = 8
	Main._owned = {_env("HOLD_GUN", "pistol"): true}
	Main._saved_weapon = _env("HOLD_GUN", "pistol")
	for k: String in _env("UPG", "").split(",", false):
		Main._upgrades[k] = true
	if _env("ACT", "1") == "2":
		Main._act = 2
	var m: Node = Main.new()          # (only for the keys)
	m.call("_setup_input")
	m.free()

func _build() -> void:
	if _env("MAP", "") != "":
		_build_map()
		return
	_stage = Node3D.new()
	get_root().add_child(_stage)
	current_scene = _stage
	_slab(Vector3(400.0, 1.0, 400.0), Vector3(0.0, -0.5, 0.0), Color(0.42, 0.43, 0.44))
	# a line across every metre, and a longer one every five, to judge a slide by
	if DisplayServer.get_name() != "headless":
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var bar := BoxMesh.new()
		bar.size = Vector3(6.0, 0.004, 0.025)
		var dark := StandardMaterial3D.new()
		dark.albedo_color = Color(0.17, 0.18, 0.2)
		bar.material = dark
		mm.mesh = bar
		mm.instance_count = 240
		for k in 120:
			mm.set_instance_transform(k, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.001, 20.0 - k)))
			mm.set_instance_transform(k + 120, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(60.0 - k, 0.001, 0.0)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		_stage.add_child(mi)
	# a flight up at z -60 and a slope at x 60
	for k in 20:
		_slab(Vector3(4.0, 0.3 * (k + 1), 0.6), Vector3(0.0, 0.15 * (k + 1), -60.0 - 0.6 * k), Color(0.5, 0.48, 0.44))
	var lie := float(_env("SLOPE", "0.45"))
	var up := Vector3(0.0, sin(lie), -cos(lie))
	_slab(Vector3(6.0, 0.6, 26.0), Vector3(60.0, 0.0, 1.5) + up * 13.0 - Vector3(0.0, cos(lie), sin(lie)) * 0.3, Color(0.5, 0.48, 0.44), Vector3(lie, 0.0, 0.0))
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.95, 0.6, 0.0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	_stage.add_child(sun)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.6, 0.66)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.75, 0.82)
	env.ambient_light_energy = 0.75
	we.environment = env
	_stage.add_child(we)
	_p = CharacterBody3D.new()
	_p.set_script(load("res://scripts/player.gd"))
	_p.position = Vector3(0.0, 0.02, 0.0)
	_stage.add_child(_p)
	_fit()

func _fit() -> void:
	_cam = _p.get("_cam")
	_body = _p.get("_body")
	_sk = _body.get("_sk")
	for n in _p.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false
	if _env("GUN", "1") == "0":
		(_p.get("_view") as Node3D).visible = false
	_out = SubViewport.new()
	_out.size = Vector2i(1280, 800)
	_out.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(_out)
	_outcam = Camera3D.new()
	_outcam.fov = 32.0
	_outcam.cull_mask = (1 << 20) - 1
	_out.add_child(_outcam)
	_out.world_3d = get_root().get_world_3d()
	_eye = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.05
	ball.height = 0.1
	_eye.mesh = ball
	_eye.layers = 1 << 19
	_stage.add_child(_eye)
	_cam.cull_mask &= ~(1 << 19)
	_cam.current = true

# On a map: its own ground, light and stairs.
func _build_map() -> void:
	if current_scene == null:
		Main._level = int(_env("MAP", "8"))
		Main._stage = 0
		Main._dbg_boss = "none"
		var m: Node = load("res://main.tscn").instantiate()
		get_root().add_child(m)
		current_scene = m
		return
	var p := get_first_node_in_group("player") as CharacterBody3D
	if p == null or bool(current_scene.get("_nav_baking")):
		return
	for b in get_nodes_in_group("bots"):
		b.queue_free()
	_stage = current_scene
	_p = p
	_home = p.global_transform.rotated_local(Vector3.UP, float(_env("YAW", "0")))
	_fit()

func _act(name: String, on: bool) -> void:
	if bool(_held.get(name, false)) == on:
		return
	_held[name] = on
	if on:
		Input.action_press(name)
	else:
		Input.action_release(name)

# The keys, tick by tick.
func _drive(what: String, t: int) -> void:
	var on := {}
	match what:
		"tap":
			on["move_fwd"] = t < int(_env("HOLD", "4"))
		"taps":
			on["move_fwd"] = t % 36 < int(_env("HOLD", "4"))
		"walk", "stairs", "slope", "down", "downstairs":
			on["move_fwd"] = true
		"stop":
			on["move_fwd"] = t < 60
		"sprint":
			on["move_fwd"] = true
			on["sprint"] = true
		"halt":
			on["move_fwd"] = t < 60
			on["sprint"] = t < 60
		"back":
			on["move_back"] = true
		"left":
			on["move_left"] = true
		"right":
			on["move_right"] = true
		"diag":
			on["move_fwd"] = true
			on["move_right"] = true
		"crouch":
			on["crouch"] = true
		"creep":
			on["crouch"] = true
			on["move_fwd"] = true
		"jump":
			on["jump"] = t < 12
			on["move_fwd"] = _env("RUN", "0") == "1"
		"slide":
			on["move_fwd"] = true
			on["sprint"] = true
			on["crouch"] = t >= 40
		"reload":
			if t == 0:
				for g in get_nodes_in_group("weapon"):
					if g.visible:
						g.set("_mag", 0 if _env("DRY", "0") == "1" else 1)
						g.call("_start_reload")
		"aim":
			on["aim"] = t < 45
		"strike":
			on["melee"] = t == 5
		"shoot":
			on["fire"] = t % 30 < 8
		"turn":
			_p.rotate_y(0.045 if t % 80 < 40 else -0.045)
	for a in ["move_fwd", "move_back", "move_left", "move_right", "sprint", "crouch", "jump", "aim", "melee", "fire"]:
		_act(a, bool(on.get(a, false)))

func _length(what: String) -> int:
	match what:
		"tap", "stand", "crouch":
			return 60
		"stop", "halt":
			return 120
		"taps":
			return 180
	return 150

func _begin(what: String) -> void:
	for a: String in _held.keys():
		_act(a, false)
	_p.velocity = Vector3.ZERO
	_p.global_transform = _home
	if what == "stairs":
		_p.position = Vector3(0.0, 0.0, -55.0)
	elif what == "slope":
		_p.position = Vector3(60.0, 0.0, 4.0)
	elif what == "down":
		var lie := float(_env("SLOPE", "0.45"))
		_p.global_transform = Transform3D(Basis(Vector3.UP, PI), Vector3(60.0, 0.05, 1.5) + Vector3(0.0, sin(lie), -cos(lie)) * 24.0)
	elif what == "downstairs":
		_p.global_transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 6.02, -71.0))
	_tick = -60                       # (stood a moment first, from wherever the last left it)
	_shots = []
	_was = [null, null]
	_slid = [0.0, 0.0]
	_worst = [0.0, 0.0]
	_jerk = [0.0, 0.0]
	_high = [0.0, 0.0]
	_air = [0, 0]
	_down = [true, true]
	_falls = []
	_hip = Vector2(9.0, -9.0)
	_knee = Vector2(999.0, -999.0)
	_quiet = 0
	_last = _length(what)
	if DisplayServer.get_name() != "headless":
		_last = mini(_last, int(_env("FROM", "0")) + int(_env("EVERY", "3")) * int(_env("N", "12")))

func _measure(what: String) -> void:
	var floor_y := 0.0
	var line := ""
	for i in 2:
		var bone := Soldier.FOOT_R if i == 0 else Soldier.FOOT_L
		var x := _sk.global_transform * _sk.get_bone_global_pose(bone)
		var heel := x * HEEL
		var ball := x * BALL
		if what in ["stairs", "slope", "down", "downstairs"] or _env("MAP", "") != "":
			var q := PhysicsRayQueryParameters3D.create(ball + Vector3.UP * 0.4, ball + Vector3.DOWN * 0.8, 1, [_p.get_rid()])
			var hit := _p.get_world_3d().direct_space_state.intersect_ray(q)
			floor_y = hit.position.y if not hit.is_empty() else 0.0
		var low := minf(heel.y, ball.y) - floor_y
		var off := low > LIFTED
		if what in ["stairs", "slope", "down", "downstairs"] or _env("MAP", "") != "":
			off = not (_body.get("_down") as Array)[i]      # (tilted under it, a height says little)
		_high[i] = maxf(_high[i], low)
		if off and _down[i]:
			_air[i] += 1
		if _was[i] != null:
			var move_h: Vector3 = heel - (_was[i] as Array)[0]
			var move_b: Vector3 = ball - (_was[i] as Array)[1]
			_jerk[i] = maxf(_jerk[i], (move_b + move_h).length() * 0.5)
			if (move_b + move_h).length() > 0.004:
				_quiet = _tick
			# the end that is on the floor both ticks is the one that must not slide
			if not off and _down[i]:
				var m := move_b if ball.y <= heel.y else move_h
				m.y = 0.0
				_slid[i] += m.length()
				_worst[i] = maxf(_worst[i], m.length())
		_down[i] = not off
		_was[i] = [heel, ball]
		var at := (heel + ball) * 0.5
		line += "  %s fwd %+.3f side %+.3f up %.3f%s" % ["RL"[i], -at.z - 0.0, at.x, low, "" if off else " *"]
	var hip := (_sk.global_transform * _sk.get_bone_global_pose(Soldier.THIGH_R)).origin.y - _p.global_position.y
	_hip = Vector2(minf(_hip.x, hip), maxf(_hip.y, hip))
	var bend := 0.0
	for th: int in [Soldier.THIGH_R, Soldier.THIGH_L]:
		var q := _sk.get_bone_pose_rotation(th + 1)
		bend = rad_to_deg(q.get_angle())
		bend = minf(bend, 360.0 - bend)
		_knee = Vector2(minf(_knee.x, bend), maxf(_knee.y, bend))
	if float(_body.get("strike_speed")) > 0.0:
		_falls.append("%.2f" % (_tick / 60.0))
	if _env("LOG", "") != "":
		print("BODY %s t %3d  %.2f m/s  at %.3f y %.3f%s  hip %.3f  %s" % [what, _tick, Vector2(_p.velocity.x, _p.velocity.z).length(), -_p.global_position.z, _p.global_position.y, line, hip, "STRIKE" if float(_body.get("strike_speed")) > 0.0 else ""])

func _report(what: String) -> void:
	var went := _p.global_position - _start
	went.y = 0.0
	print("BODY %-7s went %.2f m   footfalls %d: %s" % [what, went.length(), _falls.size(), ", ".join(_falls) if _falls.size() < 14 else ", ".join(_falls.slice(0, 13)) + ", ..."])
	print("BODY         lifts R %d L %d, %.2f / %.2f m high   slid under weight %.3f / %.3f m (worst tick %.1f / %.1f mm)   quickest boot %.2f m a tick   hips %.3f to %.3f   knees %.0f to %.0f deg   last moved at %.2f s" % [
		_air[0], _air[1], _high[0], _high[1], _slid[0], _slid[1], _worst[0] * 1000.0, _worst[1] * 1000.0, maxf(_jerk[0], _jerk[1]), _hip.x, _hip.y, _knee.x, _knee.y, _quiet / 60.0])

func _look() -> void:
	_cam.rotation.x = float(_env("PITCH", "-1.15"))
	_eye.global_position = _cam.global_position
	var mid := _p.global_position + Vector3(0.0, 0.86, 0.0) + _p.basis.z * 0.2
	var from := Vector3(3.6, 0.1, 0.0)
	match _env("VIEW", "side"):
		"left":
			from = Vector3(-3.6, 0.1, 0.0)
		"three":
			from = Vector3(2.5, 0.7, -2.5)
		"front":
			from = Vector3(0.0, 0.1, -3.6)
		"back":
			from = Vector3(0.0, 0.1, 3.6)
	_outcam.look_at_from_position(mid + _p.basis * from, mid)

func _sheet(what: String) -> void:
	var cols := int(_env("COLS", "6"))
	var w := int(_env("W", "400"))
	var h := w * 5 / 8
	var rows: Array = []
	if _env("EYE", "1") != "0":
		rows.append(0)
	if _env("OUT", "1") != "0":
		rows.append(1)
	var lines := ceili(_shots.size() / float(cols))
	var sheet := Image.create(cols * w, lines * rows.size() * h, false, Image.FORMAT_RGB8)
	for k in _shots.size():
		for r in rows.size():
			var img: Image = _shots[k][rows[r]]
			img.convert(Image.FORMAT_RGB8)
			img.resize(w, h, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(img, Rect2i(0, 0, w - 2, h - 2), Vector2i((k % cols) * w, ((k / cols) * rows.size() + r) * h))
	sheet.save_png("res://tools/probes/out/body_%s.png" % (what + ("_" + _env("OUTNAME", "") if _env("OUTNAME", "") != "" else "")))

func _process(_d: float) -> bool:
	if _stage == null:
		_build()
		return false
	_look()
	_p.set("_hp", 150.0)
	if _wait > 0:
		_wait -= 1
		return false
	var windowed := DisplayServer.get_name() != "headless"
	if _i >= 0:
		var what := _todo[_i]
		if _tick >= 0:
			_measure(what)
			if windowed:
				var k := _tick - int(_env("FROM", "0"))
				if k >= 0 and k % int(_env("EVERY", "3")) == 0 and _shots.size() < int(_env("N", "12")):
					_shots.append([get_root().get_texture().get_image(), _out.get_texture().get_image()])
		_tick += 1
		if _tick == 0:
			_start = _p.global_position
		if _tick >= 0:
			_drive(what, _tick)
		if _tick <= _last:
			return false
		_report(what)
		if windowed:
			_sheet(what)
	_i += 1
	if _i >= _todo.size():
		print("BODY done")
		quit()
		return true
	_begin(_todo[_i])
	return false
