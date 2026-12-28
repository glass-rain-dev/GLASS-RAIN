extends SceneTree
# Men shot off the Causeway's deck (LVL=10), headless: N of them (default 48) stood
# near its edges or up on the barrier where it is high, each shot outward from the
# middle of it, some standing still and some already running that way. SECS (10) later, each body that
# froze is measured: how far under it the first solid thing is. More than 0.75 m
# and it hangs in the air (HUNG); drawn elsewhere than it lies, it is ASTRAY.
const Main = preload("res://scripts/main.gd")
var _t0 := 0
var _men: Array = []
var _shot_at := -1.0

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	Main._level = 10
	Main._stage = 8
	Main._dbg_boss = "none"
	Main._debug_run = true
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m)
	current_scene = m
	_t0 = Time.get_ticks_msec()

func _process(_d: float) -> bool:
	var s := float(Time.get_ticks_msec() - _t0) / 1000.0
	var p := get_first_node_in_group("player") as CharacterBody3D
	if p == null or bool(current_scene.get("_nav_baking")) or s < 12.0:
		return false
	p.set("_hp", 100000.0)
	if _shot_at < 0.0:
		_shot_at = s
		var spots: Array = []
		for at in range(4, 360, 2):
			if Main.cw_deck(float(at)) > 6.0:
				spots.append(float(at))
		var n := int(_env("N", "48"))
		for b in get_nodes_in_group("bots"):
			if _men.size() >= n:
				break
			if b.get("is_gargoyle") or b.get("_dead") or b.get("is_warden"):
				continue
			var k := _men.size()
			var side := 1.0 if k % 2 == 0 else -1.0
			var along: float = spots[(k * spots.size()) / n]
			var edge: Vector3 = Main.cw_pt(along, side * [5.2, 5.8, 6.3, 6.6, 6.9][k % 5], [0.05, 0.6, 1.1][k % 3])
			var mid: Vector3 = Main.cw_pt(along, 0.0, 0.9)
			var out := (edge - mid).normalized()
			(b as CharacterBody3D).global_position = edge
			(b as CharacterBody3D).velocity = out * [0.0, 4.0, 8.0, 12.0][(k / 2) % 4]
			p.global_position = mid
			b.call("take_damage", 5000.0, edge + Vector3(0.0, 1.3, 0.0))
			_men.append(b)
		print("shot ", _men.size())
		return false
	if s - _shot_at < float(_env("SECS", "10")):
		return false
	var hung := 0
	var over := 0
	var space := p.get_world_3d().direct_space_state
	for b in _men:
		if not is_instance_valid(b):
			continue
		var rd = b.get("_ragdoll")
		if rd == null:
			continue
		var at: Vector3 = rd.pelvis_world()
		var sk: Skeleton3D = b.get("_sk")
		var drawn: Vector3 = sk.global_transform * sk.get_bone_global_pose(0).origin
		if rd.frozen and drawn.distance_to(at) > 0.3:
			print("  ASTRAY drawn at %v, lies at %v, t %.1f, hung %d" % [drawn.snapped(Vector3.ONE * 0.1), at.snapped(Vector3.ONE * 0.1), rd._t, rd._hung])
		var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.2, at + Vector3.DOWN * 40.0, 1)
		var hit := space.intersect_ray(q)
		var gap: float = 99.0 if hit.is_empty() else at.y - (hit.position as Vector3).y
		if at.y < 5.0:
			over += 1
		var bad: bool = gap > 0.75 and rd.frozen
		if bad:
			hung += 1
		if bad or not rd.frozen:
			print("  %s at %v, %.2f m over what is under him, %s" % ["HUNG" if bad else "still going", at.snapped(Vector3.ONE * 0.1), gap, "frozen" if rd.frozen else "loose"])
			_what_holds(b, rd, space)
	print("CORPSES %d, over the edge and down %d, HUNG in the air %d" % [_men.size(), over, hung])
	return true

# Each piece of him: where, and whether anything solid is within a hand of it.
func _what_holds(b: Node3D, rd, space: PhysicsDirectSpaceState3D) -> void:
	var sk: Skeleton3D = b.get("_sk")
	var line := "     t %.1f still %.2f skate %.2f fall %.1f |" % [rd._t, rd._still_t, rd._skate_t, rd._fall_v]
	for sp: Array in rd._spec:
		var at: Vector3 = sk.global_transform * sk.get_bone_global_pose(sp[0]).origin
		var ball := SphereShape3D.new()
		ball.radius = 0.2
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = ball
		q.transform = Transform3D(Basis.IDENTITY, at)
		q.collision_mask = 1
		var hit := space.intersect_shape(q, 4)
		line += " %s %.1f%s" % [sk.get_bone_name(sp[0]), at.y, "" if hit.is_empty() else "*" + String(hit[0].collider.name)]
	print(line)
