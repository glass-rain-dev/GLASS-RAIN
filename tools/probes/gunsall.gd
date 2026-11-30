extends SceneTree
# Every gun drawn, fired, reloaded and swung (env LVL; UPG=key,key run perks
# held; ALL=1 also lists every gun's state): all six owned, each selected in turn, the trigger held for
# 1.5 s, a reload, an aim, then a melee swing. A smoke test for the weapon
# scripts (gun.gd and its six): prints the gun in hand with its magazine after
# firing and after the reload; any SCRIPT ERROR comes out on the console.
const KEYS := ["weapon_pistol", "weapon_smg", "weapon_rifle", "weapon_shotgun", "weapon_grenade", "weapon_lmg", "weapon_atrifle"]
const STEP := 6.0
var _t0 := 0
var _i := -1
var _at := 0.0
var _did := {}
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 0)
	ms.set("_stage", 3)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	ms.set("_owned", {"pistol": true, "smg": true, "rifle": true, "shotgun": true, "lmg": true, "launcher": true, "atrifle": true})
	var up: Dictionary = ms.get("_upgrades")
	for k in OS.get_environment("UPG").split(",", false):
		up[k] = true          # UPG=wu_smg_dual,wu_lmg_belt,... : run perks held
	_t0 = Time.get_ticks_msec()
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
func _act(name: String, on: bool) -> void:
	var e := InputEventAction.new()
	e.action = name
	e.pressed = on
	Input.parse_input_event(e)
func _gun() -> Node:
	for w in get_nodes_in_group("weapon"):
		if w.get("active"):
			return w
	return null
func _once(key: String, s: float, at: float) -> bool:
	if s >= _at + at and not _did.has(key):
		_did[key] = true
		return true
	return false
func _process(_d: float) -> bool:
	var s := float(Time.get_ticks_msec() - _t0) / 1000.0
	if get_first_node_in_group("player") == null or s < 12.0:
		return false
	get_first_node_in_group("player").set("_hp", 1000000.0)   # it cannot die mid-test
	if _i < 0 or s >= _at + STEP:
		if _i >= 0:
			var g := _gun()
			print("GUNS %-15s ok  after reload mag %s  reserve %s" % [KEYS[_i], str(g.get("_mag")) if g else "?", str(g.get("_reserve")) if g else "?"])
			if OS.get_environment("ALL") != "":
				for w in get_nodes_in_group("weapon"):
					print("   %s vis %s active %s mag %s" % [str(w.get_script().resource_path).get_file(), str(w.visible), str(w.get("active")), str(w.get("_mag"))])
		_i += 1
		if _i >= KEYS.size():
			print("GUNS done")
			quit()
			return true
		_at = s
		_did.clear()
		_act(KEYS[_i], true)
	if _once("sel_up", s, 0.1): _act(KEYS[_i], false)
	if _once("fire", s, 0.5): _act("fire", true)
	if _once("fire_up", s, 2.0):
		_act("fire", false)
		var g := _gun()
		print("GUNS %-15s fired: mag %s" % [KEYS[_i], str(g.get("_mag")) if g else "?"])
	if _once("reload", s, 2.1): _act("reload", true)
	if _once("reload_up", s, 2.2): _act("reload", false)
	if _once("aim", s, 4.8): _act("aim", true)
	if _once("aim_up", s, 5.2): _act("aim", false)
	if _once("melee", s, 5.4): _act("melee", true)
	if _once("melee_up", s, 5.5): _act("melee", false)
	return false
