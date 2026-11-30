extends SceneTree
# The Homestead's estate (2026-11-26), headless: navmesh paths from the
# forecourt (where the pod sets you down) to every part of it: each floor's
# rooms, the top of each fallen slab, the rubble, the pool's deck and its
# bottom, the garden behind, the wood east and west. Each with how far the
# path's end is from where it was asked to go (over 1.5 m: not joined).
const SPOTS := [
	["forecourt", Vector3(-24, 0.5, 34)], ["L0 kitchen", Vector3(-60, 0.4, -9.5)], ["L0 living", Vector3(-36, 0.4, 9.0)],
	["L0 corridor W", Vector3(-62, 0.4, 0.0)], ["L1 via stair", Vector3(-56, 4.6, -1.5)], ["L1 NW bedroom", Vector3(-60, 4.6, -8.0)],
	["L1 balcony", Vector3(-54, 4.6, 16.5)], ["L1 east (ramp top)", Vector3(-27, 4.6, -6.0)], ["L2 via stair", Vector3(-64.5, 8.8, 1.5)],
	["L2 NW room", Vector3(-58, 8.8, -11.5)], ["L2 east (ramp top)", Vector3(-38, 8.8, 6.0)], ["rubble", Vector3(-15, 0.5, 4.5)],
	["pool deck", Vector3(-54, 1.6, 27.0)], ["pool bottom", Vector3(-54, 0.2, 35.0)], ["garden", Vector3(-40, 0.3, -32)],
	["wood east", Vector3(60, 1.0, 40)], ["wood north", Vector3(20, 1.0, -70)], ["wood west", Vector3(-82, 1.0, 0)],
]
var _t0 := 0
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 4)
	ms.set("_stage", 0)
	ms.set("_dbg_boss", "none")
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
	_t0 = Time.get_ticks_msec()
func _process(_d: float) -> bool:
	var map := get_root().get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0 or Time.get_ticks_msec() - _t0 < 3000:
		return false
	var a := NavigationServer3D.map_get_closest_point(map, SPOTS[0][1])
	for s: Array in SPOTS:
		var want := NavigationServer3D.map_get_closest_point(map, s[1])
		var path := NavigationServer3D.map_get_path(map, a, want, true)
		var end: Vector3 = path[path.size() - 1] if path.size() > 0 else a
		var off: float = (s[1] as Vector3).distance_to(want)
		print("EST %-20s snapped %.1f m off, path end %.1f m short%s" % [s[0], off, end.distance_to(want), "   <- NOT JOINED" if end.distance_to(want) > 1.5 else ""])
	quit()
	return true
