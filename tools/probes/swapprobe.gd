extends SceneTree
# The story's trade menu (swapmenu.gd), driven with real mouse events, windowed:
# six perks held, EXECUTIONER taken -> the menu, the new card dragged onto the
# second perk; then the LMG taken with SMG + rifle carried -> the menu, ESC backs
# out, taken again and dragged onto the SMG. Pictures: story_swap_*.png.
const OUT := "res://tools/probes/out/"
var _t0 := 0
var _m: Node
var _ms: Script
var _p: Node3D
var _phase := 0
var _mark := 0.0
var _steps: Array = []
var _target := -1
var _perk := {}
var _gun := {}

func _init() -> void:
	_ms = load("res://scripts/main.gd")
	_ms.set("_level", 3)
	_ms.set("_stage", 7)
	_ms.set("_story", true)
	_ms.set("_intro_shop", false)
	_ms.set("_debug_run", true)
	_ms.set("_owned", {"pistol": true, "smg": true, "rifle": true, "shotgun": false, "lmg": false, "launcher": false})
	_ms.set("_upgrades", {"wu_smg_momentum": true, "wu_smg_dual": true, "wu_rifle_pierce": true,
		"firerate": true, "firerate_2": true, "reload": true, "triplejump": true, "strider": true, "fuse": true, "aegis": true})
	_ms.set("_saved_weapon", "rifle")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _s() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0

func _shoot(name: String) -> void:
	get_root().get_texture().get_image().save_png(OUT + "story_swap_%s.png" % name)

func _state() -> String:
	var owned := []
	for k in _ms.get("_owned"):
		if _ms.get("_owned")[k]:
			owned.append(k)
	var keys: Array = _p.get("_weapon_keys")
	return "owned %s · upgrades %s · in hand %s · paused %s · mouse %d · picked %s" % [owned, (_ms.get("_upgrades") as Dictionary).keys(),
		keys[int(_p.get("_weapon_idx"))], paused, _ms.get("_mouse"), _ms.get("_shop_picked")]

func _mouse(at: Vector2, button := 0, down := false) -> void:
	var e: InputEventMouse
	if button == 0:
		var mm := InputEventMouseMotion.new()
		mm.button_mask = MOUSE_BUTTON_MASK_LEFT
		e = mm
	else:
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.pressed = down
		mb.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		e = mb
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)

# press on the new card, then carry it to slot `i` over a dozen frames
func _start_drag(i: int) -> void:
	var menu: Node = _m.get("_swap_menu")
	var card: Control = menu.get("_new")
	var slot: Control = (menu.get("_cards") as Array)[i]
	var a := card.get_global_rect().get_center()
	var b := slot.get_global_rect().get_center()
	_mouse(a, 1, true)
	_steps = []
	for k in 13:
		_steps.append(a.lerp(b, float(k + 1) / 13.0))
	_target = i
	print("SWAP dragging from %s to slot %d (%s) at %s" % [a, i, ((menu.get("_slots") as Array)[i] as Dictionary)["key"], b])

func _process(_d: float) -> bool:
	if _p == null:
		_p = get_first_node_in_group("player") as Node3D
		return false
	if not _steps.is_empty():
		_mouse(_steps.pop_front())
		return false
	var t := _s() - _mark
	match _phase:
		0:
			if _s() > 4.5:
				var racks := []
				for ped in _m.get("_pedestals"):
					racks.append(str(ped["name"]).get_slice("
", 0))
				print("SWAP racks: ", racks)
				_perk = {"pos": Vector3(0, -50, 0), "kind": "upgrade", "key": "executioner", "name": "EXECUTIONER", "tag": Label3D.new()}
				_gun = {"pos": Vector3(0, -50, 0), "kind": "weapon", "key": "lmg", "name": "LMG", "tag": Label3D.new()}
				_m.call("_try_buy", _perk)
				print("SWAP took EXECUTIONER with 6 perks: menu %s · %s" % [_m.get("_swap_menu") != null, _state()])
				_mark = _s(); _phase = 1
		1:
			if t > 0.6:
				_shoot("perks")
				_start_drag(1)
				_mark = _s(); _phase = 2
		2:
			_shoot("perks_drag")
			var last: Vector2 = ((_m.get("_swap_menu").get("_cards") as Array)[1] as Control).get_global_rect().get_center()
			_mouse(last, 1, false)
			_mark = _s(); _phase = 3
		3:
			if t > 1.2:
				print("SWAP after the drop: menu %s · %s" % [_m.get("_swap_menu") != null, _state()])
				_ms.set("_shop_picked", false)
				_m.call("_try_buy", _gun)
				print("SWAP took the LMG with SMG + rifle: menu %s" % [_m.get("_swap_menu") != null])
				_mark = _s(); _phase = 4
		4:
			if t > 0.6:
				_shoot("guns")
				var esc := InputEventAction.new()
				esc.action = "pause"
				esc.pressed = true
				Input.parse_input_event(esc)
				_mark = _s(); _phase = 5
		5:
			if t > 0.4:
				var up := InputEventAction.new()
				up.action = "pause"
				up.pressed = false
				Input.parse_input_event(up)
				print("SWAP after ESC: menu %s · %s" % [_m.get("_swap_menu") != null, _state()])
				_m.call("_try_buy", _gun)
				_mark = _s(); _phase = 6
		6:
			if t > 0.6:
				_start_drag(0)
				_mark = _s(); _phase = 7
		7:
			_shoot("guns_drag")
			var last: Vector2 = ((_m.get("_swap_menu").get("_cards") as Array)[0] as Control).get_global_rect().get_center()
			_mouse(last, 1, false)
			_mark = _s(); _phase = 8
		8:
			if t > 1.4:
				print("SWAP after the gun drop: menu %s · %s" % [_m.get("_swap_menu") != null, _state()])
				_shoot("guns_done")
				quit()
				return true
	return false
