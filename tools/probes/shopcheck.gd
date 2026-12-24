extends SceneTree
# The pod's shop (2026-12-09): its racks and the hold to take a pick. Boots the
# shop (level 3) and prints each rack: what is on it, where you stand for it,
# and whether that place is in the hatch control's zone (it must not be: there
# E drops the pod). Then at the rack RACK (default 0): a tap of E must take
# nothing, and E held a quarter second must take it. Windowed with SHOT=1
# (--resolution 1280x720) it photographs the pod from its middle, turned
# toward each wall in turn, out/shop_<deg>.png.
# STG (default 3) the stage just cleared: the line under the title is printed
# with the medkits on their rack (before a boss, STG=3, 8, 13..., always 3).
# SWAP=1: six perks held, ONE DAY ARMY among them, and three guns; held E at a
# perk's rack opens the trade, whose ONE DAY ARMY card must be locked (it
# carries your third gun): prints each card and whether the mouse can take it,
# and windowed photographs it, out/shop_swap.png.
const OUT := "res://tools/probes/out/"
var _t0 := 0
var _m: Node
var _p: CharacterBody3D
var _step := 0
var _at := 0.0
var _shots := OS.get_environment("SHOT") == "1"
var _held := 0.0
var _yaws := [0, 60, 120, 180, 240, 300]

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 3)
	ms.set("_stage", int(OS.get_environment("STG")) if OS.get_environment("STG") != "" else 3)
	ms.set("_story", true)
	if OS.get_environment("SWAP") == "1":
		var up: Dictionary = ms.get("_upgrades")
		for k in ["onedayarmy", "strider", "aegis", "berserker", "executioner", "adrenaline"]:
			up[k] = true
		ms.set("_owned", {"pistol": true, "smg": true, "rifle": true, "lmg": true})
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _s() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0

func ms_get(k: String) -> Variant:
	return (load("res://scripts/main.gd") as Script).get_script_constant_map().get(k)

func _swap_menu() -> Node:
	var sm: Script = load("res://scripts/swapmenu.gd")
	for n in get_root().find_children("*", "", true, false):
		if n.get_script() == sm:
			return n
	return null

func _press(on: bool) -> void:
	var e := InputEventAction.new()
	e.action = "interact"
	e.pressed = on
	Input.parse_input_event(e)

func _process(_d: float) -> bool:
	var now := _s()
	if _p == null:
		if now < 5.0:
			return false
		_p = get_first_node_in_group("player") as CharacterBody3D
		_at = now
		return false
	var pod: Node3D = _m.get("_pod_node")
	var peds: Array = _m.get("_pedestals")
	var A: float = (load("res://scripts/droppod.gd") as Script).get("A")
	match _step:
		0:
			print("SHOP %d racks" % peds.size())
			print("  under the title: ", (_m.get("_shop_notes") as Label).text)
			for ped: Dictionary in peds:
				var lp: Vector3 = pod.to_local(ped["pos"])
				var hatch := lp.z < -A + 1.4 and absf(lp.x) < 1.8
				print("  %-9s %-22s stand (%.2f, %.2f)%s" % [ped["kind"], ped["key"], lp.x, lp.z, "  IN THE HATCH ZONE" if hatch else ""])
			var ped: Dictionary = peds[int(OS.get_environment("RACK")) if OS.get_environment("RACK") != "" else 0]
			if OS.get_environment("SWAP") == "1":
				for pd: Dictionary in peds:
					if pd["kind"] == "upgrade" and (ms_get("PRICE_UPGRADE") as Dictionary).has(pd["key"]):
						ped = pd
						break
			_p.global_position = Vector3(ped["pos"]) + Vector3.UP * 0.1
			_p.velocity = Vector3.ZERO
			_at = now
			_step = 1
		1:
			if now - _at < 0.5:
				return false
			_press(true)
			_step = 2
		2:
			_press(false)                  # (a tap: one frame)
			_at = now
			_step = 3
		3:
			if now - _at < 0.6:
				return false
			print("TAP  picked %s   prompt: %s" % [str(_m.get("_shop_picked")), str(_m.get("_shop_prompt").text)])
			_press(true)
			_at = now
			_step = 4
		4:
			_held += _d
			if _held < 0.6 and not _m.get("_shop_picked"):
				return false
			print("HOLD %.2f s of game time: picked %s" % [_held, str(_m.get("_shop_picked"))])
			if OS.get_environment("SWAP") == "1":
				_press(false)
				_step = 7
				_at = now
				return false
			_press(false)
			_at = now
			_step = 5
		5:
			if not _shots:
				print("SHOPCHECK done")
				quit()
				return false
			if now - _at < 0.6:
				return false
			if _yaws.is_empty():
				print("SHOPCHECK done")
				quit()
				return false
			var y: int = _yaws.pop_front()
			_p.global_position = pod.global_position + Vector3.UP * 0.3
			_p.velocity = Vector3.ZERO
			_p.rotation.y = pod.global_rotation.y + deg_to_rad(float(y))
			(_p.get("_cam") as Camera3D).rotation.x = -0.12
			_at = now - 0.3
			_step = 6
			_m.set_meta("shot_yaw", y)
		7:
			if now - _at < 0.6:
				return false
			var menu := _swap_menu()
			if menu == null:
				print("SWAP no trade menu came up")
			else:
				var cards: Array = menu.get("_cards")
				var slots: Array = menu.get("_slots")
				for i in cards.size():
					var c := cards[i] as Control
					var got: int = menu.call("_slot_at", c.get_global_rect().get_center())
					print("SWAP card %-12s locked %-5s the mouse takes it: %s" % [str(slots[i].get("key", "")), str(slots[i].get("locked", false)), str(got == i)])
				if _shots:
					get_root().get_texture().get_image().save_png(OUT + "shop_swap.png")
			print("SHOPCHECK done")
			quit()
		6:
			if now - _at < 0.6:
				return false
			get_root().get_texture().get_image().save_png(OUT + "shop_%d.png" % int(_m.get_meta("shot_yaw")))
			_at = now
			_step = 5
	return false
