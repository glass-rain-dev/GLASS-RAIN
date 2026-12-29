extends SceneTree
# The dead shot (headless, or windowed with SHOT=1 for out/dead_before.png and
# dead_after.png; LVL default 8): a man killed before you, then each gun (GUNS)
# fired at him where he lies through its own _fire, a melee and a blast: the
# wounds on him, and that a living man behind him is still hit, that nothing is
# counted as damage, and that an ordinary ray doesn't know he is there.
const Main = preload("res://scripts/main.gd")
var _t0 := 0
var _p: CharacterBody3D
var _d: Node3D
var _l: Node3D
var _guns: PackedStringArray
var _i := -1
var _w := 0
var _st := 0
var _hp := 0.0
var _n := 0
var _v0 := Vector3.ZERO
var _shot := OS.get_environment("SHOT") == "1"

func _init() -> void:
	var l := OS.get_environment("LVL")
	Main._level = int(l) if l != "" else 8
	Main._stage = 3
	Main._dbg_boss = "none"
	Main._debug_run = true
	var g := OS.get_environment("GUNS")
	_guns = (g if g != "" else "pistol,smg,rifle,shotgun,lmg,atrifle").split(",")
	for k in Main._owned:
		Main._owned[k] = true
	var m: Node = load("res://main.tscn").instantiate()
	root.add_child(m)
	current_scene = m
	_t0 = Time.get_ticks_msec()

func _marks() -> int:
	var kit = _d.get("_kit_fx")
	return -1 if kit == null else (kit.get("_marks") as PackedVector4Array).size()

func _look(at: Vector3) -> void:
	var cam: Camera3D = _p.get("_cam")
	cam.look_at(at)

func _pic(name: String) -> void:
	_p.get("_hand").visible = false
	root.get_texture().get_image().save_png("res://tools/probes/out/%s.png" % name)

func _physics_process(_dt: float) -> bool:
	if Time.get_ticks_msec() - _t0 < 6000:
		return false
	_p = get_first_node_in_group("player")
	_p.set("_hp", 9999.0)
	_n += 1
	match _st:
		0:
			for b in get_nodes_in_group("bots"):
				if b.get("_kind") == "rifle" and not b.get("is_elite") and _d == null:
					_d = b
				elif b.get("_kind") == "rifle" and _l == null:
					_l = b
				else:
					b.queue_free()
			_p.set_physics_process(false)
			_l.set_physics_process(false)
			var f := -_p.global_basis.z
			_d.global_position = _p.global_position + f * 4.0
			_l.global_position = _p.global_position + f * 9.0
			_l.set("_hp", 1e6)
			Main._src = "rifle"
			_d.call("take_damage", 5000.0, _d.global_position + Vector3.UP * 1.3)
			Main._src = ""
			_st = 1
			_n = 0
		1:
			var rd = _d.get("_ragdoll")
			if _n == 12:
				var chest: Vector3 = rd._bodies[1].global_position
				var v0: Vector3 = rd._bodies[1].linear_velocity
				var eye: Vector3 = _p.get("_cam").global_position
				var got := Main.shoot_dead(_p.get_world_3d().direct_space_state, eye, eye + (chest - eye) * 1.5, 80.0)
				_v0 = v0
				print("falling: struck %s, wounds %d" % [got, _marks()])
			if _n == 13:
				print("         his chest's speed changed by %.2f m/s in that tick" % rd._bodies[1].linear_velocity.distance_to(_v0))
			if rd != null and rd.frozen and _n > 30:
				var at: Vector3 = rd.pelvis_world()
				_look(at)
				var eye: Vector3 = _p.get("_cam").global_position
				var q := PhysicsRayQueryParameters3D.create(eye, at)
				var h := _p.get_world_3d().direct_space_state.intersect_ray(q)
				print("lies still after %d ticks; an ordinary ray to him meets %s" % [_n, "nothing" if h.is_empty() else str(h.collider)])
				_st = 2
				_n = 0
		2:
			if _shot and _i < 0 and _n == 1:
				var c := Camera3D.new()              # (over him, close)
				root.add_child(c)
				var at: Vector3 = _d.get("_ragdoll").pelvis_world()
				c.look_at_from_position(at + Vector3(0.0, 1.7, 1.5), at, Vector3.UP)
				c.fov = 50.0
				c.make_current()
				var l := OmniLight3D.new()
				l.light_energy = 1.5
				c.add_child(l)
			if _n == 20 and _shot:
				_pic("dead_before")
			if _n > 25:
				_i += 1
				if _i >= _guns.size():
					_st = 4
					_n = 0
					return false
				_d.get("_kit_fx").set("_marks", PackedVector4Array())
				_d.get("_kit_fx").set("_parts", PackedInt32Array())
				_p.call("_set_weapon_key", _guns[_i])
				_n = 0
				_st = 3
		3:
			var g: Node = _p.get("_weapons")[_p.get("_weapon_idx")]
			if _n == 60:
				_hp = _d.get("_hp")
				_look(_d.get("_ragdoll").pelvis_world())
				g.set("_aim", 1.0)
				for k in (1 if _guns[_i] in ["shotgun", "atrifle"] else 8):
					g.set("_mag", 2)
					if _guns[_i] == "shotgun":
						g.call("_sync_barrels")
					g.call("_fire")
			if _n == 75:
				print("%-8s wounds %d, his health moved %.1f" % [_guns[_i], _marks(), float(_d.get("_hp")) - _hp])
				_n = 0
				_st = 2
		4:
			if _n == 5 and _shot:
				_pic("dead_after")
			if _n == 6:
				var g: Node = _p.get("_weapons")[_p.get("_weapon_idx")]
				_p.global_position = _d.get("_ragdoll").pelvis_world() + Vector3(0.0, 0.3, 1.0)
				_look(_d.get("_ragdoll").pelvis_world())
				var kit = _d.get("_kit_fx")
				kit.set("_marks", PackedVector4Array())
				kit.set("_parts", PackedInt32Array())
				var hit = g.call("melee_strike", Vector3.INF)
				print("melee    landed %s, wounds %d" % [hit, _marks()])
				Main._blast_at = _d.global_position + Vector3(2.0, 0.5, 0.0)
				_d.call("take_damage", 100.0, _d.global_position)
				Main._blast_at = Vector3.INF
				print("blast    wounds %d" % _marks())
				# over him at the living man
				var hp0: float = _l.get("_hp")
				var line: Vector3 = _d.get("_ragdoll").pelvis_world()
				_l.global_position = line + Vector3(0.0, -1.2, -3.0)
				_st = 5
				_hp = hp0
				_n = 0
		5:
			if _n == 3:
				var cam: Camera3D = _p.get("_cam")
				_p.global_position += _d.get("_ragdoll").pelvis_world() + Vector3(0.0, 0.05, 3.0) - cam.global_position
				_look(_d.get("_ragdoll").pelvis_world())
				_p.call("_set_weapon_key", "rifle")
				var g: Node = _p.get("_weapons")[_p.get("_weapon_idx")]
				g.set("_mag", 5)
				g.set("_aim", 1.0)
				g.call("_fire")
				print("through him: the living man lost %.1f, the dead man's wounds %d" % [_hp - float(_l.get("_hp")), _marks()])
				return true
	return false
