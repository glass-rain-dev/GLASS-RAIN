extends SceneTree
# Check both face clocks through the flip, three rushes and the final quarter.
const Main = preload("res://scripts/main.gd")
var boss: Node
var stage := 0
var frames := 0
var swats := 0
var peak := 0

func _init() -> void:
	Main._level = 4
	Main._stage = 4
	Main._dbg_boss = "badman"
	Main._debug_run = true
	var scene := load("res://main.tscn").instantiate() as Node
	root.add_child(scene)
	current_scene = scene

func _physics_process(_delta: float) -> bool:
	frames += 1
	if frames > 2700:
		return _fail("timed out")
	var player := get_first_node_in_group("player")
	if not player:
		return false
	player.set("_hp", 9999.0)
	for b in get_nodes_in_group("bots"):
		if b.get("is_boss") == true:
			boss = b
		else:
			b.set_physics_process(false)
	if boss == null or boss._masks.is_empty():
		return false
	var lit := 0
	for i in boss._smile.size():
		var on: bool = boss._smile[i].visible
		if on != (boss._mask_grin[i].emission_energy_multiplier > 0.0):
			return _fail("mask out of sync at step " + str(i))
		lit += int(on)
	match stage:
		0:
			if boss._state == "hiding" and lit > 0:
				boss._hurt(boss.MAX_HP * 0.51)
				stage = 1
		1:
			if boss._state == "turning" and boss._frown:
				if lit != boss._grin.size() or boss._smile[0].position.y < boss._smile[-1].position.y:
					return _fail("missing frown in turn")
				# Check actual mask geometry too. A material can be lit while
				# its pixels are still on the wrong side of the face.
				var checked := 0
				for bone in boss._masks:
					if not is_instance_valid(bone):
						continue
					for mask in bone.get_children():
						if not _is_frown(mask):
							return _fail("mask did not invert")
						checked += 1
				if not checked:
					return _fail("no masks attached")
				var fresh: Node3D = boss._make_mask()
				var turned := _is_frown(fresh)
				fresh.free()
				if not turned:
					return _fail("new mask did not inherit frown")
				stage = 2
		2:
			if boss._state == "charging" and boss._gauntlet > 0:
				boss.melee_struck()
				swats += 1
			elif boss._state == "hiding" and swats == 3:
				boss._hurt(boss.MAX_HP * 0.30)
				stage = 3
		3:
			if not boss._frown:
				return _fail("lost frown")
			peak = maxi(peak, lit)
			if boss._calm_t > 6.0 and boss._calm_t < 6.2 and (lit == 0 or lit == boss._grin.size()):
				return _fail("no partial frown halfway to the toll")
			if boss._enraged:
				if peak != boss._grin.size() or lit != peak:
					return _fail("incomplete frown")
				print("BMFACE OK: three rushes, full frown at 19% HP, ", boss._masks.size(), " masks")
				quit()
				return true
	return false

func _is_frown(mask: Node) -> bool:
	var pixels := 0
	for piece in mask.get_children():
		if piece is MeshInstance3D:
			var i: int = boss._mask_grin.find(piece.material_override)
			if i >= 0:
				var row := -1.0 - float(boss._grin[i][1])
				if not is_equal_approx(piece.position.y, 0.035 + row * boss.MASK_PX):
					return false
				pixels += 1
	return pixels == 17

func _fail(why: String) -> bool:
	push_error("BMFACE stage %d: %s" % [stage, why])
	quit(1)
	return true
