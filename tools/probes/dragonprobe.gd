extends SceneTree
# The shotgun with and without DRAGON'S BREATH (env DRAGON=1, WILD=1 for
# WILDFIRE too; LVL, STAGE, SECS). The player can't die, stands still, looks
# at the nearest enemy it can see and pulls the trigger as a player would.
# Every point of health the enemies lose is tallied: in the frame a shell
# went out (the pellets) or not (burning), and kills, and how many burn at once.
var _p: Node
var _g: Node
var _m: Node
var _t0 := 0
var _phase := 0
var _alive0 := 0
var _pull_t := 0.0
var _secs := 25.0
var _hp := {}
var _shot_dmg := 0.0
var _other_dmg := 0.0
var _shots := 0
var _kills := 0
var _most_burning := 0
var _last_mag := 0

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")))
	ms.set("_stage", int(OS.get_environment("STAGE")) if OS.get_environment("STAGE") != "" else 8)
	ms.set("_dbg_boss", "none")
	ms.set("_owned", {"pistol": true, "shotgun": true})
	ms.set("_saved_weapon", "shotgun")
	ms.set("_saved_ammo", {})
	var up := {}
	if OS.get_environment("DRAGON") == "1":
		up["wu_shotgun_dragon"] = true
	if OS.get_environment("WILD") == "1":
		up["wu_shotgun_wildfire"] = true
	ms.set("_upgrades", up)
	_secs = float(OS.get_environment("SECS")) if OS.get_environment("SECS") != "" else 25.0
	seed(int(OS.get_environment("SEED")) if OS.get_environment("SEED") != "" else 7)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _ev(action: String, down: bool) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = down
	Input.parse_input_event(e)

func _target() -> Node3D:
	var cam: Camera3D = _p.get("_cam")
	var space := get_root().world_3d.direct_space_state
	var best: Node3D = null
	var bd := 1e9
	for b in get_nodes_in_group("bots"):
		if not (b is Node3D) or bool(b.get("_dead")):
			continue
		var chest := (b as Node3D).global_position + Vector3(0.0, 1.1, 0.0)
		var d := cam.global_position.distance_to(chest)
		if d > 40.0 or d > bd:
			continue
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, chest)
		q.exclude = [(_p as CollisionObject3D).get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and hit.collider != b:
			continue
		best = b
		bd = d
	return best

func _physics_process(delta: float) -> bool:
	var now := Time.get_ticks_msec() - _t0
	if _phase == 0:
		if now > 9000:
			_p = get_first_node_in_group("player")
			for w in (_p.get("_weapons") as Array):
				if (w as Node).get_script() == load("res://scripts/shotgun.gd"):
					_g = w
			_p.call("_set_weapon", (_p.get("_weapons") as Array).find(_g))
			_p.set_process_input(false)
			_alive0 = int(_m.get("_bots_alive"))
			_phase = 1
			_t0 = Time.get_ticks_msec()
			print("DRAGON %s level %s: %d enemies" % [OS.get_environment("DRAGON"), OS.get_environment("LVL"), _alive0])
		return false
	_p.set("_hp", 99999.0)
	# who lost what since last frame, and was a shell fired this frame?
	var mag := int(_g.get("_mag"))
	var fired := mag < _last_mag
	if fired:
		_shots += _last_mag - mag
	_last_mag = mag
	var burning := 0
	for b in get_nodes_in_group("bots"):
		if b.get("_hp") == null:
			continue
		var h := float(b.get("_hp"))
		if _hp.has(b):
			var lost := float(_hp[b]) - h
			if lost > 0.0:
				if fired:
					_shot_dmg += lost
				else:
					_other_dmg += lost
		if bool(b.get("_dead")) and not (_hp.has(b) and float(_hp[b]) <= -9000.0):
			_kills += 1
			_hp[b] = -99999.0
			continue
		if not bool(b.get("_dead")):
			_hp[b] = h
			if float(b.get("_burn_t") if b.get("_burn_t") != null else 0.0) > 0.0:
				burning += 1
	_most_burning = maxi(_most_burning, burning)
	var t := _target()
	if t != null:
		_p.call("force_look", t.global_position + Vector3(0.0, 1.1, 0.0))
		_pull_t -= delta
		if Input.is_action_pressed("fire"):
			_ev("fire", false)
		elif _pull_t <= 0.0:
			_ev("fire", true)
			_pull_t = 0.3
	elif Input.is_action_pressed("fire"):
		_ev("fire", false)
	if now > int(_secs * 1000.0):
		print("DRAGON %s after %.0f s: %d kills of %d, %d shells | damage in shell frames %.0f, damage otherwise (burning) %.0f | most burning at once %d" % [
			OS.get_environment("DRAGON"), now / 1000.0, _kills, _alive0, _shots, _shot_dmg, _other_dmg, _most_burning])
		quit()
		return true
	return false
