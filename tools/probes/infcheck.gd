extends SceneTree
# THE INFECTED (headless): a wave on LVL (default 8) at STG (default 17: wave
# 18) with its infected (main.gd THE INFECTED; INFECTED=x forces the share),
# you kept alive where you came in (STAND=x,y,z elsewhere). At the start, the
# wave's garrison and infected; every EVERY s (default 5): how many of each are
# alive, how many of each are fighting the other (bot.gd _foe), how many men
# have got up infected; every death as it comes, with what killed it
# (Main._src: "infected", "garrison", yours). It runs SECS (default 90).
var _t0 := 0
var _m: Node
var _p: Node3D
var _ready := false
var _next := 0.0
var _hp0 := 0.0
var _seen := {}
var _dead := {}
var _inf0 := 0
var _men0 := 0
var _rose := 0
var _deaths := {}

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "8")))
	ms.set("_stage", int(_env("STG", "17")))
	ms.set("_dbg_boss", "none")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _s() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0

func _man(b: Node) -> bool:
	return b.has_method("lie_dead") and b.get("is_gargoyle") != true and b.get("is_subop") != true

func _process(_delta: float) -> bool:
	var now := _s()
	if not _ready:
		_p = get_first_node_in_group("player") as Node3D
		if _p == null or now < 4.0:
			return false
		if NavigationServer3D.map_get_iteration_id(_p.get_world_3d().navigation_map) == 0:
			return false
		_ready = true
		var stand := _env("STAND", "")
		if stand != "":
			var v := stand.split(",")
			_p.global_position = Vector3(float(v[0]), float(v[1]), float(v[2]))
		_hp0 = float(_p.get("_hp"))
		for b in get_nodes_in_group("bots"):
			if _man(b):
				_seen[b.get_instance_id()] = true
				if b.get("infested") == true:
					_inf0 += 1
				else:
					_men0 += 1
		var plan: Dictionary = _m.get("_muster_plan")
		print("INF wave %d on L%s: %d men, %d infected (the plan's %s), you at %s" % [int(_env("STG", "17")) + 1, _env("LVL", "8"), _men0, _inf0, str(plan.get("infected", "?")), _p.global_position.snapped(Vector3.ONE * 0.1)])
		_next = now + float(_env("EVERY", "5"))
		return false
	_p.set("_hp", _hp0)
	for b in get_nodes_in_group("bots"):
		if not _man(b):
			continue
		var id := b.get_instance_id()
		if not _seen.has(id):
			_seen[id] = true
			if b.get("infested") == true:
				_rose += 1
		if b.get("_dead") == true and not _dead.has(id):
			_dead[id] = true
			var who := "infected" if b.get("infested") == true else "man"
			var src := str(b.get("_last_src"))
			var key := "%s by %s" % [who, src if src != "" else "?"]
			_deaths[key] = int(_deaths.get(key, 0)) + 1
	if now >= _next:
		_next = now + float(_env("EVERY", "5"))
		var men := 0
		var inf := 0
		var men_at := 0
		var inf_at := 0
		for b in get_nodes_in_group("bots"):
			if not _man(b) or b.get("_dead") == true:
				continue
			var f = b.get("_foe")
			var at: bool = f != null and is_instance_valid(f)
			if b.get("infested") == true:
				inf += 1
				inf_at += 1 if at else 0
			else:
				men += 1
				men_at += 1 if at else 0
		print("INF %5.1f s  men %3d (%2d at the infected)  infected %3d (%2d at men)  risen %d  hostiles %d  deaths %s" % [now, men, men_at, inf, inf_at, _rose, int(_m.get("_bots_alive")), str(_deaths)])
	return now > float(_env("SECS", "90"))
